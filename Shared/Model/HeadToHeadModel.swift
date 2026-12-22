import ReconBoltWidgetCore
import Foundation
import SwiftUI
import ValorantAPI

enum HeadToHeadQueueScope: String, CaseIterable, Identifiable, Sendable {
	case all
	case competitive

	var id: String { rawValue }

	var label: String {
		switch self {
		case .all: return String(localized: "All Modes")
		case .competitive: return String(localized: "Competitive")
		}
	}
}

struct HeadToHeadSplitRecord: Equatable, Sendable {
	var matches: Int = 0
	var wins: Int = 0
	var losses: Int = 0
	var draws: Int = 0
	var kills: Int = 0
	var deaths: Int = 0
	var score: Int = 0
	var rounds: Int = 0

	var winRate: Double? {
		let decided = wins + losses
		return decided > 0 ? Double(wins) * Double(100) / Double(decided) : nil
	}

	var kd: Double? {
		guard kills > 0 || deaths > 0 else { return nil }
		return deaths > 0 ? Double(kills) / Double(deaths) : Double(kills)
	}

	var acs: Int? {
		rounds > 0 ? score / rounds : nil
	}
}

struct HeadToHeadPlayerStats: Equatable {
	var userID: User.ID
	var matchesAnalyzed: Int = 0
	var wins: Int = 0
	var losses: Int = 0
	var draws: Int = 0
	var kills: Int = 0
	var deaths: Int = 0
	var assists: Int = 0
	var score: Int = 0
	var rounds: Int = 0
	var headshots: Int = 0
	var totalHits: Int = 0
	var mapStats: [MapID: HeadToHeadSplitRecord] = [:]
	var agentStats: [Agent.ID: HeadToHeadSplitRecord] = [:]

	var winRate: Double? {
		let decided = wins + losses
		return decided > 0 ? Double(wins) * Double(100) / Double(decided) : nil
	}

	var kd: Double? {
		guard kills > 0 || deaths > 0 else { return nil }
		return deaths > 0 ? Double(kills) / Double(deaths) : Double(kills)
	}

	var hsPercent: Double? {
		totalHits > 0 ? Double(headshots) * Double(100) / Double(totalHits) : nil
	}

	var acs: Int? {
		rounds > 0 ? score / rounds : nil
	}
}

struct HeadToHeadCommonMap: Identifiable, Equatable {
	var id: MapID { mapID }
	var mapID: MapID
	var me: HeadToHeadSplitRecord
	var opponent: HeadToHeadSplitRecord
	var combinedMatches: Int { me.matches + opponent.matches }
}

struct HeadToHeadCommonAgent: Identifiable, Equatable {
	var id: Agent.ID { agentID }
	var agentID: Agent.ID
	var me: HeadToHeadSplitRecord
	var opponent: HeadToHeadSplitRecord
	var combinedMatches: Int { me.matches + opponent.matches }
}

struct HeadToHeadComparison: Equatable {
	var me: HeadToHeadPlayerStats
	var opponent: HeadToHeadPlayerStats
	var commonMaps: [HeadToHeadCommonMap]
	var commonAgents: [HeadToHeadCommonAgent]
}

enum HeadToHeadBuilder {
	static func build(
		myUserID: User.ID,
		myDetails: [MatchDetails],
		opponentUserID: User.ID,
		opponentDetails: [MatchDetails],
		scope: HeadToHeadQueueScope
	) -> HeadToHeadComparison {
		let me = computeStats(userID: myUserID, details: myDetails, scope: scope)
		let opponent = computeStats(userID: opponentUserID, details: opponentDetails, scope: scope)

		let sharedMapIDs = Set(me.mapStats.keys).intersection(opponent.mapStats.keys)
		let commonMaps: [HeadToHeadCommonMap] = sharedMapIDs.compactMap { mapID in
			guard let myRec = me.mapStats[mapID], let oppRec = opponent.mapStats[mapID] else { return nil }
			return HeadToHeadCommonMap(mapID: mapID, me: myRec, opponent: oppRec)
		}
		.sorted {
			if $0.combinedMatches != $1.combinedMatches {
				return $0.combinedMatches > $1.combinedMatches
			}
			return $0.mapID.rawValue < $1.mapID.rawValue
		}

		let sharedAgentIDs = Set(me.agentStats.keys).intersection(opponent.agentStats.keys)
		let commonAgents: [HeadToHeadCommonAgent] = sharedAgentIDs.compactMap { agentID in
			guard let myRec = me.agentStats[agentID], let oppRec = opponent.agentStats[agentID] else { return nil }
			return HeadToHeadCommonAgent(agentID: agentID, me: myRec, opponent: oppRec)
		}
		.sorted { lhs, rhs in
			if lhs.combinedMatches != rhs.combinedMatches {
				return lhs.combinedMatches > rhs.combinedMatches
			}
			return lhs.agentID.description < rhs.agentID.description
		}

		return HeadToHeadComparison(
			me: me,
			opponent: opponent,
			commonMaps: commonMaps,
			commonAgents: commonAgents
		)
	}

	private static func computeStats(
		userID: User.ID,
		details: [MatchDetails],
		scope: HeadToHeadQueueScope
	) -> HeadToHeadPlayerStats {
		var result = HeadToHeadPlayerStats(userID: userID)

		for match in details {
			if scope == .competitive {
				guard match.matchInfo.queueID == .competitive else { continue }
			} else if match.matchInfo.queueID == .deathmatch || match.matchInfo.queueID == .escalation {
				continue
			}

			guard let player = match.players.first(where: { $0.id == userID }) else { continue }
			let stats = player.stats
			let kills = stats?.kills ?? 0
			let deaths = stats?.deaths ?? 0
			let assists = stats?.assists ?? 0
			let score = stats?.score ?? 0
			let rounds = max(1, stats?.roundsPlayed ?? match.roundResults.count)

			let outcome: MatchOutcome
			if let winner = match.teams.first(where: \.won) {
				outcome = winner.id == player.teamID ? .win : .loss
			} else {
				outcome = .draw
			}

			result.matchesAnalyzed += 1
			result.kills += kills
			result.deaths += deaths
			result.assists += assists
			result.score += score
			result.rounds += rounds

			switch outcome {
			case .win: result.wins += 1
			case .loss: result.losses += 1
			case .draw: result.draws += 1
			}

			for round in match.roundResults {
				guard let ps = round.stats(for: userID) else { continue }
				for dmg in ps.damageDealt {
					result.headshots += dmg.headshots
					result.totalHits += dmg.headshots + dmg.bodyshots + dmg.legshots
				}
			}

			let mapID = match.matchInfo.mapID
			var mapRec = result.mapStats[mapID] ?? HeadToHeadSplitRecord()
			mapRec.matches += 1
			mapRec.kills += kills
			mapRec.deaths += deaths
			mapRec.score += score
			mapRec.rounds += rounds
			switch outcome {
			case .win: mapRec.wins += 1
			case .loss: mapRec.losses += 1
			case .draw: mapRec.draws += 1
			}
			result.mapStats[mapID] = mapRec

			if let agentID = player.agentID {
				var agentRec = result.agentStats[agentID] ?? HeadToHeadSplitRecord()
				agentRec.matches += 1
				agentRec.kills += kills
				agentRec.deaths += deaths
				agentRec.score += score
				agentRec.rounds += rounds
				switch outcome {
				case .win: agentRec.wins += 1
				case .loss: agentRec.losses += 1
				case .draw: agentRec.draws += 1
				}
				result.agentStats[agentID] = agentRec
			}
		}

		return result
	}

	private enum MatchOutcome {
		case win, loss, draw
	}
}
