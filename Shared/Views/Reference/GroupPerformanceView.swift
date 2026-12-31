import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

// MARK: - Formatting Helpers

enum GroupFormatters {
	static func percentText(_ fraction: Double) -> String {
		let pct = Int((fraction * Double(100)).rounded())
		return "\(pct)%"
	}
	
	static func kdText(_ kd: Double) -> String {
		String(format: "%.2f", kd)
	}
	
	static func deltaPercentText(_ deltaPoints: Double) -> String {
		let rounded = Int(deltaPoints.rounded())
		if rounded > 0 { return "+\(rounded)%" }
		return "\(rounded)%"
	}
	
	static func deltaColor(_ deltaPoints: Double) -> Color {
		let rounded = Int(deltaPoints.rounded())
		if rounded > 0 { return .valorantBlue }
		if rounded < 0 { return .valorantRed }
		return .secondary
	}
	
	static func winRateColor(_ fraction: Double, decided: Int) -> Color {
		guard decided > 0 else { return .secondary }
		if fraction >= Double(0.55) { return .valorantBlue }
		if fraction <= Double(0.45) { return .valorantRed }
		return .primary
	}
	
	static func rrText(_ rr: Int) -> String {
		rr >= 0 ? "+\(rr) RR" : "\(rr) RR"
	}
	
	static func durationText(_ seconds: TimeInterval) -> String {
		let totalMinutes = Int((seconds / Double(60)).rounded())
		let hours = totalMinutes / 60
		let minutes = totalMinutes % 60
		if hours > 0 {
			return String(localized: "\(hours)h \(minutes)m")
		}
		return String(localized: "\(minutes)m")
	}
}

// MARK: - Task & Filter Keys

fileprivate struct GroupComputeKey: Equatable {
	var revision: Int
	var selectedActID: Season.ID?
	var queueScope: GroupPerformanceQueueScope
	var sortOrder: GroupPerformanceSort
	var friendHints: [User.ID: GroupFriendHint]
	var resolvedNamesVersion: Int
	var isOwnAccount: Bool
	var matchCount: Int
	var latestMatchID: Match.ID?
}

fileprivate struct GroupSyncCheckKey: Equatable {
	var matchCount: Int
	var latestMatchID: Match.ID?
	var revision: Int
	var isBackfilling: Bool
	var selectedActID: Season.ID?
	var queueScope: GroupPerformanceQueueScope
	var unavailableCount: Int
}

fileprivate struct GroupMatchListSyncKey: Equatable {
	var count: Int
	var firstID: Match.ID?
	var lastID: Match.ID?
}

fileprivate struct GroupPrepareRowsKey: Equatable {
	var report: GroupPerformanceReport?
	var isResolvingNames: Bool
}

fileprivate struct GroupFilterKey: Equatable {
	var debouncedSearch: String
	var stackFilter: StackSizeFilter
	var onlyMultiMatchSquads: Bool
}

// MARK: - Main Group Performance View

struct GroupPerformanceView: View {
	let userID: User.ID
	var isOwnAccount: Bool = true
	var subjectDisplayName: String? = nil
	var initialMatches: [CompetitiveUpdate] = []
	
	@LocalData var matchList: MatchList?
	@ObservedObject private var cacheStore = GroupPerformanceCacheStore.shared
	
	@Environment(\.valorantLoad) private var load
	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var viewMode: GroupViewMode = .players
	@State private var selectedActID: Season.ID? = nil
	@State private var queueScope: GroupPerformanceQueueScope = .allTeamModes
	@State private var sortOrder: GroupPerformanceSort = .matches
	@State private var stackFilter: StackSizeFilter = .all
	@State private var onlyMultiMatchSquads = true
	@State private var searchText = ""
	@State private var debouncedSearch = ""
	@State private var showAllFriends = false
	@State private var showAllRandoms = false
	@State private var showAllSquads = false
	
	@State private var report: GroupPerformanceReport?
	@State private var cachedEntriesSnapshot: [CachedGroupMatchSummary] = []
	@State private var allFriendRows: [PreparedPlayerRowModel] = []
	@State private var allRandomRows: [PreparedPlayerRowModel] = []
	@State private var allSquadRows: [PreparedSquadRowModel] = []
	@State private var filteredFriendRows: [PreparedPlayerRowModel] = []
	@State private var filteredRandomRows: [PreparedPlayerRowModel] = []
	@State private var filteredSquadRows: [PreparedSquadRowModel] = []
	@State private var multiMatchSquadsAvailable = false
	@State private var playersByID: [User.ID: PlayerSynergyReport] = [:]
	@State private var squadsByID: [String: SquadPerformanceReport] = [:]
	@State private var unresolvedNetworkIDs: [User.ID] = []
	
	@State private var selectedPlayer: PlayerSynergyReport?
	@State private var selectedSquad: SquadPerformanceReport?
	
	@State private var friendHintsSnapshot: [User.ID: GroupFriendHint] = [:]
	@State private var resolvedNamesByID: [User.ID: ResolvedPlayerName] = [:]
	@State private var resolvedNamesVersion = 0
	@State private var attemptedNameFetchIDs: Set<User.ID> = []
	@State private var isResolvingNames = false
	@State private var uncachedMatchIDs: [Match.ID] = []
	@State private var unavailableSyncIDs: Set<Match.ID> = []
	@State private var isSyncingMatches = false
	@State private var syncedProgress: (done: Int, total: Int)?
	@State private var syncTask: Task<Void, Never>?
	@State private var isLoadingOlder = false
	@State private var showingCustomGroupBuilder = false
	@Namespace private var modeNamespace
	
	init(
		userID: User.ID,
		isOwnAccount: Bool = true,
		subjectDisplayName: String? = nil,
		initialMatches: [CompetitiveUpdate] = []
	) {
		self.userID = userID
		self.isOwnAccount = isOwnAccount
		self.subjectDisplayName = subjectDisplayName
		self.initialMatches = initialMatches
		self._matchList = .init(id: userID)
	}
	
	private var activeMatches: [CompetitiveUpdate] {
		let loaded = matchList?.matches ?? []
		return loaded.isEmpty ? initialMatches : loaded
	}
	
