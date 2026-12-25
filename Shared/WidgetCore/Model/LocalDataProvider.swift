import Foundation
import Combine
import ValorantAPI
import HandyOperators

public protocol LocalDataStored: Identifiable, Codable, Sendable where ID: LosslessStringConvertible & Sendable {
	static var managerPath: KeyPath<LocalDataProvider, LocalDataManager<Self>> { get }
}

public protocol LocalDataAutoUpdatable: LocalDataStored {
	static func autoUpdate(for id: ID, using client: ValorantClient) async throws
}

extension MatchList: LocalDataAutoUpdatable {
	public static let managerPath = \LocalDataProvider.matchListManager as KeyPath
	
	public static func autoUpdate(for id: ID, using client: ValorantClient) async throws {
		try await client.autoUpdateMatchList(for: id)
	}
}

extension CareerSummary: LocalDataAutoUpdatable {
	public static let managerPath = \LocalDataProvider.careerSummaryManager as KeyPath
	
	public static func autoUpdate(for id: ID, using client: ValorantClient) async throws {
		try await client.fetchCareerSummary(for: id)
	}
}

extension User: LocalDataAutoUpdatable {
	public static let managerPath = \LocalDataProvider.userManager as KeyPath
	
	public static func autoUpdate(for id: ID, using client: ValorantClient) async throws {
		try await client.fetchUsers(for: [id])
	}
}

extension MatchDetails: LocalDataAutoUpdatable {
	public static let managerPath = \LocalDataProvider.matchDetailsManager as KeyPath
	
	public static func autoUpdate(for id: ID, using client: ValorantClient) async throws {
		try await client.fetchMatchDetails(for: id)
	}
}

extension Player.Identity: LocalDataAutoUpdatable {
	public static let managerPath = \LocalDataProvider.playerIdentityManager as KeyPath
	
	public static func autoUpdate(for id: ID, using client: ValorantClient) async throws {
		try await client.fetchIdentity(for: id)
	}
}

public final class LocalDataProvider {
	public static let shared = LocalDataProvider()
	
	public static var onIdentitiesStored: (@Sendable ([Player.Identity], Date) -> Void)?
	public static var onUsersStored: (@Sendable ([User], Date) -> Void)?
	public static var onMatchDetailsFetched: (@Sendable (MatchDetails) -> Void)?
	public static var onPartyFetched: (@Sendable (Party) -> Void)?
	public static var onOwnCareerSummaryFetched: (@Sendable (CareerSummary) async -> Void)?
	public static var onIdentityAndTierResolved: (@Sendable (Player.Identity, Int?, Date) -> Void)?
	
	public var matchListManager = LocalDataManager<MatchList>(ageCausingAutoUpdate: .minutes(5))
	
	private let autoFetchLock = NSLock()
	private var autoFetchTasksByUserID: [User.ID: (token: UUID, task: Task<Void, Never>)] = [:]
	
	private let unfetchableUsersLock = NSLock()
	private var unfetchableUserDeadlines: [User.ID: Date] = [:]
	private static let unfetchableUserCooldown: TimeInterval = Double(6 * 60 * 60)
	private static let maxUnfetchableCacheEntries = 1024
	
	fileprivate func filterTemporarilyUnfetchable(_ ids: [User.ID], now: Date = .now) -> [User.ID] {
		guard !ids.isEmpty else { return [] }
		unfetchableUsersLock.lock()
		defer { unfetchableUsersLock.unlock() }
		guard !unfetchableUserDeadlines.isEmpty else { return ids }
		pruneExpiredUnfetchableLocked(now: now)
		return ids.filter { id in
			guard let deadline = unfetchableUserDeadlines[id] else { return true }
			return deadline <= now
		}
	}
	
