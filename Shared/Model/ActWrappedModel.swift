import ReconBoltWidgetCore
import CoreGraphics
import Foundation
import ValorantAPI

enum ActWrappedTone: String, CaseIterable, Identifiable {
	case hype
	case roast

	var id: String { rawValue }

	var label: String {
		switch self {
		case .hype: return String(localized: "Hype")
		case .roast: return String(localized: "Roast")
		}
	}

	var icon: String {
		switch self {
		case .hype: return "flame.fill"
		case .roast: return "theatermasks.fill"
		}
	}
}

struct ActWrappedPersona: Equatable, Sendable {
	let title: String
	let hypeSubtitle: String
	let roastSubtitle: String
	let icon: String
	let tintName: String

	func subtitle(for tone: ActWrappedTone) -> String {
		tone == .hype ? hypeSubtitle : roastSubtitle
	}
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
	let attackWins: Int
	let attackRounds: Int
	let defenseWins: Int
	let defenseRounds: Int

	var avgACS: Int {
		totalRounds > 0 ? totalScore / totalRounds : 0
	}

	var winRate: Double {
		let decided = wins + losses
		return decided > 0 ? Double(wins) * Double(100) / Double(decided) : Double(0)
	}

	var attackWinRate: Double {
		attackRounds > 0 ? Double(attackWins) * Double(100) / Double(attackRounds) : Double(0)
	}

