import ReconBoltWidgetCore
import Foundation
import ValorantAPI

struct DMMinuteBucket: Identifiable, Hashable {
	var id: Int { minute }
	var minute: Int
	var label: String
	var kills: Int
	var deaths: Int
	var assists: Int
	var cumulativeKills: Int
}

struct DMWeaponStat: Identifiable, Hashable {
	var id: Weapon.ID { weaponID }
	var weaponID: Weapon.ID
	var kills: Int
	var killSharePercent: Double
	var avgRangeMeters: Double?
}

struct DMPlayerSummary: Hashable {
	var playerID: Player.ID
	var placement: Int
	var totalPlayers: Int
	var score: Int
	var kills: Int
	var deaths: Int
	var assists: Int
	var kd: Double
	var killsPerMinute: Double
	var deathsPerMinute: Double
	var avgSecondsBetweenKills: Double?
	var bestKillStreak: Int
	var rapidMultiKills: [Int: Int]
	var avgKillRangeMeters: Double?
	var longestKillRangeMeters: Double?
	var closeRangeKills: Int
	var midRangeKills: Int
	var longRangeKills: Int
	var isOpeningKill: Bool
	var isFinalKill: Bool
	var minuteBuckets: [DMMinuteBucket]
	var weapons: [DMWeaponStat]
	var topWeaponID: Weapon.ID?
}

struct DeathmatchAnalytics {
	let targetKills: Int
	let durationMillis: Int
	let durationMinutes: Double
	let playerSummaries: [Player.ID: DMPlayerSummary]
	let orderedSummaries: [DMPlayerSummary]
	let lobbyAvgKills: Double
	let lobbyAvgScore: Double
	let lobbyAvgKPM: Double
	let lobbyAvgKD: Double
	let lobbyAvgBestStreak: Double
	let lobbyAvgRangeMeters: Double?

	static func isDeathmatchMatch(_ details: MatchDetails) -> Bool {
		if TeamDeathmatchAnalytics.isTeamDeathmatchMatch(details) {
			return false
		}
		let info = details.matchInfo
		if info.queueID == .deathmatch || info.modeID == .deathmatch {
			return true
		}
		let modeLower = info.modeID.rawValue.lowercased()
		return modeLower.contains("deathmatch") && !modeLower.contains("hurm")
	}

	static func rankedPlayers(in details: MatchDetails) -> [Player] {
		let activePlayers = details.players.filter { $0.teamID != .neutral }
		let teamByID = Dictionary(uniqueKeysWithValues: details.teams.map { ($0.id, $0) })

		// Authoritative FFA ranking: winner flag, kills/points desc, score desc, deaths asc, assists desc
		return activePlayers.sorted { lhs, rhs in
			let lWon = teamByID[lhs.teamID]?.won ?? false
			let rWon = teamByID[rhs.teamID]?.won ?? false
			if lWon != rWon { return lWon && !rWon }

			let lKills = lhs.stats?.kills ?? (teamByID[lhs.teamID]?.pointCount ?? 0)
			let rKills = rhs.stats?.kills ?? (teamByID[rhs.teamID]?.pointCount ?? 0)
			if lKills != rKills { return lKills > rKills }

			if lhs.score != rhs.score { return lhs.score > rhs.score }

			let lDeaths = lhs.stats?.deaths ?? 0
			let rDeaths = rhs.stats?.deaths ?? 0
			if lDeaths != rDeaths { return lDeaths < rDeaths }

			let lAssists = lhs.stats?.assists ?? 0
			let rAssists = rhs.stats?.assists ?? 0
			if lAssists != rAssists { return lAssists > rAssists }

			return lhs.id.description < rhs.id.description
		}
	}

	static func formatMatchTime(_ ms: Int) -> String {
		let totalSeconds = max(0, ms / 1000)
		let minutes = totalSeconds / 60
		let seconds = totalSeconds % 60
		return String(format: "%d:%02d", minutes, seconds)
	}

	static func formatDuration(_ seconds: TimeInterval) -> String {
		let total = max(0, Int(seconds.rounded()))
		let m = total / 60
		let s = total % 60
		return "\(m)m \(s)s"
	}

