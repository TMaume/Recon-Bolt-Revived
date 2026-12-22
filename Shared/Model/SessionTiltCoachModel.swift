import ReconBoltWidgetCore
import Foundation
import SwiftUI
import ValorantAPI

struct TiltSignal: Identifiable, Hashable {
	var id: String
	var title: String
	var detail: String
	var icon: String
	var tint: Color
	var weight: Int
}

struct TiltFatigueReport: Equatable {
	enum RiskLevel: Int, Comparable, Hashable {
		case fresh = 0
		case watch = 1
		case high = 2
		
		static func < (lhs: Self, rhs: Self) -> Bool {
			lhs.rawValue < rhs.rawValue
		}
		
		var label: String {
			switch self {
			case .fresh: return String(localized: "Locked In")
			case .watch: return String(localized: "Watch Fatigue")
			case .high: return String(localized: "Take a Break")
			}
		}
		
		var tint: Color {
			switch self {
			case .fresh: return .valorantPositive
			case .watch: return .orange
			case .high: return .valorantRed
			}
		}
		
		var iconName: String {
			switch self {
			case .fresh: return "bolt.heart.fill"
			case .watch: return "exclamationmark.circle.fill"
			case .high: return "hand.raised.fill"
			}
		}
	}
	
	var riskLevel: RiskLevel
	var headline: String
	var recommendation: String
	var signals: [TiltSignal]
	var positiveHighlights: [TiltSignal] = []
	var currentLossStreak: Int
	var earlyACS: Int?
	var lateACS: Int?
	var earlyHS: Double?
	var lateHS: Double?
	var dropoffGameIndex: Int?
}

enum TiltFatigueAnalyzer {
	struct MatchPerf {
		var won: Bool?
		var kills: Int
		var deaths: Int
		var rounds: Int
		var acs: Double
		var hsPercent: Double
		var startHour: Int
		var agentID: Agent.ID?
		var roundMargin: Int
		var wasOvertime: Bool
		var deathsPerRound: Double
	}
	
	struct GameBucket {
		var wins: Int = 0
		var decided: Int = 0
	}
	
	struct BaselineStats {
		var byGameNumber: [Int: GameBucket] = [:]
		var dayWins: Int = 0
		var dayDecided: Int = 0
		var nightWins: Int = 0
		var nightDecided: Int = 0
		
		var dayWinRate: Double? {
			dayDecided >= 4 ? Double(dayWins) * Double(100) / Double(dayDecided) : nil
		}
		
		var nightWinRate: Double? {
			nightDecided >= 4 ? Double(nightWins) * Double(100) / Double(nightDecided) : nil
		}
	}
	
	static func analyzeAll(sessions: [PlaySession], userID: User.ID) -> [Date: TiltFatigueReport] {
		analyzeAll(sessions: sessions, userIDs: [userID])
	}
	
	static func analyzeAll(sessions: [PlaySession], userIDs: Set<User.ID>) -> [Date: TiltFatigueReport] {
		guard !sessions.isEmpty else { return [:] }
		let calendar = Calendar.current
		
		var chronoBySessionID: [Date: [MatchPerf]] = Dictionary(minimumCapacity: sessions.count)
		var baseline = BaselineStats()
		
		for session in sessions {
			let chronological = session.items.reversed().map {
				extractMatchPerf(from: $0, userIDs: userIDs, calendar: calendar)
			}
			chronoBySessionID[session.id] = chronological
			accumulateBaseline(&baseline, chronological: chronological)
		}
		
		let cliff = personalDropoffCliff(from: baseline)
		var reports: [Date: TiltFatigueReport] = Dictionary(minimumCapacity: sessions.count)
		for session in sessions {
			let chronological = chronoBySessionID[session.id] ?? []
			reports[session.id] = buildReport(
				session: session,
				chronological: chronological,
				baseline: baseline,
				cliff: cliff
			)
		}
		return reports
	}
	
