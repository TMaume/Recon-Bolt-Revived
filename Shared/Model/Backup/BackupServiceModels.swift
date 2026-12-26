import ReconBoltWidgetCore
import Foundation
import CryptoKit
import ValorantAPI

@MainActor
struct BackupStores {
	let accountManager: AccountManager
	let bookmarkList: BookmarkList
	let settings: AppSettings
	let loadoutPresetManager: LoadoutPresetManager
	let wishlistManager: WishlistManager
	let shopHistoryStore: ShopHistoryStore
	let usernameHistoryStore: UsernameHistoryStore
	let playerSettingsSnapshotStore: PlayerSettingsSnapshotStore
	let seasonGoalStore: SeasonGoalStore
	let progressTimelineStore: ProgressTimelineStore
	let socialManager: SocialManager
	let lineupsManager: LineupsManager
}

enum BackupPlayerDisplayGroup: Int, CaseIterable, Identifiable, Comparable, Hashable, Sendable {
	case account = 0
	case bookmark = 1
	case friend = 2
	case cached = 3
	
	var id: Int { rawValue }
	
	var sectionTitle: String {
		switch self {
		case .account: return String(localized: "My Accounts")
		case .bookmark: return String(localized: "Bookmarked Players")
		case .friend: return String(localized: "Friends")
		case .cached: return String(localized: "Other Cached Players")
		}
	}
	
	func showMoreLabel(count: Int) -> String {
		switch self {
		case .account:
			return count == 1 ? String(localized: "Show 1 account") : String(localized: "Show \(count) accounts")
		case .bookmark:
			return count == 1 ? String(localized: "Show 1 bookmark") : String(localized: "Show \(count) bookmarks")
		case .friend:
			return count == 1 ? String(localized: "Show 1 friend") : String(localized: "Show \(count) friends")
		case .cached:
			return count == 1 ? String(localized: "Show 1 other player") : String(localized: "Show \(count) other players")
		}
	}
	
	var icon: String {
		switch self {
		case .account: return "person.crop.circle"
		case .bookmark: return "bookmark"
		case .friend: return "person.2.fill"
		case .cached: return "person.2"
		}
	}
	
	static func < (lhs: Self, rhs: Self) -> Bool {
		lhs.rawValue < rhs.rawValue
	}
}

enum BackupSavedPlayerSelection: Equatable {
	case all
	case specific(Set<User.ID>)
}

enum BackupPlayerSelectionStore {
	private static let modeKey = "BackupExport.savedPlayerSelectionMode.v1"
	private static let idsKey = "BackupExport.savedSelectedPlayerIDs.v1"
	
	static func load() -> BackupSavedPlayerSelection? {
		let defaults = UserDefaults.standard
		guard let mode = defaults.string(forKey: modeKey) else {
			return nil
		}
		switch mode {
		case "all":
			return .all
		case "specific":
			let rawIDs = defaults.stringArray(forKey: idsKey) ?? []
			let ids = Set(rawIDs.compactMap { User.ID($0) })
			return .specific(ids)
		default:
			return nil
		}
	}
	
	static func save(_ selection: BackupSavedPlayerSelection) {
		let defaults = UserDefaults.standard
		switch selection {
		case .all:
			defaults.set("all", forKey: modeKey)
			defaults.removeObject(forKey: idsKey)
		case .specific(let ids):
			defaults.set("specific", forKey: modeKey)
			defaults.set(ids.map(\.description).sorted(), forKey: idsKey)
		}
	}
	
	static func clear() {
		let defaults = UserDefaults.standard
		defaults.removeObject(forKey: modeKey)
		defaults.removeObject(forKey: idsKey)
	}
	
	static func resolvedSelection(within availableIDs: Set<User.ID>) -> Set<User.ID>? {
		guard let saved = load() else { return nil }
		switch saved {
		case .all:
			return availableIDs
		case .specific(let ids):
			if ids.isEmpty {
				return []
			}
			let matched = ids.intersection(availableIDs)
			return matched.isEmpty ? nil : matched
		}
	}
}

