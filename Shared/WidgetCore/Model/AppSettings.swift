import Network
import SwiftUI
import UIKit
import ValorantAPI

public final class AppSettings: ObservableObject {
	public static let defaultAccentColor = Color(.displayP3, red: 0.940, green: 0.019, blue: 0.311)
	
	@AppStorage("AppSettings.theme")
	public var theme = Theme.system
	
	@AppStorage("AppSettings.customAccentColor")
	public var customAccentColorComponents = ""
	
	@AppStorage(WidgetAccentKeys.syncWithApp, store: .shared)
	public var syncWidgetAccentWithApp = true
	
	@AppStorage(WidgetAccentKeys.widgetCustomAccentColor, store: .shared)
	public var widgetCustomAccentColorComponents = ""
	
	public enum WidgetAccentKeys {
		public static let syncWithApp = "AppSettings.syncWidgetAccentWithApp"
		public static let widgetCustomAccentColor = "AppSettings.widgetCustomAccentColor"
		public static let sharedAppAccentColor = "AppSettings.sharedAppAccentColor"
	}
	
	public init() {
		syncAppAccentToSharedDefaults()
	}
	
	// Interface settings
	@AppStorage("LiveGameBox.shouldAutoShow")
	public var autoOpenMatchDetails = false
	
	@AppStorage("vibrateOnMatchFound")
	public var vibrateOnMatchFound = true
	
	@AppStorage(InterfaceKeys.hapticsEnabled)
	public var hapticsEnabled = true
	
	@AppStorage(InterfaceKeys.startupTab)
	public var startupTab: StartupTab = .lastUsed
	
	@AppStorage(InterfaceKeys.liveRefreshInterval)
	public var liveRefreshInterval: LiveRefreshInterval = .fast
	
	@AppStorage(InterfaceKeys.wifiOnlyAutoDownload)
	public var wifiOnlyAutoDownload = false
	
	@AppStorage(InterfaceKeys.defaultCareerMode)
	public var defaultCareerMode: DefaultCareerMode = .all
	
	@AppStorage(InterfaceKeys.excludeQuickModesFromStats)
	public var excludeQuickModesFromStats = false
	
	@AppStorage(InterfaceKeys.autoScoutLobby)
	public var autoScoutLobby = false
	
	// Privacy & Security settings
	@AppStorage(PrivacyKeys.biometricLockEnabled)
	public var biometricLockEnabled = false
	
	@AppStorage(PrivacyKeys.streamerMode)
	public var streamerMode = false {
		didSet { Self._cachedStreamerMode = streamerMode }
	}
	
	@AppStorage(LiveActivityKeys.enabled)
	public var enableLiveActivities = true
	
	@AppStorage(LiveActivityKeys.detailMode)
	public var liveActivityDetailMode: LiveActivityDetailMode = .full
	
	@AppStorage("MatchList.isCompact")
	public var isCompactListStyle = false
	
	@AppStorage("MatchList.autoDownload")
	public var autoDownloadMatches = true
	
	@AppStorage("UserLabel.canCopy")
	public var copyPlayerNames = true
	
	@AppStorage("Social.directProfileNavigation")
	public var openProfileDirectly = false
	
	@AppStorage("Social.sortOfflineByLastSeen")
	public var sortOfflineByLastSeen = true
	
	@AppStorage("Social.friendsSortOrder")
	public var friendsSortOrder: FriendsSortOrder = .defaultOrder
	
	// Sign-in settings
	@AppStorage("Login.clearCookiesOnLogin")
	public var clearWebSignInDataOnOpen = true
	
	// Auto-delete / Match retention settings
	@AppStorage("MatchRetention.maxAgeDays")
	public var matchRetentionDays: Int = 14
	
	@AppStorage("MatchRetention.keepsOwnMatches")
	public var keepsOwnMatches = true
	
	@AppStorage("MatchRetention.keepsBookmarkedMatches")
	public var keepsBookmarkedMatches = true
	
	@AppStorage("MatchRetention.keepsUnlinkedMatches")
	public var keepsUnlinkedMatches = false
	
	// Notification settings
	@AppStorage(NotificationKeys.shopRefresh)
	public var notifyShopRefresh = false
	
	@AppStorage(NotificationKeys.wishlistMatch)
	public var notifyWishlistMatch = false
	
	@AppStorage(NotificationKeys.wishlistAccessories)
	public var notifyWishlistAccessories = true
	
	@AppStorage(NotificationKeys.bundleLeavingSoon)
	public var notifyBundleLeavingSoon = false
	
	@AppStorage(NotificationKeys.nightMarket)
	public var notifyNightMarket = false
	
	@AppStorage(NotificationKeys.battlePassEndingSoon)
	public var notifyBattlePassEndingSoon = false
	
	@AppStorage(NotificationKeys.pinnedFriendsOnline)
	public var notifyPinnedFriendsOnline = false
	
	@AppStorage(NotificationKeys.leadTimeHours)
	public var notificationLeadTimeHours: Int = 24
	
	@AppStorage(NotificationKeys.allAccounts)
	public var notifyAllAccounts = true
	
	@AppStorage(NotificationKeys.quietHoursEnabled)
	public var quietHoursEnabled = false
	
	@AppStorage(NotificationKeys.quietHoursStartHour)
	public var quietHoursStartHour: Int = 23
	
	@AppStorage(NotificationKeys.quietHoursEndHour)
	public var quietHoursEndHour: Int = 8
	
	// Name history scoping settings
	@AppStorage(NameHistoryKeys.trackFriends)
	public var trackFriendNameHistory = true
	
	@AppStorage(NameHistoryKeys.trackParty)
	public var trackPartyNameHistory = true
	
	@AppStorage(NameHistoryKeys.trackOthers)
	public var trackOtherNameHistory = false
	
	public enum InterfaceKeys {
		public static let hapticsEnabled = "Interface.hapticsEnabled"
		public static let startupTab = "Interface.startupTab"
		public static let liveRefreshInterval = "Interface.liveRefreshInterval"
		public static let wifiOnlyAutoDownload = "Interface.wifiOnlyAutoDownload"
		public static let defaultCareerMode = "Interface.defaultCareerMode"
		public static let excludeQuickModesFromStats = "Interface.excludeQuickModesFromStats"
		public static let autoScoutLobby = "Interface.autoScoutLobby"
	}
	
