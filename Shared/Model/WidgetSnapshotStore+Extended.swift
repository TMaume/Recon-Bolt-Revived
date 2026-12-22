import Foundation
@preconcurrency import ValorantAPI

extension WidgetSnapshotStore {
	private static func extendedFilename(kind: String, accountID: User.ID?) -> String {
		let scope = accountID?.rawID.description ?? "active"
		return "widget-snapshots/\(kind)_\(scope).json"
	}
	
	// MARK: - Last Match
	
	public struct LastMatchSnapshot: Codable, Sendable {
		public struct MatchItem: Codable, Sendable, Identifiable {
			public var id: Match.ID { matchID }
			public var matchID: Match.ID
			public var mapID: MapID
			public var mapName: String
			public var mapIconURL: URL?
			public var agentID: Agent.ID?
			public var agentName: String
			public var agentIconURL: URL?
			public var queueName: String
			public var isRanked: Bool
			public var won: Bool
			public var tied: Bool
			public var roundsWon: Int
			public var roundsLost: Int
			public var kills: Int
			public var deaths: Int
			public var assists: Int
			public var acs: Int
			public var adr: Int
			public var hsPercent: Int
			public var rrDelta: Int?
			public var isMatchMVP: Bool
			public var isTeamMVP: Bool
			public var topHighlight: String?
			public var gameStart: Date
			
			public init(
				matchID: Match.ID,
				mapID: MapID,
				mapName: String,
				mapIconURL: URL?,
				agentID: Agent.ID?,
				agentName: String,
				agentIconURL: URL?,
				queueName: String,
				isRanked: Bool,
				won: Bool,
				tied: Bool,
				roundsWon: Int,
				roundsLost: Int,
				kills: Int,
				deaths: Int,
				assists: Int,
				acs: Int,
				adr: Int,
				hsPercent: Int,
				rrDelta: Int?,
				isMatchMVP: Bool,
				isTeamMVP: Bool,
				topHighlight: String?,
				gameStart: Date
			) {
				self.matchID = matchID
				self.mapID = mapID
				self.mapName = mapName
				self.mapIconURL = mapIconURL
				self.agentID = agentID
				self.agentName = agentName
				self.agentIconURL = agentIconURL
				self.queueName = queueName
				self.isRanked = isRanked
				self.won = won
				self.tied = tied
				self.roundsWon = roundsWon
				self.roundsLost = roundsLost
				self.kills = kills
				self.deaths = deaths
				self.assists = assists
				self.acs = acs
				self.adr = adr
				self.hsPercent = hsPercent
				self.rrDelta = rrDelta
				self.isMatchMVP = isMatchMVP
				self.isTeamMVP = isTeamMVP
				self.topHighlight = topHighlight
				self.gameStart = gameStart
			}
		}
		
		public var accountID: User.ID?
		public var fetchedAt: Date
		public var matches: [MatchItem]
		
		public init(accountID: User.ID?, fetchedAt: Date, matches: [MatchItem]) {
			self.accountID = accountID
			self.fetchedAt = fetchedAt
			self.matches = matches
		}
	}
	
	public static func fetchAndBuildLastMatches(
		client: ValorantClient,
		userID: User.ID,
		assets: AssetCollection
	) async throws -> LastMatchSnapshot {
		do {
			try await client.autoUpdateMatchList(for: userID)
		} catch {
			if await LocalDataProvider.shared.matchListManager.cachedObject(for: userID) == nil {
				throw error
			}
		}
		
		let list = await LocalDataProvider.shared.matchListManager.cachedObject(for: userID)
			?? MatchList(userID: userID, matches: [])
		let candidates = Array(list.matches.lazy.filter { !$0.isDodge }.prefix(5))
		let detailsManager = LocalDataProvider.shared.matchDetailsManager
		
		var items: [LastMatchSnapshot.MatchItem] = []
		items.reserveCapacity(candidates.count)
		var remoteFetches = 0
		
		for update in candidates {
			var resolved = await detailsManager.cachedObject(for: update.id)
			if resolved == nil && remoteFetches < 3 {
				remoteFetches += 1
				try? await client.fetchMatchDetails(for: update.id)
				resolved = await detailsManager.cachedObject(for: update.id)
			}
			guard let details = resolved,
				  details.matchInfo.isCompleted,
				  let item = makeLastMatchItem(details: details, update: update, userID: userID, assets: assets) else {
				continue
			}
			items.append(item)
		}
		
		let snapshot = LastMatchSnapshot(accountID: userID, fetchedAt: .now, matches: items)
		saveLastMatches(snapshot)
		return snapshot
	}
	
