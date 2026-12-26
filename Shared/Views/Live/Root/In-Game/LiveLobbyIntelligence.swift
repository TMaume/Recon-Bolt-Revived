import ReconBoltWidgetCore
import Foundation
import SwiftUI
import ValorantAPI

@MainActor
final class LiveLobbyIntelligence: ObservableObject {
	enum PartySource: Hashable {
		case localParty
		case socialParty
		case recentMatch
		
		var label: String {
			switch self {
			case .localParty: return String(localized: "Your Party")
			case .socialParty: return String(localized: "Social Party")
			case .recentMatch: return String(localized: "Recent Match Party")
			}
		}
	}
	
	struct PartyGroup: Identifiable, Hashable {
		var id: Int
		var colorIndex: Int
		var memberIDs: [Player.ID]
		var teamID: Team.ID?
		var source: PartySource
		
		var sizeLabel: String {
			switch memberIDs.count {
			case 2: return String(localized: "Duo")
			case 3: return String(localized: "Trio")
			case 4: return String(localized: "4-Stack")
			case 5: return String(localized: "5-Stack")
			default: return String(localized: "\(memberIDs.count)-Stack")
			}
		}
	}
	
	struct AgentPickCount: Hashable, Identifiable {
		var id: Agent.ID { agentID }
		var agentID: Agent.ID
		var count: Int
	}
	
	struct PlayerOverviewStats: Hashable {
		var playerID: Player.ID
		var fetchedAt: Date
		var matchesAnalyzed: Int
		var wins: Int
		var losses: Int
		var draws: Int
		var winRate: Double
		var avgKD: Double
		var avgACS: Double
		var avgADR: Double
		var avgHSPercent: Double
		var recentResults: [Bool?]
		var topAgents: [AgentPickCount]
		var peakRankTier: Int?
	}
	
	enum OverviewLoadState: Equatable {
		case idle
		case loading
		case loaded(PlayerOverviewStats)
		case failed(String)
	}
	
	enum LoadoutsLoadState {
		case idle
		case loading
		case loaded([Player.ID: LivePlayerLoadout])
		case failed(String)
	}
	
	@Published private(set) var partyByPlayer: [Player.ID: PartyGroup] = [:]
	@Published private(set) var isDetectingParties = false
	@Published private(set) var overviewStates: [Player.ID: OverviewLoadState] = [:]
	@Published private(set) var loadoutsState: LoadoutsLoadState = .idle
	@Published private(set) var isScoutingLobby = false
	@Published private(set) var scoutProgress: (done: Int, total: Int)? = nil
	@Published private(set) var cachedTagsByPlayer: [Player.ID: [LobbyPlayerTag]] = [:]
	@Published private(set) var cachedThreatByPlayer: [Player.ID: LobbyThreatLevel] = [:]
	@Published private(set) var pregameEnemyIDs: [Player.ID] = []
	
	private struct ScoutSessionCache {
		var matchID: Match.ID
		var overviewStates: [Player.ID: OverviewLoadState]
		var cachedTagsByPlayer: [Player.ID: [LobbyPlayerTag]]
		var cachedThreatByPlayer: [Player.ID: LobbyThreatLevel]
		var autoScoutAttemptedIDs: Set<Player.ID>
	}
	
	private static var scoutSessionCache: ScoutSessionCache?
	private var activeMatchIDForCache: Match.ID?
	private var detectedMatchID: Match.ID?
	private var detectedMatchKey: String?
	private var inFlightOverviewPlayers: Set<Player.ID> = []
	private var loadoutsCacheKey: String?
	private var inFlightLoadoutsCacheKey: String?
	private var pregameEnemyCacheMatchID: Match.ID?
	
	func partyGroup(for playerID: Player.ID) -> PartyGroup? {
		partyByPlayer[playerID]
	}
	
	func overviewState(for playerID: Player.ID) -> OverviewLoadState {
		overviewStates[playerID] ?? .idle
	}
	
	func playerTags(for playerID: Player.ID) -> [LobbyPlayerTag] {
		cachedTagsByPlayer[playerID] ?? []
	}
	
	func playerThreat(for playerID: Player.ID) -> LobbyThreatLevel? {
		cachedThreatByPlayer[playerID]
	}
	
