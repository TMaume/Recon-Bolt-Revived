import ReconBoltWidgetCore
import Foundation
import ValorantAPI

extension ActWrappedAnalytics {
	// MARK: - Mechanics & Micro-Gameplay

	private struct MechanicsAccum {
		var headshots = 0
		var bodyshots = 0
		var legshots = 0
		var weaponKills: [Weapon.ID: Int] = [:]
		var totalWeaponKills = 0
		var enemyWeaponKillsOnMe: [Weapon.ID: Int] = [:]
		var totalDeathsByWeapon = 0
		var firstBloods = 0
		var firstDeaths = 0
		var tradesGotten = 0
		var untradedDeaths = 0
		var lateRoundKills = 0
		var twoKs = 0
		var threeKs = 0
		var fourKs = 0
		var aces = 0
		var fastestKillMs: Int?
		var fastestKillMap: MapID?
		var abilityKills = 0
		var meleeKills = 0
		var secondaryKills = 0
	}

	static func computeMechanics(input: ActWrappedBuildInput, pool: [MatchDetails]) -> ActWrappedMechanics {
		var acc = MechanicsAccum()
		for match in pool {
			guard let me = activeUser(in: match, from: input.targetUserIDs, fallback: input.primaryUserID) else { continue }
			let teamByPlayer = Dictionary(match.players.map { ($0.id, $0.teamID) }, uniquingKeysWith: { first, _ in first })
			for round in match.roundResults {
				accumulatePlayerRoundStats(round: round, myID: me.id, acc: &acc)
				accumulateRoundKillEvents(round: round, myID: me.id, myTeamID: me.teamID, mapID: match.matchInfo.mapID, teamByPlayer: teamByPlayer, acc: &acc)
			}
		}

		let topWeapons = acc.weaponKills
			.sorted { $0.value > $1.value }
			.prefix(5)
			.map { wID, count in
				let share = acc.totalWeaponKills > 0 ? Double(count) * Double(100) / Double(acc.totalWeaponKills) : Double(0)
				return ActWrappedWeaponStat(weaponID: wID, kills: count, sharePercent: share)
			}

		let deadliestEnemy = acc.enemyWeaponKillsOnMe
			.max { $0.value < $1.value }
			.map { wID, count in
				let share = acc.totalDeathsByWeapon > 0 ? Double(count) * Double(100) / Double(acc.totalDeathsByWeapon) : Double(0)
				return ActWrappedWeaponStat(weaponID: wID, kills: count, sharePercent: share)
			}

		return ActWrappedMechanics(
			headshots: acc.headshots,
			bodyshots: acc.bodyshots,
			legshots: acc.legshots,
			vandalKills: input.vandalID.flatMap { acc.weaponKills[$0] } ?? 0,
			phantomKills: input.phantomID.flatMap { acc.weaponKills[$0] } ?? 0,
			topWeapons: topWeapons,
			deadliestEnemyWeapon: deadliestEnemy,
			firstBloods: acc.firstBloods,
			firstDeaths: acc.firstDeaths,
			tradesGotten: acc.tradesGotten,
			untradedDeaths: acc.untradedDeaths,
			lateRoundKills: acc.lateRoundKills,
			twoKs: acc.twoKs,
			threeKs: acc.threeKs,
			fourKs: acc.fourKs,
			aces: acc.aces,
			fastestKillSeconds: acc.fastestKillMs.map { Double($0) / Double(1000) },
			fastestKillMapID: acc.fastestKillMap,
			abilityKills: acc.abilityKills,
			meleeKills: acc.meleeKills,
			secondaryFireKills: acc.secondaryKills
		)
	}

	private static func accumulatePlayerRoundStats(round: RoundResult, myID: User.ID, acc: inout MechanicsAccum) {
		for pStat in round.playerStats where pStat.subject == myID {
			for dmg in pStat.damageDealt {
				acc.headshots += dmg.headshots
				acc.bodyshots += dmg.bodyshots
				acc.legshots += dmg.legshots
			}
			switch pStat.kills.count {
			case 2: acc.twoKs += 1
			case 3: acc.threeKs += 1
			case 4: acc.fourKs += 1
			case 5...: acc.aces += 1
			default: break
			}
		}
	}