	private static func extractMatchPerf(
		from item: SessionMatchItem,
		userIDs: Set<User.ID>,
		calendar: Calendar
	) -> MatchPerf {
		let match = item.details
		let player = match.players.first(where: { userIDs.contains($0.id) })
		let subjectID = player?.id
		let won: Bool? = {
			guard let player, let winner = match.teams.first(where: \.won) else { return nil }
			return winner.id == player.teamID
		}()
		let myTeamRounds = match.teams.first(where: { $0.id == player?.teamID })?.roundsWon ?? 0
		let enemyTeamRounds = match.teams.filter { $0.id != player?.teamID }.map(\.roundsWon).max() ?? 0
		let roundMargin = abs(myTeamRounds - enemyTeamRounds)
		let stats = player?.stats
		let kills = stats?.kills ?? 0
		let deaths = stats?.deaths ?? 0
		let rounds = max(1, stats?.roundsPlayed ?? match.roundResults.count)
		let acs = Double(stats?.score ?? 0) / Double(rounds)
		let deathsPerRound = Double(deaths) / Double(rounds)
		
		var headshots = 0
		var totalHits = 0
		if let subjectID {
			for round in match.roundResults {
				guard let ps = round.stats(for: subjectID) else { continue }
				for dmg in ps.damageDealt {
					headshots += dmg.headshots
					totalHits += dmg.headshots + dmg.bodyshots + dmg.legshots
				}
			}
		}
		let hsPercent = totalHits > 0 ? Double(headshots) * Double(100) / Double(totalHits) : Double(0)
		let startHour = calendar.component(.hour, from: match.matchInfo.gameStart)
		
		return MatchPerf(
			won: won,
			kills: kills,
			deaths: deaths,
			rounds: rounds,
			acs: acs,
			hsPercent: hsPercent,
			startHour: startHour,
			agentID: player?.agentID,
			roundMargin: roundMargin,
			wasOvertime: rounds > 24,
			deathsPerRound: deathsPerRound
		)
	}
	
	private static func accumulateBaseline(_ baseline: inout BaselineStats, chronological: [MatchPerf]) {
		for (index, perf) in chronological.enumerated() {
			guard let won = perf.won else { continue }
			let winInt = won ? 1 : 0
			let gameNumber = min(index + 1, 8)
			
			baseline.byGameNumber[gameNumber, default: GameBucket()].decided += 1
			baseline.byGameNumber[gameNumber, default: GameBucket()].wins += winInt
			
			if isLateNightHour(perf.startHour) {
				baseline.nightDecided += 1
				baseline.nightWins += winInt
			} else {
				baseline.dayDecided += 1
				baseline.dayWins += winInt
			}
		}
	}
	
	private static func personalDropoffCliff(
		from baseline: BaselineStats
	) -> (gameIndex: Int, earlyWR: Double, tailWR: Double)? {
		for idx in 3...8 {
			var earlyWins = 0
			var earlyDecided = 0
			var tailWins = 0
			var tailDecided = 0
			for (num, bucket) in baseline.byGameNumber {
				if num < idx {
					earlyWins += bucket.wins
					earlyDecided += bucket.decided
				} else {
					tailWins += bucket.wins
					tailDecided += bucket.decided
				}
			}
			guard earlyDecided >= 5, tailDecided >= 4 else { continue }
			let earlyWR = Double(earlyWins) * Double(100) / Double(earlyDecided)
			let tailWR = Double(tailWins) * Double(100) / Double(tailDecided)
			guard earlyWR - tailWR >= Double(15) else { continue }
			if let bucketAtN = baseline.byGameNumber[idx], bucketAtN.decided >= 2 {
				let atNWR = Double(bucketAtN.wins) * Double(100) / Double(bucketAtN.decided)
				if atNWR >= earlyWR - Double(5) {
					continue
				}
			}
			return (idx, earlyWR, tailWR)
		}
		return nil
	}
}

extension TiltFatigueAnalyzer {
	private struct DropoffCliff {
		var gameIndex: Int
		var earlyWR: Double
		var tailWR: Double
	}
	
