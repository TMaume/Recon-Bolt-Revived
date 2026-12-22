import ReconBoltWidgetCore
import Foundation
import ValorantAPI

struct TDMStageStat: Identifiable, Hashable {
	var id: Int { stageNumber }
	var stageNumber: Int
	var timeRangeLabel: String
	var kills: Int
	var deaths: Int
	var assists: Int
	var ownTeamPointsDelta: Int
	var enemyTeamPointsDelta: Int
	var topWeaponID: Weapon.ID?
}

struct TDMScorePoint: Identifiable, Hashable {
	var id: Int { timeMillis }
	var timeMillis: Int
	var ownScore: Int
	var enemyScore: Int
}

struct TDMMinuteBucket: Identifiable, Hashable {
	var id: Int { minute }
	var minute: Int
	var label: String
	var kills: Int
	var deaths: Int
	var assists: Int
	var ownTeamKills: Int
	var enemyTeamKills: Int
}

struct TDMKillFeedEntry: Identifiable, Hashable {
	var id: String
	var timeMillis: Int
	var stageNumber: Int
	var killer: Player.ID?
	var killerTeamID: Team.ID?
	var victim: Player.ID
	var victimTeamID: Team.ID
	var assistants: [Player.ID]
	var weaponID: Weapon.ID?
	var damageFallback: String?
	var isAbilityKill: Bool
	var runningScoreByTeam: [Team.ID: Int]
	var killerStreak: Int
}

struct TDMPlayerSummary: Hashable {
	var playerID: Player.ID
	var score: Int
	var kills: Int
	var deaths: Int
	var assists: Int
	var kd: Double
	var totalDamage: Int
	var killsPerMinute: Double
	var damagePerMinute: Double
	var damagePerLife: Double
	var killSharePercent: Double
	var bestKillStreak: Int
	var rapidMultiKills: [Int: Int]
	var abilityKills: Int
	var weaponKills: Int
	var isOpeningKill: Bool
	var stages: [TDMStageStat]
	var minuteBuckets: [TDMMinuteBucket]
}

struct TeamDeathmatchAnalytics {
	let targetPoints: Int
	let durationMillis: Int
	let durationMinutes: Double
	let playerSummaries: [Player.ID: TDMPlayerSummary]
	let killFeedEntries: [TDMKillFeedEntry]
	let teamScoreHistory: [(timeMillis: Int, scores: [Team.ID: Int])]
	let finalScoresByTeam: [Team.ID: Int]
	let lobbyAvgScore: Double
	let lobbyAvgKPM: Double
	let lobbyAvgDPM: Double
	let lobbyAvgBestStreak: Double

	static func isTeamDeathmatchMatch(_ details: MatchDetails) -> Bool {
		let info = details.matchInfo
		if info.queueID == .teamDeathmatch || info.modeID == .teamDeathmatch {
			return true
		}
		if info.modeID.rawValue.lowercased().contains("hurm") {
			return true
		}
		return info.mapID.rawValue.lowercased().contains("/hurm/")
	}

	static func stageNumber(forTimeMillis ms: Int) -> Int {
		switch ms {
		case ..<90_000: return 1
		case 90_000..<210_000: return 2
		case 210_000..<330_000: return 3
		default: return 4
		}
	}