	private static func accumulateRoundKillEvents(
		round: RoundResult,
		myID: User.ID,
		myTeamID: Team.ID,
		mapID: MapID,
		teamByPlayer: [User.ID: Team.ID],
		acc: inout MechanicsAccum
	) {
		let roundKills = round.playerStats.flatMap(\.kills).sorted { $0.roundTimeMillis < $1.roundTimeMillis }
		if let first = roundKills.first {
			if first.killer == myID && first.victim != myID { acc.firstBloods += 1 }
			else if first.victim == myID { acc.firstDeaths += 1 }
		}

		for (idx, kill) in roundKills.enumerated() {
			if kill.killer == myID && kill.victim != myID {
				recordMyKill(kill: kill, idx: idx, roundKills: roundKills, myID: myID, myTeamID: myTeamID, mapID: mapID, teamByPlayer: teamByPlayer, acc: &acc)
			} else if kill.victim == myID {
				recordMyDeath(kill: kill, idx: idx, roundKills: roundKills, myTeamID: myTeamID, teamByPlayer: teamByPlayer, acc: &acc)
			}
		}
	}

	private static func recordMyKill(
		kill: Kill,
		idx: Int,
		roundKills: [Kill],
		myID: User.ID,
		myTeamID: Team.ID,
		mapID: MapID,
		teamByPlayer: [User.ID: Team.ID],
		acc: inout MechanicsAccum
	) {
		if kill.roundTimeMillis >= 45_000 { acc.lateRoundKills += 1 }
		if kill.roundTimeMillis > 200 && (acc.fastestKillMs == nil || kill.roundTimeMillis < acc.fastestKillMs!) {
			acc.fastestKillMs = kill.roundTimeMillis
			acc.fastestKillMap = mapID
		}
		switch kill.finishingDamage.type {
		case .weapon:
			if let uuid = UUID(uuidString: kill.finishingDamage.source) {
				let wID = Weapon.ID(rawID: LowercaseUUID(uuid))
				acc.weaponKills[wID, default: 0] += 1
				acc.totalWeaponKills += 1
			}
		case .ability: acc.abilityKills += 1
		case .melee: acc.meleeKills += 1
		default: break
		}
		if kill.finishingDamage.wasInSecondaryFireMode { acc.secondaryKills += 1 }
		let wasTrade = roundKills[0..<idx].contains { prior in
			prior.killer == kill.victim && teamByPlayer[prior.victim] == myTeamID && prior.victim != myID
				&& (kill.roundTimeMillis - prior.roundTimeMillis) <= 5000
		}
		if wasTrade { acc.tradesGotten += 1 }
	}

	private static func recordMyDeath(
		kill: Kill,
		idx: Int,
		roundKills: [Kill],
		myTeamID: Team.ID,
		teamByPlayer: [User.ID: Team.ID],
		acc: inout MechanicsAccum
	) {
		if kill.finishingDamage.type == .weapon, let uuid = UUID(uuidString: kill.finishingDamage.source) {
			let wID = Weapon.ID(rawID: LowercaseUUID(uuid))
			acc.enemyWeaponKillsOnMe[wID, default: 0] += 1
			acc.totalDeathsByWeapon += 1
		}
		if let killerID = kill.killer {
			let wasTraded = roundKills[(idx + 1)...].contains { later in
				later.victim == killerID && later.killer.flatMap { teamByPlayer[$0] } == myTeamID
					&& (later.roundTimeMillis - kill.roundTimeMillis) <= 5000
			}
			if !wasTraded { acc.untradedDeaths += 1 }
		}
	}

	// MARK: - Economy, Clutches & Wild Scenarios

	private struct EconomyAccum {
		var pistolWins = 0
		var pistolTotal = 0
		var pistolKillsByWeapon: [Weapon.ID: Int] = [:]
		var ecoWins = 0
		var ecoRounds = 0
		var forceWins = 0
		var forceRounds = 0
		var fullBuyWins = 0
		var fullBuyRounds = 0
		var fiveVFourWins = 0
		var fiveVFourTotal = 0
		var fourVFiveWins = 0
		var fourVFiveTotal = 0
		var plantsCount = 0
		var defusesCount = 0
		var siteCounts: [String: Int] = [:]
		var postPlantWins = 0
		var postPlantTotal = 0
		var biggestComeback: ActWrappedComeback?
		var longestMatch: ActWrappedLongestMatch?
	}

