import ReconBoltWidgetCore
import SwiftUI
import AVKit

@MainActor
private final class AppServices {
	let store = InAppStore()
	let bookmarkList = BookmarkList()
	let loadoutPresetManager = LoadoutPresetManager()
	let wishlistManager = WishlistManager()
	let favoritesManager = FavoritesManager()
	let shopHistoryStore = ShopHistoryStore()
	let playerSettingsSnapshotStore = PlayerSettingsSnapshotStore()
	let savedCrosshairStore = SavedCrosshairStore()
	let seasonGoalStore = SeasonGoalStore()
	let progressTimelineStore = ProgressTimelineStore()
	let socialManager = SocialManager()
	let lineupsManager = LineupsManager()
}

@MainActor
final class ReconBoltAppDelegate: NSObject, UIApplicationDelegate {
	func application(
		_ application: UIApplication,
		didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
	) -> Bool {
		if ProcessInfo.processInfo.environment["XCInjectBundleInto"] == nil {
			StoreNotificationManager.shared.registerBackgroundTasks()
		}
		return true
	}
}

public struct ReconBoltApp: App {
	@UIApplicationDelegateAdaptor(ReconBoltAppDelegate.self) private var appDelegate
	@StateObject var accountManager = AccountManager()
	@StateObject var assetManager = AssetManager()
	@StateObject var settings = AppSettings()
	@StateObject var configManager = GameConfigManager()
	private let notificationManager = StoreNotificationManager.shared
	private let services = AppServices()
	@State private var hasLaunched = false
	
	public init() {
		LocalDataProvider.onUsersStored = { users, updateTime in
			Task { @MainActor in
				UsernameHistoryStore.shared.record(users: users, asOf: updateTime)
			}
		}
		LocalDataProvider.onMatchDetailsFetched = { details in
			UsernameHistoryStore.record(matchDetails: details)
			AccoladesCacheStore.recordIfTracked(details)
			GroupPerformanceCacheStore.recordIfTracked(details)
		}
		LocalDataProvider.onPartyFetched = { party in
			UsernameHistoryStore.registerPartyMembers(party.members.map(\.id))
		}
		LocalDataProvider.onOwnCareerSummaryFetched = { summary in
			await SecretCodeManager.shared.recordPeakRank(from: summary)
		}
		AccountManager.onOwnAccountsChanged = { ids, activeID in
			UsernameHistoryStore.shared.updateOwnAccounts(ids, activeAccountID: activeID)
		}
	}
	
	private var isTesting: Bool {
		ProcessInfo.processInfo.environment["XCInjectBundleInto"] != nil
	}
	
