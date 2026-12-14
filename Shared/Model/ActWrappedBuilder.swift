import Foundation
import ValorantAPI

enum ActWrappedBuilder {
	static func availableActs(
		matches: [CompetitiveUpdate],
		detailsByID: [Match.ID: MatchDetails],
		summary: CareerSummary?,
		seasons: SeasonCollection.Accessor?
	) -> [ActWrappedActOption] {
		guard let seasons else { return [] }
		let currentAct = seasons.currentAct()
		var candidateIDs: Set<Act.ID> = []
		if let currentAct {
			candidateIDs.insert(currentAct.id)
		}
		for match in detailsByID.values {
			candidateIDs.insert(match.matchInfo.seasonID)
		}
		if let bySeason = summary?.competitiveInfo?.bySeason {
			for (seasonID, info) in bySeason where info.gameCount > 0 || info.competitiveTier > 0 {
				candidateIDs.insert(seasonID)
			}
		}
		for act in seasons.collection.actsInOrder.suffix(6) {
			candidateIDs.insert(act.id)
		}

		let options: [ActWrappedActOption] = candidateIDs.compactMap { actID in
			guard let resolvedAct = seasons.act(actID) else { return nil }
			let cachedCount = detailsByID.values.count { details in
				details.matchInfo.seasonID == actID || resolvedAct.timeSpan.contains(details.matchInfo.gameStart)
			}
			let summaryGames = summary?.competitiveInfo?.inSeason(actID)?.gameCount ?? 0
			let updateGames = matches.count { resolvedAct.timeSpan.contains($0.startTime) }
			let totalCount = max(cachedCount, summaryGames, updateGames)
			guard actID == currentAct?.id || totalCount > 0 else { return nil }
			return ActWrappedActOption(id: actID, act: resolvedAct, cachedCount: cachedCount, totalCount: totalCount)
		}

		return options.sorted { $0.act.timeSpan.start > $1.act.timeSpan.start }
	}

	static func build(_ input: ActWrappedBuildInput) -> ActWrappedReport {
		let actMatches = collectActDetails(act: input.act, detailsByID: input.detailsByID)
		let actUpdates = collectActUpdates(act: input.act, matches: input.matches, detailsByID: input.detailsByID)
		let uncachedIDs = collectUncachedIDs(act: input.act, matches: input.matches, detailsByID: input.detailsByID)

		let standardMatches = actMatches.filter { isEligibleStandardMatch($0) }
		let pool = standardMatches.isEmpty ? actMatches : standardMatches

		let combat = aggregateCombat(userID: input.userID, matches: pool, fallbackAll: actMatches)
		let topAgents = computeTopAgents(userID: input.userID, matches: pool)
		let mapStats = computeMapStats(userID: input.userID, matches: pool)
		let bestMap = pickBestMap(from: mapStats)
		let worstMap = pickWorstMap(from: mapStats, excluding: bestMap?.mapID)
		let bestDuo = computeBestDuo(userID: input.userID, matches: pool)
		let highlights = computeHighlights(userID: input.userID, matches: pool, seasons: input.seasons, act: input.act)
		let rankJourney = computeRankJourney(act: input.act, summary: input.summary, compUpdates: actUpdates)
		let persona = derivePersona(combat: combat, highlights: highlights, topAgents: topAgents)

		return ActWrappedReport(
			actID: input.act?.id,
			actTitle: input.act?.shortDisplayLabel ?? "Current Act",
			episodeSubtitle: input.act?.episode?.name,
			totalMatches: max(actMatches.count, actUpdates.count),
			cachedDetailedMatches: actMatches.count,
			uncachedMatchIDs: uncachedIDs,
			totalPlaytimeSeconds: combat.playtime,
			totalRounds: combat.rounds,
			standardMatches: pool.count,
			wins: combat.wins,
			losses: combat.losses,
			draws: combat.draws,
			winRate: combat.winRate,
			totalKills: combat.kills,
			totalDeaths: combat.deaths,
			totalAssists: combat.assists,
			kd: combat.kd,
			averageACS: combat.avgACS,
			averageADR: combat.avgADR,
			headshotPercent: combat.hsPercent,
			persona: persona,
			topAgents: topAgents,
			bestMap: bestMap,
			worstMap: worstMap,
			mapBreakdown: mapStats,
			favoriteWeapon: combat.topWeapon,
			bestMatch: combat.bestMatch,
			acesCount: highlights.aces,
			clutchesCount: highlights.clutches,
			biggestClutchSize: highlights.biggestClutch,
			mvpCount: highlights.mvps,
			firstBloodsCount: highlights.firstBloods,
			longestWinStreak: highlights.longestWinStreak,
			bestDuo: bestDuo,
			rankJourney: rankJourney,
			dailyShopsChecked: input.shopDaysInAct
		)
	}