	static func computeEconomy(input: ActWrappedBuildInput, pool: [MatchDetails]) -> ActWrappedEconomy {
		var acc = EconomyAccum()
		for match in pool {
			guard let me = activeUser(in: match, from: input.targetUserIDs, fallback: input.primaryUserID) else { continue }
			processMatchEconomy(match: match, me: me, sidearmIDs: input.sidearmIDs, acc: &acc)
		}
		return ActWrappedEconomy(
			pistolWins: acc.pistolWins,
			pistolTotal: acc.pistolTotal,
			favoritePistolID: acc.pistolKillsByWeapon.max { $0.value < $1.value }?.key,
			ecoWins: acc.ecoWins,
			ecoRounds: acc.ecoRounds,
			forceWins: acc.forceWins,
			forceRounds: acc.forceRounds,
			fullBuyWins: acc.fullBuyWins,
			fullBuyRounds: acc.fullBuyRounds,
			fiveVFourWins: acc.fiveVFourWins,
			fiveVFourTotal: acc.fiveVFourTotal,
			fourVFiveWins: acc.fourVFiveWins,
			fourVFiveTotal: acc.fourVFiveTotal,
			biggestComeback: acc.biggestComeback,
			longestMatch: acc.longestMatch,
			plantsCount: acc.plantsCount,
			defusesCount: acc.defusesCount,
			topPlantSite: acc.siteCounts.max { $0.value < $1.value }?.key,
			postPlantWins: acc.postPlantWins,
			postPlantTotal: acc.postPlantTotal
		)
	}

	private static func processMatchEconomy(
		match: MatchDetails,
		me: Player,
		sidearmIDs: Set<Weapon.ID>,
		acc: inout EconomyAccum
	) {
		let wonMatch = match.teams.first(where: \.won)?.id == me.teamID
		let halfLength = match.matchInfo.queueID == .swiftplay ? 4 : 12
		let regRounds = halfLength * 2
		let teamByPlayer = Dictionary(match.players.map { ($0.id, $0.teamID) }, uniquingKeysWith: { first, _ in first })

		var myScore = 0
		var enemyScore = 0
		var maxDeficit = 0
		var deficitSnapshot = ""

		for round in match.roundResults.sorted(by: { $0.number < $1.number }) {
			let wonRound = round.winningTeam == me.teamID
			let isPistol = round.number == 0 || round.number == halfLength
			recordRoundBuyAndPistol(round: round, meID: me.id, wonRound: wonRound, isPistol: isPistol, sidearmIDs: sidearmIDs, acc: &acc)
			recordManAdvantageAndSpike(round: round, me: me, wonRound: wonRound, teamByPlayer: teamByPlayer, acc: &acc)
			if wonRound { myScore += 1 } else { enemyScore += 1 }
			let deficit = enemyScore - myScore
			if deficit > maxDeficit {
				maxDeficit = deficit
				deficitSnapshot = "\(myScore)–\(enemyScore)"
			}
		}

		if wonMatch && maxDeficit >= 3 && maxDeficit > (acc.biggestComeback?.maxDeficit ?? 0) {
			acc.biggestComeback = ActWrappedComeback(
				matchID: match.id,
				mapID: match.matchInfo.mapID,
				maxDeficit: maxDeficit,
				scoreAtDeficit: deficitSnapshot,
				finalScore: "\(myScore)–\(enemyScore)"
			)
		}

		let roundCount = match.roundResults.count
		if roundCount > (acc.longestMatch?.totalRounds ?? 0) {
			acc.longestMatch = ActWrappedLongestMatch(
				matchID: match.id,
				mapID: match.matchInfo.mapID,
				totalRounds: roundCount,
				overtimeRounds: max(0, (roundCount - regRounds + 1) / 2),
				finalScore: "\(myScore)–\(enemyScore)",
				durationSeconds: match.matchInfo.gameLength,
				won: wonMatch
			)
		}
	}

	private static func recordRoundBuyAndPistol(
		round: RoundResult,
		meID: User.ID,
		wonRound: Bool,
		isPistol: Bool,
		sidearmIDs: Set<Weapon.ID>,
		acc: inout EconomyAccum
	) {
		if isPistol {
			acc.pistolTotal += 1
			if wonRound { acc.pistolWins += 1 }
		}
		guard let myStats = round.playerStats.first(where: { $0.subject == meID }) else { return }
		if !isPistol {
			let loadout = myStats.economy.loadoutValue
			if loadout < 2000 {
				acc.ecoRounds += 1
				if wonRound { acc.ecoWins += 1 }
			} else if loadout < 3900 {
				acc.forceRounds += 1
				if wonRound { acc.forceWins += 1 }
			} else {
				acc.fullBuyRounds += 1
				if wonRound { acc.fullBuyWins += 1 }
			}
		}
		guard isPistol else { return }
		for kill in myStats.kills where kill.finishingDamage.type == .weapon {
			if let uuid = UUID(uuidString: kill.finishingDamage.source) {
				let wID = Weapon.ID(rawID: LowercaseUUID(uuid))
				if sidearmIDs.isEmpty || sidearmIDs.contains(wID) {
					acc.pistolKillsByWeapon[wID, default: 0] += 1
				}
			}
		}
	}