	private static func makeLastMatchItem(
		details: MatchDetails,
		update: CompetitiveUpdate?,
		userID: User.ID,
		assets: AssetCollection
	) -> LastMatchSnapshot.MatchItem? {
		guard let player = details.players.firstElement(withID: userID),
			  player.teamID != .neutral else {
			return nil
		}
		let analytics = MatchAnalytics(details: details)
		let pStats = analytics.byPlayer[userID]
		let myTeam = details.teams.firstElement(withID: player.teamID)
		let winner = details.teams.first(where: \.won)
		let won = (winner?.id == player.teamID) || (myTeam?.won == true)
		let tied = (winner == nil) && (myTeam?.won != true)
		
		let roundsWon: Int = {
			guard let myTeam else { return 0 }
			return myTeam.roundsWon > 0 ? myTeam.roundsWon : myTeam.pointCount
		}()
		let roundsLost: Int = details.teams
			.lazy
			.filter { $0.id != player.teamID }
			.map { $0.roundsWon > 0 ? $0.roundsWon : $0.pointCount }
			.max() ?? 0
		
		let kills = pStats?.kills ?? player.stats?.kills ?? 0
		let deaths = pStats?.deaths ?? player.stats?.deaths ?? 0
		let assists = pStats?.assists ?? player.stats?.assists ?? 0
		let acs: Int = {
			if let pStats { return Int(pStats.acs.rounded()) }
			guard let s = player.stats, s.roundsPlayed > 0 else { return 0 }
			return s.score / s.roundsPlayed
		}()
		let adr = pStats.map { Int($0.adr.rounded()) } ?? 0
		let hsPercent = pStats.map { Int($0.hsPercent.rounded()) } ?? 0
		let isMatchMVP = analytics.matchMVPID == userID
		let isTeamMVP = !isMatchMVP && (analytics.teamMVPByTeam[player.teamID] == userID)
		let topHighlight = pStats?.highlights.first(where: { !$0.isNegative })?.label
		
		let mapInfo = assets.maps[details.matchInfo.mapID]
		let mapName = mapInfo?.displayName
			?? details.matchInfo.mapID.rawValue.split(separator: "/").last.map(String.init)
			?? "Map"
		let agentInfo = player.agentID.flatMap { assets.agents[$0] }
		let agentName = agentInfo?.displayName ?? "Agent"
		let queueName: String = {
			if details.matchInfo.provisioningFlowID == .customGame {
				return "Custom"
			}
			if let queueID = details.matchInfo.queueID {
				return assets.queues[queueID]?.name
					?? queueID.rawValue.replacingOccurrences(of: "_", with: " ").capitalized
			}
			return details.matchInfo.isRanked ? "Competitive" : "Match"
		}()
		
		let rrDelta: Int? = (update?.isRanked == true) ? update?.ratingEarned : nil
		
		return LastMatchSnapshot.MatchItem(
			matchID: details.id,
			mapID: details.matchInfo.mapID,
			mapName: mapName,
			mapIconURL: mapInfo?.listViewIcon.url,
			agentID: player.agentID,
			agentName: agentName,
			agentIconURL: agentInfo?.displayIcon.url,
			queueName: queueName,
			isRanked: details.matchInfo.isRanked || (update?.isRanked == true),
			won: won,
			tied: tied,
			roundsWon: roundsWon,
			roundsLost: roundsLost,
			kills: kills,
			deaths: deaths,
			assists: assists,
			acs: acs,
			adr: adr,
			hsPercent: hsPercent,
			rrDelta: rrDelta,
			isMatchMVP: isMatchMVP,
			isTeamMVP: isTeamMVP,
			topHighlight: topHighlight,
			gameStart: details.matchInfo.gameStart
		)
	}
	
	public static func saveLastMatches(_ snapshot: LastMatchSnapshot, reloadWidget: Bool = false) {
		LocalJSONStore.save(snapshot, to: extendedFilename(kind: "lastmatches", accountID: snapshot.accountID)) {
			if reloadWidget {
				SharedAppGroup.reloadWidget(.viewLastMatch)
			}
		}
	}
	
	public static func loadLastMatches(for accountID: User.ID?) async -> LastMatchSnapshot? {
		await LocalJSONStore.loadAsync(LastMatchSnapshot.self, from: extendedFilename(kind: "lastmatches", accountID: accountID))
	}
	
