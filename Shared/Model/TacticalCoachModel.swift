import ReconBoltWidgetCore
import Foundation
import SwiftUI
import ValorantAPI

struct CoachTakeaway: Identifiable, Hashable {
	enum Category: String, Hashable {
		case economy
		case duels
		case positioning
		case halves
		case impact
		case clutch
	}
	
	enum Severity: Int, Comparable, Hashable {
		case positive = 0
		case tip = 1
		case warning = 2
		
		static func < (lhs: Self, rhs: Self) -> Bool {
			lhs.rawValue < rhs.rawValue
		}
		
		var tint: Color {
			switch self {
			case .positive: return .valorantPositive
			case .tip: return .valorantBlue
			case .warning: return .valorantRed
			}
		}
		
		var iconName: String {
			switch self {
			case .positive: return "checkmark.seal.fill"
			case .tip: return "lightbulb.fill"
			case .warning: return "exclamationmark.triangle.fill"
			}
		}
		
		var label: String {
			switch self {
			case .positive: return String(localized: "STRENGTH")
			case .tip: return String(localized: "ADJUST")
			case .warning: return String(localized: "LEAK")
			}
		}
	}
	
	var id: String
	var category: Category
	var severity: Severity
	var title: String
	var detail: String
	var metricBadge: String
	var priorityScore: Double
}

struct PostMatchDebrief: Equatable {
	var summaryHeadline: String
	var takeaways: [CoachTakeaway]
	var untradedDeaths: Int
	var totalDeaths: Int
	var untradedRate: Double
	var forceBuyLeakCount: Int
	var firstBloodDiff: Int
}

// Sendable: wraps a thread-safe NSCache storing immutable value snapshots.
final class PostMatchCoachCache: @unchecked Sendable {
	static let shared = PostMatchCoachCache()
	
	private final class Box: NSObject {
		let value: PostMatchDebrief?
		init(_ value: PostMatchDebrief?) {
			self.value = value
		}
	}
	
	private let cache: NSCache<NSString, Box> = {
		let nsCache = NSCache<NSString, Box>()
		nsCache.countLimit = 24
		return nsCache
	}()
	
	private static func key(matchID: Match.ID, playerID: Player.ID) -> NSString {
		"\(matchID.description):\(playerID.description)" as NSString
	}
	
	func lookup(matchID: Match.ID, playerID: Player.ID) -> (hit: Bool, debrief: PostMatchDebrief?) {
		if let box = cache.object(forKey: Self.key(matchID: matchID, playerID: playerID)) {
			return (true, box.value)
		}
		return (false, nil)
	}
	
	func store(_ debrief: PostMatchDebrief?, matchID: Match.ID, playerID: Player.ID) {
		cache.setObject(Box(debrief), forKey: Self.key(matchID: matchID, playerID: playerID))
	}
}

enum PostMatchCoachAnalyzer {
	private struct UntradedSummary {
		var untradedTotal: Int = 0
		var totalDeaths: Int = 0
		var attackUntraded: Int = 0
		var attackDeaths: Int = 0
		var defenseUntraded: Int = 0
		var defenseDeaths: Int = 0
		
		var untradedRate: Double {
			totalDeaths > 0 ? Double(untradedTotal) / Double(totalDeaths) : Double(0)
		}
	}
	