	private static func isEligibleStandardMatch(_ details: MatchDetails) -> Bool {
		SessionRecapBuilder.isStandardBombMatch(details) || details.matchInfo.queueID == .premier
	}

	private static func collectActDetails(act: Act?, detailsByID: [Match.ID: MatchDetails]) -> [MatchDetails] {
		let filtered = detailsByID.values.filter { details in
			guard let act else { return true }
			return details.matchInfo.seasonID == act.id || act.timeSpan.contains(details.matchInfo.gameStart)
		}
		return filtered.sorted { $0.matchInfo.gameStart < $1.matchInfo.gameStart }
	}

	private static func collectActUpdates(
		act: Act?,
		matches: [CompetitiveUpdate],
		detailsByID: [Match.ID: MatchDetails]
	) -> [CompetitiveUpdate] {
		matches.filter { update in
			guard let act else { return true }
			if let details = detailsByID[update.id] {
				return details.matchInfo.seasonID == act.id || act.timeSpan.contains(details.matchInfo.gameStart)
			}
			return act.timeSpan.contains(update.startTime)
		}
		.sorted { $0.startTime < $1.startTime }
	}

	private static func collectUncachedIDs(
		act: Act?,
		matches: [CompetitiveUpdate],
		detailsByID: [Match.ID: MatchDetails]
	) -> [Match.ID] {
		matches.compactMap { update in
			guard detailsByID[update.id] == nil else { return nil }
			if let act, !act.timeSpan.contains(update.startTime) { return nil }
			return update.id
		}
	}
}

private extension ActWrappedBuilder {
	struct AggregatedCombat {
		var playtime: TimeInterval = Double(0)
		var rounds = 0
		var wins = 0
		var losses = 0
		var draws = 0
		var kills = 0
		var deaths = 0
		var assists = 0
		var score = 0
		var damage = 0
		var headshots = 0
		var totalHits = 0
		var topWeapon: ActWrappedWeaponStat?
		var bestMatch: ActWrappedBestMatch?

		var winRate: Double {
			let decided = wins + losses
			return decided > 0 ? Double(wins) * Double(100) / Double(decided) : Double(0)
		}

		var kd: Double {
			deaths > 0 ? Double(kills) / Double(deaths) : Double(kills)
		}

		var avgACS: Int {
			rounds > 0 ? score / rounds : 0
		}

		var avgADR: Int {
			rounds > 0 ? damage / rounds : 0
		}

		var hsPercent: Double {
			totalHits > 0 ? Double(headshots) * Double(100) / Double(totalHits) : Double(0)
		}
	}

	struct HighlightTotals {
		var aces = 0
		var clutches = 0
		var biggestClutch = 0
		var mvps = 0
		var firstBloods = 0
		var longestWinStreak = 0
	}

	static func aggregateCombat(
		userID: User.ID,
		matches: [MatchDetails],
		fallbackAll: [MatchDetails]
	) -> AggregatedCombat {
		var result = AggregatedCombat()
		result.playtime = fallbackAll.reduce(Double(0)) { $0 + $1.matchInfo.gameLength }
		var weaponKills: [Weapon.ID: Int] = [:]
		var totalWeaponKills = 0
		var bestACS = -1

		for match in matches {
			guard let player = match.players.firstElement(withID: userID),
				  let stats = player.stats else { continue }
			let matchRounds = max(1, stats.roundsPlayed)
			result.rounds += matchRounds
			result.kills += stats.kills
			result.deaths += stats.deaths
			result.assists += stats.assists
			result.score += stats.score

			let wonMatch = matchOutcome(for: player, in: match, result: &result)
			let acs = stats.score / matchRounds
			if acs > bestACS || (acs == bestACS && wonMatch) {
				bestACS = acs
				result.bestMatch = ActWrappedBestMatch(
					matchID: match.id,
					mapID: match.matchInfo.mapID,
					agentID: player.agentID,
					kills: stats.kills,
					deaths: stats.deaths,
					assists: stats.assists,
					acs: acs,
					won: wonMatch
				)
			}

			accumulateRoundDamage(userID: userID, match: match, result: &result)
			accumulateWeaponKills(userID: userID, match: match, weaponKills: &weaponKills, totalWeaponKills: &totalWeaponKills)
		}

		if let best = weaponKills.max(by: { $0.value < $1.value }), totalWeaponKills > 0 {
			let share = Double(best.value) * Double(100) / Double(totalWeaponKills)
			result.topWeapon = ActWrappedWeaponStat(weaponID: best.key, kills: best.value, sharePercent: share)
		}
		return result
	}