struct BackupModuleStats: Equatable, Sendable {
	let count: Int
	let bytes: Int64?
	
	// swiftlint:disable:next empty_count
	var isEmpty: Bool { count == 0 }
}

struct BackupSelectablePlayer: Identifiable, Hashable {
	var id: User.ID
	var gameName: String
	var tagLine: String
	var role: BackupPlayerSummary.Role
	var isFriend: Bool
	var matchCount: Int
	var estimatedBytes: Int64?
	
	let displayName: String
	let searchText: String
	let formattedSubtitle: String
	
	var displayGroup: BackupPlayerDisplayGroup {
		switch role {
		case .account: return .account
		case .bookmark: return .bookmark
		case .cached: return isFriend ? .friend : .cached
		}
	}
	
	init(
		id: User.ID,
		gameName: String,
		tagLine: String,
		role: BackupPlayerSummary.Role,
		isFriend: Bool = false,
		matchCount: Int,
		estimatedBytes: Int64?,
		byteFormatter: ByteCountFormatter? = nil
	) {
		self.id = id
		self.gameName = gameName
		self.tagLine = tagLine
		self.role = role
		self.isFriend = isFriend
		self.matchCount = matchCount
		self.estimatedBytes = estimatedBytes
		
		let resolvedDisplayName: String
		if !gameName.isEmpty {
			resolvedDisplayName = tagLine.isEmpty ? gameName : "\(gameName) #\(tagLine)"
		} else {
			resolvedDisplayName = String(id.description.prefix(8)) + "…"
		}
		self.displayName = resolvedDisplayName
		self.searchText = "\(resolvedDisplayName)\n\(id.description)"
			.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
		
		let matchLabel = matchCount == 1
			? String(localized: "1 match")
			: String(localized: "\(matchCount) matches")
		if let estimatedBytes, estimatedBytes > 0 {
			let formatter = byteFormatter ?? Self.makeByteFormatter()
			let formattedBytes = formatter.string(fromByteCount: estimatedBytes)
			self.formattedSubtitle = String(localized: "\(matchLabel) • \(formattedBytes)")
		} else {
			self.formattedSubtitle = matchLabel
		}
	}
	
	static func makeByteFormatter() -> ByteCountFormatter {
		let formatter = ByteCountFormatter()
		formatter.countStyle = .file
		return formatter
	}
	
	func toSummary() -> BackupPlayerSummary {
		BackupPlayerSummary(
			id: id,
			gameName: gameName,
			tagLine: tagLine,
			role: role,
			matchCount: matchCount
		)
	}
}

enum BackupMatchSplitMode: String, CaseIterable, Identifiable, Hashable, Sendable {
	case none = "Single File"
	case monthly = "By Month"
	case weekly = "By Week"
	
	var id: String { rawValue }
	
	var localizedTitle: String {
		switch self {
		case .none: return String(localized: "Single File")
		case .monthly: return String(localized: "By Month")
		case .weekly: return String(localized: "By Week")
		}
	}
}

struct BackupMatchPeriodBucket: Identifiable, Hashable {
	let id: String
	let displayTitle: String
	let shortFilenameTag: String
	let sortDate: Date
	let matchIDs: Set<Match.ID>
	let rawBytes: Int64
	let estimatedArchiveBytes: Int64
	let subtitleText: String
	
	var matchCount: Int { matchIDs.count }
}

struct BackupSplitRecommendation: Equatable, Sendable {
	let recommendedMode: BackupMatchSplitMode
	let totalMatchRawBytes: Int64
	let largestMonthlyRawBytes: Int64
	let largestWeeklyRawBytes: Int64
	let monthlyBucketCount: Int
	let weeklyBucketCount: Int
	let reason: String
}

struct BackupExportPart: Identifiable, Hashable, Sendable {
	let id = UUID()
	let fileURL: URL
	let byteCount: Int64
	let label: String
	let moduleCount: Int
	let itemCount: Int
}