	public var body: some Scene {
		WindowGroup {
			if !isTesting {
				Group {
					ContentView(
						accountManager: accountManager,
						assetManager: assetManager,
						settings: settings,
						store: services.store
					)
					.environmentObject(accountManager)
					.environmentObject(services.bookmarkList)
					.environmentObject(settings)
					.environmentObject(configManager)
					.environmentObject(services.loadoutPresetManager)
					.environmentObject(services.wishlistManager)
					.environmentObject(services.favoritesManager)
					.environmentObject(services.shopHistoryStore)
					.environmentObject(UsernameHistoryStore.shared)
					.environmentObject(services.playerSettingsSnapshotStore)
					.environmentObject(services.savedCrosshairStore)
					.environmentObject(services.seasonGoalStore)
					.environmentObject(services.progressTimelineStore)
					.environmentObject(services.socialManager)
					.environmentObject(services.socialManager.onlineCountModel)
					.environmentObject(services.socialManager.rosterModel)
					.environmentObject(services.socialManager.chatModel)
					.environmentObject(services.socialManager.connectionModel)
					.environmentObject(services.lineupsManager)
					.environmentObject(notificationManager)
					.environment(\.configs, configManager.configs())
					.environment(\.assets, assetManager.assets)
					.environment(\.assetManager, assetManager)
					.environment(\.location, accountManager.activeAccount?.location)
					.environment(\.ownsProVersion, services.store.ownsProVersion)
					.environment(\.backupStores, BackupStores(
						accountManager: accountManager,
						bookmarkList: services.bookmarkList,
						settings: settings,
						loadoutPresetManager: services.loadoutPresetManager,
						wishlistManager: services.wishlistManager,
						shopHistoryStore: services.shopHistoryStore,
						usernameHistoryStore: .shared,
						playerSettingsSnapshotStore: services.playerSettingsSnapshotStore,
						seasonGoalStore: services.seasonGoalStore,
						progressTimelineStore: services.progressTimelineStore,
						socialManager: services.socialManager,
						lineupsManager: services.lineupsManager
					))
					.environment(\.favoritesManagerRef, services.favoritesManager)
					.environment(\.progressTimelineStoreRef, services.progressTimelineStore)
					.environment(\.shopHistoryStoreRef, services.shopHistoryStore)
					.environment(\.wishlistManagerRef, services.wishlistManager)
					.environment(\.socialManagerRef, services.socialManager)
					.environment(\.accountManagerRef, accountManager)
					.preferredColorScheme(settings.theme.colorScheme)
					.environment(\.appAccent, settings.effectiveAccentColor)
					.tint(settings.effectiveAccentColor)
					.accentColor(settings.effectiveAccentColor)
				}
				.onAppear {
					guard !hasLaunched else { return }
					hasLaunched = true
					onLaunch()
				}
				.onChange(of: settings.customAccentColorComponents) { _ in
					AppSettings.applyGlobalTint(settings.effectiveAccentColor)
				}
				.task(id: accountManager.activeAccount?.id) {
					let connectedIDs = Set(accountManager.allKnownAccountIDs)
					let activeID = accountManager.activeAccount?.id
					UsernameHistoryStore.shared.updateOwnAccounts(connectedIDs, activeAccountID: activeID)
					await services.socialManager.connectIfNeeded(using: accountManager.activeAccount?.client)
					await services.socialManager.syncMultiAccountFriendsToNameHistory(
						connectedAccountIDs: connectedIDs,
						activeAccountID: activeID
					)
				}
				.task(id: accountManager.storedAccounts) {
					let connectedIDs = Set(accountManager.allKnownAccountIDs)
					let activeID = accountManager.activeAccount?.id
					UsernameHistoryStore.shared.updateOwnAccounts(connectedIDs, activeAccountID: activeID)
					await services.socialManager.syncMultiAccountFriendsToNameHistory(
						connectedAccountIDs: connectedIDs,
						activeAccountID: activeID
					)
				}
				.modifier(SocialSceneLifecycleModifier(
					socialManager: services.socialManager,
					accountManager: accountManager,
					assetManager: assetManager,
					notificationManager: notificationManager
				))
				.task(id: assetManager.assets?.version) {
					guard let assets = assetManager.assets else { return }
					services.socialManager.updateCachedAssets(assets)
					accountManager.clientVersion = assets.version.riotClientVersion
					ImageManager.shared.setVersion(assets.version)
					ImageManager.shared.prewarmHotAssets(from: assets)
				}
			}
		}
	}
	
	private func onLaunch() {
		PerfMonitor.log("PERF", "ReconBoltApp.onLaunch")
		ReviewManager.registerUsage(points: 2)
		CommunitySupportPromptManager.shared.recordActiveSession(hasSignedInAccount: accountManager.activeAccount != nil)
		AppSettings.applyGlobalTint(settings.effectiveAccentColor)
		
		notificationManager.configure(
			accountManager: accountManager,
			assetManager: assetManager,
			settings: settings,
			wishlistManager: services.wishlistManager,
			shopHistoryStore: services.shopHistoryStore
		)
		Task {
			await notificationManager.handleAppLaunch()
		}
		
		let bookmarkList = services.bookmarkList
		Task {
			_ = await MatchRetentionManager.pruneIfEnabled(
				settings: settings,
				accountManager: accountManager,
				bookmarkList: bookmarkList
			)
		}
		
		// make videos play audio even in silent mode
		do {
			try AVAudioSession.sharedInstance().setCategory(.playback)
		} catch {
			AppLogger.app.error("could not set audio session category: \(String(describing: error), privacy: .private)")
		}
	}
}

private struct SocialSceneLifecycleModifier: ViewModifier {
	let socialManager: SocialManager
	let accountManager: AccountManager
	let assetManager: AssetManager
	let notificationManager: StoreNotificationManager
	
	@Environment(\.scenePhase) private var scenePhase
	@ObservedObject private var activityManager = LiveMatchActivityManager.shared
	@State private var lastPhase: ScenePhase?
	@State private var backgroundSyncTask: Task<Void, Never>?
	@State private var backgroundTaskToken = BackgroundTaskToken()
	
