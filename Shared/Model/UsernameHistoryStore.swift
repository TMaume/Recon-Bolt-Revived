import ReconBoltWidgetCore
import Foundation
import ValorantAPI

struct NameHistoryRecord: Identifiable, Codable, Equatable, Sendable {
	var id = UUID()
	var gameName: String
	var tagLine: String
	var firstSeen: Date
	var lastSeen: Date
	
	var displayName: String {
		"\(gameName) #\(tagLine)"
	}
}

struct NameHistoryFriendEntry: Sendable {
	let id: User.ID
	let gameName: String
	let tagLine: String
	let seenAt: Date
}

struct PlayerNameTimeline: Identifiable, Equatable, Sendable {
	var id: User.ID
	var records: [NameHistoryRecord]
	var previousRecords: [NameHistoryRecord]
	var category: NameHistoryCategory
	var searchableText: String
	
	var latest: NameHistoryRecord? {
		records.first
	}
	
	var hasRenames: Bool {
		records.count > 1
	}
}

enum NameHistoryCategory: String, Hashable, CaseIterable, Sendable {
	case own
	case friend
	case party
	case otherAccountFriend
	case otherAccountParty
	case other
	
	var label: String {
		switch self {
		case .own: return String(localized: "You")
		case .friend: return String(localized: "Friend")
		case .party: return String(localized: "Party")
		case .otherAccountFriend: return String(localized: "Friend (Other)")
		case .otherAccountParty: return String(localized: "Party (Other)")
		case .other: return String(localized: "Other")
		}
	}
	
	/// Lower value = evicted first when hitting maxTrackedPlayers.
	var retentionPriority: Int {
		switch self {
		case .other: return 0
		case .otherAccountParty: return 1
		case .party: return 2
		case .otherAccountFriend: return 3
		case .friend: return 4
		case .own: return 5
		}
	}
}

@MainActor
final class UsernameHistoryStore: ObservableObject {
	static let shared = UsernameHistoryStore()
	
	private struct PersistedPartyMembers: Codable {
		var byAccount: [User.ID: [User.ID]] = [:]
		var legacyUnattributed: [User.ID] = []
		var backfilledAccountIDs: [User.ID] = []
	}
	
	private struct ExtractedPartyChunk: Sendable {
		var pairs: [(owner: User.ID, mate: User.ID)]
		var entries: [(id: User.ID, gameName: String, tagLine: String, seenAt: Date)]
	}
	
	@Published private(set) var recordsByPlayer: [User.ID: [NameHistoryRecord]] = [:]
	@Published private(set) var cachedTimelines: [PlayerNameTimeline] = []
	@Published private(set) var renamedTimelines: [PlayerNameTimeline] = []
	@Published private(set) var renamedCount: Int = 0
	@Published private(set) var timelinesRevision: Int = 0
	@Published private(set) var isPreparingMultiAccountScope: Bool = false
	
	private(set) var ownAccountIDs: Set<User.ID> = []
	private(set) var activeAccountID: User.ID?
	private(set) var currentFriendIDs: Set<User.ID> = []
	private(set) var otherAccountFriendIDs: Set<User.ID> = []
	var friendIDs: Set<User.ID> { currentFriendIDs.union(otherAccountFriendIDs) }
	
	private(set) var currentPartyMemberIDs: Set<User.ID> = []
	private(set) var otherAccountPartyMemberIDs: Set<User.ID> = []
	var partyMemberIDs: Set<User.ID> { currentPartyMemberIDs.union(otherAccountPartyMemberIDs) }
	
	private var partyMemberOrderByAccount: [User.ID: [User.ID]] = [:]
	private var partyMemberSetsByAccount: [User.ID: Set<User.ID>] = [:]
	private var legacyUnattributedPartyMembers: [User.ID] = []
	private var legacyUnattributedPartySet: Set<User.ID> = []
	private var backfilledMatchScanAccounts: Set<User.ID> = []
	
	private let filename = "UsernameHistory.v1.json"
	private let legacyPartyMembersFilename = "NameHistoryPartyMembers.v1.json"
	private let partyMembersFilename = "NameHistoryPartyMembers.v2.json"
	private var hasLoadedFromDisk = false
	private var initialLoadTask: Task<Void, Never>?
	private var activeBackfillTask: Task<Void, Never>?
	private var debouncedSaveTask: Task<Void, Never>?
	private var partySaveTask: Task<Void, Never>?
	private var lastDiskReconcileDate: Date?
	
	private var tracksFriends: Bool {
		UserDefaults.standard.object(forKey: AppSettings.NameHistoryKeys.trackFriends) as? Bool ?? true
	}
	
	private var tracksParty: Bool {
		UserDefaults.standard.object(forKey: AppSettings.NameHistoryKeys.trackParty) as? Bool ?? true
	}
	
	private var tracksOthers: Bool {
		UserDefaults.standard.object(forKey: AppSettings.NameHistoryKeys.trackOthers) as? Bool ?? false
	}
	
	private static let maxTrackedPartyMembersPerAccount = 500
	private static let maxTrackedPlayers = 3_000
	
	init() {
		initialLoadTask = Task { @MainActor [weak self] in
			guard let self else { return }
			async let diskRecordsTask = LocalJSONStore.loadAsync([User.ID: [NameHistoryRecord]].self, from: self.filename)
			async let diskPartyV2Task = LocalJSONStore.loadAsync(PersistedPartyMembers.self, from: self.partyMembersFilename)
			
			let loadedPartyV2 = await diskPartyV2Task
			var needsPartyPersist = false
			if let loadedPartyV2 {
				self.mergeLoadedPartyMembers(loadedPartyV2)
			} else {
				let loadedLegacy = await LocalJSONStore.loadAsync([User.ID].self, from: self.legacyPartyMembersFilename) ?? []
				if !loadedLegacy.isEmpty {
					self.mergeLoadedPartyMembers(PersistedPartyMembers(legacyUnattributed: loadedLegacy))
					needsPartyPersist = true
				}
			}
			if needsPartyPersist {
				self.schedulePartyMembersPersist()
			}
			
			let diskRecords = await diskRecordsTask ?? [:]
			await self.mergeDiskRecords(diskRecords)
		}
	}
	