	private static func buildReport(
		session: PlaySession,
		chronological: [MatchPerf],
		baseline: BaselineStats,
		cliff rawCliff: (gameIndex: Int, earlyWR: Double, tailWR: Double)?
	) -> TiltFatigueReport {
		let cliff = rawCliff.map { DropoffCliff(gameIndex: $0.gameIndex, earlyWR: $0.earlyWR, tailWR: $0.tailWR) }
		var lossStreak = 0
		for perf in chronological.reversed() {
			guard perf.won == false else { break }
			lossStreak += 1
		}
		
		var signals: [TiltSignal] = []
		appendStreakSignal(lossStreak: lossStreak, matchCount: chronological.count, signals: &signals)
		let split = computeSplitSignals(chronological: chronological, signals: &signals)
		let dropoffIndex = appendAdaptiveSignals(
			session: session,
			chronological: chronological,
			baseline: baseline,
			cliff: cliff,
			signals: &signals
		)
		let positive = computePositiveHighlights(chronological: chronological, split: split)
		
		let totalWeight = signals.reduce(0) { $0 + $1.weight }
		let riskLevel: TiltFatigueReport.RiskLevel = {
			if totalWeight >= 4 || lossStreak >= 3 { return .high }
			if totalWeight >= 2 { return .watch }
			return .fresh
		}()
		
		let (headline, recommendation) = resolveCopy(
			riskLevel: riskLevel,
			lossStreak: lossStreak,
			dropoffIndex: dropoffIndex
		)
		
		return TiltFatigueReport(
			riskLevel: riskLevel,
			headline: headline,
			recommendation: recommendation,
			signals: signals,
			positiveHighlights: positive,
			currentLossStreak: lossStreak,
			earlyACS: split.earlyACS,
			lateACS: split.lateACS,
			earlyHS: split.earlyHS,
			lateHS: split.lateHS,
			dropoffGameIndex: dropoffIndex
		)
	}
	
	private static func appendStreakSignal(lossStreak: Int, matchCount: Int, signals: inout [TiltSignal]) {
		if lossStreak >= 3 {
			signals.append(TiltSignal(
				id: "loss_streak",
				title: String(localized: "\(lossStreak)-Game Losing Streak"),
				detail: String(localized: "Momentum has stalled across your last \(lossStreak) matches — reset before re-queuing."),
				icon: "flame.fill",
				tint: .valorantRed,
				weight: 3
			))
		} else if lossStreak == 2 && matchCount >= 3 {
			signals.append(TiltSignal(
				id: "mini_slump",
				title: String(localized: "Back-to-Back Losses"),
				detail: String(localized: "2 consecutive losses at the end of this session."),
				icon: "arrow.down.right.circle.fill",
				tint: .orange,
				weight: 1
			))
		}
	}
	
	private static func computeSplitSignals(
		chronological: [MatchPerf],
		signals: inout [TiltSignal]
	) -> (earlyACS: Int?, lateACS: Int?, earlyHS: Double?, lateHS: Double?) {
		guard chronological.count >= 3 else { return (nil, nil, nil, nil) }
		let mid = chronological.count / 2
		let earlySlice = Array(chronological.prefix(mid))
		let lateSlice = Array(chronological.suffix(chronological.count - mid))
		
		let earlyACSVal = earlySlice.map(\.acs).reduce(Double(0), +) / Double(earlySlice.count)
		let lateACSVal = lateSlice.map(\.acs).reduce(Double(0), +) / Double(lateSlice.count)
		let earlyHSVal = earlySlice.map(\.hsPercent).reduce(Double(0), +) / Double(earlySlice.count)
		let lateHSVal = lateSlice.map(\.hsPercent).reduce(Double(0), +) / Double(lateSlice.count)
		
		let acsDropPct = earlyACSVal > Double(0) ? (earlyACSVal - lateACSVal) / earlyACSVal : Double(0)
		let hsDropPts = earlyHSVal - lateHSVal
		if acsDropPct >= Double(0.14) || hsDropPts >= Double(4.5) {
			let earlyA = Int(earlyACSVal.rounded())
			let lateA = Int(lateACSVal.rounded())
			let earlyH = Int(earlyHSVal.rounded())
			let lateH = Int(lateHSVal.rounded())
			signals.append(TiltSignal(
				id: "mechanical_decay",
				title: String(localized: "Aim & Impact Decay"),
				detail: String(localized: "Later games dipped from \(earlyA) → \(lateA) ACS (\(earlyH)% → \(lateH)% HS)."),
				icon: "chart.line.downtrend.xyaxis",
				tint: acsDropPct >= Double(0.22) ? .valorantRed : .orange,
				weight: acsDropPct >= Double(0.22) ? 2 : 1
			))
		}
		
		let earlyDPR = earlySlice.map(\.deathsPerRound).reduce(Double(0), +) / Double(earlySlice.count)
		let lateDPR = lateSlice.map(\.deathsPerRound).reduce(Double(0), +) / Double(lateSlice.count)
		if earlyDPR > Double(0), lateDPR >= earlyDPR * Double(1.22), lateDPR >= Double(0.72) {
			let earlyDPRStr = String(format: "%.2f", earlyDPR)
			let lateDPRStr = String(format: "%.2f", lateDPR)
			signals.append(TiltSignal(
				id: "death_spike",
				title: String(localized: "Death Rate Spike"),
				detail: String(localized: "Deaths per round climbed from \(earlyDPRStr) → \(lateDPRStr) later on."),
				icon: "exclamationmark.shield.fill",
				tint: .orange,
				weight: 1
			))
		}
		
		return (Int(earlyACSVal.rounded()), Int(lateACSVal.rounded()), earlyHSVal, lateHSVal)
	}
	