	func setScoutingState(active: Bool, progress: (done: Int, total: Int)?) {
		isScoutingLobby = active
		scoutProgress = progress
	}
	
	func storeCachedIntel(tags: [Player.ID: [LobbyPlayerTag]], threats: [Player.ID: LobbyThreatLevel]) {
		cachedTagsByPlayer = tags
		cachedThreatByPlayer = threats
	}
	
	func hydrateSessionCacheIfNeeded(for matchID: Match.ID) {
		activeMatchIDForCache = matchID
		guard let cache = Self.scoutSessionCache else { return }
		guard cache.matchID == matchID else {
			Self.scoutSessionCache = nil
			return
		}
		
		var restoredAny = false
		for (playerID, state) in cache.overviewStates {
			guard case .loaded(let stats) = state,
				  stats.fetchedAt.timeIntervalSinceNow > Double(-600) else {
				continue
			}
			if overviewStates[playerID] == nil {
				overviewStates[playerID] = state
				restoredAny = true
			}
		}
		if restoredAny {
			var nextTags = cachedTagsByPlayer
			var nextThreats = cachedThreatByPlayer
			for (playerID, tags) in cache.cachedTagsByPlayer where nextTags[playerID] == nil {
				nextTags[playerID] = tags
			}
			for (playerID, threat) in cache.cachedThreatByPlayer where nextThreats[playerID] == nil {
				nextThreats[playerID] = threat
			}
			cachedTagsByPlayer = nextTags
			cachedThreatByPlayer = nextThreats
		}
	}
	
	func autoScoutAttemptedIDs(for matchID: Match.ID) -> Set<Player.ID> {
		guard let cache = Self.scoutSessionCache, cache.matchID == matchID else { return [] }
		return cache.autoScoutAttemptedIDs
	}
	
	func markAutoScoutAttempted(_ playerIDs: [Player.ID], for matchID: Match.ID) {
		var cache = (Self.scoutSessionCache?.matchID == matchID ? Self.scoutSessionCache : nil)
			?? ScoutSessionCache(
				matchID: matchID,
				overviewStates: [:],
				cachedTagsByPlayer: [:],
				cachedThreatByPlayer: [:],
				autoScoutAttemptedIDs: []
			)
		cache.autoScoutAttemptedIDs.formUnion(playerIDs)
		Self.scoutSessionCache = cache
	}
	
	func persistSessionCache(for matchID: Match.ID? = nil) {
		guard let targetMatchID = matchID ?? activeMatchIDForCache else { return }
		activeMatchIDForCache = targetMatchID
		let existingAttempted = (Self.scoutSessionCache?.matchID == targetMatchID)
			? (Self.scoutSessionCache?.autoScoutAttemptedIDs ?? [])
			: []
		var freshOverviews: [Player.ID: OverviewLoadState] = [:]
		for (playerID, state) in overviewStates {
			if case .loaded(let stats) = state,
			   stats.fetchedAt.timeIntervalSinceNow > Double(-600) {
				freshOverviews[playerID] = state
			}
		}
		Self.scoutSessionCache = ScoutSessionCache(
			matchID: targetMatchID,
			overviewStates: freshOverviews,
			cachedTagsByPlayer: cachedTagsByPlayer,
			cachedThreatByPlayer: cachedThreatByPlayer,
			autoScoutAttemptedIDs: existingAttempted
		)
	}
	
	func loadout(for playerID: Player.ID) -> LivePlayerLoadout? {
		if case .loaded(let map) = loadoutsState {
			return map[playerID]
		}
		return nil
	}
	
	// MARK: - Guarded Live Lobby Party Detection
	