	var body: some View {
		let computeKey = GroupComputeKey(
			revision: cacheStore.revision,
			selectedActID: selectedActID,
			queueScope: queueScope,
			sortOrder: sortOrder,
			friendHints: isOwnAccount ? friendHintsSnapshot : [:],
			resolvedNamesVersion: resolvedNamesVersion,
			isOwnAccount: isOwnAccount,
			matchCount: activeMatches.count,
			latestMatchID: activeMatches.first?.id
		)
		let syncCheckKey = GroupSyncCheckKey(
			matchCount: activeMatches.count,
			latestMatchID: activeMatches.first?.id,
			revision: cacheStore.revision,
			isBackfilling: cacheStore.isBackfilling,
			selectedActID: selectedActID,
			queueScope: queueScope,
			unavailableCount: unavailableSyncIDs.count
		)
		let prepareKey = GroupPrepareRowsKey(report: report, isResolvingNames: isResolvingNames)
		let filterKey = GroupFilterKey(
			debouncedSearch: debouncedSearch,
			stackFilter: stackFilter,
			onlyMultiMatchSquads: onlyMultiMatchSquads
		)
		let listSyncKey = GroupMatchListSyncKey(
			count: activeMatches.count,
			firstID: activeMatches.first?.id,
			lastID: activeMatches.last?.id
		)
		
		GroupPerformanceListSurface(
			userID: userID,
			isOwnAccount: isOwnAccount,
			subjectDisplayName: subjectDisplayName,
			viewMode: $viewMode,
			selectedActID: $selectedActID,
			queueScope: $queueScope,
			sortOrder: $sortOrder,
			stackFilter: $stackFilter,
			onlyMultiMatchSquads: $onlyMultiMatchSquads,
			searchText: $searchText,
			debouncedSearch: $debouncedSearch,
			showAllFriends: $showAllFriends,
			showAllRandoms: $showAllRandoms,
			showAllSquads: $showAllSquads,
			selectedPlayer: $selectedPlayer,
			selectedSquad: $selectedSquad,
			showingCustomGroupBuilder: $showingCustomGroupBuilder,
			report: report,
			cachedEntriesSnapshot: cachedEntriesSnapshot,
			friendHintsSnapshot: isOwnAccount ? friendHintsSnapshot : [:],
			resolvedNamesByID: resolvedNamesByID,
			filteredFriendRows: filteredFriendRows,
			filteredRandomRows: filteredRandomRows,
			filteredSquadRows: filteredSquadRows,
			multiMatchSquadsAvailable: multiMatchSquadsAvailable,
			playersByID: playersByID,
			squadsByID: squadsByID,
			uncachedMatchCount: uncachedMatchIDs.count,
			isSyncingMatches: isSyncingMatches,
			syncedProgress: syncedProgress,
			onSyncUncached: syncUncachedMatches
		)
		.modifier(GroupPerformanceNavModifier(
			userID: userID,
			isOwnAccount: isOwnAccount,
			selectedPlayer: $selectedPlayer,
			selectedSquad: $selectedSquad,
			showingCustomGroupBuilder: $showingCustomGroupBuilder,
			sortOrder: $sortOrder,
			canLoadOlder: matchList?.canLoadOlderMatches == true,
			isLoadingOlder: isLoadingOlder,
			onLoadOlder: loadOlderHistory
		))
		.modifier(GroupPerformanceSheetModifier(
			userID: userID,
			isPresented: $showingCustomGroupBuilder,
			entries: cachedEntriesSnapshot,
			rrDeltaByMatchID: buildRRDeltaMap(),
			friendHints: isOwnAccount ? friendHintsSnapshot : [:],
			resolvedNames: resolvedNamesByID,
			isOwnAccount: isOwnAccount,
			selectableTeammates: report?.allSelectableTeammates ?? [],
			selectedActID: selectedActID,
			queueScope: queueScope,
			overallWinRate: report?.overallStats.winRate ?? Double(0)
		))
		.modifier(GroupPerformanceDataTasksModifier(
			userID: userID,
			listSyncKey: listSyncKey,
			computeKey: computeKey,
			prepareKey: prepareKey,
			syncCheckKey: syncCheckKey,
			activeMatches: activeMatches,
			cacheStore: cacheStore,
			onSyncMissingCheck: triggerSyncIfNeeded,
			onRecomputeReport: recomputeReport,
			onPrepareRows: prepareRowModels,
			onDisappearCleanup: cancelSyncTask
		))
		.modifier(GroupPerformanceFilterTasksModifier(
			searchText: searchText,
			filterKey: filterKey,
			unresolvedNetworkIDs: unresolvedNetworkIDs,
			onDebouncedSearch: { debouncedSearch = $0 },
			onApplyFilters: applyFilters,
			onResolveNames: resolveMissingNamesViaAPI
		))
		.withLocalData($matchList, id: userID, shouldAutoUpdate: true)
		.background {
			if isOwnAccount {
				GroupFriendHintsObserver(friendHints: $friendHintsSnapshot)
			}
		}
	}
	
	private func triggerSyncIfNeeded() {
		recomputeUncachedMatchIDs()
		if !uncachedMatchIDs.isEmpty && !isSyncingMatches && !cacheStore.isBackfilling {
			syncUncachedMatches()
		}
	}
	
	private func cancelSyncTask() {
		syncTask?.cancel()
		syncTask = nil
	}
	
	// MARK: - Data & Off-Main-Thread Row Preparation
	
	private func buildRRDeltaMap() -> [Match.ID: Int] {
		var map: [Match.ID: Int] = [:]
		for match in activeMatches where match.isRanked {
			map[match.id] = match.ratingEarned
		}
		return map
	}
	
	private func recomputeUncachedMatchIDs() {
		guard !cacheStore.isBackfilling else { return }
		let selectedAct = selectedActID.flatMap { seasons?.act($0) }
		let storeUnavailable = cacheStore.unavailableMatchIDs(for: userID)
		uncachedMatchIDs = activeMatches
			.filter { match in
				guard match.mapID != nil else { return false }
				if let selectedAct, !selectedAct.timeSpan.contains(match.startTime) {
					return false
				}
				guard queueScope.acceptsUpdate(match) else { return false }
				return !cacheStore.hasCachedSummary(for: userID, matchID: match.id)
					&& !unavailableSyncIDs.contains(match.id)
					&& !storeUnavailable.contains(match.id)
			}
			.map(\.id)
	}
	
	private func recomputeUnresolvedIDs(for report: GroupPerformanceReport?) {
		guard let report else {
			unresolvedNetworkIDs = []
			return
		}
		var seen: Set<User.ID> = []
		var ids: [User.ID] = []
		
		func collect(_ id: User.ID, hasResolvedName: Bool) {
			guard !hasResolvedName,
				  !attemptedNameFetchIDs.contains(id),
				  resolvedNamesByID[id] == nil,
				  seen.insert(id).inserted else { return }
			ids.append(id)
		}
		
		for player in report.friends {
			collect(player.id, hasResolvedName: player.hasResolvedName)
		}
		for player in report.randoms {
			collect(player.id, hasResolvedName: player.hasResolvedName)
		}
		for mate in report.allSelectableTeammates {
			collect(mate.id, hasResolvedName: mate.hasResolvedName)
		}
		for squad in report.squads {
			for member in squad.members {
				collect(member.id, hasResolvedName: member.hasResolvedName)
			}
		}
		let sorted = ids.sorted { $0.description < $1.description }
		if sorted != unresolvedNetworkIDs {
			unresolvedNetworkIDs = sorted
		}
	}
	
	private func prepareRowModels(for key: GroupPrepareRowsKey) async {
		guard let report = key.report else {
			allFriendRows = []
			allRandomRows = []
			allSquadRows = []
			filteredFriendRows = []
			filteredRandomRows = []
			filteredSquadRows = []
			multiMatchSquadsAvailable = false
			playersByID = [:]
			squadsByID = [:]
			unresolvedNetworkIDs = []
			return
		}
		
		let isResolving = key.isResolvingNames
		let isStreamerMode = AppSettings.isStreamerModeEnabled
		
		let prepared = await Task.detached(priority: .userInitiated) {
			let friendRows = report.friends.map {
				PreparedPlayerRowModel.make(
					from: $0,
					showEncounterSplit: false,
					isResolvingNames: isResolving,
					isStreamerMode: isStreamerMode
				)
			}
			let randomRows = report.randoms.map {
				PreparedPlayerRowModel.make(
					from: $0,
					showEncounterSplit: true,
					isResolvingNames: isResolving,
					isStreamerMode: isStreamerMode
				)
			}
			let squadRows = report.squads.map {
				PreparedSquadRowModel.make(from: $0, isResolvingNames: isResolving)
			}
			var pMap: [User.ID: PlayerSynergyReport] = Dictionary(minimumCapacity: report.friends.count + report.randoms.count)
			for p in report.friends { pMap[p.id] = p }
			for p in report.randoms { pMap[p.id] = p }
			var sMap: [String: SquadPerformanceReport] = Dictionary(minimumCapacity: report.squads.count)
			for s in report.squads { sMap[s.id] = s }
			return (friendRows, randomRows, squadRows, pMap, sMap)
		}.value
		
		guard !Task.isCancelled else { return }
		allFriendRows = prepared.0
		allRandomRows = prepared.1
		allSquadRows = prepared.2
		playersByID = prepared.3
		squadsByID = prepared.4
		applyFilters()
		recomputeUnresolvedIDs(for: report)
	}
	
