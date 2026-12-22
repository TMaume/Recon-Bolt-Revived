import ReconBoltWidgetCore
import CoreGraphics
import Foundation
import ValorantAPI

enum ActWrappedAnalytics {
	static func activeUser(in match: MatchDetails, from targets: Set<User.ID>, fallback: User.ID) -> Player? {
		if let found = match.players.first(where: { targets.contains($0.id) }) {
			return found
		}
		return match.players.firstElement(withID: fallback)
	}

	static func isAttackRound(round: RoundResult, teamID: Team.ID, queueID: QueueID?) -> Bool {
		if let role = round.winningTeamRole?.lowercased() {
			let winnerIsAttack = role.contains("attack")
			return round.winningTeam == teamID ? winnerIsAttack : !winnerIsAttack
		}
		let halfLength = queueID == .swiftplay ? 4 : 12
		let num = round.number
		let redIsAttack: Bool
		if num < halfLength {
			redIsAttack = true
		} else if num < halfLength * 2 {
			redIsAttack = false
		} else {
			redIsAttack = (num - halfLength * 2) % 2 == 0
		}
		return teamID == Team.ID("Red") ? redIsAttack : !redIsAttack
	}

	// MARK: - Chronotype & Endurance

	private struct ChronotypeSessionMatch {
		let start: Date
		let duration: TimeInterval
		let won: Bool
		let kills: Int
		let deaths: Int
		let acs: Int
		let rrDelta: Int
	}

	private struct HourAccum {
		var matches = 0
		var wins = 0
		var kills = 0
		var deaths = 0
	}

	static func computeChronotype(
		input: ActWrappedBuildInput,
		pool: [MatchDetails],
		allActMatches: [MatchDetails],
		actUpdates: [CompetitiveUpdate]
	) -> ActWrappedChronotype {
		let accountShares = computeAccountShares(input: input, allActMatches: allActMatches)
		let rrByMatchID = Dictionary(actUpdates.map { ($0.id, $0.ratingEarned) }, uniquingKeysWith: { first, _ in first })
		let calendar = Calendar.current

		var hourBuckets: [Int: HourAccum] = [:]
		var weekdayAccum: [Int: (matches: Int, wins: Int)] = [:]
		var dayStats = (matches: 0, wins: 0)
		var nightStats = (matches: 0, wins: 0)
		var orderedMatches: [ChronotypeSessionMatch] = []

		for match in pool.sorted(by: { $0.matchInfo.gameStart < $1.matchInfo.gameStart }) {
			guard let me = activeUser(in: match, from: input.targetUserIDs, fallback: input.primaryUserID),
				  let stats = me.stats else { continue }
			let won = match.teams.first(where: \.won)?.id == me.teamID
			let start = match.matchInfo.gameStart
			let hour = calendar.component(.hour, from: start)
			let bucketStart = (hour / 3) * 3

			var hAcc = hourBuckets[bucketStart] ?? HourAccum()
			hAcc.matches += 1
			if won { hAcc.wins += 1 }
			hAcc.kills += stats.kills
			hAcc.deaths += stats.deaths
			hourBuckets[bucketStart] = hAcc

			if hour >= 22 || hour < 6 {
				nightStats.matches += 1
				if won { nightStats.wins += 1 }
			} else {
				dayStats.matches += 1
				if won { dayStats.wins += 1 }
			}

			let weekday = calendar.component(.weekday, from: start)
			var wAcc = weekdayAccum[weekday] ?? (0, 0)
			wAcc.matches += 1
			if won { wAcc.wins += 1 }
			weekdayAccum[weekday] = wAcc

			orderedMatches.append(ChronotypeSessionMatch(
				start: start,
				duration: match.matchInfo.gameLength,
				won: won,
				kills: stats.kills,
				deaths: stats.deaths,
				acs: stats.score / max(1, stats.roundsPlayed),
				rrDelta: rrByMatchID[match.id] ?? 0
			))
		}

		let buckets = stride(from: 0, to: 24, by: 3).map { startHour in
			let acc = hourBuckets[startHour] ?? HourAccum()
			return ActWrappedHourBucket(startHour: startHour, matches: acc.matches, wins: acc.wins, totalKills: acc.kills, totalDeaths: acc.deaths)
		}
		let overallWR = Double(orderedMatches.count(where: \.won)) * Double(100) / Double(max(1, orderedMatches.count))
		let qualifiedBuckets = buckets.filter { $0.matches >= 2 }
		let peakBucket = (qualifiedBuckets.isEmpty ? buckets.filter { $0.matches > 0 } : qualifiedBuckets).max { $0.winRate < $1.winRate }
		let peakLabel = peakBucket.map { "\(String(format: "%02d", $0.startHour))h–\(String(format: "%02d", ($0.startHour + 3) % 24))h" }
		let (bestDay, worstDay) = pickBestAndWorstWeekday(weekdayAccum: weekdayAccum, calendar: calendar)
		let stamina = computeSessionStamina(orderedMatches: orderedMatches)

		return ActWrappedChronotype(
			hourBuckets: buckets,
			peakWindowLabel: peakLabel,
			peakWindowDeltaPercent: (peakBucket?.winRate ?? overallWR) - overallWR,
			dayWinRate: dayStats.matches > 0 ? Double(dayStats.wins) * Double(100) / Double(dayStats.matches) : Double(0),
			dayMatches: dayStats.matches,
			nightWinRate: nightStats.matches > 0 ? Double(nightStats.wins) * Double(100) / Double(nightStats.matches) : Double(0),
			nightMatches: nightStats.matches,
			bestWeekday: bestDay,
			worstWeekday: worstDay,
			game1WinRate: stamina.g1WR,
			game1ACS: stamina.g1ACS,
			laterWinRate: stamina.laterWR,
			laterACS: stamina.laterACS,
			fatigueDropGameIndex: stamina.dropIndex,
			preDropKD: stamina.preKD,
			postDropKD: stamina.postKD,
			marathonSession: stamina.marathon,
			accountBreakdown: accountShares
		)
	}