	public enum PrivacyKeys {
		public static let biometricLockEnabled = "Privacy.biometricLockEnabled"
		public static let streamerMode = "Privacy.streamerMode"
	}
	
	public enum LiveActivityKeys {
		public static let enabled = "LiveActivities.enabled"
		public static let detailMode = "LiveActivities.detailMode"
	}
	
	public enum NameHistoryKeys {
		public static let trackFriends = "NameHistory.trackFriends"
		public static let trackParty = "NameHistory.trackParty"
		public static let trackOthers = "NameHistory.trackOthers"
	}
	
	public enum NotificationKeys {
		public static let shopRefresh = "Notifications.shopRefresh"
		public static let wishlistMatch = "Notifications.wishlistMatch"
		public static let wishlistAccessories = "Notifications.wishlistAccessories"
		public static let bundleLeavingSoon = "Notifications.bundleLeavingSoon"
		public static let nightMarket = "Notifications.nightMarket"
		public static let battlePassEndingSoon = "Notifications.battlePassEndingSoon"
		public static let pinnedFriendsOnline = "Notifications.pinnedFriendsOnline"
		public static let leadTimeHours = "Notifications.leadTimeHours"
		public static let allAccounts = "Notifications.allAccounts"
		public static let quietHoursEnabled = "Notifications.quietHoursEnabled"
		public static let quietHoursStartHour = "Notifications.quietHoursStartHour"
		public static let quietHoursEndHour = "Notifications.quietHoursEndHour"
	}
	
	public var anyStoreNotificationEnabled: Bool {
		notifyShopRefresh
			|| notifyWishlistMatch
			|| notifyBundleLeavingSoon
			|| notifyNightMarket
			|| notifyBattlePassEndingSoon
	}
	
	public var hasCustomAccentColor: Bool {
		!customAccentColorComponents.isEmpty
	}
	
	public var hasCustomWidgetAccentColor: Bool {
		!widgetCustomAccentColorComponents.isEmpty
	}
	
	private static let sRGBSpace = CGColorSpace(name: CGColorSpace.sRGB)
	
	private static func parseRGBComponents(_ raw: String) -> (Double, Double, Double)? {
		guard let firstComma = raw.firstIndex(of: ",") else { return nil }
		let afterFirst = raw.index(after: firstComma)
		guard let secondComma = raw[afterFirst...].firstIndex(of: ",") else { return nil }
		let afterSecond = raw.index(after: secondComma)
		guard !raw[afterSecond...].contains(","),
			  let r = Double(raw[..<firstComma]),
			  let g = Double(raw[afterFirst..<secondComma]),
			  let b = Double(raw[afterSecond...]) else {
			return nil
		}
		return (r, g, b)
	}
	
	public static func color(fromComponents raw: String) -> Color {
		guard let (r, g, b) = parseRGBComponents(raw) else {
			return defaultAccentColor
		}
		return strictSRGBColor(red: r, green: g, blue: b)
	}
	
	public var effectiveAccentColor: Color {
		Self.color(fromComponents: customAccentColorComponents)
	}
	
	public var effectiveWidgetAccentColor: Color {
		if syncWidgetAccentWithApp {
			return effectiveAccentColor
		}
		return Self.color(fromComponents: widgetCustomAccentColorComponents)
	}
	
	public static func resolvedWidgetAccentColor(defaults: UserDefaults = .shared) -> Color {
		let syncWithApp = defaults.object(forKey: WidgetAccentKeys.syncWithApp) as? Bool ?? true
		if syncWithApp {
			let raw = defaults.string(forKey: WidgetAccentKeys.sharedAppAccentColor)
				?? UserDefaults.standard.string(forKey: "AppSettings.customAccentColor")
				?? ""
			return color(fromComponents: raw)
		} else {
			let raw = defaults.string(forKey: WidgetAccentKeys.widgetCustomAccentColor) ?? ""
			return color(fromComponents: raw)
		}
	}
	
	public var accentColorBinding: Binding<Color> {
		Binding(
			get: {
				if self.hasCustomAccentColor {
					return self.effectiveAccentColor
				}
				let (r, g, b) = Self.clampedSRGBComponents(from: Self.defaultAccentColor)
				return Self.strictSRGBColor(red: r, green: g, blue: b)
			},
			set: { newValue in
				let (r, g, b) = Self.clampedSRGBComponents(from: newValue)
				let formatted = "\(r),\(g),\(b)"
				guard self.customAccentColorComponents != formatted else { return }
				self.customAccentColorComponents = formatted
			}
		)
	}
	
	private static func clampedSRGBComponents(from color: Color) -> (Double, Double, Double) {
		let cgColor = UIColor(color).cgColor
		if let srgbSpace = sRGBSpace,
		   let converted = cgColor.converted(to: srgbSpace, intent: .defaultIntent, options: nil),
		   let components = converted.components,
		   components.count >= 3
		{
			return (
				min(max(Double(components[0]), Double(0)), Double(1)),
				min(max(Double(components[1]), Double(0)), Double(1)),
				min(max(Double(components[2]), Double(0)), Double(1))
			)
		}
		var red: CGFloat = 0
		var green: CGFloat = 0
		var blue: CGFloat = 0
		var alpha: CGFloat = 0
		if UIColor(color).getRed(&red, green: &green, blue: &blue, alpha: &alpha) {
			return (
				min(max(Double(red), Double(0)), Double(1)),
				min(max(Double(green), Double(0)), Double(1)),
				min(max(Double(blue), Double(0)), Double(1))
			)
		}
		return (Double(1), Double(0), Double(0.311))
	}
	
	private static func strictSRGBColor(red: Double, green: Double, blue: Double) -> Color {
		let r = min(max(red, Double(0)), Double(1))
		let g = min(max(green, Double(0)), Double(1))
		let b = min(max(blue, Double(0)), Double(1))
		if let space = sRGBSpace,
		   let cgColor = CGColor(colorSpace: space, components: [CGFloat(r), CGFloat(g), CGFloat(b), 1])
		{
			return Color(cgColor: cgColor)
		}
		return Color(.sRGB, red: r, green: g, blue: b, opacity: 1)
	}
	
	public var pickerSelectedUIColor: UIColor {
		Self.pickerUIColor(from: hasCustomAccentColor ? effectiveAccentColor : Self.defaultAccentColor)
	}
	
	public var widgetPickerSelectedUIColor: UIColor {
		Self.pickerUIColor(from: hasCustomWidgetAccentColor ? Self.color(fromComponents: widgetCustomAccentColorComponents) : effectiveAccentColor)
	}
	
