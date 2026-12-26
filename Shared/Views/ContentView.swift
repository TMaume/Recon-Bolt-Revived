import ReconBoltWidgetCore
import SwiftUI
import Combine
import HandyOperators
import LocalAuthentication
import ValorantAPI
import WidgetKit

struct ContentView: View {
	@ObservedObject var accountManager: AccountManager
	let assetManager: AssetManager
	@ObservedObject var settings: AppSettings
	let store: InAppStore
	
	@Environment(\.backupStores) private var backupStores
	@Environment(\.scenePhase) private var scenePhase
	@Environment(\.appAccent) private var appAccent
	@Environment(\.socialManagerRef) private var socialManager
	@ObservedObject private var communityPromptManager = CommunitySupportPromptManager.shared
	
	private static let lastUsedTabKey = "ContentView.lastUsedTab"
	
	private let startupTab: Tab
	@State var tab: Tab
	@State private var hasLeftInitialColdStart = false
	
	@State private var deepLinkBox = DeepLinkHandlerBox()
	@State private var incomingBackupFile: IncomingBackupFile?
	@State private var isUnlocked = false
	@State private var isAuthenticating = false
	@State private var didAttemptUnlockSinceLock = false
	
	init(
		accountManager: AccountManager,
		assetManager: AssetManager,
		settings: AppSettings,
		store: InAppStore,
		tab explicitTab: Tab? = nil
	) {
		self._accountManager = ObservedObject(wrappedValue: accountManager)
		self.assetManager = assetManager
		self._settings = ObservedObject(wrappedValue: settings)
		self.store = store
		
		let initialTab: Tab
		if let explicitTab {
			initialTab = explicitTab
		} else {
			switch settings.startupTab {
			case .lastUsed:
				initialTab = UserDefaults.standard.string(forKey: Self.lastUsedTabKey)
					.flatMap(Tab.init(rawValue:)) ?? .career
			case .career: initialTab = .career
			case .live: initialTab = .live
			case .store: initialTab = .store
			case .reference: initialTab = .reference
			}
		}
		self.startupTab = initialTab
		_tab = State(initialValue: initialTab)
	}
	
	private final class DeepLinkHandlerBox {
		var handler: DeepLink.Handler?
	}
	
	private struct IncomingBackupFile: Identifiable {
		let id = UUID()
		let url: URL
	}
	