	private static func computeAccountShares(
		input: ActWrappedBuildInput,
		allActMatches: [MatchDetails]
	) -> [ActWrappedAccountShare] {
		var playtimeByUser: [User.ID: TimeInterval] = [:]
		var matchesByUser: [User.ID: Int] = [:]
		for match in allActMatches {
			guard let me = activeUser(in: match, from: input.targetUserIDs, fallback: input.primaryUserID) else { continue }
			playtimeByUser[me.id, default: Double(0)] += match.matchInfo.gameLength
			matchesByUser[me.id, default: 0] += 1
		}
		let totalPlaytime = max(Double(1), playtimeByUser.values.reduce(Double(0), +))
		return playtimeByUser.map { uid, secs in
			ActWrappedAccountShare(
				userID: uid,
				displayName: input.accountNames[uid] ?? String(localized: "Account"),
				matches: matchesByUser[uid] ?? 0,
				playtimeSeconds: secs,
				sharePercent: secs * Double(100) / totalPlaytime
			)
		}
		.sorted { $0.playtimeSeconds > $1.playtimeSeconds }
	}

	private static func pickBestAndWorstWeekday(
		weekdayAccum: [Int: (matches: Int, wins: Int)],
		calendar: Calendar
	) -> (ActWrappedWeekdayStat?, ActWrappedWeekdayStat?) {
		let symbols = calendar.weekdaySymbols
		let stats: [ActWrappedWeekdayStat] = weekdayAccum.compactMap { weekday, acc in
			guard acc.matches > 0 else { return nil }
			let idx = max(0, min(symbols.count - 1, weekday - 1))
			return ActWrappedWeekdayStat(weekdayIndex: weekday, name: symbols[idx], matches: acc.matches, wins: acc.wins)
		}
		let qualified = stats.filter { $0.matches >= 2 }
		let pool = qualified.isEmpty ? stats : qualified
		let best = pool.max { $0.winRate != $1.winRate ? $0.winRate < $1.winRate : $0.matches < $1.matches }
		let worst = pool.filter { $0.weekdayIndex != best?.weekdayIndex }
			.min { $0.winRate != $1.winRate ? $0.winRate < $1.winRate : $0.matches > $1.matches }
		return (best, worst)
	}