	func category(for id: User.ID) -> NameHistoryCategory {
		if ownAccountIDs.contains(id) { return .own }
		if currentFriendIDs.contains(id) { return .friend }
		if currentPartyMemberIDs.contains(id) { return .party }
		if otherAccountFriendIDs.contains(id) { return .otherAccountFriend }
		if otherAccountPartyMemberIDs.contains(id) { return .otherAccountParty }
		return .other
	}
	
	func shouldTrack(
		_ id: User.ID,
		tracksFriends: Bool? = nil,
		tracksParty: Bool? = nil,
		tracksOthers: Bool? = nil
	) -> Bool {
		switch category(for: id) {
		case .own: return true
		case .friend, .otherAccountFriend: return tracksFriends ?? self.tracksFriends
		case .party, .otherAccountParty: return tracksParty ?? self.tracksParty
		case .other: return tracksOthers ?? self.tracksOthers
		}
	}
	
	func outOfScopeCount(tracksFriends: Bool, tracksParty: Bool, tracksOthers: Bool) -> Int {
		var count = 0
		for timeline in cachedTimelines {
			if !shouldTrack(
				timeline.id,
				tracksFriends: tracksFriends,
				tracksParty: tracksParty,
				tracksOthers: tracksOthers
			) {
				count += 1
			}
		}
		return count
	}
	
	func updateOwnAccounts(_ ids: Set<User.ID>, activeAccountID: User.ID?) {
		let ownChanged = ownAccountIDs != ids
		let activeChanged = self.activeAccountID != activeAccountID
		guard ownChanged || activeChanged else { return }
		if ownChanged {
			ownAccountIDs = ids
		}
		if activeChanged {
			self.activeAccountID = activeAccountID
		}
		if ownChanged {
			currentFriendIDs.subtract(ids)
			otherAccountFriendIDs.subtract(ids)
		}
		let didChangeParty = recomputeDerivedPartySets()
		if !didChangeParty {
			refreshTimelineCategoriesIfNeeded()
		}
	}
	
	func updateOwnAccountIDs(_ ids: Set<User.ID>) {
		updateOwnAccounts(ids, activeAccountID: activeAccountID)
	}
	
	func updateActiveFriends(_ ids: Set<User.ID>) {
		let filtered = ids.subtracting(ownAccountIDs)
		guard currentFriendIDs != filtered else { return }
		currentFriendIDs = filtered
		refreshTimelineCategoriesIfNeeded()
	}
	
	func updateFriends(_ ids: Set<User.ID>) {
		updateActiveFriends(ids)
	}
	
	func updateMultiAccountFriends(
		active: Set<User.ID>,
		otherAccounts: Set<User.ID>,
		otherAccountEntries: [NameHistoryFriendEntry]
	) {
		let filteredActive = active.subtracting(ownAccountIDs)
		let filteredOther = otherAccounts.subtracting(ownAccountIDs)
		let changed = (currentFriendIDs != filteredActive) || (otherAccountFriendIDs != filteredOther)
		currentFriendIDs = filteredActive
		otherAccountFriendIDs = filteredOther
		if changed {
			refreshTimelineCategoriesIfNeeded()
		}
		if !otherAccountEntries.isEmpty && tracksFriends {
			let entries = otherAccountEntries.map {
				(id: $0.id, gameName: $0.gameName, tagLine: $0.tagLine, seenAt: $0.seenAt)
			}
			recordEntries(entries)
		}
	}
	
	nonisolated static func registerPartyMembers(_ ids: [User.ID], forAccount ownerID: User.ID? = nil) {
		let rawIDs = ids.map(\.description)
		let rawOwner = ownerID?.description
		guard !rawIDs.isEmpty else { return }
		Task { @MainActor in
			let resolved = rawIDs.compactMap { User.ID($0) }
			let resolvedOwner = rawOwner.flatMap { User.ID($0) }
			shared.registerPartyMembers(resolved, forAccount: resolvedOwner)
		}
	}
	
	func registerPartyMembers(_ ids: [User.ID], forAccount ownerID: User.ID? = nil) {
		guard !ids.isEmpty else { return }
		let filteredMates = ids.filter { !ownAccountIDs.contains($0) }
		guard !filteredMates.isEmpty else { return }
		
		var didChange = false
		if let ownerID {
			didChange = mergePartyMemberIDs(filteredMates, forAccount: ownerID)
			didChange = removeFromLegacyUnattributed(filteredMates) || didChange
		} else {
			let owners = ids.filter { ownAccountIDs.contains($0) }
			if !owners.isEmpty {
				for owner in owners {
					didChange = mergePartyMemberIDs(filteredMates, forAccount: owner) || didChange
				}
				didChange = removeFromLegacyUnattributed(filteredMates) || didChange
			} else if let active = activeAccountID {
				didChange = mergePartyMemberIDs(filteredMates, forAccount: active)
				didChange = removeFromLegacyUnattributed(filteredMates) || didChange
			} else {
				didChange = mergeLegacyUnattributedPartyMembers(filteredMates)
			}
		}
		
		if didChange {
			recomputeDerivedPartySets()
			schedulePartyMembersPersist()
		}
	}
	