	func body(content: Content) -> some View {
		content
			.onReceive(socialManager.$myPresence) { presence in
				let accountName = accountManager.activeAccount
					.flatMap { LocalDataProvider.shared.userManager.loadedObject(for: $0.id)?.gameName }
				LiveMatchActivityManager.shared.updateFromXMPPPresence(
					presence,
					assets: assetManager.assets,
					accountName: accountName
				)
			}
			.task(id: activityManager.isActivityActive) {
				guard activityManager.isActivityActive else { return }
				while !Task.isCancelled && activityManager.isActivityActive {
					if scenePhase != .background, let client = accountManager.activeAccount?.client {
						let accountName = LocalDataProvider.shared.userManager.loadedObject(for: client.userID)?.gameName
						await LiveMatchActivityManager.shared.syncFromClient(
							client,
							assets: assetManager.assets,
							presence: socialManager.myPresence,
							accountName: accountName
						)
					}
					try? await Task.sleep(nanoseconds: 2_000_000_000)
				}
			}
			.task(id: scenePhase) {
				let previous = lastPhase
				lastPhase = scenePhase
				if previous == nil {
					if scenePhase == .background {
						socialManager.handleDidEnterBackground()
						notificationManager.handleDidEnterBackground()
						startBackgroundGraceSync()
					}
					return
				}
				if scenePhase == .background {
					socialManager.handleDidEnterBackground()
					notificationManager.handleDidEnterBackground()
					startBackgroundGraceSync()
				} else if scenePhase == .active, previous != .active {
					stopBackgroundGraceSync()
					await notificationManager.refreshStatus()
					await socialManager.handleSceneActivation(using: accountManager.activeAccount?.client)
					if let client = accountManager.activeAccount?.client {
						let accountName = LocalDataProvider.shared.userManager.loadedObject(for: client.userID)?.gameName
						await LiveMatchActivityManager.shared.syncFromClient(
							client,
							assets: assetManager.assets,
							presence: socialManager.myPresence,
							accountName: accountName
						)
					}
				}
			}
	}
	
	private func startBackgroundGraceSync() {
		stopBackgroundGraceSync()
		guard activityManager.isActivityActive, accountManager.activeAccount?.client != nil else { return }
		
		let token = backgroundTaskToken
		let taskID = UIApplication.shared.beginBackgroundTask(withName: "LiveMatchActivitySync") {
			Task { @MainActor in
				token.endIfNeeded()
			}
		}
		guard taskID != .invalid else { return }
		token.set(taskID)
		
		backgroundSyncTask = Task { @MainActor in
			defer { token.endIfNeeded() }
			while !Task.isCancelled && activityManager.isActivityActive {
				if let client = accountManager.activeAccount?.client {
					let accountName = LocalDataProvider.shared.userManager.loadedObject(for: client.userID)?.gameName
					await LiveMatchActivityManager.shared.syncFromClient(
						client,
						assets: assetManager.assets,
						presence: socialManager.myPresence,
						accountName: accountName
					)
				}
				try? await Task.sleep(nanoseconds: 3_000_000_000)
			}
		}
	}
	
	private func stopBackgroundGraceSync() {
		backgroundSyncTask?.cancel()
		backgroundSyncTask = nil
		backgroundTaskToken.endIfNeeded()
	}
}

extension EnvironmentValues {
	var ownsProVersion: Bool {
		get { self[OwnsProVersionKey.self] }
		set { self[OwnsProVersionKey.self] = newValue }
	}
	
	var backupStores: BackupStores? {
		get { self[BackupStoresKey.self] }
		set { self[BackupStoresKey.self] = newValue }
	}
	
	var favoritesManagerRef: FavoritesManager? {
		get { self[FavoritesManagerRefKey.self] }
		set { self[FavoritesManagerRefKey.self] = newValue }
	}
	
	var progressTimelineStoreRef: ProgressTimelineStore? {
		get { self[ProgressTimelineStoreRefKey.self] }
		set { self[ProgressTimelineStoreRefKey.self] = newValue }
	}
	
	var shopHistoryStoreRef: ShopHistoryStore? {
		get { self[ShopHistoryStoreRefKey.self] }
		set { self[ShopHistoryStoreRefKey.self] = newValue }
	}
	
	var wishlistManagerRef: WishlistManager? {
		get { self[WishlistManagerRefKey.self] }
		set { self[WishlistManagerRefKey.self] = newValue }
	}
	
	var socialManagerRef: SocialManager? {
		get { self[SocialManagerRefKey.self] }
		set { self[SocialManagerRefKey.self] = newValue }
	}
	
	var accountManagerRef: AccountManager? {
		get { self[AccountManagerRefKey.self] }
		set { self[AccountManagerRefKey.self] = newValue }
	}
	
	private enum OwnsProVersionKey: EnvironmentKey {
		static let defaultValue = true
	}
	
	private enum BackupStoresKey: EnvironmentKey {
		static let defaultValue: BackupStores? = nil
	}
	
	private enum FavoritesManagerRefKey: EnvironmentKey {
		static let defaultValue: FavoritesManager? = nil
	}
	
	private enum ProgressTimelineStoreRefKey: EnvironmentKey {
		static let defaultValue: ProgressTimelineStore? = nil
	}
	
	private enum ShopHistoryStoreRefKey: EnvironmentKey {
		static let defaultValue: ShopHistoryStore? = nil
	}
	
	private enum WishlistManagerRefKey: EnvironmentKey {
		static let defaultValue: WishlistManager? = nil
	}
	
	private enum SocialManagerRefKey: EnvironmentKey {
		static let defaultValue: SocialManager? = nil
	}
	
	private enum AccountManagerRefKey: EnvironmentKey {
		static let defaultValue: AccountManager? = nil
	}
}