	private static func recordManAdvantageAndSpike(
		round: RoundResult,
		me: Player,
		wonRound: Bool,
		teamByPlayer: [User.ID: Team.ID],
		acc: inout EconomyAccum
	) {
		let kills = round.playerStats.flatMap(\.kills).sorted { $0.roundTimeMillis < $1.roundTimeMillis }
		if let firstKill = kills.first {
			if let killerTeam = firstKill.killer.flatMap({ teamByPlayer[$0] }), killerTeam == me.teamID {
				acc.fiveVFourTotal += 1
				if wonRound { acc.fiveVFourWins += 1 }
			} else if teamByPlayer[firstKill.victim] == me.teamID {
				acc.fourVFiveTotal += 1
				if wonRound { acc.fourVFiveWins += 1 }
			}
		}
		if let plant = round.plant {
			if plant.actor == me.id { acc.plantsCount += 1 }
			if let site = round.plantSite, !site.isEmpty { acc.siteCounts[site, default: 0] += 1 }
			if teamByPlayer[plant.actor] == me.teamID {
				acc.postPlantTotal += 1
				if wonRound { acc.postPlantWins += 1 }
			}
		}
		if let defusal = round.defusal, defusal.actor == me.id {
			acc.defusesCount += 1
		}
	}

	// MARK: - Social, Stack & Nemesis

	private struct SocialAccum {
		var stacks: [Int: (matches: Int, wins: Int, kills: Int, deaths: Int)] = [:]
		var friends: [User.ID: (name: String, matches: Int, wins: Int)] = [:]
		var synergy: [User.ID: (name: String, givenToYou: Int, youGave: Int)] = [:]
		var enemyAgentDeaths: [Agent.ID: Int] = [:]
		var rivals: [User.ID: (name: String, matches: Set<Match.ID>, killedYou: Int, youKilled: Int)] = [:]
	}

	static func computeSocial(input: ActWrappedBuildInput, pool: [MatchDetails]) -> ActWrappedSocial {
		var acc = SocialAccum()
		for match in pool {
			guard let me = activeUser(in: match, from: input.targetUserIDs, fallback: input.primaryUserID),
				  let myStats = me.stats else { continue }
			let won = match.teams.first(where: \.won)?.id == me.teamID
			let partyMates = match.players.filter { $0.teamID == me.teamID && $0.partyID == me.partyID }
			let stackSize = max(1, min(5, partyMates.count))

			var sAcc = acc.stacks[stackSize] ?? (0, 0, 0, 0)
			sAcc.matches += 1
			if won { sAcc.wins += 1 }
			sAcc.kills += myStats.kills
			sAcc.deaths += myStats.deaths
			acc.stacks[stackSize] = sAcc

			let fallbackTeammate = String(localized: "Teammate")
			for mate in partyMates where mate.id != me.id && !input.targetUserIDs.contains(mate.id) {
				let resolvedName = !mate.gameName.isEmpty
					? mate.gameName
					: (input.resolvedPlayerNames[mate.id] ?? fallbackTeammate)
				var fAcc = acc.friends[mate.id] ?? (resolvedName, 0, 0)
				fAcc.matches += 1
				if won { fAcc.wins += 1 }
				if !mate.gameName.isEmpty {
					fAcc.name = mate.gameName
				} else if fAcc.name == fallbackTeammate, let known = input.resolvedPlayerNames[mate.id] {
					fAcc.name = known
				}
				acc.friends[mate.id] = fAcc
			}
			recordSynergyAndRivals(match: match, me: me, resolvedNames: input.resolvedPlayerNames, acc: &acc)
		}
		return finalizeSocial(acc)
	}

