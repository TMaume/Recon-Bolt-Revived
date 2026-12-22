import ReconBoltWidgetCore
import Foundation
import ValorantAPI

enum UnifiedQueueFilter: String, CaseIterable, Identifiable, Hashable, Sendable {
	case all
	case competitive
	case unrated
	case swiftplay
	
	var id: String { rawValue }
	
	var title: String {
		switch self {
		case .all: return String(localized: "All")
		case .competitive: return String(localized: "Competitive")
		case .unrated: return String(localized: "Unrated")
		case .swiftplay: return String(localized: "Swiftplay")
		}
	}
	
	func accepts(queueID: QueueID?, modeID: GameMode.ID) -> Bool {
		switch self {
		case .all:
			if let queueID {
				return queueID == .competitive || queueID == .unrated || queueID == .swiftplay
			}
			return modeID == .standard || modeID == .swiftplay
		case .competitive:
			return queueID == .competitive || queueID == .premier
		case .unrated:
			return queueID == .unrated
		case .swiftplay:
			return queueID == .swiftplay
		}
	}
	
	func acceptsUpdateWithoutDetails(_ update: CompetitiveUpdate) -> Bool {
		switch self {
		case .all: return true
		case .competitive: return update.isRanked
		case .unrated, .swiftplay: return false
		}
	}
}

struct AccountCareerSnapshot: Identifiable {
	var id: User.ID
	var user: User?
	var identity: Player.Identity?
	var summary: CareerSummary?
	var matchList: MatchList?
	var isActive: Bool
	var displayName: String
	var shortName: String
}

struct AccountBreakdownRow: Identifiable, Hashable {
	var id: User.ID
	var displayName: String
	var shortName: String
	var isActive: Bool
	var currentTier: Int?
	var currentRR: Int?
	var peakTier: Int?
	var matches: Int
	var wins: Int
	var losses: Int
	var winRate: Double
	var kd: Double
	var playtime: TimeInterval
	var netRR: Int
}

struct UnifiedAgentStat: Identifiable, Hashable {
	var id: Agent.ID { agentID }
	var agentID: Agent.ID
	var matches: Int
	var wins: Int
	var losses: Int
	var kills: Int
	var deaths: Int
	var totalScore: Int
	var totalRounds: Int
	var accountCount: Int
	
	var winRate: Double {
		let decided = wins + losses
		return decided > 0 ? Double(wins) / Double(decided) : Double(0)
	}
	
	var kd: Double {
		deaths > 0 ? Double(kills) / Double(deaths) : Double(kills)
	}
	
	var avgACS: Int {
		totalRounds > 0 ? Int((Double(totalScore) / Double(totalRounds)).rounded()) : 0
	}
}

struct UnifiedMapStat: Identifiable, Hashable {
	var id: MapID { mapID }
	var mapID: MapID
	var matches: Int
	var wins: Int
	var losses: Int
	var draws: Int
	var kills: Int
	var deaths: Int
	var totalScore: Int
	var totalRounds: Int
	
	var winRate: Double {
		let decided = wins + losses
		return decided > 0 ? Double(wins) / Double(decided) : Double(0)
	}
	
	var kd: Double {
		deaths > 0 ? Double(kills) / Double(deaths) : Double(kills)
	}
	
	var avgACS: Int {
		totalRounds > 0 ? Int((Double(totalScore) / Double(totalRounds)).rounded()) : 0
	}
}

struct UnifiedMatchItem: Identifiable {
	var id: String { "\(accountID.description):\(update.id.description)" }
	var accountID: User.ID
	var accountShortName: String
	var colorIndex: Int
	var update: CompetitiveUpdate
	var details: MatchDetails?
}

struct UnifiedCareerReport {
	var totalMatches: Int
	var cachedDetailedMatches: Int
	var wins: Int
	var losses: Int
	var draws: Int
	var totalPlaytime: TimeInterval
	var totalKills: Int
	var totalDeaths: Int
	var totalAssists: Int
	var totalScore: Int
	var totalDamage: Int
	var totalRounds: Int
	var headshots: Int
	var totalHits: Int
	var netRR: Int
	var highestCurrentTier: Int?
	var highestPeakTier: Int?
	var breakdown: [AccountBreakdownRow]
	var topAgents: [UnifiedAgentStat]
	var topMaps: [UnifiedMapStat]
	var recentMatches: [UnifiedMatchItem]
	
	var winRate: Double {
		let decided = wins + losses
		return decided > 0 ? Double(wins) * Double(100) / Double(decided) : Double(0)
	}
	