	var body: some View {
		TabView(selection: $tab) {
			onlineView {
				MatchListView(
					userID: $0,
					isRootCareerTab: true,
					isInitialTab: !hasLeftInitialColdStart && startupTab == .career
				)
			}
				.withToolbar()
				.tabItem { Label(
					String(localized: "Career", comment: "Top-Level Tab Title"),
					systemImage: "shield.lefthalf.filled"
				) }
				.tag(Tab.career)
			
			onlineView {
				LiveView(
					userID: $0,
					isTabActive: tab == .live,
					isInitialTab: !hasLeftInitialColdStart && startupTab == .live
				)
			}
				.withToolbar()
				.tabItem { Label(
					String(localized: "Live", comment: "Top-Level Tab Title"),
					systemImage: "bolt.fill"
				) }
				.tag(Tab.live)
			
			onlineView {
				StoreTabView(
					userID: $0,
					isTabActive: tab == .store,
					isInitialTab: !hasLeftInitialColdStart && startupTab == .store
				)
			}
				.withToolbar()
				.tabItem { Label(
					String(localized: "Store", comment: "Top-Level Tab Title"),
					systemImage: "bag.fill"
				) }
				.tag(Tab.store)
			
			ReferenceView()
				.withToolbar()
				.tabItem { Label(
					String(localized: "Hub", comment: "Top-Level Tab Title"),
					systemImage: "square.grid.2x2.fill"
				) }
				.tag(Tab.reference)
			
			SettingsView(accountManager: accountManager, assetManager: assetManager, settings: settings, store: store)
				.withToolbar()
				.tabItem { Label(
					String(localized: "Settings", comment: "Top-Level Tab Title"),
					systemImage: "gearshape.fill"
				) }
				.tag(Tab.settings)
		}
		.tint(settings.effectiveAccentColor)
		.modifier(LiquidGlassTabBarModifier())
		.task(id: accountManager.requiresAction) {
			if accountManager.requiresAction {
				tab = .settings
			}
		}
		.sheet(caching: $accountManager.multifactorPrompt) {
			MultifactorPromptView(prompt: $0, didSessionExpire: true)
		} onDismiss: {
			$0.completion(.failure(AccountManager.MultifactorPromptError.cancelled))
		}
		.withValorantLoadFunction(manager: accountManager)
		.withLoadErrorAlerts()
		.onSceneActivation {
			await assetManager.tryLoadAssets()
		}
		.readingDeepLinkHandler { deepLinkBox.handler = $0 }
		.environment(\.deepLink, handle(_:))
		.onOpenURL(perform: handle(_:))
		.sheet(item: $incomingBackupFile) { file in
			if let backupStores {
				NavigationStack {
					BackupImportView(stores: backupStores, initialURL: file.url)
				}
			}
		}
		.onChange(of: tab) { newTab in
			hasLeftInitialColdStart = true
			UserDefaults.standard.set(newTab.rawValue, forKey: Self.lastUsedTabKey)
			evaluateCommunityPrompt()
		}
		.onChange(of: accountManager.activeAccount?.id) { newID in
			hasLeftInitialColdStart = true
			StartupPreloadCache.shared.clear()
			if let newID {
				StartupPreloadCache.shared.scheduleIdlePreload(for: newID, excluding: tab)
				communityPromptManager.recordActiveSession(hasSignedInAccount: true)
			}
			evaluateCommunityPrompt()
		}
		.onAppear {
			consumeNotificationRouteIfNeeded()
			if let activeID = accountManager.activeAccount?.id, !hasLeftInitialColdStart {
				StartupPreloadCache.shared.scheduleIdlePreload(for: activeID, excluding: startupTab)
			}
			if settings.biometricLockEnabled && !isUnlocked && !didAttemptUnlockSinceLock {
				authenticateWithBiometrics()
			}
			evaluateCommunityPrompt()
		}
		.onReceive(StoreNotificationManager.shared.$pendingRoute.removeDuplicates().compactMap { $0 }) { _ in
			consumeNotificationRouteIfNeeded()
		}
		.onChange(of: scenePhase) { newPhase in
			if newPhase == .background {
				communityPromptManager.cancelScheduledPrompt()
				if settings.biometricLockEnabled {
					isUnlocked = false
					didAttemptUnlockSinceLock = false
				}
			} else if newPhase == .active {
				if settings.biometricLockEnabled && !isUnlocked && !didAttemptUnlockSinceLock {
					authenticateWithBiometrics()
				}
				communityPromptManager.recordActiveSession(hasSignedInAccount: accountManager.activeAccount != nil)
				evaluateCommunityPrompt()
			}
		}
		.onChange(of: isUnlocked) { unlocked in
			if unlocked {
				evaluateCommunityPrompt()
			} else {
				communityPromptManager.cancelScheduledPrompt()
			}
		}
		.overlay {
			if communityPromptManager.isPresented && (!settings.biometricLockEnabled || isUnlocked) {
				CommunitySupportPromptView(manager: communityPromptManager)
					.transition(.opacity.combined(with: .scale(scale: 0.94)))
					.zIndex(50)
			}
		}
		.animation(.spring(response: Double(0.3), dampingFraction: Double(0.84)), value: communityPromptManager.isPresented)
		.overlay {
			if settings.biometricLockEnabled && !isUnlocked {
				ZStack {
					Color.groupedBackground.ignoresSafeArea()
					
					RadialGradient(
						colors: [appAccent.opacity(Double(0.18)), .clear],
						center: .center,
						startRadius: 20,
						endRadius: 260
					)
					.ignoresSafeArea()
					
					VStack(spacing: 28) {
						Spacer()
						
						ZStack {
							Circle()
								.fill(appAccent.opacity(Double(0.12)))
								.frame(width: 112, height: 112)
							
							Circle()
								.strokeBorder(appAccent.opacity(Double(0.28)), lineWidth: 1)
								.frame(width: 112, height: 112)
							
							Image(systemName: "lock.shield.fill")
								.font(.system(size: 46, weight: .semibold))
								.foregroundStyle(.tint)
						}
						
						VStack(spacing: 8) {
							Text("RECON BOLT")
								.font(.caption.weight(.bold))
								.tracking(2.2)
								.foregroundStyle(.secondary)
							
							Text("Recon Bolt is Locked")
								.font(.title2.weight(.bold))
								.foregroundStyle(.primary)
							
							Text("Authenticate to access your Valorant stats and accounts.")
								.font(.subheadline)
								.foregroundStyle(.secondary)
								.multilineTextAlignment(.center)
								.padding(.horizontal, 12)
						}
						
						Spacer()
						
						Button {
							authenticateWithBiometrics()
						} label: {
							HStack(spacing: 10) {
								if isAuthenticating {
									ProgressView()
										.tint(.white)
								} else {
									Image(systemName: biometricIconName)
										.font(.headline)
								}
								Text("Unlock")
									.font(.headline.weight(.semibold))
							}
							.frame(maxWidth: .infinity)
							.padding(.vertical, 14)
						}
						.buttonStyle(.borderedProminent)
						.clipShape(Capsule())
						.disabled(isAuthenticating)
						.padding(.horizontal, 32)
						.padding(.bottom, 32)
					}
					.padding()
				}
				.transition(.opacity)
			}
		}
	}
	