	// MARK: - Session Recap
	
	public struct SessionRecapSnapshot: Codable, Sendable {
		public var accountID: User.ID?
		public var fetchedAt: Date
		public var startTime: Date
		public var endTime: Date
		public var matchCount: Int
		public var wins: Int
		public var losses: Int
		public var draws: Int
		public var netRRDelta: Int
		public var hasRankedMatches: Bool
		public var kdRatio: Double
		public var averageACS: Int
		public var hsPercent: Int
		public var topAgentName: String?
		public var topAgentIconURL: URL?
		public var topMapName: String?
		public var highlights: [String]
		public var outcomes: [Int]
		
		public init(
			accountID: User.ID?,
			fetchedAt: Date,
			startTime: Date,
			endTime: Date,
			matchCount: Int,
			wins: Int,
			losses: Int,
			draws: Int,
			netRRDelta: Int,
			hasRankedMatches: Bool,
			kdRatio: Double,
			averageACS: Int,
			hsPercent: Int,
			topAgentName: String?,
			topAgentIconURL: URL?,
			topMapName: String?,
			highlights: [String],
			outcomes: [Int]
		) {
			self.accountID = accountID
			self.fetchedAt = fetchedAt
			self.startTime = startTime
			self.endTime = endTime
			self.matchCount = matchCount
			self.wins = wins
			self.losses = losses
			self.draws = draws
			self.netRRDelta = netRRDelta
			self.hasRankedMatches = hasRankedMatches
			self.kdRatio = kdRatio
			self.averageACS = averageACS
			self.hsPercent = hsPercent
			self.topAgentName = topAgentName
			self.topAgentIconURL = topAgentIconURL
			self.topMapName = topMapName
			self.highlights = highlights
			self.outcomes = outcomes
		}
	}
	
	public static func fetchAndBuildSessionRecap(
		client: ValorantClient,
		userID: User.ID,
		assets: AssetCollection
	) async throws -> SessionRecapSnapshot? {
		do {
			try await client.autoUpdateMatchList(for: userID)
		} catch {
			if await LocalDataProvider.shared.matchListManager.cachedObject(for: userID) == nil {
				throw error
			}
		}
		
		let list = await LocalDataProvider.shared.matchListManager.cachedObject(for: userID)
			?? MatchList(userID: userID, matches: [])
		let updates = Array(list.matches.lazy.filter { !$0.isDodge }.prefix(15))
		guard !updates.isEmpty else { return nil }
		
		let detailsManager = LocalDataProvider.shared.matchDetailsManager
		let maxSessionGap: TimeInterval = Double(3 * 3600)
		let maxMatchesToRetain = RuntimeEnvironment.isWidgetExtension ? 8 : 15
		var detailsByID: [Match.ID: MatchDetails] = [:]
		var lastIncludedStart: Date?
		
		// Stream newest matches first inside autoreleasepool and stop once we pass the 3-hour session boundary
		// so widget extensions never load 15 full MatchDetails blobs into memory simultaneously.
		await detailsManager.streamFromDiskOnly(for: updates.map(\.id)) { detail in
			guard SessionRecapBuilder.isStandardBombMatch(detail) else { return true }
			let start = detail.matchInfo.gameStart
			if let previousStart = lastIncludedStart,
			   previousStart.timeIntervalSince(start) > maxSessionGap {
				return false
			}
			detailsByID[detail.id] = detail
			lastIncludedStart = start
			return detailsByID.count < maxMatchesToRetain
		}
		
		let missingMatchIDs = updates.prefix(3).map(\.id).filter { detailsByID[$0] == nil }.prefix(2)
		if !missingMatchIDs.isEmpty {
			let fetchedDetails = await withTaskGroup(of: MatchDetails?.self) { group in
				for matchID in missingMatchIDs {
					group.addTask {
						try? await client.fetchMatchDetails(for: matchID)
						return await detailsManager.cachedObject(for: matchID)
					}
				}
				var results: [MatchDetails] = []
				for await detail in group {
					if let detail {
						results.append(detail)
					}
				}
				return results
			}
			for d in fetchedDetails {
				detailsByID[d.id] = d
			}
		}
		
		let sessions = SessionRecapBuilder.buildSessions(
			userID: userID,
			matches: updates,
			detailsByID: detailsByID
		)
		guard let latest = sessions.first else { return nil }
		
		let topAgentInfo = latest.topAgentID.flatMap { assets.agents[$0] }
		let topMapName = latest.topMapID.flatMap { assets.maps[$0]?.displayName }
		let outcomes: [Int] = latest.items.prefix(8).reversed().map { item in
			guard let player = item.details.players.firstElement(withID: userID) else { return 0 }
			if let winner = item.details.teams.first(where: \.won) {
				return winner.id == player.teamID ? 1 : -1
			}
			return 0
		}
		
		let snapshot = SessionRecapSnapshot(
			accountID: userID,
			fetchedAt: .now,
			startTime: latest.startTime,
			endTime: latest.endTime,
			matchCount: latest.items.count,
			wins: latest.wins,
			losses: latest.losses,
			draws: latest.draws,
			netRRDelta: latest.netRRDelta,
			hasRankedMatches: latest.hasRankedMatches,
			kdRatio: latest.kdRatio,
			averageACS: latest.averageACS,
			hsPercent: Int(latest.headshotPercentage.rounded()),
			topAgentName: topAgentInfo?.displayName,
			topAgentIconURL: topAgentInfo?.displayIcon.url,
			topMapName: topMapName,
			highlights: latest.highlights.prefix(3).map(\.pillText),
			outcomes: outcomes
		)
		saveSessionRecap(snapshot)
		return snapshot
	}
	