	private static func pickerUIColor(from baseColor: Color) -> UIColor {
		let (r, g, b) = clampedSRGBComponents(from: baseColor)
		if let space = sRGBSpace,
		   let cgColor = CGColor(colorSpace: space, components: [CGFloat(r), CGFloat(g), CGFloat(b), 1])
		{
			return UIColor(cgColor: cgColor)
		}
		return UIColor(red: CGFloat(r), green: CGFloat(g), blue: CGFloat(b), alpha: 1)
	}
	
	public var matchRetentionLabel: String {
		if matchRetentionDays <= 0 {
			return String(localized: "Off")
		}
		if matchRetentionDays == 1 {
			return String(localized: "1 Day")
		}
		return String(localized: "\(matchRetentionDays) Days")
	}
	
	@MainActor
	public static func applyGlobalTint(_ color: Color) {
		guard !RuntimeEnvironment.isWidgetExtension else { return }
		let uiColor = UIColor(color)
		UIView.appearance().tintColor = uiColor
		UITabBar.appearance().tintColor = uiColor
		UINavigationBar.appearance().tintColor = uiColor
		
		for scene in UIApplication.shared.connectedScenes {
			guard let windowScene = scene as? UIWindowScene else { continue }
			for window in windowScene.windows {
				window.tintColor = uiColor
				window.tintColorDidChange()
				if let root = window.rootViewController {
					applyTintRecursively(uiColor, to: root)
				}
			}
		}
	}
	
	@MainActor
	private static let originalTabBarSelectedImages = NSMapTable<UITabBarItem, UIImage>.weakToStrongObjects()
	
	@MainActor
	private static func applyTabBarTint(_ uiColor: UIColor, to tabBar: UITabBar) {
		tabBar.tintColor = uiColor
		
		let updateAppearance: (UITabBarAppearance) -> UITabBarAppearance = { base in
			let copy = base.copy()
			for itemAppearance in [
				copy.stackedLayoutAppearance,
				copy.inlineLayoutAppearance,
				copy.compactInlineLayoutAppearance,
			] {
				itemAppearance.selected.iconColor = uiColor
				var attrs = itemAppearance.selected.titleTextAttributes
				attrs[.foregroundColor] = uiColor
				itemAppearance.selected.titleTextAttributes = attrs
			}
			return copy
		}
		
		tabBar.standardAppearance = updateAppearance(tabBar.standardAppearance)
		if let scrollEdge = tabBar.scrollEdgeAppearance {
			tabBar.scrollEdgeAppearance = updateAppearance(scrollEdge)
		}
		
		// iOS 26 Liquid Glass caches the selected tab's rendered icon texture and ignores
		// tintColor / appearance updates until selectedImage is replaced with a new UIImage.
		if let items = tabBar.items {
			for item in items {
				let baseImage: UIImage?
				if let cached = originalTabBarSelectedImages.object(forKey: item) {
					baseImage = cached
				} else if let current = item.selectedImage ?? item.image {
					originalTabBarSelectedImages.setObject(current, forKey: item)
					baseImage = current
				} else {
					baseImage = nil
				}
				if let baseImage {
					let tinted = baseImage
						.withRenderingMode(.alwaysTemplate)
						.withTintColor(uiColor, renderingMode: .alwaysOriginal)
					item.selectedImage = tinted
				}
			}
		}
		
		UIView.performWithoutAnimation {
			tabBar.tintAdjustmentMode = .dimmed
			tabBar.tintAdjustmentMode = .normal
			tabBar.tintColorDidChange()
			tabBar.setNeedsLayout()
			tabBar.layoutIfNeeded()
		}
	}
	
	@MainActor
	private static func applyTintRecursively(_ uiColor: UIColor, to vc: UIViewController) {
		vc.viewIfLoaded?.tintColor = uiColor
		if let tabBarController = vc as? UITabBarController {
			applyTabBarTint(uiColor, to: tabBarController.tabBar)
		}
		if let navController = vc as? UINavigationController {
			navController.navigationBar.tintColor = uiColor
			UIView.performWithoutAnimation {
				navController.navigationBar.tintAdjustmentMode = .dimmed
				navController.navigationBar.tintAdjustmentMode = .normal
				navController.navigationBar.tintColorDidChange()
				navController.navigationBar.setNeedsLayout()
				navController.navigationBar.layoutIfNeeded()
			}
		}
		if let view = vc.viewIfLoaded {
			applyTabBarTintInSubviews(uiColor, in: view)
		}
		for child in vc.children {
			applyTintRecursively(uiColor, to: child)
		}
		if let presented = vc.presentedViewController {
			applyTintRecursively(uiColor, to: presented)
		}
	}
	
	@MainActor
	private static func applyTabBarTintInSubviews(_ uiColor: UIColor, in view: UIView) {
		if let tabBar = view as? UITabBar {
			applyTabBarTint(uiColor, to: tabBar)
			return
		}
		if let navBar = view as? UINavigationBar {
			navBar.tintColor = uiColor
			UIView.performWithoutAnimation {
				navBar.tintAdjustmentMode = .dimmed
				navBar.tintAdjustmentMode = .normal
				navBar.tintColorDidChange()
				navBar.setNeedsLayout()
			}
			return
		}
		for subview in view.subviews {
			applyTabBarTintInSubviews(uiColor, in: subview)
		}
	}
	
	private func syncAppAccentToSharedDefaults() {
		guard !RuntimeEnvironment.isWidgetExtension else { return }
		if UserDefaults.shared.string(forKey: WidgetAccentKeys.sharedAppAccentColor) != customAccentColorComponents {
			UserDefaults.shared.set(customAccentColorComponents, forKey: WidgetAccentKeys.sharedAppAccentColor)
		}
	}
	
	@MainActor
	public func setCustomAccentColor(_ uiColor: UIColor) {
		let (r, g, b) = Self.clampedSRGBComponents(from: Color(uiColor))
		let formatted = "\(r),\(g),\(b)"
		guard customAccentColorComponents != formatted else { return }
		customAccentColorComponents = formatted
		syncAppAccentToSharedDefaults()
	}
	
	@MainActor
	public func reloadAppForAccentChange() {
		syncAppAccentToSharedDefaults()
		let targetColor = effectiveAccentColor
		Self.applyGlobalTint(targetColor)
		DispatchQueue.main.async {
			Self.applyGlobalTint(targetColor)
		}
		if syncWidgetAccentWithApp {
			SharedAppGroup.reloadAllWidgets()
		}
	}
	