struct BackupInventory {
	var players: [BackupSelectablePlayer] = []
	var matchIDsByPlayer: [User.ID: Set<Match.ID>] = [:]
	var matchListSizes: [User.ID: Int64] = [:]
	var allCachedMatchDetailIDs: Set<Match.ID> = []
	var matchDetailSizes: [Match.ID: Int64] = [:]
	var matchDatesByID: [Match.ID: Date] = [:]
	var careerIDs: Set<User.ID> = []
	var careerSizes: [User.ID: Int64] = [:]
	var userIDs: Set<User.ID> = []
	var userSizes: [User.ID: Int64] = [:]
	var identityIDs: Set<User.ID> = []
	var identitySizes: [User.ID: Int64] = [:]
	var usernameHistoryPlayers: Set<User.ID> = []
	var bookmarkedUserIDs: Set<User.ID> = []
	var lookupUserIDs: Set<User.ID> = []
	var shopDayCountsByPlayer: [User.ID: Int] = [:]
	var goalAccountIDs: [User.ID?] = []
	var progressPointCountsByPlayer: [User.ID: Int] = [:]
	var presetAccountIDs: [User.ID?] = []
	var favoritesPresetAccountIDs: [User.ID?] = []
	var snapshotAccountIDs: [User.ID?] = []
	var socialFriendPlayers: Set<User.ID> = []
	var socialMessageCountsByPlayer: [User.ID: Int] = [:]
	var wishlistCount: Int = 0
	var lineupsCount: Int = 0
	var profileStudioCount: Int = 0
	var savedCrosshairsCount: Int = 0
	var allPlayerIDs: Set<User.ID> = []
	var allSelectedModuleStats: [BackupModuleKind: BackupModuleStats] = [:]
	