	static func matchOutcome(for player: Player, in match: MatchDetails, result: inout AggregatedCombat) -> Bool {
		let winner = match.teams.first(where: \.won)
		if let winner {
			if winner.id == player.teamID {
				result.wins += 1
				return true
			}
			result.losses += 1
			return false
		}
		result.draws += 1
		return false
	}

	static func accumulateRoundDamage(userID: User.ID, match: MatchDetails, result: inout AggregatedCombat) {
		for round in match.roundResults {
			for pStat in round.playerStats where pStat.subject == userID {
				for dmg in pStat.damageDealt {
					result.damage += dmg.damage
					result.headshots += dmg.headshots
					result.totalHits += dmg.headshots + dmg.bodyshots + dmg.legshots
				}
			}
		}
	}

	static func accumulateWeaponKills(
		userID: User.ID,
		match: MatchDetails,
		weaponKills: inout [Weapon.ID: Int],
		totalWeaponKills: inout Int
	) {
		for kill in match.kills where kill.killer == userID && kill.victim != userID {
			if kill.finishingDamage.type == .weapon,
			   let uuid = UUID(uuidString: kill.finishingDamage.source) {
				let weaponID = Weapon.ID(rawID: LowercaseUUID(uuid))
				weaponKills[weaponID, default: 0] += 1
				totalWeaponKills += 1
			}
		}
	}

	static func computeTopAgents(userID: User.ID, matches: [MatchDetails]) -> [ActWrappedAgentStat] {
		struct Accum {
			var matches = 0
			var wins = 0
			var kills = 0
			var deaths = 0
			var assists = 0
			var score = 0
			var rounds = 0
		}
		var byAgent: [Agent.ID: Accum] = [:]
		for match in matches {
			guard let player = match.players.firstElement(withID: userID),
				  let agentID = player.agentID,
				  let stats = player.stats else { continue }
			var item = byAgent[agentID] ?? Accum()
			item.matches += 1
			if match.teams.first(where: \.won)?.id == player.teamID {
				item.wins += 1
			}
			item.kills += stats.kills
			item.deaths += stats.deaths
			item.assists += stats.assists
			item.score += stats.score
			item.rounds += max(1, stats.roundsPlayed)
			byAgent[agentID] = item
		}
		return byAgent.map { agentID, acc in
			ActWrappedAgentStat(
				agentID: agentID,
				matches: acc.matches,
				wins: acc.wins,
				kills: acc.kills,
				deaths: acc.deaths,
				assists: acc.assists,
				totalScore: acc.score,
				totalRounds: acc.rounds
			)
		}
		.sorted {
			if $0.matches != $1.matches { return $0.matches > $1.matches }
			return $0.wins > $1.wins
		}
	}

	static func computeMapStats(userID: User.ID, matches: [MatchDetails]) -> [ActWrappedMapStat] {
		struct Accum {
			var matches = 0
			var wins = 0
			var losses = 0
			var score = 0
			var rounds = 0
		}
		var byMap: [MapID: Accum] = [:]
		for match in matches {
			guard let player = match.players.firstElement(withID: userID),
				  let stats = player.stats else { continue }
			var item = byMap[match.matchInfo.mapID] ?? Accum()
			item.matches += 1
			if let winner = match.teams.first(where: \.won) {
				if winner.id == player.teamID { item.wins += 1 } else { item.losses += 1 }
			}
			item.score += stats.score
			item.rounds += max(1, stats.roundsPlayed)
			byMap[match.matchInfo.mapID] = item
		}
		return byMap.map { mapID, acc in
			ActWrappedMapStat(
				mapID: mapID,
				matches: acc.matches,
				wins: acc.wins,
				losses: acc.losses,
				totalScore: acc.score,
				totalRounds: acc.rounds
			)
		}
		.sorted {
			if $0.winRate != $1.winRate { return $0.winRate > $1.winRate }
			return $0.matches > $1.matches
		}
	}

