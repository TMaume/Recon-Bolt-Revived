import Foundation
import ValorantAPI

public struct PassPlanner {
	public var totalXPRequired: Int
	public var currentXP: Int
	public var endDate: Date?
	
	public init(totalXPRequired: Int, currentXP: Int, endDate: Date?) {
		self.totalXPRequired = totalXPRequired
		self.currentXP = currentXP
		self.endDate = endDate
	}
	
	public var remainingXP: Int {
		max(0, totalXPRequired - currentXP)
	}
	
	public var daysRemaining: Int {
		guard let endDate else { return 0 }
		let seconds = max(TimeInterval(0), endDate.timeIntervalSinceNow)
		return max(1, Int(ceil(seconds / TimeInterval(86400))))
	}
	
	public var dailyXPRequired: Int {
		guard remainingXP > 0 else { return 0 }
		let days = max(1, daysRemaining)
		return Int(ceil(Double(remainingXP) / Double(days)))
	}
	
	public var dailyXPWithPassBoost: Int {
		// 3% Battle Pass boost estimate when planning daily grind
		dailyXPRequired
	}
	
	public struct ModeBreakdown: Identifiable {
		public var id: String { name }
		public var name: String
		public var avgXP: Int
		public var totalGamesNeeded: Int
		public var gamesPerDay: Double
	}
	
	public var breakdowns: [ModeBreakdown] {
		let modes: [(name: String, avgXP: Int)] = [
			("Competitive / Unrated", 4500),
			("Swiftplay", 1600),
			("Team Deathmatch", 1000),
			("Spike Rush", 1000),
			("Deathmatch", 900),
		]
		return modes.map { mode in
			let total = Int(ceil(Double(remainingXP) / Double(mode.avgXP)))
			let perDay = Double(dailyXPRequired) / Double(mode.avgXP)
			return ModeBreakdown(
				name: mode.name,
				avgXP: mode.avgXP,
				totalGamesNeeded: total,
				gamesPerDay: perDay
			)
		}
	}
	
	public static func totalXP(for contract: ContractInfo, includeEpilogue: Bool) -> Int {
		let chapters = includeEpilogue
			? contract.content.chapters
			: contract.content.chapters.filter { !$0.isEpilogue }
		return chapters
			.flatMap(\.levels)
			.reduce(0) { $0 + $1.xp }
	}
	
	public static func levelProgress(
		contract: ContractInfo,
		details: Contract?,
		includeEpilogue: Bool = true
	) -> (currentLevel: Int, totalLevels: Int, levelXP: Int, levelTotalXP: Int, earnedXP: Int, totalXP: Int) {
		let chapters = includeEpilogue
			? contract.content.chapters
			: contract.content.chapters.filter { !$0.isEpilogue }
		let levels = chapters.flatMap(\.levels)
		let totalLevels = levels.count
		let totalXP = levels.reduce(0) { $0 + $1.xp }
		
		let reached = details?.levelReached ?? 0
		let towardsNext = details?.progressionTowardsNextLevel ?? 0
		let earnedBefore = levels.prefix(min(reached, levels.count)).reduce(0) { $0 + $1.xp }
		let earnedXP = min(totalXP, max(details?.progression.totalEarned ?? (earnedBefore + towardsNext), earnedBefore + towardsNext))
		
		let currentLevelXP = reached < levels.count ? levels[reached].xp : (levels.last?.xp ?? 0)
		let xpInLevel = reached < levels.count ? towardsNext : currentLevelXP
		
		return (
			currentLevel: min(reached, totalLevels),
			totalLevels: totalLevels,
			levelXP: xpInLevel,
			levelTotalXP: max(1, currentLevelXP),
			earnedXP: earnedXP,
			totalXP: max(1, totalXP)
		)
	}
	
	public static func currentBattlePass(
		in contracts: ResolvedContracts,
		assets: AssetCollection?,
		seasons: SeasonCollection.Accessor?
	) -> (ContractInfo, Contract?)? {
		guard let assets else { return nil }
		let progressByID = Dictionary(uniqueKeysWithValues: contracts.details.contracts.map { ($0.id, $0) })
		let currentActID = seasons?.currentAct()?.id
		
		let seasonContracts = assets.contracts.values.filter { $0.content.relationType == .season }
		if let currentActID,
		   let active = seasonContracts.first(where: { $0.content.seasonID == currentActID }) {
			return (active, progressByID[active.id])
		}
		if let specialID = contracts.details.activeSpecialContract,
		   let special = assets.contracts[specialID],
		   special.content.relationType == .season {
			return (special, progressByID[specialID])
		}
		if let matched = seasonContracts.first(where: { progressByID[$0.id] != nil }) ?? seasonContracts.last {
			return (matched, progressByID[matched.id])
		}
		return nil
	}
	
	public static func rewardIcon(for reward: ContractInfo.Reward, assets: AssetCollection?) -> AssetImage? {
		switch reward.type {
		case .currency:
			return Currency.ID(reward.id).flatMap { assets?.currencies[$0]?.displayIcon }
		case .skin:
			return Weapon.Skin.Level.ID(reward.id).flatMap { assets?.resolveSkin($0)?.displayIcon }
		case .spray:
			return Spray.ID(reward.id).flatMap { assets?.sprays[$0]?.bestIcon }
		case .flex:
			return Totem.ID(reward.id).flatMap { assets?.flex[$0]?.displayIcon }
		case .playerCard:
			return PlayerCard.ID(reward.id).flatMap { assets?.playerCards[$0]?.smallArt }
		case .gunBuddy:
			return Weapon.Buddy.Level.ID(reward.id).flatMap { assets?.resolveBuddy($0)?.displayIcon }
		default:
			return nil
		}
	}
	
	public static func rewardTitle(for reward: ContractInfo.Reward, assets: AssetCollection?) -> String {
		switch reward.type {
		case .currency:
			let name = Currency.ID(reward.id).flatMap { assets?.currencies[$0]?.displayNamePlural } ?? "Radianite"
			return reward.amount > 1 ? "\(reward.amount) \(name)" : name
		case .skin:
			return Weapon.Skin.Level.ID(reward.id).flatMap { assets?.resolveSkin($0)?.skin.displayName } ?? "Weapon Skin"
		case .spray:
			return Spray.ID(reward.id).flatMap { assets?.sprays[$0]?.displayName } ?? "Spray"
		case .flex:
			return Totem.ID(reward.id).flatMap { assets?.flex[$0]?.displayName } ?? "Flex"
		case .playerCard:
			return PlayerCard.ID(reward.id).flatMap { assets?.playerCards[$0]?.displayName } ?? "Player Card"
		case .gunBuddy:
			return Weapon.Buddy.Level.ID(reward.id).flatMap { assets?.resolveBuddy($0)?.displayName } ?? "Gun Buddy"
		case .title:
			return PlayerTitle.ID(reward.id).flatMap { assets?.playerTitles[$0]?.displayName } ?? "Player Title"
		default:
			return reward.type.rawValue
		}
	}
}
