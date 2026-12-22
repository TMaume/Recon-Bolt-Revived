import ReconBoltWidgetCore
import Foundation
import SwiftUI
import ValorantAPI

struct AgentMapRecord: Hashable {
	var matches: Int
	var wins: Int
	
	var winRate: Double {
		matches > 0 ? Double(wins) / Double(matches) : Double(0)
	}
}

struct PlayerAgentPoolEntry: Identifiable, Hashable {
	var id: Agent.ID { agentID }
	var agentID: Agent.ID
	var role: ValorantRoleKind?
	var matches: Int
	var wins: Int
	var kills: Int
	var deaths: Int
	var totalScore: Int
	var totalRounds: Int
	var mapBreakdown: [MapID: AgentMapRecord]
	
	var winRate: Double {
		matches > 0 ? Double(wins) / Double(matches) : Double(0)
	}
	
	var avgACS: Int {
		totalRounds > 0 ? Int((Double(totalScore) / Double(totalRounds)).rounded()) : 0
	}
}

struct SquadPlayerProfile: Identifiable, Hashable {
	var id: User.ID
	var displayName: String
	var cardID: PlayerCard.ID?
	var competitiveTier: Int?
	var isSelf: Bool
	var totalMatches: Int
	var agentPool: [PlayerAgentPoolEntry]
	var mapStats: [MapID: GroupMapStat]
}

enum VetoTier: String, CaseIterable, Hashable {
	case mustPick = "Must Pick"
	case strongPick = "Strong Pick"
	case neutral = "Playable"
	case priorityBan = "Priority Ban"

	var localizedTitle: LocalizedStringKey { LocalizedStringKey(rawValue) }
	
	var tint: Color {
		switch self {
		case .mustPick: return .valorantPositive
		case .strongPick: return .valorantBlue
		case .neutral: return .secondary
		case .priorityBan: return .valorantRed
		}
	}
	
	var iconName: String {
		switch self {
		case .mustPick: return "checkmark.seal.fill"
		case .strongPick: return "hand.thumbsup.fill"
		case .neutral: return "minus.circle.fill"
		case .priorityBan: return "xmark.octagon.fill"
		}
	}
}

struct CompSlotAssignment: Identifiable, Hashable {
	var id: User.ID { playerID }
	var playerID: User.ID
	var playerName: String
	var isSelf: Bool
	var agentID: Agent.ID
	var role: ValorantRoleKind?
	var comfortMatches: Int
	var winRate: Double
	var isMapProven: Bool
	var isManualOverride: Bool
	var score: Double
}

struct MapCompRecommendation: Identifiable, Hashable {
	var id: MapID { mapID }
	var mapID: MapID
	var assignments: [CompSlotAssignment]
	var compStatus: TeamCompStatus
	var compScore: Int
	var combinedMapWinRate: Double?
	var sharedSquadMatches: Int
	var sharedSquadWins: Int
	var individualMapMatches: Int
	var vetoScore: Double
	var vetoTier: VetoTier
	var vetoReason: String
}

struct VetoStep: Identifiable, Hashable {
	var id: String
	var stepLabel: String
	var mapID: MapID
	var reason: String
	var isBan: Bool
}

struct MapVetoPlan: Equatable {
	var roster: [SquadPlayerProfile]
	var mapRecommendations: [MapCompRecommendation]
	var topPicks: [MapCompRecommendation]
	var priorityBans: [MapCompRecommendation]
	
	func recommendation(for mapID: MapID?) -> MapCompRecommendation? {
		if let mapID, let match = mapRecommendations.first(where: { $0.mapID == mapID }) {
			return match
		}
		return mapRecommendations.first
	}
	
	func vetoSequence(excludingEnemyBans banned: Set<MapID>) -> [VetoStep] {
		let available = mapRecommendations.filter { !banned.contains($0.mapID) }
		guard !available.isEmpty else { return [] }
		
		var steps: [VetoStep] = []
		let worstFirst = available.reversed()
		var usedForBan: Set<MapID> = []
		
		for (index, item) in worstFirst.prefix(2).enumerated() where available.count > 2 {
			usedForBan.insert(item.mapID)
			steps.append(VetoStep(
				id: "ban_\(index)_\(item.mapID.rawValue)",
				stepLabel: String(localized: "Ban #\(index + 1)"),
				mapID: item.mapID,
				reason: item.vetoReason,
				isBan: true
			))
		}
		
		let pickCandidates = available.filter { !usedForBan.contains($0.mapID) }
		if let primaryPick = pickCandidates.first {
			steps.append(VetoStep(
				id: "pick_primary_\(primaryPick.mapID.rawValue)",
				stepLabel: String(localized: "Target Pick"),
				mapID: primaryPick.mapID,
				reason: primaryPick.vetoReason,
				isBan: false
			))
		}
		if pickCandidates.count >= 2 {
			let fallback = pickCandidates[1]
			steps.append(VetoStep(
				id: "pick_fallback_\(fallback.mapID.rawValue)",
				stepLabel: String(localized: "Backup Pick"),
				mapID: fallback.mapID,
				reason: fallback.vetoReason,
				isBan: false
			))
		}
		return steps
	}
}