	fileprivate func markUserUnfetchable(_ id: User.ID, now: Date = .now) {
		unfetchableUsersLock.lock()
		defer { unfetchableUsersLock.unlock() }
		unfetchableUserDeadlines[id] = now.addingTimeInterval(Self.unfetchableUserCooldown)
		if unfetchableUserDeadlines.count > Self.maxUnfetchableCacheEntries {
			pruneExpiredUnfetchableLocked(now: now)
			if unfetchableUserDeadlines.count > Self.maxUnfetchableCacheEntries {
				let excess = unfetchableUserDeadlines.count - Self.maxUnfetchableCacheEntries
				let oldest = unfetchableUserDeadlines
					.sorted { $0.value < $1.value }
					.prefix(excess)
					.map(\.key)
				for key in oldest {
					unfetchableUserDeadlines.removeValue(forKey: key)
				}
			}
		}
	}
	
	fileprivate func clearUnfetchableUsers(_ ids: [User.ID]) {
		guard !ids.isEmpty else { return }
		unfetchableUsersLock.lock()
		defer { unfetchableUsersLock.unlock() }
		guard !unfetchableUserDeadlines.isEmpty else { return }
		for id in ids {
			unfetchableUserDeadlines.removeValue(forKey: id)
		}
	}
	
	private func pruneExpiredUnfetchableLocked(now: Date) {
		if unfetchableUserDeadlines.count > Self.maxUnfetchableCacheEntries {
			unfetchableUserDeadlines = unfetchableUserDeadlines.filter { $0.value > now }
		}
	}
	
	fileprivate func replaceAutoFetchTask(for userID: User.ID, token: UUID, task: Task<Void, Never>) {
		autoFetchLock.lock()
		let previous = autoFetchTasksByUserID.updateValue((token, task), forKey: userID)?.task
		autoFetchLock.unlock()
		previous?.cancel()
	}
	
	fileprivate func clearAutoFetchTask(for userID: User.ID, token: UUID) {
		autoFetchLock.lock()
		if autoFetchTasksByUserID[userID]?.token == token {
			autoFetchTasksByUserID.removeValue(forKey: userID)
		}
		autoFetchLock.unlock()
	}
	public var careerSummaryManager = LocalDataManager<CareerSummary>(ageCausingAutoUpdate: .minutes(5))
	public var userManager = LocalDataManager<User>(
		ageCausingAutoUpdate: .hours(1),
		onObjectsStored: { users, updateTime in
			LocalDataProvider.onUsersStored?(users, updateTime)
		}
	)
	public var matchDetailsManager = LocalDataManager<MatchDetails>(maxInMemoryEntries: 60)
	public var playerIdentityManager = LocalDataManager<Player.Identity>(ageCausingAutoUpdate: .minutes(5))
	
	private init() {}
	
	// MARK: -
	
	public func store(_ matchList: MatchList) {
		Task { await matchListManager.store(matchList, asOf: .now) }
	}
	
	public func store(_ identities: [Player.Identity], asOf updateTime: Date) {
		Task { @MainActor in
			var changed: [Player.Identity] = []
			for identity in identities {
				if playerIdentityManager.loadedObject(for: identity.id) != identity {
					changed.append(identity)
				}
			}
			playerIdentityManager.store(identities, asOf: updateTime)
			if !changed.isEmpty {
				Self.onIdentitiesStored?(changed, updateTime)
			}
		}
	}
	
	// MARK: - updates from other sources
	
	// TODO: still not super happy with these tbh
	public static func dataFetched(_ details: MatchDetails) {
		shared.store(details.players.map(\.identity), asOf: details.matchInfo.gameStart)
		onMatchDetailsFetched?(details)
	}
	
	public static func dataFetched(_ info: LivePregameInfo) {
		shared.store(info.team.players.map(\.identity), asOf: .now)
	}
	
	public static func dataFetched(_ info: LiveGameInfo) {
		shared.store(info.players.map(\.identity), asOf: .now)
	}
	
	public static func dataFetched(_ user: User) {
		Task { await shared.userManager.store(user, asOf: .now) }
	}
	
	public static func dataFetched(_ party: Party) {
		shared.store(party.members.map(\.identity), asOf: .now)
		onPartyFetched?(party)
	}
	
	public static func dataFetched(_ loadout: Loadout) {
		Task { @MainActor in
			let existing = await shared.playerIdentityManager.cachedObject(for: loadout.subject)
			let identity = Player.Identity(
				id: loadout.subject,
				cardID: loadout.identity.card,
				titleID: loadout.identity.title,
				accountLevel: existing?.accountLevel ?? 0,
				isIncognito: loadout.isIncognito
			)
			shared.playerIdentityManager.store(identity, asOf: .now)
			if existing != identity {
				onIdentitiesStored?([identity], .now)
			}
		}
	}
}