	static func analyze(
		details: MatchDetails,
		analytics: MatchAnalytics,
		focusedPlayer: Player
	) -> PostMatchDebrief? {
		guard details.teams.count == 2,
			  !details.roundResults.isEmpty,
			  analytics.deathmatch == nil,
			  analytics.tdm == nil,
			  analytics.gauntlet == nil,
			  let stats = analytics.byPlayer[focusedPlayer.id] else {
			return nil
		}
		
		let untraded = computeUntradedSummary(details: details, focusedPlayer: focusedPlayer, stats: stats)
		let forceLeaks = countPostPistolForceLeaks(details: details, focusedPlayer: focusedPlayer, stats: stats)
		
		var candidates: [CoachTakeaway] = []
		appendTradeTakeaways(to: &candidates, untraded: untraded, stats: stats)
		appendEconomyTakeaways(
			to: &candidates,
			analytics: analytics,
			focusedPlayer: focusedPlayer,
			stats: stats,
			forceLeaks: forceLeaks
		)
		appendOpeningDuelTakeaways(to: &candidates, stats: stats)
		appendHalfSplitTakeaways(to: &candidates, stats: stats)
		appendCombatTakeaways(to: &candidates, stats: stats, comparison: analytics.lobbyComparison(for: focusedPlayer.id))
		
		var bestByCategory: [CoachTakeaway.Category: CoachTakeaway] = [:]
		for item in candidates {
			if let existing = bestByCategory[item.category], existing.priorityScore >= item.priorityScore {
				continue
			}
			bestByCategory[item.category] = item
		}
		
		let sorted = bestByCategory.values.sorted { lhs, rhs in
			if lhs.priorityScore != rhs.priorityScore {
				return lhs.priorityScore > rhs.priorityScore
			}
			return lhs.id < rhs.id
		}
		
		let picked = selectBalancedTakeaways(from: sorted)
		guard !picked.isEmpty else { return nil }
		
		let headline = buildHeadline(takeaways: picked, stats: stats)
		return PostMatchDebrief(
			summaryHeadline: headline,
			takeaways: picked,
			untradedDeaths: untraded.untradedTotal,
			totalDeaths: untraded.totalDeaths,
			untradedRate: untraded.untradedRate,
			forceBuyLeakCount: forceLeaks,
			firstBloodDiff: stats.firstBloods - stats.firstDeaths
		)
	}
	
	private static func selectBalancedTakeaways(from sorted: [CoachTakeaway]) -> [CoachTakeaway] {
		let topIssues = sorted.filter { $0.severity != .positive }
		let topPositive = sorted.first { $0.severity == .positive }
		if topIssues.count >= 2, let positive = topPositive, !sorted.prefix(3).contains(positive) {
			return Array(topIssues.prefix(2)) + [positive]
		}
		return Array(sorted.prefix(3))
	}
	
	private static func buildHeadline(
		takeaways: [CoachTakeaway],
		stats: MatchAnalytics.PlayerMatchAnalytics
	) -> String {
		let warningCount = takeaways.count { $0.severity == .warning }
		if warningCount >= 2 {
			return String(localized: "\(warningCount) Key Leaks Found")
		}
		if warningCount == 1 {
			return String(localized: "1 Priority Fix")
		}
		if stats.performanceScore >= 320 {
			return String(localized: "Strong Tactical Form")
		}
		return String(localized: "Solid Fundamentals")
	}
	
	private static func computeUntradedSummary(
		details: MatchDetails,
		focusedPlayer: Player,
		stats: MatchAnalytics.PlayerMatchAnalytics
	) -> UntradedSummary {
		let teammates = Set(
			details.players
				.filter { $0.teamID == focusedPlayer.teamID && $0.id != focusedPlayer.id }
				.map(\.id)
		)
		let attackByRound = Dictionary(uniqueKeysWithValues: stats.roundEntries.map { ($0.roundNumber, $0.isAttack) })
		var summary = UntradedSummary()
		
		for round in details.roundResults {
			let roundKills = round.playerStats.flatMap(\.kills)
			guard let deathEvent = roundKills.first(where: { $0.victim == focusedPlayer.id }) else {
				continue
			}
			summary.totalDeaths += 1
			let isAttack = attackByRound[round.number] ?? true
			if isAttack { summary.attackDeaths += 1 } else { summary.defenseDeaths += 1 }
			
			let wasTraded: Bool = {
				guard let killerID = deathEvent.killer else { return false }
				return roundKills.contains { kill in
					guard let trader = kill.killer, teammates.contains(trader) else { return false }
					let elapsed = kill.roundTimeMillis - deathEvent.roundTimeMillis
					return kill.victim == killerID && elapsed >= 0 && elapsed <= 5_000
				}
			}()
			
			if !wasTraded {
				summary.untradedTotal += 1
				if isAttack { summary.attackUntraded += 1 } else { summary.defenseUntraded += 1 }
			}
		}
		return summary
	}
	