	private func mergeLoadedPartyMembers(_ persisted: PersistedPartyMembers) {
		for (accountID, diskOrder) in persisted.byAccount {
			let inMemoryOrder = partyMemberOrderByAccount[accountID] ?? []
			var mergedOrder: [User.ID] = []
			var mergedSet: Set<User.ID> = []
			mergedOrder.reserveCapacity(diskOrder.count + inMemoryOrder.count)
			for id in diskOrder where !ownAccountIDs.contains(id) {
				if mergedSet.insert(id).inserted {
					mergedOrder.append(id)
				}
			}
			for id in inMemoryOrder where !ownAccountIDs.contains(id) {
				if mergedSet.insert(id).inserted {
					mergedOrder.append(id)
				} else if let idx = mergedOrder.firstIndex(of: id), idx < mergedOrder.count - 1 {
					mergedOrder.remove(at: idx)
					mergedOrder.append(id)
				}
			}
			if mergedOrder.count > Self.maxTrackedPartyMembersPerAccount {
				let excess = mergedOrder.count - Self.maxTrackedPartyMembersPerAccount
				for removed in mergedOrder.prefix(excess) {
					mergedSet.remove(removed)
				}
				mergedOrder.removeFirst(excess)
			}
			partyMemberOrderByAccount[accountID] = mergedOrder
			partyMemberSetsByAccount[accountID] = mergedSet
		}
		
		let attributedIDs = partyMemberSetsByAccount.values.reduce(into: Set<User.ID>()) { $0.formUnion($1) }
		let inMemoryLegacy = legacyUnattributedPartyMembers
		var mergedLegacy: [User.ID] = []
		var mergedLegacySet: Set<User.ID> = []
		for id in persisted.legacyUnattributed where !ownAccountIDs.contains(id) && !attributedIDs.contains(id) {
			if mergedLegacySet.insert(id).inserted {
				mergedLegacy.append(id)
			}
		}
		for id in inMemoryLegacy where !ownAccountIDs.contains(id) && !attributedIDs.contains(id) {
			if mergedLegacySet.insert(id).inserted {
				mergedLegacy.append(id)
			}
		}
		if mergedLegacy.count > Self.maxTrackedPartyMembersPerAccount {
			let excess = mergedLegacy.count - Self.maxTrackedPartyMembersPerAccount
			for removed in mergedLegacy.prefix(excess) {
				mergedLegacySet.remove(removed)
			}
			mergedLegacy.removeFirst(excess)
		}
		legacyUnattributedPartyMembers = mergedLegacy
		legacyUnattributedPartySet = mergedLegacySet
		backfilledMatchScanAccounts.formUnion(persisted.backfilledAccountIDs)
		recomputeDerivedPartySets()
	}
	
	private func mergePartyMemberIDs(_ ids: [User.ID], forAccount accountID: User.ID) -> Bool {
		var order = partyMemberOrderByAccount[accountID] ?? []
		var set = partyMemberSetsByAccount[accountID] ?? []
		var didChange = false
		
		for id in ids where !ownAccountIDs.contains(id) {
			if set.insert(id).inserted {
				order.append(id)
				didChange = true
			} else if let idx = order.firstIndex(of: id), idx < order.count - 1 {
				order.remove(at: idx)
				order.append(id)
				didChange = true
			}
		}
		if order.count > Self.maxTrackedPartyMembersPerAccount {
			let excess = order.count - Self.maxTrackedPartyMembersPerAccount
			for removed in order.prefix(excess) {
				set.remove(removed)
			}
			order.removeFirst(excess)
			didChange = true
		}
		if didChange {
			partyMemberOrderByAccount[accountID] = order
			partyMemberSetsByAccount[accountID] = set
		}
		return didChange
	}
	
	private func mergeLegacyUnattributedPartyMembers(_ ids: [User.ID]) -> Bool {
		var didChange = false
		for id in ids where !ownAccountIDs.contains(id) {
			if legacyUnattributedPartySet.insert(id).inserted {
				legacyUnattributedPartyMembers.append(id)
				didChange = true
			} else if let idx = legacyUnattributedPartyMembers.firstIndex(of: id), idx < legacyUnattributedPartyMembers.count - 1 {
				legacyUnattributedPartyMembers.remove(at: idx)
				legacyUnattributedPartyMembers.append(id)
				didChange = true
			}
		}
		if legacyUnattributedPartyMembers.count > Self.maxTrackedPartyMembersPerAccount {
			let excess = legacyUnattributedPartyMembers.count - Self.maxTrackedPartyMembersPerAccount
			for removed in legacyUnattributedPartyMembers.prefix(excess) {
				legacyUnattributedPartySet.remove(removed)
			}
			legacyUnattributedPartyMembers.removeFirst(excess)
			didChange = true
		}
		return didChange
	}
	
	private func removeFromLegacyUnattributed(_ ids: [User.ID]) -> Bool {
		guard !legacyUnattributedPartySet.isEmpty else { return false }
		var removedAny = false
		for id in ids {
			if legacyUnattributedPartySet.remove(id) != nil {
				removedAny = true
			}
		}
		if removedAny {
			legacyUnattributedPartyMembers.removeAll { !legacyUnattributedPartySet.contains($0) }
		}
		return removedAny
	}
	
	@discardableResult
	private func recomputeDerivedPartySets() -> Bool {
		var newCurrent: Set<User.ID> = legacyUnattributedPartySet
		if let activeAccountID, let activeSet = partyMemberSetsByAccount[activeAccountID] {
			newCurrent.formUnion(activeSet)
		}
		newCurrent.subtract(ownAccountIDs)
		
		var newOther: Set<User.ID> = []
		for accountID in ownAccountIDs where accountID != activeAccountID {
			if let accountSet = partyMemberSetsByAccount[accountID] {
				newOther.formUnion(accountSet)
			}
		}
		newOther.subtract(ownAccountIDs)
		newOther.subtract(newCurrent)
		
		guard currentPartyMemberIDs != newCurrent || otherAccountPartyMemberIDs != newOther else {
			return false
		}
		currentPartyMemberIDs = newCurrent
		otherAccountPartyMemberIDs = newOther
		refreshTimelineCategoriesIfNeeded()
		return true
	}
	
