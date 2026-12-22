import ReconBoltWidgetCore
import Foundation
import ValorantAPI

struct NameHistoryRecord: Identifiable, Codable, Equatable {
	var id = UUID()
	var gameName: String
	var tagLine: String
	var firstSeen: Date
	var lastSeen: Date
	
	var displayName: String {
		"\(gameName) #\(tagLine)"
	}
}

struct PlayerNameTimeline: Identifiable {
	var id: User.ID
	var records: [NameHistoryRecord]
	
	var latest: NameHistoryRecord? {
		records.max { $0.lastSeen < $1.lastSeen }
	}
}

enum NameHistoryCategory: String, Hashable, CaseIterable {
	case own
	case friend
	case party
	case other
	
	var label: String {
		switch self {
		case .own: return String(localized: "You")
		case .friend: return String(localized: "Friend")
		case .party: return String(localized: "Party")
		case .other: return String(localized: "Other")
		}
	}
}

@MainActor
final class UsernameHistoryStore: ObservableObject {
	static let shared = UsernameHistoryStore()
	
	@Published private(set) var recordsByPlayer: [User.ID: [NameHistoryRecord]] = [:]
	@Published private(set) var cachedTimelines: [PlayerNameTimeline] = []
	@Published private(set) var renamedCount: Int = 0
	
	private(set) var ownAccountIDs: Set<User.ID> = []
	private(set) var friendIDs: Set<User.ID> = []
	private(set) var partyMemberIDs: Set<User.ID> = []
	private var partyMemberOrder: [User.ID] = []
	
	private let filename = "UsernameHistory.v1.json"
	private let partyMembersFilename = "NameHistoryPartyMembers.v1.json"
	private var hasLoadedFromDisk = false
	private var initialLoadTask: Task<Void, Never>?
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
	
	init() {
		initialLoadTask = Task { @MainActor [weak self] in
			guard let self else { return }
			async let diskRecords = LocalJSONStore.loadAsync([User.ID: [NameHistoryRecord]].self, from: self.filename)
			async let diskPartyMembers = LocalJSONStore.loadAsync([User.ID].self, from: self.partyMembersFilename)
			let loadedParty = await diskPartyMembers ?? []
			if !loadedParty.isEmpty {
				self.mergePartyMemberIDs(loadedParty, persist: false)
			}
			self.mergeDiskRecords(await diskRecords ?? [:])
		}
	}
	
	func category(for id: User.ID) -> NameHistoryCategory {
		if ownAccountIDs.contains(id) { return .own }
		if friendIDs.contains(id) { return .friend }
		if partyMemberIDs.contains(id) { return .party }
		return .other
	}
	
	func shouldTrack(_ id: User.ID) -> Bool {
		switch category(for: id) {
		case .own: return true
		case .friend: return tracksFriends
		case .party: return tracksParty
		case .other: return tracksOthers
		}
	}
	
	func updateOwnAccountIDs(_ ids: Set<User.ID>) {
		guard ownAccountIDs != ids else { return }
		ownAccountIDs = ids
	}
	
	func updateFriends(_ ids: Set<User.ID>) {
		guard friendIDs != ids else { return }
		friendIDs = ids
	}
	
	nonisolated static func registerPartyMembers(_ ids: [User.ID]) {
		let rawIDs = ids.map(\.description)
		guard !rawIDs.isEmpty else { return }
		Task { @MainActor in
			let resolved = rawIDs.compactMap { User.ID($0) }
			shared.registerPartyMembers(resolved)
		}
	}
	
	func registerPartyMembers(_ ids: [User.ID]) {
		let filtered = ids.filter { !ownAccountIDs.contains($0) }
		guard !filtered.isEmpty else { return }
		mergePartyMemberIDs(filtered, persist: true)
	}
	
	private static let maxTrackedPartyMembers = 500
	