	@MainActor
	public func resetAccentColor() {
		if !customAccentColorComponents.isEmpty {
			customAccentColorComponents = ""
		}
		reloadAppForAccentChange()
	}
	
	@MainActor
	public func setSyncWidgetAccentWithApp(_ isSynced: Bool) {
		guard syncWidgetAccentWithApp != isSynced else { return }
		syncWidgetAccentWithApp = isSynced
		SharedAppGroup.reloadAllWidgets()
	}
	
	@MainActor
	public func setCustomWidgetAccentColor(_ uiColor: UIColor, reloadWidgets: Bool = true) {
		let (r, g, b) = Self.clampedSRGBComponents(from: Color(uiColor))
		let formatted = "\(r),\(g),\(b)"
		guard widgetCustomAccentColorComponents != formatted else { return }
		widgetCustomAccentColorComponents = formatted
		if reloadWidgets {
			SharedAppGroup.reloadAllWidgets()
		}
	}
	
	@MainActor
	public func resetWidgetAccentColor() {
		if !widgetCustomAccentColorComponents.isEmpty {
			widgetCustomAccentColorComponents = ""
		}
		SharedAppGroup.reloadAllWidgets()
	}
	
	@MainActor
	public func resetAll() {
		if theme != .system { theme = .system }
		if customAccentColorComponents != "" { customAccentColorComponents = "" }
		if syncWidgetAccentWithApp != true { syncWidgetAccentWithApp = true }
		if widgetCustomAccentColorComponents != "" { widgetCustomAccentColorComponents = "" }
		if autoOpenMatchDetails != false { autoOpenMatchDetails = false }
		if vibrateOnMatchFound != true { vibrateOnMatchFound = true }
		if hapticsEnabled != true { hapticsEnabled = true }
		if startupTab != .lastUsed { startupTab = .lastUsed }
		if liveRefreshInterval != .fast { liveRefreshInterval = .fast }
		if wifiOnlyAutoDownload != false { wifiOnlyAutoDownload = false }
		if defaultCareerMode != .all { defaultCareerMode = .all }
		if excludeQuickModesFromStats != false { excludeQuickModesFromStats = false }
		if autoScoutLobby != false { autoScoutLobby = false }
		if biometricLockEnabled != false { biometricLockEnabled = false }
		if streamerMode != false {
			streamerMode = false
		}
		Self._cachedStreamerMode = false
		if enableLiveActivities != true { enableLiveActivities = true }
		if isCompactListStyle != false { isCompactListStyle = false }
		if autoDownloadMatches != true { autoDownloadMatches = true }
		if copyPlayerNames != true { copyPlayerNames = true }
		if openProfileDirectly != false { openProfileDirectly = false }
		if sortOfflineByLastSeen != true { sortOfflineByLastSeen = true }
		if friendsSortOrder != .defaultOrder { friendsSortOrder = .defaultOrder }
		if clearWebSignInDataOnOpen != true { clearWebSignInDataOnOpen = true }
		if matchRetentionDays != 14 { matchRetentionDays = 14 }
		if keepsOwnMatches != true { keepsOwnMatches = true }
		if keepsBookmarkedMatches != true { keepsBookmarkedMatches = true }
		if keepsUnlinkedMatches != false { keepsUnlinkedMatches = false }
		if notifyShopRefresh != false { notifyShopRefresh = false }
		if notifyWishlistMatch != false { notifyWishlistMatch = false }
		if notifyBundleLeavingSoon != false { notifyBundleLeavingSoon = false }
		if notifyNightMarket != false { notifyNightMarket = false }
		if notifyBattlePassEndingSoon != false { notifyBattlePassEndingSoon = false }
		if notificationLeadTimeHours != 24 { notificationLeadTimeHours = 24 }
		if notifyAllAccounts != true { notifyAllAccounts = true }
		if quietHoursEnabled != false { quietHoursEnabled = false }
		if quietHoursStartHour != 23 { quietHoursStartHour = 23 }
		if quietHoursEndHour != 8 { quietHoursEndHour = 8 }
		if trackFriendNameHistory != true { trackFriendNameHistory = true }
		if trackPartyNameHistory != true { trackPartyNameHistory = true }
		if trackOtherNameHistory != false { trackOtherNameHistory = false }
		reloadAppForAccentChange()
		SharedAppGroup.reloadAllWidgets()
	}
	
	public struct BackupSnapshot: Codable, Equatable, Sendable {
		public var theme: Theme
		public var customAccentColorComponents: String
		public var syncWidgetAccentWithApp: Bool
		public var widgetCustomAccentColorComponents: String
		public var autoOpenMatchDetails: Bool
		public var vibrateOnMatchFound: Bool
		public var enableLiveActivities: Bool
		public var liveActivityDetailMode: LiveActivityDetailMode
		public var isCompactListStyle: Bool
		public var autoDownloadMatches: Bool
		public var copyPlayerNames: Bool
		public var openProfileDirectly: Bool
		public var sortOfflineByLastSeen: Bool
		public var friendsSortOrder: FriendsSortOrder
		public var clearWebSignInDataOnOpen: Bool
		public var matchRetentionDays: Int
		public var keepsOwnMatches: Bool
		public var keepsBookmarkedMatches: Bool
		public var keepsUnlinkedMatches: Bool
		public var notifyShopRefresh: Bool
		public var notifyWishlistMatch: Bool
		public var notifyWishlistAccessories: Bool
		public var notifyBundleLeavingSoon: Bool
		public var notifyNightMarket: Bool
		public var notifyBattlePassEndingSoon: Bool
		public var notifyPinnedFriendsOnline: Bool
		public var notificationLeadTimeHours: Int
		public var notifyAllAccounts: Bool
		public var quietHoursEnabled: Bool
		public var quietHoursStartHour: Int
		public var quietHoursEndHour: Int
		public var trackFriendNameHistory: Bool
		public var trackPartyNameHistory: Bool
		public var trackOtherNameHistory: Bool
		public var hapticsEnabled: Bool
		public var startupTab: StartupTab
		public var liveRefreshInterval: LiveRefreshInterval
		public var wifiOnlyAutoDownload: Bool
		public var defaultCareerMode: DefaultCareerMode
		public var excludeQuickModesFromStats: Bool
		public var autoScoutLobby: Bool
		public var biometricLockEnabled: Bool
		public var streamerMode: Bool
		