	func computeModuleStats(selectedPlayers: Set<User.ID>) -> [BackupModuleKind: BackupModuleStats] {
		let allSelected = selectedPlayers.count == allPlayerIDs.count && selectedPlayers == allPlayerIDs
		if allSelected && !allSelectedModuleStats.isEmpty {
			return allSelectedModuleStats
		}
		
		if !allSelected && selectedPlayers.isEmpty {
			var emptyStats: [BackupModuleKind: BackupModuleStats] = Dictionary(minimumCapacity: BackupModuleKind.allCases.count)
			for kind in BackupModuleKind.allCases {
				switch kind {
				case .matchLists, .matchDetails, .careerSummaries, .users, .playerIdentities:
					emptyStats[kind] = BackupModuleStats(count: 0, bytes: 0)
				case .wishlist:
					emptyStats[kind] = BackupModuleStats(count: wishlistCount, bytes: nil)
				case .lineupFavorites:
					emptyStats[kind] = BackupModuleStats(count: lineupsCount, bytes: nil)
				case .profileStudioDesigns:
					emptyStats[kind] = BackupModuleStats(count: profileStudioCount, bytes: nil)
				case .savedCrosshairs:
					emptyStats[kind] = BackupModuleStats(count: savedCrosshairsCount, bytes: nil)
				case .appSettings:
					emptyStats[kind] = BackupModuleStats(count: 1, bytes: nil)
				default:
					emptyStats[kind] = BackupModuleStats(count: 0, bytes: nil)
				}
			}
			return emptyStats
		}
		
		var stats: [BackupModuleKind: BackupModuleStats] = Dictionary(minimumCapacity: BackupModuleKind.allCases.count)
		
		let matchListCount = countMatchingKeys(in: matchIDsByPlayer, selectedPlayers: selectedPlayers)
		let matchListBytes = sumBytes(in: matchListSizes, for: selectedPlayers, includeAll: false)
		stats[.matchLists] = BackupModuleStats(count: matchListCount, bytes: matchListBytes)
		
		if allSelected {
			var totalMatchBytes: Int64 = 0
			for matchID in allCachedMatchDetailIDs {
				totalMatchBytes += matchDetailSizes[matchID] ?? 0
			}
			stats[.matchDetails] = BackupModuleStats(count: allCachedMatchDetailIDs.count, bytes: totalMatchBytes)
		} else {
			var referenced: Set<Match.ID> = []
			if selectedPlayers.count < matchIDsByPlayer.count {
				for id in selectedPlayers {
					if let matches = matchIDsByPlayer[id] {
						referenced.formUnion(matches)
					}
				}
			} else {
				for (id, matches) in matchIDsByPlayer where selectedPlayers.contains(id) {
					referenced.formUnion(matches)
				}
			}
			var detailCount = 0
			var detailBytes: Int64 = 0
			if referenced.count <= allCachedMatchDetailIDs.count {
				for matchID in referenced where allCachedMatchDetailIDs.contains(matchID) {
					detailCount += 1
					detailBytes += matchDetailSizes[matchID] ?? 0
				}
			} else {
				for matchID in allCachedMatchDetailIDs where referenced.contains(matchID) {
					detailCount += 1
					detailBytes += matchDetailSizes[matchID] ?? 0
				}
			}
			stats[.matchDetails] = BackupModuleStats(count: detailCount, bytes: detailBytes)
		}
		
		let careerCount = intersectionCount(careerIDs, with: selectedPlayers)
		let careerBytes = sumBytes(in: careerSizes, for: selectedPlayers, includeAll: false)
		stats[.careerSummaries] = BackupModuleStats(count: careerCount, bytes: careerBytes)
		
		let userCount = allSelected ? userIDs.count : intersectionCount(userIDs, with: selectedPlayers)
		let userBytes = sumBytes(in: userSizes, for: selectedPlayers, includeAll: allSelected)
		stats[.users] = BackupModuleStats(count: userCount, bytes: userBytes)
		
		let identityCount = allSelected ? identityIDs.count : intersectionCount(identityIDs, with: selectedPlayers)
		let identityBytes = sumBytes(in: identitySizes, for: selectedPlayers, includeAll: allSelected)
		stats[.playerIdentities] = BackupModuleStats(count: identityCount, bytes: identityBytes)
		
		stats[.usernameHistory] = BackupModuleStats(
			count: intersectionCount(usernameHistoryPlayers, with: selectedPlayers),
			bytes: nil
		)
		stats[.bookmarks] = BackupModuleStats(
			count: intersectionCount(bookmarkedUserIDs, with: selectedPlayers),
			bytes: nil
		)
		stats[.lookupHistory] = BackupModuleStats(
			count: intersectionCount(lookupUserIDs, with: selectedPlayers),
			bytes: nil
		)
		stats[.shopHistory] = BackupModuleStats(
			count: sumCounts(in: shopDayCountsByPlayer, for: selectedPlayers),
			bytes: nil
		)
		stats[.seasonGoals] = BackupModuleStats(
			count: countOptionalAccountIDs(goalAccountIDs, selectedPlayers: selectedPlayers),
			bytes: nil
		)
		stats[.progressTimeline] = BackupModuleStats(
			count: sumCounts(in: progressPointCountsByPlayer, for: selectedPlayers),
			bytes: nil
		)
		stats[.loadoutPresets] = BackupModuleStats(
			count: countOptionalAccountIDs(presetAccountIDs, selectedPlayers: selectedPlayers),
			bytes: nil
		)
		stats[.favoritesPresets] = BackupModuleStats(
			count: countOptionalAccountIDs(favoritesPresetAccountIDs, selectedPlayers: selectedPlayers),
			bytes: nil
		)
		stats[.settingsSnapshots] = BackupModuleStats(
			count: countOptionalAccountIDs(snapshotAccountIDs, selectedPlayers: selectedPlayers),
			bytes: nil
		)
		stats[.socialFriends] = BackupModuleStats(
			count: intersectionCount(socialFriendPlayers, with: selectedPlayers),
			bytes: nil
		)
		stats[.socialMessages] = BackupModuleStats(
			count: sumCounts(in: socialMessageCountsByPlayer, for: selectedPlayers),
			bytes: nil
		)
		stats[.wishlist] = BackupModuleStats(count: wishlistCount, bytes: nil)
		stats[.lineupFavorites] = BackupModuleStats(count: lineupsCount, bytes: nil)
		stats[.profileStudioDesigns] = BackupModuleStats(count: profileStudioCount, bytes: nil)
		stats[.savedCrosshairs] = BackupModuleStats(count: savedCrosshairsCount, bytes: nil)
		stats[.appSettings] = BackupModuleStats(count: 1, bytes: nil)
		
		return stats
	}
	