	var defenseWinRate: Double {
		defenseRounds > 0 ? Double(defenseWins) * Double(100) / Double(defenseRounds) : Double(0)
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

struct ActWrappedSynergyStat: Equatable {
	let playerID: User.ID
	let displayName: String
	let assistsGivenToYou: Int
	let assistsYouGave: Int

	var totalCombined: Int {
		assistsGivenToYou + assistsYouGave
	}
}

struct ActWrappedRivalStat: Equatable {
	let playerID: User.ID
	let displayName: String
	let matchesFaced: Int
	let timesKilledYou: Int
	let timesYouKilled: Int
}

struct ActWrappedStackStat: Identifiable, Equatable {
	var id: Int { partySize }
	let partySize: Int
	let matches: Int
	let wins: Int
	let kills: Int
	let deaths: Int

	var label: String {
		switch partySize {
		case 1: return String(localized: "Solo")
		case 2: return String(localized: "Duo")
		case 3: return String(localized: "Trio")
		case 4: return String(localized: "4-Stack")
		default: return String(localized: "5-Stack")
		}
	}

	var winRate: Double {
		matches > 0 ? Double(wins) * Double(100) / Double(matches) : Double(0)
	}

	var kd: Double {
		deaths > 0 ? Double(kills) / Double(deaths) : Double(kills)
	}
}

struct ActWrappedWeaponStat: Identifiable, Equatable {
	var id: Weapon.ID { weaponID }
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

struct ActWrappedHourBucket: Identifiable, Equatable {
	var id: Int { startHour }
	let startHour: Int
	let matches: Int
	let wins: Int
	let totalKills: Int
	let totalDeaths: Int

	var label: String {
		String(format: "%02dh", startHour)
	}

	var winRate: Double {
		matches > 0 ? Double(wins) * Double(100) / Double(matches) : Double(0)
	}

	var kd: Double {
		totalDeaths > 0 ? Double(totalKills) / Double(totalDeaths) : Double(totalKills)
	}
}

struct ActWrappedWeekdayStat: Equatable {
	let weekdayIndex: Int // 1...7
	let name: String
	let matches: Int
	let wins: Int

	var winRate: Double {
		matches > 0 ? Double(wins) * Double(100) / Double(matches) : Double(0)
	}
}

struct ActWrappedMarathonSession: Equatable {
	let date: Date
	let matchCount: Int
	let durationSeconds: TimeInterval
	let wins: Int
	let netRR: Int
}

struct ActWrappedAccountShare: Identifiable, Equatable {
	var id: User.ID { userID }
	let userID: User.ID
	let displayName: String
	let matches: Int
	let playtimeSeconds: TimeInterval
	let sharePercent: Double
}

struct ActWrappedChronotype: Equatable {
	let hourBuckets: [ActWrappedHourBucket]
	let peakWindowLabel: String?
	let peakWindowDeltaPercent: Double
	let dayWinRate: Double
	let dayMatches: Int
	let nightWinRate: Double
	let nightMatches: Int
	let bestWeekday: ActWrappedWeekdayStat?
	let worstWeekday: ActWrappedWeekdayStat?
	let game1WinRate: Double
	let game1ACS: Int
	let laterWinRate: Double
	let laterACS: Int
	let fatigueDropGameIndex: Int?
	let preDropKD: Double
	let postDropKD: Double
	let marathonSession: ActWrappedMarathonSession?
	let accountBreakdown: [ActWrappedAccountShare]
}

struct ActWrappedMechanics: Equatable {
	let headshots: Int
	let bodyshots: Int
	let legshots: Int
	let vandalKills: Int
	let phantomKills: Int
	let topWeapons: [ActWrappedWeaponStat]
	let deadliestEnemyWeapon: ActWrappedWeaponStat?
	let firstBloods: Int
	let firstDeaths: Int
	let tradesGotten: Int
	let untradedDeaths: Int
	let lateRoundKills: Int
	let twoKs: Int
	let threeKs: Int
	let fourKs: Int
	let aces: Int
	let fastestKillSeconds: Double?
	let fastestKillMapID: MapID?
	let abilityKills: Int
	let meleeKills: Int
	let secondaryFireKills: Int

	var totalHits: Int {
		headshots + bodyshots + legshots
	}

	var headshotPercent: Double {
		totalHits > 0 ? Double(headshots) * Double(100) / Double(totalHits) : Double(0)
	}

	var bodyshotPercent: Double {
		totalHits > 0 ? Double(bodyshots) * Double(100) / Double(totalHits) : Double(0)
	}

	var legshotPercent: Double {
		totalHits > 0 ? Double(legshots) * Double(100) / Double(totalHits) : Double(0)
	}
}

struct ActWrappedSpatial: Equatable {
	let topMapID: MapID?
	let topMapMatches: Int
	let killPoints: [CGPoint]
	let deathPoints: [CGPoint]
	let topKillCallout: String?
	let topKillZoneCount: Int
	let cemeteryCallout: String?
	let cemeteryDeathCount: Int
	let attackWins: Int
	let attackRounds: Int
	let attackKills: Int
	let attackDeaths: Int
	let defenseWins: Int
	let defenseRounds: Int
	let defenseKills: Int
	let defenseDeaths: Int

	var attackWinRate: Double {
		attackRounds > 0 ? Double(attackWins) * Double(100) / Double(attackRounds) : Double(0)
	}

	var defenseWinRate: Double {
		defenseRounds > 0 ? Double(defenseWins) * Double(100) / Double(defenseRounds) : Double(0)
	}

	var attackKD: Double {
		attackDeaths > 0 ? Double(attackKills) / Double(attackDeaths) : Double(attackKills)
	}

	var defenseKD: Double {
		defenseDeaths > 0 ? Double(defenseKills) / Double(defenseDeaths) : Double(defenseKills)
	}
}

struct ActWrappedComeback: Equatable {
	let matchID: Match.ID
	let mapID: MapID
	let maxDeficit: Int
	let scoreAtDeficit: String
	let finalScore: String
}

struct ActWrappedLongestMatch: Equatable {
	let matchID: Match.ID
	let mapID: MapID
	let totalRounds: Int
	let overtimeRounds: Int
	let finalScore: String
	let durationSeconds: TimeInterval
	let won: Bool
}

struct ActWrappedEconomy: Equatable {
	let pistolWins: Int
	let pistolTotal: Int
	let favoritePistolID: Weapon.ID?
	let ecoWins: Int
	let ecoRounds: Int
	let forceWins: Int
	let forceRounds: Int
	let fullBuyWins: Int
	let fullBuyRounds: Int
	let fiveVFourWins: Int
	let fiveVFourTotal: Int
	let fourVFiveWins: Int
	let fourVFiveTotal: Int
	let biggestComeback: ActWrappedComeback?
	let longestMatch: ActWrappedLongestMatch?
	let plantsCount: Int
	let defusesCount: Int
	let topPlantSite: String?
	let postPlantWins: Int
	let postPlantTotal: Int

	var pistolWinRate: Double {
		pistolTotal > 0 ? Double(pistolWins) * Double(100) / Double(pistolTotal) : Double(0)
	}

	var ecoWinRate: Double {
		ecoRounds > 0 ? Double(ecoWins) * Double(100) / Double(ecoRounds) : Double(0)
	}

	var fullBuyWinRate: Double {
		fullBuyRounds > 0 ? Double(fullBuyWins) * Double(100) / Double(fullBuyRounds) : Double(0)
	}

	var fiveVFourRate: Double {
		fiveVFourTotal > 0 ? Double(fiveVFourWins) * Double(100) / Double(fiveVFourTotal) : Double(0)
	}

	var fourVFiveRate: Double {
		fourVFiveTotal > 0 ? Double(fourVFiveWins) * Double(100) / Double(fourVFiveTotal) : Double(0)
	}

	var postPlantWinRate: Double {
		postPlantTotal > 0 ? Double(postPlantWins) * Double(100) / Double(postPlantTotal) : Double(0)
	}
}

struct ActWrappedRRPoint: Identifiable, Equatable {
	let id: Int
	let date: Date
	let elo: Int
	let tier: Int
	let delta: Int
	let isPromo: Bool
	let isDerank: Bool
}

struct ActWrappedActDelta: Equatable {
	let previousActLabel: String
	let hsDelta: Double
	let acsDelta: Int
	let kdDelta: Double
	let winRateDelta: Double
	let hoursDelta: Double
	let tierDelta: Int
}

struct ActWrappedGoalSummary: Equatable {
	let targetTier: Int
	let currentTier: Int
	let progress: Double
	let isReached: Bool
}

struct ActWrappedNarrative: Equatable {
	let rrTimeline: [ActWrappedRRPoint]
	let longestWinStreak: Int
	let longestLossStreak: Int
	let bounceBackWins: Int
	let bounceBackTotal: Int
	let stolenLosses: Int
	let carriedWins: Int
	let previousActDelta: ActWrappedActDelta?
	let goalSummary: ActWrappedGoalSummary?

	var bounceBackRate: Double {
		bounceBackTotal > 0 ? Double(bounceBackWins) * Double(100) / Double(bounceBackTotal) : Double(0)
	}
}

struct ActWrappedSocial: Equatable {
	let stackBreakdown: [ActWrappedStackStat]
	let bestDuo: ActWrappedDuoStat?
	let luckyCharm: ActWrappedDuoStat?
	let jinxFriend: ActWrappedDuoStat?
	let bestSynergy: ActWrappedSynergyStat?
	let nemesisAgentID: Agent.ID?
	let nemesisAgentDeaths: Int
	let nemesisPlayer: ActWrappedRivalStat?
}

struct ActWrappedStoreSummary: Equatable {
	let dailyShopsChecked: Int
	let nightMarketsChecked: Int
	let bundlesSeenCount: Int
	let wishlistHitsCount: Int
	let topWishlistedSeenName: String?
	let topWishlistedSeenCount: Int
}

struct ActWrappedReconStats: Equatable {
	let totalShopsRecorded: Int
	let totalNightMarketsRecorded: Int
	let profilesVisitedCount: Int
	let yourCachedMatchesCount: Int
	let globalCachedMatchesCount: Int
	let wishlistItemsCount: Int
	let linkedAccountsCount: Int
}

struct ActWrappedBadge: Identifiable, Equatable {
	let id: String
	let title: String
	let hypeDetail: String
	let roastDetail: String
	let icon: String
	let tintName: String

	func detail(for tone: ActWrappedTone) -> String {
		tone == .hype ? hypeDetail : roastDetail
	}
}

struct ActWrappedAllTimeRecords: Equatable {
	let isBestACSRecord: Bool
	let isBestKillsRecord: Bool
	let isBestHSRecord: Bool
	let isBestStreakRecord: Bool
}

struct ActWrappedQuizOption: Identifiable, Equatable {
	let id: String
	let title: String
	let subtitle: String?
	let isCorrect: Bool
}

struct ActWrappedQuizQuestion: Identifiable, Equatable {
	let id: String
	let prompt: String
	let options: [ActWrappedQuizOption]
	let revealNote: String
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

struct ActWrappedMapCalloutRef {
	let name: String
	let normalizedPoint: CGPoint
}

struct ActWrappedBuildInput {
	let primaryUserID: User.ID
	let targetUserIDs: Set<User.ID>
	let accountNames: [User.ID: String]
	let act: Act?
	let matchesByUser: [User.ID: [CompetitiveUpdate]]
	let detailsByID: [Match.ID: MatchDetails]
	let summariesByUser: [User.ID: CareerSummary]
	let seasons: SeasonCollection.Accessor?
	let storeSummary: ActWrappedStoreSummary
	let reconStats: ActWrappedReconStats
	let seasonGoal: SeasonGoal?
	let resolvedPlayerNames: [User.ID: String]
	let mapCalloutsByMap: [MapID: [ActWrappedMapCalloutRef]]
	let normalizedConverter: @Sendable (MapID, Position) -> CGPoint?
	let vandalID: Weapon.ID?
	let phantomID: Weapon.ID?
	let sidearmIDs: Set<Weapon.ID>
	let weaponNames: [Weapon.ID: String]
	let agentNames: [Agent.ID: String]
	let mapNames: [MapID: String]
	let isMergedAccounts: Bool
}

struct ActWrappedReport: Equatable {
	let actID: Act.ID?
	let actTitle: String
	let episodeSubtitle: String?
	let isMergedAccounts: Bool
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

	// Extended v2 sections
	let chronotype: ActWrappedChronotype
	let mechanics: ActWrappedMechanics
	let spatial: ActWrappedSpatial
	let economy: ActWrappedEconomy
	let narrative: ActWrappedNarrative
	let social: ActWrappedSocial
	let store: ActWrappedStoreSummary
	let reconStats: ActWrappedReconStats
	let badges: [ActWrappedBadge]
	let allTimeRecords: ActWrappedAllTimeRecords
	let weaponQuiz: ActWrappedQuizQuestion?
	let agentQuiz: ActWrappedQuizQuestion?
	let mapQuiz: ActWrappedQuizQuestion?

	var totalHours: Double {
		totalPlaytimeSeconds / Double(3600)
	}

	var topAgent: ActWrappedAgentStat? {
		topAgents.first
	}
}