		public init(
			theme: Theme,
			customAccentColorComponents: String,
			syncWidgetAccentWithApp: Bool = true,
			widgetCustomAccentColorComponents: String = "",
			autoOpenMatchDetails: Bool,
			vibrateOnMatchFound: Bool,
			enableLiveActivities: Bool = true,
			liveActivityDetailMode: LiveActivityDetailMode = .full,
			isCompactListStyle: Bool,
			autoDownloadMatches: Bool,
			copyPlayerNames: Bool,
			openProfileDirectly: Bool,
			sortOfflineByLastSeen: Bool,
			friendsSortOrder: FriendsSortOrder,
			clearWebSignInDataOnOpen: Bool,
			matchRetentionDays: Int,
			keepsOwnMatches: Bool,
			keepsBookmarkedMatches: Bool,
			keepsUnlinkedMatches: Bool,
			notifyShopRefresh: Bool = false,
			notifyWishlistMatch: Bool = false,
			notifyWishlistAccessories: Bool = true,
			notifyBundleLeavingSoon: Bool = false,
			notifyNightMarket: Bool = false,
			notifyBattlePassEndingSoon: Bool = false,
			notifyPinnedFriendsOnline: Bool = false,
			notificationLeadTimeHours: Int = 24,
			notifyAllAccounts: Bool = true,
			quietHoursEnabled: Bool = false,
			quietHoursStartHour: Int = 23,
			quietHoursEndHour: Int = 8,
			trackFriendNameHistory: Bool = true,
			trackPartyNameHistory: Bool = true,
			trackOtherNameHistory: Bool = false,
			hapticsEnabled: Bool = true,
			startupTab: StartupTab = .lastUsed,
			liveRefreshInterval: LiveRefreshInterval = .fast,
			wifiOnlyAutoDownload: Bool = false,
			defaultCareerMode: DefaultCareerMode = .all,
			excludeQuickModesFromStats: Bool = false,
			autoScoutLobby: Bool = false,
			biometricLockEnabled: Bool = false,
			streamerMode: Bool = false
		) {
			self.theme = theme
			self.customAccentColorComponents = customAccentColorComponents
			self.syncWidgetAccentWithApp = syncWidgetAccentWithApp
			self.widgetCustomAccentColorComponents = widgetCustomAccentColorComponents
			self.autoOpenMatchDetails = autoOpenMatchDetails
			self.vibrateOnMatchFound = vibrateOnMatchFound
			self.enableLiveActivities = enableLiveActivities
			self.liveActivityDetailMode = liveActivityDetailMode
			self.isCompactListStyle = isCompactListStyle
			self.autoDownloadMatches = autoDownloadMatches
			self.copyPlayerNames = copyPlayerNames
			self.openProfileDirectly = openProfileDirectly
			self.sortOfflineByLastSeen = sortOfflineByLastSeen
			self.friendsSortOrder = friendsSortOrder
			self.clearWebSignInDataOnOpen = clearWebSignInDataOnOpen
			self.matchRetentionDays = matchRetentionDays
			self.keepsOwnMatches = keepsOwnMatches
			self.keepsBookmarkedMatches = keepsBookmarkedMatches
			self.keepsUnlinkedMatches = keepsUnlinkedMatches
			self.notifyShopRefresh = notifyShopRefresh
			self.notifyWishlistMatch = notifyWishlistMatch
			self.notifyWishlistAccessories = notifyWishlistAccessories
			self.notifyBundleLeavingSoon = notifyBundleLeavingSoon
			self.notifyNightMarket = notifyNightMarket
			self.notifyBattlePassEndingSoon = notifyBattlePassEndingSoon
			self.notifyPinnedFriendsOnline = notifyPinnedFriendsOnline
			self.notificationLeadTimeHours = notificationLeadTimeHours
			self.notifyAllAccounts = notifyAllAccounts
			self.quietHoursEnabled = quietHoursEnabled
			self.quietHoursStartHour = quietHoursStartHour
			self.quietHoursEndHour = quietHoursEndHour
			self.trackFriendNameHistory = trackFriendNameHistory
			self.trackPartyNameHistory = trackPartyNameHistory
			self.trackOtherNameHistory = trackOtherNameHistory
			self.hapticsEnabled = hapticsEnabled
			self.startupTab = startupTab
			self.liveRefreshInterval = liveRefreshInterval
			self.wifiOnlyAutoDownload = wifiOnlyAutoDownload
			self.defaultCareerMode = defaultCareerMode
			self.excludeQuickModesFromStats = excludeQuickModesFromStats
			self.autoScoutLobby = autoScoutLobby
			self.biometricLockEnabled = biometricLockEnabled
			self.streamerMode = streamerMode
		}
		