	private static func appendAdaptiveSignals(
		session: PlaySession,
		chronological: [MatchPerf],
		baseline: BaselineStats,
		cliff: DropoffCliff?,
		signals: inout [TiltSignal]
	) -> Int? {
		var dropoffIndex: Int?
		if let cliff, chronological.count >= cliff.gameIndex {
			dropoffIndex = cliff.gameIndex
			let earlyWR = Int(cliff.earlyWR.rounded())
			let tailWR = Int(cliff.tailWR.rounded())
			let prevGame = cliff.gameIndex - 1
			signals.append(TiltSignal(
				id: "historical_dropoff",
				title: String(localized: "Game \(cliff.gameIndex)+ Win Rate Drop"),
				detail: String(localized: "Your WR shifts from \(earlyWR)% (G1–\(prevGame)) to \(tailWR)% from game #\(cliff.gameIndex) onward."),
				icon: "gauge.with.dots.needle.33percent",
				tint: .valorantRed,
				weight: 2
			))
		}
		
		let endsLate = chronological.last.map { isLateNightHour($0.startHour) } ?? false
		if endsLate, let dayWR = baseline.dayWinRate, let nightWR = baseline.nightWinRate, dayWR - nightWR >= Double(12) {
			let dayPct = Int(dayWR.rounded())
			let nightPct = Int(nightWR.rounded())
			signals.append(TiltSignal(
				id: "late_night_dip",
				title: String(localized: "Late-Night Queue Dip"),
				detail: String(localized: "Win rate drops from \(dayPct)% (daytime) to \(nightPct)% after 23:00."),
				icon: "moon.zzz.fill",
				tint: .orange,
				weight: 2
			))
		}
		
		let closeLosses = chronological.count { $0.won == false && ($0.roundMargin <= 2 || $0.wasOvertime) }
		if closeLosses >= 2 {
			signals.append(TiltSignal(
				id: "close_loss_drain",
				title: String(localized: "Close-Game Mental Drain"),
				detail: String(localized: "\(closeLosses) razor-thin defeats (OT / ≤2 rounds) — those drain focus faster than stomps."),
				icon: "heart.text.square.fill",
				tint: .orange,
				weight: 1
			))
		}
		
		let distinctAgents = Set(chronological.compactMap(\.agentID)).count
		let decidedCount = chronological.count { $0.won != nil }
		let winCount = chronological.count { $0.won == true }
		let sessionWR = decidedCount > 0 ? Double(winCount) * Double(100) / Double(decidedCount) : Double(100)
		if distinctAgents >= 4 && sessionWR < Double(50) {
			signals.append(TiltSignal(
				id: "agent_hopping",
				title: String(localized: "Role / Agent Hopping"),
				detail: String(localized: "\(distinctAgents) different agents played while below 50% WR — locking 1–2 comfort picks helps reset."),
				icon: "arrow.triangle.branch",
				tint: .orange,
				weight: 1
			))
		}
		
		if chronological.count >= 2, let first = chronological.first {
			let rest = Array(chronological.dropFirst())
			let restACS = rest.map(\.acs).reduce(Double(0), +) / Double(rest.count)
			if restACS >= Double(180), first.acs <= restACS * Double(0.72) {
				let firstACS = Int(first.acs.rounded())
				let restACSInt = Int(restACS.rounded())
				signals.append(TiltSignal(
					id: "cold_start",
					title: String(localized: "Cold Opener"),
					detail: String(localized: "Game #1 (\(firstACS) ACS) lagged behind your warmed-up average (\(restACSInt) ACS)."),
					icon: "thermometer.snowflake",
					tint: .valorantBlue,
					weight: 1
				))
			}
		}
		
		let volumeThreshold = max(5, cliff?.gameIndex ?? 5)
		let duration = session.endTime.timeIntervalSince(session.startTime)
		if chronological.count >= volumeThreshold || duration >= Double(3.5 * 3600) {
			let hours = String(format: "%.1f", duration / Double(3600))
			signals.append(TiltSignal(
				id: "session_volume",
				title: String(localized: "Extended Session Load"),
				detail: String(localized: "\(chronological.count) matches over \(hours)h — focus naturally fades without a break."),
				icon: "clock.badge.exclamationmark.fill",
				tint: .orange,
				weight: 1
			))
		}
		return dropoffIndex
	}
	