	public static func saveSessionRecap(_ snapshot: SessionRecapSnapshot, reloadWidget: Bool = false) {
		LocalJSONStore.save(snapshot, to: extendedFilename(kind: "sessionrecap", accountID: snapshot.accountID)) {
			if reloadWidget {
				SharedAppGroup.reloadWidget(.viewSessionRecap)
			}
		}
	}
	
	public static func loadSessionRecap(for accountID: User.ID?) async -> SessionRecapSnapshot? {
		await LocalJSONStore.loadAsync(SessionRecapSnapshot.self, from: extendedFilename(kind: "sessionrecap", accountID: accountID))
	}
	
	// MARK: - Top Agents
	
	public struct TopAgentSnapshot: Codable, Sendable {
		public struct AgentItem: Codable, Sendable, Identifiable {
			public var id: Agent.ID { agentID }
			public var agentID: Agent.ID
			public var displayName: String
			public var roleName: String?
			public var iconURL: URL?
			public var currentActLevel: Int
			public var lifetimeLevel: Int
			public var levelProgress: Double
			public var matchesPlayed: Int
			public var wins: Int
			public var winRate: Double
			public var kdRatio: Double
			public var averageACS: Int
			
			public init(
				agentID: Agent.ID,
				displayName: String,
				roleName: String?,
				iconURL: URL?,
				currentActLevel: Int,
				lifetimeLevel: Int,
				levelProgress: Double,
				matchesPlayed: Int,
				wins: Int,
				winRate: Double,
				kdRatio: Double,
				averageACS: Int
			) {
				self.agentID = agentID
				self.displayName = displayName
				self.roleName = roleName
				self.iconURL = iconURL
				self.currentActLevel = currentActLevel
				self.lifetimeLevel = lifetimeLevel
				self.levelProgress = levelProgress
				self.matchesPlayed = matchesPlayed
				self.wins = wins
				self.winRate = winRate
				self.kdRatio = kdRatio
				self.averageACS = averageACS
			}
		}
		
		public var accountID: User.ID?
		public var fetchedAt: Date
		public var isLiveRiotData: Bool
		public var agents: [AgentItem]
		
		public init(accountID: User.ID?, fetchedAt: Date, isLiveRiotData: Bool, agents: [AgentItem]) {
			self.accountID = accountID
			self.fetchedAt = fetchedAt
			self.isLiveRiotData = isLiveRiotData
			self.agents = agents
		}
	}
	