	private func applyFilters() {
		let query = debouncedSearch.lowercased()
		if query.isEmpty {
			filteredFriendRows = allFriendRows
			filteredRandomRows = allRandomRows
		} else {
			filteredFriendRows = allFriendRows.filter { $0.searchIndex.contains(query) }
			filteredRandomRows = allRandomRows.filter { $0.searchIndex.contains(query) }
		}
		
		let matchingSizeAndSearch = allSquadRows.filter { squad in
			guard stackFilter.matches(stackSize: squad.stackSize) else { return false }
			if !query.isEmpty {
				return squad.searchIndex.contains(query)
			}
			return true
		}
		let multiMatchAvailable = matchingSizeAndSearch.contains { $0.matchesCount >= 2 }
		multiMatchSquadsAvailable = multiMatchAvailable
		filteredSquadRows = (onlyMultiMatchSquads && multiMatchAvailable && query.isEmpty)
			? matchingSizeAndSearch.filter { $0.matchesCount >= 2 }
			: matchingSizeAndSearch
	}
	
	private func recomputeReport() async {
		let entries = cacheStore.cachedEntriesSnapshot(for: userID)
		cachedEntriesSnapshot = entries
		let rrMap = buildRRDeltaMap()
		let ownAccount = isOwnAccount
		let hints = ownAccount ? friendHintsSnapshot : [:]
		let actFilter = selectedActID
		let scope = queueScope
		let sort = sortOrder
		
		var mergedNames = resolvedNamesByID
		var missingIDs: Set<User.ID> = []
		for entry in entries {
			for participant in entry.participants {
				guard participant.gameName.isEmpty,
					  mergedNames[participant.id] == nil,
					  (hints[participant.id]?.gameName.isEmpty ?? true) else { continue }
				missingIDs.insert(participant.id)
			}
		}
		
		var resolvedNewLocalName = false
		if !missingIDs.isEmpty {
			let cachedUsers = await LocalDataProvider.shared.userManager.cachedObjects(for: missingIDs)
			for user in cachedUsers where !user.gameName.isEmpty {
				mergedNames[user.id] = ResolvedPlayerName(gameName: user.gameName, tagLine: user.tagLine)
				resolvedNewLocalName = true
			}
			
			let history = UsernameHistoryStore.shared.recordsByPlayer
			for id in missingIDs where mergedNames[id] == nil {
				if let latest = history[id]?.last, !latest.gameName.isEmpty {
					mergedNames[id] = ResolvedPlayerName(gameName: latest.gameName, tagLine: latest.tagLine)
					resolvedNewLocalName = true
				}
			}
		}
		
		if resolvedNewLocalName {
			resolvedNamesByID = mergedNames
		}
		let namesSnapshot = mergedNames
		
		let computed = await Task.detached(priority: .userInitiated) {
			GroupPerformanceCalculator.compute(
				entries: entries,
				rrDeltaByMatchID: rrMap,
				friendHints: hints,
				resolvedNames: namesSnapshot,
				isOwnAccount: ownAccount,
				selectedActID: actFilter,
				queueScope: scope,
				sort: sort
			)
		}.value
		
		guard !Task.isCancelled else { return }
		report = computed
		recomputeUnresolvedIDs(for: computed)
	}
	
	private func resolveMissingNamesViaAPI(_ ids: [User.ID]) async {
		let pendingIDs = ids.filter { !attemptedNameFetchIDs.contains($0) && resolvedNamesByID[$0] == nil }
		guard !pendingIDs.isEmpty else { return }
		
		isResolvingNames = true
		defer { isResolvingNames = false }
		
		let chunkSize = 40
		let collector = NameFetchCollector()
		await load { client in
			for start in stride(from: 0, to: pendingIDs.count, by: chunkSize) {
				if Task.isCancelled { break }
				let end = min(start + chunkSize, pendingIDs.count)
				let chunk = Array(pendingIDs[start..<end])
				do {
					let users = try await client.getUsers(for: chunk)
					collector.users.append(contentsOf: users)
					collector.succeededIDs.formUnion(chunk)
				} catch {
					// Ignore per-chunk failure so other chunks still proceed and failed batches can retry later.
				}
			}
		}
		
		guard !Task.isCancelled else { return }
		
		let nonEmptyUsers = collector.users.filter { !$0.gameName.isEmpty }
		if !nonEmptyUsers.isEmpty {
			LocalDataProvider.shared.userManager.store(nonEmptyUsers, asOf: .now)
		}
		
		var didUpdateNames = false
		for user in nonEmptyUsers {
			UsernameHistoryStore.record(user)
			resolvedNamesByID[user.id] = ResolvedPlayerName(gameName: user.gameName, tagLine: user.tagLine)
			didUpdateNames = true
		}
		
		// Mark succeeded chunks only after requests settle so `.task(id: unresolvedNetworkIDs)` does not self-cancel mid-flight.
		attemptedNameFetchIDs.formUnion(collector.succeededIDs)
		if didUpdateNames {
			resolvedNamesVersion += 1
		}
		recomputeUnresolvedIDs(for: report)
	}
	
	private func syncUncachedMatches() {
		let toFetch = Array(uncachedMatchIDs.prefix(40))
		guard !toFetch.isEmpty, !isSyncingMatches else { return }
		
		syncTask?.cancel()
		syncTask = Task {
			isSyncingMatches = true
			syncedProgress = (0, toFetch.count)
			defer {
				isSyncingMatches = false
				syncedProgress = nil
				syncTask = nil
			}
			
			await load { client in
				let maxConcurrent = 3
				var completedCount = 0
				
				await withTaskGroup(of: (Match.ID, Bool).self) { group in
					var nextIndex = 0
					
					func enqueueNext() {
						guard nextIndex < toFetch.count, !Task.isCancelled else { return }
						let matchID = toFetch[nextIndex]
						nextIndex += 1
						group.addTask {
							try? await client.fetchMatchDetails(for: matchID)
							let loaded = await MainActor.run {
								LocalDataProvider.shared.matchDetailsManager.loadedObject(for: matchID) != nil
							}
							return (matchID, loaded)
						}
					}
					
					for _ in 0..<min(maxConcurrent, toFetch.count) {
						enqueueNext()
					}
					
					while let (matchID, success) = await group.next() {
						completedCount += 1
						if !success {
							unavailableSyncIDs.insert(matchID)
							cacheStore.markUnavailable(matchID, for: userID)
						}
						syncedProgress = (completedCount, toFetch.count)
						enqueueNext()
					}
				}
			}
			
			if !Task.isCancelled {
				let ids = activeMatches.map(\.id)
				await cacheStore.syncMissingMatches(for: userID, matchIDs: ids)
				recomputeUncachedMatchIDs()
			}
		}
	}
	
	private func loadOlderHistory() {
		guard !isLoadingOlder else { return }
		isLoadingOlder = true
		Task {
			defer { isLoadingOlder = false }
			await load { client in
				try? await client.updateMatchList(for: userID) { list in
					try await client.loadOlderMatches(for: &list)
				}
			}
		}
	}
}

// MARK: - Nominal List Surface (Breaks Deep Generic Metadata Chain)