	private var canAutoPresentCommunityPrompt: Bool {
		(tab == .career || tab == .store)
			&& accountManager.activeAccount != nil
			&& !accountManager.requiresAction
			&& accountManager.multifactorPrompt == nil
			&& incomingBackupFile == nil
			&& (!settings.biometricLockEnabled || isUnlocked)
			&& socialManager?.myPresence?.status != .inGame
			&& socialManager?.myPresence?.status != .pregame
	}
	
	private func evaluateCommunityPrompt() {
		if canAutoPresentCommunityPrompt {
			communityPromptManager.scheduleAutoPromptIfEligible { [self] in
				canAutoPresentCommunityPrompt
			}
		} else {
			communityPromptManager.cancelScheduledPrompt()
		}
	}
	
	private var biometricIconName: String {
		let context = LAContext()
		var error: NSError?
		guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else {
			return "lock.fill"
		}
		switch context.biometryType {
		case .touchID:
			return "touchid"
		case .faceID:
			return "faceid"
		default:
			return "lock.fill"
		}
	}
	
	private func authenticateWithBiometrics() {
		guard !isAuthenticating else { return }
		didAttemptUnlockSinceLock = true
		let context = LAContext()
		var error: NSError?
		guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
			isUnlocked = true
			return
		}
		isAuthenticating = true
		context.evaluatePolicy(
			.deviceOwnerAuthentication,
			localizedReason: String(localized: "Unlock Recon Bolt to access your Valorant stats and accounts.")
		) { success, _ in
			DispatchQueue.main.async {
				isAuthenticating = false
				if success {
					isUnlocked = true
				}
			}
		}
	}
	
	@ViewBuilder
	private func onlineView<Content: View>(
		@ViewBuilder content: @escaping (User.ID) -> Content
	) -> some View {
		UnwrappingView(
			value: accountManager.activeAccount,
			placeholder: "Not signed in!",
			placeholderIcon: "person.crop.circle.badge.exclamationmark"
		) { account in
			content(account.id)
				.id(account.id)
		}
	}
	
	func handle(_ url: URL) {
		AppLogger.deeplink.info("handling opened URL: \(url.absoluteString, privacy: .private)")
		if url.isFileURL, url.pathExtension.lowercased() == "rbbackup" {
			incomingBackupFile = IncomingBackupFile(url: url)
			return
		}
		do {
			if let widgetLink = try WidgetLink(from: url) {
				handle(widgetLink)
			}
		} catch {
			AppLogger.deeplink.error("could not decode opened url: \(url.absoluteString, privacy: .private)")
		}
	}
	
	func handle(_ link: WidgetLink) {
		guard #available(iOS 16.0, *) else { return }
		AppLogger.deeplink.info("handling widget link")
		
		if let kind = link.timelinesToReload {
			WidgetCenter.shared.reloadTimelines(ofKind: kind.rawValue)
		}
		
		if let user = link.account {
			do {
				try accountManager.setActive(user)
			} catch {
				AppLogger.auth.error("error setting account to \(user, privacy: .private) for widget link")
			}
		}
		
		switch link.destination {
		case .career, .lastMatch, .sessionRecap:
			tab = .career
		case .store:
			tab = .store
		case .live, .missions, .battlePass:
			tab = .live
		case .seasonGoal, .topAgents, .groupStats, .friends:
			tab = .reference
		case nil:
			break
		}
		
		handleWithDelay(.widget(link))
	}
	
	func handle(_ link: InAppLink) {
		switch link {
		case .storefront:
			tab = .settings
		case .store:
			tab = .store
		}
		
		handleWithDelay(.inApp(link))
	}
	
	private func consumeNotificationRouteIfNeeded() {
		guard let route = StoreNotificationManager.shared.consumePendingRoute() else { return }
		switch route.target {
		case .store:
			if let accountID = route.accountID,
			   accountManager.storedAccounts.contains(accountID) {
				try? accountManager.setActive(accountID)
			}
			handle(InAppLink.store(expandNightMarket: route.expandNightMarket))
		case .battlePass:
			handle(WidgetLink(account: route.accountID, destination: .battlePass))
		}
	}
	
	private func handleWithDelay(_ link: DeepLink) {
		// delay to give newly-displayed tabs time to propagate their preferences
		DispatchQueue.main.asyncAfter(deadline: .now() + 0.01) {
			deepLinkBox.handler?(link)
		}
	}
	
	enum Tab: String {
		case career
		case live
		case store
		case reference
		case settings
	}
}