	public static func fetchAndBuildTopAgents(
		client: ValorantClient,
		userID: User.ID,
		assets: AssetCollection,
		seasons: SeasonCollection.Accessor
	) async throws -> TopAgentSnapshot {
		async let masteryTask = try? client.getAgentMastery(userID: userID)
		try? await client.autoUpdateMatchList(for: userID)
		
		let list = await LocalDataProvider.shared.matchListManager.cachedObject(for: userID)
			?? MatchList(userID: userID, matches: [])
		let matchIDs = Array(list.matches.lazy.filter { !$0.isDodge }.prefix(40).map(\.id))
		let detailsManager = LocalDataProvider.shared.matchDetailsManager
		
		let currentAct = seasons.currentAct()
		let prevAct = assets.seasons.actBefore(currentAct)
		var accumulator = AgentMasteryCalculator.StreamingAccumulator(
			userID: userID,
			assets: assets,
			currentAct: currentAct,
			previousAct: prevAct
		)
		
		// Stream MatchDetails one by one inside autoreleasepool instead of retaining 40 full objects in memory.
		await detailsManager.streamFromDiskOnly(for: matchIDs) { detail in
			accumulator.ingest(detail)
			return true
		}
		if accumulator.ingestedMatchCount == 0, let firstID = matchIDs.first {
			try? await client.fetchMatchDetails(for: firstID)
			if let fetched = await detailsManager.cachedObject(for: firstID) {
				accumulator.ingest(fetched)
			}
		}
		
		let mastery = await masteryTask
		let fallbackSummaries = accumulator.finalize(assets: assets, contractsDetails: nil)
		let summaries = AgentMasteryCalculator.buildFromRiot(
			mastery,
			fallbackSummaries: fallbackSummaries,
			assets: assets
		)
		
		let items: [TopAgentSnapshot.AgentItem] = summaries
			.filter { $0.matchesPlayed > 0 || $0.hasMasteryActivity }
			.prefix(12)
			.map { summary in
				TopAgentSnapshot.AgentItem(
					agentID: summary.agentID,
					displayName: summary.displayName,
					roleName: summary.roleName,
					iconURL: assets.agents[summary.agentID]?.displayIcon.url,
					currentActLevel: summary.currentActLevel,
					lifetimeLevel: summary.lifetimeLevel,
					levelProgress: summary.levelProgress,
					matchesPlayed: summary.matchesPlayed,
					wins: summary.wins,
					winRate: summary.winRate,
					kdRatio: summary.kdRatio,
					averageACS: summary.averageACS
				)
			}
		
		let snapshot = TopAgentSnapshot(
			accountID: userID,
			fetchedAt: .now,
			isLiveRiotData: mastery != nil,
			agents: items
		)
		saveTopAgents(snapshot)
		return snapshot
	}
	
	public static func saveTopAgents(_ snapshot: TopAgentSnapshot, reloadWidget: Bool = false) {
		LocalJSONStore.save(snapshot, to: extendedFilename(kind: "topagents", accountID: snapshot.accountID)) {
			if reloadWidget {
				SharedAppGroup.reloadWidget(.viewTopAgent)
			}
		}
	}
	
	public static func loadTopAgents(for accountID: User.ID?) async -> TopAgentSnapshot? {
		await LocalJSONStore.loadAsync(TopAgentSnapshot.self, from: extendedFilename(kind: "topagents", accountID: accountID))
	}
	
	// MARK: - Squad Synergy
	
	public struct SquadSynergySnapshot: Codable, Sendable {
		public struct PartnerItem: Codable, Sendable, Identifiable {
			public var id: User.ID { userID }
			public var userID: User.ID
			public var displayName: String
			public var tagLine: String
			public var matches: Int
			public var wins: Int
			public var losses: Int
			public var winRate: Double
			public var winRateDelta: Double
			public var kd: Double
			public var netRR: Int
			public var isPremade: Bool
			
			public init(
				userID: User.ID,
				displayName: String,
				tagLine: String,
				matches: Int,
				wins: Int,
				losses: Int,
				winRate: Double,
				winRateDelta: Double,
				kd: Double,
				netRR: Int,
				isPremade: Bool
			) {
				self.userID = userID
				self.displayName = displayName
				self.tagLine = tagLine
				self.matches = matches
				self.wins = wins
				self.losses = losses
				self.winRate = winRate
				self.winRateDelta = winRateDelta
				self.kd = kd
				self.netRR = netRR
				self.isPremade = isPremade
			}
		}
		
		public struct SquadItem: Codable, Sendable, Identifiable {
			public var id: String
			public var namesSummary: String
			public var stackLabel: String
			public var matches: Int
			public var wins: Int
			public var losses: Int
			public var winRate: Double
			public var winRateDelta: Double
			public var netRR: Int
			
			public init(
				id: String,
				namesSummary: String,
				stackLabel: String,
				matches: Int,
				wins: Int,
				losses: Int,
				winRate: Double,
				winRateDelta: Double,
				netRR: Int
			) {
				self.id = id
				self.namesSummary = namesSummary
				self.stackLabel = stackLabel
				self.matches = matches
				self.wins = wins
				self.losses = losses
				self.winRate = winRate
				self.winRateDelta = winRateDelta
				self.netRR = netRR
			}
		}
		
