import Foundation
import AppIntents
import WidgetKit
import ValorantAPI
import ReconBoltCore

@available(iOS 17.0, *)
struct StepLastMatchIntent: AppIntent {
	static var title: LocalizedStringResource = "Switch Match"
	static var description = IntentDescription("Step backward or forward through recent matches in the Last Match widget.")
	static var isDiscoverable: Bool = false
	
	@Parameter(title: "Delta")
	var delta: Int
	
	@Parameter(title: "Match Count")
	var matchCount: Int
	
	@Parameter(title: "Account Scope")
	var accountScope: String
	
	init() {
		self.delta = 1
		self.matchCount = 5
		self.accountScope = "active"
	}
	
	init(delta: Int, matchCount: Int, accountScope: String) {
		self.delta = delta
		self.matchCount = matchCount
		self.accountScope = accountScope
	}
	
	func perform() async throws -> some IntentResult {
		WidgetInteractiveState.stepLastMatchIndex(for: accountScope, delta: delta, count: matchCount)
		WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.viewLastMatch.rawValue)
		return .result()
	}
}

@available(iOS 17.0, *)
struct CycleTopAgentSortIntent: AppIntent {
	static var title: LocalizedStringResource = "Cycle Top Agent Sort"
	static var description = IntentDescription("Cycle between Mastery, Win Rate, K/D, and Matches in the Top Agents widget.")
	static var isDiscoverable: Bool = false
	
	@Parameter(title: "Account Scope")
	var accountScope: String
	
	init() {
		self.accountScope = "active"
	}
	
	init(accountScope: String) {
		self.accountScope = accountScope
	}
	
	func perform() async throws -> some IntentResult {
		WidgetInteractiveState.cycleTopAgentSort(for: accountScope)
		WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.viewTopAgent.rawValue)
		return .result()
	}
}

@available(iOS 17.0, *)
struct ToggleStoreWishlistIntent: AppIntent {
	static var title: LocalizedStringResource = "Toggle Skin Wishlist"
	static var description = IntentDescription("Add or remove a daily shop skin from your Recon Bolt wishlist.")
	static var isDiscoverable: Bool = false
	
	@Parameter(title: "Skin ID")
	var skinID: String
	
	@Parameter(title: "Account ID")
	var accountID: String
	
	init() {
		self.skinID = ""
		self.accountID = ""
	}
	
	init(skinID: String, accountID: String) {
		self.skinID = skinID
		self.accountID = accountID
	}
	
	func perform() async throws -> some IntentResult {
		if let resolvedSkinID = WeaponSkin.ID(skinID) {
			let resolvedAccountID = accountID.isEmpty ? nil : User.ID(accountID)
			await WidgetInteractiveActions.toggleStoreSkinWishlist(skinID: resolvedSkinID, accountID: resolvedAccountID)
		}
		return .result()
	}
}

@available(iOS 17.0, *)
struct RefreshReconWidgetIntent: AppIntent {
	static var title: LocalizedStringResource = "Refresh Widget"
	static var description = IntentDescription("Reload a Recon Bolt widget timeline.")
	static var isDiscoverable: Bool = false
	
	@Parameter(title: "Widget Kind")
	var widgetKind: String
	
	init() {
		self.widgetKind = WidgetKind.viewFriends.rawValue
	}
	
	init(kind: WidgetKind) {
		self.widgetKind = kind.rawValue
	}
	
	func perform() async throws -> some IntentResult {
		WidgetCenter.shared.reloadTimelines(ofKind: widgetKind)
		return .result()
	}
}
