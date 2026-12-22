import ReconBoltWidgetCore
import Foundation
import ValorantAPI

enum TeamCompVetoCalculator {
	struct Input {
		var userID: User.ID
		var selfName: String
		var selectedTeammateIDs: [User.ID]
		var entries: [CachedGroupMatchSummary]
		var extraEntriesByTeammate: [User.ID: [CachedGroupMatchSummary]]
		var friendHints: [User.ID: GroupFriendHint]
		var resolvedNames: [User.ID: ResolvedPlayerName]
		var selectedActID: Season.ID?
		var queueScope: GroupPerformanceQueueScope
		var assets: AssetCollection?
		var manualAgentOverrides: [MapID: [User.ID: Agent.ID]]
	}
	
	private struct MatchStatSample {
		var mapID: MapID
		var won: Bool
		var tied: Bool
		var kills: Int
		var deaths: Int
		var score: Int
		var rounds: Int
	}
	
	private struct RawAgentStat {
		var matches = 0
		var wins = 0
		var kills = 0
		var deaths = 0
		var score = 0
		var rounds = 0
		var byMap: [MapID: (matches: Int, wins: Int)] = [:]
		
		mutating func add(_ sample: MatchStatSample) {
			matches += 1
			if !sample.tied && sample.won { wins += 1 }
			kills += sample.kills
			deaths += sample.deaths
			score += sample.score
			rounds += max(1, sample.rounds)
			var mapEntry = byMap[sample.mapID] ?? (0, 0)
			mapEntry.matches += 1
			if !sample.tied && sample.won { mapEntry.wins += 1 }
			byMap[sample.mapID] = mapEntry
		}
	}
	
	private struct RawMapStat {
		var matches = 0
		var wins = 0
		var losses = 0
		var draws = 0
		var kills = 0
		var deaths = 0
		var score = 0
		var rounds = 0
		
		mutating func add(_ sample: MatchStatSample) {
			matches += 1
			if sample.tied {
				draws += 1
			} else if sample.won {
				wins += 1
			} else {
				losses += 1
			}
			kills += sample.kills
			deaths += sample.deaths
			score += sample.score
			rounds += max(1, sample.rounds)
		}
		
		func build(mapID: MapID) -> GroupMapStat {
			let decided = wins + losses
			return GroupMapStat(
				id: mapID,
				matches: matches,
				wins: wins,
				losses: losses,
				draws: draws,
				winRate: decided > 0 ? Double(wins) / Double(decided) : Double(0),
				kd: deaths > 0 ? Double(kills) / Double(deaths) : Double(kills),
				avgACS: rounds > 0 ? Double(score) / Double(rounds) : Double(0)
			)
		}
	}
	
	private struct PlayerAccumulator {
		var id: User.ID
		var isSelf: Bool
		var gameName = ""
		var tagLine = ""
		var cardID: PlayerCard.ID?
		var competitiveTier: Int?
		var latestDate: Date = .distantPast
		var seenMatchIDs: Set<Match.ID> = []
		var agents: [Agent.ID: RawAgentStat] = [:]
		var maps: [MapID: RawMapStat] = [:]
		
		mutating func updateIdentity(from participant: CachedGroupParticipant, gameStart: Date) {
			guard gameStart >= latestDate || gameName.isEmpty else { return }
			latestDate = gameStart
			if !participant.gameName.isEmpty {
				gameName = participant.gameName
				tagLine = participant.tagLine
			}
			if !participant.cardID.isPseudoNull {
				cardID = participant.cardID
			}
			if participant.competitiveTier >= 3 {
				competitiveTier = participant.competitiveTier
			}
		}
		
		mutating func record(matchID: Match.ID, agentID: Agent.ID?, sample: MatchStatSample) {
			guard seenMatchIDs.insert(matchID).inserted else { return }
			if let agentID, agentID != .abilityDraftAgent {
				agents[agentID, default: RawAgentStat()].add(sample)
			}
			maps[sample.mapID, default: RawMapStat()].add(sample)
		}
	}
	