		public var accountID: User.ID?
		public var fetchedAt: Date
		public var analyzedMatches: Int
		public var overallWinRate: Double
		public var soloWinRate: Double
		public var groupedWinRate: Double
		public var soloMatches: Int
		public var groupedMatches: Int
		public var partners: [PartnerItem]
		public var squads: [SquadItem]
		
		public init(
			accountID: User.ID?,
			fetchedAt: Date,
			analyzedMatches: Int,
			overallWinRate: Double,
			soloWinRate: Double,
			groupedWinRate: Double,
			soloMatches: Int,
			groupedMatches: Int,
			partners: [PartnerItem],
			squads: [SquadItem]
		) {
			self.accountID = accountID
			self.fetchedAt = fetchedAt
			self.analyzedMatches = analyzedMatches
			self.overallWinRate = overallWinRate
			self.soloWinRate = soloWinRate
			self.groupedWinRate = groupedWinRate
			self.soloMatches = soloMatches
			self.groupedMatches = groupedMatches
			self.partners = partners
			self.squads = squads
		}
	}
	
	public static func buildSquadSynergy(for userID: User.ID) async -> SquadSynergySnapshot? {
		var entries = await GroupPerformanceCacheStore.loadPersistedEntries(for: userID)
		let matchList = await LocalDataProvider.shared.matchListManager.cachedObject(for: userID)
		
		if entries.isEmpty, let matchList {
			let ids = Array(matchList.matches.lazy.filter { !$0.isDodge }.prefix(30).map(\.id))
			entries.reserveCapacity(ids.count)
			await LocalDataProvider.shared.matchDetailsManager.streamFromDiskOnly(for: ids) { detail in
				if let entry = GroupMatchSummaryExtractor.extract(userID: userID, match: detail) {
					entries.append(entry)
				}
				return true
			}
		}
		guard !entries.isEmpty else { return nil }
		
		let participantIDs = Set(entries.lazy.flatMap { $0.participants.lazy.map(\.id) })
		async let friendHintsTask = SocialManager.loadFriendHintsFromDisk(for: userID)
		async let cachedUsersTask = LocalDataProvider.shared.userManager.loadFromDiskOnly(for: participantIDs)
		let (friendHints, cachedUsers) = await (friendHintsTask, cachedUsersTask)
		var resolvedNames: [User.ID: ResolvedPlayerName] = [:]
		resolvedNames.reserveCapacity(cachedUsers.count)
		for user in cachedUsers where !user.gameName.isEmpty {
			resolvedNames[user.id] = ResolvedPlayerName(gameName: user.gameName, tagLine: user.tagLine)
		}
		for (id, hint) in friendHints where !hint.gameName.isEmpty && resolvedNames[id] == nil {
			resolvedNames[id] = ResolvedPlayerName(gameName: hint.gameName, tagLine: hint.tagLine)
		}
		
		let rrDeltaByMatchID: [Match.ID: Int] = Dictionary(
			uniqueKeysWithValues: (matchList?.matches ?? []).filter(\.isRanked).map { ($0.id, $0.ratingEarned) }
		)
		let report = GroupPerformanceCalculator.compute(
			entries: entries,
			rrDeltaByMatchID: rrDeltaByMatchID,
			friendHints: friendHints,
			resolvedNames: resolvedNames,
			isOwnAccount: true,
			selectedActID: nil,
			queueScope: .allTeamModes,
			sort: .matches
		)
		
		let prioritizedPartners: [PlayerSynergyReport] = {
			let premades = report.friends.filter { $0.teammateMatches > 0 }
			if !premades.isEmpty {
				return Array(premades.prefix(4))
			}
			return Array(report.randoms.filter { $0.teammateMatches > 0 }.prefix(4))
		}()
		
		let partnerItems = prioritizedPartners.map { partner in
			SquadSynergySnapshot.PartnerItem(
				userID: partner.id,
				displayName: partner.gameName.isEmpty ? "Teammate" : partner.gameName,
				tagLine: partner.tagLine,
				matches: partner.teammateMatches,
				wins: partner.stats.wins,
				losses: partner.stats.losses,
				winRate: partner.stats.winRate,
				winRateDelta: partner.winRateDeltaVsOverall,
				kd: partner.stats.kd,
				netRR: partner.stats.netRR,
				isPremade: partner.isPremade
			)
		}
		
		let squadItems = report.squads.prefix(2).map { squad in
			SquadSynergySnapshot.SquadItem(
				id: squad.id,
				namesSummary: squad.namesSummary,
				stackLabel: squad.stackLabel,
				matches: squad.stats.matches,
				wins: squad.stats.wins,
				losses: squad.stats.losses,
				winRate: squad.stats.winRate,
				winRateDelta: squad.winRateDeltaVsOverall,
				netRR: squad.stats.netRR
			)
		}
		
		let snapshot = SquadSynergySnapshot(
			accountID: userID,
			fetchedAt: .now,
			analyzedMatches: report.analyzedMatches,
			overallWinRate: report.overallStats.winRate,
			soloWinRate: report.soloStats.winRate,
			groupedWinRate: report.groupedStats.winRate,
			soloMatches: report.soloStats.matches,
			groupedMatches: report.groupedStats.matches,
			partners: partnerItems,
			squads: squadItems
		)
		saveSquadSynergy(snapshot)
		return snapshot
	}
	