	private struct StaminaResult {
		var g1WR = Double(0)
		var g1ACS = 0
		var laterWR = Double(0)
		var laterACS = 0
		var dropIndex: Int?
		var preKD = Double(0)
		var postKD = Double(0)
		var marathon: ActWrappedMarathonSession?
	}

	private static func computeSessionStamina(orderedMatches: [ChronotypeSessionMatch]) -> StaminaResult {
		var sessions: [[ChronotypeSessionMatch]] = []
		for item in orderedMatches {
			if var lastSession = sessions.last, let prev = lastSession.last,
			   item.start.timeIntervalSince(prev.start.addingTimeInterval(prev.duration)) <= Double(3600) {
				lastSession.append(item)
				sessions[sessions.count - 1] = lastSession
			} else {
				sessions.append([item])
			}
		}

		var g1 = (wins: 0, games: 0, acs: 0)
		var later = (wins: 0, games: 0, acs: 0)
		var byIdx: [Int: (kills: Int, deaths: Int, count: Int)] = [:]
		var result = StaminaResult()

		for session in sessions {
			let dur = session.reduce(Double(0)) { $0 + $1.duration }
			let sWins = session.count(where: \.won)
			let sRR = session.reduce(0) { $0 + $1.rrDelta }
			let isLonger = session.count > (result.marathon?.matchCount ?? 0)
				|| (session.count == result.marathon?.matchCount && dur > (result.marathon?.durationSeconds ?? Double(0)))
			if session.count >= 2 && (result.marathon == nil || isLonger) {
				result.marathon = ActWrappedMarathonSession(date: session[0].start, matchCount: session.count, durationSeconds: dur, wins: sWins, netRR: sRR)
			}
			for (idx, item) in session.enumerated() {
				let gameNum = idx + 1
				if gameNum == 1 {
					g1.games += 1
					if item.won { g1.wins += 1 }
					g1.acs += item.acs
				} else {
					later.games += 1
					if item.won { later.wins += 1 }
					later.acs += item.acs
				}
				var cur = byIdx[gameNum] ?? (0, 0, 0)
				cur.kills += item.kills
				cur.deaths += item.deaths
				cur.count += 1
				byIdx[gameNum] = cur
			}
		}

		result.g1WR = g1.games > 0 ? Double(g1.wins) * Double(100) / Double(g1.games) : Double(0)
		result.g1ACS = g1.games > 0 ? g1.acs / g1.games : 0
		result.laterWR = later.games > 0 ? Double(later.wins) * Double(100) / Double(later.games) : Double(0)
		result.laterACS = later.games > 0 ? later.acs / later.games : 0

		var bestDrop = Double(0.10)
		for threshold in 3...8 {
			let preK = byIdx.filter { $0.key < threshold }.values.reduce(0) { $0 + $1.kills }
			let preD = byIdx.filter { $0.key < threshold }.values.reduce(0) { $0 + $1.deaths }
			let postK = byIdx.filter { $0.key >= threshold }.values.reduce(0) { $0 + $1.kills }
			let postD = byIdx.filter { $0.key >= threshold }.values.reduce(0) { $0 + $1.deaths }
			let postN = byIdx.filter { $0.key >= threshold }.values.reduce(0) { $0 + $1.count }
			guard postN >= 2, preD > 0, postD > 0 else { continue }
			let k1 = Double(preK) / Double(preD)
			let k2 = Double(postK) / Double(postD)
			if k1 - k2 > bestDrop {
				bestDrop = k1 - k2
				result.dropIndex = threshold
				result.preKD = k1
				result.postKD = k2
			}
		}
		return result
	}

