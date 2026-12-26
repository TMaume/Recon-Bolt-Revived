import Foundation
import ValorantAPI

public struct PassPlanner {
	public var totalXPRequired: Int
	public var currentXP: Int
	public var endDate: Date?
	public var contracts: ResolvedContracts?
	public var accountXP: AccountXP?
	
	public init(
		totalXPRequired: Int,
		currentXP: Int,
		endDate: Date?,
		contracts: ResolvedContracts? = nil,
		accountXP: AccountXP? = nil
	) {
		self.totalXPRequired = totalXPRequired
		self.currentXP = currentXP
		self.endDate = endDate
		self.contracts = contracts
		self.accountXP = accountXP
	}
	
	public var progressFraction: Double {
		guard totalXPRequired > 0 else { return Double(0) }
		return min(Double(1), max(Double(0), Double(currentXP) / Double(totalXPRequired)))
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
	
	public struct MissionXPBreakdown {
		public var weeklyXP: Int
		public var queuedWeeklyXP: Int
		public var upcomingWeeklyXP: Int
		public var todayCheckpointsXP: Int
		public var futureDailyCheckpointsXP: Int
		
		public var totalBankedXP: Int {
			weeklyXP + queuedWeeklyXP + upcomingWeeklyXP + todayCheckpointsXP
		}
	}
	
	public var missionXPBreakdown: MissionXPBreakdown? {
		guard let contracts else { return nil }
		let weeklyXP = contracts.weeklies.reduce(0) { sum, item in
			guard !item.mission.isComplete else { return sum }
			return sum + (item.info?.xpGrant ?? 0)
		}
		let queuedWeeklyXP = (contracts.queuedUpWeeklies ?? []).reduce(0) { $0 + $1.xpGrant }
		let upcomingWeeklyXP = (contracts.futureWeeklies ?? []).reduce(0) { sum, info in
			if let endDate, let activation = info.activationDate, activation > endDate {
				return sum
			}
			return sum + info.xpGrant
		}
		let incompleteMilestones = contracts.daily.milestones.filter { !$0.isComplete }.count
		let todayCheckpointsXP = incompleteMilestones * 1_000
		let futureDailyCheckpointsXP = max(0, daysRemaining - 1) * 4_000
		return MissionXPBreakdown(
			weeklyXP: weeklyXP,
			queuedWeeklyXP: queuedWeeklyXP,
			upcomingWeeklyXP: upcomingWeeklyXP,
			todayCheckpointsXP: todayCheckpointsXP,
			futureDailyCheckpointsXP: futureDailyCheckpointsXP
		)
	}
	
	public enum PaceVerdict: Equatable {
		case completed
		case coveredByMissions
		case onTrack(projectedDate: Date)
		case behindPace(projectedDate: Date?)
		case needsMoreData
	}
	
	public struct PaceProjection {
		public var sampleCount: Int
		public var avgXPPerMatch: Int?
		public var matchesPerDay: Double?
		public var matchesLeft: Int?
		public var requiredPacePerDay: Double?
		public var verdict: PaceVerdict
	}
	
	public var paceProjection: PaceProjection {
		if remainingXP == 0 {
			return PaceProjection(
				sampleCount: 0,
				avgXPPerMatch: nil,
				matchesPerDay: nil,
				matchesLeft: 0,
				requiredPacePerDay: Double(0),
				verdict: .completed
			)
		}
		
		let recent = Array((accountXP?.history ?? []).sorted { $0.matchStart > $1.matchStart }.prefix(10))
		let sampleCount = recent.count
		
		let avgXPPerMatch: Int? = {
			guard !recent.isEmpty else { return nil }
			let totalRaw = recent.reduce(0) { sum, entry in
				let firstWin = entry.xpSources
					.filter { $0.id == "first-win-of-the-day" }
					.reduce(0) { $0 + $1.amount }
				return sum + max(0, entry.xpDelta - firstWin)
			}
			return totalRaw / recent.count
		}()
		
		let matchesPerDay: Double? = {
			guard recent.count >= 2, let oldest = recent.last?.matchStart else { return nil }
			let daysSpan = max(Double(1), Date().timeIntervalSince(oldest) / Double(86_400))
			return Double(recent.count) / daysSpan
		}()
		
		let banked = missionXPBreakdown?.totalBankedXP ?? 0
		let netRemaining = max(0, remainingXP - banked)
		
		if netRemaining == 0 {
			return PaceProjection(
				sampleCount: sampleCount,
				avgXPPerMatch: avgXPPerMatch,
				matchesPerDay: matchesPerDay,
				matchesLeft: 0,
				requiredPacePerDay: Double(0),
				verdict: .coveredByMissions
			)
		}
		
		let effectiveAvg = avgXPPerMatch ?? 4_500
		let matchesLeft: Int? = effectiveAvg > 0 ? Int(ceil(Double(netRemaining) / Double(effectiveAvg))) : nil
		let requiredPace: Double? = {
			guard let matchesLeft, daysRemaining > 0 else { return nil }
			return Double(matchesLeft) / Double(daysRemaining)
		}()
		
		let verdict: PaceVerdict = {
			guard let matchesLeft, let matchesPerDay, matchesPerDay > Double(0.05) else {
				return .needsMoreData
			}
			let daysNeeded = Double(matchesLeft) / matchesPerDay
			guard daysNeeded < Double(3_650) else { return .behindPace(projectedDate: nil) }
			let projected = Date().addingTimeInterval(daysNeeded * Double(86_400))
			if let endDate, projected > endDate {
				return .behindPace(projectedDate: projected)
			}
			return .onTrack(projectedDate: projected)
		}()
		
		return PaceProjection(
			sampleCount: sampleCount,
			avgXPPerMatch: avgXPPerMatch,
			matchesPerDay: matchesPerDay,
			matchesLeft: matchesLeft,
			requiredPacePerDay: requiredPace,
			verdict: verdict
		)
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
			(String(localized: "Competitive / Unrated"), 4500),
			(String(localized: "Swiftplay"), 1600),
			(String(localized: "Team Deathmatch"), 1000),
			(String(localized: "Spike Rush"), 1000),
			(String(localized: "Deathmatch"), 900),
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
	
	public struct Summary {
		public var progressFraction: Double
		public var remainingXP: Int
		public var daysRemaining: Int
		public var dailyXPRequired: Int
		public var missionXPBreakdown: MissionXPBreakdown?
		public var paceProjection: PaceProjection
		public var breakdowns: [ModeBreakdown]
	}
	
	public func computeSummary() -> Summary {
		let rem = remainingXP
		let days = daysRemaining
		let daily = rem > 0 ? Int(ceil(Double(rem) / Double(max(1, days)))) : 0
		let missionBreakdown = missionXPBreakdown
		let projection = computePaceProjection(
			remaining: rem,
			days: days,
			missionBreakdown: missionBreakdown
		)
		let computedBreakdowns = Self.computeBreakdowns(remaining: rem, daily: daily)
		
		return Summary(
			progressFraction: progressFraction,
			remainingXP: rem,
			daysRemaining: days,
			dailyXPRequired: daily,
			missionXPBreakdown: missionBreakdown,
			paceProjection: projection,
			breakdowns: computedBreakdowns
		)
	}
	
	private func computePaceProjection(
		remaining rem: Int,
		days: Int,
		missionBreakdown: MissionXPBreakdown?
	) -> PaceProjection {
		if rem == 0 {
			return PaceProjection(
				sampleCount: 0,
				avgXPPerMatch: nil,
				matchesPerDay: nil,
				matchesLeft: 0,
				requiredPacePerDay: Double(0),
				verdict: .completed
			)
		}
		let recent = Array((accountXP?.history ?? []).sorted { $0.matchStart > $1.matchStart }.prefix(10))
		let sampleCount = recent.count
		let avgXPPerMatch: Int? = {
			guard !recent.isEmpty else { return nil }
			let totalRaw = recent.reduce(0) { sum, entry in
				let firstWin = entry.xpSources
					.filter { $0.id == "first-win-of-the-day" }
					.reduce(0) { $0 + $1.amount }
				return sum + max(0, entry.xpDelta - firstWin)
			}
			return totalRaw / recent.count
		}()
		let matchesPerDay: Double? = {
			guard recent.count >= 2, let oldest = recent.last?.matchStart else { return nil }
			let daysSpan = max(Double(1), Date().timeIntervalSince(oldest) / Double(86_400))
			return Double(recent.count) / daysSpan
		}()
		let netRemaining = max(0, rem - (missionBreakdown?.totalBankedXP ?? 0))
		if netRemaining == 0 {
			return PaceProjection(
				sampleCount: sampleCount,
				avgXPPerMatch: avgXPPerMatch,
				matchesPerDay: matchesPerDay,
				matchesLeft: 0,
				requiredPacePerDay: Double(0),
				verdict: .coveredByMissions
			)
		}
		let effectiveAvg = avgXPPerMatch ?? 4_500
		let matchesLeft: Int? = effectiveAvg > 0 ? Int(ceil(Double(netRemaining) / Double(effectiveAvg))) : nil
		let requiredPace: Double? = {
			guard let matchesLeft, days > 0 else { return nil }
			return Double(matchesLeft) / Double(days)
		}()
		let verdict: PaceVerdict = {
			guard let matchesLeft, let matchesPerDay, matchesPerDay > Double(0.05) else { return .needsMoreData }
			let daysNeeded = Double(matchesLeft) / matchesPerDay
			guard daysNeeded < Double(3_650) else { return .behindPace(projectedDate: nil) }
			let projected = Date().addingTimeInterval(daysNeeded * Double(86_400))
			if let endDate, projected > endDate { return .behindPace(projectedDate: projected) }
			return .onTrack(projectedDate: projected)
		}()
		return PaceProjection(
			sampleCount: sampleCount,
			avgXPPerMatch: avgXPPerMatch,
			matchesPerDay: matchesPerDay,
			matchesLeft: matchesLeft,
			requiredPacePerDay: requiredPace,
			verdict: verdict
		)
	}
	
	private static func computeBreakdowns(remaining rem: Int, daily: Int) -> [ModeBreakdown] {
		let modes: [(name: String, avgXP: Int)] = [
			(String(localized: "Competitive / Unrated"), 4500),
			(String(localized: "Swiftplay"), 1600),
			(String(localized: "Team Deathmatch"), 1000),
			(String(localized: "Spike Rush"), 1000),
			(String(localized: "Deathmatch"), 900),
		]
		return modes.map { mode in
			ModeBreakdown(
				name: mode.name,
				avgXP: mode.avgXP,
				totalGamesNeeded: Int(ceil(Double(rem) / Double(mode.avgXP))),
				gamesPerDay: Double(daily) / Double(mode.avgXP)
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
			let name = Currency.ID(reward.id).flatMap { assets?.currencies[$0]?.displayNamePlural } ?? String(localized: "Radianite")
			return reward.amount > 1 ? String(localized: "\(reward.amount) \(name)") : name
		case .skin:
			return Weapon.Skin.Level.ID(reward.id).flatMap { assets?.resolveSkin($0)?.skin.displayName } ?? String(localized: "Weapon Skin")
		case .spray:
			return Spray.ID(reward.id).flatMap { assets?.sprays[$0]?.displayName } ?? String(localized: "Spray")
		case .flex:
			return Totem.ID(reward.id).flatMap { assets?.flex[$0]?.displayName } ?? String(localized: "Flex")
		case .playerCard:
			return PlayerCard.ID(reward.id).flatMap { assets?.playerCards[$0]?.displayName } ?? String(localized: "Player Card")
		case .gunBuddy:
			return Weapon.Buddy.Level.ID(reward.id).flatMap { assets?.resolveBuddy($0)?.displayName } ?? String(localized: "Gun Buddy")
		case .title:
			return PlayerTitle.ID(reward.id).flatMap { assets?.playerTitles[$0]?.displayName } ?? String(localized: "Player Title")
		default:
			return reward.type.rawValue
		}
	}
}