		public init(from decoder: Decoder) throws {
			let container = try decoder.container(keyedBy: CodingKeys.self)
			theme = try container.decode(Theme.self, forKey: .theme)
			customAccentColorComponents = try container.decode(String.self, forKey: .customAccentColorComponents)
			syncWidgetAccentWithApp = try container.decodeIfPresent(Bool.self, forKey: .syncWidgetAccentWithApp) ?? true
			widgetCustomAccentColorComponents = try container.decodeIfPresent(String.self, forKey: .widgetCustomAccentColorComponents) ?? ""
			autoOpenMatchDetails = try container.decode(Bool.self, forKey: .autoOpenMatchDetails)
			vibrateOnMatchFound = try container.decode(Bool.self, forKey: .vibrateOnMatchFound)
			enableLiveActivities = try container.decodeIfPresent(Bool.self, forKey: .enableLiveActivities) ?? true
			liveActivityDetailMode = try container.decodeIfPresent(LiveActivityDetailMode.self, forKey: .liveActivityDetailMode) ?? .full
			isCompactListStyle = try container.decode(Bool.self, forKey: .isCompactListStyle)
			autoDownloadMatches = try container.decode(Bool.self, forKey: .autoDownloadMatches)
			copyPlayerNames = try container.decode(Bool.self, forKey: .copyPlayerNames)
			openProfileDirectly = try container.decode(Bool.self, forKey: .openProfileDirectly)
			sortOfflineByLastSeen = try container.decode(Bool.self, forKey: .sortOfflineByLastSeen)
			friendsSortOrder = try container.decode(FriendsSortOrder.self, forKey: .friendsSortOrder)
			clearWebSignInDataOnOpen = try container.decode(Bool.self, forKey: .clearWebSignInDataOnOpen)
			matchRetentionDays = try container.decode(Int.self, forKey: .matchRetentionDays)
			keepsOwnMatches = try container.decode(Bool.self, forKey: .keepsOwnMatches)
			keepsBookmarkedMatches = try container.decode(Bool.self, forKey: .keepsBookmarkedMatches)
			keepsUnlinkedMatches = try container.decode(Bool.self, forKey: .keepsUnlinkedMatches)
			notifyShopRefresh = try container.decodeIfPresent(Bool.self, forKey: .notifyShopRefresh) ?? false
			notifyWishlistMatch = try container.decodeIfPresent(Bool.self, forKey: .notifyWishlistMatch) ?? false
			notifyWishlistAccessories = try container.decodeIfPresent(Bool.self, forKey: .notifyWishlistAccessories) ?? true
			notifyBundleLeavingSoon = try container.decodeIfPresent(Bool.self, forKey: .notifyBundleLeavingSoon) ?? false
			notifyNightMarket = try container.decodeIfPresent(Bool.self, forKey: .notifyNightMarket) ?? false
			notifyBattlePassEndingSoon = try container.decodeIfPresent(Bool.self, forKey: .notifyBattlePassEndingSoon) ?? false
			notifyPinnedFriendsOnline = try container.decodeIfPresent(Bool.self, forKey: .notifyPinnedFriendsOnline) ?? false
			notificationLeadTimeHours = try container.decodeIfPresent(Int.self, forKey: .notificationLeadTimeHours) ?? 24
			notifyAllAccounts = try container.decodeIfPresent(Bool.self, forKey: .notifyAllAccounts) ?? true
			quietHoursEnabled = try container.decodeIfPresent(Bool.self, forKey: .quietHoursEnabled) ?? false
			quietHoursStartHour = try container.decodeIfPresent(Int.self, forKey: .quietHoursStartHour) ?? 23
			quietHoursEndHour = try container.decodeIfPresent(Int.self, forKey: .quietHoursEndHour) ?? 8
			trackFriendNameHistory = try container.decodeIfPresent(Bool.self, forKey: .trackFriendNameHistory) ?? true
			trackPartyNameHistory = try container.decodeIfPresent(Bool.self, forKey: .trackPartyNameHistory) ?? true
			trackOtherNameHistory = try container.decodeIfPresent(Bool.self, forKey: .trackOtherNameHistory) ?? false
			hapticsEnabled = try container.decodeIfPresent(Bool.self, forKey: .hapticsEnabled) ?? true
			startupTab = try container.decodeIfPresent(StartupTab.self, forKey: .startupTab) ?? .lastUsed
			liveRefreshInterval = try container.decodeIfPresent(LiveRefreshInterval.self, forKey: .liveRefreshInterval) ?? .fast
			wifiOnlyAutoDownload = try container.decodeIfPresent(Bool.self, forKey: .wifiOnlyAutoDownload) ?? false
			defaultCareerMode = try container.decodeIfPresent(DefaultCareerMode.self, forKey: .defaultCareerMode) ?? .all
			excludeQuickModesFromStats = try container.decodeIfPresent(Bool.self, forKey: .excludeQuickModesFromStats) ?? false
			autoScoutLobby = try container.decodeIfPresent(Bool.self, forKey: .autoScoutLobby) ?? false
			biometricLockEnabled = try container.decodeIfPresent(Bool.self, forKey: .biometricLockEnabled) ?? false
			streamerMode = try container.decodeIfPresent(Bool.self, forKey: .streamerMode) ?? false
		}
	}
	
	public func exportSnapshot() -> BackupSnapshot {
		BackupSnapshot(
			theme: theme,
			customAccentColorComponents: customAccentColorComponents,
			syncWidgetAccentWithApp: syncWidgetAccentWithApp,
			widgetCustomAccentColorComponents: widgetCustomAccentColorComponents,
			autoOpenMatchDetails: autoOpenMatchDetails,
			vibrateOnMatchFound: vibrateOnMatchFound,
			enableLiveActivities: enableLiveActivities,
			liveActivityDetailMode: liveActivityDetailMode,
			isCompactListStyle: isCompactListStyle,
			autoDownloadMatches: autoDownloadMatches,
			copyPlayerNames: copyPlayerNames,
			openProfileDirectly: openProfileDirectly,
			sortOfflineByLastSeen: sortOfflineByLastSeen,
			friendsSortOrder: friendsSortOrder,
			clearWebSignInDataOnOpen: clearWebSignInDataOnOpen,
			matchRetentionDays: matchRetentionDays,
			keepsOwnMatches: keepsOwnMatches,
			keepsBookmarkedMatches: keepsBookmarkedMatches,
			keepsUnlinkedMatches: keepsUnlinkedMatches,
			notifyShopRefresh: notifyShopRefresh,
			notifyWishlistMatch: notifyWishlistMatch,
			notifyWishlistAccessories: notifyWishlistAccessories,
			notifyBundleLeavingSoon: notifyBundleLeavingSoon,
			notifyNightMarket: notifyNightMarket,
			notifyBattlePassEndingSoon: notifyBattlePassEndingSoon,
			notifyPinnedFriendsOnline: notifyPinnedFriendsOnline,
			notificationLeadTimeHours: notificationLeadTimeHours,
			notifyAllAccounts: notifyAllAccounts,
			quietHoursEnabled: quietHoursEnabled,
			quietHoursStartHour: quietHoursStartHour,
			quietHoursEndHour: quietHoursEndHour,
			trackFriendNameHistory: trackFriendNameHistory,
			trackPartyNameHistory: trackPartyNameHistory,
			trackOtherNameHistory: trackOtherNameHistory,
			hapticsEnabled: hapticsEnabled,
			startupTab: startupTab,
			liveRefreshInterval: liveRefreshInterval,
			wifiOnlyAutoDownload: wifiOnlyAutoDownload,
			defaultCareerMode: defaultCareerMode,
			excludeQuickModesFromStats: excludeQuickModesFromStats,
			autoScoutLobby: autoScoutLobby,
			biometricLockEnabled: biometricLockEnabled,
			streamerMode: streamerMode
		)
	}
	