	fileprivate struct CandidateAgent {
		var agentID: Agent.ID
		var role: ValorantRoleKind?
		var comfortMatches: Int
		var winRate: Double
		var isMapProven: Bool
		var isManualOverride: Bool
		var individualScore: Double
	}
	
	static func compute(input: Input) -> MapVetoPlan {
		let rosterIDs = [input.userID] + Array(input.selectedTeammateIDs.filter { $0 != input.userID }.prefix(4))
		let filteredSelf = filterEntries(input.entries, actID: input.selectedActID, scope: input.queueScope)
		let roster = buildRoster(rosterIDs: rosterIDs, filteredSelf: filteredSelf, input: input)
		let sharedByMap = computeSharedMapStats(filteredSelf: filteredSelf, selectedTeammates: Set(rosterIDs.dropFirst()))
		
		var playedMapIDs: Set<MapID> = Set(filteredSelf.map(\.mapID))
		for profile in roster {
			playedMapIDs.formUnion(profile.mapStats.keys)
		}
		let mapList = MapRatingCalculator.eligibleCatalogMaps(assets: input.assets, playedMapIDs: playedMapIDs)
		let roleFallbacks = CompAssignmentOptimizer.buildRoleFallbackAgents(assets: input.assets)
		
		var rawRecommendations = mapList.map { mapInfo in
			CompAssignmentOptimizer.buildMapRecommendation(
				mapID: mapInfo.id,
				roster: roster,
				sharedStat: sharedByMap[mapInfo.id],
				manualOverrides: input.manualAgentOverrides[mapInfo.id] ?? [:],
				roleFallbacks: roleFallbacks,
				assets: input.assets
			)
		}
		
		sortAndTagRecommendations(&rawRecommendations)
		return MapVetoPlan(
			roster: roster,
			mapRecommendations: rawRecommendations,
			topPicks: Array(rawRecommendations.prefix(3)),
			priorityBans: Array(rawRecommendations.suffix(min(2, rawRecommendations.count)).reversed())
		)
	}
	
	private static func sortAndTagRecommendations(_ recommendations: inout [MapCompRecommendation]) {
		recommendations.sort { lhs, rhs in
			if abs(lhs.vetoScore - rhs.vetoScore) > Double(0.05) {
				return lhs.vetoScore > rhs.vetoScore
			}
			if lhs.compScore != rhs.compScore {
				return lhs.compScore > rhs.compScore
			}
			return lhs.mapID.rawValue < rhs.mapID.rawValue
		}
		let total = recommendations.count
		let banThreshold = max(1, min(3, total / 4))
		for index in recommendations.indices {
			if index < 2 && recommendations[index].vetoScore >= Double(52) {
				recommendations[index].vetoTier = .mustPick
			} else if index < max(2, total / 3) && recommendations[index].vetoScore >= Double(46) {
				recommendations[index].vetoTier = .strongPick
			} else if index >= total - banThreshold {
				recommendations[index].vetoTier = .priorityBan
			} else {
				recommendations[index].vetoTier = .neutral
			}
		}
	}
	
	private static let standardBombQueues: Set<QueueID> = [.competitive, .unrated, .swiftplay]

	private static func isStandardBombEntry(_ entry: CachedGroupMatchSummary) -> Bool {
		if let queue = entry.queueID {
			return standardBombQueues.contains(queue)
		}
		return entry.modeID == .standard || entry.modeID == .swiftplay
	}

	private static func filterEntries(
		_ entries: [CachedGroupMatchSummary],
		actID: Season.ID?,
		scope: GroupPerformanceQueueScope
	) -> [CachedGroupMatchSummary] {
		entries.filter { entry in
			entry.isCompleted
				&& isStandardBombEntry(entry)
				&& (actID == nil || entry.seasonID == actID)
				&& scope.accepts(queueID: entry.queueID, modeID: entry.modeID)
		}
	}
	