	private func mergePartyMemberIDs(_ ids: [User.ID], persist: Bool) {
		var didChange = false
		for id in ids {
			if partyMemberIDs.insert(id).inserted {
				partyMemberOrder.append(id)
				didChange = true
			} else if let idx = partyMemberOrder.firstIndex(of: id), idx < partyMemberOrder.count - 1 {
				partyMemberOrder.remove(at: idx)
				partyMemberOrder.append(id)
				didChange = true
			}
		}
		if partyMemberOrder.count > Self.maxTrackedPartyMembers {
			let excess = partyMemberOrder.count - Self.maxTrackedPartyMembers
			let removed = partyMemberOrder.prefix(excess)
			partyMemberOrder.removeFirst(excess)
			for id in removed {
				partyMemberIDs.remove(id)
			}
			didChange = true
		}
		if persist && didChange {
			schedulePartyMembersPersist()
		}
	}
	
	private func schedulePartyMembersPersist() {
		partySaveTask?.cancel()
		partySaveTask = Task { @MainActor [weak self] in
			try? await Task.sleep(for: .seconds(Double(1.5)))
			guard !Task.isCancelled, let self else { return }
			LocalJSONStore.save(self.partyMemberOrder, to: self.partyMembersFilename)
		}
	}
	
	private func updatePublishedRecords(_ newMap: [User.ID: [NameHistoryRecord]]) {
		recordsByPlayer = newMap
		var timelines: [PlayerNameTimeline] = []
		timelines.reserveCapacity(newMap.count)
		var renamed = 0
		for (id, records) in newMap {
			let sortedDesc = records.sorted { lhs, rhs in
				if lhs.lastSeen != rhs.lastSeen {
					return lhs.lastSeen > rhs.lastSeen
				}
				return lhs.firstSeen > rhs.firstSeen
			}
			if sortedDesc.count > 1 {
				renamed += 1
			}
			timelines.append(PlayerNameTimeline(id: id, records: sortedDesc))
		}
		timelines.sort { ($0.records.first?.lastSeen ?? .distantPast) > ($1.records.first?.lastSeen ?? .distantPast) }
		cachedTimelines = timelines
		renamedCount = renamed
	}
	