	var kdRatio: Double {
		totalDeaths > 0 ? Double(totalKills) / Double(totalDeaths) : Double(totalKills)
	}
	
	var avgACS: Int {
		totalRounds > 0 ? Int((Double(totalScore) / Double(totalRounds)).rounded()) : 0
	}
	
	var avgADR: Int {
		totalRounds > 0 ? Int((Double(totalDamage) / Double(totalRounds)).rounded()) : 0
	}
	
	var hsPercent: Double {
		totalHits > 0 ? Double(headshots) * Double(100) / Double(totalHits) : Double(0)
	}
}

@MainActor
final class UnifiedCareerSessionCache {
	static let shared = UnifiedCareerSessionCache()
	
	private struct Entry {
		var accountIDs: [User.ID]
		var snapshots: [AccountCareerSnapshot]
		var detailsByID: [Match.ID: MatchDetails]
		var loadedAt: Date
	}
	
	private var entry: Entry?
	
	func cachedIfFresh(accountIDs: [User.ID], maxAge: TimeInterval = Double(90)) -> (
		snapshots: [AccountCareerSnapshot],
		detailsByID: [Match.ID: MatchDetails]
	)? {
		guard let entry,
			  entry.accountIDs == accountIDs,
			  Date.now.timeIntervalSince(entry.loadedAt) <= maxAge else {
			return nil
		}
		return (entry.snapshots, entry.detailsByID)
	}
	
	func store(
		accountIDs: [User.ID],
		snapshots: [AccountCareerSnapshot],
		detailsByID: [Match.ID: MatchDetails]
	) {
		entry = Entry(
			accountIDs: accountIDs,
			snapshots: snapshots,
			detailsByID: detailsByID,
			loadedAt: .now
		)
	}
}

enum UnifiedCareerAggregator {
	private struct AgentAccum {
		var matches = 0
		var wins = 0
		var losses = 0
		var kills = 0
		var deaths = 0
		var score = 0
		var rounds = 0
		var accounts: Set<User.ID> = []
	}
	
	private struct MapAccum {
		var matches = 0
		var wins = 0
		var losses = 0
		var draws = 0
		var kills = 0
		var deaths = 0
		var score = 0
		var rounds = 0
	}
	
	private struct TotalsAccum {
		var matches = 0
		var detailedMatches = 0
		var wins = 0
		var losses = 0
		var draws = 0
		var playtime: TimeInterval = 0
		var kills = 0
		var deaths = 0
		var assists = 0
		var score = 0
		var damage = 0
		var rounds = 0
		var headshots = 0
		var hits = 0
		var netRR = 0
	}
	
	struct BuildInput {
		var snapshots: [AccountCareerSnapshot]
		var detailsByID: [Match.ID: MatchDetails]
		var selectedAccountIDs: Set<User.ID>
		var queueFilter: UnifiedQueueFilter
		var currentActID: Act.ID?
		var seasons: SeasonCollection.Accessor?
	}
	
	private struct AggregationContext {
		var totals = TotalsAccum()
		var agentMap: [Agent.ID: AgentAccum] = [:]
		var mapAccum: [MapID: MapAccum] = [:]
		var breakdown: [AccountBreakdownRow] = []
		var recentMatches: [UnifiedMatchItem] = []
		var seenAccountMatchKeys: Set<String> = []
		var highestCurrentTier: Int?
		var highestPeakTier: Int?
	}
	