	static func pickBestMap(from maps: [ActWrappedMapStat]) -> ActWrappedMapStat? {
		let qualified = maps.filter { $0.matches >= 2 }
		let pool = qualified.isEmpty ? maps : qualified
		return pool.max {
			if $0.winRate != $1.winRate { return $0.winRate < $1.winRate }
			if $0.matches != $1.matches { return $0.matches < $1.matches }
			return $0.avgACS < $1.avgACS
		}
	}

	static func pickWorstMap(from maps: [ActWrappedMapStat], excluding bestID: MapID?) -> ActWrappedMapStat? {
		let candidates = maps.filter { $0.mapID != bestID }
		guard !candidates.isEmpty else { return nil }
		let qualified = candidates.filter { $0.matches >= 2 }
		let pool = qualified.isEmpty ? candidates : qualified
		return pool.min {
			if $0.winRate != $1.winRate { return $0.winRate < $1.winRate }
			return $0.avgACS < $1.avgACS
		}
	}

	static func computeBestDuo(userID: User.ID, matches: [MatchDetails]) -> ActWrappedDuoStat? {
		struct Accum {
			var name: String
			var matches = 0
			var wins = 0
		}
		var byPartner: [User.ID: Accum] = [:]
		for match in matches {
			guard let me = match.players.firstElement(withID: userID) else { continue }
			let wonMatch = match.teams.first(where: \.won)?.id == me.teamID
			for mate in match.players where mate.id != userID && mate.teamID == me.teamID && mate.partyID == me.partyID {
				let label = mate.gameName.isEmpty ? "Teammate" : mate.gameName
				var entry = byPartner[mate.id] ?? Accum(name: label)
				entry.matches += 1
				if wonMatch { entry.wins += 1 }
				if !mate.gameName.isEmpty { entry.name = mate.gameName }
				byPartner[mate.id] = entry
			}
		}
		guard let best = byPartner.max(by: {
			if $0.value.matches != $1.value.matches { return $0.value.matches < $1.value.matches }
			return $0.value.wins < $1.value.wins
		}) else {
			return nil
		}
		return ActWrappedDuoStat(playerID: best.key, displayName: best.value.name, matches: best.value.matches, wins: best.value.wins)
	}

	static func computeHighlights(
		userID: User.ID,
		matches: [MatchDetails],
		seasons: SeasonCollection.Accessor?,
		act: Act?
	) -> HighlightTotals {
		var totals = HighlightTotals()
		let report = AccoladesCalculator.compute(userID: userID, matches: matches, act: act, seasons: seasons)
		for item in report.allItems {
			switch item.type {
			case .aces: totals.aces = item.count
			case .mvp: totals.mvps = item.count
			case .firstBloods: totals.firstBloods = item.records.reduce(0) { $0 + $1.value }
			default: break
			}
		}

		var currentStreak = 0
		for match in matches {
			guard let me = match.players.firstElement(withID: userID) else { continue }
			if let winner = match.teams.first(where: \.won) {
				if winner.id == me.teamID {
					currentStreak += 1
					totals.longestWinStreak = max(totals.longestWinStreak, currentStreak)
				} else {
					currentStreak = 0
				}
			}
			accumulateClutchesAndFB(userID: userID, myTeamID: me.teamID, match: match, totals: &totals)
		}
		return totals
	}

	static func accumulateClutchesAndFB(
		userID: User.ID,
		myTeamID: Team.ID,
		match: MatchDetails,
		totals: inout HighlightTotals
	) {
		let teamByPlayer = Dictionary(match.players.map { ($0.id, $0.teamID) }, uniquingKeysWith: { first, _ in first })
		let allyTotal = max(1, match.players.count { $0.teamID == myTeamID })
		let enemyTotal = max(1, match.players.count { $0.teamID != myTeamID })

		for round in match.roundResults {
			let kills = round.playerStats.flatMap(\.kills).sorted { $0.roundTimeMillis < $1.roundTimeMillis }
			guard round.winningTeam == myTeamID else { continue }
			let isClutchCeremony = round.ceremony.range(of: "clutch", options: .caseInsensitive) != nil

			var allyAlive = allyTotal
			var enemyAlive = enemyTotal
			var deadSet: Set<Player.ID> = []
			var clutchOpponents = 0

			for kill in kills {
				deadSet.insert(kill.victim)
				if teamByPlayer[kill.victim] == myTeamID {
					allyAlive -= 1
					if allyAlive == 1 && !deadSet.contains(userID) {
						clutchOpponents = max(1, enemyAlive)
					}
				} else if teamByPlayer[kill.victim] != nil {
					enemyAlive -= 1
				}
			}
			if !deadSet.contains(userID) && (clutchOpponents > 0 || isClutchCeremony) {
				let enemiesBeat = max(1, clutchOpponents)
				totals.clutches += 1
				totals.biggestClutch = max(totals.biggestClutch, enemiesBeat)
			}
		}
	}

