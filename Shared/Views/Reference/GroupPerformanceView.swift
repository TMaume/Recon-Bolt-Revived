import ReconBoltWidgetCore
import SwiftUI
import Algorithms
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
	@State private var showAllFriends = false
	@State private var showAllRandoms = false
	@State private var showAllSquads = false
	
	@State private var report: GroupPerformanceReport?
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
	
	private struct ComputeKey: Equatable {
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
	
	private struct SyncCheckKey: Equatable {
		var matchCount: Int
		var latestMatchID: Match.ID?
		var revision: Int
		var isBackfilling: Bool
		var selectedActID: Season.ID?
		var queueScope: GroupPerformanceQueueScope
		var unavailableCount: Int
	}
	
	private struct MatchListSyncKey: Equatable {
		var count: Int
		var firstID: Match.ID?
		var lastID: Match.ID?
	}
	
	private var activeMatches: [CompetitiveUpdate] {
		let loaded = matchList?.matches ?? []
		return loaded.isEmpty ? initialMatches : loaded
	}
	
	private var unresolvedNetworkIDs: [User.ID] {
		guard let report else { return [] }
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
		return ids.sorted { $0.description < $1.description }
	}
	
	var body: some View {
		let computeKey = ComputeKey(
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
		let syncCheckKey = SyncCheckKey(
			matchCount: activeMatches.count,
			latestMatchID: activeMatches.first?.id,
			revision: cacheStore.revision,
			isBackfilling: cacheStore.isBackfilling,
			selectedActID: selectedActID,
			queueScope: queueScope,
			unavailableCount: unavailableSyncIDs.count
		)
		
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 16) {
				if !isOwnAccount {
					inspectedPlayerBanner
				}
				
				modePickerBar
				
				filterControlsRow
				
				if isSyncingMatches {
					syncMissingMatchesBanner
				}
				
				Group {
					if let report {
						if viewMode == .prep {
							TeamCompVetoView(
								userID: userID,
								entries: cacheStore.cachedEntriesSnapshot(for: userID),
								report: report,
								friendHints: isOwnAccount ? friendHintsSnapshot : [:],
								resolvedNames: resolvedNamesByID,
								selectedActID: selectedActID,
								queueScope: queueScope
							)
							.transition(.opacity)
						} else if report.analyzedMatches == 0 {
							noAnalyzedMatchesCard
								.transition(.opacity)
						} else if viewMode == .players {
							playersModeContent(report)
								.transition(.opacity)
						} else {
							groupsModeContent(report)
								.transition(.opacity)
						}
					} else {
						loadingCard
							.transition(.opacity)
					}
				}
				.skeletonCrossfade(value: report != nil)
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Squads")
		.navigationBarTitleDisplayMode(.inline)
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
					
					if matchList?.canLoadOlderMatches == true {
						Divider()
						Button {
							loadOlderHistory()
						} label: {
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
		.sheet(isPresented: $showingCustomGroupBuilder) {
			CustomGroupBuilderSheet(
				userID: userID,
				entries: cacheStore.cachedEntriesSnapshot(for: userID),
				rrDeltaByMatchID: buildRRDeltaMap(),
				friendHints: isOwnAccount ? friendHintsSnapshot : [:],
				resolvedNames: resolvedNamesByID,
				isOwnAccount: isOwnAccount,
				selectableTeammates: report?.allSelectableTeammates ?? [],
				selectedActID: selectedActID,
				queueScope: queueScope,
				overallWinRate: report?.overallStats.winRate ?? Double(0)
			)
		}
		.withLocalData($matchList, id: userID, shouldAutoUpdate: true)
		.background {
			if isOwnAccount {
				GroupFriendHintsObserver(friendHints: $friendHintsSnapshot)
			}
		}
		.onAppear {
			recomputeUncachedMatchIDs()
			if !uncachedMatchIDs.isEmpty && !isSyncingMatches && !cacheStore.isBackfilling {
				syncUncachedMatches()
			}
		}
		.task(id: MatchListSyncKey(
			count: activeMatches.count,
			firstID: activeMatches.first?.id,
			lastID: activeMatches.last?.id
		)) {
			let ids = activeMatches.map(\.id)
			await cacheStore.syncMissingMatches(for: userID, matchIDs: ids)
			guard !Task.isCancelled else { return }
			recomputeUncachedMatchIDs()
			if !uncachedMatchIDs.isEmpty && !isSyncingMatches && !cacheStore.isBackfilling {
				syncUncachedMatches()
			}
		}
		.task(id: computeKey) {
			await recomputeReport()
		}
		.task(id: unresolvedNetworkIDs) {
			await resolveMissingNamesViaAPI(unresolvedNetworkIDs)
		}
		.onChange(of: syncCheckKey) { _ in
			recomputeUncachedMatchIDs()
			if !uncachedMatchIDs.isEmpty && !isSyncingMatches && !cacheStore.isBackfilling {
				syncUncachedMatches()
			}
		}
		.onDisappear {
			syncTask?.cancel()
			syncTask = nil
		}
	}
	
	// MARK: - Top Controls
	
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
				.minimumScaleFactor(Double(0.75))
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
					let count = uncachedMatchIDs.count
					(count == 1 ? Text("Sync 1 uncached match") : Text("Sync \(count) uncached matches"))
						.font(.caption.weight(.semibold))
					Text("Download match details to discover more repeated players and stacks.")
						.font(.caption2)
						.foregroundStyle(.secondary)
						.fixedSize(horizontal: false, vertical: true)
				}
			}
			
			Spacer()
			
			Button {
				syncUncachedMatches()
			} label: {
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
	
	// MARK: - Players Mode
	
	@ViewBuilder
	private func playersModeContent(_ report: GroupPerformanceReport) -> some View {
		overviewHeroCard(report)
		
		searchBar
		
		let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
		let filteredFriends = filterPlayers(report.friends, query: query)
		let filteredRandoms = filterPlayers(report.randoms, query: query)
		
		friendsSection(filteredFriends, isSearching: !query.isEmpty)
		
		randomsSection(filteredRandoms, isSearching: !query.isEmpty)
		
		if filteredFriends.isEmpty && filteredRandoms.isEmpty && !query.isEmpty {
			Text("No players match \"\(query)\".")
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.frame(maxWidth: .infinity)
				.padding(20)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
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
				NavigationLink {
					PlayerSynergyDetailView(userID: userID, player: best, isOwnAccount: isOwnAccount)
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
	private func friendsSection(_ friends: [PlayerSynergyReport], isSearching: Bool) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			HStack {
				VStack(alignment: .leading, spacing: 2) {
					Text(isOwnAccount ? LocalizedStringKey("Friends — \(friends.count)") : LocalizedStringKey("Frequent Party — \(friends.count)"))
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.primary)
					Text(isOwnAccount
						? LocalizedStringKey("Riot friends & premade teammates played with 2+ times")
						: LocalizedStringKey("Premade teammates played with 2+ times"))
						.font(.caption2)
						.foregroundStyle(.secondary)
				}
				Spacer()
			}
			.padding(.horizontal, 4)
			
			if friends.isEmpty {
				if !isSearching {
					emptySectionCard(
						icon: "person.2",
						title: isOwnAccount ? LocalizedStringKey("No Repeated Friends Yet") : LocalizedStringKey("No Repeated Party Mates Yet"),
						subtitle: isOwnAccount
							? LocalizedStringKey("Play 2 or more matches with a friend or premade teammate in this filter to see synergy stats.")
							: LocalizedStringKey("No premade teammates with 2 or more matches appear in this filter.")
					)
				}
			} else {
				let limit = (showAllFriends || isSearching) ? friends.count : 15
				let visible = friends.prefix(limit)
				
				LazyVStack(spacing: 0) {
					ForEach(visible.indexed(), id: \.element.id) { index, player in
						NavigationLink {
							PlayerSynergyDetailView(userID: userID, player: player, isOwnAccount: isOwnAccount)
						} label: {
							PlayerSynergyRow(player: player, showEncounterSplit: false, isResolvingNames: isResolvingNames)
						}
						.buttonStyle(.tactileRow)
						
						if index < visible.endIndex - 1 || (!isSearching && friends.count > limit) {
							Divider().opacity(Double(0.22)).padding(.leading, 68)
						}
					}
					
					if !isSearching && friends.count > limit {
						Button {
							withAnimation(.easeInOut(duration: Double(0.2))) {
								showAllFriends = true
							}
						} label: {
							HStack {
								Text(isOwnAccount
									? LocalizedStringKey("Show All \(friends.count) Friends")
									: LocalizedStringKey("Show All \(friends.count) Party Mates"))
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
					}
				}
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
		}
	}
	
	@ViewBuilder
	private func randomsSection(_ randoms: [PlayerSynergyReport], isSearching: Bool) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			HStack {
				VStack(alignment: .leading, spacing: 2) {
					Text("Random Players — \(randoms.count)")
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.primary)
					Text("Non-premade players encountered more than once")
						.font(.caption2)
						.foregroundStyle(.secondary)
				}
				Spacer()
			}
			.padding(.horizontal, 4)
			
			if randoms.isEmpty {
				if !isSearching {
					emptySectionCard(
						icon: "person.wave.2",
						title: "No Repeated Random Players",
						subtitle: "Non-premade teammates or opponents you cross paths with more than once appear here."
					)
				}
			} else {
				let limit = (showAllRandoms || isSearching) ? randoms.count : 15
				let visible = randoms.prefix(limit)
				
				LazyVStack(spacing: 0) {
					ForEach(visible.indexed(), id: \.element.id) { index, player in
						NavigationLink {
							PlayerSynergyDetailView(userID: userID, player: player, isOwnAccount: isOwnAccount)
						} label: {
							PlayerSynergyRow(player: player, showEncounterSplit: true, isResolvingNames: isResolvingNames)
						}
						.buttonStyle(.tactileRow)
						
						if index < visible.endIndex - 1 || (!isSearching && randoms.count > limit) {
							Divider().opacity(Double(0.22)).padding(.leading, 68)
						}
					}
					
					if !isSearching && randoms.count > limit {
						Button {
							withAnimation(.easeInOut(duration: Double(0.2))) {
								showAllRandoms = true
							}
						} label: {
							HStack {
								Text("Show All \(randoms.count) Random Players")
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
					}
				}
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
		}
	}
	
	// MARK: - Groups Mode
	
	@ViewBuilder
	private func groupsModeContent(_ report: GroupPerformanceReport) -> some View {
		customGroupCalloutButton
		
		stackSizeBreakdownCard(report)
		
		searchBar
		
		stackFilterBar(report)
		
		let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
		let matchingSizeAndSearch = report.squads.filter { squad in
			guard stackFilter.matches(stackSize: squad.stackSize) else { return false }
			if !query.isEmpty {
				return squad.members.contains {
					$0.displayName.localizedCaseInsensitiveContains(query)
				} || squad.stackLabel.localizedCaseInsensitiveContains(query)
			}
			return true
		}
		let multiMatchAvailable = matchingSizeAndSearch.contains { $0.stats.matches >= 2 }
		let filteredSquads = (onlyMultiMatchSquads && multiMatchAvailable && query.isEmpty)
			? matchingSizeAndSearch.filter { $0.stats.matches >= 2 }
			: matchingSizeAndSearch
		
		VStack(alignment: .leading, spacing: 8) {
			HStack {
				Text("Squads — \(filteredSquads.count)")
					.font(.subheadline.weight(.semibold))
					.padding(.horizontal, 4)
				
				Spacer()
				
				if multiMatchAvailable && query.isEmpty {
					Button {
						withAnimation(.easeInOut(duration: Double(0.18))) {
							onlyMultiMatchSquads.toggle()
						}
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
			
			if filteredSquads.isEmpty {
				emptySectionCard(
					icon: "person.3",
					title: "No Matching Groups",
					subtitle: report.squads.isEmpty
						? LocalizedStringKey("Queue in a duo, trio, or full stack to track combined squad performance.")
						: LocalizedStringKey("No squads match your current stack filter.")
				)
			} else {
				let limit = (showAllSquads || !query.isEmpty) ? filteredSquads.count : 20
				let visible = filteredSquads.prefix(limit)
				
				LazyVStack(spacing: 0) {
					ForEach(visible.indexed(), id: \.element.id) { index, squad in
						NavigationLink {
							SquadDetailView(userID: userID, squad: squad, isOwnAccount: isOwnAccount)
						} label: {
							SquadRow(squad: squad, isResolvingNames: isResolvingNames)
						}
						.buttonStyle(.tactileRow)
						
						if index < visible.endIndex - 1 || (query.isEmpty && filteredSquads.count > limit) {
							Divider().opacity(Double(0.22)).padding(.leading, 14)
						}
					}
					
					if query.isEmpty && filteredSquads.count > limit {
						Button {
							withAnimation(.easeInOut(duration: Double(0.2))) {
								showAllSquads = true
							}
						} label: {
							HStack {
								Text("Show All \(filteredSquads.count) Squads")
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
					}
				}
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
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
	
	private func stackFilterBar(_ report: GroupPerformanceReport) -> some View {
		ScrollView(.horizontal, showsIndicators: false) {
			HStack(spacing: 8) {
				ForEach(StackSizeFilter.allCases) { option in
					let selected = (stackFilter == option)
					Button {
						withAnimation(.easeInOut(duration: Double(0.15))) {
							stackFilter = option
						}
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
	
	// MARK: - Empty / Loading Cards
	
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
			Text(uncachedMatchIDs.isEmpty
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
	
	// MARK: - Data & Helpers
	
	private func filterPlayers(_ players: [PlayerSynergyReport], query: String) -> [PlayerSynergyReport] {
		guard !query.isEmpty else { return players }
		return players.filter {
			$0.displayName.localizedCaseInsensitiveContains(query)
			|| ($0.friendNote?.localizedCaseInsensitiveContains(query) ?? false)
		}
	}
	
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
	
	private func recomputeReport() async {
		let entries = cacheStore.cachedEntriesSnapshot(for: userID)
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