	func detectParties(
		matchKey: String,
		matchID: Match.ID,
		players: [(id: Player.ID, teamID: Team.ID?)],
		localUserID: User.ID,
		socialFriends: [XMPPFriend],
		using client: ValorantClient
	) async {
		guard detectedMatchKey != matchKey else { return }
		if detectedMatchID != matchID {
			partyByPlayer = [:]
		}
		detectedMatchID = matchID
		detectedMatchKey = matchKey
		isDetectingParties = true
		defer { isDetectingParties = false }
		
		let lobbyIDs = players.map(\.id)
		let lobbySet = Set(lobbyIDs)
		let teamByPlayer: [Player.ID: Team.ID?] = Dictionary(uniqueKeysWithValues: players.map { ($0.id, $0.teamID) })
		let orderIndex: [Player.ID: Int] = Dictionary(uniqueKeysWithValues: lobbyIDs.enumerated().map { ($0.element, $0.offset) })
		
		func sameTeamOrPregame(_ a: Player.ID, _ b: Player.ID) -> Bool {
			guard let teamA = teamByPlayer[a], let teamB = teamByPlayer[b] else { return false }
			return teamA == teamB
		}
		
		// Disjoint-set (Union-Find) over lobby players
		var parent: [Player.ID: Player.ID] = Dictionary(uniqueKeysWithValues: lobbyIDs.map { ($0, $0) })
		var sourceByRoot: [Player.ID: PartySource] = [:]
		
		func find(_ id: Player.ID) -> Player.ID {
			var cur = id
			while let next = parent[cur], next != cur {
				cur = next
			}
			var walker = id
			while let next = parent[walker], next != cur {
				parent[walker] = cur
				walker = next
			}
			return cur
		}
		
		func unite(_ a: Player.ID, _ b: Player.ID, source: PartySource) {
			guard lobbySet.contains(a), lobbySet.contains(b), sameTeamOrPregame(a, b) else { return }
			let ra = find(a)
			let rb = find(b)
			if ra != rb {
				parent[rb] = ra
				if sourceByRoot[ra] == nil {
					sourceByRoot[ra] = source
				}
			}
		}
		
		func uniteGroup(_ members: [Player.ID], source: PartySource) {
			guard members.count >= 2, let first = members.first else { return }
			for member in members.dropFirst() {
				unite(first, member, source: source)
			}
		}
		
		// Layer 1A: Own active party (instant)
		if let myParty = try? await client.getPartyInfo() {
			LocalDataProvider.dataFetched(myParty)
			let present = myParty.members.map(\.id).filter { lobbySet.contains($0) && sameTeamOrPregame(localUserID, $0) }
			uniteGroup(present, source: .localParty)
		}
		guard !Task.isCancelled else { return }
		
		// Layer 1B: Online XMPP friends sharing a partyID (instant)
		var bySocialParty: [String: [Player.ID]] = [:]
		for friend in socialFriends {
			guard let uid = friend.resolvedUserID,
				  lobbySet.contains(uid),
				  let partyID = friend.partyID?.trimmingCharacters(in: .whitespacesAndNewlines),
				  !partyID.isEmpty else {
				continue
			}
			bySocialParty[partyID, default: []].append(uid)
		}
		for members in bySocialParty.values where members.count >= 2 {
			// Partition by team in case custom/cross-team edge cases exist
			let groupedByTeam = Dictionary(grouping: members, by: { teamByPlayer[$0] ?? nil })
			for teamMembers in groupedByTeam.values where teamMembers.count >= 2 {
				uniteGroup(teamMembers, source: .socialParty)
			}
		}
		
		// Layer 2: Bounded recent-match inference for still-ungrouped players (max 1 match-history + cached/latest detail)
		var groupedCounts: [Player.ID: Int] = [:]
		for id in lobbyIDs {
			groupedCounts[find(id), default: 0] += 1
		}
		let ungrouped = lobbyIDs.filter { groupedCounts[find($0), default: 0] < 2 }
		
		if ungrouped.count >= 2 {
			let candidates = Array(ungrouped.prefix(12))
			let rawCandidateIDs = candidates.map(\.description)
			var recentMatchIDs: [Match.ID] = []
			var seenMatchIDs: Set<Match.ID> = []
			
			// Bounded concurrency = 3 for fetching latest match ID per candidate
			for start in stride(from: 0, to: rawCandidateIDs.count, by: 3) {
				guard !Task.isCancelled else { return }
				let batch = Array(rawCandidateIDs[start..<min(start + 3, rawCandidateIDs.count)])
				let batchMatchIDs: [String] = await withTaskGroup(of: String?.self) { group in
					for rawUID in batch {
						group.addTask {
							guard let uid = Player.ID(rawUID) else { return nil }
							let entries = try? await client.getMatchHistory(userID: uid, startIndex: 0, count: 1)
							return entries?.first?.matchID.description
						}
					}
					var results: [String] = []
					for await matchRaw in group {
						if let matchRaw {
							results.append(matchRaw)
						}
					}
					return results
				}
				for raw in batchMatchIDs {
					if let mid = Match.ID(raw), seenMatchIDs.insert(mid).inserted {
						recentMatchIDs.append(mid)
					}
				}
			}
			
			let boundedMatches = Array(recentMatchIDs.prefix(10))
			var loadedDetails: [MatchDetails] = []
			var missingMatches: [Match.ID] = []
			
			for mid in boundedMatches {
				if let cached = await LocalDataProvider.shared.matchDetailsManager.cachedObject(for: mid) {
					loadedDetails.append(cached)
				} else {
					missingMatches.append(mid)
				}
			}
			
			let missingRaw = missingMatches.map(\.description)
			for start in stride(from: 0, to: missingRaw.count, by: 3) {
				guard !Task.isCancelled else { return }
				let batch = Array(missingRaw[start..<min(start + 3, missingRaw.count)])
				let fetched: [MatchDetails] = await withTaskGroup(of: MatchDetails?.self) { group in
					for rawMID in batch {
						group.addTask {
							guard let mid = Match.ID(rawMID) else { return nil }
							return try? await client.getMatchDetails(matchID: mid)
						}
					}
					var list: [MatchDetails] = []
					for await detail in group {
						if let detail {
							list.append(detail)
						}
					}
					return list
				}
				for detail in fetched {
					LocalDataProvider.shared.matchDetailsManager.store(detail, asOf: detail.matchInfo.gameStart)
					LocalDataProvider.dataFetched(detail)
					loadedDetails.append(detail)
				}
			}
			
			for detail in loadedDetails {
				let byParty = Dictionary(
					grouping: detail.players.filter { lobbySet.contains($0.id) },
					by: \.partyID
				)
				for partyMembers in byParty.values where partyMembers.count >= 2 {
					let groupedByTeam = Dictionary(grouping: partyMembers.map(\.id), by: { teamByPlayer[$0] ?? nil })
					for sameTeamIDs in groupedByTeam.values where sameTeamIDs.count >= 2 {
						uniteGroup(sameTeamIDs, source: .recentMatch)
					}
				}
			}
		}
		
		// Collect connected party components (>= 2 members)
		var components: [Player.ID: [Player.ID]] = [:]
		for id in lobbyIDs {
			components[find(id), default: []].append(id)
		}
		let validGroups = components
			.filter { $0.value.count >= 2 }
			.map { root, members -> (members: [Player.ID], source: PartySource, teamID: Team.ID?) in
				let sortedMembers = members.sorted { (orderIndex[$0] ?? 999) < (orderIndex[$1] ?? 999) }
				let source = sourceByRoot[root] ?? .recentMatch
				let resolvedTeamID = teamByPlayer[root] ?? nil
				return (sortedMembers, source, resolvedTeamID)
			}
			.sorted { lhs, rhs in
				let lHasMe = lhs.members.contains(localUserID)
				let rHasMe = rhs.members.contains(localUserID)
				if lHasMe != rHasMe { return lHasMe }
				if lhs.members.count != rhs.members.count { return lhs.members.count > rhs.members.count }
				return (orderIndex[lhs.members[0]] ?? 999) < (orderIndex[rhs.members[0]] ?? 999)
			}
		
		var finalMap: [Player.ID: PartyGroup] = [:]
		for (idx, item) in validGroups.enumerated() {
			let group = PartyGroup(
				id: idx + 1,
				colorIndex: idx,
				memberIDs: item.members,
				teamID: item.teamID,
				source: item.source
			)
			for member in item.members {
				finalMap[member] = group
			}
		}
		partyByPlayer = finalMap
	}
	