	private static func buildRoster(
		rosterIDs: [User.ID],
		filteredSelf: [CachedGroupMatchSummary],
		input: Input
	) -> [SquadPlayerProfile] {
		var accumulators: [User.ID: PlayerAccumulator] = Dictionary(
			uniqueKeysWithValues: rosterIDs.map { uid in
				var acc = PlayerAccumulator(id: uid, isSelf: uid == input.userID)
				if uid == input.userID && !input.selfName.isEmpty {
					acc.gameName = input.selfName
				}
				return (uid, acc)
			}
		)
		
		accumulateSelfAndSharedMatches(filteredSelf: filteredSelf, selfID: input.userID, into: &accumulators)
		accumulateExtraTeammates(rosterIDs: rosterIDs, input: input, into: &accumulators)
		return rosterIDs.compactMap { finalizeProfile(for: $0, accumulators: accumulators, input: input) }
	}
	
	private static func accumulateSelfAndSharedMatches(
		filteredSelf: [CachedGroupMatchSummary],
		selfID: User.ID,
		into accumulators: inout [User.ID: PlayerAccumulator]
	) {
		for match in filteredSelf {
			if var selfAcc = accumulators[selfID] {
				let sample = MatchStatSample(
					mapID: match.mapID, won: match.won, tied: match.tied,
					kills: match.userKills, deaths: match.userDeaths,
					score: match.userScore, rounds: match.userRoundsPlayed
				)
				selfAcc.record(matchID: match.matchID, agentID: match.userAgentID, sample: sample)
				accumulators[selfID] = selfAcc
			}
			for participant in match.participants where participant.sameTeam {
				guard var mateAcc = accumulators[participant.id] else { continue }
				mateAcc.updateIdentity(from: participant, gameStart: match.gameStart)
				let sample = MatchStatSample(
					mapID: match.mapID, won: match.won, tied: match.tied,
					kills: participant.kills, deaths: participant.deaths,
					score: participant.score, rounds: participant.roundsPlayed
				)
				mateAcc.record(matchID: match.matchID, agentID: participant.agentID, sample: sample)
				accumulators[participant.id] = mateAcc
			}
		}
	}
	
	private static func accumulateExtraTeammates(
		rosterIDs: [User.ID],
		input: Input,
		into accumulators: inout [User.ID: PlayerAccumulator]
	) {
		for mateID in rosterIDs.dropFirst() {
			guard let extraRaw = input.extraEntriesByTeammate[mateID],
				  !extraRaw.isEmpty,
				  var mateAcc = accumulators[mateID] else {
				continue
			}
			let filtered = filterEntries(extraRaw, actID: input.selectedActID, scope: input.queueScope)
			for match in filtered {
				let sample = MatchStatSample(
					mapID: match.mapID, won: match.won, tied: match.tied,
					kills: match.userKills, deaths: match.userDeaths,
					score: match.userScore, rounds: match.userRoundsPlayed
				)
				mateAcc.record(matchID: match.matchID, agentID: match.userAgentID, sample: sample)
			}
			accumulators[mateID] = mateAcc
		}
	}
	