	// MARK: - Spatial & Side Splits

	static func computeSpatial(
		input: ActWrappedBuildInput,
		pool: [MatchDetails],
		mapBreakdown: [ActWrappedMapStat]
	) -> ActWrappedSpatial {
		let topMapID = mapBreakdown.max { $0.matches < $1.matches }?.mapID
		let topMapMatches = mapBreakdown.first { $0.mapID == topMapID }?.matches ?? 0

		var killPoints: [CGPoint] = []
		var deathPoints: [CGPoint] = []
		var atk = (wins: 0, rounds: 0, kills: 0, deaths: 0)
		var def = (wins: 0, rounds: 0, kills: 0, deaths: 0)

		for match in pool {
			guard let me = activeUser(in: match, from: input.targetUserIDs, fallback: input.primaryUserID) else { continue }
			let isTopMap = match.matchInfo.mapID == topMapID

			for round in match.roundResults {
				let isAtk = isAttackRound(round: round, teamID: me.teamID, queueID: match.matchInfo.queueID)
				let wonRound = round.winningTeam == me.teamID
				var rKills = 0
				var rDeaths = 0

				for kill in round.playerStats.flatMap(\.kills) {
					if kill.killer == me.id && kill.victim != me.id {
						rKills += 1
						if isTopMap, let pt = input.normalizedConverter(match.matchInfo.mapID, kill.victimPosition) {
							killPoints.append(pt)
						}
					} else if kill.victim == me.id {
						rDeaths += 1
						if isTopMap, let pt = input.normalizedConverter(match.matchInfo.mapID, kill.victimPosition) {
							deathPoints.append(pt)
						}
					}
				}

				if isAtk {
					atk.rounds += 1
					if wonRound { atk.wins += 1 }
					atk.kills += rKills
					atk.deaths += rDeaths
				} else {
					def.rounds += 1
					if wonRound { def.wins += 1 }
					def.kills += rKills
					def.deaths += rDeaths
				}
			}
		}

		let callouts = topMapID.flatMap { input.mapCalloutsByMap[$0] } ?? []
		let (topKillCallout, topKillZoneCount) = densestCallout(for: killPoints, callouts: callouts)
		let (cemeteryCallout, cemeteryDeathCount) = densestCallout(for: deathPoints, callouts: callouts)

		return ActWrappedSpatial(
			topMapID: topMapID,
			topMapMatches: topMapMatches,
			killPoints: Array(killPoints.prefix(180)),
			deathPoints: Array(deathPoints.prefix(180)),
			topKillCallout: topKillCallout,
			topKillZoneCount: topKillZoneCount,
			cemeteryCallout: cemeteryCallout,
			cemeteryDeathCount: cemeteryDeathCount,
			attackWins: atk.wins,
			attackRounds: atk.rounds,
			attackKills: atk.kills,
			attackDeaths: atk.deaths,
			defenseWins: def.wins,
			defenseRounds: def.rounds,
			defenseKills: def.kills,
			defenseDeaths: def.deaths
		)
	}

	private static func densestCallout(
		for points: [CGPoint],
		callouts: [ActWrappedMapCalloutRef]
	) -> (String?, Int) {
		guard !points.isEmpty, !callouts.isEmpty else { return (nil, 0) }
		var counts: [String: Int] = [:]
		for pt in points {
			var bestName: String?
			var bestDist = Double.greatestFiniteMagnitude
			for callout in callouts {
				let deltaX = Double(pt.x - callout.normalizedPoint.x)
				let deltaY = Double(pt.y - callout.normalizedPoint.y)
				let dist = deltaX * deltaX + deltaY * deltaY
				if dist < bestDist {
					bestDist = dist
					bestName = callout.name
				}
			}
			if let bestName {
				counts[bestName, default: 0] += 1
			}
		}
		guard let top = counts.max(by: { $0.value < $1.value }) else { return (nil, 0) }
		return (top.key, top.value)
	}
}