	private static func countPostPistolForceLeaks(
		details: MatchDetails,
		focusedPlayer: Player,
		stats: MatchAnalytics.PlayerMatchAnalytics
	) -> Int {
		let entriesByRound = Dictionary(uniqueKeysWithValues: stats.roundEntries.map { ($0.roundNumber, $0) })
		let roundsByNumber = Dictionary(uniqueKeysWithValues: details.roundResults.map { ($0.number, $0) })
		var leaks = 0
		
		for pistolNumber in [0, 12] {
			guard let pistolRound = roundsByNumber[pistolNumber],
				  pistolRound.winningTeam != focusedPlayer.teamID,
				  let followUp = entriesByRound[pistolNumber + 1],
				  !followUp.won,
				  followUp.spent >= 1_600 || followUp.loadoutValue >= 1_800,
				  let thirdRound = entriesByRound[pistolNumber + 2],
				  thirdRound.loadoutValue < 3_900 else {
				continue
			}
			leaks += 1
		}
		return leaks
	}
	
	private static func appendTradeTakeaways(
		to output: inout [CoachTakeaway],
		untraded: UntradedSummary,
		stats: MatchAnalytics.PlayerMatchAnalytics
	) {
		if untraded.totalDeaths >= 7 && untraded.untradedRate >= Double(0.62) {
			let pct = Int((untraded.untradedRate * Double(100)).rounded())
			let sideHint: String
			if untraded.defenseDeaths >= 4
				&& Double(untraded.defenseUntraded) / Double(untraded.defenseDeaths) >= Double(0.65) {
				sideHint = String(localized: "mostly on Defense — hold crossfires or fall back after contact.")
			} else if untraded.attackDeaths >= 4
				&& Double(untraded.attackUntraded) / Double(untraded.attackDeaths) >= Double(0.65) {
				sideHint = String(localized: "mostly on Attack — sync entries with a teammate's flash or swing.")
			} else {
				sideHint = String(localized: "try anchoring closer to a teammate for immediate trade potential.")
			}
			output.append(CoachTakeaway(
				id: "untraded_deaths",
				category: .positioning,
				severity: .warning,
				title: String(localized: "Too Many Untraded Deaths"),
				detail: String(localized: "\(untraded.untradedTotal) of \(untraded.totalDeaths) deaths (\(pct)%) went untraded, \(sideHint)"),
				metricBadge: String(localized: "\(pct)% UNTRADED"),
				priorityScore: Double(78) + untraded.untradedRate * Double(20)
			))
		} else if stats.kastPercent >= Double(76) && stats.trades >= 3 {
			let kast = Int(stats.kastPercent.rounded())
			output.append(CoachTakeaway(
				id: "high_kast_impact",
				category: .positioning,
				severity: .positive,
				title: String(localized: "Consistent Teamplay & Trades"),
				detail: String(localized: "You contributed KAST in \(kast)% of rounds with \(stats.trades) trade kills."),
				metricBadge: String(localized: "\(kast)% KAST"),
				priorityScore: Double(68)
			))
		}
	}
	