	func itemCount(for kind: BackupModuleKind, selectedPlayers: Set<User.ID>) -> Int {
		let allSelected = selectedPlayers.count == allPlayerIDs.count && selectedPlayers == allPlayerIDs
		if allSelected, let cached = allSelectedModuleStats[kind] {
			return cached.count
		}
		switch kind {
		case .matchLists:
			return countMatchingKeys(in: matchIDsByPlayer, selectedPlayers: selectedPlayers)
		case .matchDetails:
			if allSelected {
				return allCachedMatchDetailIDs.count
			}
			var referenced: Set<Match.ID> = []
			if selectedPlayers.count < matchIDsByPlayer.count {
				for id in selectedPlayers {
					if let matches = matchIDsByPlayer[id] {
						referenced.formUnion(matches)
					}
				}
			} else {
				for (id, matches) in matchIDsByPlayer where selectedPlayers.contains(id) {
					referenced.formUnion(matches)
				}
			}
			return referenced.intersection(allCachedMatchDetailIDs).count
		case .careerSummaries:
			return intersectionCount(careerIDs, with: selectedPlayers)
		case .users:
			return allSelected ? userIDs.count : intersectionCount(userIDs, with: selectedPlayers)
		case .playerIdentities:
			return allSelected ? identityIDs.count : intersectionCount(identityIDs, with: selectedPlayers)
		case .usernameHistory:
			return intersectionCount(usernameHistoryPlayers, with: selectedPlayers)
		case .bookmarks:
			return intersectionCount(bookmarkedUserIDs, with: selectedPlayers)
		case .lookupHistory:
			return intersectionCount(lookupUserIDs, with: selectedPlayers)
		case .shopHistory:
			return sumCounts(in: shopDayCountsByPlayer, for: selectedPlayers)
		case .seasonGoals:
			return countOptionalAccountIDs(goalAccountIDs, selectedPlayers: selectedPlayers)
		case .progressTimeline:
			return sumCounts(in: progressPointCountsByPlayer, for: selectedPlayers)
		case .loadoutPresets:
			return countOptionalAccountIDs(presetAccountIDs, selectedPlayers: selectedPlayers)
		case .favoritesPresets:
			return countOptionalAccountIDs(favoritesPresetAccountIDs, selectedPlayers: selectedPlayers)
		case .settingsSnapshots:
			return countOptionalAccountIDs(snapshotAccountIDs, selectedPlayers: selectedPlayers)
		case .socialFriends:
			return intersectionCount(socialFriendPlayers, with: selectedPlayers)
		case .socialMessages:
			return sumCounts(in: socialMessageCountsByPlayer, for: selectedPlayers)
		case .wishlist:
			return wishlistCount
		case .lineupFavorites:
			return lineupsCount
		case .profileStudioDesigns:
			return profileStudioCount
		case .savedCrosshairs:
			return savedCrosshairsCount
		case .appSettings:
			return 1
		}
	}
	