	@MainActor
	public func applySnapshot(_ snapshot: BackupSnapshot) {
		let accentChanged = customAccentColorComponents != snapshot.customAccentColorComponents
		let widgetAccentChanged = syncWidgetAccentWithApp != snapshot.syncWidgetAccentWithApp
			|| widgetCustomAccentColorComponents != snapshot.widgetCustomAccentColorComponents
		if theme != snapshot.theme { theme = snapshot.theme }
		if customAccentColorComponents != snapshot.customAccentColorComponents {
			customAccentColorComponents = snapshot.customAccentColorComponents
		}
		if syncWidgetAccentWithApp != snapshot.syncWidgetAccentWithApp {
			syncWidgetAccentWithApp = snapshot.syncWidgetAccentWithApp
		}
		if widgetCustomAccentColorComponents != snapshot.widgetCustomAccentColorComponents {
			widgetCustomAccentColorComponents = snapshot.widgetCustomAccentColorComponents
		}
		if autoOpenMatchDetails != snapshot.autoOpenMatchDetails { autoOpenMatchDetails = snapshot.autoOpenMatchDetails }
		if vibrateOnMatchFound != snapshot.vibrateOnMatchFound { vibrateOnMatchFound = snapshot.vibrateOnMatchFound }
		if enableLiveActivities != snapshot.enableLiveActivities { enableLiveActivities = snapshot.enableLiveActivities }
		if liveActivityDetailMode != snapshot.liveActivityDetailMode {
			liveActivityDetailMode = snapshot.liveActivityDetailMode
		}
		if isCompactListStyle != snapshot.isCompactListStyle { isCompactListStyle = snapshot.isCompactListStyle }
		if autoDownloadMatches != snapshot.autoDownloadMatches { autoDownloadMatches = snapshot.autoDownloadMatches }
		if copyPlayerNames != snapshot.copyPlayerNames { copyPlayerNames = snapshot.copyPlayerNames }
		if openProfileDirectly != snapshot.openProfileDirectly { openProfileDirectly = snapshot.openProfileDirectly }
		if sortOfflineByLastSeen != snapshot.sortOfflineByLastSeen { sortOfflineByLastSeen = snapshot.sortOfflineByLastSeen }
		if friendsSortOrder != snapshot.friendsSortOrder { friendsSortOrder = snapshot.friendsSortOrder }
		if clearWebSignInDataOnOpen != snapshot.clearWebSignInDataOnOpen { clearWebSignInDataOnOpen = snapshot.clearWebSignInDataOnOpen }
		if matchRetentionDays != snapshot.matchRetentionDays { matchRetentionDays = snapshot.matchRetentionDays }
		if keepsOwnMatches != snapshot.keepsOwnMatches { keepsOwnMatches = snapshot.keepsOwnMatches }
		if keepsBookmarkedMatches != snapshot.keepsBookmarkedMatches { keepsBookmarkedMatches = snapshot.keepsBookmarkedMatches }
		if keepsUnlinkedMatches != snapshot.keepsUnlinkedMatches { keepsUnlinkedMatches = snapshot.keepsUnlinkedMatches }
		if notifyShopRefresh != snapshot.notifyShopRefresh { notifyShopRefresh = snapshot.notifyShopRefresh }
		if notifyWishlistMatch != snapshot.notifyWishlistMatch { notifyWishlistMatch = snapshot.notifyWishlistMatch }
		if notifyWishlistAccessories != snapshot.notifyWishlistAccessories {
			notifyWishlistAccessories = snapshot.notifyWishlistAccessories
		}
		if notifyBundleLeavingSoon != snapshot.notifyBundleLeavingSoon { notifyBundleLeavingSoon = snapshot.notifyBundleLeavingSoon }
		if notifyNightMarket != snapshot.notifyNightMarket { notifyNightMarket = snapshot.notifyNightMarket }
		if notifyBattlePassEndingSoon != snapshot.notifyBattlePassEndingSoon {
			notifyBattlePassEndingSoon = snapshot.notifyBattlePassEndingSoon
		}
		if notifyPinnedFriendsOnline != snapshot.notifyPinnedFriendsOnline {
			notifyPinnedFriendsOnline = snapshot.notifyPinnedFriendsOnline
		}
		if notificationLeadTimeHours != snapshot.notificationLeadTimeHours { notificationLeadTimeHours = snapshot.notificationLeadTimeHours }
		if notifyAllAccounts != snapshot.notifyAllAccounts { notifyAllAccounts = snapshot.notifyAllAccounts }
		if quietHoursEnabled != snapshot.quietHoursEnabled { quietHoursEnabled = snapshot.quietHoursEnabled }
		if quietHoursStartHour != snapshot.quietHoursStartHour { quietHoursStartHour = snapshot.quietHoursStartHour }
		if quietHoursEndHour != snapshot.quietHoursEndHour { quietHoursEndHour = snapshot.quietHoursEndHour }
		if trackFriendNameHistory != snapshot.trackFriendNameHistory { trackFriendNameHistory = snapshot.trackFriendNameHistory }
		if trackPartyNameHistory != snapshot.trackPartyNameHistory { trackPartyNameHistory = snapshot.trackPartyNameHistory }
		if trackOtherNameHistory != snapshot.trackOtherNameHistory { trackOtherNameHistory = snapshot.trackOtherNameHistory }
		if hapticsEnabled != snapshot.hapticsEnabled { hapticsEnabled = snapshot.hapticsEnabled }
		if startupTab != snapshot.startupTab { startupTab = snapshot.startupTab }
		if liveRefreshInterval != snapshot.liveRefreshInterval { liveRefreshInterval = snapshot.liveRefreshInterval }
		if wifiOnlyAutoDownload != snapshot.wifiOnlyAutoDownload { wifiOnlyAutoDownload = snapshot.wifiOnlyAutoDownload }
		if defaultCareerMode != snapshot.defaultCareerMode { defaultCareerMode = snapshot.defaultCareerMode }
		if excludeQuickModesFromStats != snapshot.excludeQuickModesFromStats {
			excludeQuickModesFromStats = snapshot.excludeQuickModesFromStats
		}
		if autoScoutLobby != snapshot.autoScoutLobby { autoScoutLobby = snapshot.autoScoutLobby }
		if biometricLockEnabled != snapshot.biometricLockEnabled { biometricLockEnabled = snapshot.biometricLockEnabled }
		if streamerMode != snapshot.streamerMode {
			streamerMode = snapshot.streamerMode
		}
		Self._cachedStreamerMode = snapshot.streamerMode
		if accentChanged {
			reloadAppForAccentChange()
		}
		if widgetAccentChanged {
			SharedAppGroup.reloadAllWidgets()
		}
	}
	