	// MARK: - On-Demand 1-Click Stats Overview (Max 8 Matches, 10-min TTL)
	
	func loadOverview(
		for playerID: Player.ID,
		using client: ValorantClient,
		force: Bool = false
	) async {
		if !force,
		   case .loaded(let existing) = overviewStates[playerID],
		   existing.fetchedAt.timeIntervalSinceNow > Double(-600) {
			return
		}
		guard !inFlightOverviewPlayers.contains(playerID) else { return }
		inFlightOverviewPlayers.insert(playerID)
		defer { inFlightOverviewPlayers.remove(playerID) }
		
		overviewStates[playerID] = .loading
		
		let targetRawID = playerID.description
		async let summaryFetch: Void = {
			try? await client.fetchCareerSummary(for: playerID)
		}()
		
		let historyEntries: [MatchHistoryEntry]
		do {
			historyEntries = try await client.getMatchHistory(userID: playerID, startIndex: 0, count: 8)
		} catch {
			if Task.isCancelled || error is CancellationError { return }
			overviewStates[playerID] = .failed(error.localizedDescription)
			return
		}
		
		let matchIDs = Array(historyEntries.prefix(8).map(\.matchID))
		var detailsByID: [Match.ID: MatchDetails] = [:]
		var missingIDs: [Match.ID] = []
		for matchID in matchIDs {
			if let cached = await LocalDataProvider.shared.matchDetailsManager.cachedObject(for: matchID) {
				detailsByID[matchID] = cached
			} else {
				missingIDs.append(matchID)
			}
		}
		
		let missingRaw = missingIDs.map(\.description)
		for start in stride(from: 0, to: missingRaw.count, by: 3) {
			guard !Task.isCancelled else { return }
			let batch = Array(missingRaw[start..<min(start + 3, missingRaw.count)])
			let fetched: [MatchDetails] = await withTaskGroup(of: MatchDetails?.self) { group in
				for rawMID in batch {
					group.addTask {
						guard let mid = Match.ID(rawMID) else { return nil }
						return try? await client.getMatchDetails(matchID: mid)
					}
				}
				var list: [MatchDetails] = []
				for await detail in group {
					if let detail {
						list.append(detail)
					}
				}
				return list
			}
			for detail in fetched {
				LocalDataProvider.shared.matchDetailsManager.store(detail, asOf: detail.matchInfo.gameStart)
				LocalDataProvider.dataFetched(detail)
				detailsByID[detail.id] = detail
			}
		}
		
		_ = await summaryFetch
		guard !Task.isCancelled else { return }
		
		let summary = await LocalDataProvider.shared.careerSummaryManager.cachedObject(for: playerID)
		let peakRankTier = summary?.competitiveInfo?.bySeason?.values.compactMap { $0.peakRank()?.rank }.max()
		
		let orderedMatches = matchIDs.compactMap { detailsByID[$0] }
		var wins = 0
		var losses = 0
		var draws = 0
		var totalKills = 0
		var totalDeaths = 0
		var totalScore = 0
		var totalRounds = 0
		var totalDamage = 0
		var headshots = 0
		var totalHits = 0
		var recentResults: [Bool?] = []
		var agentCounts: [Agent.ID: Int] = [:]
		
		for match in orderedMatches {
			guard let player = match.players.first(where: { $0.id.description == targetRawID }) else { continue }
			if let agentID = player.agentID {
				agentCounts[agentID, default: 0] += 1
			}
			
			let ownTeam = match.teams.first { $0.id == player.teamID }
			let anyTeamWon = match.teams.contains(where: \.won)
			if let ownTeam, ownTeam.won {
				wins += 1
				recentResults.append(true)
			} else if !anyTeamWon {
				draws += 1
				recentResults.append(nil)
			} else {
				losses += 1
				recentResults.append(false)
			}
			
			let stats = player.stats
			totalKills += stats?.kills ?? 0
			totalDeaths += stats?.deaths ?? 0
			totalScore += stats?.score ?? 0
			let matchRounds = max(1, stats?.roundsPlayed ?? match.roundResults.count)
			totalRounds += matchRounds
			
			var matchDmg = 0
			if !match.roundResults.isEmpty {
				for round in match.roundResults {
					if let pStats = round.playerStats.first(where: { $0.subject.description == targetRawID }) {
						for dmg in pStats.damageDealt {
							matchDmg += dmg.damage
							headshots += dmg.headshots
							totalHits += dmg.headshots + dmg.bodyshots + dmg.legshots
						}
					}
				}
			} else if let fallbackDmg = player.damageDealtByRound {
				matchDmg = fallbackDmg.reduce(0) { $0 + $1.damage }
			}
			totalDamage += matchDmg
		}
		
		let matchesAnalyzed = recentResults.count
		let decided = wins + losses
		let winRate = decided > 0 ? Double(wins) * Double(100) / Double(decided) : Double(0)
		let avgKD = totalDeaths > 0 ? Double(totalKills) / Double(totalDeaths) : Double(totalKills)
		let effectiveRounds = max(1, totalRounds)
		let avgACS = Double(totalScore) / Double(effectiveRounds)
		let avgADR = Double(totalDamage) / Double(effectiveRounds)
		let avgHSPercent = totalHits > 0 ? Double(headshots) * Double(100) / Double(totalHits) : Double(0)
		let topAgents = agentCounts
			.sorted { lhs, rhs in
				if lhs.value != rhs.value { return lhs.value > rhs.value }
				return lhs.key.description < rhs.key.description
			}
			.prefix(3)
			.map { AgentPickCount(agentID: $0.key, count: $0.value) }
		
		let overview = PlayerOverviewStats(
			playerID: playerID,
			fetchedAt: .now,
			matchesAnalyzed: matchesAnalyzed,
			wins: wins,
			losses: losses,
			draws: draws,
			winRate: winRate,
			avgKD: avgKD,
			avgACS: avgACS,
			avgADR: avgADR,
			avgHSPercent: avgHSPercent,
			recentResults: recentResults,
			topAgents: topAgents,
			peakRankTier: peakRankTier
		)
		overviewStates[playerID] = .loaded(overview)
	}
	