	private static func computePositiveHighlights(
		chronological: [MatchPerf],
		split: (earlyACS: Int?, lateACS: Int?, earlyHS: Double?, lateHS: Double?)
	) -> [TiltSignal] {
		var highlights: [TiltSignal] = []
		var winStreak = 0
		for perf in chronological.reversed() {
			guard perf.won == true else { break }
			winStreak += 1
		}
		if winStreak >= 3 {
			highlights.append(TiltSignal(
				id: "win_streak",
				title: String(localized: "\(winStreak)-Game Win Streak"),
				detail: String(localized: "Riding strong momentum across your last \(winStreak) matches."),
				icon: "flame.fill",
				tint: .valorantPositive,
				weight: 0
			))
		}
		if let earlyACS = split.earlyACS, let lateACS = split.lateACS, lateACS >= earlyACS + 28 {
			let delta = lateACS - earlyACS
			highlights.append(TiltSignal(
				id: "heating_up",
				title: String(localized: "Heating Up (+\(delta) ACS)"),
				detail: String(localized: "Your impact ramped up from \(earlyACS) → \(lateACS) ACS as the session progressed."),
				icon: "arrow.up.right.circle.fill",
				tint: .valorantPositive,
				weight: 0
			))
		}
		let closeWins = chronological.count { $0.won == true && ($0.roundMargin <= 2 || $0.wasOvertime) }
		if closeWins >= 2 {
			highlights.append(TiltSignal(
				id: "clutch_composure",
				title: String(localized: "Clutch Composure"),
				detail: String(localized: "Closed out \(closeWins) tight OT or ≤2-round finishes."),
				icon: "checkmark.seal.fill",
				tint: .valorantPositive,
				weight: 0
			))
		}
		if chronological.count >= 3 {
			let totalKills = chronological.map(\.kills).reduce(0, +)
			let totalDeaths = max(1, chronological.map(\.deaths).reduce(0, +))
			let maxDPR = chronological.map(\.deathsPerRound).max() ?? Double(1)
			let kd = Double(totalKills) / Double(totalDeaths)
			if maxDPR <= Double(0.65) && kd >= Double(1.15) {
				let kdStr = String(format: "%.2f", kd)
				highlights.append(TiltSignal(
					id: "disciplined_anchor",
					title: String(localized: "Disciplined Positioning"),
					detail: String(localized: "Kept deaths low (≤0.65/round) with \(kdStr) K/D all session."),
					icon: "shield.checkered",
					tint: .valorantPositive,
					weight: 0
				))
			}
		}
		return highlights
	}
	
	private static func resolveCopy(
		riskLevel: TiltFatigueReport.RiskLevel,
		lossStreak: Int,
		dropoffIndex: Int?
	) -> (String, String) {
		switch riskLevel {
		case .high:
			if lossStreak >= 3 {
				return (
					String(localized: "Tilt Risk Detected"),
					String(localized: "Stop queuing ranked for 20+ mins or end on a Deathmatch reset to protect your RR.")
				)
			}
			return (
				String(localized: "Fatigue Limit Reached"),
				String(localized: "Performance signals are trending down — bank your form and take a breather before queuing.")
			)
		case .watch:
			if let dropoffIndex {
				return (
					String(localized: "Approaching Drop-Off Zone"),
					String(localized: "You hit your typical drop-off point (#\(dropoffIndex)+ games) — keep next queue intentional.")
				)
			}
			return (
				String(localized: "Mild Fatigue Signals"),
				String(localized: "Small dip in recent sharpness. Hydrate, reset your posture, or play one swiftplay.")
			)
		case .fresh:
			return (
				String(localized: "All Good — Sharp Form"),
				String(localized: "Everything looks great across this session — no fatigue or tilt signs detected.")
			)
		}
	}
	
	private static func isLateNightHour(_ hour: Int) -> Bool {
		hour >= 23 || hour < 5
	}
}