	private static func appendEconomyTakeaways(
		to output: inout [CoachTakeaway],
		analytics: MatchAnalytics,
		focusedPlayer: Player,
		stats: MatchAnalytics.PlayerMatchAnalytics,
		forceLeaks: Int
	) {
		if forceLeaks > 0 {
			let label = forceLeaks == 1
				? String(localized: "post-pistol force")
				: String(localized: "\(forceLeaks) post-pistol forces")
			output.append(CoachTakeaway(
				id: "post_pistol_force",
				category: .economy,
				severity: .warning,
				title: String(localized: "Post-Pistol Force Leak"),
				detail: String(localized: "Lost \(label) after dropping pistol, delaying your Round 3/15 full rifle buy."),
				metricBadge: String(localized: "\(forceLeaks)× LEAK"),
				priorityScore: Double(88) + Double(forceLeaks * 6)
			))
		}
		
		guard let econ = analytics.economyAnalytics(for: focusedPlayer.teamID),
			  let playerEcon = econ.playerComparisons[focusedPlayer.id] else {
			return
		}
		
		if econ.advantageLost >= 2 && econ.advantageTotal >= 4 {
			output.append(CoachTakeaway(
				id: "advantage_rounds_lost",
				category: .economy,
				severity: .warning,
				title: String(localized: "Thrown Buy-Advantage Rounds"),
				detail: String(localized: "Your team lost \(econ.advantageLost) of \(econ.advantageTotal) rounds with a clear loadout advantage."),
				metricBadge: String(localized: "\(econ.advantageLost) THROWN"),
				priorityScore: Double(80)
			))
		} else if stats.roundsPlayed >= 12 && playerEcon.otherAvgSpend > Double(0)
			&& playerEcon.playerDmgPer1kSpent < playerEcon.otherDmgPer1kSpent * Double(0.76) {
			let mine = Int(playerEcon.playerDmgPer1kSpent.rounded())
			let lobby = Int(playerEcon.otherDmgPer1kSpent.rounded())
			output.append(CoachTakeaway(
				id: "credit_efficiency_low",
				category: .economy,
				severity: .tip,
				title: String(localized: "Low Credit-to-Damage Return"),
				detail: String(localized: "Dealt \(mine) DMG per 1k credits spent vs \(lobby) lobby avg — preserve rifles on save rounds."),
				metricBadge: String(localized: "\(mine) DMG/1K"),
				priorityScore: Double(72)
			))
		} else if stats.roundsPlayed >= 12 && playerEcon.playerDiedHolding >= Double(1_450) {
			let banked = Int(playerEcon.playerDiedHolding.rounded())
			output.append(CoachTakeaway(
				id: "died_holding_credits",
				category: .economy,
				severity: .tip,
				title: String(localized: "Unspent Utility & Shield Value"),
				detail: String(localized: "Averaged \(banked) credits left unspent when eliminated — commit light/heavy shields on buy rounds."),
				metricBadge: String(localized: "\(banked) BANKED"),
				priorityScore: Double(66)
			))
		}
	}
	
	private static func appendOpeningDuelTakeaways(
		to output: inout [CoachTakeaway],
		stats: MatchAnalytics.PlayerMatchAnalytics
	) {
		let diff = stats.firstBloods - stats.firstDeaths
		if stats.firstDeaths >= 4 && diff <= -2 {
			output.append(CoachTakeaway(
				id: "opening_deaths",
				category: .duels,
				severity: .warning,
				title: String(localized: "Early Opening-Duel Risk"),
				detail: String(localized: "Died first \(stats.firstDeaths) times vs \(stats.firstBloods) First Bloods — vary timings or wait for recon."),
				metricBadge: String(localized: "\(stats.firstBloods)FB / \(stats.firstDeaths)FD"),
				priorityScore: Double(84) + Double(abs(diff) * 3)
			))
		} else if stats.firstBloods >= 4 && diff >= 2 {
			output.append(CoachTakeaway(
				id: "opening_impact",
				category: .duels,
				severity: .positive,
				title: String(localized: "Dominant Opening Duels"),
				detail: String(localized: "Created early 5v4 advantages with \(stats.firstBloods) First Bloods (only \(stats.firstDeaths) first deaths)."),
				metricBadge: String(localized: "+\(diff) FB DIFF"),
				priorityScore: Double(76) + Double(diff * 2)
			))
		}
	}
	