	private func schedulePartyMembersPersist() {
		partySaveTask?.cancel()
		partySaveTask = Task { @MainActor [weak self] in
			try? await Task.sleep(for: .seconds(Double(1.5)))
			guard !Task.isCancelled, let self else { return }
			let payload = PersistedPartyMembers(
				byAccount: self.partyMemberOrderByAccount,
				legacyUnattributed: self.legacyUnattributedPartyMembers,
				backfilledAccountIDs: Array(self.backfilledMatchScanAccounts)
			)
			LocalJSONStore.save(payload, to: self.partyMembersFilename)
		}
	}
	
	private func refreshTimelineCategoriesIfNeeded() {
		guard !cachedTimelines.isEmpty else { return }
		var didChange = false
		var updatedAll = cachedTimelines
		for index in updatedAll.indices {
			let newCategory = category(for: updatedAll[index].id)
			if updatedAll[index].category != newCategory {
				updatedAll[index].category = newCategory
				didChange = true
			}
		}
		guard didChange else { return }
		cachedTimelines = updatedAll
		renamedTimelines = updatedAll.filter(\.hasRenames)
		timelinesRevision &+= 1
	}
	
	private func updatePublishedRecords(_ newMap: [User.ID: [NameHistoryRecord]]) {
		recordsByPlayer = newMap
		var timelines: [PlayerNameTimeline] = []
		timelines.reserveCapacity(newMap.count)
		var renamed: [PlayerNameTimeline] = []
		for (id, records) in newMap {
			let sortedDesc = Array(records.reversed())
			let previousRecords = sortedDesc.count > 1 ? Array(sortedDesc.dropFirst()) : []
			let playerCategory = category(for: id)
			var searchParts: [String] = []
			searchParts.reserveCapacity(sortedDesc.count + 1)
			for rec in sortedDesc {
				searchParts.append(rec.displayName)
			}
			searchParts.append(id.description)
			let timeline = PlayerNameTimeline(
				id: id,
				records: sortedDesc,
				previousRecords: previousRecords,
				category: playerCategory,
				searchableText: searchParts.joined(separator: "\n").lowercased()
			)
			if sortedDesc.count > 1 {
				renamed.append(timeline)
			}
			timelines.append(timeline)
		}
		timelines.sort { ($0.records.first?.lastSeen ?? .distantPast) > ($1.records.first?.lastSeen ?? .distantPast) }
		renamed.sort { ($0.records.first?.lastSeen ?? .distantPast) > ($1.records.first?.lastSeen ?? .distantPast) }
		cachedTimelines = timelines
		renamedTimelines = renamed
		renamedCount = renamed.count
		timelinesRevision &+= 1
	}
	
	private func mergeDiskRecords(_ diskRecords: [User.ID: [NameHistoryRecord]]) async {
		if !diskRecords.isEmpty {
			let (normalizedDisk, didNormalizeDisk) = await Task.detached(priority: .userInitiated) {
				var normalized: [User.ID: [NameHistoryRecord]] = Dictionary(minimumCapacity: diskRecords.count)
				var changed = false
				for (id, rawList) in diskRecords {
					let clean = Self.normalizeHistory(rawList)
					if clean != rawList {
						changed = true
					}
					if !clean.isEmpty {
						normalized[id] = clean
					}
				}
				return (normalized, changed)
			}.value
			
			hasLoadedFromDisk = true
			let hadInMemory = !recordsByPlayer.isEmpty
			var merged = normalizedDisk
			for (id, inMemoryList) in recordsByPlayer {
				var combined = merged[id] ?? []
				combined.append(contentsOf: inMemoryList)
				let normalized = Self.normalizeHistory(combined)
				if !normalized.isEmpty {
					merged[id] = normalized
				}
			}
			pruneIfNeeded(&merged)
			updatePublishedRecords(merged)
			if hadInMemory || didNormalizeDisk {
				schedulePersist()
			}
		} else {
			hasLoadedFromDisk = true
		}
	}
	
