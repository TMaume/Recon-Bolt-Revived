import ReconBoltWidgetCore
import Foundation
import ValorantAPI

enum ActWrappedBuilder {
	static func availableActs(
		matches: [CompetitiveUpdate],
		detailsByID: [Match.ID: MatchDetails],
		summaries: [CareerSummary],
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
		for summary in summaries {
			if let bySeason = summary.competitiveInfo?.bySeason {
				for (seasonID, info) in bySeason where info.gameCount > 0 || info.competitiveTier > 0 {
					candidateIDs.insert(seasonID)
				}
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
			let summaryGames = summaries.compactMap { $0.competitiveInfo?.inSeason(actID)?.gameCount }.max() ?? 0
			let updateGames = matches.count { resolvedAct.timeSpan.contains($0.startTime) }
			let totalCount = max(cachedCount, summaryGames, updateGames)
			guard actID == currentAct?.id || totalCount > 0 else { return nil }
			return ActWrappedActOption(id: actID, act: resolvedAct, cachedCount: cachedCount, totalCount: totalCount)
		}

		return options.sorted { $0.act.timeSpan.start > $1.act.timeSpan.start }
	}

	static func build(_ input: ActWrappedBuildInput) -> ActWrappedReport {
		let mergedMatches = deduplicatedMatches(from: input.matchesByUser)
		let actMatches = collectActDetails(act: input.act, targetUserIDs: input.targetUserIDs, detailsByID: input.detailsByID)
		let actUpdates = collectActUpdates(act: input.act, matches: mergedMatches, detailsByID: input.detailsByID)
		let uncachedIDs = collectUncachedIDs(act: input.act, matches: mergedMatches, detailsByID: input.detailsByID)

		let standardMatches = actMatches.filter { isEligibleStandardMatch($0) }
		let pool = standardMatches.isEmpty ? actMatches : standardMatches

		let combat = aggregateCombat(input: input, matches: pool, fallbackAll: actMatches)
		let topAgents = computeTopAgents(input: input, matches: pool)
		let mapStats = computeMapStats(input: input, matches: pool)
		let bestMap = pickBestMap(from: mapStats)
		let worstMap = pickWorstMap(from: mapStats, excluding: bestMap?.mapID)
		let highlights = computeHighlights(input: input, matches: pool, seasons: input.seasons, act: input.act)
		let rankJourney = computeRankJourney(input: input, compUpdates: actUpdates)

		let chronotype = ActWrappedAnalytics.computeChronotype(
			input: input,
			pool: pool,
			allActMatches: actMatches,
			actUpdates: actUpdates
		)
		let mechanics = ActWrappedAnalytics.computeMechanics(input: input, pool: pool)
		let spatial = ActWrappedAnalytics.computeSpatial(input: input, pool: pool, mapBreakdown: mapStats)
		let economy = ActWrappedAnalytics.computeEconomy(input: input, pool: pool)
		let social = ActWrappedAnalytics.computeSocial(input: input, pool: pool)
		let narrative = computeNarrative(
			input: input,
			pool: pool,
			actUpdates: actUpdates,
			combat: combat,
			rankJourney: rankJourney
		)
		let persona = derivePersona(combat: combat, highlights: highlights, topAgents: topAgents, chronotype: chronotype)
		let badges = computeBadges(
			combat: combat,
			highlights: highlights,
			chronotype: chronotype,
			mechanics: mechanics,
			economy: economy,
			social: social,
			narrative: narrative
		)
		let records = computeAllTimeRecords(input: input, currentBest: combat.bestMatch, hsPercent: combat.hsPercent, winStreak: narrative.longestWinStreak)

		let weaponQuiz = makeWeaponQuiz(mechanics: mechanics, weaponNames: input.weaponNames)
		let agentQuiz = makeAgentQuiz(topAgents: topAgents, agentNames: input.agentNames)
		let mapQuiz = makeMapQuiz(worstMap: worstMap, mapBreakdown: mapStats, spatial: spatial, mapNames: input.mapNames)

		return ActWrappedReport(
			actID: input.act?.id,
			actTitle: input.act?.shortDisplayLabel ?? String(localized: "Current Act"),
			episodeSubtitle: input.act?.episode?.name,
			isMergedAccounts: input.isMergedAccounts,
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
			acesCount: mechanics.aces,
			clutchesCount: highlights.clutches,
			biggestClutchSize: highlights.biggestClutch,
			mvpCount: highlights.mvps,
			firstBloodsCount: mechanics.firstBloods,
			longestWinStreak: narrative.longestWinStreak,
			bestDuo: social.bestDuo,
			rankJourney: rankJourney,
			dailyShopsChecked: input.storeSummary.dailyShopsChecked,
			chronotype: chronotype,
			mechanics: mechanics,
			spatial: spatial,
			economy: economy,
			narrative: narrative,
			social: social,
			store: input.storeSummary,
			reconStats: input.reconStats,
			badges: badges,
			allTimeRecords: records,
			weaponQuiz: weaponQuiz,
			agentQuiz: agentQuiz,
			mapQuiz: mapQuiz
		)
	}

	static func deduplicatedMatches(from matchesByUser: [User.ID: [CompetitiveUpdate]]) -> [CompetitiveUpdate] {
		var seen: Set<Match.ID> = []
		var result: [CompetitiveUpdate] = []
		for list in matchesByUser.values {
			for item in list where seen.insert(item.id).inserted {
				result.append(item)
			}
		}
		return result.sorted { $0.startTime < $1.startTime }
	}

	private static func isEligibleStandardMatch(_ details: MatchDetails) -> Bool {
		SessionRecapBuilder.isStandardBombMatch(details) || details.matchInfo.queueID == .premier
	}

	private static func collectActDetails(
		act: Act?,
		targetUserIDs: Set<User.ID>,
		detailsByID: [Match.ID: MatchDetails]
	) -> [MatchDetails] {
		let filtered = detailsByID.values.filter { details in
			guard details.players.contains(where: { targetUserIDs.contains($0.id) }) else { return false }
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
		var clutches = 0
		var biggestClutch = 0
		var mvps = 0
	}

	static func aggregateCombat(
		input: ActWrappedBuildInput,
		matches: [MatchDetails],
		fallbackAll: [MatchDetails]
	) -> AggregatedCombat {
		var result = AggregatedCombat()
		result.playtime = fallbackAll.reduce(Double(0)) { $0 + $1.matchInfo.gameLength }
		var weaponKills: [Weapon.ID: Int] = [:]
		var totalWeaponKills = 0
		var bestACS = -1

		for match in matches {
			guard let player = ActWrappedAnalytics.activeUser(in: match, from: input.targetUserIDs, fallback: input.primaryUserID),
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

			accumulateRoundDamage(userID: player.id, match: match, result: &result)
			accumulateWeaponKills(userID: player.id, match: match, weaponKills: &weaponKills, totalWeaponKills: &totalWeaponKills)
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

	static func computeTopAgents(input: ActWrappedBuildInput, matches: [MatchDetails]) -> [ActWrappedAgentStat] {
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
			guard let player = ActWrappedAnalytics.activeUser(in: match, from: input.targetUserIDs, fallback: input.primaryUserID),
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

	static func computeMapStats(input: ActWrappedBuildInput, matches: [MatchDetails]) -> [ActWrappedMapStat] {
		struct Accum {
			var matches = 0
			var wins = 0
			var losses = 0
			var score = 0
			var rounds = 0
			var atkWins = 0
			var atkRounds = 0
			var defWins = 0
			var defRounds = 0
		}
		var byMap: [MapID: Accum] = [:]
		for match in matches {
			guard let player = ActWrappedAnalytics.activeUser(in: match, from: input.targetUserIDs, fallback: input.primaryUserID),
				  let stats = player.stats else { continue }
			var item = byMap[match.matchInfo.mapID] ?? Accum()
			item.matches += 1
			if let winner = match.teams.first(where: \.won) {
				if winner.id == player.teamID { item.wins += 1 } else { item.losses += 1 }
			}
			item.score += stats.score
			item.rounds += max(1, stats.roundsPlayed)

			for round in match.roundResults {
				let isAtk = ActWrappedAnalytics.isAttackRound(round: round, teamID: player.teamID, queueID: match.matchInfo.queueID)
				let wonRound = round.winningTeam == player.teamID
				if isAtk {
					item.atkRounds += 1
					if wonRound { item.atkWins += 1 }
				} else {
					item.defRounds += 1
					if wonRound { item.defWins += 1 }
				}
			}
			byMap[match.matchInfo.mapID] = item
		}
		return byMap.map { mapID, acc in
			ActWrappedMapStat(
				mapID: mapID,
				matches: acc.matches,
				wins: acc.wins,
				losses: acc.losses,
				totalScore: acc.score,
				totalRounds: acc.rounds,
				attackWins: acc.atkWins,
				attackRounds: acc.atkRounds,
				defenseWins: acc.defWins,
				defenseRounds: acc.defRounds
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

	static func computeHighlights(
		input: ActWrappedBuildInput,
		matches: [MatchDetails],
		seasons: SeasonCollection.Accessor?,
		act: Act?
	) -> HighlightTotals {
		var totals = HighlightTotals()
		var mvpMatches = 0
		for match in matches {
			guard let me = ActWrappedAnalytics.activeUser(in: match, from: input.targetUserIDs, fallback: input.primaryUserID),
				  let myStats = me.stats else { continue }
			let topMatchScore = match.players.compactMap(\.stats?.score).max() ?? -1
			if myStats.score >= topMatchScore && topMatchScore > 0 {
				mvpMatches += 1
			}
			accumulateClutches(userID: me.id, myTeamID: me.teamID, match: match, totals: &totals)
		}
		totals.mvps = mvpMatches
		return totals
	}

	static func accumulateClutches(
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
		input: ActWrappedBuildInput,
		compUpdates: [CompetitiveUpdate]
	) -> ActWrappedRankJourney? {
		let primarySummary = input.summariesByUser[input.primaryUserID]
		let actInfo = input.act.flatMap { primarySummary?.competitiveInfo?.inSeason($0.id) }
		let primaryUpdates = input.matchesByUser[input.primaryUserID] ?? []
		let actPrimaryUpdates = compUpdates.filter { update in
			primaryUpdates.contains(where: { $0.id == update.id })
		}
		let ranked = (actPrimaryUpdates.isEmpty ? compUpdates : actPrimaryUpdates)
			.filter { $0.tierAfterUpdate > 0 || $0.tierBeforeUpdate > 0 }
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

	static func computeNarrative(
		input: ActWrappedBuildInput,
		pool: [MatchDetails],
		actUpdates: [CompetitiveUpdate],
		combat: AggregatedCombat,
		rankJourney: ActWrappedRankJourney?
	) -> ActWrappedNarrative {
		let primaryMatches = Set((input.matchesByUser[input.primaryUserID] ?? []).map(\.id))
		let rankedUpdates = actUpdates.filter {
			($0.tierAfterUpdate > 0 || $0.tierBeforeUpdate > 0)
				&& (primaryMatches.isEmpty || primaryMatches.contains($0.id))
		}
		let rrTimeline: [ActWrappedRRPoint] = rankedUpdates.enumerated().map { idx, update in
			let elo = update.tierAfterUpdate * 100 + update.tierProgressAfterUpdate
			return ActWrappedRRPoint(
				id: idx,
				date: update.startTime,
				elo: elo,
				tier: update.tierAfterUpdate,
				delta: update.ratingEarned,
				isPromo: update.tierBeforeUpdate > 0 && update.tierAfterUpdate > update.tierBeforeUpdate,
				isDerank: update.tierBeforeUpdate > 0 && update.tierAfterUpdate < update.tierBeforeUpdate
			)
		}

		var winStreak = 0
		var maxWinStreak = 0
		var lossStreak = 0
		var maxLossStreak = 0
		var bounceWins = 0
		var bounceTotal = 0
		var stolenLosses = 0
		var carriedWins = 0

		for match in pool {
			guard let me = ActWrappedAnalytics.activeUser(in: match, from: input.targetUserIDs, fallback: input.primaryUserID),
				  let stats = me.stats,
				  let winner = match.teams.first(where: \.won) else { continue }
			let won = winner.id == me.teamID
			let teamScores = match.players.filter { $0.teamID == me.teamID }.compactMap(\.stats?.score).sorted(by: >)
			let isTeamMVP = stats.score >= (teamScores.first ?? 0) && stats.score > 0
			let acs = stats.score / max(1, stats.roundsPlayed)

			if lossStreak >= 2 {
				bounceTotal += 1
				if won { bounceWins += 1 }
			}

			if won {
				winStreak += 1
				maxWinStreak = max(maxWinStreak, winStreak)
				lossStreak = 0
				let bottomCutoff = teamScores.count >= 4 ? teamScores[teamScores.count - 2] : 0
				if acs < 150 || (teamScores.count >= 4 && stats.score <= bottomCutoff) {
					carriedWins += 1
				}
			} else {
				lossStreak += 1
				maxLossStreak = max(maxLossStreak, lossStreak)
				winStreak = 0
				if isTeamMVP || acs >= 230 {
					stolenLosses += 1
				}
			}
		}

		let prevDelta = computePreviousActDelta(input: input, currentCombat: combat, currentRank: rankJourney)
		let goalSummary: ActWrappedGoalSummary? = input.seasonGoal.map { goal in
			let curTier = rankJourney?.currentTier ?? goal.baselineTier
			let curRR = rankJourney?.currentRR ?? goal.baselineRR
			let curElo = curTier * 100 + curRR
			let targetElo = goal.targetTier * 100
			let span = max(1, targetElo - goal.baselineElo)
			let progress = min(Double(1), max(Double(0), Double(curElo - goal.baselineElo) / Double(span)))
			return ActWrappedGoalSummary(
				targetTier: goal.targetTier,
				currentTier: curTier,
				progress: progress,
				isReached: curTier >= goal.targetTier
			)
		}

		return ActWrappedNarrative(
			rrTimeline: rrTimeline,
			longestWinStreak: maxWinStreak,
			longestLossStreak: maxLossStreak,
			bounceBackWins: bounceWins,
			bounceBackTotal: bounceTotal,
			stolenLosses: stolenLosses,
			carriedWins: carriedWins,
			previousActDelta: prevDelta,
			goalSummary: goalSummary
		)
	}

	static func computePreviousActDelta(
		input: ActWrappedBuildInput,
		currentCombat: AggregatedCombat,
		currentRank: ActWrappedRankJourney?
	) -> ActWrappedActDelta? {
		guard let currentAct = input.act,
			  let seasons = input.seasons else { return nil }
		let acts = seasons.collection.actsInOrder
		guard let idx = acts.firstIndex(where: { $0.id == currentAct.id }), idx > 0 else { return nil }
		let prevAct = acts[idx - 1]
		let prevAll = collectActDetails(act: prevAct, targetUserIDs: input.targetUserIDs, detailsByID: input.detailsByID)
		let prevStd = prevAll.filter { isEligibleStandardMatch($0) }
		let prevPool = prevStd.isEmpty ? prevAll : prevStd
		guard !prevPool.isEmpty else { return nil }

		let prevCombat = aggregateCombat(input: input, matches: prevPool, fallbackAll: prevAll)
		let prevSummaryTier = input.summariesByUser[input.primaryUserID]?.competitiveInfo?.inSeason(prevAct.id)?.competitiveTier
		let tierDelta: Int = {
			guard let cur = currentRank?.currentTier, let prev = prevSummaryTier, cur > 0, prev > 0 else { return 0 }
			return cur - prev
		}()
		return ActWrappedActDelta(
			previousActLabel: prevAct.shortDisplayLabel,
			hsDelta: currentCombat.hsPercent - prevCombat.hsPercent,
			acsDelta: currentCombat.avgACS - prevCombat.avgACS,
			kdDelta: currentCombat.kd - prevCombat.kd,
			winRateDelta: currentCombat.winRate - prevCombat.winRate,
			hoursDelta: (currentCombat.playtime - prevCombat.playtime) / Double(3600),
			tierDelta: tierDelta
		)
	}

	static func derivePersona(
		combat: AggregatedCombat,
		highlights: HighlightTotals,
		topAgents: [ActWrappedAgentStat],
		chronotype: ActWrappedChronotype
	) -> ActWrappedPersona {
		if highlights.clutches >= 4 {
			let hype = highlights.clutches == 1
				? String(localized: "1 round saved as the last player standing.")
				: String(localized: "\(highlights.clutches) rounds saved as the last player standing.")
			let roast = highlights.clutches == 1
				? String(localized: "Your teammates love dying early just to watch you sweat 1 time.")
				: String(localized: "Your teammates love dying early just to watch you sweat \(highlights.clutches) times.")
			return ActWrappedPersona(
				title: String(localized: "The Clutch Minister"),
				hypeSubtitle: hype,
				roastSubtitle: roast,
				icon: "shield.checkered",
				tintName: "gold"
			)
		}
		if combat.hsPercent >= Double(26) {
			return ActWrappedPersona(
				title: String(localized: "Surgical Precision"),
				hypeSubtitle: String(localized: "\(String(format: "%.1f", combat.hsPercent))% headshot accuracy this Act."),
				roastSubtitle: String(localized: "All aim, \(String(format: "%.1f", combat.hsPercent))% HS — body shots are beneath you apparently."),
				icon: "scope",
				tintName: "red"
			)
		}
		if combat.kd >= Double(1.25) || combat.avgACS >= 245 {
			return ActWrappedPersona(
				title: String(localized: "Frontline Finisher"),
				hypeSubtitle: String(localized: "\(String(format: "%.2f", combat.kd)) K/D · \(combat.avgACS) average ACS."),
				roastSubtitle: String(localized: "Your back must hurt from carrying \(combat.avgACS) ACS lobbies."),
				icon: "flame.fill",
				tintName: "red"
			)
		}
		if chronotype.nightMatches >= 6 && chronotype.nightWinRate > chronotype.dayWinRate + Double(6) {
			return ActWrappedPersona(
				title: String(localized: "Night Owl Demon"),
				hypeSubtitle: String(localized: "\(String(format: "%.0f", chronotype.nightWinRate))% WR after 22h — built for late-night queues."),
				roastSubtitle: String(localized: "Sleep schedule sacrificed for \(String(format: "%.0f", chronotype.nightWinRate))% night WR."),
				icon: "moon.stars.fill",
				tintName: "blue"
			)
		}
		if let top = topAgents.first, combat.wins + combat.losses >= 3 {
			let pickShare = Double(top.matches) * Double(100) / Double(max(1, topAgents.reduce(0) { $0 + $1.matches }))
			if pickShare >= Double(55) {
				let pct = Int(pickShare.rounded())
				return ActWrappedPersona(
					title: String(localized: "Specialist Main"),
					hypeSubtitle: String(localized: "Locked your signature pick \(pct)% of games."),
					roastSubtitle: String(localized: "Instalocked the same agent \(pct)% of the time. No regrets?"),
					icon: "person.badge.shield.checkmark.fill",
					tintName: "blue"
				)
			}
		}
		if combat.winRate >= Double(54) {
			return ActWrappedPersona(
				title: String(localized: "Impact Climber"),
				hypeSubtitle: String(localized: "\(String(format: "%.1f", combat.winRate))% win rate across the Act."),
				roastSubtitle: String(localized: "\(String(format: "%.1f", combat.winRate))% WR — Riot's losers queue hasn't found you yet."),
				icon: "arrow.up.right.circle.fill",
				tintName: "green"
			)
		}
		return ActWrappedPersona(
			title: String(localized: "Tactical Grinder"),
			hypeSubtitle: combat.rounds == 1
				? String(localized: "1 round battled across the Act.")
				: String(localized: "\(combat.rounds) rounds battled across the Act."),
			roastSubtitle: combat.rounds == 1
				? String(localized: "1 round deep and still queuing 'just one more'.")
				: String(localized: "\(combat.rounds) rounds deep and still queuing 'just one more'."),
			icon: "bolt.shield.fill",
			tintName: "blue"
		)
	}

	static func computeBadges(
		combat: AggregatedCombat,
		highlights: HighlightTotals,
		chronotype: ActWrappedChronotype,
		mechanics: ActWrappedMechanics,
		economy: ActWrappedEconomy,
		social: ActWrappedSocial,
		narrative: ActWrappedNarrative
	) -> [ActWrappedBadge] {
		var list: [ActWrappedBadge] = []
		if let solo = social.stackBreakdown.first(where: { $0.partySize == 1 }),
		   solo.matches >= max(3, combat.wins + combat.losses - 2) {
			list.append(ActWrappedBadge(
				id: "soloq",
				title: String(localized: "SoloQ Hostage"),
				hypeDetail: solo.matches == 1
					? String(localized: "1 game braved solo")
					: String(localized: "\(solo.matches) games braved solo"),
				roastDetail: solo.matches == 1
					? String(localized: "No duo? 1 game in pure solo chaos")
					: String(localized: "No duo? \(solo.matches) games in pure solo chaos"),
				icon: "person.fill",
				tintName: "blue"
			))
		}
		if highlights.clutches >= 3 {
			list.append(ActWrappedBadge(
				id: "clutch",
				title: String(localized: "Clutch Minister"),
				hypeDetail: highlights.clutches == 1
					? String(localized: "1 round saved (1v\(highlights.biggestClutch) max)")
					: String(localized: "\(highlights.clutches) rounds saved (1v\(highlights.biggestClutch) max)"),
				roastDetail: String(localized: "Everyone died and left you to clean up \(highlights.clutches)x"),
				icon: "shield.checkered",
				tintName: "gold"
			))
		}
		if economy.defusesCount >= 4 || economy.plantsCount >= 8 {
			list.append(ActWrappedBadge(
				id: "spike",
				title: String(localized: "Spike Specialist"),
				hypeDetail: String(localized: "\(economy.plantsCount) plants · \(economy.defusesCount) defuses"),
				roastDetail: String(localized: "Spike carrier duties: \(economy.plantsCount) plants, \(economy.defusesCount) defuses"),
				icon: "bolt.circle.fill",
				tintName: "green"
			))
		}
		if let longest = economy.longestMatch, longest.overtimeRounds >= 2 {
			list.append(ActWrappedBadge(
				id: "overtime",
				title: String(localized: "Overtime King"),
				hypeDetail: String(localized: "\(longest.finalScore) marathon (\(longest.overtimeRounds) OT)"),
				roastDetail: String(localized: "Refused to go home in a \(longest.finalScore) sweatfest"),
				icon: "clock.arrow.2.circlepath",
				tintName: "gold"
			))
		}
		if narrative.stolenLosses >= 3 {
			list.append(ActWrappedBadge(
				id: "stolen",
				title: String(localized: "Elo Donor"),
				hypeDetail: narrative.stolenLosses == 1
					? String(localized: "1 loss despite MVP / 230+ ACS")
					: String(localized: "\(narrative.stolenLosses) losses despite MVP / 230+ ACS"),
				roastDetail: narrative.stolenLosses == 1
					? String(localized: "Dropped 230+ ACS in 1 loss — tragic")
					: String(localized: "Dropped 230+ ACS in \(narrative.stolenLosses) losses — tragic"),
				icon: "heart.slash.fill",
				tintName: "red"
			))
		}
		if mechanics.firstBloods >= 10 && mechanics.firstBloods > mechanics.firstDeaths {
			list.append(ActWrappedBadge(
				id: "entry",
				title: String(localized: "First Blood Phantom"),
				hypeDetail: String(localized: "\(mechanics.firstBloods) opening picks vs \(mechanics.firstDeaths) FD"),
				roastDetail: mechanics.firstBloods == 1
					? String(localized: "Dry-peeking paid off 1 time")
					: String(localized: "Dry-peeking paid off \(mechanics.firstBloods) times"),
				icon: "bolt.fill",
				tintName: "red"
			))
		}
		if chronotype.nightMatches >= 5 {
			let nightWR = Int(chronotype.nightWinRate.rounded())
			list.append(ActWrappedBadge(
				id: "night",
				title: String(localized: "Night Owl Demon"),
				hypeDetail: String(localized: "\(chronotype.nightMatches) games after 22h (\(nightWR)% WR)"),
				roastDetail: String(localized: "Queued \(chronotype.nightMatches) times past 22h instead of sleeping"),
				icon: "moon.stars.fill",
				tintName: "blue"
			))
		}
		if mechanics.tradesGotten >= 8 {
			list.append(ActWrappedBadge(
				id: "trader",
				title: String(localized: "Trade Avenger"),
				hypeDetail: String(localized: "\(mechanics.tradesGotten) teammates avenged within 5s"),
				roastDetail: String(localized: "Baiting or trading? \(mechanics.tradesGotten) fast revenges"),
				icon: "arrow.triangle.swap",
				tintName: "green"
			))
		}
		return list
	}

	static func computeAllTimeRecords(
		input: ActWrappedBuildInput,
		currentBest: ActWrappedBestMatch?,
		hsPercent: Double,
		winStreak: Int
	) -> ActWrappedAllTimeRecords {
		var allTimeBestACS = 0
		var allTimeBestKills = 0
		for match in input.detailsByID.values {
			guard let me = ActWrappedAnalytics.activeUser(in: match, from: input.targetUserIDs, fallback: input.primaryUserID),
				  let stats = me.stats else { continue }
			let acs = stats.score / max(1, stats.roundsPlayed)
			allTimeBestACS = max(allTimeBestACS, acs)
			allTimeBestKills = max(allTimeBestKills, stats.kills)
		}
		let isACSRecord = (currentBest?.acs ?? 0) > 0 && (currentBest?.acs ?? 0) >= allTimeBestACS
		let isKillsRecord = (currentBest?.kills ?? 0) > 0 && (currentBest?.kills ?? 0) >= allTimeBestKills
		return ActWrappedAllTimeRecords(
			isBestACSRecord: isACSRecord,
			isBestKillsRecord: isKillsRecord,
			isBestHSRecord: hsPercent >= Double(28),
			isBestStreakRecord: winStreak >= 5
		)
	}

	static func makeWeaponQuiz(mechanics: ActWrappedMechanics, weaponNames: [Weapon.ID: String]) -> ActWrappedQuizQuestion? {
		guard mechanics.topWeapons.count >= 2,
			  let winner = mechanics.topWeapons.first else { return nil }
		let candidates = Array(mechanics.topWeapons.prefix(3))
		let options = candidates.map { w in
			let name = weaponNames[w.weaponID] ?? String(localized: "Weapon")
			return ActWrappedQuizOption(
				id: w.weaponID.description,
				title: name,
				subtitle: nil,
				isCorrect: w.weaponID == winner.weaponID
			)
		}.sorted { $0.title < $1.title }
		let winnerName = weaponNames[winner.weaponID] ?? String(localized: "your #1 weapon")
		let sharePct = Int(winner.sharePercent.rounded())
		return ActWrappedQuizQuestion(
			id: "weapon-quiz",
			prompt: String(localized: "Which weapon got you the most kills this Act?"),
			options: options,
			revealNote: String(localized: "\(winnerName) carried with \(winner.kills) kills (\(sharePct)%).")
		)
	}

	static func makeAgentQuiz(topAgents: [ActWrappedAgentStat], agentNames: [Agent.ID: String]) -> ActWrappedQuizQuestion? {
		guard topAgents.count >= 2, let winner = topAgents.first else { return nil }
		let candidates = Array(topAgents.prefix(3))
		let options = candidates.map { a in
			let name = agentNames[a.agentID] ?? String(localized: "Agent")
			return ActWrappedQuizOption(
				id: a.agentID.description,
				title: name,
				subtitle: nil,
				isCorrect: a.agentID == winner.agentID
			)
		}.sorted { $0.title < $1.title }
		let winnerName = agentNames[winner.agentID] ?? String(localized: "your main")
		let wrPct = Int(winner.winRate.rounded())
		return ActWrappedQuizQuestion(
			id: "agent-quiz",
			prompt: String(localized: "Who was your most-played Agent this Act?"),
			options: options,
			revealNote: String(localized: "\(winnerName) topped your picks with \(winner.matches) games (\(wrPct)% WR).")
		)
	}

	static func makeMapQuiz(
		worstMap: ActWrappedMapStat?,
		mapBreakdown: [ActWrappedMapStat],
		spatial: ActWrappedSpatial,
		mapNames: [MapID: String]
	) -> ActWrappedQuizQuestion? {
		guard let worstMap, mapBreakdown.count >= 2 else { return nil }
		let others = mapBreakdown.filter { $0.mapID != worstMap.mapID }.prefix(2)
		let candidates = [worstMap] + others
		let options = candidates.map { m in
			let name = mapNames[m.mapID] ?? m.mapID.rawValue
			return ActWrappedQuizOption(
				id: m.mapID.rawValue,
				title: name,
				subtitle: nil,
				isCorrect: m.mapID == worstMap.mapID
			)
		}.sorted { $0.title < $1.title }
		let worstName = mapNames[worstMap.mapID] ?? worstMap.mapID.rawValue
		let cemeteryNote = spatial.cemeteryCallout.map { String(localized: " · Cemetery: \($0)") } ?? ""
		let wrPct = Int(worstMap.winRate.rounded())
		return ActWrappedQuizQuestion(
			id: "map-quiz",
			prompt: String(localized: "Which map gave you the toughest win rate?"),
			options: options,
			revealNote: String(localized: "\(worstName) sat at \(wrPct)% WR (\(worstMap.wins)W–\(worstMap.losses)L)\(cemeteryNote).")
		)
	}
}
