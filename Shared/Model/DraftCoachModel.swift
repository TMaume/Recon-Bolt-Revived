import ReconBoltWidgetCore
import Foundation
import SwiftUI
import ValorantAPI

enum ValorantRoleKind: String, CaseIterable, Hashable, Identifiable, Sendable {
	case duelist
	case initiator
	case controller
	case sentinel
	
	var id: String { rawValue }
	
	var displayName: String {
		switch self {
		case .duelist: return String(localized: "Duelist")
		case .initiator: return String(localized: "Initiator")
		case .controller: return String(localized: "Controller")
		case .sentinel: return String(localized: "Sentinel")
		}
	}
	
	var shortName: String {
		switch self {
		case .duelist: return String(localized: "DUEL")
		case .initiator: return String(localized: "INIT")
		case .controller: return String(localized: "CTRL")
		case .sentinel: return String(localized: "SENT")
		}
	}
	
	var iconName: String {
		switch self {
		case .duelist: return "flame.fill"
		case .initiator: return "scope"
		case .controller: return "smoke.fill"
		case .sentinel: return "shield.fill"
		}
	}
	
	var accentColor: Color {
		switch self {
		case .duelist: return .valorantRed
		case .initiator: return .valorantBlue
		case .controller: return .purple
		case .sentinel: return .valorantPositive
		}
	}
	
	static func from(role: AgentInfo.Role?) -> ValorantRoleKind? {
		guard let role else { return nil }
		switch role.id.description.lowercased() {
		case "dbe8757e-9e92-4ed4-b39f-9dfc589691d4":
			return .duelist
		case "1b47567f-8f7b-444b-aae3-b0c634622d10":
			return .initiator
		case "4ee40330-ecdd-4f2f-98a8-eb1243428373":
			return .controller
		case "5fc02f99-4091-4486-9fc1-cd7a982f0572":
			return .sentinel
		default:
			break
		}
		
		let combined = "\(role.assetPath) \(role.displayName)".lowercased()
		if combined.contains("duelist") || combined.contains("duellist") {
			return .duelist
		}
		if combined.contains("initiator") || combined.contains("initiateur") {
			return .initiator
		}
		if combined.contains("controller") || combined.contains("contrôleur") || combined.contains("controleur") {
			return .controller
		}
		if combined.contains("sentinel") || combined.contains("sentinelle") {
			return .sentinel
		}
		return nil
	}
	
	static func from(agentID: Agent.ID, assets: AssetCollection?) -> ValorantRoleKind? {
		from(role: assets?.agents[agentID]?.role)
	}
}

struct LobbyPlayerTag: Identifiable, Hashable {
	enum Kind: Hashable {
		case oneTrick(agentName: String, sharePercent: Int)
		case hotStreak(wins: Int)
		case tiltRisk(losses: Int)
		case smurfSignal
		case carryThreat
		case sharpAim(hsPercent: Int)
	}
	
	var id: String
	var kind: Kind
	var title: String
	var icon: String
	var tint: Color
	var priority: Int
}

enum LobbyThreatLevel: Int, Comparable, Hashable {
	case low = 0
	case moderate = 1
	case high = 2
	
	static func < (lhs: Self, rhs: Self) -> Bool {
		lhs.rawValue < rhs.rawValue
	}
	
	var label: String {
		switch self {
		case .low: return String(localized: "Standard")
		case .moderate: return String(localized: "Strong")
		case .high: return String(localized: "High Threat")
		}
	}
	
	var tint: Color {
		switch self {
		case .low: return .secondary
		case .moderate: return .valorantGold
		case .high: return .valorantRed
		}
	}
}

struct LobbyScoutSummary: Equatable {
	var scoutedCount: Int
	var totalPlayers: Int
	var topThreatName: String?
	var topThreatACS: Int?
	var enemyStackLabels: [String]
	var tiltRiskCount: Int
	var smurfSignalCount: Int
}

