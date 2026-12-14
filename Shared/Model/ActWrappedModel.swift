import Foundation
import ValorantAPI

struct ActWrappedPersona: Equatable, Sendable {
	let title: String
	let subtitle: String
	let icon: String
	let tintName: String
}

struct ActWrappedAgentStat: Identifiable, Equatable {
	var id: Agent.ID { agentID }
	let agentID: Agent.ID
	let matches: Int
	let wins: Int
	let kills: Int
	let deaths: Int
	let assists: Int
	let totalScore: Int
	let totalRounds: Int

	var avgACS: Int {
		totalRounds > 0 ? totalScore / totalRounds : 0
	}

	var winRate: Double {
		matches > 0 ? Double(wins) * Double(100) / Double(matches) : Double(0)
	}

	var kd: Double {
		deaths > 0 ? Double(kills) / Double(deaths) : Double(kills)
	}
}

struct ActWrappedMapStat: Identifiable, Equatable {
	var id: MapID { mapID }
	let mapID: MapID
	let matches: Int
	let wins: Int
	let losses: Int
	let totalScore: Int
	let totalRounds: Int

	var avgACS: Int {
		totalRounds > 0 ? totalScore / totalRounds : 0
	}

	var winRate: Double {
		let decided = wins + losses
		return decided > 0 ? Double(wins) * Double(100) / Double(decided) : Double(0)
	}
}

struct ActWrappedDuoStat: Equatable {
	let playerID: User.ID
	let displayName: String
	let matches: Int
	let wins: Int

	var winRate: Double {
		matches > 0 ? Double(wins) * Double(100) / Double(matches) : Double(0)
	}
}

struct ActWrappedWeaponStat: Equatable {
	let weaponID: Weapon.ID
	let kills: Int
	let sharePercent: Double
}

struct ActWrappedBestMatch: Equatable {
	let matchID: Match.ID
	let mapID: MapID
	let agentID: Agent.ID?
	let kills: Int
	let deaths: Int
	let assists: Int
	let acs: Int
	let won: Bool
}

struct ActWrappedRankJourney: Equatable, Sendable {
	let startTier: Int?
	let currentTier: Int?
	let peakTier: Int?
	let currentRR: Int?
	let netRR: Int
	let competitiveWins: Int
	let competitiveGames: Int
}

struct ActWrappedActOption: Identifiable, Equatable {
	let id: Act.ID
	let act: Act
	let cachedCount: Int
	let totalCount: Int

	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.id == rhs.id && lhs.cachedCount == rhs.cachedCount && lhs.totalCount == rhs.totalCount
	}
}

struct ActWrappedBuildInput {
	let userID: User.ID
	let act: Act?
	let matches: [CompetitiveUpdate]
	let detailsByID: [Match.ID: MatchDetails]
	let summary: CareerSummary?
	let seasons: SeasonCollection.Accessor?
	let shopDaysInAct: Int
}

struct ActWrappedReport: Equatable {
	let actID: Act.ID?
	let actTitle: String
	let episodeSubtitle: String?
	let totalMatches: Int
	let cachedDetailedMatches: Int
	let uncachedMatchIDs: [Match.ID]
	let totalPlaytimeSeconds: TimeInterval
	let totalRounds: Int
	let standardMatches: Int
	let wins: Int
	let losses: Int
	let draws: Int
	let winRate: Double
	let totalKills: Int
	let totalDeaths: Int
	let totalAssists: Int
	let kd: Double
	let averageACS: Int
	let averageADR: Int
	let headshotPercent: Double
	let persona: ActWrappedPersona
	let topAgents: [ActWrappedAgentStat]
	let bestMap: ActWrappedMapStat?
	let worstMap: ActWrappedMapStat?
	let mapBreakdown: [ActWrappedMapStat]
	let favoriteWeapon: ActWrappedWeaponStat?
	let bestMatch: ActWrappedBestMatch?
	let acesCount: Int
	let clutchesCount: Int
	let biggestClutchSize: Int
	let mvpCount: Int
	let firstBloodsCount: Int
	let longestWinStreak: Int
	let bestDuo: ActWrappedDuoStat?
	let rankJourney: ActWrappedRankJourney?
	let dailyShopsChecked: Int

	var totalHours: Double {
		totalPlaytimeSeconds / Double(3600)
	}

	var topAgent: ActWrappedAgentStat? {
		topAgents.first
	}
}
