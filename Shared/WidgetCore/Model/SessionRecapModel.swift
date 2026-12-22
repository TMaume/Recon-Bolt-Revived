import Foundation
import ValorantAPI

public struct SessionMatchItem: Identifiable {
	public var id: Match.ID { details.id }
	public var details: MatchDetails
	public var update: CompetitiveUpdate?
}

public struct SessionHighlight: Identifiable, Hashable {
	public var id: String { label }
	public var label: String
	public var count: Int
	public var priority: Int
	
	public var pillText: String {
		count > 1 ? String(localized: "\(label) ×\(count)") : label
	}
}

public struct PlaySession: Identifiable {
	public var id: Date { startTime }
	public var startTime: Date
	public var endTime: Date
	public var items: [SessionMatchItem]
	public var wins: Int
	public var losses: Int
	public var draws: Int
	public var netRRDelta: Int
	public var totalKills: Int
	public var totalDeaths: Int
	public var totalAssists: Int
	public var totalScore: Int
	public var totalDamage: Int
	public var totalRounds: Int
	public var headshots: Int
	public var totalHits: Int
	public var topAgentID: Agent.ID?
	public var topAgentMatches: Int
	public var topAgentWins: Int
	public var topMapID: MapID?
	public var topMapMatches: Int
	public var topMapWins: Int
	public var primaryQueueID: QueueID?
	public var isMixedQueues: Bool
	public var hasRankedMatches: Bool
	public var highlights: [SessionHighlight]
	
	public var averageACS: Int {
		totalRounds > 0 ? totalScore / totalRounds : 0
	}
	
	public var averageADR: Int {
		totalRounds > 0 ? totalDamage / totalRounds : 0
	}
	
	public var winRate: Double {
		let decided = wins + losses
		return decided > 0 ? Double(wins) * Double(100) / Double(decided) : Double(0)
	}
	
	public var kdRatio: Double {
		totalDeaths > 0 ? Double(totalKills) / Double(totalDeaths) : Double(totalKills)
	}
	
	public var headshotPercentage: Double {
		totalHits > 0 ? Double(headshots) * Double(100) / Double(totalHits) : Double(0)
	}
}

public enum SessionRecapBuilder {
	public static let standardBombQueues: Set<QueueID> = [.competitive, .unrated, .swiftplay]

	public static func isStandardBombMatch(_ details: MatchDetails) -> Bool {
		if let queue = details.matchInfo.queueID {
			return standardBombQueues.contains(queue)
		}
		return details.matchInfo.modeID == .standard || details.matchInfo.modeID == .swiftplay
	}

	public struct LatestSessionPreview: Equatable {
		public var startTime: Date
		public var matchCount: Int
		public var netRRDelta: Int
	}
	
	/// Lightweight preview for the MatchListView card without building full `MatchAnalytics`.
	public static func latestSessionPreview(
		matches: [CompetitiveUpdate],
		detailsByID: [Match.ID: MatchDetails],
		maxGap: TimeInterval = 3 * 3600
	) -> LatestSessionPreview? {
		let resolved: [SessionMatchItem] = matches.compactMap { update in
			guard let details = detailsByID[update.id], isStandardBombMatch(details) else { return nil }
			return SessionMatchItem(details: details, update: update)
		}
		.sorted { $0.details.matchInfo.gameStart > $1.details.matchInfo.gameStart }
		
		guard let first = resolved.first else { return nil }
		var previousStart = first.details.matchInfo.gameStart
		var oldestStart = previousStart
		var count = 1
		var netRR = first.update?.ratingEarned ?? 0
		
		for item in resolved.dropFirst() {
			let currentStart = item.details.matchInfo.gameStart
			if previousStart.timeIntervalSince(currentStart) > maxGap {
				break
			}
			count += 1
			netRR += item.update?.ratingEarned ?? 0
			previousStart = currentStart
			oldestStart = currentStart
		}
		
		return LatestSessionPreview(startTime: oldestStart, matchCount: count, netRRDelta: netRR)
	}
	