enum LobbyScoutAnalyzer {
	static func leadingStreak(in recentResults: [Bool?]) -> (isWin: Bool, count: Int)? {
		guard let first = recentResults.first, let target = first else { return nil }
		var count = 0
		for result in recentResults {
			guard result == target else { break }
			count += 1
		}
		return count >= 2 ? (target, count) : nil
	}
	
	static func tags(
		for stats: LiveLobbyIntelligence.PlayerOverviewStats,
		accountLevel: Int?,
		assets: AssetCollection?
	) -> [LobbyPlayerTag] {
		var result: [LobbyPlayerTag] = []
		
		let isSmurfSignal = isLikelySmurf(stats: stats, accountLevel: accountLevel)
		if isSmurfSignal {
			result.append(LobbyPlayerTag(
				id: "smurf_signal",
				kind: .smurfSignal,
				title: String(localized: "Smurf Signal"),
				icon: "bolt.shield.fill",
				tint: .valorantRed,
				priority: 100
			))
		}
		
		if let streak = leadingStreak(in: stats.recentResults) {
			if streak.isWin && streak.count >= 3 {
				result.append(LobbyPlayerTag(
					id: "hot_streak",
					kind: .hotStreak(wins: streak.count),
					title: String(localized: "\(streak.count)W Streak"),
					icon: "flame.fill",
					tint: .valorantPositive,
					priority: 85
				))
			} else if !streak.isWin && streak.count >= 3 {
				result.append(LobbyPlayerTag(
					id: "tilt_risk",
					kind: .tiltRisk(losses: streak.count),
					title: String(localized: "Tilt Risk (\(streak.count)L)"),
					icon: "exclamationmark.triangle.fill",
					tint: .orange,
					priority: 82
				))
			}
		}
		
		if stats.matchesAnalyzed >= 3 && stats.avgACS >= Double(250) && stats.avgKD >= Double(1.25) {
			let avgACS = Int(stats.avgACS.rounded())
			result.append(LobbyPlayerTag(
				id: "carry_threat",
				kind: .carryThreat,
				title: String(localized: "\(avgACS) ACS Carry"),
				icon: "crown.fill",
				tint: .valorantGold,
				priority: 78
			))
		}
		
		if stats.matchesAnalyzed >= 4, let top = stats.topAgents.first {
			let share = Double(top.count) / Double(stats.matchesAnalyzed)
			if share >= Double(0.65) {
				let pct = Int((share * Double(100)).rounded())
				let name = assets?.agents[top.agentID]?.displayName ?? "OTP"
				result.append(LobbyPlayerTag(
					id: "one_trick",
					kind: .oneTrick(agentName: name, sharePercent: pct),
					title: String(localized: "\(name) OTP \(pct)%"),
					icon: "star.circle.fill",
					tint: .valorantBlue,
					priority: 72
				))
			}
		}
		
		if !isSmurfSignal && stats.matchesAnalyzed >= 3 && stats.avgHSPercent >= Double(30) {
			let hsInt = Int(stats.avgHSPercent.rounded())
			result.append(LobbyPlayerTag(
				id: "sharp_aim",
				kind: .sharpAim(hsPercent: hsInt),
				title: String(localized: "\(hsInt)% HS"),
				icon: "scope",
				tint: .purple,
				priority: 65
			))
		}
		
		return Array(result.sorted { $0.priority > $1.priority }.prefix(3))
	}
	
	static func threatLevel(
		for stats: LiveLobbyIntelligence.PlayerOverviewStats,
		accountLevel: Int?
	) -> LobbyThreatLevel {
		guard stats.matchesAnalyzed >= 3 else { return .low }
		if isLikelySmurf(stats: stats, accountLevel: accountLevel) {
			return .high
		}
		if (stats.avgACS >= Double(250) && stats.avgKD >= Double(1.25))
			|| (stats.winRate >= Double(68) && stats.avgKD >= Double(1.15)) {
			return .high
		}
		if stats.avgACS >= Double(210) || stats.avgKD >= Double(1.05) {
			return .moderate
		}
		return .low
	}
	
