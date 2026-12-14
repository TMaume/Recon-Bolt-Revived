import Foundation
@preconcurrency import ValorantAPI

// MARK: - Interactive Widget State

public enum TopAgentWidgetSort: String, CaseIterable, Codable, Sendable {
	case mastery
	case winRate
	case kd
	case matches
	
	public var label: String {
		switch self {
		case .mastery: return "Mastery"
		case .winRate: return "Win Rate"
		case .kd: return "K/D"
		case .matches: return "Matches"
		}
	}
	
	public var shortLabel: String {
		switch self {
		case .mastery: return "LVL"
		case .winRate: return "WR"
		case .kd: return "K/D"
		case .matches: return "GAMES"
		}
	}
	
	public var next: TopAgentWidgetSort {
		let all = Self.allCases
		guard let idx = all.firstIndex(of: self) else { return .mastery }
		return all[(idx + 1) % all.count]
	}
}

public enum WidgetInteractiveState {
	private static let defaults = SharedAppGroup.userDefaults
	
	private static func lastMatchKey(scope: String) -> String {
		"WidgetInteractive.lastMatchIndex.\(scope)"
	}
	
	private static func topAgentSortKey(scope: String) -> String {
		"WidgetInteractive.topAgentSort.\(scope)"
	}
	
	private static func lastInteractionKey(scope: String) -> String {
		"WidgetInteractive.lastInteraction.\(scope)"
	}
	
	public static func markInteracted(for scope: String) {
		defaults.set(Date().timeIntervalSince1970, forKey: lastInteractionKey(scope: scope))
	}
	
	public static func clearRecentInteraction(for scope: String) {
		defaults.removeObject(forKey: lastInteractionKey(scope: scope))
	}
	
	public static func clearAllStoreRecentInteractions() {
		for key in defaults.dictionaryRepresentation().keys where key.hasPrefix("WidgetInteractive.lastInteraction.store.") {
			defaults.removeObject(forKey: key)
		}
	}
	
	public static func wasRecentlyInteracted(for scope: String, within seconds: TimeInterval = 12) -> Bool {
		let ts = defaults.double(forKey: lastInteractionKey(scope: scope))
		guard ts > 0 else { return false }
		let age = Date().timeIntervalSince1970 - ts
		return age >= 0 && age <= seconds
	}
	
	public static func lastMatchIndex(for scope: String) -> Int {
		max(0, defaults.integer(forKey: lastMatchKey(scope: scope)))
	}
	
	@discardableResult
	public static func stepLastMatchIndex(for scope: String, delta: Int, count: Int) -> Int {
		guard count > 0 else {
			defaults.set(0, forKey: lastMatchKey(scope: scope))
			return 0
		}
		let current = min(max(0, lastMatchIndex(for: scope)), count - 1)
		let next = (current + delta % count + count) % count
		defaults.set(next, forKey: lastMatchKey(scope: scope))
		markInteracted(for: "lastMatch.\(scope)")
		return next
	}
	
	public static func topAgentSort(for scope: String) -> TopAgentWidgetSort {
		guard let raw = defaults.string(forKey: topAgentSortKey(scope: scope)),
			  let sort = TopAgentWidgetSort(rawValue: raw) else {
			return .mastery
		}
		return sort
	}
	
	@discardableResult
	public static func cycleTopAgentSort(for scope: String) -> TopAgentWidgetSort {
		let next = topAgentSort(for: scope).next
		defaults.set(next.rawValue, forKey: topAgentSortKey(scope: scope))
		markInteracted(for: "topAgent.\(scope)")
		return next
	}
	
	private static func storeAccessoryPageKey(scope: String) -> String {
		"WidgetInteractive.storeAccessoryPage.\(scope)"
	}
	
	public static func storeAccessoryPage(for scope: String) -> Int {
		max(0, defaults.integer(forKey: storeAccessoryPageKey(scope: scope))) % 2
	}
	
	@discardableResult
	public static func toggleStoreAccessoryPage(for scope: String) -> Int {
		let next = (storeAccessoryPage(for: scope) + 1) % 2
		defaults.set(next, forKey: storeAccessoryPageKey(scope: scope))
		markInteracted(for: "store.\(scope)")
		return next
	}
}

// MARK: - Interactive Widget Actions

public enum WidgetInteractiveActions {
	@discardableResult
	public static func toggleStoreSkinWishlist(skinID: WeaponSkin.ID, accountID: User.ID?) async -> Bool {
		var entries = await LocalJSONStore.loadAsync([WishlistEntry].self, from: WishlistManager.storageFilename) ?? []
		let isNowWishlisted: Bool
		if entries.contains(where: { $0.kind == .skin && $0.skinID == skinID }) {
			entries.removeAll { $0.kind == .skin && $0.skinID == skinID }
			isNowWishlisted = false
		} else {
			entries.insert(WishlistEntry(skinID: skinID), at: 0)
			isNowWishlisted = true
		}
		await LocalJSONStore.saveAndWait(entries, to: WishlistManager.storageFilename)
		
		let resolvedAccountID: User.ID? = await {
			if let accountID { return accountID }
			return await MainActor.run { AccountManager().activeAccount?.session.userID }
		}()
		
		if let snapshot = await WidgetSnapshotStore.loadStore(for: resolvedAccountID) {
			var updated = snapshot
			updated.skins = snapshot.skins.map { skin in
				var copy = skin
				if copy.skinID == skinID {
					copy.isWishlisted = isNowWishlisted
				}
				return copy
			}
			await LocalJSONStore.saveAndWait(
				updated,
				to: "widget-snapshots/store_\(updated.accountID?.rawID.description ?? "active").json"
			)
			WidgetInteractiveState.markInteracted(for: "store.\(updated.accountID?.rawID.description ?? "active")")
		}
		SharedAppGroup.reloadWidget(.viewStore, allowFromExtension: true)
		return isNowWishlisted
	}
}