	static func computeRankJourney(
		act: Act?,
		summary: CareerSummary?,
		compUpdates: [CompetitiveUpdate]
	) -> ActWrappedRankJourney? {
		let actInfo = act.flatMap { summary?.competitiveInfo?.inSeason($0.id) }
		let ranked = compUpdates.filter { $0.tierAfterUpdate > 0 || $0.tierBeforeUpdate > 0 }
		guard actInfo != nil || !ranked.isEmpty else { return nil }

		let startTier = ranked.first(where: { $0.tierBeforeUpdate > 0 })?.tierBeforeUpdate
			?? ranked.first?.tierAfterUpdate
		let currentTier = actInfo?.competitiveTier ?? ranked.last(where: { $0.tierAfterUpdate > 0 })?.tierAfterUpdate
		let maxRankedTier = ranked.map(\.tierAfterUpdate).max()
		let peakTier = [actInfo?.actRank, actInfo?.competitiveTier, maxRankedTier]
			.compactMap { $0 }
			.filter { $0 > 0 }
			.max()
		let netRR = ranked.reduce(0) { $0 + $1.ratingEarned }
		let games = max(actInfo?.gameCount ?? 0, ranked.count)
		let wins = max(actInfo?.winCountIncludingPlacements ?? 0, ranked.count(where: { $0.ratingEarned > 0 }))

		return ActWrappedRankJourney(
			startTier: startTier,
			currentTier: currentTier,
			peakTier: peakTier,
			currentRR: actInfo?.adjustedRankedRating ?? ranked.last?.tierProgressAfterUpdate,
			netRR: netRR,
			competitiveWins: wins,
			competitiveGames: games
		)
	}

	static func derivePersona(
		combat: AggregatedCombat,
		highlights: HighlightTotals,
		topAgents: [ActWrappedAgentStat]
	) -> ActWrappedPersona {
		if highlights.clutches >= 4 {
			return ActWrappedPersona(
				title: "The Clutch Minister",
				subtitle: "\(highlights.clutches) rounds saved when last alive",
				icon: "shield.checkered",
				tintName: "gold"
			)
		}
		if combat.hsPercent >= Double(26) {
			return ActWrappedPersona(
				title: "Surgical Precision",
				subtitle: "\(String(format: "%.1f", combat.hsPercent))% headshot accuracy this Act",
				icon: "scope",
				tintName: "red"
			)
		}
		if combat.kd >= Double(1.25) || combat.avgACS >= 245 {
			return ActWrappedPersona(
				title: "Frontline Finisher",
				subtitle: "\(String(format: "%.2f", combat.kd)) K/D · \(combat.avgACS) average ACS",
				icon: "flame.fill",
				tintName: "red"
			)
		}
		if let top = topAgents.first, combat.wins + combat.losses >= 3 {
			let pickShare = Double(top.matches) * Double(100) / Double(max(1, topAgents.reduce(0) { $0 + $1.matches }))
			if pickShare >= Double(55) {
				return ActWrappedPersona(
					title: "Specialist Main",
					subtitle: "Locked your signature pick \(Int(pickShare.rounded()))% of games",
					icon: "person.badge.shield.checkmark.fill",
					tintName: "blue"
				)
			}
		}
		if combat.winRate >= Double(54) {
			return ActWrappedPersona(
				title: "Impact Climber",
				subtitle: "\(String(format: "%.1f", combat.winRate))% win rate across the Act",
				icon: "arrow.up.right.circle.fill",
				tintName: "green"
			)
		}
		return ActWrappedPersona(
			title: "Tactical Grinder",
			subtitle: "\(combat.rounds) rounds battled across the Act",
			icon: "bolt.shield.fill",
			tintName: "blue"
		)
	}
}