	func estimatedBytes(for kind: BackupModuleKind, selectedPlayers: Set<User.ID>) -> Int64? {
		let allSelected = selectedPlayers.count == allPlayerIDs.count && selectedPlayers == allPlayerIDs
		if allSelected, let cached = allSelectedModuleStats[kind] {
			return cached.bytes
		}
		switch kind {
		case .matchLists:
			return sumBytes(in: matchListSizes, for: selectedPlayers, includeAll: false)
		case .matchDetails:
			if allSelected {
				var total: Int64 = 0
				for matchID in allCachedMatchDetailIDs {
					total += matchDetailSizes[matchID] ?? 0
				}
				return total
			}
			var referenced: Set<Match.ID> = []
			if selectedPlayers.count < matchIDsByPlayer.count {
				for id in selectedPlayers {
					if let matches = matchIDsByPlayer[id] {
						referenced.formUnion(matches)
					}
				}
			} else {
				for (id, matches) in matchIDsByPlayer where selectedPlayers.contains(id) {
					referenced.formUnion(matches)
				}
			}
			var total: Int64 = 0
			if referenced.count <= allCachedMatchDetailIDs.count {
				for matchID in referenced where allCachedMatchDetailIDs.contains(matchID) {
					total += matchDetailSizes[matchID] ?? 0
				}
			} else {
				for matchID in allCachedMatchDetailIDs where referenced.contains(matchID) {
					total += matchDetailSizes[matchID] ?? 0
				}
			}
			return total
		case .careerSummaries:
			return sumBytes(in: careerSizes, for: selectedPlayers, includeAll: false)
		case .users:
			return sumBytes(in: userSizes, for: selectedPlayers, includeAll: allSelected)
		case .playerIdentities:
			return sumBytes(in: identitySizes, for: selectedPlayers, includeAll: allSelected)
		default:
			return nil
		}
	}
	
	private func countMatchingKeys<V>(in dictionary: [User.ID: V], selectedPlayers: Set<User.ID>) -> Int {
		var count = 0
		if selectedPlayers.count < dictionary.count {
			for id in selectedPlayers where dictionary[id] != nil {
				count += 1
			}
		} else {
			for id in dictionary.keys where selectedPlayers.contains(id) {
				count += 1
			}
		}
		return count
	}
	
	private func intersectionCount(_ set: Set<User.ID>, with selectedPlayers: Set<User.ID>) -> Int {
		var count = 0
		if selectedPlayers.count < set.count {
			for id in selectedPlayers where set.contains(id) {
				count += 1
			}
		} else {
			for id in set where selectedPlayers.contains(id) {
				count += 1
			}
		}
		return count
	}
	
	private func sumBytes(in sizes: [User.ID: Int64], for selectedPlayers: Set<User.ID>, includeAll: Bool) -> Int64 {
		var total: Int64 = 0
		if includeAll {
			for value in sizes.values {
				total += value
			}
			return total
		}
		if selectedPlayers.count < sizes.count {
			for id in selectedPlayers {
				total += sizes[id] ?? 0
			}
		} else {
			for (id, value) in sizes where selectedPlayers.contains(id) {
				total += value
			}
		}
		return total
	}
	
	private func sumCounts(in counts: [User.ID: Int], for selectedPlayers: Set<User.ID>) -> Int {
		var total = 0
		if selectedPlayers.count < counts.count {
			for id in selectedPlayers {
				total += counts[id] ?? 0
			}
		} else {
			for (id, value) in counts where selectedPlayers.contains(id) {
				total += value
			}
		}
		return total
	}
	
	private func countOptionalAccountIDs(_ ids: [User.ID?], selectedPlayers: Set<User.ID>) -> Int {
		let hasAnyPlayer = !selectedPlayers.isEmpty
		var count = 0
		for id in ids {
			if let id {
				if selectedPlayers.contains(id) {
					count += 1
				}
			} else if hasAnyPlayer {
				count += 1
			}
		}
		return count
	}
	
	func cachedMatchDetailIDs(for selectedPlayers: Set<User.ID>) -> Set<Match.ID> {
		let allSelected = selectedPlayers.count == allPlayerIDs.count && selectedPlayers == allPlayerIDs
		if allSelected {
			return allCachedMatchDetailIDs
		}
		var referenced: Set<Match.ID> = []
		if selectedPlayers.count < matchIDsByPlayer.count {
			for id in selectedPlayers {
				if let matches = matchIDsByPlayer[id] {
					referenced.formUnion(matches)
				}
			}
		} else {
			for (id, matches) in matchIDsByPlayer where selectedPlayers.contains(id) {
				referenced.formUnion(matches)
			}
		}
		return referenced.intersection(allCachedMatchDetailIDs)
	}
	