	static func stageTimeRange(_ stage: Int) -> String {
		switch stage {
		case 1: return "0:00 – 1:30"
		case 2: return "1:30 – 3:30"
		case 3: return "3:30 – 5:30"
		default: return "5:30+"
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
		guard Self.isTeamDeathmatchMatch(details) else { return nil }

		let activePlayers = details.players.filter { $0.teamID != .neutral }
		let teamByPlayer = Dictionary(uniqueKeysWithValues: details.players.map { ($0.id, $0.teamID) })
		let teams = details.teams.filter { $0.id != .neutral }
		let maxTeamPoints = teams.map(\.pointCount).max() ?? 100
		let resolvedTarget = max(100, maxTeamPoints)

		let durationMs = max(
			1_000,
			details.matchInfo.gameLengthMillis
		)
		let durationMins = max(Double(0.25), Double(durationMs) / Double(60_000))
		let totalMinutesCount = max(1, Int(ceil(Double(durationMs) / Double(60_000))))
		let maxStageReached = max(1, Self.stageNumber(forTimeMillis: durationMs))

		let roundKills = details.roundResults.flatMap { $0.playerStats.flatMap(\.kills) }
		let rawKills = roundKills.isEmpty ? details.kills : roundKills
		let sortedKills = rawKills.sorted { lhs, rhs in
			if lhs.roundTimeMillis != rhs.roundTimeMillis {
				return lhs.roundTimeMillis < rhs.roundTimeMillis
			}
			return lhs.gameTimeMillis < rhs.gameTimeMillis
		}

		var runningScore: [Team.ID: Int] = [:]
		for team in teams {
			runningScore[team.id] = 0
		}

		// Per-player mutable accumulators
		struct PlayerAcc {
			var currentStreak = 0
			var bestStreak = 0
			var lastKillTime: Int?
			var rapidCount = 0
			var rapidMultiKills: [Int: Int] = [:]
			var abilityKills = 0
			var weaponKills = 0
			var stageKills: [Int: Int] = [:]
			var stageDeaths: [Int: Int] = [:]
			var stageAssists: [Int: Int] = [:]
			var stageWeaponCounts: [Int: [Weapon.ID: Int]] = [:]
			var minuteKills: [Int: Int] = [:]
			var minuteDeaths: [Int: Int] = [:]
			var minuteAssists: [Int: Int] = [:]
		}

		var accByPlayer: [Player.ID: PlayerAcc] = [:]
		for p in activePlayers {
			accByPlayer[p.id] = PlayerAcc()
		}

		var teamStageKills: [Team.ID: [Int: Int]] = [:]
		var teamMinuteKills: [Team.ID: [Int: Int]] = [:]
		var teamTotalKillsFromKills: [Team.ID: Int] = [:]
		var scoreEvents: [(timeMillis: Int, scores: [Team.ID: Int])] = [(0, runningScore)]
		var feedEntries: [TDMKillFeedEntry] = []
		feedEntries.reserveCapacity(sortedKills.count)

		let openingKillerID: Player.ID? = sortedKills.first(where: { k in
			guard let killer = k.killer, killer != k.victim else { return false }
			return teamByPlayer[killer] != teamByPlayer[k.victim]
		})?.killer

		for (idx, kill) in sortedKills.enumerated() {
			let victimTeam = teamByPlayer[kill.victim] ?? .neutral
			let killerTeam = kill.killer.flatMap { teamByPlayer[$0] }
			let stage = Self.stageNumber(forTimeMillis: kill.roundTimeMillis)
			let minuteIdx = max(0, kill.roundTimeMillis / 60_000)

			let isValidPvPKill: Bool = {
				guard let kID = kill.killer, kID != kill.victim,
					  let kTeam = killerTeam, kTeam != .neutral else {
					return false
				}
				return kTeam != victimTeam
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

			let fallbackName: String? = {
				switch kill.finishingDamage.type {
				case .ability:
					let slot = kill.finishingDamage.remappedAbilitySlot
					return slot.isEmpty ? String(localized: "Ability") : slot
				case .fall:
					return String(localized: "Fall")
				case .bomb:
					return String(localized: "Spike")
				default:
					return weaponID == nil ? (kill.finishingDamage.source.isEmpty ? String(localized: "Elimination") : kill.finishingDamage.source) : nil
				}
			}()

			var killerStreakValue = 0

			if isValidPvPKill, let killer = kill.killer, let kTeam = killerTeam {
				runningScore[kTeam, default: 0] += 1
				teamStageKills[kTeam, default: [:]][stage, default: 0] += 1
				teamMinuteKills[kTeam, default: [:]][minuteIdx, default: 0] += 1
				teamTotalKillsFromKills[kTeam, default: 0] += 1

				var kAcc = accByPlayer[killer] ?? PlayerAcc()
				kAcc.currentStreak += 1
				killerStreakValue = kAcc.currentStreak
				if kAcc.currentStreak > kAcc.bestStreak {
					kAcc.bestStreak = kAcc.currentStreak
				}

				if let lastTime = kAcc.lastKillTime, kill.roundTimeMillis - lastTime <= 4_500 {
					kAcc.rapidCount += 1
				} else {
					if kAcc.rapidCount >= 2 {
						let bucket = min(5, kAcc.rapidCount)
						kAcc.rapidMultiKills[bucket, default: 0] += 1
					}
					kAcc.rapidCount = 1
				}
				kAcc.lastKillTime = kill.roundTimeMillis

				if kill.finishingDamage.type == .ability {
					kAcc.abilityKills += 1
				} else if weaponID != nil {
					kAcc.weaponKills += 1
				}

				kAcc.stageKills[stage, default: 0] += 1
				kAcc.minuteKills[minuteIdx, default: 0] += 1
				if let weaponID {
					kAcc.stageWeaponCounts[stage, default: [:]][weaponID, default: 0] += 1
				}
				accByPlayer[killer] = kAcc
			}

			// Update victim's death stats and close out any active rapid multi-kill / streak
			var vAcc = accByPlayer[kill.victim] ?? PlayerAcc()
			if vAcc.rapidCount >= 2 {
				let bucket = min(5, vAcc.rapidCount)
				vAcc.rapidMultiKills[bucket, default: 0] += 1
			}
			vAcc.rapidCount = 0
			vAcc.lastKillTime = nil
			vAcc.currentStreak = 0
			vAcc.stageDeaths[stage, default: 0] += 1
			vAcc.minuteDeaths[minuteIdx, default: 0] += 1
			accByPlayer[kill.victim] = vAcc

			// Assists
			for assistantID in kill.assistants where assistantID != kill.killer {
				var aAcc = accByPlayer[assistantID] ?? PlayerAcc()
				aAcc.stageAssists[stage, default: 0] += 1
				aAcc.minuteAssists[minuteIdx, default: 0] += 1
				accByPlayer[assistantID] = aAcc
			}

			if isValidPvPKill {
				scoreEvents.append((kill.roundTimeMillis, runningScore))
			}

			feedEntries.append(TDMKillFeedEntry(
				id: "\(idx)-\(kill.roundTimeMillis)-\(kill.victim.description)",
				timeMillis: kill.roundTimeMillis,
				stageNumber: stage,
				killer: kill.killer,
				killerTeamID: killerTeam,
				victim: kill.victim,
				victimTeamID: victimTeam,
				assistants: kill.assistants,
				weaponID: weaponID,
				damageFallback: fallbackName,
				isAbilityKill: kill.finishingDamage.type == .ability,
				runningScoreByTeam: runningScore,
				killerStreak: killerStreakValue
			))
		}

		// Flush trailing rapid multi-kill counts for players who didn't die after their last streak
		for (pid, var acc) in accByPlayer {
			if acc.rapidCount >= 2 {
				let bucket = min(5, acc.rapidCount)
				acc.rapidMultiKills[bucket, default: 0] += 1
			}
			acc.rapidCount = 0
			accByPlayer[pid] = acc
		}

		var finalScores: [Team.ID: Int] = [:]
		for team in teams {
			finalScores[team.id] = team.pointCount
		}

		// Sample clean score timeline every 15s + final authoritative score
		var sampledTimeline: [(timeMillis: Int, scores: [Team.ID: Int])] = []
		let stepMs = 15_000
		var eventIdx = 0
		var latest = scoreEvents.first?.scores ?? finalScores
		var t = 0
		while t < durationMs {
			while eventIdx < scoreEvents.count && scoreEvents[eventIdx].timeMillis <= t {
				latest = scoreEvents[eventIdx].scores
				eventIdx += 1
			}
			sampledTimeline.append((t, latest))
			t += stepMs
		}
		sampledTimeline.append((durationMs, finalScores))

		// Total damage dealt per player across rounds/match
		var totalDamageByPlayer: [Player.ID: Int] = [:]
		for round in details.roundResults {
			for ps in round.playerStats {
				let dmg = ps.damageDealt.reduce(0) { $0 + $1.damage }
				totalDamageByPlayer[ps.subject, default: 0] += dmg
			}
		}
		for player in activePlayers where (totalDamageByPlayer[player.id] ?? 0) == 0 {
			if let dmgArr = player.damageDealtByRound {
				totalDamageByPlayer[player.id] = dmgArr.reduce(0) { $0 + $1.damage }
			}
		}

		// Build player summaries
		var summaries: [Player.ID: TDMPlayerSummary] = [:]
		var sumScore = 0
		var sumKPM = Double(0)
		var sumDPM = Double(0)
		var sumStreak = 0

		for player in activePlayers {
			let stats = player.stats
			let score = stats?.score ?? 0
			let kills = stats?.kills ?? 0
			let deaths = stats?.deaths ?? 0
			let assists = stats?.assists ?? 0
			let kd = deaths > 0 ? Double(kills) / Double(deaths) : Double(kills)
			let dmg = totalDamageByPlayer[player.id] ?? 0
			let kpm = Double(kills) / durationMins
			let dpm = Double(dmg) / durationMins
			let dpl = deaths > 0 ? Double(dmg) / Double(deaths) : Double(dmg)

			let enemyTeamID = teams.first(where: { $0.id != player.teamID })?.id
			let ownTeamKills = max(
				1,
				teams.first(where: { $0.id == player.teamID })?.pointCount
					?? teamTotalKillsFromKills[player.teamID, default: 1]
			)
			let killShare = min(Double(100), Double(kills) * Double(100) / Double(ownTeamKills))

			let acc = accByPlayer[player.id] ?? PlayerAcc()
			let stages: [TDMStageStat] = (1...maxStageReached).map { st in
				let topW = acc.stageWeaponCounts[st]?.max { $0.value < $1.value }?.key
				return TDMStageStat(
					stageNumber: st,
					timeRangeLabel: Self.stageTimeRange(st),
					kills: acc.stageKills[st, default: 0],
					deaths: acc.stageDeaths[st, default: 0],
					assists: acc.stageAssists[st, default: 0],
					ownTeamPointsDelta: teamStageKills[player.teamID]?[st] ?? 0,
					enemyTeamPointsDelta: enemyTeamID.flatMap { teamStageKills[$0]?[st] } ?? 0,
					topWeaponID: topW
				)
			}

			let minuteBuckets: [TDMMinuteBucket] = (0..<totalMinutesCount).map { m in
				TDMMinuteBucket(
					minute: m,
					label: "\(m + 1)m",
					kills: acc.minuteKills[m, default: 0],
					deaths: acc.minuteDeaths[m, default: 0],
					assists: acc.minuteAssists[m, default: 0],
					ownTeamKills: teamMinuteKills[player.teamID]?[m] ?? 0,
					enemyTeamKills: enemyTeamID.flatMap { teamMinuteKills[$0]?[m] } ?? 0
				)
			}

			summaries[player.id] = TDMPlayerSummary(
				playerID: player.id,
				score: score,
				kills: kills,
				deaths: deaths,
				assists: assists,
				kd: kd,
				totalDamage: dmg,
				killsPerMinute: kpm,
				damagePerMinute: dpm,
				damagePerLife: dpl,
				killSharePercent: killShare,
				bestKillStreak: acc.bestStreak,
				rapidMultiKills: acc.rapidMultiKills,
				abilityKills: acc.abilityKills,
				weaponKills: acc.weaponKills,
				isOpeningKill: openingKillerID == player.id,
				stages: stages,
				minuteBuckets: minuteBuckets
			)

			sumScore += score
			sumKPM += kpm
			sumDPM += dpm
			sumStreak += acc.bestStreak
		}

		let playerCount = max(1, activePlayers.count)
		self.targetPoints = resolvedTarget
		self.durationMillis = durationMs
		self.durationMinutes = durationMins
		self.playerSummaries = summaries
		self.killFeedEntries = feedEntries
		self.teamScoreHistory = sampledTimeline
		self.finalScoresByTeam = finalScores
		self.lobbyAvgScore = Double(sumScore) / Double(playerCount)
		self.lobbyAvgKPM = sumKPM / Double(playerCount)
		self.lobbyAvgDPM = sumDPM / Double(playerCount)
		self.lobbyAvgBestStreak = Double(sumStreak) / Double(playerCount)
	}

	func summary(for playerID: Player.ID) -> TDMPlayerSummary? {
		playerSummaries[playerID]
	}

	func scoreTimeline(for ownTeamID: Team.ID) -> [TDMScorePoint] {
		let enemyTeamID = finalScoresByTeam.keys.first { $0 != ownTeamID }
		return teamScoreHistory.map { sample in
			TDMScorePoint(
				timeMillis: sample.timeMillis,
				ownScore: sample.scores[ownTeamID] ?? 0,
				enemyScore: enemyTeamID.flatMap { sample.scores[$0] } ?? 0
			)
		}
	}

	func scoreRank(for playerID: Player.ID) -> Int {
		guard let mine = playerSummaries[playerID] else { return 1 }
		return 1 + playerSummaries.values.filter { $0.playerID != playerID && $0.score > mine.score }.count
	}

	func kpmRank(for playerID: Player.ID) -> Int {
		guard let mine = playerSummaries[playerID] else { return 1 }
		return 1 + playerSummaries.values.filter { $0.playerID != playerID && $0.killsPerMinute > mine.killsPerMinute + Double(0.0001) }.count
	}

	func dpmRank(for playerID: Player.ID) -> Int {
		guard let mine = playerSummaries[playerID] else { return 1 }
		return 1 + playerSummaries.values.filter { $0.playerID != playerID && $0.damagePerMinute > mine.damagePerMinute + Double(0.0001) }.count
	}

	func streakRank(for playerID: Player.ID) -> Int {
		guard let mine = playerSummaries[playerID] else { return 1 }
		return 1 + playerSummaries.values.filter { $0.playerID != playerID && $0.bestKillStreak > mine.bestKillStreak }.count
	}

	func killFeed(stageFilter: Int?, focusedPlayerID: Player.ID?) -> [TDMKillFeedEntry] {
		killFeedEntries.filter { entry in
			if let stageFilter, entry.stageNumber != stageFilter {
				return false
			}
			if let focusedPlayerID {
				return entry.killer == focusedPlayerID
					|| entry.victim == focusedPlayerID
					|| entry.assistants.contains(focusedPlayerID)
			}
			return true
		}
	}
}