	private static func isLikelySmurf(
		stats: LiveLobbyIntelligence.PlayerOverviewStats,
		accountLevel: Int?
	) -> Bool {
		guard stats.matchesAnalyzed >= 3,
			  let level = accountLevel,
			  level > 0, level <= 40,
			  stats.avgKD >= Double(1.20),
			  stats.winRate >= Double(52) else {
			return false
		}
		if stats.avgKD >= Double(1.45) && stats.avgACS >= Double(250) {
			return true
		}
		if stats.avgKD >= Double(1.30) && stats.avgACS >= Double(235) && stats.winRate >= Double(60) {
			return true
		}
		return level <= 30
			&& stats.avgHSPercent >= Double(28)
			&& stats.avgKD >= Double(1.25)
			&& stats.avgACS >= Double(225)
	}
}

struct DraftAgentHistoryIndex: Equatable {
	struct Record: Equatable {
		var matches: Int = 0
		var wins: Int = 0
		var kills: Int = 0
		var deaths: Int = 0
		var totalScore: Int = 0
		var totalRounds: Int = 0
		
		var winRate: Double {
			matches > 0 ? Double(wins) / Double(matches) : Double(0)
		}
		
		var avgACS: Int {
			totalRounds > 0 ? Int((Double(totalScore) / Double(totalRounds)).rounded()) : 0
		}
	}
	
	var byAgent: [Agent.ID: Record]
	var byMapAndAgent: [MapID: [Agent.ID: Record]]
	var totalMatchesAnalyzed: Int
	
	static let empty = DraftAgentHistoryIndex(byAgent: [:], byMapAndAgent: [:], totalMatchesAnalyzed: 0)
	
	static func build(userID: User.ID, matches: [MatchDetails]) -> DraftAgentHistoryIndex {
		var byAgent: [Agent.ID: Record] = [:]
		var byMap: [MapID: [Agent.ID: Record]] = [:]
		var analyzed = 0
		
		for match in matches {
			guard match.matchInfo.isCompleted,
				  match.matchInfo.queueID != .deathmatch,
				  match.matchInfo.modeID != .deathmatch,
				  match.matchInfo.modeID != .practice,
				  let player = match.players.firstElement(withID: userID),
				  let agentID = player.agentID,
				  agentID != .abilityDraftAgent else {
				continue
			}
			analyzed += 1
			let won = match.teams.first(where: { $0.id == player.teamID })?.won == true
			let stats = player.stats
			let kills = stats?.kills ?? 0
			let deaths = stats?.deaths ?? 0
			let score = stats?.score ?? 0
			let rounds = max(1, stats?.roundsPlayed ?? match.roundResults.count)
			
			func accumulate(into map: inout [Agent.ID: Record]) {
				var rec = map[agentID] ?? Record()
				rec.matches += 1
				if won { rec.wins += 1 }
				rec.kills += kills
				rec.deaths += deaths
				rec.totalScore += score
				rec.totalRounds += rounds
				map[agentID] = rec
			}
			
			accumulate(into: &byAgent)
			var mapBucket = byMap[match.matchInfo.mapID] ?? [:]
			accumulate(into: &mapBucket)
			byMap[match.matchInfo.mapID] = mapBucket
		}
		
		return DraftAgentHistoryIndex(
			byAgent: byAgent,
			byMapAndAgent: byMap,
			totalMatchesAnalyzed: analyzed
		)
	}
}

struct TeamCompStatus: Hashable {
	var roleCounts: [ValorantRoleKind: Int]
	var missingRoles: [ValorantRoleKind]
	var duplicateRoles: [ValorantRoleKind]
	var readinessLabel: String
	var isBalanced: Bool
}

struct DraftRecommendation: Identifiable, Hashable {
	var id: Agent.ID { agentID }
	var agentID: Agent.ID
	var role: ValorantRoleKind?
	var score: Double
	var mapMatches: Int
	var mapWinRate: Double?
	var overallMatches: Int
	var overallWinRate: Double?
	var avgACS: Int
	var fillsMissingRole: Bool
	var reasonText: String
}

