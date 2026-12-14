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
			case .fresh: return "Locked In"
			case .watch: return "Watch Fatigue"
			case .high: return "Take a Break"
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
	var currentLossStreak: Int
	var earlyACS: Int?
	var lateACS: Int?
	var earlyHS: Double?
	var lateHS: Double?
	var dropoffGameIndex: Int?
}

enum TiltFatigueAnalyzer {
	private struct MatchPerf {
		var won: Bool?
		var kills: Int
		var deaths: Int
		var acs: Double
		var hsPercent: Double
		var startHour: Int
	}
	
	private struct BaselineStats {
		var earlyWins: Int = 0
		var earlyDecided: Int = 0
		var game3Wins: Int = 0
		var game3Decided: Int = 0
		var lateWins: Int = 0
		var lateDecided: Int = 0
		var dayWins: Int = 0
		var dayDecided: Int = 0
		var nightWins: Int = 0
		var nightDecided: Int = 0
		
		var earlyWinRate: Double? {
			earlyDecided >= 4 ? Double(earlyWins) * Double(100) / Double(earlyDecided) : nil
		}
		
		var game3WinRate: Double? {
			game3Decided >= 4 ? Double(game3Wins) * Double(100) / Double(game3Decided) : nil
		}
		
		var lateGameWinRate: Double? {
			lateDecided >= 4 ? Double(lateWins) * Double(100) / Double(lateDecided) : nil
		}
		
		var dayWinRate: Double? {
			dayDecided >= 4 ? Double(dayWins) * Double(100) / Double(dayDecided) : nil
		}
		
		var nightWinRate: Double? {
			nightDecided >= 4 ? Double(nightWins) * Double(100) / Double(nightDecided) : nil
		}
	}
	
	static func analyzeAll(sessions: [PlaySession], userID: User.ID) -> [Date: TiltFatigueReport] {
		guard !sessions.isEmpty else { return [:] }
		let calendar = Calendar.current
		
		// Extract lightweight metrics once per session in chronological order (session.items is newest-first).
		var chronoBySessionID: [Date: [MatchPerf]] = Dictionary(minimumCapacity: sessions.count)
		var baseline = BaselineStats()
		
		for session in sessions {
			let chronological = session.items.reversed().map { extractMatchPerf(from: $0, userID: userID, calendar: calendar) }
			chronoBySessionID[session.id] = chronological
			accumulateBaseline(&baseline, chronological: chronological)
		}
		
		var reports: [Date: TiltFatigueReport] = Dictionary(minimumCapacity: sessions.count)
		for session in sessions {
			let chronological = chronoBySessionID[session.id] ?? []
			reports[session.id] = buildReport(session: session, chronological: chronological, baseline: baseline)
		}
		return reports
	}
	
	private static func extractMatchPerf(
		from item: SessionMatchItem,
		userID: User.ID,
		calendar: Calendar
	) -> MatchPerf {
		let match = item.details
		let player = match.players.firstElement(withID: userID)
		let won: Bool? = {
			guard let player, let winner = match.teams.first(where: \.won) else { return nil }
			return winner.id == player.teamID
		}()
		let stats = player?.stats
		let kills = stats?.kills ?? 0
		let deaths = stats?.deaths ?? 0
		let rounds = max(1, stats?.roundsPlayed ?? match.roundResults.count)
		let acs = Double(stats?.score ?? 0) / Double(rounds)
		
		var headshots = 0
		var totalHits = 0
		for round in match.roundResults {
			guard let ps = round.stats(for: userID) else { continue }
			for dmg in ps.damageDealt {
				headshots += dmg.headshots
				totalHits += dmg.headshots + dmg.bodyshots + dmg.legshots
			}
		}
		let hsPercent = totalHits > 0 ? Double(headshots) * Double(100) / Double(totalHits) : Double(0)
		let startHour = calendar.component(.hour, from: match.matchInfo.gameStart)
		
		return MatchPerf(
			won: won,
			kills: kills,
			deaths: deaths,
			acs: acs,
			hsPercent: hsPercent,
			startHour: startHour
		)
	}
	