	private static func finalizeProfile(
		for uid: User.ID,
		accumulators: [User.ID: PlayerAccumulator],
		input: Input
	) -> SquadPlayerProfile? {
		guard let acc = accumulators[uid] else { return nil }
		let hint = input.friendHints[uid]
		let (name, tag) = GroupPerformanceCalculator.resolveNameAndTag(
			bucketName: acc.gameName,
			bucketTag: acc.tagLine,
			resolved: input.resolvedNames[uid],
			friendHint: hint
		)
		let displayName: String = {
			if uid == input.userID { return name.isEmpty ? String(localized: "You") : name }
			return name.isEmpty ? String(localized: "Player") : (tag.isEmpty ? name : "\(name) #\(tag)")
		}()
		
		let pool = acc.agents.map { agentID, raw -> PlayerAgentPoolEntry in
			let breakdown = raw.byMap.mapValues { AgentMapRecord(matches: $0.matches, wins: $0.wins) }
			return PlayerAgentPoolEntry(
				agentID: agentID,
				role: ValorantRoleKind.from(agentID: agentID, assets: input.assets),
				matches: raw.matches,
				wins: raw.wins,
				kills: raw.kills,
				deaths: raw.deaths,
				totalScore: raw.score,
				totalRounds: raw.rounds,
				mapBreakdown: breakdown
			)
		}
		.sorted { lhs, rhs in
			if lhs.matches != rhs.matches { return lhs.matches > rhs.matches }
			return lhs.winRate > rhs.winRate
		}
		
		var mapStats: [MapID: GroupMapStat] = [:]
		for (mapID, rawMap) in acc.maps {
			mapStats[mapID] = rawMap.build(mapID: mapID)
		}
		
		return SquadPlayerProfile(
			id: uid,
			displayName: displayName,
			cardID: acc.cardID ?? hint?.cardID,
			competitiveTier: acc.competitiveTier ?? hint?.competitiveTier,
			isSelf: acc.isSelf,
			totalMatches: acc.seenMatchIDs.count,
			agentPool: pool,
			mapStats: mapStats
		)
	}
	
	private static func computeSharedMapStats(
		filteredSelf: [CachedGroupMatchSummary],
		selectedTeammates: Set<User.ID>
	) -> [MapID: (matches: Int, wins: Int)] {
		guard !selectedTeammates.isEmpty else { return [:] }
		var byMap: [MapID: (matches: Int, wins: Int)] = [:]
		for match in filteredSelf {
			let teamMates = Set(match.participants.filter(\.sameTeam).map(\.id))
			guard selectedTeammates.isSubset(of: teamMates) else { continue }
			var cur = byMap[match.mapID] ?? (0, 0)
			cur.matches += 1
			if match.won { cur.wins += 1 }
			byMap[match.mapID] = cur
		}
		return byMap
	}
}

private enum CompAssignmentOptimizer {
	private typealias Candidate = TeamCompVetoCalculator.CandidateAgent
	
	static func buildRoleFallbackAgents(assets: AssetCollection?) -> [ValorantRoleKind: Agent.ID] {
		guard let assets else { return [:] }
		let preferred: [ValorantRoleKind: [Agent.ID]] = [
			.controller: [.omen, .brimstone, .viper, .astra],
			.initiator: [.sova, .skye, .breach, .kayO],
			.sentinel: [.killjoy, .cypher, .sage, .deadlock],
			.duelist: [.jett, .raze, .reyna, .phoenix],
		]
		var out: [ValorantRoleKind: Agent.ID] = [:]
		for role in ValorantRoleKind.allCases {
			if let match = preferred[role]?.first(where: { assets.agents[$0]?.isPlayableCharacter == true }) {
				out[role] = match
			} else if let any = assets.agents.values.first(where: {
				$0.isPlayableCharacter && $0.id != .abilityDraftAgent && ValorantRoleKind.from(role: $0.role) == role
			}) {
				out[role] = any.id
			}
		}
		return out
	}
	