private struct LiquidGlassTabBarModifier: ViewModifier {
	func body(content: Content) -> some View {
		if #available(iOS 26.0, *) {
			content
				.tabBarMinimizeBehavior(.never)
		} else {
			content
		}
	}
}

#if DEBUG
struct ContentView_Previews: PreviewProvider {
	static var previews: some View {
		Group {
			ContentView(accountManager: .mocked, assetManager: .forPreviews, settings: .init(), store: .init())
			ContentView(accountManager: .mocked, assetManager: .forPreviews, settings: .init(), store: .init(), tab: .live)
			ContentView(accountManager: .mocked, assetManager: .forPreviews, settings: .init(), store: .init(), tab: .reference)
			ContentView(accountManager: .init(), assetManager: .forPreviews, settings: .init(), store: .init())
		}
		.environmentObject(BookmarkList())
		.environmentObject(LoadoutPresetManager())
		.environmentObject(WishlistManager())
		.environmentObject(FavoritesManager())
		.environmentObject(ShopHistoryStore())
		.environmentObject(UsernameHistoryStore.shared)
		.environmentObject(PlayerSettingsSnapshotStore())
		.environmentObject(SavedCrosshairStore())
		.environmentObject(SeasonGoalStore())
		.environmentObject(ProgressTimelineStore())
		.environmentObject(SocialManager())
		.environmentObject(LineupsManager())
		.environmentObject(StoreNotificationManager.shared)
	}
}
#endif