	func computePeriodBuckets(mode: BackupMatchSplitMode, selectedPlayers: Set<User.ID>) -> [BackupMatchPeriodBucket] {
		guard mode != .none else { return [] }
		let targetIDs = cachedMatchDetailIDs(for: selectedPlayers)
		guard !targetIDs.isEmpty else { return [] }
		
		var calendar = Calendar(identifier: .iso8601)
		calendar.timeZone = .current
		
		let monthFormatter = DateFormatter()
		monthFormatter.locale = Locale.current
		monthFormatter.dateFormat = "MMMM yyyy"
		
		let shortDayFormatter = DateFormatter()
		shortDayFormatter.locale = Locale.current
		shortDayFormatter.dateFormat = "MMM d"
		
		let fullDayFormatter = DateFormatter()
		fullDayFormatter.locale = Locale.current
		fullDayFormatter.dateFormat = "MMM d, yyyy"
		
		let validCutoff = Date(timeIntervalSince1970: 1_500_000_000)
		
		struct Accumulator {
			let displayTitle: String
			let shortFilenameTag: String
			let sortDate: Date
			var matchIDs: Set<Match.ID> = []
			var rawBytes: Int64 = 0
		}
		
		var buckets: [String: Accumulator] = [:]
		for matchID in targetIDs {
			let bytes = matchDetailSizes[matchID] ?? 0
			let rawDate = matchDatesByID[matchID] ?? .distantPast
			
			let key: String
			let title: String
			let tag: String
			let sortDate: Date
			
			if rawDate < validCutoff {
				key = "undated"
				title = String(localized: "Undated Matches")
				tag = "Undated"
				sortDate = .distantPast
			} else {
				switch mode {
				case .none:
					continue
				case .monthly:
					let comps = calendar.dateComponents([.year, .month], from: rawDate)
					let year = comps.year ?? 1970
					let month = comps.month ?? 1
					key = String(format: "%04d-%02d", year, month)
					tag = key
					let start = calendar.date(from: comps) ?? rawDate
					title = monthFormatter.string(from: start).capitalized
					sortDate = start
				case .weekly:
					let comps = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: rawDate)
					let year = comps.yearForWeekOfYear ?? 1970
					let week = comps.weekOfYear ?? 1
					key = String(format: "%04d-W%02d", year, week)
					tag = key
					let start = calendar.date(from: comps) ?? rawDate
					let end = calendar.date(byAdding: .day, value: 6, to: start) ?? start
					let weekStr = String(format: "%02d", week)
					let startStr = shortDayFormatter.string(from: start)
					let endStr = fullDayFormatter.string(from: end)
					title = String(localized: "W\(weekStr) · \(startStr) – \(endStr)")
					sortDate = start
				}
			}
			
			var acc = buckets[key] ?? Accumulator(displayTitle: title, shortFilenameTag: tag, sortDate: sortDate)
			acc.matchIDs.insert(matchID)
			acc.rawBytes += bytes
			buckets[key] = acc
		}
		