enum DraftCoachCalculator {
	struct Input {
		var mapID: MapID
		var teammateAgentIDs: [Agent.ID]
		var takenAgentIDs: Set<Agent.ID>
		var ownedAgentIDs: Set<Agent.ID>
		var history: DraftAgentHistoryIndex
		var assets: AssetCollection?
	}
	
	static func analyzeTeamComp(agentIDs: [Agent.ID], assets: AssetCollection?) -> TeamCompStatus {
		var counts: [ValorantRoleKind: Int] = [:]
		for role in ValorantRoleKind.allCases {
			counts[role] = 0
		}
		for agentID in agentIDs {
			if let role = ValorantRoleKind.from(agentID: agentID, assets: assets) {
				counts[role, default: 0] += 1
			}
		}
		
		let missing = ValorantRoleKind.allCases.filter { counts[$0, default: 0] == 0 }
		let duplicates = ValorantRoleKind.allCases.filter { counts[$0, default: 0] >= 2 }
		let hasController = counts[.controller, default: 0] > 0
		let hasInitiator = counts[.initiator, default: 0] > 0
		let hasTriple = counts.values.contains { $0 >= 3 }
		let isBalanced = hasController && hasInitiator && !hasTriple
		
		let readinessLabel: String
		if agentIDs.isEmpty {
			readinessLabel = String(localized: "Open Draft")
		} else if isBalanced && missing.isEmpty {
			readinessLabel = String(localized: "Balanced Comp")
		} else if !hasController {
			readinessLabel = String(localized: "Needs Controller")
		} else if !hasInitiator {
			readinessLabel = String(localized: "Needs Initiator")
		} else if hasTriple {
			readinessLabel = String(localized: "Role Heavy")
		} else if !missing.isEmpty {
			readinessLabel = String(localized: "Missing \(missing[0].displayName)")
		} else {
			readinessLabel = String(localized: "Solid Comp")
		}
		
		return TeamCompStatus(
			roleCounts: counts,
			missingRoles: missing,
			duplicateRoles: duplicates,
			readinessLabel: readinessLabel,
			isBalanced: isBalanced
		)
	}
	
	static func recommendPicks(input: Input, maxCount: Int = 3) -> [DraftRecommendation] {
		guard let assets = input.assets else { return [] }
		let compStatus = analyzeTeamComp(agentIDs: input.teammateAgentIDs, assets: assets)
		let mapRecords = input.history.byMapAndAgent[input.mapID] ?? [:]
		let mapDisplayName = assets.maps[input.mapID]?.displayName
		let needsCoreSupport = compStatus.missingRoles.contains(.controller) || compStatus.missingRoles.contains(.initiator)
		
		let candidates = assets.agents.values.filter { agent in
			agent.isPlayableCharacter
				&& agent.id != .abilityDraftAgent
				&& input.ownedAgentIDs.contains(agent.id)
				&& !input.takenAgentIDs.contains(agent.id)
		}
		
		let scored = candidates.map { agent -> DraftRecommendation in
			let role = ValorantRoleKind.from(role: agent.role)
			let roleCount = role.map { compStatus.roleCounts[$0, default: 0] } ?? 0
			let fillsMissing = role.map { compStatus.missingRoles.contains($0) } ?? false
			
			let roleBonus = roleAdjustment(
				for: role,
				existingRoleCount: roleCount,
				needsCoreSupport: needsCoreSupport
			)
			
			let mapRec = mapRecords[agent.id]
			let overallRec = input.history.byAgent[agent.id]
			let mapContribution = mapPerformanceScore(record: mapRec)
			let overallContribution = overallMasteryScore(record: overallRec)
			let totalScore = roleBonus + mapContribution + overallContribution
			
			let mapMatches = mapRec?.matches ?? 0
			let overallMatches = overallRec?.matches ?? 0
			let avgACS = (mapMatches >= 2 ? mapRec?.avgACS : overallRec?.avgACS) ?? 0
			let reason = buildReasonText(
				role: role,
				fillsMissing: fillsMissing,
				mapName: mapDisplayName,
				mapRec: mapRec,
				overallRec: overallRec
			)
			
			return DraftRecommendation(
				agentID: agent.id,
				role: role,
				score: totalScore,
				mapMatches: mapMatches,
				mapWinRate: mapMatches > 0 ? mapRec?.winRate : nil,
				overallMatches: overallMatches,
				overallWinRate: overallMatches > 0 ? overallRec?.winRate : nil,
				avgACS: avgACS,
				fillsMissingRole: fillsMissing,
				reasonText: reason
			)
		}
		
		return Array(scored.sorted { lhs, rhs in
			if abs(lhs.score - rhs.score) > Double(0.01) {
				return lhs.score > rhs.score
			}
			if lhs.overallMatches != rhs.overallMatches {
				return lhs.overallMatches > rhs.overallMatches
			}
			return lhs.agentID.description < rhs.agentID.description
		}.prefix(maxCount))
	}
	