	// MARK: - Cached Live Match Loadouts
	
	func loadMatchLoadouts(
		matchID: Match.ID,
		players: [(id: Player.ID, agentID: Agent.ID?)],
		inPregame: Bool = false,
		using client: ValorantClient,
		force: Bool = false
	) async {
		let cacheKey = "\(inPregame ? "pregame" : "live"):\(matchID)"
		if loadoutsCacheKey != cacheKey {
			loadoutsCacheKey = cacheKey
			loadoutsState = .idle
			if !inPregame || pregameEnemyCacheMatchID != matchID {
				pregameEnemyCacheMatchID = nil
				if !pregameEnemyIDs.isEmpty {
					pregameEnemyIDs = []
				}
			}
		}
		if !force {
			if case .loaded = loadoutsState { return }
		}
		guard inFlightLoadoutsCacheKey != cacheKey else { return }
		inFlightLoadoutsCacheKey = cacheKey
		loadoutsState = .loading
		defer {
			if inFlightLoadoutsCacheKey == cacheKey {
				inFlightLoadoutsCacheKey = nil
			}
		}
		
		do {
			let rawLoadouts = inPregame
				? try await client.getPregameLoadouts(matchID)
				: try await client.getLiveGameLoadouts(matchID)
			guard loadoutsCacheKey == cacheKey else { return }
			var byPlayer: [Player.ID: LivePlayerLoadout] = [:]
			byPlayer.reserveCapacity(rawLoadouts.count)
			
			// Index players by agent for fallback matching if Subject is ever omitted.
			var playersByAgent: [Agent.ID: [Player.ID]] = [:]
			for player in players {
				if let agentID = player.agentID {
					playersByAgent[agentID, default: []].append(player.id)
				}
			}
			
			let allyIDSet = inPregame ? Set(players.map(\.id)) : []
			var discoveredEnemies: [Player.ID] = []
			var seenEnemyIDs: Set<Player.ID> = []
			
			for entry in rawLoadouts {
				if let subject = entry.subject {
					byPlayer[subject] = entry
					if inPregame,
					   !allyIDSet.contains(subject),
					   seenEnemyIDs.insert(subject).inserted {
						discoveredEnemies.append(subject)
					}
				} else if let agentID = entry.characterID,
						  let candidates = playersByAgent[agentID],
						  candidates.count == 1 {
					byPlayer[candidates[0]] = entry
				}
			}
			
			if inPregame {
				pregameEnemyCacheMatchID = matchID
				if pregameEnemyIDs != discoveredEnemies {
					pregameEnemyIDs = discoveredEnemies
				}
			}
			
			loadoutsState = .loaded(byPlayer)
		} catch {
			guard loadoutsCacheKey == cacheKey else { return }
			if inPregame, pregameEnemyCacheMatchID != matchID, !pregameEnemyIDs.isEmpty {
				pregameEnemyIDs = []
			}
			loadoutsState = .failed(error.localizedDescription)
		}
	}
}