		let byteFormatter = BackupSelectablePlayer.makeByteFormatter()
		return buckets.map { key, acc in
			let estBytes = max(Int64(1024), Int64((Double(acc.rawBytes) * Double(0.22)).rounded()))
			let estStr = byteFormatter.string(fromByteCount: estBytes)
			let rawStr = byteFormatter.string(fromByteCount: acc.rawBytes)
			let matchText = acc.matchIDs.count == 1
				? String(localized: "1 match")
				: String(localized: "\(acc.matchIDs.count) matches")
			let subtitle = String(localized: "\(matchText) • ~\(estStr) est. (\(rawStr) raw)")
			return BackupMatchPeriodBucket(
				id: key,
				displayTitle: acc.displayTitle,
				shortFilenameTag: acc.shortFilenameTag,
				sortDate: acc.sortDate,
				matchIDs: acc.matchIDs,
				rawBytes: acc.rawBytes,
				estimatedArchiveBytes: estBytes,
				subtitleText: subtitle
			)
		}
		.sorted { $0.sortDate > $1.sortDate }
	}
	
	func computeSplitRecommendation(selectedPlayers: Set<User.ID>) -> BackupSplitRecommendation {
		let monthly = computePeriodBuckets(mode: .monthly, selectedPlayers: selectedPlayers)
		let weekly = computePeriodBuckets(mode: .weekly, selectedPlayers: selectedPlayers)
		return computeSplitRecommendation(monthly: monthly, weekly: weekly)
	}
	
	func computeSplitRecommendation(
		monthly: [BackupMatchPeriodBucket],
		weekly: [BackupMatchPeriodBucket]
	) -> BackupSplitRecommendation {
		let totalRawBytes = monthly.reduce(Int64(0)) { $0 + $1.rawBytes }
		let largestMonthly = monthly.map(\.rawBytes).max() ?? 0
		let largestWeekly = weekly.map(\.rawBytes).max() ?? 0
		
		let singleFileSoftLimit: Int64 = 128 * 1024 * 1024
		let monthlyComfortableLimit: Int64 = 350 * 1024 * 1024
		
		let recommended: BackupMatchSplitMode
		let reason: String
		if totalRawBytes <= singleFileSoftLimit {
			recommended = .none
			reason = String(localized: "Your match history fits comfortably in a single archive.")
		} else if monthly.count > 1 && largestMonthly <= monthlyComfortableLimit {
			recommended = .monthly
			reason = String(localized: "Recommended: each month stays well below safety limits with fewer files than weekly.")
		} else if weekly.count > 1 {
			recommended = .weekly
			reason = monthly.count <= 1
				? String(localized: "Recommended: all matches are in one large month, so weekly archives keep each file fast and light.")
				: String(localized: "Recommended: some months are very large, so weekly archives keep every file fast and light.")
		} else {
			recommended = .none
			reason = String(localized: "All matches fall within a single week and will export as one archive.")
		}
		
		return BackupSplitRecommendation(
			recommendedMode: recommended,
			totalMatchRawBytes: totalRawBytes,
			largestMonthlyRawBytes: largestMonthly,
			largestWeeklyRawBytes: largestWeekly,
			monthlyBucketCount: monthly.count,
			weeklyBucketCount: weekly.count,
			reason: reason
		)
	}
}

struct BackupExportOptions {
	var selectedModules: Set<BackupModuleKind>
	var selectedPlayerIDs: Set<User.ID>
	var allPlayersSelected: Bool
	var password: String?
	var splitMode: BackupMatchSplitMode = .none
	var selectedPeriodIDs: Set<String>? = nil
}

struct BackupExportResult: Identifiable {
	let id = UUID()
	let parts: [BackupExportPart]
	let moduleCount: Int
	let totalItems: Int
	let playerCount: Int
	let fingerprint: String
	let isEncrypted: Bool
	
	var fileURL: URL { parts[0].fileURL }
	var fileURLs: [URL] { parts.map(\.fileURL) }
	var byteCount: Int64 { parts.reduce(0) { $0 + $1.byteCount } }
	var isMultiFile: Bool { parts.count > 1 }
}

struct BackupImportOptions {
	var selectedModules: Set<BackupModuleKind>
	var selectedPlayerIDs: Set<User.ID>
	var allManifestPlayersSelected: Bool
	var mode: BackupImportMode
}

struct BackupImportSummary {
	let trustStatus: BackupTrustStatus
	let mode: BackupImportMode
	let importedCounts: [BackupModuleKind: Int]
	let skippedUnknownModules: [String]
	
	var totalImportedItems: Int {
		importedCounts.values.reduce(0, +)
	}
}