	/// Groups matches separated by <= 3 hours into coherent play sessions.
	public static func buildSessions(
		userID: User.ID,
		matches: [CompetitiveUpdate],
		detailsByID: [Match.ID: MatchDetails],
		maxGap: TimeInterval = 3 * 3600
	) -> [PlaySession] {
		buildSessions(userIDs: [userID], matches: matches, detailsByID: detailsByID, maxGap: maxGap)
	}

	/// Groups matches across one or more accounts separated by <= 3 hours into coherent play sessions.
	public static func buildSessions(
		userIDs: Set<User.ID>,
		matches: [CompetitiveUpdate],
		detailsByID: [Match.ID: MatchDetails],
		maxGap: TimeInterval = 3 * 3600
	) -> [PlaySession] {
		let resolved: [SessionMatchItem] = matches.compactMap { update in
			guard let details = detailsByID[update.id], isStandardBombMatch(details) else { return nil }
			return SessionMatchItem(details: details, update: update)
		}
		.sorted { $0.details.matchInfo.gameStart > $1.details.matchInfo.gameStart }
		
		guard !resolved.isEmpty else { return [] }
		
		var groups: [[SessionMatchItem]] = []
		var currentGroup: [SessionMatchItem] = []
		
		for item in resolved {
			if let previous = currentGroup.last {
				let gap = previous.details.matchInfo.gameStart.timeIntervalSince(item.details.matchInfo.gameStart)
				if gap > maxGap {
					groups.append(currentGroup)
					currentGroup = [item]
				} else {
					currentGroup.append(item)
				}
			} else {
				currentGroup = [item]
			}
		}
		if !currentGroup.isEmpty {
			groups.append(currentGroup)
		}
		
		return groups.map { group in
			var wins = 0
			var losses = 0
			var draws = 0
			var netRR = 0
			var hasRanked = false
			var kills = 0
			var deaths = 0
			var assists = 0
			var score = 0
			var damage = 0
			var rounds = 0
			var head = 0
			var hits = 0
			
			var agentCounts: [Agent.ID: Int] = [:]
			var agentWins: [Agent.ID: Int] = [:]
			var mapCounts: [MapID: Int] = [:]
			var mapWins: [MapID: Int] = [:]
			var queueCounts: [QueueID: Int] = [:]
			
			var aces = 0
			var quadras = 0
			var triples = 0
			var matchMVPs = 0
			var teamMVPs = 0
			let clutchesByEnemies: [Int: Int] = [:]
			
			for item in group {
				let match = item.details
				let player = match.players.first(where: { userIDs.contains($0.id) })
				let subjectID = player?.id
				let mapID = match.matchInfo.mapID
				mapCounts[mapID, default: 0] += 1
				
				if let q = match.matchInfo.queueID {
					queueCounts[q, default: 0] += 1
				}
				if match.matchInfo.isRanked == true || item.update?.isRanked == true {
					hasRanked = true
				}
				if let upd = item.update {
					netRR += upd.ratingEarned
				}
				
				var wonMatch = false
				if let player, let subjectID {
					if let winner = match.teams.first(where: \.won) {
						if winner.id == player.teamID {
							wins += 1
							wonMatch = true
							mapWins[mapID, default: 0] += 1
						} else {
							losses += 1
						}
					} else {
						draws += 1
					}
					
					if let agentID = player.agentID {
						agentCounts[agentID, default: 0] += 1
						if wonMatch {
							agentWins[agentID, default: 0] += 1
						}
					}
					
					if let s = player.stats {
						kills += s.kills
						deaths += s.deaths
						assists += s.assists
						score += s.score
						rounds += s.roundsPlayed
					}
					
					func acsValue(for p: Player) -> Double {
						guard let s = p.stats, s.roundsPlayed > 0 else { return 0 }
						return Double(s.score) / Double(s.roundsPlayed)
					}
					let activePlayers = match.players.filter { $0.teamID != .neutral }
					let matchMVPID = activePlayers.max(by: { acsValue(for: $0) < acsValue(for: $1) })?.id
					let teamMVPID = activePlayers
						.filter { $0.teamID == player.teamID }
						.max(by: { acsValue(for: $0) < acsValue(for: $1) })?.id
					if matchMVPID == subjectID {
						matchMVPs += 1
					} else if teamMVPID == subjectID {
						teamMVPs += 1
					}
				}
				
				if let subjectID {
					for round in match.roundResults {
						guard let ps = round.playerStats.first(where: { $0.subject == subjectID }) else { continue }
						for d in ps.damageDealt {
							damage += d.damage
							head += d.headshots
							hits += d.headshots + d.bodyshots + d.legshots
						}
						let roundKills = ps.kills.count
						if roundKills >= 5 { aces += 1 }
						else if roundKills == 4 { quadras += 1 }
						else if roundKills == 3 { triples += 1 }
					}
				}
			}
			
			let start = group.last!.details.matchInfo.gameStart
			let firstEnd = group.first!.details.matchInfo.gameStart.addingTimeInterval(group.first!.details.matchInfo.gameLength)
			
			let topAgent = agentCounts.max { lhs, rhs in
				if lhs.value != rhs.value { return lhs.value < rhs.value }
				return agentWins[lhs.key, default: 0] < agentWins[rhs.key, default: 0]
			}
			let topMap = mapCounts.max { lhs, rhs in
				if lhs.value != rhs.value { return lhs.value < rhs.value }
				return mapWins[lhs.key, default: 0] < mapWins[rhs.key, default: 0]
			}
			
			let distinctQueues = queueCounts.keys
			let primaryQueue = queueCounts.max(by: { $0.value < $1.value })?.key
			let isMixed = distinctQueues.count > 1
			
			var highlights: [SessionHighlight] = []
			if aces > 0 {
				highlights.append(SessionHighlight(label: String(localized: "ACE"), count: aces, priority: 100))
			}
			for (enemyCount, count) in clutchesByEnemies where count > 0 {
				highlights.append(SessionHighlight(
					label: String(localized: "1V\(enemyCount) CLUTCH"),
					count: count,
					priority: 90 + enemyCount
				))
			}
			if quadras > 0 {
				highlights.append(SessionHighlight(label: String(localized: "4K"), count: quadras, priority: 80))
			}
			if matchMVPs > 0 {
				highlights.append(SessionHighlight(label: String(localized: "MATCH MVP"), count: matchMVPs, priority: 70))
			}
			if triples > 0 {
				highlights.append(SessionHighlight(label: String(localized: "3K"), count: triples, priority: 60))
			}
			if teamMVPs > 0 {
				highlights.append(SessionHighlight(label: String(localized: "TEAM MVP"), count: teamMVPs, priority: 50))
			}
			highlights.sort { $0.priority > $1.priority }
			
			return PlaySession(
				startTime: start,
				endTime: firstEnd,
				items: group,
				wins: wins,
				losses: losses,
				draws: draws,
				netRRDelta: netRR,
				totalKills: kills,
				totalDeaths: deaths,
				totalAssists: assists,
				totalScore: score,
				totalDamage: damage,
				totalRounds: rounds,
				headshots: head,
				totalHits: hits,
				topAgentID: topAgent?.key,
				topAgentMatches: topAgent?.value ?? 0,
				topAgentWins: topAgent.map { agentWins[$0.key, default: 0] } ?? 0,
				topMapID: topMap?.key,
				topMapMatches: topMap?.value ?? 0,
				topMapWins: topMap.map { mapWins[$0.key, default: 0] } ?? 0,
				primaryQueueID: primaryQueue,
				isMixedQueues: isMixed,
				hasRankedMatches: hasRanked,
				highlights: Array(highlights.prefix(6))
			)
		}
	}
}
