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
		case .account: return "My Accounts"
		case .bookmark: return "Bookmarked Players"
		case .friend: return "Friends"
		case .cached: return "Other Cached Players"
		}
	}
	
	var collapsedNoun: String {
		switch self {
		case .account: return "accounts"
		case .bookmark: return "bookmarks"
		case .friend: return "friends"
		case .cached: return "other players"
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
		
		let matchLabel = "\(matchCount) match\(matchCount == 1 ? "" : "es")"
		if let estimatedBytes, estimatedBytes > 0 {
			let formatter = byteFormatter ?? Self.makeByteFormatter()
			self.formattedSubtitle = "\(matchLabel) • \(formatter.string(fromByteCount: estimatedBytes))"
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
				title = "Undated Matches"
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
					title = "W\(String(format: "%02d", week)) · \(shortDayFormatter.string(from: start)) – \(fullDayFormatter.string(from: end))"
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
			let matchWord = acc.matchIDs.count == 1 ? "match" : "matches"
			let subtitle = "\(acc.matchIDs.count) \(matchWord) • ~\(estStr) est. (\(rawStr) raw)"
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
		let totalRawBytes = monthly.reduce(Int64(0)) { $0 + $1.rawBytes }
		let largestMonthly = monthly.map(\.rawBytes).max() ?? 0
		let largestWeekly = weekly.map(\.rawBytes).max() ?? 0
		
		let singleFileSoftLimit: Int64 = 128 * 1024 * 1024
		let monthlyComfortableLimit: Int64 = 350 * 1024 * 1024
		
		let recommended: BackupMatchSplitMode
		let reason: String
		if totalRawBytes <= singleFileSoftLimit {
			recommended = .none
			reason = "Your match history fits comfortably in a single archive."
		} else if monthly.count > 1 && largestMonthly <= monthlyComfortableLimit {
			recommended = .monthly
			reason = "Recommended: each month stays well below safety limits with fewer files than weekly."
		} else if weekly.count > 1 {
			recommended = .weekly
			reason = monthly.count <= 1
				? "Recommended: all matches are in one large month, so weekly archives keep each file fast and light."
				: "Recommended: some months are very large, so weekly archives keep every file fast and light."
		} else {
			recommended = .none
			reason = "All matches fall within a single week and will export as one archive."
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

enum BackupService {
	private static let maxBackupFileBytes = 1024 * 1024 * 1024
	
	private static var appVersionString: String {
		(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "2.0"
	}
	
	// MARK: - Store Readiness

	@MainActor
	private static func waitUntilStoresLoaded(_ stores: BackupStores) async {
		async let wishlist: Void = stores.wishlistManager.waitUntilLoaded()
		async let shop: Void = stores.shopHistoryStore.waitUntilLoaded()
		async let timeline: Void = stores.progressTimelineStore.waitUntilLoaded()
		async let presets: Void = stores.loadoutPresetManager.waitUntilLoaded()
		async let goals: Void = stores.seasonGoalStore.waitUntilLoaded()
		async let snapshots: Void = stores.playerSettingsSnapshotStore.waitUntilLoaded()
		async let lineups: Void = stores.lineupsManager.waitUntilLoaded()
		async let accolades: Void = AccoladesCacheStore.shared.waitUntilLoaded()
		async let groupPerf: Void = GroupPerformanceCacheStore.shared.waitUntilLoaded()
		_ = await (wishlist, shop, timeline, presets, goals, snapshots, lineups, accolades, groupPerf)
	}
	
	// MARK: - Inventory Discovery
	
	@MainActor
	static func buildInventory(stores: BackupStores) async -> BackupInventory {
		await waitUntilStoresLoaded(stores)
		if Task.isCancelled { return BackupInventory() }
		let provider = LocalDataProvider.shared
		
		let ownAccounts = Set(stores.accountManager.storedAccounts)
		let bookmarkedIDs = Set(stores.bookmarkList.bookmarks.map(\.user))
		let liveFriends = stores.socialManager.friends
		let historyFriendIDs = stores.usernameHistoryStore.friendIDs
		let lookupEntries = LookupHistory.exportEntries(for: nil)
		let shopDays = stores.shopHistoryStore.exportDays(for: nil)
		let goals = stores.seasonGoalStore.exportGoals(for: nil)
		let progressPoints = stores.progressTimelineStore.exportPoints(for: nil)
		let presets = stores.loadoutPresetManager.exportPresets(for: nil)
		let favoritesPresets = stores.loadoutPresetManager.exportFavoritesPresets(for: nil)
		let snapshots = stores.playerSettingsSnapshotStore.exportSnapshots(for: nil)
		let wishlistCount = stores.wishlistManager.entries.count
		let lineupsCount = stores.lineupsManager.favorites.count
		let profileStudioCount = ProfileStudioStore.exportDesignsForBackup().count
		let savedCrosshairsCount = SavedCrosshairStore.exportCrosshairsForBackup().count
		
		async let matchListSizesTask = provider.matchListManager.diskSizesByID()
		async let matchDetailMetaTask = provider.matchDetailsManager.diskMetadataByID()
		async let careerSizesTask = provider.careerSummaryManager.diskSizesByID()
		async let userSizesTask = provider.userManager.diskSizesByID()
		async let identitySizesTask = provider.playerIdentityManager.diskSizesByID()
		async let usernameHistoryTask = stores.usernameHistoryStore.exportRecords(for: nil)
		async let socialTask = stores.socialManager.exportSocialData(for: nil)
		
		let matchListSizes = await matchListSizesTask
		if Task.isCancelled { return BackupInventory() }
		let matchLists = await provider.matchListManager.loadEntriesFromDiskOnly(for: Array(matchListSizes.keys))
		if Task.isCancelled { return BackupInventory() }
		let matchDetailMeta = await matchDetailMetaTask
		let careerSizes = await careerSizesTask
		let userSizes = await userSizesTask
		let identitySizes = await identitySizesTask
		let usernameHistory = await usernameHistoryTask
		let social = await socialTask
		if Task.isCancelled { return BackupInventory() }
		
		let intermediate = await Task.detached(priority: .userInitiated) {
			let matchDetailSizes = matchDetailMeta.mapValues(\.size)
			let matchDetailIDs = Set(matchDetailSizes.keys)
			let careerIDs = Set(careerSizes.keys)
			let userIDs = Set(userSizes.keys)
			let identityIDs = Set(identitySizes.keys)
			let lookupIDs = Set(lookupEntries.map(\.user))
			
			var matchIDsByPlayer: [User.ID: Set<Match.ID>] = Dictionary(minimumCapacity: matchLists.count)
			var matchDatesByID: [Match.ID: Date] = Dictionary(minimumCapacity: matchDetailSizes.count)
			for entry in matchLists {
				matchIDsByPlayer[entry.id] = Set(entry.object.matches.map(\.id))
				for update in entry.object.matches {
					if matchDatesByID[update.id] == nil {
						matchDatesByID[update.id] = update.startTime
					}
				}
			}
			for (matchID, meta) in matchDetailMeta where matchDatesByID[matchID] == nil {
				matchDatesByID[matchID] = meta.modifiedAt
			}
			
			var shopDayCounts: [User.ID: Int] = [:]
			for day in shopDays {
				shopDayCounts[day.accountID, default: 0] += 1
			}
			
			var progressPointCounts: [User.ID: Int] = [:]
			for point in progressPoints {
				progressPointCounts[point.accountID, default: 0] += 1
			}
			
			var socialFriendPlayers: Set<User.ID> = []
			var knownFriendIDs = historyFriendIDs
			var friendNamesByID: [User.ID: (gameName: String, tagLine: String)] = [:]
			
			for friend in liveFriends where !friend.isIncomingRequest && !friend.isOutgoingRequest {
				if let friendID = friend.resolvedUserID {
					knownFriendIDs.insert(friendID)
					if !friend.gameName.isEmpty {
						friendNamesByID[friendID] = (friend.gameName, friend.tagLine)
					}
				}
			}
			
			for (key, backup) in social.friends {
				if let id = User.ID(key.lowercased()) {
					socialFriendPlayers.insert(id)
				}
				for friend in backup.friendsByJID.values where !friend.isIncomingRequest && !friend.isOutgoingRequest {
					if let friendID = friend.resolvedUserID {
						knownFriendIDs.insert(friendID)
						if friendNamesByID[friendID] == nil && !friend.gameName.isEmpty {
							friendNamesByID[friendID] = (friend.gameName, friend.tagLine)
						}
					}
				}
			}
			
			var socialMessageCounts: [User.ID: Int] = [:]
			for (key, conversations) in social.messages {
				if let id = User.ID(key.lowercased()) {
					let msgCount = conversations.values.reduce(0) { $0 + $1.count }
					if msgCount > 0 {
						socialMessageCounts[id] = msgCount
					}
				}
			}
			
			var discoveredIDs = Set<User.ID>()
			discoveredIDs.formUnion(ownAccounts)
			discoveredIDs.formUnion(bookmarkedIDs)
			discoveredIDs.formUnion(lookupIDs)
			discoveredIDs.formUnion(matchIDsByPlayer.keys)
			discoveredIDs.formUnion(careerIDs)
			discoveredIDs.formUnion(usernameHistory.keys)
			discoveredIDs.formUnion(shopDayCounts.keys)
			discoveredIDs.formUnion(goals.compactMap(\.accountID))
			discoveredIDs.formUnion(progressPointCounts.keys)
			discoveredIDs.formUnion(presets.compactMap(\.accountID))
			discoveredIDs.formUnion(favoritesPresets.compactMap(\.accountID))
			discoveredIDs.formUnion(snapshots.compactMap(\.accountID))
			discoveredIDs.formUnion(socialFriendPlayers)
			discoveredIDs.formUnion(socialMessageCounts.keys)
			
			let coreIDs = ownAccounts.union(bookmarkedIDs).union(knownFriendIDs)
			var targetUserIDs: Set<User.ID> = []
			targetUserIDs.reserveCapacity(discoveredIDs.count)
			for id in discoveredIDs where userIDs.contains(id) {
				if coreIDs.contains(id) {
					targetUserIDs.insert(id)
				} else if let records = usernameHistory[id], records.contains(where: { !$0.gameName.isEmpty }) {
					continue
				} else {
					targetUserIDs.insert(id)
				}
			}
			
			return (
				matchDetailSizes: matchDetailSizes,
				matchDatesByID: matchDatesByID,
				matchDetailIDs: matchDetailIDs,
				careerIDs: careerIDs,
				userIDs: userIDs,
				identityIDs: identityIDs,
				lookupIDs: lookupIDs,
				matchIDsByPlayer: matchIDsByPlayer,
				shopDayCounts: shopDayCounts,
				progressPointCounts: progressPointCounts,
				socialFriendPlayers: socialFriendPlayers,
				socialMessageCounts: socialMessageCounts,
				knownFriendIDs: knownFriendIDs,
				friendNamesByID: friendNamesByID,
				discoveredIDs: discoveredIDs,
				targetUserIDs: targetUserIDs
			)
		}.value
		
		if Task.isCancelled { return BackupInventory() }
		let userEntries = await provider.userManager.loadEntriesFromDiskOnly(for: intermediate.targetUserIDs)
		if Task.isCancelled { return BackupInventory() }
		
		let goalAccountIDs = goals.map(\.accountID)
		let presetAccountIDs = presets.map(\.accountID)
		let favoritesPresetAccountIDs = favoritesPresets.map(\.accountID)
		let snapshotAccountIDs = snapshots.map(\.accountID)
		
		return await Task.detached(priority: .userInitiated) {
			var usersByID: [User.ID: User] = Dictionary(minimumCapacity: userEntries.count)
			for entry in userEntries where usersByID[entry.id] == nil {
				usersByID[entry.id] = entry.object
			}
			
			let byteFormatter = BackupSelectablePlayer.makeByteFormatter()
			let matchDetailSizes = intermediate.matchDetailSizes
			let matchDetailIDs = intermediate.matchDetailIDs
			let matchIDsByPlayer = intermediate.matchIDsByPlayer
			let knownFriendIDs = intermediate.knownFriendIDs
			let friendNamesByID = intermediate.friendNamesByID
			
			var sortablePlayers: [(player: BackupSelectablePlayer, sortKey: String)] = []
			sortablePlayers.reserveCapacity(intermediate.discoveredIDs.count)
			
			for id in intermediate.discoveredIDs {
				let role: BackupPlayerSummary.Role
				if ownAccounts.contains(id) {
					role = .account
				} else if bookmarkedIDs.contains(id) {
					role = .bookmark
				} else {
					role = .cached
				}
				let isFriend = (role == .cached) && knownFriendIDs.contains(id)
				
				let cachedUser = usersByID[id]
				let latestName = usernameHistory[id]?.max { $0.lastSeen < $1.lastSeen }
				let friendName = friendNamesByID[id]
				let gameName = (cachedUser?.gameName.isEmpty == false ? cachedUser?.gameName : nil)
					?? (latestName?.gameName.isEmpty == false ? latestName?.gameName : nil)
					?? friendName?.gameName
					?? ""
				let tagLine = (cachedUser?.tagLine.isEmpty == false ? cachedUser?.tagLine : nil)
					?? (latestName?.gameName.isEmpty == false ? latestName?.tagLine : nil)
					?? friendName?.tagLine
					?? ""
				
				let playerMatches = matchIDsByPlayer[id]
				let matchCount = playerMatches?.count ?? 0
				var cachedMatchBytes: Int64 = 0
				if let playerMatches, !playerMatches.isEmpty {
					for matchID in playerMatches where matchDetailIDs.contains(matchID) {
						cachedMatchBytes += matchDetailSizes[matchID] ?? 0
					}
				}
				let estBytes = (matchListSizes[id] ?? 0)
					+ (careerSizes[id] ?? 0)
					+ (userSizes[id] ?? 0)
					+ (identitySizes[id] ?? 0)
					+ cachedMatchBytes
				
				let selectable = BackupSelectablePlayer(
					id: id,
					gameName: gameName,
					tagLine: tagLine,
					role: role,
					isFriend: isFriend,
					matchCount: matchCount,
					estimatedBytes: estBytes,
					byteFormatter: byteFormatter
				)
				let sortKey = selectable.displayName.folding(
					options: [.caseInsensitive, .diacriticInsensitive],
					locale: .current
				)
				sortablePlayers.append((selectable, sortKey))
			}
			
			sortablePlayers.sort { lhs, rhs in
				if lhs.player.displayGroup != rhs.player.displayGroup {
					return lhs.player.displayGroup < rhs.player.displayGroup
				}
				if lhs.player.matchCount != rhs.player.matchCount {
					return lhs.player.matchCount > rhs.player.matchCount
				}
				return lhs.sortKey < rhs.sortKey
			}
			
			var inventory = BackupInventory(
				players: sortablePlayers.map(\.player),
				matchIDsByPlayer: matchIDsByPlayer,
				matchListSizes: matchListSizes,
				allCachedMatchDetailIDs: matchDetailIDs,
				matchDetailSizes: intermediate.matchDetailSizes,
				matchDatesByID: intermediate.matchDatesByID,
				careerIDs: intermediate.careerIDs,
				careerSizes: careerSizes,
				userIDs: intermediate.userIDs,
				userSizes: userSizes,
				identityIDs: intermediate.identityIDs,
				identitySizes: identitySizes,
				usernameHistoryPlayers: Set(usernameHistory.keys),
				bookmarkedUserIDs: bookmarkedIDs,
				lookupUserIDs: intermediate.lookupIDs,
				shopDayCountsByPlayer: intermediate.shopDayCounts,
				goalAccountIDs: goalAccountIDs,
				progressPointCountsByPlayer: intermediate.progressPointCounts,
				presetAccountIDs: presetAccountIDs,
				favoritesPresetAccountIDs: favoritesPresetAccountIDs,
				snapshotAccountIDs: snapshotAccountIDs,
				socialFriendPlayers: intermediate.socialFriendPlayers,
				socialMessageCountsByPlayer: intermediate.socialMessageCounts,
				wishlistCount: wishlistCount,
				lineupsCount: lineupsCount,
				profileStudioCount: profileStudioCount,
				savedCrosshairsCount: savedCrosshairsCount,
				allPlayerIDs: intermediate.discoveredIDs
			)
			inventory.allSelectedModuleStats = inventory.computeModuleStats(selectedPlayers: intermediate.discoveredIDs)
			return inventory
		}.value
	}
	
	// MARK: - Export
	
	@MainActor
	static func exportBackup(
		options: BackupExportOptions,
		inventory: BackupInventory,
		stores: BackupStores,
		onProgress: (@MainActor (String) -> Void)? = nil
	) async throws -> BackupExportResult {
		guard !options.selectedModules.isEmpty else {
			throw BackupError.emptySelection
		}
		await waitUntilStoresLoaded(stores)
		
		let provider = LocalDataProvider.shared
		let playerFilter: Set<User.ID>? = options.allPlayersSelected ? nil : options.selectedPlayerIDs
		let selectedSet = options.selectedPlayerIDs
		let isSplittingMatches = options.splitMode != .none && options.selectedModules.contains(.matchDetails)
		
		let needMatchLists = options.selectedModules.contains(.matchLists)
			|| (options.selectedModules.contains(.matchDetails) && !isSplittingMatches && !options.allPlayersSelected)
		let matchListIDsToLoad: [User.ID] = needMatchLists
			? (playerFilter.map { Array($0.intersection(Set(inventory.matchIDsByPlayer.keys))) }
				?? Array(inventory.matchIDsByPlayer.keys))
			: []
		let careerIDsToLoad: Set<User.ID> = options.selectedModules.contains(.careerSummaries)
			? (playerFilter.map { $0.intersection(inventory.careerIDs) } ?? inventory.careerIDs)
			: []
		
		// Gather independent disk/store reads concurrently
		async let matchListTask: [LocalDataManager<MatchList>.Entry] = needMatchLists
			? provider.matchListManager.loadEntriesFromDiskOnly(for: matchListIDsToLoad)
			: []
		async let careerTask: [LocalDataManager<CareerSummary>.Entry] = options.selectedModules.contains(.careerSummaries)
			? provider.careerSummaryManager.loadEntriesFromDiskOnly(for: careerIDsToLoad)
			: []
		async let usernameTask: [User.ID: [NameHistoryRecord]] = options.selectedModules.contains(.usernameHistory)
			? stores.usernameHistoryStore.exportRecords(for: playerFilter)
			: [:]
		async let socialTask: (friends: [String: SocialFriendsBackup], messages: [String: [String: [XMPPChatMessage]]]) = (options.selectedModules.contains(.socialFriends) || options.selectedModules.contains(.socialMessages))
			? stores.socialManager.exportSocialData(for: playerFilter)
			: (friends: [:], messages: [:])
		
		let matchListEntries = await matchListTask
		
		let matchDetailEntries: [LocalDataManager<MatchDetails>.Entry]
		if options.selectedModules.contains(.matchDetails) && !isSplittingMatches {
			let targetMatchIDs: Set<Match.ID>
			if options.allPlayersSelected {
				targetMatchIDs = inventory.allCachedMatchDetailIDs
			} else {
				targetMatchIDs = matchListEntries
					.reduce(into: Set<Match.ID>()) { $0.formUnion($1.object.matches.map(\.id)) }
					.intersection(inventory.allCachedMatchDetailIDs)
			}
			matchDetailEntries = await provider.matchDetailsManager.loadEntriesFromDiskOnly(for: targetMatchIDs)
		} else {
			matchDetailEntries = []
		}
		
		// Automatically bundle cached User records for incognito co-players in exported matches
		var incognitoParticipantIDs: Set<User.ID> = []
		if !isSplittingMatches,
		   (options.selectedModules.contains(.users) || options.selectedModules.contains(.playerIdentities)),
		   playerFilter != nil {
			for entry in matchDetailEntries {
				for player in entry.object.players where player.gameName.isEmpty {
					incognitoParticipantIDs.insert(player.id)
				}
			}
		}
		
		let userIDsToLoad: Set<User.ID> = options.selectedModules.contains(.users)
			? (playerFilter.map { $0.union(incognitoParticipantIDs).intersection(inventory.userIDs) } ?? inventory.userIDs)
			: []
		let identityIDsToLoad: Set<User.ID> = options.selectedModules.contains(.playerIdentities)
			? (playerFilter.map { $0.union(incognitoParticipantIDs).intersection(inventory.identityIDs) } ?? inventory.identityIDs)
			: []
		
		async let userTask: [LocalDataManager<User>.Entry] = options.selectedModules.contains(.users)
			? provider.userManager.loadEntriesFromDiskOnly(for: userIDsToLoad)
			: []
		async let identityTask: [LocalDataManager<Player.Identity>.Entry] = options.selectedModules.contains(.playerIdentities)
			? provider.playerIdentityManager.loadEntriesFromDiskOnly(for: identityIDsToLoad)
			: []
		
		let careerEntries = await careerTask
		let userEntries = await userTask
		let identityEntries = await identityTask
		let usernameRecords = await usernameTask
		let socialExport = await socialTask
		
		let bookmarks = options.selectedModules.contains(.bookmarks)
			? stores.bookmarkList.exportBookmarks(for: playerFilter)
			: []
		
		let lookupHistory = options.selectedModules.contains(.lookupHistory)
			? LookupHistory.exportEntries(for: playerFilter)
			: []
		
		let shopHistory = options.selectedModules.contains(.shopHistory)
			? stores.shopHistoryStore.exportDays(for: playerFilter)
			: []
		
		let seasonGoals = options.selectedModules.contains(.seasonGoals)
			? stores.seasonGoalStore.exportGoals(for: playerFilter)
			: []
		
		let progressTimeline = options.selectedModules.contains(.progressTimeline)
			? stores.progressTimelineStore.exportPoints(for: playerFilter)
			: []
		
		let loadoutPresets = options.selectedModules.contains(.loadoutPresets)
			? stores.loadoutPresetManager.exportPresets(for: playerFilter)
			: []
		
		let favoritesPresets = options.selectedModules.contains(.favoritesPresets)
			? stores.loadoutPresetManager.exportFavoritesPresets(for: playerFilter)
			: []
		
		let settingsSnapshots = options.selectedModules.contains(.settingsSnapshots)
			? stores.playerSettingsSnapshotStore.exportSnapshots(for: playerFilter)
			: []
		
		let wishlistEntries = options.selectedModules.contains(.wishlist)
			? stores.wishlistManager.entries
			: []
		
		let lineupFavorites = options.selectedModules.contains(.lineupFavorites)
			? stores.lineupsManager.favorites
			: []
		
		let profileStudioDesigns = options.selectedModules.contains(.profileStudioDesigns)
			? ProfileStudioStore.exportDesignsForBackup()
			: []
		
		let savedCrosshairs = options.selectedModules.contains(.savedCrosshairs)
			? SavedCrosshairStore.exportCrosshairsForBackup()
			: []
		
		let appSettingsSnapshot: AppSettings.BackupSnapshot? = options.selectedModules.contains(.appSettings)
			? stores.settings.exportSnapshot()
			: nil
		
		let playerSummaries = inventory.players
			.filter { options.allPlayersSelected || selectedSet.contains($0.id) }
			.map { $0.toSummary() }
		
		let appVersion = appVersionString
		let selectedModules = options.selectedModules
		let password = options.password
		let socialFriendsPayload = selectedModules.contains(.socialFriends) ? socialExport.friends : [:]
		let socialMessagesPayload = selectedModules.contains(.socialMessages) ? socialExport.messages : [:]
		let exportedMatchListEntries = selectedModules.contains(.matchLists) ? matchListEntries : []
		
		@Sendable func appendNonMatchModules(
			to builder: inout BackupContainer.StreamingBuilder,
			using encoder: JSONEncoder
		) throws -> (moduleCount: Int, totalItems: Int, kinds: Set<BackupModuleKind>) {
			var moduleCount = 0
			var totalItems = 0
			var kinds: Set<BackupModuleKind> = []
			
			func appendModule<T: Encodable>(_ kind: BackupModuleKind, value: T, itemCount: Int) throws {
				guard itemCount > 0 else { return }
				let json = try encoder.encode(value)
				try builder.addModule(
					kindID: kind.rawValue,
					schemaVersion: BackupModuleKind.currentSchemaVersion,
					itemCount: itemCount,
					rawJSON: json
				)
				moduleCount += 1
				totalItems += itemCount
				kinds.insert(kind)
			}
			
			if selectedModules.contains(.matchLists) {
				try appendModule(.matchLists, value: exportedMatchListEntries, itemCount: exportedMatchListEntries.count)
			}
			if selectedModules.contains(.careerSummaries) {
				try appendModule(.careerSummaries, value: careerEntries, itemCount: careerEntries.count)
			}
			if selectedModules.contains(.users) {
				try appendModule(.users, value: userEntries, itemCount: userEntries.count)
			}
			if selectedModules.contains(.playerIdentities) {
				try appendModule(.playerIdentities, value: identityEntries, itemCount: identityEntries.count)
			}
			if selectedModules.contains(.usernameHistory) {
				try appendModule(.usernameHistory, value: usernameRecords, itemCount: usernameRecords.count)
			}
			if selectedModules.contains(.bookmarks) {
				try appendModule(.bookmarks, value: bookmarks, itemCount: bookmarks.count)
			}
			if selectedModules.contains(.lookupHistory) {
				try appendModule(.lookupHistory, value: lookupHistory, itemCount: lookupHistory.count)
			}
			if selectedModules.contains(.shopHistory) {
				try appendModule(.shopHistory, value: shopHistory, itemCount: shopHistory.count)
			}
			if selectedModules.contains(.seasonGoals) {
				try appendModule(.seasonGoals, value: seasonGoals, itemCount: seasonGoals.count)
			}
			if selectedModules.contains(.progressTimeline) {
				try appendModule(.progressTimeline, value: progressTimeline, itemCount: progressTimeline.count)
			}
			if selectedModules.contains(.loadoutPresets) {
				try appendModule(.loadoutPresets, value: loadoutPresets, itemCount: loadoutPresets.count)
			}
			if selectedModules.contains(.favoritesPresets) {
				try appendModule(.favoritesPresets, value: favoritesPresets, itemCount: favoritesPresets.count)
			}
			if selectedModules.contains(.settingsSnapshots) {
				try appendModule(.settingsSnapshots, value: settingsSnapshots, itemCount: settingsSnapshots.count)
			}
			if selectedModules.contains(.socialFriends) {
				try appendModule(.socialFriends, value: socialFriendsPayload, itemCount: socialFriendsPayload.count)
			}
			if selectedModules.contains(.socialMessages) {
				let msgCount = socialMessagesPayload.values.reduce(0) { acc, convs in
					acc + convs.values.reduce(0) { $0 + $1.count }
				}
				try appendModule(.socialMessages, value: socialMessagesPayload, itemCount: msgCount)
			}
			if selectedModules.contains(.wishlist) {
				try appendModule(.wishlist, value: wishlistEntries, itemCount: wishlistEntries.count)
			}
			if selectedModules.contains(.lineupFavorites) {
				try appendModule(.lineupFavorites, value: lineupFavorites, itemCount: lineupFavorites.count)
			}
			if selectedModules.contains(.profileStudioDesigns) {
				try appendModule(.profileStudioDesigns, value: profileStudioDesigns, itemCount: profileStudioDesigns.count)
			}
			if selectedModules.contains(.savedCrosshairs) {
				try appendModule(.savedCrosshairs, value: savedCrosshairs, itemCount: savedCrosshairs.count)
			}
			if let appSettingsSnapshot, selectedModules.contains(.appSettings) {
				try appendModule(.appSettings, value: appSettingsSnapshot, itemCount: 1)
			}
			return (moduleCount, totalItems, kinds)
		}
		
		if !isSplittingMatches {
			onProgress?("Building verified archive…")
			return try await Task.detached(priority: .userInitiated) {
				let encoder = BackupCoders.makeEncoder()
				var builder = try BackupContainer.StreamingBuilder(
					appVersion: appVersion,
					players: playerSummaries,
					password: password,
					expectedModuleCount: selectedModules.count
				)
				var summary = try appendNonMatchModules(to: &builder, using: encoder)
				if selectedModules.contains(.matchDetails) && !matchDetailEntries.isEmpty {
					let json = try encoder.encode(matchDetailEntries)
					try builder.addModule(
						kindID: BackupModuleKind.matchDetails.rawValue,
						schemaVersion: BackupModuleKind.currentSchemaVersion,
						itemCount: matchDetailEntries.count,
						rawJSON: json
					)
					summary.moduleCount += 1
					summary.totalItems += matchDetailEntries.count
				}
				
				guard summary.moduleCount > 0 else {
					throw BackupError.emptySelection
				}
				
				let built = try builder.finalize()
				let formatter = DateFormatter()
				formatter.locale = Locale(identifier: "en_US_POSIX")
				formatter.dateFormat = "yyyy-MM-dd-HHmm"
				let filename = "ReconBolt-Backup-\(formatter.string(from: built.manifest.createdAt)).rbbackup"
				let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
				try built.data.write(to: tempURL, options: .atomic)
				
				let part = BackupExportPart(
					fileURL: tempURL,
					byteCount: Int64(built.data.count),
					label: "Complete Backup",
					moduleCount: summary.moduleCount,
					itemCount: summary.totalItems
				)
				return BackupExportResult(
					parts: [part],
					moduleCount: summary.moduleCount,
					totalItems: summary.totalItems,
					playerCount: playerSummaries.count,
					fingerprint: built.fingerprint,
					isEncrypted: password?.isEmpty == false
				)
			}.value
		}
		
		// Split-by-period multi-file export
		let effectivePlayers = options.allPlayersSelected ? inventory.allPlayerIDs : options.selectedPlayerIDs
		let allBuckets = inventory.computePeriodBuckets(mode: options.splitMode, selectedPlayers: effectivePlayers)
		let selectedBuckets = options.selectedPeriodIDs.map { ids in
			allBuckets.filter { ids.contains($0.id) }
		} ?? allBuckets
		
		let stampFormatter = DateFormatter()
		stampFormatter.locale = Locale(identifier: "en_US_POSIX")
		stampFormatter.dateFormat = "yyyy-MM-dd-HHmm"
		let exportDate = Date()
		let exportStamp = stampFormatter.string(from: exportDate)
		
		var parts: [BackupExportPart] = []
		var uniqueModules: Set<BackupModuleKind> = []
		var totalItems = 0
		var fingerprint = ""
		
		do {
			// Part 0: Core Data (all non-matchDetails modules) if any non-empty module exists
			let hasPotentialCoreModules = !selectedModules.subtracting([.matchDetails]).isEmpty
			if hasPotentialCoreModules {
				try Task.checkCancellation()
				onProgress?("Building Core Data archive…")
				let coreResult: (part: BackupExportPart, fingerprint: String, kinds: Set<BackupModuleKind>)? = try await Task.detached(priority: .userInitiated) {
					let encoder = BackupCoders.makeEncoder()
					var builder = try BackupContainer.StreamingBuilder(
						createdAt: exportDate,
						appVersion: appVersion,
						players: playerSummaries,
						password: password,
						expectedModuleCount: max(1, selectedModules.count - 1)
					)
					let summary = try appendNonMatchModules(to: &builder, using: encoder)
					guard summary.moduleCount > 0 else { return nil }
					let built = try builder.finalize()
					let filename = "ReconBolt-Backup-\(exportStamp)-Core.rbbackup"
					let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
					try built.data.write(to: tempURL, options: .atomic)
					let part = BackupExportPart(
						fileURL: tempURL,
						byteCount: Int64(built.data.count),
						label: "Core Data & Settings",
						moduleCount: summary.moduleCount,
						itemCount: summary.totalItems
					)
					return (part, built.fingerprint, summary.kinds)
				}.value
				
				if let coreResult {
					parts.append(coreResult.part)
					uniqueModules.formUnion(coreResult.kinds)
					totalItems += coreResult.part.itemCount
					fingerprint = coreResult.fingerprint
				}
			}
			
			// Period Parts: sequential load -> encode -> write -> release RAM before next bucket
			for (index, bucket) in selectedBuckets.enumerated() {
				try Task.checkCancellation()
				onProgress?("Exporting \(bucket.displayTitle) (\(index + 1)/\(selectedBuckets.count))…")
				
				let periodMatches = await provider.matchDetailsManager.loadEntriesFromDiskOnly(for: bucket.matchIDs)
				guard !periodMatches.isEmpty else { continue }
				
				var periodIncognitoIDs: Set<User.ID> = []
				if playerFilter != nil && (selectedModules.contains(.users) || selectedModules.contains(.playerIdentities)) {
					for entry in periodMatches {
						for player in entry.object.players where player.gameName.isEmpty {
							periodIncognitoIDs.insert(player.id)
						}
					}
				}
				let periodUserIDs = selectedModules.contains(.users)
					? periodIncognitoIDs.intersection(inventory.userIDs)
					: []
				let periodIdentityIDs = selectedModules.contains(.playerIdentities)
					? periodIncognitoIDs.intersection(inventory.identityIDs)
					: []
				
				async let periodUsersTask: [LocalDataManager<User>.Entry] = periodUserIDs.isEmpty
					? []
					: provider.userManager.loadEntriesFromDiskOnly(for: periodUserIDs)
				async let periodIdentitiesTask: [LocalDataManager<Player.Identity>.Entry] = periodIdentityIDs.isEmpty
					? []
					: provider.playerIdentityManager.loadEntriesFromDiskOnly(for: periodIdentityIDs)
				
				let periodUsers = await periodUsersTask
				let periodIdentities = await periodIdentitiesTask
				
				let periodResult: (part: BackupExportPart, fingerprint: String, kinds: Set<BackupModuleKind>) = try await Task.detached(priority: .userInitiated) {
					let encoder = BackupCoders.makeEncoder()
					var builder = try BackupContainer.StreamingBuilder(
						createdAt: exportDate,
						appVersion: appVersion,
						players: playerSummaries,
						password: password,
						expectedModuleCount: 3
					)
					var modCount = 0
					var itemsCount = 0
					var kinds: Set<BackupModuleKind> = [.matchDetails]
					
					let matchJSON = try encoder.encode(periodMatches)
					try builder.addModule(
						kindID: BackupModuleKind.matchDetails.rawValue,
						schemaVersion: BackupModuleKind.currentSchemaVersion,
						itemCount: periodMatches.count,
						rawJSON: matchJSON
					)
					modCount += 1
					itemsCount += periodMatches.count
					
					if !periodUsers.isEmpty {
						let uJSON = try encoder.encode(periodUsers)
						try builder.addModule(
							kindID: BackupModuleKind.users.rawValue,
							schemaVersion: BackupModuleKind.currentSchemaVersion,
							itemCount: periodUsers.count,
							rawJSON: uJSON
						)
						modCount += 1
						itemsCount += periodUsers.count
						kinds.insert(.users)
					}
					if !periodIdentities.isEmpty {
						let idJSON = try encoder.encode(periodIdentities)
						try builder.addModule(
							kindID: BackupModuleKind.playerIdentities.rawValue,
							schemaVersion: BackupModuleKind.currentSchemaVersion,
							itemCount: periodIdentities.count,
							rawJSON: idJSON
						)
						modCount += 1
						itemsCount += periodIdentities.count
						kinds.insert(.playerIdentities)
					}
					
					let built = try builder.finalize()
					let filename = "ReconBolt-Backup-\(exportStamp)-Matches-\(bucket.shortFilenameTag).rbbackup"
					let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
					try built.data.write(to: tempURL, options: .atomic)
					let part = BackupExportPart(
						fileURL: tempURL,
						byteCount: Int64(built.data.count),
						label: bucket.displayTitle,
						moduleCount: modCount,
						itemCount: itemsCount
					)
					return (part, built.fingerprint, kinds)
				}.value
				
				parts.append(periodResult.part)
				uniqueModules.formUnion(periodResult.kinds)
				totalItems += periodResult.part.itemCount
				if fingerprint.isEmpty {
					fingerprint = periodResult.fingerprint
				}
			}
			
			guard !parts.isEmpty else {
				throw BackupError.emptySelection
			}
			
			return BackupExportResult(
				parts: parts,
				moduleCount: uniqueModules.count,
				totalItems: totalItems,
				playerCount: playerSummaries.count,
				fingerprint: fingerprint,
				isEncrypted: password?.isEmpty == false
			)
		} catch {
			for part in parts {
				try? FileManager.default.removeItem(at: part.fileURL)
			}
			throw error
		}
	}
	
	// MARK: - Inspection & Unlock
	
	static func inspectBackup(at url: URL) async throws -> VerifiedBackupArchive {
		let accessed = url.startAccessingSecurityScopedResource()
		defer {
			if accessed {
				url.stopAccessingSecurityScopedResource()
			}
		}
		
		let data = try await Task.detached(priority: .userInitiated) {
			let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
			if let fileSize = attrs?[.size] as? NSNumber, fileSize.int64Value > Int64(maxBackupFileBytes) {
				throw BackupError.invalidFormat("Backup file exceeds maximum supported size.")
			}
			let rawData = try Data(contentsOf: url, options: .mappedIfSafe)
			guard rawData.count <= maxBackupFileBytes else {
				throw BackupError.invalidFormat("Backup file exceeds maximum supported size.")
			}
			return rawData
		}.value
		
		return try await Task.detached(priority: .userInitiated) {
			try BackupContainer.inspectArchive(data)
		}.value
	}
	
	static func unlockBackup(
		_ archive: VerifiedBackupArchive,
		password: String
	) async throws -> SymmetricKey {
		try await Task.detached(priority: .userInitiated) {
			try BackupContainer.unlockEncryptionKey(for: archive, password: password)
		}.value
	}
	
	// MARK: - Import (2-Phase: Validate All -> Commit Atomically)
	
	private struct ValidatedImportPayload {
		var matchLists: [LocalDataManager<MatchList>.Entry]?
		var matchDetails: [LocalDataManager<MatchDetails>.Entry]?
		var careerSummaries: [LocalDataManager<CareerSummary>.Entry]?
		var users: [LocalDataManager<User>.Entry]?
		var playerIdentities: [LocalDataManager<Player.Identity>.Entry]?
		var mergedIdentitiesToImport: [LocalDataManager<Player.Identity>.Entry]?
		var explicitIdentityCount: Int?
		var usernameHistory: [User.ID: [NameHistoryRecord]]?
		var bookmarks: [BookmarkList.Entry]?
		var lookupHistory: [LookupHistory.Entry]?
		var shopHistory: [ShopHistoryDay]?
		var seasonGoals: [SeasonGoal]?
		var progressTimeline: [ProgressTimelinePoint]?
		var loadoutPresets: [LoadoutPreset]?
		var favoritesPresets: [FavoritesPreset]?
		var settingsSnapshots: [PlayerSettingsSnapshot]?
		var socialFriends: [String: SocialFriendsBackup]?
		var socialMessages: [String: [String: [XMPPChatMessage]]]?
		var wishlist: [WishlistEntry]?
		var lineupFavorites: [LineupGuide]?
		var profileStudioDesigns: [ProfileStudioDesign]?
		var savedCrosshairs: [CrosshairProfile]?
		var appSettings: AppSettings.BackupSnapshot?
		var skippedUnknownModules: [String] = []
	}
	
	@MainActor
	static func importBackup(
		archive: VerifiedBackupArchive,
		encryptionKey: SymmetricKey?,
		options: BackupImportOptions,
		stores: BackupStores
	) async throws -> BackupImportSummary {
		guard !options.selectedModules.isEmpty else {
			throw BackupError.emptySelection
		}
		
		// Phase 1: Extract, decode, and strictly validate ALL selected modules off-MainActor before touching any store.
		let validated = try await Task.detached(priority: .userInitiated) {
			let decoder = BackupCoders.makeDecoder()
			var payload = ValidatedImportPayload()
			
			for descriptor in archive.manifest.modules {
				guard let kind = descriptor.knownKind else {
					payload.skippedUnknownModules.append(descriptor.id)
					continue
				}
				guard options.selectedModules.contains(kind) else { continue }
				
				let rawJSON = try BackupContainer.extractModuleJSON(
					descriptor: descriptor,
					from: archive,
					encryptionKey: encryptionKey
				)
				
				switch kind {
				case .matchLists:
					let entries = try decoder.decode([LocalDataManager<MatchList>.Entry].self, from: rawJSON)
					try BackupSemanticValidator.validateMatchLists(entries)
					payload.matchLists = entries
					
				case .matchDetails:
					let entries = try decoder.decode([LocalDataManager<MatchDetails>.Entry].self, from: rawJSON)
					try BackupSemanticValidator.validateMatchDetails(entries)
					payload.matchDetails = entries
					
				case .careerSummaries:
					let entries = try decoder.decode([LocalDataManager<CareerSummary>.Entry].self, from: rawJSON)
					try BackupSemanticValidator.validateCareerSummaries(entries)
					payload.careerSummaries = entries
					
				case .users:
					let entries = try decoder.decode([LocalDataManager<User>.Entry].self, from: rawJSON)
					try BackupSemanticValidator.validateUsers(entries)
					payload.users = entries
					
				case .playerIdentities:
					let entries = try decoder.decode([LocalDataManager<Player.Identity>.Entry].self, from: rawJSON)
					try BackupSemanticValidator.validatePlayerIdentities(entries)
					payload.playerIdentities = entries
					
				case .usernameHistory:
					let records = try decoder.decode([User.ID: [NameHistoryRecord]].self, from: rawJSON)
					try BackupSemanticValidator.validateUsernameHistory(records)
					payload.usernameHistory = records
					
				case .bookmarks:
					let entries = try decoder.decode([BookmarkList.Entry].self, from: rawJSON)
					try BackupSemanticValidator.validateBookmarks(entries)
					payload.bookmarks = entries
					
				case .lookupHistory:
					let entries = try decoder.decode([LookupHistory.Entry].self, from: rawJSON)
					try BackupSemanticValidator.validateLookupHistory(entries)
					payload.lookupHistory = entries
					
				case .shopHistory:
					let days = try decoder.decode([ShopHistoryDay].self, from: rawJSON)
					try BackupSemanticValidator.validateShopHistory(days)
					payload.shopHistory = days
					
				case .seasonGoals:
					let goals = try decoder.decode([SeasonGoal].self, from: rawJSON)
					try BackupSemanticValidator.validateSeasonGoals(goals)
					payload.seasonGoals = goals
					
				case .progressTimeline:
					let points = try decoder.decode([ProgressTimelinePoint].self, from: rawJSON)
					try BackupSemanticValidator.validateProgressTimeline(points)
					payload.progressTimeline = points
					
				case .loadoutPresets:
					let presets = try decoder.decode([LoadoutPreset].self, from: rawJSON)
					try BackupSemanticValidator.validateLoadoutPresets(presets)
					payload.loadoutPresets = presets
					
				case .favoritesPresets:
					let favorites = try decoder.decode([FavoritesPreset].self, from: rawJSON)
					try BackupSemanticValidator.validateFavoritesPresets(favorites)
					payload.favoritesPresets = favorites
					
				case .settingsSnapshots:
					let snapshots = try decoder.decode([PlayerSettingsSnapshot].self, from: rawJSON)
					try BackupSemanticValidator.validateSettingsSnapshots(snapshots)
					payload.settingsSnapshots = snapshots
					
				case .socialFriends:
					let friends = try decoder.decode([String: SocialFriendsBackup].self, from: rawJSON)
					try BackupSemanticValidator.validateSocialFriends(friends)
					payload.socialFriends = friends
					
				case .socialMessages:
					let messages = try decoder.decode([String: [String: [XMPPChatMessage]]].self, from: rawJSON)
					try BackupSemanticValidator.validateSocialMessages(messages)
					payload.socialMessages = messages
					
				case .wishlist:
					let entries = try decoder.decode([WishlistEntry].self, from: rawJSON)
					try BackupSemanticValidator.validateWishlist(entries)
					payload.wishlist = entries
					
				case .lineupFavorites:
					let guides = try decoder.decode([LineupGuide].self, from: rawJSON)
					try BackupSemanticValidator.validateLineupFavorites(guides)
					payload.lineupFavorites = guides
					
				case .profileStudioDesigns:
					let designs = try decoder.decode([ProfileStudioDesign].self, from: rawJSON)
					try BackupSemanticValidator.validateProfileStudioDesigns(designs)
					payload.profileStudioDesigns = designs
					
				case .savedCrosshairs:
					let crosshairs = try decoder.decode([CrosshairProfile].self, from: rawJSON)
					try BackupSemanticValidator.validateSavedCrosshairs(crosshairs)
					payload.savedCrosshairs = crosshairs
					
				case .appSettings:
					let settings = try decoder.decode(AppSettings.BackupSnapshot.self, from: rawJSON)
					try BackupSemanticValidator.validateAppSettings(settings)
					payload.appSettings = settings
				}
			}
			
			if !options.allManifestPlayersSelected {
				let selectedPlayers = options.selectedPlayerIDs
				let lowerSelectedKeys = Set(selectedPlayers.map { $0.description.lowercased() })
				
				if let lists = payload.matchLists {
					payload.matchLists = lists.filter { selectedPlayers.contains($0.id) }
				}
				
				let linkedMatchIDs = (payload.matchLists ?? [])
					.reduce(into: Set<Match.ID>()) { $0.formUnion($1.object.matches.map(\.id)) }
				
				if let details = payload.matchDetails {
					payload.matchDetails = details.filter { entry in
						if linkedMatchIDs.contains(entry.id) { return true }
						return entry.object.players.contains { selectedPlayers.contains($0.id) }
					}
				}
				
				var matchParticipantIDs: Set<User.ID> = []
				for entry in payload.matchDetails ?? [] {
					for player in entry.object.players {
						matchParticipantIDs.insert(player.id)
					}
				}
				let userAndIdentityAllowed = selectedPlayers.union(matchParticipantIDs)
				
				if let careers = payload.careerSummaries {
					payload.careerSummaries = careers.filter { selectedPlayers.contains($0.id) }
				}
				if let users = payload.users {
					payload.users = users.filter { userAndIdentityAllowed.contains($0.id) }
				}
				if let identities = payload.playerIdentities {
					payload.playerIdentities = identities.filter { userAndIdentityAllowed.contains($0.id) }
				}
				if let usernames = payload.usernameHistory {
					payload.usernameHistory = usernames.filter { selectedPlayers.contains($0.key) }
				}
				if let bookmarks = payload.bookmarks {
					payload.bookmarks = bookmarks.filter { selectedPlayers.contains($0.user) }
				}
				if let lookups = payload.lookupHistory {
					payload.lookupHistory = lookups.filter { selectedPlayers.contains($0.user) }
				}
				if let shop = payload.shopHistory {
					payload.shopHistory = shop.filter { selectedPlayers.contains($0.accountID) }
				}
				if let goals = payload.seasonGoals {
					payload.seasonGoals = goals.filter { goal in
						guard let id = goal.accountID else { return !selectedPlayers.isEmpty }
						return selectedPlayers.contains(id)
					}
				}
				if let progress = payload.progressTimeline {
					payload.progressTimeline = progress.filter { selectedPlayers.contains($0.accountID) }
				}
				if let presets = payload.loadoutPresets {
					payload.loadoutPresets = presets.filter { preset in
						guard let id = preset.accountID else { return !selectedPlayers.isEmpty }
						return selectedPlayers.contains(id)
					}
				}
				if let favPresets = payload.favoritesPresets {
					payload.favoritesPresets = favPresets.filter { preset in
						guard let id = preset.accountID else { return !selectedPlayers.isEmpty }
						return selectedPlayers.contains(id)
					}
				}
				if let snapshots = payload.settingsSnapshots {
					payload.settingsSnapshots = snapshots.filter { snapshot in
						guard let id = snapshot.accountID else { return !selectedPlayers.isEmpty }
						return selectedPlayers.contains(id)
					}
				}
				if let friends = payload.socialFriends {
					payload.socialFriends = friends.filter { lowerSelectedKeys.contains($0.key.lowercased()) }
				}
				if let messages = payload.socialMessages {
					payload.socialMessages = messages.filter { lowerSelectedKeys.contains($0.key.lowercased()) }
				}
			}
			
			let derivedIdentities: [LocalDataManager<Player.Identity>.Entry]
			if let matchDetails = payload.matchDetails, !matchDetails.isEmpty {
				var list: [LocalDataManager<Player.Identity>.Entry] = []
				list.reserveCapacity(matchDetails.count * 10)
				for entry in matchDetails {
					let gameStart = entry.object.matchInfo.gameStart
					for player in entry.object.players {
						list.append(LocalDataManager<Player.Identity>.Entry(
							lastUpdate: gameStart,
							object: player.identity
						))
					}
				}
				derivedIdentities = list
			} else {
				derivedIdentities = []
			}
			if payload.playerIdentities != nil || !derivedIdentities.isEmpty {
				var mergedByID: [User.ID: LocalDataManager<Player.Identity>.Entry] = Dictionary(
					minimumCapacity: (payload.playerIdentities?.count ?? 0) + derivedIdentities.count
				)
				for entry in derivedIdentities {
					if let existing = mergedByID[entry.id], existing.lastUpdate >= entry.lastUpdate {
						continue
					}
					mergedByID[entry.id] = entry
				}
				for entry in payload.playerIdentities ?? [] {
					if let existing = mergedByID[entry.id], existing.lastUpdate > entry.lastUpdate {
						continue
					}
					mergedByID[entry.id] = entry
				}
				payload.mergedIdentitiesToImport = Array(mergedByID.values)
				payload.explicitIdentityCount = payload.playerIdentities?.count
				payload.playerIdentities = nil
			}
			
			return payload
		}.value
		
		// Phase 2: Commit validated data into stores.
		await waitUntilStoresLoaded(stores)
		let replaceAll = (options.mode == .replace)
		let provider = LocalDataProvider.shared
		var counts: [BackupModuleKind: Int] = [:]
		
		if let matchLists = validated.matchLists {
			counts[.matchLists] = try await provider.matchListManager.importMatchLists(matchLists, replaceAll: replaceAll)
		}
		if let matchDetails = validated.matchDetails {
			counts[.matchDetails] = try await provider.matchDetailsManager.importEntries(matchDetails, replaceAll: replaceAll)
		}
		if let careers = validated.careerSummaries {
			counts[.careerSummaries] = try await provider.careerSummaryManager.importEntries(careers, replaceAll: replaceAll)
		}
		if let users = validated.users {
			counts[.users] = try await provider.userManager.importEntries(users, replaceAll: replaceAll)
		}
		if let mergedIdentities = validated.mergedIdentitiesToImport {
			let hasExplicitIdentities = validated.explicitIdentityCount != nil
			let importedCount = try await provider.playerIdentityManager.importEntries(
				mergedIdentities,
				replaceAll: replaceAll && hasExplicitIdentities
			)
			if let explicitCount = validated.explicitIdentityCount {
				counts[.playerIdentities] = min(importedCount, explicitCount)
			}
		}
		if let usernames = validated.usernameHistory {
			counts[.usernameHistory] = await stores.usernameHistoryStore.importRecords(usernames, replaceAll: replaceAll)
		}
		if let bookmarks = validated.bookmarks {
			counts[.bookmarks] = stores.bookmarkList.importBookmarks(bookmarks, replaceAll: replaceAll)
		}
		if let lookups = validated.lookupHistory {
			counts[.lookupHistory] = LookupHistory.importEntries(lookups, replaceAll: replaceAll)
		}
		if let shop = validated.shopHistory {
			counts[.shopHistory] = await stores.shopHistoryStore.importDays(shop, replaceAll: replaceAll)
		}
		if let goals = validated.seasonGoals {
			counts[.seasonGoals] = await stores.seasonGoalStore.importGoals(goals, replaceAll: replaceAll)
		}
		if let progress = validated.progressTimeline {
			counts[.progressTimeline] = await stores.progressTimelineStore.importPoints(progress, replaceAll: replaceAll)
		}
		if let presets = validated.loadoutPresets {
			counts[.loadoutPresets] = await stores.loadoutPresetManager.importPresets(presets, replaceAll: replaceAll)
		}
		if let favPresets = validated.favoritesPresets {
			counts[.favoritesPresets] = await stores.loadoutPresetManager.importFavoritesPresets(favPresets, replaceAll: replaceAll)
		}
		if let snapshots = validated.settingsSnapshots {
			counts[.settingsSnapshots] = await stores.playerSettingsSnapshotStore.importSnapshots(snapshots, replaceAll: replaceAll)
		}
		if let friends = validated.socialFriends {
			counts[.socialFriends] = await stores.socialManager.importSocialFriends(friends, replaceAll: replaceAll)
		}
		if let messages = validated.socialMessages {
			counts[.socialMessages] = await stores.socialManager.importSocialMessages(messages, replaceAll: replaceAll)
		}
		if let wishlist = validated.wishlist {
			counts[.wishlist] = await stores.wishlistManager.importEntries(wishlist, replaceAll: replaceAll)
		}
		if let lineups = validated.lineupFavorites {
			counts[.lineupFavorites] = await stores.lineupsManager.importFavorites(lineups, replaceAll: replaceAll)
		}
		if let designs = validated.profileStudioDesigns {
			counts[.profileStudioDesigns] = ProfileStudioStore.importDesignsFromBackup(designs, replaceAll: replaceAll)
		}
		if let crosshairs = validated.savedCrosshairs {
			counts[.savedCrosshairs] = SavedCrosshairStore.importCrosshairsFromBackup(crosshairs, replaceAll: replaceAll)
		}
		if let appSettings = validated.appSettings {
			stores.settings.applySnapshot(appSettings)
			counts[.appSettings] = 1
		}
		
		// Recalculate derived accolades & group performance caches from validated MatchDetails
		if let matchDetails = validated.matchDetails {
			if replaceAll {
				AccoladesCacheStore.shared.clearAll()
				GroupPerformanceCacheStore.shared.clearAll()
			} else if !matchDetails.isEmpty {
				let importedIDs = matchDetails.map(\.id)
				AccoladesCacheStore.shared.remove(matchIDs: importedIDs)
				GroupPerformanceCacheStore.shared.remove(matchIDs: importedIDs)
			}
			var affectedUsers = Set((validated.matchLists ?? []).map(\.id))
			if !options.allManifestPlayersSelected {
				affectedUsers.formUnion(options.selectedPlayerIDs)
			} else {
				affectedUsers.formUnion(stores.accountManager.storedAccounts)
				affectedUsers.formUnion(stores.bookmarkList.bookmarks.map(\.user))
			}
			await AccoladesCacheStore.shared.refreshForImportedUsers(affectedUsers)
			await GroupPerformanceCacheStore.shared.refreshForImportedUsers(affectedUsers)
		} else if validated.matchLists != nil {
			var affectedUsers = Set((validated.matchLists ?? []).map(\.id))
			if options.allManifestPlayersSelected {
				affectedUsers.formUnion(stores.accountManager.storedAccounts)
				affectedUsers.formUnion(stores.bookmarkList.bookmarks.map(\.user))
			}
			await AccoladesCacheStore.shared.refreshForImportedUsers(affectedUsers)
			await GroupPerformanceCacheStore.shared.refreshForImportedUsers(affectedUsers)
		}
		
		return BackupImportSummary(
			trustStatus: archive.trustStatus,
			mode: options.mode,
			importedCounts: counts,
			skippedUnknownModules: validated.skippedUnknownModules
		)
	}
}