	private static func appendHalfSplitTakeaways(
		to output: inout [CoachTakeaway],
		stats: MatchAnalytics.PlayerMatchAnalytics
	) {
		let atk = stats.attackHalf
		let def = stats.defenseHalf
		guard atk.roundsPlayed >= 4, def.roundsPlayed >= 4 else { return }
		
		let atkWR = Double(atk.roundsWon) / Double(atk.roundsPlayed)
		let defWR = Double(def.roundsWon) / Double(def.roundsPlayed)
		let atkKD = atk.deaths > 0 ? Double(atk.kills) / Double(atk.deaths) : Double(atk.kills)
		let defKD = def.deaths > 0 ? Double(def.kills) / Double(def.deaths) : Double(def.kills)
		let wrGap = abs(atkWR - defWR)
		let kdGap = abs(atkKD - defKD)
		
		guard wrGap >= Double(0.30) || kdGap >= Double(0.55) else { return }
		let weakerSide = (atkWR < defWR || (wrGap < Double(0.15) && atkKD < defKD))
			? String(localized: "Attack")
			: String(localized: "Defense")
		let atkPct = Int((atkWR * Double(100)).rounded())
		let defPct = Int((defWR * Double(100)).rounded())
		let atkKDStr = String(format: "%.2f", atkKD)
		let defKDStr = String(format: "%.2f", defKD)
		output.append(CoachTakeaway(
			id: "half_split_gap",
			category: .halves,
			severity: .tip,
			title: String(localized: "\(weakerSide) Side Drop-Off"),
			detail: String(localized: "Attack \(atkPct)% WR (\(atkKDStr) K/D) vs Defense \(defPct)% WR (\(defKDStr) K/D)."),
			metricBadge: "\(atkPct)% / \(defPct)%",
			priorityScore: Double(70) + wrGap * Double(25)
		))
	}
	
	private static func appendCombatTakeaways(
		to output: inout [CoachTakeaway],
		stats: MatchAnalytics.PlayerMatchAnalytics,
		comparison: MatchAnalytics.LobbyComparison?
	) {
		if stats.clutchesWon >= 2 {
			output.append(CoachTakeaway(
				id: "clutch_conversion",
				category: .clutch,
				severity: .positive,
				title: String(localized: "Ice-Cold Clutch Conversion"),
				detail: String(localized: "Closed out \(stats.clutchesWon) clutch situations to swing key late rounds."),
				metricBadge: String(localized: "\(stats.clutchesWon) CLUTCHES"),
				priorityScore: Double(74)
			))
		}
		if let comparison, stats.adr >= comparison.avgADR * Double(1.22) && stats.adr >= Double(165) {
			let adrVal = Int(stats.adr.rounded())
			let lobbyVal = Int(comparison.avgADR.rounded())
			let delta = adrVal - lobbyVal
			output.append(CoachTakeaway(
				id: "high_adr_output",
				category: .impact,
				severity: .positive,
				title: String(localized: "High Round-to-Round Damage"),
				detail: String(localized: "Averaged \(adrVal) ADR — \(delta) above the lobby average (\(lobbyVal))."),
				metricBadge: String(localized: "\(adrVal) ADR"),
				priorityScore: Double(69)
			))
		} else if stats.roundsPlayed >= 10 && stats.kastPercent < Double(60) {
			let kast = Int(stats.kastPercent.rounded())
			output.append(CoachTakeaway(
				id: "low_kast_consistency",
				category: .impact,
				severity: .tip,
				title: String(localized: "Round Consistency Gap"),
				detail: String(localized: "KAST dipped to \(kast)% — prioritize surviving or trading utility when outnumbered."),
				metricBadge: String(localized: "\(kast)% KAST"),
				priorityScore: Double(71)
			))
		}
	}
}
