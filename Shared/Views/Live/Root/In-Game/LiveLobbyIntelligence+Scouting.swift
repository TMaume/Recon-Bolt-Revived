import ReconBoltWidgetCore
import Foundation
import ValorantAPI

extension LiveLobbyIntelligence {
	func autoScoutIfNeeded(
		matchID: Match.ID,
		playerIDs: [Player.ID],
		accountLevels: [Player.ID: Int],
		assets: AssetCollection?,
		using client: ValorantClient
	) async {
		hydrateSessionCacheIfNeeded(for: matchID)
		guard !isScoutingLobby else { return }
		
		var seen: Set<Player.ID> = []
		let uniqueIDs = playerIDs.filter { seen.insert($0).inserted }
		let attempted = autoScoutAttemptedIDs(for: matchID)
		
		let missingIDs = uniqueIDs.filter { id in
			if attempted.contains(id) { return false }
			if case .loaded(let existing) = overviewState(for: id),
			   existing.fetchedAt.timeIntervalSinceNow > Double(-600) {
				return false
			}
			return true
		}
		
		guard !missingIDs.isEmpty else {
			recomputeTagsBatch(for: uniqueIDs, accountLevels: accountLevels, assets: assets)
			persistSessionCache(for: matchID)
			return
		}
		
		await scoutLobby(
			playerIDs: missingIDs,
			accountLevels: accountLevels,
			assets: assets,
			using: client,
			force: false,
			onBatchCompleted: { [weak self] batch in
				self?.markAutoScoutAttempted(batch, for: matchID)
				self?.persistSessionCache(for: matchID)
			}
		)
		guard !Task.isCancelled else { return }
		recomputeTagsBatch(for: uniqueIDs, accountLevels: accountLevels, assets: assets)
		persistSessionCache(for: matchID)
	}
	
	func scoutLobby(
		playerIDs: [Player.ID],
		accountLevels: [Player.ID: Int],
		assets: AssetCollection?,
		using client: ValorantClient,
		force: Bool = false,
		onBatchCompleted: (([Player.ID]) -> Void)? = nil
	) async {
		guard !isScoutingLobby else { return }
		
		var seen: Set<Player.ID> = []
		let uniqueIDs = playerIDs.filter { seen.insert($0).inserted }
		let targets: [Player.ID] = uniqueIDs.filter { id in
			if force { return true }
			if case .loaded(let existing) = overviewState(for: id),
			   existing.fetchedAt.timeIntervalSinceNow > Double(-600) {
				return false
			}
			return true
		}
		
		if targets.isEmpty {
			recomputeTagsBatch(for: uniqueIDs, accountLevels: accountLevels, assets: assets)
			persistSessionCache()
			return
		}
		
		setScoutingState(active: true, progress: (0, targets.count))
		defer { setScoutingState(active: false, progress: nil) }
		
		var completed = 0
		for start in stride(from: 0, to: targets.count, by: 2) {
			guard !Task.isCancelled else { return }
			let batch = Array(targets[start..<min(start + 2, targets.count)])
			await withTaskGroup(of: Void.self) { group in
				for playerID in batch {
					group.addTask { @MainActor in
						await self.loadOverview(for: playerID, using: client, force: force)
					}
				}
			}
			guard !Task.isCancelled else { return }
			completed += batch.count
			setScoutingState(active: true, progress: (completed, targets.count))
			recomputeTagsBatch(for: uniqueIDs, accountLevels: accountLevels, assets: assets)
			onBatchCompleted?(batch)
			persistSessionCache()
		}
	}
	
	func recomputeTagsBatch(
		for playerIDs: [Player.ID],
		accountLevels: [Player.ID: Int],
		assets: AssetCollection?
	) {
		var nextTags = cachedTagsByPlayer
		var nextThreats = cachedThreatByPlayer
		var didChange = false
		
		for playerID in playerIDs {
			guard case .loaded(let stats) = overviewState(for: playerID) else { continue }
			let level = accountLevels[playerID]
			let tags = LobbyScoutAnalyzer.tags(for: stats, accountLevel: level, assets: assets)
			let threat = LobbyScoutAnalyzer.threatLevel(for: stats, accountLevel: level)
			if nextTags[playerID] != tags {
				nextTags[playerID] = tags
				didChange = true
			}
			if nextThreats[playerID] != threat {
				nextThreats[playerID] = threat
				didChange = true
			}
		}
		
		if didChange {
			storeCachedIntel(tags: nextTags, threats: nextThreats)
		}
	}
	
	func lobbySummary(
		enemyIDs: [Player.ID],
		allyIDs: [Player.ID],
		accountLevels: [Player.ID: Int],
		names: [Player.ID: String],
		assets: AssetCollection?
	) -> LobbyScoutSummary {
		let allIDs = enemyIDs + allyIDs
		let threatPool = enemyIDs.isEmpty ? allyIDs : enemyIDs
		
		var scoutedCount = 0
		var tiltRiskCount = 0
		var smurfSignalCount = 0
		
		for id in allIDs {
			guard case .loaded(let stats) = overviewState(for: id) else { continue }
			scoutedCount += 1
			let tags = cachedTagsByPlayer[id] ?? LobbyScoutAnalyzer.tags(
				for: stats,
				accountLevel: accountLevels[id],
				assets: assets
			)
			if tags.contains(where: { if case .tiltRisk = $0.kind { return true }; return false }) {
				tiltRiskCount += 1
			}
			if tags.contains(where: { $0.kind == .smurfSignal }) {
				smurfSignalCount += 1
			}
		}
		
		var topThreatName: String?
		var topThreatACS: Int?
		var bestThreatScore = Double(-1)
		for id in threatPool {
			guard case .loaded(let stats) = overviewState(for: id), stats.matchesAnalyzed >= 2 else { continue }
			let score = stats.avgACS * Double(0.7) + stats.avgKD * Double(80)
			if score > bestThreatScore {
				bestThreatScore = score
				topThreatName = names[id]
				topThreatACS = Int(stats.avgACS.rounded())
			}
		}
		
		var seenParties: Set<Int> = []
		var stackLabels: [String] = []
		let enemySet = Set(enemyIDs)
		for id in (enemyIDs.isEmpty ? allyIDs : enemyIDs) {
			guard let group = partyGroup(for: id),
				  enemyIDs.isEmpty || group.memberIDs.contains(where: { enemySet.contains($0) }),
				  seenParties.insert(group.id).inserted else {
				continue
			}
			stackLabels.append(String(localized: "P\(group.id) \(group.sizeLabel)"))
		}
		
		return LobbyScoutSummary(
			scoutedCount: scoutedCount,
			totalPlayers: allIDs.count,
			topThreatName: topThreatName,
			topThreatACS: topThreatACS,
			enemyStackLabels: stackLabels,
			tiltRiskCount: tiltRiskCount,
			smurfSignalCount: smurfSignalCount
		)
	}
}