public extension LocalDataManager where Object == MatchDetails {
	func unloadedMatches(in matchList: MatchList, maxCount: Int) async -> [Match.ID]? {
		let matches = matchList.matches.prefix(maxCount + 1) // need at least 1 more to know if it's been exceeded
		var unloaded: [Match.ID] = []
		for match in matches {
			if await hasCachedFile(for: match.id) {
				break
			}
			unloaded.append(match.id)
			if unloaded.count > maxCount {
				return nil
			}
		}
		return unloaded
	}
}

public extension LocalDataManager where Object == MatchList {
	@discardableResult
	func importMatchLists(_ entries: [Entry], replaceAll: Bool) async throws -> Int {
		var byUser: [User.ID: Entry] = [:]
		for incoming in entries {
			if let existing = byUser[incoming.id] {
				byUser[incoming.id] = Self.mergeMatchListEntries(existing, incoming)
			} else {
				byUser[incoming.id] = Self.normalizeMatchListEntry(incoming)
			}
		}
		
		if replaceAll {
			try await clearOut()
			return try await persistImportedEntries(Array(byUser.values), forceChangeNotification: true)
		}
		
		let existingByID = await existingEntriesByID(for: Array(byUser.keys))
		var toSave: [Entry] = []
		for (userID, incoming) in byUser {
			if let existing = existingByID[userID] {
				let merged = Self.mergeMatchListEntries(existing, incoming)
				let existingIDs = Set(existing.object.matches.map(\.id))
				let mergedIDs = Set(merged.object.matches.map(\.id))
				if mergedIDs != existingIDs
					|| merged.object.matches.count != existing.object.matches.count
					|| merged.object.highestLoadedIndex != existing.object.highestLoadedIndex
					|| merged.lastUpdate > existing.lastUpdate {
					toSave.append(merged)
				}
			} else {
				toSave.append(incoming)
			}
		}
		
		return try await persistImportedEntries(toSave, forceChangeNotification: false)
	}
	
	private static func normalizeMatchListEntry(_ entry: Entry) -> Entry {
		var byMatchID: [Match.ID: CompetitiveUpdate] = [:]
		for match in entry.object.matches {
			if byMatchID[match.id] == nil {
				byMatchID[match.id] = match
			}
		}
		let sorted = byMatchID.values.sorted { $0.startTime > $1.startTime }
		var copy = entry
		copy.object.matches = sorted
		return copy
	}
	
	private static func mergeMatchListEntries(_ lhs: Entry, _ rhs: Entry) -> Entry {
		let older = lhs.lastUpdate <= rhs.lastUpdate ? lhs : rhs
		let newer = lhs.lastUpdate <= rhs.lastUpdate ? rhs : lhs
		
		var byMatchID: [Match.ID: CompetitiveUpdate] = [:]
		for match in older.object.matches {
			byMatchID[match.id] = match
		}
		for match in newer.object.matches {
			byMatchID[match.id] = match
		}
		let sorted = byMatchID.values.sorted { $0.startTime > $1.startTime }
		let mergedList = MatchList(
			userID: newer.object.userID,
			matches: sorted,
			highestLoadedIndex: max(older.object.highestLoadedIndex, newer.object.highestLoadedIndex)
		)
		return Entry(lastUpdate: max(older.lastUpdate, newer.lastUpdate), object: mergedList)
	}
}

public extension ValorantClient {
	func autoUpdateMatchList(for userID: User.ID) async throws {
		let manager = LocalDataProvider.shared.matchListManager
		try await manager.autoUpdateObject(for: userID) { existing in
			let list = existing ?? MatchList(userID: userID)
			// never update match history for people on the denylist, but allow the first time
			guard list.matches.isEmpty || userID == self.userID || Denylist.allows(userID) else { return list }
			return try await list <- loadMatches <- autoFetchMatchListDetails
		}
	}
	