	static func buildMapRecommendation(
		mapID: MapID,
		roster: [SquadPlayerProfile],
		sharedStat: (matches: Int, wins: Int)?,
		manualOverrides: [User.ID: Agent.ID],
		roleFallbacks: [ValorantRoleKind: Agent.ID],
		assets: AssetCollection?
	) -> MapCompRecommendation {
		let candidatesByPlayer = roster.map { profile in
			candidateAgents(
				for: profile,
				mapID: mapID,
				manualOverride: manualOverrides[profile.id],
				roleFallbacks: roleFallbacks,
				assets: assets
			)
		}
		
		let (bestSelection, rawScore) = optimizeAssignments(rosterCount: roster.count, candidatesByPlayer: candidatesByPlayer)
		let assignments = zip(roster, bestSelection).map { profile, cand in
			CompSlotAssignment(
				playerID: profile.id,
				playerName: profile.displayName,
				isSelf: profile.isSelf,
				agentID: cand.agentID,
				role: cand.role,
				comfortMatches: cand.comfortMatches,
				winRate: cand.winRate,
				isMapProven: cand.isMapProven,
				isManualOverride: cand.isManualOverride,
				score: cand.individualScore
			)
		}
		
		let compStatus = DraftCoachCalculator.analyzeTeamComp(agentIDs: assignments.map(\.agentID), assets: assets)
		let maxPossible = Double(max(1, roster.count)) * Double(42) + Double(92)
		let compScore = max(15, min(100, Int((rawScore * Double(100) / maxPossible).rounded())))
		
		let mapStats = roster.compactMap { $0.mapStats[mapID] }
		let totalIndMatches = mapStats.reduce(0) { $0 + $1.matches }
		let decidedInd = mapStats.reduce(0) { $0 + $1.wins + $1.losses }
		let winsInd = mapStats.reduce(0) { $0 + $1.wins }
		let indWR = decidedInd > 0 ? Double(winsInd) / Double(decidedInd) : nil
		
		let sharedMatches = sharedStat?.matches ?? 0
		let sharedWins = sharedStat?.wins ?? 0
		let sharedWR = sharedMatches > 0 ? Double(sharedWins) / Double(sharedMatches) : nil
		let combinedWR = (sharedMatches >= 2 ? sharedWR : nil) ?? indWR
		
		let bayesWR = (Double(winsInd) + Double(sharedWins * 2) + Double(2.5))
			/ (Double(decidedInd) + Double(sharedMatches * 2) + Double(5.0))
		let vetoScore = bayesWR * Double(70) + Double(compScore) * Double(0.30)
		let reason = buildVetoReason(
			sharedMatches: sharedMatches,
			sharedWins: sharedWins,
			individualWR: indWR,
			individualMatches: totalIndMatches,
			compStatus: compStatus
		)
		
		return MapCompRecommendation(
			mapID: mapID,
			assignments: assignments,
			compStatus: compStatus,
			compScore: compScore,
			combinedMapWinRate: combinedWR,
			sharedSquadMatches: sharedMatches,
			sharedSquadWins: sharedWins,
			individualMapMatches: totalIndMatches,
			vetoScore: vetoScore,
			vetoTier: .neutral,
			vetoReason: reason
		)
	}
	
	private static func candidateAgents(
		for profile: SquadPlayerProfile,
		mapID: MapID,
		manualOverride: Agent.ID?,
		roleFallbacks: [ValorantRoleKind: Agent.ID],
		assets: AssetCollection?
	) -> [Candidate] {
		if let manualOverride {
			let poolMatch = profile.agentPool.first(where: { $0.agentID == manualOverride })
			let mapRec = poolMatch?.mapBreakdown[mapID]
			return [Candidate(
				agentID: manualOverride,
				role: ValorantRoleKind.from(agentID: manualOverride, assets: assets),
				comfortMatches: poolMatch?.matches ?? 0,
				winRate: mapRec?.winRate ?? poolMatch?.winRate ?? Double(0.5),
				isMapProven: (mapRec?.matches ?? 0) >= 2,
				isManualOverride: true,
				individualScore: poolMatch != nil ? Double(28) : Double(14)
			)]
		}
		
		var result: [Candidate] = []
		var seen: Set<Agent.ID> = []
		let mapSorted = profile.agentPool.sorted { lhs, rhs in
			let lMap = lhs.mapBreakdown[mapID]?.matches ?? 0
			let rMap = rhs.mapBreakdown[mapID]?.matches ?? 0
			if (lMap > 0) != (rMap > 0) { return lMap > 0 }
			if lMap != rMap { return lMap > rMap }
			return lhs.matches > rhs.matches
		}
		
		for entry in mapSorted.prefix(4) where seen.insert(entry.agentID).inserted {
			let mapRec = entry.mapBreakdown[mapID]
			let mapMatches = mapRec?.matches ?? 0
			let bayesAll = (Double(entry.wins) + Double(1.5)) / (Double(entry.matches) + Double(3.0))
			let bayesMap = mapRec.map { (Double($0.wins) + Double(1.2)) / (Double($0.matches) + Double(2.4)) } ?? bayesAll
			let volume = min(Double(1), log1p(Double(entry.matches)) / log1p(Double(12)))
			let mapProven = mapMatches >= 2
			let score = bayesAll * Double(16) + bayesMap * Double(10) + volume * Double(12) + (mapProven ? Double(5) : Double(0))
			result.append(Candidate(
				agentID: entry.agentID,
				role: entry.role,
				comfortMatches: entry.matches,
				winRate: mapRec?.winRate ?? entry.winRate,
				isMapProven: mapProven,
				isManualOverride: false,
				individualScore: score
			))
		}
		
		for role in ValorantRoleKind.allCases where result.count < 5 {
			guard let fallbackID = roleFallbacks[role], seen.insert(fallbackID).inserted else { continue }
			result.append(Candidate(
				agentID: fallbackID,
				role: role,
				comfortMatches: 0,
				winRate: Double(0.5),
				isMapProven: false,
				isManualOverride: false,
				individualScore: Double(6)
			))
		}
		return result
	}
	