	public static func saveSquadSynergy(_ snapshot: SquadSynergySnapshot, reloadWidget: Bool = false) {
		LocalJSONStore.save(snapshot, to: extendedFilename(kind: "squadsynergy", accountID: snapshot.accountID)) {
			if reloadWidget {
				SharedAppGroup.reloadWidget(.viewSquadSynergy)
			}
		}
	}
	
	public static func loadSquadSynergy(for accountID: User.ID?) async -> SquadSynergySnapshot? {
		await LocalJSONStore.loadAsync(SquadSynergySnapshot.self, from: extendedFilename(kind: "squadsynergy", accountID: accountID))
	}
	
	// MARK: - Wallet
	
	public struct WalletSnapshot: Codable, Sendable {
		public static let kingdomCreditsCap = 10_000
		
		public var accountID: User.ID?
		public var fetchedAt: Date
		public var vp: Int
		public var rp: Int
		public var kc: Int
		public var freeAgents: Int
		
		public init(
			accountID: User.ID?,
			fetchedAt: Date,
			vp: Int,
			rp: Int,
			kc: Int,
			freeAgents: Int
		) {
			self.accountID = accountID
			self.fetchedAt = fetchedAt
			self.vp = vp
			self.rp = rp
			self.kc = kc
			self.freeAgents = freeAgents
		}
		
		public var kcProgress: Double {
			min(Double(1), max(Double(0), Double(kc) / Double(Self.kingdomCreditsCap)))
		}
		
		public var isNearKCCap: Bool {
			kc >= 8_500
		}
	}
	
	public static func buildWalletSnapshot(
		wallet: StoreWallet,
		accountID: User.ID,
		fetchDate: Date = .now
	) -> WalletSnapshot {
		WalletSnapshot(
			accountID: accountID,
			fetchedAt: fetchDate,
			vp: wallet[.valorantPoints],
			rp: wallet[.radianitePoints],
			kc: wallet[.kingdomCredits],
			freeAgents: wallet[.freeAgents]
		)
	}
	
	public static func saveWallet(_ snapshot: WalletSnapshot, reloadWidget: Bool = false) {
		LocalJSONStore.save(snapshot, to: extendedFilename(kind: "wallet", accountID: snapshot.accountID)) {
			if reloadWidget {
				SharedAppGroup.reloadWidget(.viewWallet)
			}
		}
	}
	
	public static func loadWallet(for accountID: User.ID?) async -> WalletSnapshot? {
		await LocalJSONStore.loadAsync(WalletSnapshot.self, from: extendedFilename(kind: "wallet", accountID: accountID))
	}
	
	// MARK: - Friends Radar
	
	public struct FriendsSnapshot: Codable, Sendable {
		public struct FriendItem: Codable, Sendable, Identifiable {
			public var id: String { jid }
			public var jid: String
			public var displayName: String
			public var statusRaw: String
			public var mapPath: String?
			public var mapName: String?
			public var scoreText: String?
			public var queueID: String?
			public var queueName: String?
			public var partySize: Int?
			public var maxPartySize: Int?
			public var statusDetail: String
			
			public init(
				jid: String,
				displayName: String,
				statusRaw: String,
				mapPath: String? = nil,
				mapName: String?,
				scoreText: String?,
				queueID: String? = nil,
				queueName: String?,
				partySize: Int?,
				maxPartySize: Int?,
				statusDetail: String
			) {
				self.jid = jid
				self.displayName = displayName
				self.statusRaw = statusRaw
				self.mapPath = mapPath
				self.mapName = mapName
				self.scoreText = scoreText
				self.queueID = queueID
				self.queueName = queueName
				self.partySize = partySize
				self.maxPartySize = maxPartySize
				self.statusDetail = statusDetail
			}
		}
		