	private func mergeDiskRecords(_ diskRecords: [User.ID: [NameHistoryRecord]]) {
		hasLoadedFromDisk = true
		guard !diskRecords.isEmpty else { return }
		
		var normalizedDisk: [User.ID: [NameHistoryRecord]] = [:]
		normalizedDisk.reserveCapacity(diskRecords.count)
		var didNormalizeDisk = false
		for (id, rawList) in diskRecords {
			let normalized = Self.normalizeHistory(rawList)
			if normalized != rawList {
				didNormalizeDisk = true
			}
			if !normalized.isEmpty {
				normalizedDisk[id] = normalized
			}
		}
		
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
		Self.pruneIfNeeded(&merged)
		updatePublishedRecords(merged)
		if hadInMemory || didNormalizeDisk {
			schedulePersist()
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
			var ownPartyIDs: Set<String> = []
			for snap in snapshots {
				if let uid = User.ID(snap.rawID), shared.ownAccountIDs.contains(uid), !snap.partyID.isEmpty {
					ownPartyIDs.insert(snap.partyID)
				}
			}
			if !ownPartyIDs.isEmpty {
				let mateIDs = snapshots.compactMap { snap -> User.ID? in
					guard ownPartyIDs.contains(snap.partyID),
						  let uid = User.ID(snap.rawID),
						  !shared.ownAccountIDs.contains(uid) else {
						return nil
					}
					return uid
				}
				shared.registerPartyMembers(mateIDs)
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
		Self.pruneIfNeeded(&working)
		updatePublishedRecords(working)
		if persistImmediately {
			schedulePersist()
		}
	}
	
	func reconcileFromLocalCaches(
		socialFriends: [XMPPFriend],
		socialSyncedAt: Date?,
		socialIsConnected: Bool,
		force: Bool = false
	) async {
		if let loadTask = initialLoadTask, !hasLoadedFromDisk {
			await loadTask.value
		}
		
		let confirmedFriendIDs = Set(
			socialFriends
				.filter { !$0.isIncomingRequest && !$0.isOutgoingRequest && $0.subscription != "remove" }
				.compactMap(\.resolvedUserID)
		)
		updateFriends(confirmedFriendIDs)
		
		if !force,
		   let last = lastDiskReconcileDate,
		   Date().timeIntervalSince(last) < 60 {
			if socialIsConnected || socialSyncedAt != nil {
				record(friends: socialFriends, asOf: socialIsConnected ? .now : (socialSyncedAt ?? .now))
			}
			return
		}
		
		let userManager = LocalDataProvider.shared.userManager
		let targetDiskIDs: [User.ID]
		if tracksOthers {
			targetDiskIDs = await userManager.allCachedIDs()
		} else {
			let scopedSet = ownAccountIDs
				.union(friendIDs)
				.union(partyMemberIDs)
				.union(recordsByPlayer.keys)
			targetDiskIDs = Array(scopedSet)
		}
		let userEntries = await userManager.loadEntriesFromDiskOnly(for: targetDiskIDs)
		
		var entries: [(id: User.ID, gameName: String, tagLine: String, seenAt: Date)] = []
		entries.reserveCapacity(userEntries.count + socialFriends.count)
		
		for entry in userEntries {
			entries.append((
				id: entry.object.id,
				gameName: entry.object.gameName,
				tagLine: entry.object.tagLine,
				seenAt: entry.lastUpdate
			))
		}
		
		if socialIsConnected || socialSyncedAt != nil {
			let friendSeenAt = socialIsConnected ? Date.now : (socialSyncedAt ?? Date.now)
			for friend in socialFriends {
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
	
	private static func normalizeHistory(_ records: [NameHistoryRecord]) -> [NameHistoryRecord] {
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
			if !earlierFirst && isAlreadyCurrent && seenAt.timeIntervalSince(existing.lastSeen) < 3600 {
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
	
	private static let maxTrackedPlayers = 3_000

	private static func pruneIfNeeded(_ map: inout [User.ID: [NameHistoryRecord]]) {
		guard map.count > maxTrackedPlayers else { return }
		let excess = map.count - maxTrackedPlayers
		let oldestKeys = map
			.sorted { lhs, rhs in
				let lRenamed = lhs.value.count > 1
				let rRenamed = rhs.value.count > 1
				if lRenamed != rRenamed {
					return !lRenamed
				}
				return (lhs.value.last?.lastSeen ?? .distantPast) < (rhs.value.last?.lastSeen ?? .distantPast)
			}
			.prefix(excess)
			.map(\.key)
		for key in oldestKeys {
			map.removeValue(forKey: key)
		}
	}

	func allTimelines() -> [PlayerNameTimeline] {
		cachedTimelines
	}
	
	@discardableResult
	func pruneOutsideCurrentScope() -> Int {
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
			appendGroup(Array(partyMemberOrder.reversed()))
			if result.count >= limit { return result }
		}
		appendGroup(Array(ownAccountIDs))
		if result.count >= limit { return result }
		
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
		
		Self.pruneIfNeeded(&working)
		updatePublishedRecords(working)
		await LocalJSONStore.saveAndWait(recordsByPlayer, to: filename)
		return replaceAll ? working.count : changedCount
	}
	
	private func schedulePersist() {
		debouncedSaveTask?.cancel()
		debouncedSaveTask = Task { @MainActor [weak self] in
			try? await Task.sleep(for: .seconds(2))
			guard !Task.isCancelled, let self else { return }
			if let loadTask = self.initialLoadTask, !self.hasLoadedFromDisk {
				await loadTask.value
			}
			guard !Task.isCancelled else { return }
			LocalJSONStore.save(self.recordsByPlayer, to: self.filename)
		}
	}
}