private struct GroupPerformanceListSurface: View {
	let userID: User.ID
	let isOwnAccount: Bool
	let subjectDisplayName: String?
	@Binding var viewMode: GroupViewMode
	@Binding var selectedActID: Season.ID?
	@Binding var queueScope: GroupPerformanceQueueScope
	@Binding var sortOrder: GroupPerformanceSort
	@Binding var stackFilter: StackSizeFilter
	@Binding var onlyMultiMatchSquads: Bool
	@Binding var searchText: String
	@Binding var debouncedSearch: String
	@Binding var showAllFriends: Bool
	@Binding var showAllRandoms: Bool
	@Binding var showAllSquads: Bool
	@Binding var selectedPlayer: PlayerSynergyReport?
	@Binding var selectedSquad: SquadPerformanceReport?
	@Binding var showingCustomGroupBuilder: Bool
	let report: GroupPerformanceReport?
	let cachedEntriesSnapshot: [CachedGroupMatchSummary]
	let friendHintsSnapshot: [User.ID: GroupFriendHint]
	let resolvedNamesByID: [User.ID: ResolvedPlayerName]
	let filteredFriendRows: [PreparedPlayerRowModel]
	let filteredRandomRows: [PreparedPlayerRowModel]
	let filteredSquadRows: [PreparedSquadRowModel]
	let multiMatchSquadsAvailable: Bool
	let playersByID: [User.ID: PlayerSynergyReport]
	let squadsByID: [String: SquadPerformanceReport]
	let uncachedMatchCount: Int
	let isSyncingMatches: Bool
	let syncedProgress: (done: Int, total: Int)?
	let onSyncUncached: () -> Void
	
	@Environment(\.seasons) private var seasons
	@Environment(\.colorScheme) private var colorScheme
	@Namespace private var modeNamespace
	
	var body: some View {
		List {
			if !isOwnAccount {
				inspectedPlayerBanner
					.listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 6, trailing: 16))
					.listRowBackground(Color.clear)
					.listRowSeparator(.hidden)
			}
			
			modePickerBar
				.listRowInsets(EdgeInsets(top: isOwnAccount ? 12 : 6, leading: 16, bottom: 10, trailing: 16))
				.listRowBackground(Color.clear)
				.listRowSeparator(.hidden)
			