	private static func accumulateBaseline(_ baseline: inout BaselineStats, chronological: [MatchPerf]) {
		for (index, perf) in chronological.enumerated() {
			guard let won = perf.won else { continue }
			let winInt = won ? 1 : 0
			let gameNumber = index + 1
			
			if gameNumber <= 2 {
				baseline.earlyDecided += 1
				baseline.earlyWins += winInt
			} else if gameNumber == 3 {
				baseline.game3Decided += 1
				baseline.game3Wins += winInt
			} else {
				baseline.lateDecided += 1
				baseline.lateWins += winInt
			}
			
			if isLateNightHour(perf.startHour) {
				baseline.nightDecided += 1
				baseline.nightWins += winInt
			} else {
				baseline.dayDecided += 1
				baseline.dayWins += winInt
			}
		}
	}
	
	private static func buildReport(
		session: PlaySession,
		chronological: [MatchPerf],
		baseline: BaselineStats
	) -> TiltFatigueReport {
		// Current streak is counted from the most recent match backwards (chronological.reversed()).
		var lossStreak = 0
		for perf in chronological.reversed() {
			guard perf.won == false else { break }
			lossStreak += 1
		}
		
		var signals: [TiltSignal] = []
		if lossStreak >= 3 {
			signals.append(TiltSignal(
				id: "loss_streak",
				title: "\(lossStreak)-Game Losing Streak",
				detail: "Momentum has stalled across your last \(lossStreak) matches — reset before re-queuing.",
				icon: "flame.slash.fill",
				tint: .valorantRed,
				weight: 3
			))
		} else if lossStreak == 2 && session.items.count >= 3 {
			signals.append(TiltSignal(
				id: "mini_slump",
				title: "Back-to-Back Losses",
				detail: "2 consecutive losses at the end of this session.",
				icon: "arrow.down.right.circle.fill",
				tint: .orange,
				weight: 1
			))
		}
		
		let split = computeSplitDecay(chronological: chronological, signals: &signals)
		let dropoffIndex = appendBaselineDropoffSignals(
			chronological: chronological,
			baseline: baseline,
			signals: &signals
		)
		
		let duration = session.endTime.timeIntervalSince(session.startTime)
		if chronological.count >= 5 || duration >= Double(3.5 * 3600) {
			let hours = String(format: "%.1f", duration / Double(3600))
			signals.append(TiltSignal(
				id: "session_volume",
				title: "Extended Session Load",
				detail: "\(chronological.count) matches over \(hours)h — focus naturally fades without a break.",
				icon: "clock.badge.exclamationmark.fill",
				tint: .orange,
				weight: 1
			))
		}
		
		let totalWeight = signals.reduce(0) { $0 + $1.weight }
		let riskLevel: TiltFatigueReport.RiskLevel = {
			if totalWeight >= 4 || lossStreak >= 3 { return .high }
			if totalWeight >= 2 { return .watch }
			return .fresh
		}()
		
		let (headline, recommendation) = resolveCopy(
			riskLevel: riskLevel,
			lossStreak: lossStreak,
			dropoffIndex: dropoffIndex,
			matchCount: chronological.count
		)
		
		return TiltFatigueReport(
			riskLevel: riskLevel,
			headline: headline,
			recommendation: recommendation,
			signals: signals,
			currentLossStreak: lossStreak,
			earlyACS: split.earlyACS,
			lateACS: split.lateACS,
			earlyHS: split.earlyHS,
			lateHS: split.lateHS,
			dropoffGameIndex: dropoffIndex
		)
	}
	