	nonisolated static func record(_ user: User, asOf seenAt: Date = .now) {
		guard !user.gameName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
			  !user.tagLine.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
			return
		}
		let rawID = user.id.description
		let gameName = user.gameName
		let tagLine = user.tagLine
		Task { @MainActor in
			guard let id = User.ID(rawID) else { return }
			shared.record(id: id, gameName: gameName, tagLine: tagLine, asOf: seenAt)
		}
	}
	
	nonisolated static func record(users: [User], asOf seenAt: Date = .now) {
		let rawEntries: [(rawID: String, gameName: String, tagLine: String, seenAt: Date)] = users.compactMap { user in
			guard !user.gameName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
				  !user.tagLine.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
				return nil
			}
			return (rawID: user.id.description, gameName: user.gameName, tagLine: user.tagLine, seenAt: seenAt)
		}
		guard !rawEntries.isEmpty else { return }
		Task { @MainActor in
			let entries = rawEntries.compactMap { entry in
				User.ID(entry.rawID).map { (id: $0, gameName: entry.gameName, tagLine: entry.tagLine, seenAt: entry.seenAt) }
			}
			shared.recordEntries(entries)
		}
	}
	
	nonisolated static func record(players: [Player], asOf seenAt: Date = .now) {
		let rawEntries: [(rawID: String, gameName: String, tagLine: String, seenAt: Date)] = players.compactMap { player in
			guard !player.gameName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
				  !player.tagLine.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
				return nil
			}
			return (rawID: player.id.description, gameName: player.gameName, tagLine: player.tagLine, seenAt: seenAt)
		}
		guard !rawEntries.isEmpty else { return }
		Task { @MainActor in
			let entries = rawEntries.compactMap { entry in
				User.ID(entry.rawID).map { (id: $0, gameName: entry.gameName, tagLine: entry.tagLine, seenAt: entry.seenAt) }
			}
			shared.recordEntries(entries)
		}
	}
	
	nonisolated static func record(matchDetails: MatchDetails) {
		let gameStart = matchDetails.matchInfo.gameStart
		let snapshots: [(rawID: String, gameName: String, tagLine: String, partyID: String)] = matchDetails.players.map { player in
			(
				rawID: player.id.description,
				gameName: player.gameName,
				tagLine: player.tagLine,
				partyID: player.partyID.description
			)
		}
		guard !snapshots.isEmpty else { return }
		Task { @MainActor in
			var partyIDsByOwner: [User.ID: Set<String>] = [:]
			for snap in snapshots {
				if let uid = User.ID(snap.rawID),
				   shared.ownAccountIDs.contains(uid),
				   !snap.partyID.isEmpty {
					partyIDsByOwner[uid, default: []].insert(snap.partyID)
				}
			}
			if !partyIDsByOwner.isEmpty {
				for (ownerID, partyIDs) in partyIDsByOwner {
					let mateIDs = snapshots.compactMap { snap -> User.ID? in
						guard partyIDs.contains(snap.partyID),
							  let uid = User.ID(snap.rawID),
							  !shared.ownAccountIDs.contains(uid) else {
							return nil
						}
						return uid
					}
					if !mateIDs.isEmpty {
						shared.registerPartyMembers(mateIDs, forAccount: ownerID)
					}
				}
			}
			
			let entries = snapshots.compactMap { snap -> (id: User.ID, gameName: String, tagLine: String, seenAt: Date)? in
				guard !snap.gameName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
					  !snap.tagLine.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
					  let uid = User.ID(snap.rawID) else {
					return nil
				}
				return (id: uid, gameName: snap.gameName, tagLine: snap.tagLine, seenAt: gameStart)
			}
			shared.recordEntries(entries)
		}
	}
	
	func backfillPartyMembersFromCachedMatchesIfNeeded() async {
		if let loadTask = initialLoadTask, !hasLoadedFromDisk {
			await loadTask.value
		}
		if let existing = activeBackfillTask {
			await existing.value
			return
		}
		let pendingAccounts = ownAccountIDs.subtracting(backfilledMatchScanAccounts)
		guard !pendingAccounts.isEmpty else { return }
		
		let task = Task { @MainActor [weak self] in
			guard let self else { return }
			self.isPreparingMultiAccountScope = true
			defer {
				self.isPreparingMultiAccountScope = false
				self.activeBackfillTask = nil
			}
			
			let allOwnAccounts = self.ownAccountIDs
			let matchListManager = LocalDataProvider.shared.matchListManager
			let detailsManager = LocalDataProvider.shared.matchDetailsManager
			
			async let matchListsTask = matchListManager.loadFromDiskOnly(for: Array(pendingAccounts))
			async let cachedIDsTask = detailsManager.allCachedIDs()
			let matchLists = await matchListsTask
			let cachedDetailIDs = Set(await cachedIDsTask)
			guard !Task.isCancelled else { return }
			
			let accountsWithList = Set(matchLists.map(\.userID))
			var seenMatchIDs: Set<Match.ID> = []
			var targetMatchIDs: [Match.ID] = []
			
			var orderedListMatches: [CompetitiveUpdate] = []
			for list in matchLists {
				orderedListMatches.append(contentsOf: list.matches)
			}
			orderedListMatches.sort { $0.startTime > $1.startTime }
			for match in orderedListMatches {
				if cachedDetailIDs.contains(match.id), seenMatchIDs.insert(match.id).inserted {
					targetMatchIDs.append(match.id)
				}
			}
			if !pendingAccounts.isSubset(of: accountsWithList) {
				for id in cachedDetailIDs where seenMatchIDs.insert(id).inserted {
					targetMatchIDs.append(id)
				}
			}
			
			var collectedPairs: [(owner: User.ID, mate: User.ID)] = []
			var collectedEntries: [(id: User.ID, gameName: String, tagLine: String, seenAt: Date)] = []
			let chunkSize = 20
			
			for start in stride(from: 0, to: targetMatchIDs.count, by: chunkSize) {
				guard !Task.isCancelled else { return }
				let end = min(start + chunkSize, targetMatchIDs.count)
				let chunk = Array(targetMatchIDs[start..<end])
				let detailsBatch = await detailsManager.loadFromDiskOnly(for: chunk)
				guard !Task.isCancelled else { return }
				if !detailsBatch.isEmpty {
					let extracted = await Task.detached(priority: .utility) {
						autoreleasepool {
							Self.extractPartyData(from: detailsBatch, ownAccounts: allOwnAccounts)
						}
					}.value
					collectedPairs.append(contentsOf: extracted.pairs)
					collectedEntries.append(contentsOf: extracted.entries)
				}
				if end < targetMatchIDs.count {
					await Task.yield()
				}
			}
			
			guard !Task.isCancelled else { return }
			var matesByOwner: [User.ID: [User.ID]] = [:]
			var allAttributedMates: [User.ID] = []
			allAttributedMates.reserveCapacity(collectedPairs.count)
			for pair in collectedPairs {
				matesByOwner[pair.owner, default: []].append(pair.mate)
				allAttributedMates.append(pair.mate)
			}
			
			var didChangeParty = false
			for (ownerID, mates) in matesByOwner {
				didChangeParty = self.mergePartyMemberIDs(mates, forAccount: ownerID) || didChangeParty
			}
			if !allAttributedMates.isEmpty {
				didChangeParty = self.removeFromLegacyUnattributed(allAttributedMates) || didChangeParty
			}
			self.backfilledMatchScanAccounts.formUnion(pendingAccounts)
			if didChangeParty {
				self.recomputeDerivedPartySets()
			}
			self.schedulePartyMembersPersist()
			
			if !collectedEntries.isEmpty {
				self.recordEntries(collectedEntries)
			}
		}
		activeBackfillTask = task
		await task.value
	}
	
	private nonisolated static func extractPartyData(
		from batch: [MatchDetails],
		ownAccounts: Set<User.ID>
	) -> ExtractedPartyChunk {
		var pairs: [(owner: User.ID, mate: User.ID)] = []
		var entries: [(id: User.ID, gameName: String, tagLine: String, seenAt: Date)] = []
		for match in batch {
			let gameStart = match.matchInfo.gameStart
			var partyIDsByOwner: [User.ID: Set<String>] = [:]
			for player in match.players {
				let partyKey = player.partyID.description
				if ownAccounts.contains(player.id), !partyKey.isEmpty {
					partyIDsByOwner[player.id, default: []].insert(partyKey)
				}
			}
			guard !partyIDsByOwner.isEmpty else { continue }
			for (ownerID, partyKeys) in partyIDsByOwner {
				for player in match.players {
					guard !ownAccounts.contains(player.id),
						  partyKeys.contains(player.partyID.description) else {
						continue
					}
					pairs.append((owner: ownerID, mate: player.id))
					let cleanName = player.gameName.trimmingCharacters(in: .whitespacesAndNewlines)
					let cleanTag = player.tagLine.trimmingCharacters(in: .whitespacesAndNewlines)
					if !cleanName.isEmpty, !cleanTag.isEmpty {
						entries.append((id: player.id, gameName: cleanName, tagLine: cleanTag, seenAt: gameStart))
					}
				}
			}
		}
		return ExtractedPartyChunk(pairs: pairs, entries: entries)
	}
	
	func record(users: [User], asOf seenAt: Date = .now) {
		let entries = users.map { (id: $0.id, gameName: $0.gameName, tagLine: $0.tagLine, seenAt: seenAt) }
		recordEntries(entries)
	}
	
	func record(friends: [XMPPFriend], asOf seenAt: Date = .now) {
		let entries: [(id: User.ID, gameName: String, tagLine: String, seenAt: Date)] = friends.compactMap { friend in
			guard friend.subscription != "remove",
				  let uid = friend.resolvedUserID,
				  !friend.gameName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
				  !friend.tagLine.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
				return nil
			}
			return (id: uid, gameName: friend.gameName, tagLine: friend.tagLine, seenAt: seenAt)
		}
		recordEntries(entries)
	}
	
	func record(
		id: User.ID,
		gameName: String,
		tagLine: String,
		asOf seenAt: Date = .now,
		persistImmediately: Bool = true
	) {
		recordEntries([(id: id, gameName: gameName, tagLine: tagLine, seenAt: seenAt)], persistImmediately: persistImmediately)
	}
	
	func recordEntries(
		_ entries: [(id: User.ID, gameName: String, tagLine: String, seenAt: Date)],
		persistImmediately: Bool = true,
		bypassScope: Bool = false
	) {
		guard !entries.isEmpty else { return }
		var working = recordsByPlayer
		var didChange = false
		for entry in entries {
			guard bypassScope || shouldTrack(entry.id) else { continue }
			if applyRecord(
				id: entry.id,
				gameName: entry.gameName,
				tagLine: entry.tagLine,
				seenAt: entry.seenAt,
				into: &working
			) {
				didChange = true
			}
		}
		guard didChange else { return }
		pruneIfNeeded(&working)
		updatePublishedRecords(working)
		if persistImmediately {
			schedulePersist()
		}
	}
	
	func reconcileFromLocalCaches(
		socialManager: SocialManager?,
		accountManager: AccountManager?,
		force: Bool = false
	) async {
		if let loadTask = initialLoadTask, !hasLoadedFromDisk {
			await loadTask.value
		}
		
		if let accountManager {
			updateOwnAccounts(Set(accountManager.allKnownAccountIDs), activeAccountID: accountManager.activeAccount?.id)
		}
		
		if let socialManager {
			await socialManager.syncMultiAccountFriendsToNameHistory(
				connectedAccountIDs: ownAccountIDs,
				activeAccountID: activeAccountID
			)
		}
		
		await backfillPartyMembersFromCachedMatchesIfNeeded()
		
		if !force,
		   let last = lastDiskReconcileDate,
		   Date().timeIntervalSince(last) < Double(60) {
			if let socialManager, socialManager.connectionState == .connected || socialManager.lastSyncedAt != nil {
				record(friends: socialManager.friends, asOf: socialManager.connectionState == .connected ? .now : (socialManager.lastSyncedAt ?? .now))
			}
			return
		}
		
		let userManager = LocalDataProvider.shared.userManager
		let targetDiskIDs: [User.ID]
		if tracksOthers {
			targetDiskIDs = await userManager.allCachedIDs()
		} else {
			var scopedSet = ownAccountIDs
			if tracksFriends {
				scopedSet.formUnion(friendIDs)
			}
			if tracksParty {
				scopedSet.formUnion(partyMemberIDs)
			}
			targetDiskIDs = Array(scopedSet)
		}
		let userEntries = await userManager.loadEntriesFromDiskOnly(for: targetDiskIDs)
		
		var entries: [(id: User.ID, gameName: String, tagLine: String, seenAt: Date)] = []
		entries.reserveCapacity(userEntries.count + (socialManager?.friends.count ?? 0))
		
		for entry in userEntries {
			entries.append((
				id: entry.object.id,
				gameName: entry.object.gameName,
				tagLine: entry.object.tagLine,
				seenAt: entry.lastUpdate
			))
		}
		
		if let socialManager, socialManager.connectionState == .connected || socialManager.lastSyncedAt != nil {
			let friendSeenAt = socialManager.connectionState == .connected ? Date.now : (socialManager.lastSyncedAt ?? Date.now)
			for friend in socialManager.friends {
				guard friend.subscription != "remove",
					  let uid = friend.resolvedUserID,
					  !friend.gameName.isEmpty,
					  !friend.tagLine.isEmpty else {
					continue
				}
				entries.append((
					id: uid,
					gameName: friend.gameName,
					tagLine: friend.tagLine,
					seenAt: friendSeenAt
				))
			}
		}
		
		lastDiskReconcileDate = .now
		recordEntries(entries)
	}
	
	private nonisolated static func normalizeHistory(_ records: [NameHistoryRecord]) -> [NameHistoryRecord] {
		var deduplicated: [NameHistoryRecord] = []
		var indexByIdentity: [String: Int] = [:]
		
		for entry in records {
			let cleanName = entry.gameName.trimmingCharacters(in: .whitespacesAndNewlines)
			let cleanTag = entry.tagLine.trimmingCharacters(in: .whitespacesAndNewlines)
			guard !cleanName.isEmpty, !cleanTag.isEmpty else { continue }
			
			let clampedFirst = min(entry.firstSeen, entry.lastSeen)
			let clampedLast = max(entry.firstSeen, entry.lastSeen)
			let key = "\(cleanName)\u{0}\(cleanTag)"
			
			if let existingIndex = indexByIdentity[key] {
				deduplicated[existingIndex].firstSeen = min(deduplicated[existingIndex].firstSeen, clampedFirst)
				deduplicated[existingIndex].lastSeen = max(deduplicated[existingIndex].lastSeen, clampedLast)
			} else {
				var sanitized = entry
				sanitized.gameName = cleanName
				sanitized.tagLine = cleanTag
				sanitized.firstSeen = clampedFirst
				sanitized.lastSeen = clampedLast
				indexByIdentity[key] = deduplicated.count
				deduplicated.append(sanitized)
			}
		}
		
		deduplicated.sort { lhs, rhs in
			if lhs.lastSeen != rhs.lastSeen {
				return lhs.lastSeen < rhs.lastSeen
			}
			return lhs.firstSeen < rhs.firstSeen
		}
		return deduplicated
	}
	
	private func applyRecord(
		id: User.ID,
		gameName: String,
		tagLine: String,
		seenAt: Date,
		into map: inout [User.ID: [NameHistoryRecord]]
	) -> Bool {
		let cleanName = gameName.trimmingCharacters(in: .whitespacesAndNewlines)
		let cleanTag = tagLine.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !cleanName.isEmpty, !cleanTag.isEmpty else { return false }
		
		var history = map[id] ?? []
		let currentMaxLastSeen = history.map(\.lastSeen).max() ?? .distantPast
		
		if let idx = history.firstIndex(where: { $0.gameName == cleanName && $0.tagLine == cleanTag }) {
			let existing = history[idx]
			let isAlreadyCurrent = existing.lastSeen >= currentMaxLastSeen
			let earlierFirst = seenAt < existing.firstSeen
			let laterLast = seenAt > existing.lastSeen
			guard earlierFirst || laterLast else {
				return false
			}
			if !earlierFirst && isAlreadyCurrent && seenAt.timeIntervalSince(existing.lastSeen) < Double(3600) {
				return false
			}
			history[idx].firstSeen = min(existing.firstSeen, seenAt)
			history[idx].lastSeen = max(existing.lastSeen, seenAt)
		} else {
			history.append(
				NameHistoryRecord(
					gameName: cleanName,
					tagLine: cleanTag,
					firstSeen: seenAt,
					lastSeen: seenAt
				)
			)
		}
		
		history.sort { lhs, rhs in
			if lhs.lastSeen != rhs.lastSeen {
				return lhs.lastSeen < rhs.lastSeen
			}
			return lhs.firstSeen < rhs.firstSeen
		}
		map[id] = history
		return true
	}
	
	private func pruneIfNeeded(_ map: inout [User.ID: [NameHistoryRecord]]) {
		guard map.count > Self.maxTrackedPlayers else { return }
		let excess = map.count - Self.maxTrackedPlayers
		let candidates = map
			.filter { category(for: $0.key) != .own }
			.sorted { lhs, rhs in
				let lPriority = category(for: lhs.key).retentionPriority
				let rPriority = category(for: rhs.key).retentionPriority
				if lPriority != rPriority {
					return lPriority < rPriority
				}
				let lRenamed = lhs.value.count > 1
				let rRenamed = rhs.value.count > 1
				if lRenamed != rRenamed {
					return !lRenamed
				}
				return (lhs.value.last?.lastSeen ?? .distantPast) < (rhs.value.last?.lastSeen ?? .distantPast)
			}
			.prefix(excess)
			.map(\.key)
		for key in candidates {
			map.removeValue(forKey: key)
		}
	}
	
	func allTimelines() -> [PlayerNameTimeline] {
		cachedTimelines
	}
	
	@discardableResult
	func pruneOutsideCurrentScope(
		socialManager: SocialManager? = nil,
		accountManager: AccountManager? = nil
	) async -> Int {
		if let loadTask = initialLoadTask, !hasLoadedFromDisk {
			await loadTask.value
		}
		if let accountManager {
			updateOwnAccounts(Set(accountManager.allKnownAccountIDs), activeAccountID: accountManager.activeAccount?.id)
		}
		if let socialManager {
			await socialManager.syncMultiAccountFriendsToNameHistory(
				connectedAccountIDs: ownAccountIDs,
				activeAccountID: activeAccountID
			)
		}
		await backfillPartyMembersFromCachedMatchesIfNeeded()
		
		let filtered = recordsByPlayer.filter { shouldTrack($0.key) }
		let removedCount = recordsByPlayer.count - filtered.count
		guard removedCount > 0 else { return 0 }
		updatePublishedRecords(filtered)
		debouncedSaveTask?.cancel()
		LocalJSONStore.save(recordsByPlayer, to: filename)
		return removedCount
	}
	
	func scopedRefreshTargetIDs(
		socialFriends: [XMPPFriend],
		filteredIDs: [User.ID]?,
		limit: Int
	) -> [User.ID] {
		var seen: Set<User.ID> = []
		var result: [User.ID] = []
		func appendGroup(_ group: [User.ID]) {
			for id in group where seen.insert(id).inserted {
				result.append(id)
				if result.count >= limit { return }
			}
		}
		
		if let filteredIDs {
			appendGroup(filteredIDs)
			return result
		}
		
		if tracksFriends {
			let confirmedFriends = socialFriends
				.filter { !$0.isIncomingRequest && !$0.isOutgoingRequest && $0.subscription != "remove" }
				.compactMap(\.resolvedUserID)
			appendGroup(confirmedFriends)
			if result.count >= limit { return result }
		}
		if tracksParty {
			if let activeAccountID, let activePartyOrder = partyMemberOrderByAccount[activeAccountID] {
				appendGroup(Array(activePartyOrder.reversed()))
				if result.count >= limit { return result }
			}
			appendGroup(Array(legacyUnattributedPartyMembers.reversed()))
			if result.count >= limit { return result }
		}
		appendGroup(Array(ownAccountIDs))
		if result.count >= limit { return result }
		
		if tracksFriends {
			appendGroup(Array(otherAccountFriendIDs))
			if result.count >= limit { return result }
		}
		if tracksParty {
			for accountID in ownAccountIDs where accountID != activeAccountID {
				if let otherOrder = partyMemberOrderByAccount[accountID] {
					appendGroup(Array(otherOrder.reversed()))
					if result.count >= limit { return result }
				}
			}
		}
		
		let inScopeTracked = cachedTimelines.map(\.id).filter { shouldTrack($0) }
		appendGroup(inScopeTracked)
		return result
	}
	
	func clearHistory(for id: User.ID) {
		debouncedSaveTask?.cancel()
		let rawID = id.description
		var updated = recordsByPlayer
		updated.removeValue(forKey: id)
		updatePublishedRecords(updated)
		Task { @MainActor [weak self] in
			guard let self else { return }
			if let loadTask = self.initialLoadTask, !self.hasLoadedFromDisk {
				await loadTask.value
			}
			guard let resolvedID = User.ID(rawID) else { return }
			var diskUpdated = self.recordsByPlayer
			diskUpdated.removeValue(forKey: resolvedID)
			self.updatePublishedRecords(diskUpdated)
			LocalJSONStore.save(self.recordsByPlayer, to: self.filename)
		}
	}
	
	func exportRecords(for playerIDs: Set<User.ID>?) async -> [User.ID: [NameHistoryRecord]] {
		if let loadTask = initialLoadTask, !hasLoadedFromDisk {
			await loadTask.value
		}
		guard let playerIDs else { return recordsByPlayer }
		return recordsByPlayer.filter { playerIDs.contains($0.key) }
	}
	
	@discardableResult
	func importRecords(_ incoming: [User.ID: [NameHistoryRecord]], replaceAll: Bool) async -> Int {
		debouncedSaveTask?.cancel()
		if let loadTask = initialLoadTask, !hasLoadedFromDisk {
			await loadTask.value
		}
		
		var working = replaceAll ? [:] : recordsByPlayer
		var changedCount = 0
		
		for (userID, incomingList) in incoming {
			var list = working[userID] ?? []
			var userChanged = false
			for entry in incomingList {
				let cleanName = entry.gameName.trimmingCharacters(in: .whitespacesAndNewlines)
				let cleanTag = entry.tagLine.trimmingCharacters(in: .whitespacesAndNewlines)
				guard !cleanName.isEmpty, !cleanTag.isEmpty else { continue }
				if let idx = list.firstIndex(where: { $0.gameName == cleanName && $0.tagLine == cleanTag }) {
					let mergedFirst = min(list[idx].firstSeen, entry.firstSeen)
					let mergedLast = max(list[idx].lastSeen, entry.lastSeen)
					if mergedFirst != list[idx].firstSeen || mergedLast != list[idx].lastSeen {
						list[idx].firstSeen = mergedFirst
						list[idx].lastSeen = mergedLast
						userChanged = true
					}
				} else {
					var sanitized = entry
					sanitized.gameName = cleanName
					sanitized.tagLine = cleanTag
					list.append(sanitized)
					userChanged = true
				}
			}
			list = Self.normalizeHistory(list)
			if !list.isEmpty && (replaceAll || userChanged) {
				working[userID] = list
				changedCount += 1
			}
		}
		
		pruneIfNeeded(&working)
		updatePublishedRecords(working)
		await LocalJSONStore.saveAndWait(recordsByPlayer, to: filename)
		return replaceAll ? working.count : changedCount
	}
	
	private func schedulePersist() {
		debouncedSaveTask?.cancel()
		debouncedSaveTask = Task { @MainActor [weak self] in
			try? await Task.sleep(for: .seconds(Double(2)))
			guard !Task.isCancelled, let self else { return }
			if let loadTask = self.initialLoadTask, !self.hasLoadedFromDisk {
				await loadTask.value
			}
			guard !Task.isCancelled else { return }
			LocalJSONStore.save(self.recordsByPlayer, to: self.filename)
		}
	}
}