	func autoFetchMatchListDetails(for matchList: MatchList) {
		guard AppSettings.shouldAutoDownloadMatches() else {
			return
		}
		let targetUserID = matchList.userID
		let taskToken = UUID()
		let task = Task.detached(priority: .utility) { [self] in
			defer { LocalDataProvider.shared.clearAutoFetchTask(for: targetUserID, token: taskToken) }
			guard !Task.isCancelled else { return }
			guard AppSettings.shouldAutoDownloadMatches() else {
				return
			}
			guard let newestMatch = matchList.matches.first else { return }
			
			let manager = LocalDataProvider.shared.matchDetailsManager
			let maxAutoFetchedMatches = 10
			if let unloadedMatches = await manager.unloadedMatches(
				in: matchList,
				maxCount: maxAutoFetchedMatches
			) {
				guard !Task.isCancelled else { return }
				// the last loaded match is close enough to catch up with reasonably few requests—let's do it!
				try? await fetchMatchDetails(for: unloadedMatches)
			} else {
				guard !Task.isCancelled else { return }
				// too many unloaded matches—just fetch the most recent one
				try? await fetchMatchDetails(for: newestMatch.id)
			}
		}
		LocalDataProvider.shared.replaceAutoFetchTask(for: targetUserID, token: taskToken, task: task)
	}
	
	func updateMatchList(for userID: User.ID, update: @escaping (inout MatchList) async throws -> Void) async throws {
		let manager = LocalDataProvider.shared.matchListManager
		guard let matchList = await manager.cachedObject(for: userID) else { return }
		
		// never update match history for people on the denylist, but allow the first time
		guard matchList.matches.isEmpty || userID == self.userID || Denylist.allows(userID) else { return }
		
		LocalDataProvider.shared.store(try await matchList <- update <- autoFetchMatchListDetails)
	}
	
	func fetchCareerSummary(for userID: User.ID, forceFetch: Bool = false) async throws {
		let manager = LocalDataProvider.shared.careerSummaryManager
		
		// never update career summary for people on the denylist
		if userID != self.userID, !Denylist.allows(userID) {
			// but allow the first time
			let existing = await manager.cachedObject(for: userID)
			guard existing == nil else { return }
		}
		
		if forceFetch {
			try await manager.store(getCareerSummary(userID: userID), asOf: .now)
		} else {
			try await manager.fetchIfNecessary(for: userID, fetch: getCareerSummary)
		}
		
		if userID == self.userID, let summary = await manager.cachedObject(for: userID) {
			await LocalDataProvider.onOwnCareerSummaryFetched?(summary)
		}
	}
	
	private struct SubjectBisectBudget {
		var remainingProbes = 20
		var consecutiveSubjectErrors = 0
		static let maxConsecutiveFailures = 4
	}
	
	private static func isSubjectFetchError(_ error: Error) -> Bool {
		if case APIError.badResponseCode(_, _, let riotError) = error,
		   riotError?.errorCode == "SUBJECT_FETCH_ERROR" {
			return true
		}
		return false
	}
	
	private static func isCancellationError(_ error: Error) -> Bool {
		error is CancellationError || (error as? URLError)?.code == .cancelled
	}
	
	private static func shouldAbortBatchFetch(_ error: Error) -> Bool {
		if let apiError = error as? APIError {
			if apiError.recommendsReauthentication { return true }
			if case .rateLimited = apiError { return true }
		}
		return false
	}
	
	private static func deduplicateOrdered(_ ids: [User.ID]) -> [User.ID] {
		var seen: Set<User.ID> = Set(minimumCapacity: ids.count)
		return ids.filter { seen.insert($0).inserted }
	}
	