	private static func optimizeAssignments(
		rosterCount: Int,
		candidatesByPlayer: [[Candidate]]
	) -> ([Candidate], Double) {
		guard rosterCount > 0 else { return ([], Double(0)) }
		var bestChoices: [Candidate] = candidatesByPlayer.compactMap(\.first)
		var bestScore = Double(-10_000)
		var currentChoices: [Candidate] = []
		var usedAgents: Set<Agent.ID> = []
		
		func search(index: Int, runningSum: Double) {
			if index == rosterCount {
				let total = runningSum + roleSynergyScore(for: currentChoices)
				if total > bestScore {
					bestScore = total
					bestChoices = currentChoices
				}
				return
			}
			let options = candidatesByPlayer[index]
			let nonColliding = options.filter { !usedAgents.contains($0.agentID) }
			let iterable = nonColliding.isEmpty ? options : nonColliding
			for candidate in iterable {
				let inserted = usedAgents.insert(candidate.agentID).inserted
				currentChoices.append(candidate)
				search(index: index + 1, runningSum: runningSum + candidate.individualScore)
				currentChoices.removeLast()
				if inserted {
					usedAgents.remove(candidate.agentID)
				}
			}
		}
		
		search(index: 0, runningSum: Double(0))
		return (bestChoices, bestScore)
	}
	
	private static func roleSynergyScore(for choices: [Candidate]) -> Double {
		var counts: [ValorantRoleKind: Int] = [:]
		for choice in choices {
			if let role = choice.role { counts[role, default: 0] += 1 }
		}
		var score = Double(0)
		if counts[.controller, default: 0] > 0 { score += Double(28) }
		if counts[.initiator, default: 0] > 0 { score += Double(24) }
		if counts[.sentinel, default: 0] > 0 { score += Double(18) }
		if counts[.duelist, default: 0] > 0 { score += Double(18) }
		
		let missingCore = counts[.controller, default: 0] == 0 || counts[.initiator, default: 0] == 0
		for count in counts.values {
			if count >= 3 {
				score -= Double(26)
			} else if count == 2 && missingCore {
				score -= Double(12)
			}
		}
		return score
	}
	
	private static func buildVetoReason(
		sharedMatches: Int,
		sharedWins: Int,
		individualWR: Double?,
		individualMatches: Int,
		compStatus: TeamCompStatus
	) -> String {
		if sharedMatches >= 2 {
			let pct = Int((Double(sharedWins) * Double(100) / Double(sharedMatches)).rounded())
			return String(localized: "\(sharedWins)W–\(sharedMatches - sharedWins)L together (\(pct)%) · \(compStatus.readinessLabel)")
		}
		if let individualWR, individualMatches >= 3 {
			let pct = Int((individualWR * Double(100)).rounded())
			return String(localized: "\(pct)% squad WR (\(individualMatches)G) · \(compStatus.readinessLabel)")
		}
		return compStatus.readinessLabel
	}
}
