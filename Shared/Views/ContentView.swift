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
	let settings: AppSettings
	let store: InAppStore
	
	@Environment(\.backupStores) private var backupStores
	@Environment(\.scenePhase) private var scenePhase
	
	@SceneStorage("tab")
	var tab = Tab.career
	
	@State private var deepLinkBox = DeepLinkHandlerBox()
	@State private var incomingBackupFile: IncomingBackupFile?
	@State private var didApplyStartupTab = false
	@State private var isUnlocked = false
	@State private var isAuthenticating = false
	
	private final class DeepLinkHandlerBox {
		var handler: DeepLink.Handler?
	}
	
	private struct IncomingBackupFile: Identifiable {
		let id = UUID()
		let url: URL
	}
	
	var body: some View {
		TabView(selection: $tab) {
			onlineView { MatchListView(userID: $0, isRootCareerTab: true) }
				.withToolbar()
				.tabItem { Label(
					String(localized: "Career", comment: "Top-Level Tab Title"),
					systemImage: "shield.lefthalf.filled"
				) }
				.tag(Tab.career)
			
			onlineView { LiveView(userID: $0, isTabActive: tab == .live) }
				.withToolbar()
				.tabItem { Label(
					String(localized: "Live", comment: "Top-Level Tab Title"),
					systemImage: "bolt.fill"
				) }
				.tag(Tab.live)
			
			onlineView { StoreTabView(userID: $0, isTabActive: tab == .store) }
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
		.onAppear {
			if !didApplyStartupTab {
				didApplyStartupTab = true
				switch settings.startupTab {
				case .lastUsed: break
				case .career: tab = .career
				case .live: tab = .live
				case .store: tab = .store
				case .reference: tab = .reference
				}
			}
			consumeNotificationRouteIfNeeded()
			if settings.biometricLockEnabled && !isUnlocked {
				authenticateWithBiometrics()
			}
		}
		.onReceive(StoreNotificationManager.shared.$pendingRoute.removeDuplicates().compactMap { $0 }) { _ in
			consumeNotificationRouteIfNeeded()
		}
		.onChange(of: scenePhase) { newPhase in
			if newPhase == .background && settings.biometricLockEnabled {
				isUnlocked = false
			} else if newPhase == .active && settings.biometricLockEnabled && !isUnlocked {
				authenticateWithBiometrics()
			}
		}
		.overlay {
			if settings.biometricLockEnabled && !isUnlocked {
				ZStack {
					Color.groupedBackground.ignoresSafeArea()
					VStack(spacing: 20) {
						Image(systemName: "lock.shield.fill")
							.font(.system(size: 52))
							.foregroundStyle(.tint)
						Text("Recon Bolt is Locked")
							.font(.title2.weight(.semibold))
						Button {
							authenticateWithBiometrics()
						} label: {
							Label("Unlock", systemImage: "faceid")
								.font(.headline)
								.padding(.horizontal, 24)
								.padding(.vertical, 12)
						}
						.buttonStyle(.borderedProminent)
						.disabled(isAuthenticating)
					}
					.padding()
				}
			}
		}
	}
	
	private func authenticateWithBiometrics() {
		guard !isAuthenticating else { return }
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