	private func fetchUsersChunkResilient(
		_ ids: [User.ID],
		budget: inout SubjectBisectBudget
	) async throws -> [User] {
		try Task.checkCancellation()
		guard !ids.isEmpty else { return [] }
		do {
			let users = try await getUsers(for: ids)
			LocalDataProvider.shared.clearUnfetchableUsers(ids)
			budget.consecutiveSubjectErrors = 0
			return users
		} catch {
			if Self.isCancellationError(error) {
				throw error
			}
			if Self.isSubjectFetchError(error) {
				if ids.count == 1 {
					LocalDataProvider.shared.markUserUnfetchable(ids[0])
					budget.consecutiveSubjectErrors += 1
					return []
				}
				if budget.remainingProbes < 2 || budget.consecutiveSubjectErrors >= SubjectBisectBudget.maxConsecutiveFailures {
					AppLogger.network.debug("skipping remaining SUBJECT_FETCH_ERROR chunk of \(ids.count) ids (bisect budget exhausted)")
					return []
				}
				budget.remainingProbes -= 2
				let mid = ids.count / 2
				let left = try await fetchUsersChunkResilient(Array(ids[..<mid]), budget: &budget)
				let right = try await fetchUsersChunkResilient(Array(ids[mid...]), budget: &budget)
				return left + right
			}
			throw error
		}
	}
	
	func fetchUsers(for ids: [User.ID], forceFetch: Bool = false) async throws {
		let manager = LocalDataProvider.shared.userManager
		let uniqueIDs = Self.deduplicateOrdered(ids)
		guard !uniqueIDs.isEmpty else { return }
		
		if !forceFetch {
			let eligibleIDs = LocalDataProvider.shared.filterTemporarilyUnfetchable(uniqueIDs)
			guard !eligibleIDs.isEmpty else { return }
			try await manager.fetchIfNecessary(eligibleIDs, fetch: getUsersChunked)
			return
		}
		
		let eligibleIDs = uniqueIDs.count == 1
			? uniqueIDs
			: LocalDataProvider.shared.filterTemporarilyUnfetchable(uniqueIDs)
		guard !eligibleIDs.isEmpty else { return }
		
		let chunkSize = 40
		var budget = SubjectBisectBudget()
		var firstError: Error?
		var succeededChunks = 0
		var handledSubjectErrors = false
		for start in stride(from: 0, to: eligibleIDs.count, by: chunkSize) {
			try Task.checkCancellation()
			let end = min(start + chunkSize, eligibleIDs.count)
			let chunk = Array(eligibleIDs[start..<end])
			do {
				let users = try await fetchUsersChunkResilient(chunk, budget: &budget)
				if !users.isEmpty {
					await manager.store(users, asOf: .now)
					succeededChunks += 1
				} else {
					handledSubjectErrors = true
				}
			} catch {
				if Self.isCancellationError(error) || Self.shouldAbortBatchFetch(error) {
					throw error
				}
				if firstError == nil {
					firstError = error
				}
			}
		}
		if let firstError, succeededChunks == 0, !handledSubjectErrors {
			throw firstError
		}
	}
	
	private func getUsersChunked(_ ids: [User.ID]) async throws -> [User] {
		let uniqueIDs = Self.deduplicateOrdered(ids)
		let eligibleIDs = LocalDataProvider.shared.filterTemporarilyUnfetchable(uniqueIDs)
		guard !eligibleIDs.isEmpty else { return [] }
		let chunkSize = 40
		var budget = SubjectBisectBudget()
		var result: [User] = []
		result.reserveCapacity(eligibleIDs.count)
		var firstError: Error?
		var succeededChunks = 0
		var handledSubjectErrors = false
		for start in stride(from: 0, to: eligibleIDs.count, by: chunkSize) {
			try Task.checkCancellation()
			let end = min(start + chunkSize, eligibleIDs.count)
			let chunk = Array(eligibleIDs[start..<end])
			do {
				let users = try await fetchUsersChunkResilient(chunk, budget: &budget)
				if !users.isEmpty {
					result.append(contentsOf: users)
					succeededChunks += 1
				} else {
					handledSubjectErrors = true
				}
			} catch {
				if Self.isCancellationError(error) || Self.shouldAbortBatchFetch(error) {
					throw error
				}
				if firstError == nil {
					firstError = error
				}
			}
		}
		if let firstError, succeededChunks == 0, !handledSubjectErrors {
			throw firstError
		}
		return result
	}
	