			filterControlsRow
				.listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 14, trailing: 16))
				.listRowBackground(Color.clear)
				.listRowSeparator(.hidden)
			
			if isSyncingMatches {
				syncMissingMatchesBanner
					.listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 14, trailing: 16))
					.listRowBackground(Color.clear)
					.listRowSeparator(.hidden)
			}
			
			if let report {
				if viewMode == .prep {
					TeamCompVetoView(
						userID: userID,
						entries: cachedEntriesSnapshot,
						report: report,
						friendHints: friendHintsSnapshot,
						resolvedNames: resolvedNamesByID,
						selectedActID: selectedActID,
						queueScope: queueScope
					)
					.listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 18, trailing: 16))
					.listRowBackground(Color.clear)
					.listRowSeparator(.hidden)
				} else if report.analyzedMatches == 0 {
					noAnalyzedMatchesCard
						.listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 18, trailing: 16))
						.listRowBackground(Color.clear)
						.listRowSeparator(.hidden)
				} else if viewMode == .players {
					playersModeRows(report)
				} else {
					groupsModeRows(report)
				}
			} else {
				loadingCard
					.listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 18, trailing: 16))
					.listRowBackground(Color.clear)
					.listRowSeparator(.hidden)
			}
		}
		.listStyle(.plain)
		.scrollContentBackground(.hidden)
		.background(Color.groupedBackground.ignoresSafeArea())
	}
	
	private var inspectedPlayerBanner: some View {
		HStack(spacing: 8) {
			Image(systemName: "person.crop.circle.fill")
				.font(.subheadline)
				.foregroundStyle(.tint)
			
			let label = (subjectDisplayName?.isEmpty == false) ? subjectDisplayName! : String(localized: "Inspected Player")
			Text("Viewing group stats for \(label)")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.primary)
				.lineLimit(1)
			
			Spacer()
		}
		.padding(.horizontal, 12)
		.padding(.vertical, 9)
		.reconSurface(radius: AppRadius.nested, colorScheme: colorScheme)
	}
	
	private var modePickerBar: some View {
		HStack(spacing: 4) {
			ForEach(GroupViewMode.allCases) { mode in
				let isSelected = (viewMode == mode)
				Button {
					withAnimation(.easeInOut(duration: Double(0.18))) {
						viewMode = mode
					}
				} label: {
					HStack(spacing: 6) {
						Image(systemName: modeIcon(for: mode))
							.font(.caption.weight(.semibold))
						Text(mode.title)
							.font(.subheadline.weight(isSelected ? .semibold : .medium))
							.lineLimit(1)
							.minimumScaleFactor(0.85)
					}
					.foregroundStyle(isSelected ? .primary : .secondary)
					.frame(maxWidth: .infinity)
					.padding(.vertical, 8)
					.background {
						if isSelected {
							Capsule()
								.fill(Color.secondary.opacity(Double(0.24)))
								.matchedGeometryEffect(id: "group_perf_mode_pill", in: modeNamespace)
						}
					}
					.contentShape(Capsule())
				}
				.buttonStyle(.plain)
			}
		}
		.padding(4)
		.background(Color.secondaryGroupedBackground, in: Capsule())
	}
	
	private func modeIcon(for mode: GroupViewMode) -> String {
		switch mode {
		case .players: return "person.2.fill"
		case .groups: return "person.3.fill"
		case .prep: return "shield.checkered"
		}
	}
	
	private var filterControlsRow: some View {
		HStack(spacing: 6) {
			Menu {
				Button {
					selectedActID = nil
				} label: {
					HStack {
						Text("All Acts")
						if selectedActID == nil { Image(systemName: "checkmark") }
					}
				}
				
				if let acts = seasons?.collection.actsInOrder.reversed() {
					ForEach(Array(acts.prefix(12))) { act in
						Button {
							selectedActID = act.id
						} label: {
							HStack {
								Text(act.nameWithEpisode)
								if selectedActID == act.id { Image(systemName: "checkmark") }
							}
						}
					}
				}
			} label: {
				filterPill(
					title: selectedActTitle,
					systemImage: "calendar",
					isActive: selectedActID != nil
				)
			}
			.frame(maxWidth: .infinity)
			
			Menu {
				ForEach(GroupPerformanceQueueScope.allCases) { scope in
					Button {
						queueScope = scope
					} label: {
						HStack {
							Text(scope.title)
							if queueScope == scope { Image(systemName: "checkmark") }
						}
					}
				}
			} label: {
				filterPill(
					title: queueScope.title,
					systemImage: "line.3.horizontal.decrease.circle",
					isActive: queueScope != .allTeamModes
				)
			}
			.frame(maxWidth: .infinity)
			
			Menu {
				Picker("Sort By", selection: $sortOrder) {
					ForEach(GroupPerformanceSort.allCases) { option in
						Label(option.title, systemImage: option.icon)
							.tag(option)
					}
				}
			} label: {
				filterPill(
					title: sortOrder.title,
					systemImage: sortOrder.icon,
					isActive: true
				)
			}
			.frame(maxWidth: .infinity)
		}
	}
	
	private func filterPill(title: String, systemImage: String, isActive: Bool = false) -> some View {
		HStack(spacing: 4) {
			Image(systemName: systemImage)
				.font(.caption2.weight(.semibold))
				.foregroundStyle(isActive ? Color.accentColor : .secondary)
			Text(title)
				.font(.caption.weight(.bold))
				.lineLimit(1)
				.minimumScaleFactor(0.75)
			Image(systemName: "chevron.down")
				.font(.caption2.weight(.bold))
				.foregroundStyle(isActive ? Color.accentColor.opacity(Double(0.8)) : .secondary)
		}
		.padding(.horizontal, 12)
		.padding(.vertical, 8)
		.background(
			isActive ? Color.accentColor.opacity(Double(0.14)) : Color.secondaryGroupedBackground,
			in: RoundedRectangle(cornerRadius: 11, style: .continuous)
		)
		.overlay {
			RoundedRectangle(cornerRadius: 11, style: .continuous)
				.strokeBorder(
					isActive ? Color.accentColor.opacity(Double(0.32)) : Color.cardBorder(for: colorScheme),
					lineWidth: 0.5
				)
		}
		.foregroundStyle(isActive ? Color.accentColor : .primary)
	}
	
	private var selectedActTitle: String {
		if let selectedActID, let act = seasons?.act(selectedActID) {
			return act.nameWithEpisode
		}
		return String(localized: "All Acts")
	}
	
	private var syncMissingMatchesBanner: some View {
		HStack(spacing: 12) {
			Image(systemName: "arrow.down.circle.fill")
				.font(.title3)
				.foregroundStyle(.tint)
			
			VStack(alignment: .leading, spacing: 2) {
				if let syncedProgress {
					Text("Downloading match details (\(syncedProgress.done)/\(syncedProgress.total))…")
						.font(.caption.weight(.semibold))
				} else {
					(uncachedMatchCount == 1 ? Text("Sync 1 uncached match") : Text("Sync \(uncachedMatchCount) uncached matches"))
						.font(.caption.weight(.semibold))
					Text("Download match details to discover more repeated players and stacks.")
						.font(.caption2)
						.foregroundStyle(.secondary)
						.fixedSize(horizontal: false, vertical: true)
				}
			}
			
			Spacer()
			
			Button(action: onSyncUncached) {
				if isSyncingMatches {
					ProgressView()
						.scaleEffect(0.85)
				} else {
					Text("Load")
						.font(.caption.weight(.bold))
						.foregroundStyle(.white)
						.padding(.horizontal, 12)
						.padding(.vertical, 6)
						.background(.tint, in: Capsule())
				}
			}
			.disabled(isSyncingMatches)
		}
		.padding(12)
		.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme)
	}
	
	@ViewBuilder
	private func playersModeRows(_ report: GroupPerformanceReport) -> some View {
		overviewHeroCard(report)
			.listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 14, trailing: 16))
			.listRowBackground(Color.clear)
			.listRowSeparator(.hidden)
		
		searchBar
			.listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 14, trailing: 16))
			.listRowBackground(Color.clear)
			.listRowSeparator(.hidden)
		
		let isSearching = !debouncedSearch.isEmpty
		
		friendsSectionRows(filteredFriendRows, isSearching: isSearching)
		
		randomsSectionRows(filteredRandomRows, isSearching: isSearching)
		
		if filteredFriendRows.isEmpty && filteredRandomRows.isEmpty && isSearching {
			Text("No players match \"\(debouncedSearch)\".")
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.frame(maxWidth: .infinity)
				.padding(20)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				.listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 18, trailing: 16))
				.listRowBackground(Color.clear)
				.listRowSeparator(.hidden)
		}
	}
	
	private func overviewHeroCard(_ report: GroupPerformanceReport) -> some View {
		VStack(alignment: .leading, spacing: 14) {
			HStack {
				Text("GROUP OVERVIEW")
					.font(.caption.weight(.bold))
					.tracking(0.8)
					.foregroundStyle(.secondary)
				
				Spacer()
				
				(report.analyzedMatches == 1 ? Text("1 match") : Text("\(report.analyzedMatches) matches"))
					.font(.caption.weight(.semibold).monospacedDigit())
					.foregroundStyle(.secondary)
					.padding(.horizontal, 9)
					.padding(.vertical, 4)
					.background(Color.tertiaryGroupedBackground, in: Capsule())
			}
			
			HStack(spacing: 10) {
				soloVsGroupTile(
					title: "SOLO",
					stats: report.soloStats,
					accent: .valorantBlue
				)
				
				soloVsGroupTile(
					title: "GROUPED",
					stats: report.groupedStats,
					accent: Color.accentColor
				)
			}
			
			if !report.stackSizes.isEmpty {
				ScrollView(.horizontal, showsIndicators: false) {
					HStack(spacing: 8) {
						ForEach(report.stackSizes) { item in
							Button {
								if item.stackSize >= 2 {
									withAnimation(.easeInOut(duration: Double(0.18))) {
										stackFilter = StackSizeFilter(rawValue: min(5, item.stackSize)) ?? .all
										viewMode = .groups
									}
								}
							} label: {
								VStack(alignment: .leading, spacing: 3) {
									Text(item.label.uppercased())
										.font(.caption2.weight(.bold))
										.foregroundStyle(.secondary)
									Text(GroupFormatters.percentText(item.stats.winRate))
										.font(.subheadline.weight(.bold).monospacedDigit())
										.foregroundStyle(GroupFormatters.winRateColor(item.stats.winRate, decided: item.stats.decidedMatches))
									Text("\(item.stats.matches)G · \(item.stats.recordText)")
										.font(.caption2.monospacedDigit())
										.foregroundStyle(.secondary)
								}
								.padding(.horizontal, 11)
								.padding(.vertical, 8)
								.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
							}
							.buttonStyle(.tactileRow)
						}
					}
				}
			}
			
			if let best = report.bestFriendPartner {
				Button {
					selectedPlayer = best
				} label: {
					HStack(spacing: 10) {
						Image(systemName: "sparkles")
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(Color.valorantGold)
						
						VStack(alignment: .leading, spacing: 1) {
							Text("BEST DUO SYNERGY")
								.font(.caption2.weight(.bold))
								.foregroundStyle(.secondary)
							Text("\(best.displayName) · \(GroupFormatters.percentText(best.stats.winRate)) WR (\(best.stats.recordText))")
								.font(.caption.weight(.semibold).monospacedDigit())
								.foregroundStyle(.primary)
								.lineLimit(1)
						}
						
						Spacer()
						
						Image(systemName: "chevron.right")
							.font(.caption2.weight(.semibold))
							.foregroundStyle(.secondary)
					}
					.padding(11)
					.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
				}
				.buttonStyle(.tactileRow)
			}
		}
		.padding(16)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	private func soloVsGroupTile(title: LocalizedStringKey, stats: GroupCombatStats, accent: Color) -> some View {
		VStack(alignment: .leading, spacing: 6) {
			HStack {
				Text(title)
					.font(.caption2.weight(.bold))
					.tracking(0.6)
					.foregroundStyle(.secondary)
				Spacer()
				Text("\(stats.matches)G")
					.font(.caption2.weight(.semibold).monospacedDigit())
					.foregroundStyle(.secondary)
			}
			
			Text(stats.matches > 0 ? GroupFormatters.percentText(stats.winRate) : "—")
				.font(.title2.weight(.bold).monospacedDigit())
				.foregroundStyle(stats.matches > 0 ? accent : .secondary)
			
			ZStack(alignment: .leading) {
				Capsule()
					.fill(Color.secondary.opacity(Double(0.18)))
				if stats.decidedMatches > 0 {
					HorizontalFillCapsuleShape(fraction: stats.winRate, minWidth: 4)
						.fill(accent)
				}
			}
			.frame(height: 4)
			
			HStack(spacing: 6) {
				Text(stats.matches > 0 ? stats.recordText : String(localized: "No matches"))
					.lineLimit(1)
				Spacer()
				if stats.matches > 0 {
					Text("K/D \(GroupFormatters.kdText(stats.kd))")
						.lineLimit(1)
				}
			}
			.font(.caption2.monospacedDigit())
			.foregroundStyle(.secondary)
		}
		.padding(12)
		.frame(maxWidth: .infinity, alignment: .leading)
		.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
	}
	
	private var searchBar: some View {
		HStack(spacing: 8) {
			Image(systemName: "magnifyingglass")
				.font(.subheadline)
				.foregroundStyle(.secondary)
			
			TextField("Search players or stacks", text: $searchText)
				.textInputAutocapitalization(.never)
				.autocorrectionDisabled()
			
			if !searchText.isEmpty {
				Button {
					searchText = ""
					debouncedSearch = ""
				} label: {
					Image(systemName: "xmark.circle.fill")
						.foregroundStyle(.secondary)
				}
				.buttonStyle(.plain)
			}
		}
		.padding(.horizontal, 12)
		.padding(.vertical, 10)
		.background(Color.secondaryGroupedBackground, in: Capsule())
	}
	
	@ViewBuilder
	private func friendsSectionRows(_ rows: [PreparedPlayerRowModel], isSearching: Bool) -> some View {
		if !rows.isEmpty || !isSearching {
			VStack(alignment: .leading, spacing: 2) {
				Text(isOwnAccount ? LocalizedStringKey("Friends — \(rows.count)") : LocalizedStringKey("Frequent Party — \(rows.count)"))
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.primary)
				Text(isOwnAccount
					? LocalizedStringKey("Riot friends & premade teammates played with 2+ times")
					: LocalizedStringKey("Premade teammates played with 2+ times"))
					.font(.caption2)
					.foregroundStyle(.secondary)
			}
			.frame(maxWidth: .infinity, alignment: .leading)
			.listRowInsets(EdgeInsets(top: 2, leading: 20, bottom: 8, trailing: 20))
			.listRowBackground(Color.clear)
			.listRowSeparator(.hidden)
		}
		
		if rows.isEmpty {
			if !isSearching {
				emptySectionCard(
					icon: "person.2",
					title: isOwnAccount ? LocalizedStringKey("No Repeated Friends Yet") : LocalizedStringKey("No Repeated Party Mates Yet"),
					subtitle: isOwnAccount
						? LocalizedStringKey("Play 2 or more matches with a friend or premade teammate in this filter to see synergy stats.")
						: LocalizedStringKey("No premade teammates with 2 or more matches appear in this filter.")
				)
				.listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 16, trailing: 16))
				.listRowBackground(Color.clear)
				.listRowSeparator(.hidden)
			}
		} else {
			let limit = (showAllFriends || isSearching) ? rows.count : 15
			let visibleCount = min(rows.count, limit)
			let showsExpand = !isSearching && rows.count > limit
			let totalRows = visibleCount + (showsExpand ? 1 : 0)
			
			ForEach(0..<visibleCount, id: \.self) { index in
				let row = rows[index]
				let position = ReconGroupedRowPosition.forIndex(index, count: totalRows)
				Button {
					selectedPlayer = playersByID[row.id]
				} label: {
					PlayerSynergyRow(model: row)
						.equatable()
				}
				.buttonStyle(.tactileRow)
				.reconGroupedRow(
					position: position,
					radius: AppRadius.largeCard,
					colorScheme: colorScheme,
					dividerLeadingInset: 68
				)
				.listRowInsets(EdgeInsets(
					top: 0,
					leading: 16,
					bottom: position.roundBottom ? 16 : 0,
					trailing: 16
				))
				.listRowBackground(Color.clear)
				.listRowSeparator(.hidden)
			}
			
			if showsExpand {
				Button {
					showAllFriends = true
				} label: {
					HStack {
						Text(isOwnAccount
							? LocalizedStringKey("Show All \(rows.count) Friends")
							: LocalizedStringKey("Show All \(rows.count) Party Mates"))
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(.tint)
						Spacer()
						Image(systemName: "chevron.down")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.secondary)
					}
					.padding(14)
					.contentShape(Rectangle())
				}
				.buttonStyle(.tactileRow)
				.reconGroupedRow(
					position: .bottom,
					radius: AppRadius.largeCard,
					colorScheme: colorScheme,
					dividerLeadingInset: 14,
					showsDivider: false
				)
				.listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 16, trailing: 16))
				.listRowBackground(Color.clear)
				.listRowSeparator(.hidden)
			}
		}
	}
	
	@ViewBuilder
	private func randomsSectionRows(_ rows: [PreparedPlayerRowModel], isSearching: Bool) -> some View {
		if !rows.isEmpty || !isSearching {
			VStack(alignment: .leading, spacing: 2) {
				Text("Random Players — \(rows.count)")
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.primary)
				Text("Non-premade players encountered more than once")
					.font(.caption2)
					.foregroundStyle(.secondary)
			}
			.frame(maxWidth: .infinity, alignment: .leading)
			.listRowInsets(EdgeInsets(top: 2, leading: 20, bottom: 8, trailing: 20))
			.listRowBackground(Color.clear)
			.listRowSeparator(.hidden)
		}
		
		if rows.isEmpty {
			if !isSearching {
				emptySectionCard(
					icon: "person.wave.2",
					title: "No Repeated Random Players",
					subtitle: "Non-premade teammates or opponents you cross paths with more than once appear here."
				)
				.listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 18, trailing: 16))
				.listRowBackground(Color.clear)
				.listRowSeparator(.hidden)
			}
		} else {
			let limit = (showAllRandoms || isSearching) ? rows.count : 15
			let visibleCount = min(rows.count, limit)
			let showsExpand = !isSearching && rows.count > limit
			let totalRows = visibleCount + (showsExpand ? 1 : 0)
			
			ForEach(0..<visibleCount, id: \.self) { index in
				let row = rows[index]
				let position = ReconGroupedRowPosition.forIndex(index, count: totalRows)
				Button {
					selectedPlayer = playersByID[row.id]
				} label: {
					PlayerSynergyRow(model: row)
						.equatable()
				}
				.buttonStyle(.tactileRow)
				.reconGroupedRow(
					position: position,
					radius: AppRadius.largeCard,
					colorScheme: colorScheme,
					dividerLeadingInset: 68
				)
				.listRowInsets(EdgeInsets(
					top: 0,
					leading: 16,
					bottom: position.roundBottom ? 18 : 0,
					trailing: 16
				))
				.listRowBackground(Color.clear)
				.listRowSeparator(.hidden)
			}
			
			if showsExpand {
				Button {
					showAllRandoms = true
				} label: {
					HStack {
						Text("Show All \(rows.count) Random Players")
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(.tint)
						Spacer()
						Image(systemName: "chevron.down")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.secondary)
					}
					.padding(14)
					.contentShape(Rectangle())
				}
				.buttonStyle(.tactileRow)
				.reconGroupedRow(
					position: .bottom,
					radius: AppRadius.largeCard,
					colorScheme: colorScheme,
					dividerLeadingInset: 14,
					showsDivider: false
				)
				.listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 18, trailing: 16))
				.listRowBackground(Color.clear)
				.listRowSeparator(.hidden)
			}
		}
	}
	
	@ViewBuilder
	private func groupsModeRows(_ report: GroupPerformanceReport) -> some View {
		customGroupCalloutButton
			.listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 14, trailing: 16))
			.listRowBackground(Color.clear)
			.listRowSeparator(.hidden)
		
		stackSizeBreakdownCard(report)
			.listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 14, trailing: 16))
			.listRowBackground(Color.clear)
			.listRowSeparator(.hidden)
		
		searchBar
			.listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 10, trailing: 16))
			.listRowBackground(Color.clear)
			.listRowSeparator(.hidden)
		
		stackFilterBar
			.listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 14, trailing: 16))
			.listRowBackground(Color.clear)
			.listRowSeparator(.hidden)
		
		let isSearching = !debouncedSearch.isEmpty
		
		HStack {
			Text("Squads — \(filteredSquadRows.count)")
				.font(.subheadline.weight(.semibold))
			
			Spacer()
			
			if multiMatchSquadsAvailable && !isSearching {
				Button {
					onlyMultiMatchSquads.toggle()
				} label: {
					Text(onlyMultiMatchSquads ? LocalizedStringKey("2+ Games") : LocalizedStringKey("All Stacks"))
						.font(.caption.weight(.semibold))
						.foregroundStyle(.tint)
						.padding(.horizontal, 10)
						.padding(.vertical, 4)
						.background(Color.secondaryGroupedBackground, in: Capsule())
				}
				.buttonStyle(.plain)
			}
		}
		.listRowInsets(EdgeInsets(top: 2, leading: 20, bottom: 8, trailing: 20))
		.listRowBackground(Color.clear)
		.listRowSeparator(.hidden)
		
		if filteredSquadRows.isEmpty {
			emptySectionCard(
				icon: "person.3",
				title: "No Matching Groups",
				subtitle: report.squads.isEmpty
					? LocalizedStringKey("Queue in a duo, trio, or full stack to track combined squad performance.")
					: LocalizedStringKey("No squads match your current stack filter.")
			)
			.listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 18, trailing: 16))
			.listRowBackground(Color.clear)
			.listRowSeparator(.hidden)
		} else {
			let limit = (showAllSquads || isSearching) ? filteredSquadRows.count : 20
			let visibleCount = min(filteredSquadRows.count, limit)
			let showsExpand = !isSearching && filteredSquadRows.count > limit
			let totalRows = visibleCount + (showsExpand ? 1 : 0)
			
			ForEach(0..<visibleCount, id: \.self) { index in
				let row = filteredSquadRows[index]
				let position = ReconGroupedRowPosition.forIndex(index, count: totalRows)
				Button {
					selectedSquad = squadsByID[row.id]
				} label: {
					SquadRow(model: row)
						.equatable()
				}
				.buttonStyle(.tactileRow)
				.reconGroupedRow(
					position: position,
					radius: AppRadius.largeCard,
					colorScheme: colorScheme,
					dividerLeadingInset: 14
				)
				.listRowInsets(EdgeInsets(
					top: 0,
					leading: 16,
					bottom: position.roundBottom ? 18 : 0,
					trailing: 16
				))
				.listRowBackground(Color.clear)
				.listRowSeparator(.hidden)
			}
			
			if showsExpand {
				Button {
					showAllSquads = true
				} label: {
					HStack {
						Text("Show All \(filteredSquadRows.count) Squads")
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(.tint)
						Spacer()
						Image(systemName: "chevron.down")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.secondary)
					}
					.padding(14)
					.contentShape(Rectangle())
				}
				.buttonStyle(.tactileRow)
				.reconGroupedRow(
					position: .bottom,
					radius: AppRadius.largeCard,
					colorScheme: colorScheme,
					dividerLeadingInset: 14,
					showsDivider: false
				)
				.listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 18, trailing: 16))
				.listRowBackground(Color.clear)
				.listRowSeparator(.hidden)
			}
		}
	}
	
	private var customGroupCalloutButton: some View {
		Button {
			showingCustomGroupBuilder = true
		} label: {
			HStack(spacing: 12) {
				ZStack {
					RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
						.fill(.tint).opacity(Double(0.16))
						.frame(width: 44, height: 44)
					Image(systemName: "person.3.sequence.fill")
						.font(.title3.weight(.semibold))
						.foregroundStyle(.tint)
				}
				
				VStack(alignment: .leading, spacing: 2) {
					Text("Inspect Custom Group")
						.font(.subheadline.weight(.bold))
						.foregroundStyle(.primary)
					Text("Pick a specific duo, trio, or full stack to check combined stats")
						.font(.caption)
						.foregroundStyle(.secondary)
						.lineLimit(2)
						.multilineTextAlignment(.leading)
				}
				
				Spacer(minLength: 4)
				
				Image(systemName: "chevron.right")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
			}
			.padding(14)
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
			.overlay {
				RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
					.strokeBorder(.tint, lineWidth: 1).opacity(Double(0.28))
			}
			.contentShape(RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
		}
		.buttonStyle(.tactileRow)
	}
	
	private func stackSizeBreakdownCard(_ report: GroupPerformanceReport) -> some View {
		VStack(alignment: .leading, spacing: 12) {
			Text("BY PARTY SIZE")
				.font(.caption.weight(.bold))
				.tracking(0.8)
				.foregroundStyle(.secondary)
			
			VStack(spacing: 10) {
				ForEach(report.stackSizes) { item in
					let accent: Color = item.stackSize == 1 ? .valorantBlue : Color.accentColor
					VStack(spacing: 5) {
						HStack {
							Text(item.label)
								.font(.subheadline.weight(.semibold))
							Text("\(item.stats.matches)G · \(item.stats.recordText)")
								.font(.caption.monospacedDigit())
								.foregroundStyle(.secondary)
							Spacer()
							Text(GroupFormatters.percentText(item.stats.winRate))
								.font(.subheadline.weight(.bold).monospacedDigit())
								.foregroundStyle(GroupFormatters.winRateColor(item.stats.winRate, decided: item.stats.decidedMatches))
						}
						
						ZStack(alignment: .leading) {
							Capsule()
								.fill(Color.secondary.opacity(Double(0.18)))
							if item.stats.decidedMatches > 0 {
								HorizontalFillCapsuleShape(fraction: item.stats.winRate, minWidth: 4)
									.fill(accent)
							}
						}
						.frame(height: 5)
						
						HStack(spacing: 12) {
							Text("K/D \(GroupFormatters.kdText(item.stats.kd))")
							Text("ACS \(Int(item.stats.avgACS.rounded()))")
							Text("HS \(Int(item.stats.hsPercent.rounded()))%")
							if item.stats.rankedMatches > 0 {
								Spacer()
								Text(GroupFormatters.rrText(item.stats.netRR))
									.foregroundStyle(item.stats.netRR >= 0 ? Color.valorantBlue : Color.valorantRed)
							}
						}
						.font(.caption2.monospacedDigit())
						.foregroundStyle(.secondary)
						.frame(maxWidth: .infinity, alignment: .leading)
					}
					.padding(10)
					.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
					.cardStroke(AppRadius.nested, colorScheme: colorScheme)
				}
			}
		}
		.padding(16)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	private var stackFilterBar: some View {
		ScrollView(.horizontal, showsIndicators: false) {
			HStack(spacing: 8) {
				ForEach(StackSizeFilter.allCases) { option in
					let selected = (stackFilter == option)
					Button {
						stackFilter = option
					} label: {
						Text(option.label)
							.font(.caption.weight(.semibold))
							.foregroundStyle(selected ? .white : .primary)
							.padding(.horizontal, 12)
							.padding(.vertical, 7)
							.background(
								selected ? Color.accentColor : Color.secondaryGroupedBackground,
								in: Capsule()
							)
					}
					.buttonStyle(.plain)
				}
			}
		}
	}
	
	private var loadingCard: some View {
		VStack(spacing: 12) {
			HStack(spacing: 10) {
				ForEach(0..<3, id: \.self) { _ in
					VStack(alignment: .leading, spacing: 4) {
						Text("WIN RATE")
							.font(.system(size: 10, weight: .bold))
							.foregroundStyle(.secondary)
						Text("54.2%")
							.font(.title3.weight(.heavy).monospacedDigit())
					}
					.frame(maxWidth: .infinity, alignment: .leading)
					.padding(12)
					.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
				}
			}
			
			ForEach(0..<4, id: \.self) { _ in
				HStack(spacing: 12) {
					RoundedRectangle(cornerRadius: 10, style: .continuous)
						.fill(Color.secondary.opacity(Double(0.16)))
						.frame(width: 44, height: 44)
					VStack(alignment: .leading, spacing: 4) {
						Text("Teammate Name#TAG")
							.font(.subheadline.weight(.bold))
						Text("12 matches · Duo")
							.font(.caption)
							.foregroundStyle(.secondary)
					}
					Spacer()
					VStack(alignment: .trailing, spacing: 3) {
						Text("58% WR")
							.font(.subheadline.weight(.bold).monospacedDigit())
						Text("+42 RR")
							.font(.caption2.weight(.semibold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
				}
				.padding(12)
				.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
			}
		}
		.redacted(reason: .placeholder)
		.accessibilityLabel("Loading group stats")
	}
	
	private var noAnalyzedMatchesCard: some View {
		VStack(spacing: 10) {
			Image(systemName: "person.3")
				.font(.system(size: 36, weight: .light))
				.foregroundStyle(.secondary)
			Text("No Analyzed Matches Yet")
				.font(.headline.weight(.bold))
			Text(uncachedMatchCount == 0
				 ? LocalizedStringKey("No matches match your current Act and mode filters.")
				 : LocalizedStringKey("Tap Load above to download match details and analyze repeated teammates."))
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.multilineTextAlignment(.center)
			
			if selectedActID != nil || queueScope != .allTeamModes {
				Button("Reset Filters") {
					selectedActID = nil
					queueScope = .allTeamModes
				}
				.font(.subheadline.weight(.semibold))
				.foregroundStyle(.tint)
				.padding(.top, 4)
			}
		}
		.frame(maxWidth: .infinity)
		.padding(24)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	private func emptySectionCard(icon: String, title: LocalizedStringKey, subtitle: LocalizedStringKey) -> some View {
		VStack(spacing: 8) {
			Image(systemName: icon)
				.font(.title2)
				.foregroundStyle(.secondary)
			Text(title)
				.font(.subheadline.weight(.semibold))
			Text(subtitle)
				.font(.caption)
				.foregroundStyle(.secondary)
				.multilineTextAlignment(.center)
		}
		.frame(maxWidth: .infinity)
		.padding(20)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
}

// MARK: - Non-Generic ViewModifier Boundaries (Prevents Debug Stack Overflow)

private struct GroupPerformanceNavModifier: ViewModifier {
	let userID: User.ID
	let isOwnAccount: Bool
	@Binding var selectedPlayer: PlayerSynergyReport?
	@Binding var selectedSquad: SquadPerformanceReport?
	@Binding var showingCustomGroupBuilder: Bool
	@Binding var sortOrder: GroupPerformanceSort
	let canLoadOlder: Bool
	let isLoadingOlder: Bool
	let onLoadOlder: () -> Void
	
	func body(content: Content) -> some View {
		content
			.navigationTitle("Squads")
			.navigationBarTitleDisplayMode(.inline)
			.navigationDestination(
				isPresented: Binding(
					get: { selectedPlayer != nil },
					set: { if !$0 { selectedPlayer = nil } }
				)
			) {
				if let player = selectedPlayer {
					PlayerSynergyDetailView(userID: userID, player: player, isOwnAccount: isOwnAccount)
				}
			}
			.navigationDestination(
				isPresented: Binding(
					get: { selectedSquad != nil },
					set: { if !$0 { selectedSquad = nil } }
				)
			) {
				if let squad = selectedSquad {
					SquadDetailView(userID: userID, squad: squad, isOwnAccount: isOwnAccount)
				}
			}
			.toolbar {
				ToolbarItemGroup(placement: .navigationBarTrailing) {
					Button {
						showingCustomGroupBuilder = true
					} label: {
						Image(systemName: "person.3.sequence.fill")
							.foregroundStyle(.tint)
					}
					.accessibilityLabel("Inspect Custom Group")
					
					Menu {
						Picker("Sort By", selection: $sortOrder) {
							ForEach(GroupPerformanceSort.allCases) { option in
								Label(option.title, systemImage: option.icon)
									.tag(option)
							}
						}
						
						if canLoadOlder {
							Divider()
							Button(action: onLoadOlder) {
								Label("Load Older Matches", systemImage: "clock.arrow.circlepath")
							}
							.disabled(isLoadingOlder)
						}
					} label: {
						Image(systemName: "arrow.up.arrow.down")
							.foregroundStyle(Color.primary)
					}
				}
			}
	}
}

private struct GroupPerformanceSheetModifier: ViewModifier {
	let userID: User.ID
	@Binding var isPresented: Bool
	let entries: [CachedGroupMatchSummary]
	let rrDeltaByMatchID: [Match.ID: Int]
	let friendHints: [User.ID: GroupFriendHint]
	let resolvedNames: [User.ID: ResolvedPlayerName]
	let isOwnAccount: Bool
	let selectableTeammates: [SquadMemberStat]
	let selectedActID: Season.ID?
	let queueScope: GroupPerformanceQueueScope
	let overallWinRate: Double
	
	func body(content: Content) -> some View {
		content
			.sheet(isPresented: $isPresented) {
				CustomGroupBuilderSheet(
					userID: userID,
					entries: entries,
					rrDeltaByMatchID: rrDeltaByMatchID,
					friendHints: friendHints,
					resolvedNames: resolvedNames,
					isOwnAccount: isOwnAccount,
					selectableTeammates: selectableTeammates,
					selectedActID: selectedActID,
					queueScope: queueScope,
					overallWinRate: overallWinRate
				)
			}
	}
}

private struct GroupPerformanceDataTasksModifier: ViewModifier {
	let userID: User.ID
	let listSyncKey: GroupMatchListSyncKey
	let computeKey: GroupComputeKey
	let prepareKey: GroupPrepareRowsKey
	let syncCheckKey: GroupSyncCheckKey
	let activeMatches: [CompetitiveUpdate]
	let cacheStore: GroupPerformanceCacheStore
	let onSyncMissingCheck: () -> Void
	let onRecomputeReport: () async -> Void
	let onPrepareRows: (GroupPrepareRowsKey) async -> Void
	let onDisappearCleanup: () -> Void
	
	func body(content: Content) -> some View {
		content
			.onAppear {
				onSyncMissingCheck()
			}
			.task(id: listSyncKey) {
				let ids = activeMatches.map(\.id)
				await cacheStore.syncMissingMatches(for: userID, matchIDs: ids)
				guard !Task.isCancelled else { return }
				onSyncMissingCheck()
			}
			.task(id: computeKey) {
				await onRecomputeReport()
			}
			.task(id: prepareKey) {
				await onPrepareRows(prepareKey)
			}
			.onChange(of: syncCheckKey) { _ in
				onSyncMissingCheck()
			}
			.onDisappear {
				onDisappearCleanup()
			}
	}
}

private struct GroupPerformanceFilterTasksModifier: ViewModifier {
	let searchText: String
	let filterKey: GroupFilterKey
	let unresolvedNetworkIDs: [User.ID]
	let onDebouncedSearch: (String) -> Void
	let onApplyFilters: () -> Void
	let onResolveNames: ([User.ID]) async -> Void
	
	func body(content: Content) -> some View {
		content
			.task(id: searchText) {
				let trimmed = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
				if trimmed.isEmpty {
					onDebouncedSearch("")
					return
				}
				try? await Task.sleep(nanoseconds: 100_000_000)
				guard !Task.isCancelled else { return }
				onDebouncedSearch(trimmed)
			}
			.task(id: unresolvedNetworkIDs) {
				await onResolveNames(unresolvedNetworkIDs)
			}
			.onChange(of: filterKey) { _ in
				onApplyFilters()
			}
	}
}