	private static func roleAdjustment(
		for role: ValorantRoleKind?,
		existingRoleCount: Int,
		needsCoreSupport: Bool
	) -> Double {
		guard let role else { return Double(0) }
		if existingRoleCount == 0 {
			switch role {
			case .controller: return Double(34)
			case .initiator: return Double(28)
			case .sentinel: return Double(22)
			case .duelist: return Double(20)
			}
		}
		if needsCoreSupport && existingRoleCount >= 1 {
			return Double(-16)
		}
		return existingRoleCount >= 2 ? Double(-24) : Double(-6)
	}
	
	private static func mapPerformanceScore(record: DraftAgentHistoryIndex.Record?) -> Double {
		guard let record, record.matches > 0 else { return Double(0) }
		let bayesianWR = (Double(record.wins) + Double(1.5)) / (Double(record.matches) + Double(3.0))
		let confidence = min(Double(1), Double(record.matches) / Double(5))
		return bayesianWR * Double(35) * confidence
	}
	
	private static func overallMasteryScore(record: DraftAgentHistoryIndex.Record?) -> Double {
		guard let record, record.matches > 0 else { return Double(0) }
		let bayesianWR = (Double(record.wins) + Double(2.0)) / (Double(record.matches) + Double(4.0))
		let volumeWeight = min(Double(1), log1p(Double(record.matches)) / log1p(Double(15)))
		let acsBonus = min(Double(6), Double(record.avgACS) / Double(50))
		return bayesianWR * Double(18) + volumeWeight * Double(8) + acsBonus
	}
	
	private static func buildReasonText(
		role: ValorantRoleKind?,
		fillsMissing: Bool,
		mapName: String?,
		mapRec: DraftAgentHistoryIndex.Record?,
		overallRec: DraftAgentHistoryIndex.Record?
	) -> String {
		var parts: [String] = []
		if fillsMissing, let role {
			parts.append(String(localized: "Fills \(role.displayName)"))
		} else if let role {
			parts.append(role.displayName)
		}
		if let mapRec, mapRec.matches >= 2 {
			let wr = Int((mapRec.winRate * Double(100)).rounded())
			let mapLabel = mapName ?? String(localized: "this map")
			parts.append(String(localized: "\(wr)% WR on \(mapLabel) (\(mapRec.matches)G)"))
		} else if let overallRec, overallRec.matches >= 2 {
			let wr = Int((overallRec.winRate * Double(100)).rounded())
			parts.append(String(localized: "\(wr)% WR (\(overallRec.matches)G)"))
		} else if let overallRec, overallRec.avgACS > 0 {
			parts.append(String(localized: "\(overallRec.avgACS) ACS avg"))
		} else {
			parts.append(String(localized: "Strong role synergy"))
		}
		return parts.joined(separator: " · ")
	}
}