		public var accountID: User.ID?
		public var syncedAt: Date
		public var onlineCount: Int
		public var inGameCount: Int
		public var pregameCount: Int
		public var lobbyCount: Int
		public var friends: [FriendItem]
		
		public init(
			accountID: User.ID?,
			syncedAt: Date,
			onlineCount: Int,
			inGameCount: Int,
			pregameCount: Int,
			lobbyCount: Int,
			friends: [FriendItem]
		) {
			self.accountID = accountID
			self.syncedAt = syncedAt
			self.onlineCount = onlineCount
			self.inGameCount = inGameCount
			self.pregameCount = pregameCount
			self.lobbyCount = lobbyCount
			self.friends = friends
		}
	}
	
	static func buildFriendsSnapshot(
		friends: [XMPPFriend],
		accountID: User.ID?,
		assets: AssetCollection?,
		syncedAt: Date = .now
	) -> FriendsSnapshot {
		let confirmedOnline = friends.filter {
			!$0.isIncomingRequest && !$0.isOutgoingRequest && $0.subscription != "remove" && $0.status != .offline
		}
		let inGameCount = confirmedOnline.count { $0.status == .inGame }
		let pregameCount = confirmedOnline.count { $0.status == .pregame }
		let lobbyCount = confirmedOnline.count { $0.status == .online }
		
		let items: [FriendsSnapshot.FriendItem] = confirmedOnline.prefix(8).map { friend in
			let mapName: String? = friend.mapPath.flatMap { path in
				guard !path.isEmpty else { return nil }
				if let resolved = assets?.mapInfo(for: path)?.displayName {
					return resolved
				}
				return path.split(separator: "/").last.map { String($0).capitalized }
			}
			let queueName: String? = {
				if friend.provisioningFlow == "CustomGame" { return "Custom" }
				guard let q = friend.queueID, !q.isEmpty else { return nil }
				return assets?.queues[QueueID(q)]?.name
					?? q.replacingOccurrences(of: "_", with: " ").capitalized
			}()
			let scoreText: String? = {
				guard friend.status == .inGame, let ally = friend.allyScore, let enemy = friend.enemyScore else {
					return nil
				}
				return "\(ally)–\(enemy)"
			}()
			let partyText: String? = {
				guard let size = friend.partySize, size > 1 else { return nil }
				return "\(size)/\(max(size, friend.maxPartySize ?? 5))"
			}()
			let detail: String = {
				switch friend.status {
				case .inGame:
					let parts = [mapName, scoreText, queueName].compactMap { $0 }
					return parts.isEmpty ? "In Game" : parts.joined(separator: " · ")
				case .pregame:
					let parts = ["Agent Select", mapName, queueName].compactMap { $0 }
					return parts.joined(separator: " · ")
				case .online:
					let parts = [queueName ?? "In Lobby", partyText].compactMap { $0 }
					return parts.joined(separator: " · ")
				case .away:
					return "Away"
				case .offline:
					return "Offline"
				}
			}()
			
			let name = friend.gameName.isEmpty ? friend.jid : friend.gameName
			return FriendsSnapshot.FriendItem(
				jid: friend.jid,
				displayName: name,
				statusRaw: friend.status.rawValue,
				mapPath: friend.mapPath,
				mapName: mapName,
				scoreText: scoreText,
				queueID: friend.queueID,
				queueName: queueName,
				partySize: friend.partySize,
				maxPartySize: friend.maxPartySize,
				statusDetail: detail
			)
		}
		
		return FriendsSnapshot(
			accountID: accountID,
			syncedAt: syncedAt,
			onlineCount: confirmedOnline.count,
			inGameCount: inGameCount,
			pregameCount: pregameCount,
			lobbyCount: lobbyCount,
			friends: items
		)
	}
	
	public static func saveFriends(_ snapshot: FriendsSnapshot, reloadWidget: Bool = false) {
		LocalJSONStore.save(snapshot, to: extendedFilename(kind: "friends", accountID: snapshot.accountID)) {
			if reloadWidget {
				SharedAppGroup.reloadWidget(.viewFriends)
			}
		}
	}
	
	public static func loadFriends(for accountID: User.ID?) async -> FriendsSnapshot? {
		await LocalJSONStore.loadAsync(FriendsSnapshot.self, from: extendedFilename(kind: "friends", accountID: accountID))
	}
}