	private static func computeSplitDecay(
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
			let earlyACSInt = Int(earlyACSVal.rounded())
			let lateACSInt = Int(lateACSVal.rounded())
			signals.append(TiltSignal(
				id: "mechanical_decay",
				title: "Aim & Impact Decay",
				detail: "Later games dipped from \(earlyACSInt) → \(lateACSInt) ACS (\(Int(earlyHSVal.rounded()))% → \(Int(lateHSVal.rounded()))% HS).",
				icon: "chart.line.downtrend.xyaxis",
				tint: acsDropPct >= Double(0.22) ? .valorantRed : .orange,
				weight: acsDropPct >= Double(0.22) ? 2 : 1
			))
		}
		return (Int(earlyACSVal.rounded()), Int(lateACSVal.rounded()), earlyHSVal, lateHSVal)
	}
	
	private static func appendBaselineDropoffSignals(
		chronological: [MatchPerf],
		baseline: BaselineStats,
		signals: inout [TiltSignal]
	) -> Int? {
		var dropoffIndex: Int?
		if let earlyWR = baseline.earlyWinRate {
			if let lateWR = baseline.lateGameWinRate, earlyWR - lateWR >= Double(15) {
				dropoffIndex = 3
				let isAtRiskNow = chronological.count >= 3
				signals.append(TiltSignal(
					id: "historical_dropoff",
					title: "Game 4+ Win Rate Drop",
					detail: "Across cached sessions your WR falls from \(Int(earlyWR.rounded()))% (G1–2) to \(Int(lateWR.rounded()))% after game #3.",
					icon: "gauge.with.dots.needle.33percent",
					tint: isAtRiskNow ? .valorantRed : .valorantBlue,
					weight: isAtRiskNow ? 2 : 1
				))
			} else if let g3WR = baseline.game3WinRate, earlyWR - g3WR >= Double(18) {
				dropoffIndex = 2
				let isAtRiskNow = chronological.count >= 2
				signals.append(TiltSignal(
					id: "historical_dropoff_g3",
					title: "Game 3 Fatigue Pattern",
					detail: "Your WR drops from \(Int(earlyWR.rounded()))% in games 1–2 to \(Int(g3WR.rounded()))% by game #3.",
					icon: "gauge.with.dots.needle.33percent",
					tint: isAtRiskNow ? .orange : .valorantBlue,
					weight: isAtRiskNow ? 2 : 1
				))
			}
		}
		
		if let dayWR = baseline.dayWinRate, let nightWR = baseline.nightWinRate, dayWR - nightWR >= Double(12) {
			let endsLate = chronological.last.map { isLateNightHour($0.startHour) } ?? false
			signals.append(TiltSignal(
				id: "late_night_dip",
				title: "Late-Night Queue Dip",
				detail: "Win rate drops from \(Int(dayWR.rounded()))% (daytime) to \(Int(nightWR.rounded()))% after 23:00.",
				icon: "moon.zzz.fill",
				tint: endsLate ? .orange : .secondary,
				weight: endsLate ? 2 : 1
			))
		}
		return dropoffIndex
	}
	
	private static func resolveCopy(
		riskLevel: TiltFatigueReport.RiskLevel,
		lossStreak: Int,
		dropoffIndex: Int?,
		matchCount: Int
	) -> (String, String) {
		switch riskLevel {
		case .high:
			if lossStreak >= 3 {
				return ("Tilt Risk Detected", "Stop queuing ranked for 20+ mins or end on a Deathmatch reset to protect your RR.")
			}
			return ("Fatigue Limit Reached", "Performance signals are trending down — bank your form and take a breather before queuing.")
		case .watch:
			if let dropoffIndex, matchCount >= dropoffIndex {
				return ("Approaching Drop-Off Zone", "You're past your typical peak window (#\(dropoffIndex) games) — keep next queue intentional.")
			}
			return ("Mild Fatigue Signals", "Small dip in recent sharpness. Hydrate, reset your posture, or play one swiftplay.")
		case .fresh:
			return ("Sharp Form & Composed", "No fatigue or tilt markers detected across this session.")
		}
	}
	
	private static func isLateNightHour(_ hour: Int) -> Bool {
		hour >= 23 || hour <= 4
	}
}