	func fetchIdentity(for userID: User.ID, forceFetch: Bool = false) async throws {
		guard userID == self.userID else { return }
		let manager = LocalDataProvider.shared.playerIdentityManager
		let fetch: (User.ID) async throws -> Player.Identity = { [self] id in
			async let loadout = getLoadout()
			async let level = getAccountLevel()
			let cached = await manager.cachedObject(for: id)
			let resolvedLoadout = try await loadout
			return Player.Identity(
				id: id,
				cardID: resolvedLoadout.identity.card,
				titleID: resolvedLoadout.identity.title,
				accountLevel: (try? await level) ?? cached?.accountLevel ?? 0,
				isIncognito: resolvedLoadout.isIncognito
			)
		}
		if forceFetch {
			try await manager.store(fetch(userID), asOf: .now)
		} else {
			try await manager.fetchIfNecessary(for: userID, fetch: fetch)
		}
	}
	
	func fetchMatchDetails(for matchID: Match.ID) async throws {
		let manager = LocalDataProvider.shared.matchDetailsManager
		try await manager.fetchIfNecessary(for: matchID) {
			let details = try await getMatchDetails(matchID: $0)
				<- LocalDataProvider.dataFetched
			let missingUserIDs = details.players.filter(\.gameName.isEmpty).map(\.id)
			if !missingUserIDs.isEmpty {
				try? await fetchUsers(for: missingUserIDs)
			}
			return details
		}
	}
	
	func fetchMatchDetails(for matchIDs: [Match.ID]) async throws {
		try await withThrowingTaskGroup(of: Void.self) { group in
			var iterator = matchIDs.makeIterator()
			for _ in 0..<4 {
				guard let nextID = iterator.next() else { break }
				group.addTask {
					try await self.fetchMatchDetails(for: nextID)
				}
			}
			while try await group.next() != nil {
				if let nextID = iterator.next() {
					group.addTask {
						try await self.fetchMatchDetails(for: nextID)
					}
				}
			}
		}
	}
	
	func prefetchPlayerPreview(for user: User, latestMatchID: Match.ID?) async -> Player.Identity? {
		await LocalDataProvider.shared.userManager.store(user, asOf: .now)
		
		async let summaryTask: Void = {
			try? await self.fetchCareerSummary(for: user.id)
		}()
		async let identityTask: Player.Identity? = self.resolvePlayerIdentity(
			for: user.id,
			latestMatchID: latestMatchID
		)
		
		let (_, identity) = await (summaryTask, identityTask)
		return identity
	}
	
	private func resolvePlayerIdentity(for userID: User.ID, latestMatchID: Match.ID?) async -> Player.Identity? {
		if userID == self.userID {
			try? await fetchIdentity(for: userID)
			return await LocalDataProvider.shared.playerIdentityManager.cachedObject(for: userID)
		}
		
		if let latestMatchID {
			try? await fetchMatchDetails(for: latestMatchID)
			if let details = await LocalDataProvider.shared.matchDetailsManager.cachedObject(for: latestMatchID),
			   let player = details.players.first(where: { $0.id == userID }) {
				let identity = player.identity
				await LocalDataProvider.shared.playerIdentityManager.store(
					identity,
					asOf: details.matchInfo.gameStart
				)
				return await LocalDataProvider.shared.playerIdentityManager.cachedObject(for: userID) ?? identity
			}
		}
		
		return await LocalDataProvider.shared.playerIdentityManager.cachedObject(for: userID)
	}
	
	func backfillMissingIdentities(for entries: [(userID: User.ID, location: Location)]) async {
		let maxConcurrent = 3
		await withTaskGroup(of: Void.self) { group in
			var index = 0
			for (userID, location) in entries {
				guard !Task.isCancelled else { break }
				if index >= maxConcurrent {
					await group.next()
				}
				index += 1
				group.addTask {
					guard await LocalDataProvider.shared.playerIdentityManager.cachedObject(for: userID) == nil else {
						return
					}
					let scoped = self.in(location)
					if userID == self.userID {
						try? await scoped.fetchIdentity(for: userID)
					} else if let latestMatchID = try? await scoped.getMatchHistory(userID: userID, count: 1).first?.matchID {
						_ = await scoped.resolvePlayerIdentity(for: userID, latestMatchID: latestMatchID)
					}
				}
			}
		}
	}
}