	init?(details: MatchDetails) {
		guard Self.isDeathmatchMatch(details) else { return nil }

		let activePlayers = details.players.filter { $0.teamID != .neutral }

		let maxKillsAmongPlayers = activePlayers.compactMap { $0.stats?.kills }.max() ?? 0
		let resolvedTarget = max(40, maxKillsAmongPlayers)

		let roundKills = details.roundResults.flatMap { $0.playerStats.flatMap(\.kills) }
		let rawKills = roundKills.isEmpty ? details.kills : roundKills
		let sortedKills = rawKills.sorted { lhs, rhs in
			if lhs.roundTimeMillis != rhs.roundTimeMillis {
				return lhs.roundTimeMillis < rhs.roundTimeMillis
			}
			return lhs.gameTimeMillis < rhs.gameTimeMillis
		}

		// `roundTime` tracks active DM match time (excluding ~1m45s warmup in `gameLengthMillis`).
		let lastKillMs = sortedKills.last?.roundTimeMillis ?? 0
		let activeMs = max(
			60_000,
			lastKillMs > 0 ? min(details.matchInfo.gameLengthMillis, lastKillMs) : details.matchInfo.gameLengthMillis
		)
		let durationMins = max(Double(0.5), Double(activeMs) / Double(60_000))
		let totalMinutesCount = max(1, Int(ceil(Double(activeMs) / Double(60_000))))

		struct PlayerAcc {
			var currentStreak = 0
			var bestStreak = 0
			var lastRapidTime: Int?
			var lastKillTime: Int?
			var killGapSumSeconds: Double = 0
			var killGapCount = 0
			var rapidCount = 0
			var rapidMultiKills: [Int: Int] = [:]
			var minuteKills: [Int: Int] = [:]
			var minuteDeaths: [Int: Int] = [:]
			var minuteAssists: [Int: Int] = [:]
			var weaponKills: [Weapon.ID: Int] = [:]
			var weaponRangeSum: [Weapon.ID: Double] = [:]
			var weaponRangeCount: [Weapon.ID: Int] = [:]
			var rangeSumMeters: Double = 0
			var rangeCount = 0
			var longestRangeMeters: Double = 0
			var closeRangeKills = 0
			var midRangeKills = 0
			var longRangeKills = 0
		}

		var accByPlayer: [Player.ID: PlayerAcc] = [:]
		for p in activePlayers {
			accByPlayer[p.id] = PlayerAcc()
		}

		let validKills = sortedKills.filter { kill in
			guard let killer = kill.killer else { return false }
			return killer != kill.victim
		}
		let openingKillerID = validKills.first?.killer
		let finalKillerID = validKills.last?.killer

		for kill in sortedKills {
			let minuteIdx = min(totalMinutesCount - 1, max(0, kill.roundTimeMillis / 60_000))
			let isValidPvPKill: Bool = {
				guard let killer = kill.killer else { return false }
				return killer != kill.victim
			}()

			let weaponID: Weapon.ID? = {
				if kill.finishingDamage.type == .weapon,
				   let uuid = UUID(uuidString: kill.finishingDamage.source) {
					return Weapon.ID(uuid.uuidString.lowercased())
				} else if kill.finishingDamage.type == .melee {
					return .melee
				}
				return nil
			}()

			if isValidPvPKill, let killer = kill.killer {
				var kAcc = accByPlayer[killer] ?? PlayerAcc()
				kAcc.currentStreak += 1
				if kAcc.currentStreak > kAcc.bestStreak {
					kAcc.bestStreak = kAcc.currentStreak
				}

				if let prevKill = kAcc.lastKillTime, kill.roundTimeMillis >= prevKill {
					kAcc.killGapSumSeconds += Double(kill.roundTimeMillis - prevKill) / Double(1000)
					kAcc.killGapCount += 1
				}
				kAcc.lastKillTime = kill.roundTimeMillis

				if let lastRapid = kAcc.lastRapidTime, kill.roundTimeMillis - lastRapid <= 4_500 {
					kAcc.rapidCount += 1
				} else {
					if kAcc.rapidCount >= 2 {
						let bucket = min(5, kAcc.rapidCount)
						kAcc.rapidMultiKills[bucket, default: 0] += 1
					}
					kAcc.rapidCount = 1
				}
				kAcc.lastRapidTime = kill.roundTimeMillis
				kAcc.minuteKills[minuteIdx, default: 0] += 1

				let rangeMeters: Double? = {
					guard let actorPos = kill.playerLocations.first(where: { $0.subject == killer })?.position else {
						return nil
					}
					let dist = hypot(actorPos.x - kill.victimPosition.x, actorPos.y - kill.victimPosition.y) / Double(100)
					guard dist.isFinite, dist >= Double(0), dist < Double(250) else { return nil }
					return dist
				}()

				if let dist = rangeMeters {
					kAcc.rangeSumMeters += dist
					kAcc.rangeCount += 1
					if dist > kAcc.longestRangeMeters {
						kAcc.longestRangeMeters = dist
					}
					if dist < Double(15) {
						kAcc.closeRangeKills += 1
					} else if dist < Double(30) {
						kAcc.midRangeKills += 1
					} else {
						kAcc.longRangeKills += 1
					}
				}

				if let weaponID {
					kAcc.weaponKills[weaponID, default: 0] += 1
					if let dist = rangeMeters {
						kAcc.weaponRangeSum[weaponID, default: Double(0)] += dist
						kAcc.weaponRangeCount[weaponID, default: 0] += 1
					}
				}

				accByPlayer[killer] = kAcc
			}

			var vAcc = accByPlayer[kill.victim] ?? PlayerAcc()
			if vAcc.rapidCount >= 2 {
				let bucket = min(5, vAcc.rapidCount)
				vAcc.rapidMultiKills[bucket, default: 0] += 1
			}
			vAcc.rapidCount = 0
			vAcc.lastRapidTime = nil
			vAcc.currentStreak = 0
			vAcc.minuteDeaths[minuteIdx, default: 0] += 1
			accByPlayer[kill.victim] = vAcc

			for assistantID in kill.assistants where assistantID != kill.killer {
				var aAcc = accByPlayer[assistantID] ?? PlayerAcc()
				aAcc.minuteAssists[minuteIdx, default: 0] += 1
				accByPlayer[assistantID] = aAcc
			}
		}

		for (pid, var acc) in accByPlayer {
			if acc.rapidCount >= 2 {
				let bucket = min(5, acc.rapidCount)
				acc.rapidMultiKills[bucket, default: 0] += 1
			}
			acc.rapidCount = 0
			accByPlayer[pid] = acc
		}

		// Authoritative FFA ranking: winner flag, kills/points desc, score desc, deaths asc, assists desc
		let rankedPlayers = Self.rankedPlayers(in: details)

		let totalPlayers = max(1, rankedPlayers.count)
		var summaries: [Player.ID: DMPlayerSummary] = [:]
		var ordered: [DMPlayerSummary] = []
		ordered.reserveCapacity(rankedPlayers.count)

		var sumKills = 0
		var sumScore = 0
		var sumKPM = Double(0)
		var sumKD = Double(0)
		var sumStreak = 0
		var rangeLobbySum = Double(0)
		var rangeLobbyPlayers = 0

		for (index, player) in rankedPlayers.enumerated() {
			let stats = player.stats
			let kills = stats?.kills ?? 0
			let deaths = stats?.deaths ?? 0
			let assists = stats?.assists ?? 0
			let score = stats?.score ?? 0
			let kd = deaths > 0 ? Double(kills) / Double(deaths) : Double(kills)
			let kpm = Double(kills) / durationMins
			let dpm = Double(deaths) / durationMins
			let acc = accByPlayer[player.id] ?? PlayerAcc()

			let avgGap: Double? = acc.killGapCount > 0
				? acc.killGapSumSeconds / Double(acc.killGapCount)
				: nil
			let avgRange: Double? = acc.rangeCount > 0
				? acc.rangeSumMeters / Double(acc.rangeCount)
				: nil
			let longestRange: Double? = acc.rangeCount > 0 ? acc.longestRangeMeters : nil

			var cumulative = 0
			let minuteBuckets: [DMMinuteBucket] = (0..<totalMinutesCount).map { m in
				let mk = acc.minuteKills[m, default: 0]
				cumulative += mk
				return DMMinuteBucket(
					minute: m,
					label: "\(m + 1)m",
					kills: mk,
					deaths: acc.minuteDeaths[m, default: 0],
					assists: acc.minuteAssists[m, default: 0],
					cumulativeKills: cumulative
				)
			}

			let totalTrackedWeaponKills = max(kills, acc.weaponKills.values.reduce(0, +))
			let weapons: [DMWeaponStat] = acc.weaponKills
				.map { wid, count in
					let share = totalTrackedWeaponKills > 0
						? (Double(count) * Double(100) / Double(totalTrackedWeaponKills))
						: Double(0)
					let wRangeCount = acc.weaponRangeCount[wid, default: 0]
					let wAvgRange = wRangeCount > 0
						? acc.weaponRangeSum[wid, default: Double(0)] / Double(wRangeCount)
						: nil
					return DMWeaponStat(
						weaponID: wid,
						kills: count,
						killSharePercent: share,
						avgRangeMeters: wAvgRange
					)
				}
				.sorted { lhs, rhs in
					if lhs.kills != rhs.kills { return lhs.kills > rhs.kills }
					return lhs.weaponID.description < rhs.weaponID.description
				}

			let summary = DMPlayerSummary(
				playerID: player.id,
				placement: index + 1,
				totalPlayers: totalPlayers,
				score: score,
				kills: kills,
				deaths: deaths,
				assists: assists,
				kd: kd,
				killsPerMinute: kpm,
				deathsPerMinute: dpm,
				avgSecondsBetweenKills: avgGap,
				bestKillStreak: acc.bestStreak,
				rapidMultiKills: acc.rapidMultiKills,
				avgKillRangeMeters: avgRange,
				longestKillRangeMeters: longestRange,
				closeRangeKills: acc.closeRangeKills,
				midRangeKills: acc.midRangeKills,
				longRangeKills: acc.longRangeKills,
				isOpeningKill: openingKillerID == player.id,
				isFinalKill: finalKillerID == player.id,
				minuteBuckets: minuteBuckets,
				weapons: weapons,
				topWeaponID: weapons.first?.weaponID
			)

			summaries[player.id] = summary
			ordered.append(summary)

			sumKills += kills
			sumScore += score
			sumKPM += kpm
			sumKD += kd
			sumStreak += acc.bestStreak
			if let avgRange {
				rangeLobbySum += avgRange
				rangeLobbyPlayers += 1
			}
		}

		let playerCount = max(1, rankedPlayers.count)
		self.targetKills = resolvedTarget
		self.durationMillis = activeMs
		self.durationMinutes = durationMins
		self.playerSummaries = summaries
		self.orderedSummaries = ordered
		self.lobbyAvgKills = Double(sumKills) / Double(playerCount)
		self.lobbyAvgScore = Double(sumScore) / Double(playerCount)
		self.lobbyAvgKPM = sumKPM / Double(playerCount)
		self.lobbyAvgKD = sumKD / Double(playerCount)
		self.lobbyAvgBestStreak = Double(sumStreak) / Double(playerCount)
		self.lobbyAvgRangeMeters = rangeLobbyPlayers > 0 ? rangeLobbySum / Double(rangeLobbyPlayers) : nil
	}

	func summary(for playerID: Player.ID) -> DMPlayerSummary? {
		playerSummaries[playerID]
	}

	func killsRank(for playerID: Player.ID) -> Int {
		guard let mine = playerSummaries[playerID] else { return 1 }
		return 1 + playerSummaries.values.filter { $0.playerID != playerID && $0.kills > mine.kills }.count
	}

	func scoreRank(for playerID: Player.ID) -> Int {
		guard let mine = playerSummaries[playerID] else { return 1 }
		return 1 + playerSummaries.values.filter { $0.playerID != playerID && $0.score > mine.score }.count
	}

	func kpmRank(for playerID: Player.ID) -> Int {
		guard let mine = playerSummaries[playerID] else { return 1 }
		return 1 + playerSummaries.values.filter {
			$0.playerID != playerID && $0.killsPerMinute > mine.killsPerMinute + Double(0.0001)
		}.count
	}

	func streakRank(for playerID: Player.ID) -> Int {
		guard let mine = playerSummaries[playerID] else { return 1 }
		return 1 + playerSummaries.values.filter { $0.bestKillStreak > mine.bestKillStreak }.count
	}
}