	public enum StartupTab: String, Hashable, Codable, CaseIterable, Identifiable, Sendable {
		case lastUsed
		case career
		case live
		case store
		case reference
		
		public var id: String { rawValue }
		
		public var label: String {
			switch self {
			case .lastUsed: return String(localized: "Last Used")
			case .career: return String(localized: "Career")
			case .live: return String(localized: "Live")
			case .store: return String(localized: "Store")
			case .reference: return String(localized: "Hub")
			}
		}
	}
	
	public enum LiveRefreshInterval: String, Hashable, Codable, CaseIterable, Identifiable, Sendable {
		case fast
		case normal
		case batterySaver
		case manual
		
		public var id: String { rawValue }
		
		public var seconds: TimeInterval? {
			switch self {
			case .fast: return 5
			case .normal: return 10
			case .batterySaver: return 25
			case .manual: return nil
			}
		}
		
		public var label: String {
			switch self {
			case .fast: return String(localized: "5s (Fast)")
			case .normal: return String(localized: "10s (Balanced)")
			case .batterySaver: return String(localized: "25s (Saver)")
			case .manual: return String(localized: "Manual Only")
			}
		}
	}
	
	public enum DefaultCareerMode: String, Hashable, Codable, CaseIterable, Identifiable, Sendable {
		case all
		case competitive
		case unrated
		
		public var id: String { rawValue }
		
		public var label: String {
			switch self {
			case .all: return String(localized: "All Modes")
			case .competitive: return String(localized: "Competitive")
			case .unrated: return String(localized: "Unrated")
			}
		}
	}
	
	public enum LiveActivityDetailMode: String, Hashable, Codable, CaseIterable, Identifiable, Sendable {
		case full
		case compact
		case scorePriority
		
		public var id: String { rawValue }
		
		public var label: String {
			switch self {
			case .full: return String(localized: "Full")
			case .compact: return String(localized: "Compact")
			case .scorePriority: return String(localized: "Score Priority")
			}
		}
	}
	
	public enum FriendsSortOrder: String, Hashable, Codable, CaseIterable, Sendable {
		case defaultOrder
		case alphabeticalAsc
		case alphabeticalDesc
		case lastSeen
		case rank
		case level
		
		public var title: String {
			switch self {
			case .defaultOrder: return String(localized: "Default")
			case .alphabeticalAsc: return String(localized: "Name (A–Z)")
			case .alphabeticalDesc: return String(localized: "Name (Z–A)")
			case .lastSeen: return String(localized: "Last Seen")
			case .rank: return String(localized: "Rank (Highest)")
			case .level: return String(localized: "Account Level")
			}
		}
		
		public var shortTitle: String {
			switch self {
			case .defaultOrder: return String(localized: "Default")
			case .alphabeticalAsc: return String(localized: "A–Z")
			case .alphabeticalDesc: return String(localized: "Z–A")
			case .lastSeen: return String(localized: "Last Seen")
			case .rank: return String(localized: "Rank")
			case .level: return String(localized: "Level")
			}
		}
		
		public var icon: String {
			switch self {
			case .defaultOrder: return "line.3.horizontal.decrease"
			case .alphabeticalAsc: return "textformat.abc"
			case .alphabeticalDesc: return "textformat.abc"
			case .lastSeen: return "clock.arrow.circlepath"
			case .rank: return "trophy"
			case .level: return "star.circle"
			}
		}
	}
	
	public enum Theme: String, Hashable, Codable, CaseIterable, Sendable {
		case system
		case light
		case dark
	}
}

public extension AppSettings.Theme {
	var colorScheme: ColorScheme? {
		switch self {
		case .system:
			return nil
		case .light:
			return .light
		case .dark:
			return .dark
		}
	}
}

public extension AppSettings {
	static var isHapticsEnabled: Bool {
		UserDefaults.standard.object(forKey: InterfaceKeys.hapticsEnabled) as? Bool ?? true
	}
	
	private static var _cachedStreamerMode: Bool = UserDefaults.standard.bool(forKey: PrivacyKeys.streamerMode)
	
	static var isStreamerModeEnabled: Bool {
		_cachedStreamerMode
	}
	
	static func shouldAutoDownloadMatches() -> Bool {
		if let autoDownload = UserDefaults.standard.object(forKey: "MatchList.autoDownload") as? Bool, !autoDownload {
			return false
		}
		if UserDefaults.standard.bool(forKey: InterfaceKeys.wifiOnlyAutoDownload) {
			return NetworkPathState.shared.isOnWiFi
		}
		return true
	}
	
	static let quickModeQueues: Set<QueueID> = [
		.swiftplay,
		.spikeRush,
		.deathmatch,
		.escalation,
		.snowballFight,
		.replication,
		.teamDeathmatch,
		.gauntlet,
		.knockout,
		.allRandomOneSite,
		.retake,
		.skirmish2v2,
		.skirmishAscension1v1,
		.skirmishAscension2v2,
	]
}

@MainActor
public enum AppHaptics {
	public static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
		guard AppSettings.isHapticsEnabled else { return }
		UIImpactFeedbackGenerator(style: style).impactOccurred()
	}
	
	public static func notification(_ type: UINotificationFeedbackGenerator.FeedbackType) {
		guard AppSettings.isHapticsEnabled else { return }
		UINotificationFeedbackGenerator().notificationOccurred(type)
	}
	
	public static func selection() {
		guard AppSettings.isHapticsEnabled else { return }
		UISelectionFeedbackGenerator().selectionChanged()
	}
}

public final class NetworkPathState: @unchecked Sendable {
	public static let shared = NetworkPathState()
	
	private let monitor = NWPathMonitor()
	private let queue = DispatchQueue(label: "com.dtl21.Recon-Bolt.network-path", qos: .utility)
	private let lock = NSLock()
	private var _isOnWiFi = true
	
	public var isOnWiFi: Bool {
		lock.lock()
		defer { lock.unlock() }
		return _isOnWiFi
	}
	
	private init() {
		monitor.pathUpdateHandler = { [weak self] path in
			let wifi = path.status == .satisfied && path.usesInterfaceType(.wifi) && !path.isExpensive
			guard let self else { return }
			self.lock.lock()
			self._isOnWiFi = wifi
			self.lock.unlock()
		}
		monitor.start(queue: queue)
	}
}