	private static func recordSynergyAndRivals(
		match: MatchDetails,
		me: Player,
		resolvedNames: [User.ID: String],
		acc: inout SocialAccum
	) {
		let playersByID = Dictionary(match.players.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
		func playerName(_ player: Player, fallback: String) -> String {
			if !player.gameName.isEmpty { return player.gameName }
			return resolvedNames[player.id] ?? fallback
		}

		for kill in match.kills {
			if kill.killer == me.id && kill.victim != me.id {
				for aID in kill.assistants where aID != me.id {
					if let ally = playersByID[aID] {
						var syn = acc.synergy[aID] ?? (playerName(ally, fallback: String(localized: "Ally")), 0, 0)
						if !ally.gameName.isEmpty { syn.name = ally.gameName }
						syn.givenToYou += 1
						acc.synergy[aID] = syn
					}
				}
				if let enemy = playersByID[kill.victim], enemy.teamID != me.teamID {
					var rAcc = acc.rivals[enemy.id] ?? (playerName(enemy, fallback: String(localized: "Rival")), [], 0, 0)
					if !enemy.gameName.isEmpty { rAcc.name = enemy.gameName }
					rAcc.matches.insert(match.id)
					rAcc.youKilled += 1
					acc.rivals[enemy.id] = rAcc
				}
			} else if kill.victim == me.id {
				if let killerID = kill.killer, let enemy = playersByID[killerID], enemy.teamID != me.teamID {
					if let agentID = enemy.agentID { acc.enemyAgentDeaths[agentID, default: 0] += 1 }
					var rAcc = acc.rivals[enemy.id] ?? (playerName(enemy, fallback: String(localized: "Rival")), [], 0, 0)
					if !enemy.gameName.isEmpty { rAcc.name = enemy.gameName }
					rAcc.matches.insert(match.id)
					rAcc.killedYou += 1
					acc.rivals[enemy.id] = rAcc
				}
			} else if kill.assistants.contains(me.id), let killerID = kill.killer, let ally = playersByID[killerID], ally.teamID == me.teamID {
				var syn = acc.synergy[ally.id] ?? (playerName(ally, fallback: String(localized: "Ally")), 0, 0)
				if !ally.gameName.isEmpty { syn.name = ally.gameName }
				syn.youGave += 1
				acc.synergy[ally.id] = syn
			}
		}
	}

	private static func finalizeSocial(_ acc: SocialAccum) -> ActWrappedSocial {
		let stackBreakdown = acc.stacks.map { size, val in
			ActWrappedStackStat(partySize: size, matches: val.matches, wins: val.wins, kills: val.kills, deaths: val.deaths)
		}.sorted { $0.partySize < $1.partySize }

		let duoStats = acc.friends.map { ActWrappedDuoStat(playerID: $0.key, displayName: $0.value.name, matches: $0.value.matches, wins: $0.value.wins) }
		let bestDuo = duoStats.max { $0.matches != $1.matches ? $0.matches < $1.matches : $0.wins < $1.wins }
		let qualified = duoStats.filter { $0.matches >= 2 }
		let friendPool = qualified.isEmpty ? duoStats : qualified
		let luckyCharm = friendPool.max { $0.winRate != $1.winRate ? $0.winRate < $1.winRate : $0.matches < $1.matches }
		let jinxFriend = friendPool.filter { $0.playerID != luckyCharm?.playerID }
			.min { $0.winRate != $1.winRate ? $0.winRate < $1.winRate : $0.matches > $1.matches }

		let bestSynergy = acc.synergy
			.map { ActWrappedSynergyStat(playerID: $0.key, displayName: $0.value.name, assistsGivenToYou: $0.value.givenToYou, assistsYouGave: $0.value.youGave) }
			.max { $0.totalCombined < $1.totalCombined }

		let topNemesisAgent = acc.enemyAgentDeaths.max { $0.value < $1.value }
		let nemesisPlayer = acc.rivals.filter { $0.value.matches.count >= 2 }
			.map { ActWrappedRivalStat(playerID: $0.key, displayName: $0.value.name, matchesFaced: $0.value.matches.count, timesKilledYou: $0.value.killedYou, timesYouKilled: $0.value.youKilled) }
			.max { $0.timesKilledYou < $1.timesKilledYou }

		return ActWrappedSocial(
			stackBreakdown: stackBreakdown,
			bestDuo: bestDuo,
			luckyCharm: luckyCharm,
			jinxFriend: jinxFriend,
			bestSynergy: bestSynergy,
			nemesisAgentID: topNemesisAgent?.key,
			nemesisAgentDeaths: topNemesisAgent?.value ?? 0,
			nemesisPlayer: nemesisPlayer
		)
	}
}