	static func loadSnapshots(
		accountIDs: [User.ID],
		activeID: User.ID?
	) async -> (snapshots: [AccountCareerSnapshot], detailsByID: [Match.ID: MatchDetails]) {
		let provider = LocalDataProvider.shared
		var snapshots: [AccountCareerSnapshot] = []
		snapshots.reserveCapacity(accountIDs.count)
		var uniqueMatchIDs: Set<Match.ID> = []
		
		for accountID in accountIDs {
			async let userObj = provider.userManager.cachedObject(for: accountID)
			async let identityObj = provider.playerIdentityManager.cachedObject(for: accountID)
			async let summaryObj = provider.careerSummaryManager.cachedObject(for: accountID)
			async let matchListObj = provider.matchListManager.cachedObject(for: accountID)
			
			let user = await userObj
			let identity = await identityObj
			let summary = await summaryObj
			let matchList = await matchListObj
			
			let shortName: String = {
				if let user, !user.gameName.isEmpty { return user.gameName }
				return String(accountID.description.prefix(8))
			}()
			let displayName: String = {
				if let user, !user.gameName.isEmpty {
					return user.tagLine.isEmpty ? user.gameName : "\(user.gameName)#\(user.tagLine)"
				}
				return shortName
			}()
			
			if let matches = matchList?.matches {
				for update in matches.prefix(120) {
					uniqueMatchIDs.insert(update.id)
				}
			}
			
			snapshots.append(AccountCareerSnapshot(
				id: accountID,
				user: user,
				identity: identity,
				summary: summary,
				matchList: matchList,
				isActive: accountID == activeID,
				displayName: displayName,
				shortName: shortName
			))
		}
		
		let loadedDetails = await provider.matchDetailsManager.loadFromDiskOnly(for: uniqueMatchIDs)
		let detailsByID = Dictionary(loadedDetails.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
		return (snapshots, detailsByID)
	}
	
	static func buildReport(input: BuildInput) -> UnifiedCareerReport {
		var context = AggregationContext()
		for (accountIdx, snapshot) in input.snapshots.enumerated() where input.selectedAccountIDs.contains(snapshot.id) {
			processSnapshot(
				snapshot,
				accountIdx: accountIdx,
				input: input,
				into: &context
			)
		}
		
		let topAgents = finalizeAgents(context.agentMap)
		let topMaps = finalizeMaps(context.mapAccum)
		context.recentMatches.sort { $0.update.startTime > $1.update.startTime }
		
		return UnifiedCareerReport(
			totalMatches: context.totals.matches,
			cachedDetailedMatches: context.totals.detailedMatches,
			wins: context.totals.wins,
			losses: context.totals.losses,
			draws: context.totals.draws,
			totalPlaytime: context.totals.playtime,
			totalKills: context.totals.kills,
			totalDeaths: context.totals.deaths,
			totalAssists: context.totals.assists,
			totalScore: context.totals.score,
			totalDamage: context.totals.damage,
			totalRounds: context.totals.rounds,
			headshots: context.totals.headshots,
			totalHits: context.totals.hits,
			netRR: context.totals.netRR,
			highestCurrentTier: context.highestCurrentTier,
			highestPeakTier: context.highestPeakTier,
			breakdown: context.breakdown,
			topAgents: topAgents,
			topMaps: topMaps,
			recentMatches: context.recentMatches
		)
	}
	
	private static func processSnapshot(
		_ snapshot: AccountCareerSnapshot,
		accountIdx: Int,
		input: BuildInput,
		into context: inout AggregationContext
	) {
		let compInfo = snapshot.summary?.competitiveInfo
		let currentInfo = input.currentActID.flatMap { compInfo?.inSeason($0) }
			?? compInfo?.bySeason?.values.max(by: { $0.competitiveTier < $1.competitiveTier })
		let currentTier = currentInfo.flatMap { $0.competitiveTier >= 3 ? $0.competitiveTier : nil }
		let peakTier = snapshot.summary?.peakRank(seasons: input.seasons)?.rank
			?? compInfo?.bySeason?.values.compactMap { $0.peakRank()?.rank }.max()
		if let currentTier {
			context.highestCurrentTier = max(context.highestCurrentTier ?? currentTier, currentTier)
		}
		if let peakTier {
			context.highestPeakTier = max(context.highestPeakTier ?? peakTier, peakTier)
		}
		
		var acctTotals = TotalsAccum()
		for update in snapshot.matchList?.matches ?? [] {
			guard !update.isDodge else { continue }
			let key = "\(snapshot.id.description):\(update.id.description)"
			guard context.seenAccountMatchKeys.insert(key).inserted else { continue }
			
			let details = input.detailsByID[update.id]
			if let details {
				guard details.matchInfo.isCompleted,
					  input.queueFilter.accepts(queueID: details.matchInfo.queueID, modeID: details.matchInfo.modeID),
					  let player = details.players.firstElement(withID: snapshot.id) else {
					continue
				}
				recordMatch(
					details: details,
					player: player,
					update: update,
					accountID: snapshot.id,
					acctTotals: &acctTotals,
					context: &context
				)
			} else {
				guard input.queueFilter.acceptsUpdateWithoutDetails(update) else { continue }
				context.totals.matches += 1
				acctTotals.matches += 1
				if update.isRanked {
					context.totals.netRR += update.ratingEarned
					acctTotals.netRR += update.ratingEarned
				}
			}
			
			context.recentMatches.append(UnifiedMatchItem(
				accountID: snapshot.id,
				accountShortName: snapshot.shortName,
				colorIndex: accountIdx,
				update: update,
				details: details
			))
		}
		
		let acctDecided = acctTotals.wins + acctTotals.losses
		let acctWR = acctDecided > 0 ? Double(acctTotals.wins) * Double(100) / Double(acctDecided) : Double(0)
		let acctKD = acctTotals.deaths > 0 ? Double(acctTotals.kills) / Double(acctTotals.deaths) : Double(acctTotals.kills)
		context.breakdown.append(AccountBreakdownRow(
			id: snapshot.id,
			displayName: snapshot.displayName,
			shortName: snapshot.shortName,
			isActive: snapshot.isActive,
			currentTier: currentTier,
			currentRR: currentInfo?.adjustedRankedRating,
			peakTier: peakTier,
			matches: acctTotals.matches,
			wins: acctTotals.wins,
			losses: acctTotals.losses,
			winRate: acctWR,
			kd: acctKD,
			playtime: acctTotals.playtime,
			netRR: acctTotals.netRR
		))
	}
	
	private static func finalizeAgents(_ agentMap: [Agent.ID: AgentAccum]) -> [UnifiedAgentStat] {
		agentMap.map { agentID, acc in
			UnifiedAgentStat(
				agentID: agentID,
				matches: acc.matches,
				wins: acc.wins,
				losses: acc.losses,
				kills: acc.kills,
				deaths: acc.deaths,
				totalScore: acc.score,
				totalRounds: acc.rounds,
				accountCount: acc.accounts.count
			)
		}
		.sorted { lhs, rhs in
			if lhs.matches != rhs.matches { return lhs.matches > rhs.matches }
			return lhs.winRate > rhs.winRate
		}
	}
	
	private static func finalizeMaps(_ mapAccum: [MapID: MapAccum]) -> [UnifiedMapStat] {
		mapAccum.map { mapID, acc in
			UnifiedMapStat(
				mapID: mapID,
				matches: acc.matches,
				wins: acc.wins,
				losses: acc.losses,
				draws: acc.draws,
				kills: acc.kills,
				deaths: acc.deaths,
				totalScore: acc.score,
				totalRounds: acc.rounds
			)
		}
		.sorted { lhs, rhs in
			if lhs.matches != rhs.matches { return lhs.matches > rhs.matches }
			return lhs.winRate > rhs.winRate
		}
	}
	
	private static func recordMatch(
		details: MatchDetails,
		player: Player,
		update: CompetitiveUpdate,
		accountID: User.ID,
		acctTotals: inout TotalsAccum,
		context: inout AggregationContext
	) {
		let winner = details.teams.first(where: \.won)
		let won = winner?.id == player.teamID
		let tied = winner == nil
		let stats = player.stats
		let kills = stats?.kills ?? 0
		let deaths = stats?.deaths ?? 0
		let assists = stats?.assists ?? 0
		let score = stats?.score ?? 0
		let rounds = max(1, stats?.roundsPlayed ?? details.roundResults.count)
		
		var matchDmg = 0
		var matchHS = 0
		var matchHits = 0
		for round in details.roundResults {
			guard let ps = round.stats(for: accountID) else { continue }
			for dmg in ps.damageDealt {
				matchDmg += dmg.damage
				matchHS += dmg.headshots
				matchHits += dmg.headshots + dmg.bodyshots + dmg.legshots
			}
		}
		
		func bump(_ target: inout TotalsAccum) {
			target.matches += 1
			target.detailedMatches += 1
			if tied { target.draws += 1 } else if won { target.wins += 1 } else { target.losses += 1 }
			target.playtime += details.matchInfo.gameLength
			target.kills += kills
			target.deaths += deaths
			target.assists += assists
			target.score += score
			target.damage += matchDmg
			target.rounds += rounds
			target.headshots += matchHS
			target.hits += matchHits
			if update.isRanked { target.netRR += update.ratingEarned }
		}
		bump(&context.totals)
		bump(&acctTotals)
		
		if let agentID = player.agentID, agentID != .abilityDraftAgent {
			var acc = context.agentMap[agentID] ?? AgentAccum()
			acc.matches += 1
			if !tied { if won { acc.wins += 1 } else { acc.losses += 1 } }
			acc.kills += kills
			acc.deaths += deaths
			acc.score += score
			acc.rounds += rounds
			acc.accounts.insert(accountID)
			context.agentMap[agentID] = acc
		}
		
		var mapEntry = context.mapAccum[details.matchInfo.mapID] ?? MapAccum()
		mapEntry.matches += 1
		if tied { mapEntry.draws += 1 } else if won { mapEntry.wins += 1 } else { mapEntry.losses += 1 }
		mapEntry.kills += kills
		mapEntry.deaths += deaths
		mapEntry.score += score
		mapEntry.rounds += rounds
		context.mapAccum[details.matchInfo.mapID] = mapEntry
	}
}
