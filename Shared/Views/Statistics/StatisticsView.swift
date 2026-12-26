import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI
import UserDefault
import HandyOperators

@available(iOS 16.0, *)
struct StatisticsView: View {
	enum DateRangeFilter: String, CaseIterable, Identifiable {
		case allTime = "All Time"
		case last7Days = "Last 7 Days"
		case last30Days = "Last 30 Days"
		case last90Days = "Last 90 Days"
		var id: String { rawValue }
		
		var localizedName: String {
			switch self {
			case .allTime: return String(localized: "All Time")
			case .last7Days: return String(localized: "Last 7 Days")
			case .last30Days: return String(localized: "Last 30 Days")
			case .last90Days: return String(localized: "Last 90 Days")
			}
		}
		
		var cutoffDate: Date? {
			switch self {
			case .allTime: return nil
			case .last7Days: return Date().addingTimeInterval(-7 * 24 * 60 * 60)
			case .last30Days: return Date().addingTimeInterval(-30 * 24 * 60 * 60)
			case .last90Days: return Date().addingTimeInterval(-90 * 24 * 60 * 60)
			}
		}
	}
	
	var user: User
	var matchList: MatchList
	var mergedUserIDs: Set<User.ID>?
	
	@State var statistics: Statistics?
	@State var fetchedMatches: [MatchDetails] = []
	@LocalData var summary: CareerSummary?
	@State private var rankedPreview: RankedAnalysis?
	
	init(
		user: User,
		matchList: MatchList,
		statistics: Statistics? = nil,
		mergedUserIDs: Set<User.ID>? = nil,
		initialMatches: [MatchDetails]? = nil
	) {
		self.user = user
		self.matchList = matchList
		self.mergedUserIDs = mergedUserIDs
		let isMerged = (mergedUserIDs?.count ?? 1) > 1
		let preloaded = (!isMerged && statistics == nil)
			? StatisticsPreloadCache.shared.cachedEntry(for: user.id, matchCount: matchList.matches.count)
			: nil
		self._statistics = .init(initialValue: statistics ?? preloaded?.statistics)
		self._fetchedMatches = .init(initialValue: initialMatches ?? preloaded?.fetchedMatches ?? [])
		self._rankedPreview = .init(initialValue: preloaded?.rankedPreview)
		self._summary = .init(id: user.id)
	}

	private var activeUserIDs: Set<User.ID> {
		let ids = mergedUserIDs ?? [user.id]
		return ids.isEmpty ? [user.id] : ids
	}

	private var isMergedMode: Bool {
		activeUserIDs.count > 1
	}
	
	static let defaultExcludedQueues: Set<QueueID> = [
		.deathmatch,
		.gauntlet,
		.spikeRush,
		.custom,
		.escalation,
		.snowballFight,
		.skirmish2v2,
		.skirmishAscension1v1,
		.skirmishAscension2v2,
	]
	
	@UserDefault.State("StatisticsView.excludedQueues")
	var excludedQueues: Set<QueueID> = StatisticsView.defaultExcludedQueues
	
	@UserDefault.State("StatisticsView.excludedAgents")
	var excludedAgents: Set<Agent.ID> = []
	
	@State private var excludedMaps: Set<MapID> = []
	@State private var dateRange: DateRangeFilter = .allTime
	@State private var selectedSeasonID: Season.ID? = nil
	@State private var showingFilters = false
	@State private var showingMatchLoader = false
	@State private var fetchedMatchesGeneration = 0
	@State private var cachedFilteredMatches: [MatchDetails] = []
	@State private var cachedFilteredUpdates: [CompetitiveUpdate] = []
	
	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons
	@Environment(\.colorScheme) private var colorScheme
	
	private var hasActiveFilters: Bool {
		!excludedMaps.isEmpty
			|| dateRange != .allTime
			|| selectedSeasonID != nil
			|| !excludedAgents.isEmpty
			|| excludedQueues != Self.defaultExcludedQueues
	}
	
	private var filteredMatchIDs: Set<Match.ID> {
		Set(filteredMatches.map(\.id))
	}
	
	private var filteredMatches: [MatchDetails] {
		let cutoff = dateRange.cutoffDate
		let ids = activeUserIDs
		let excludeQuick = UserDefaults.standard.bool(forKey: AppSettings.InterfaceKeys.excludeQuickModesFromStats)
		return fetchedMatches.filter { match in
			let queue = match.matchInfo.queueID ?? .custom
			guard !excludedQueues.contains(queue) else { return false }
			if excludeQuick, AppSettings.quickModeQueues.contains(queue) { return false }
			guard !excludedMaps.contains(match.matchInfo.mapID) else { return false }
			if let cutoff, match.matchInfo.gameStart < cutoff { return false }
			if let selectedSeasonID, match.matchInfo.seasonID != selectedSeasonID { return false }
			guard let player = match.players.first(where: { ids.contains($0.id) }) else { return false }
			guard player.agentID.map(excludedAgents.contains(_:)) != true else { return false }
			return true
		}
	}
	
	private var filteredUpdatesForChart: [CompetitiveUpdate] {
		cachedFilteredUpdates
	}
	
	private struct UpdatesFilterKey: Equatable {
		let matchCount: Int
		let dateRange: DateRangeFilter
		let excludedMaps: Set<MapID>
	}
	
	private var updatesFilterKey: UpdatesFilterKey {
		UpdatesFilterKey(
			matchCount: matchList.matches.count,
			dateRange: dateRange,
			excludedMaps: excludedMaps
		)
	}
	
	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 16) {
				if let statistics {
					heroStatsStrip(for: statistics)
				}
				
				if !isMergedMode, filteredUpdatesForChart.contains(where: \.isRanked) {
					VStack(alignment: .leading, spacing: 8) {
						ReconSectionHeader("Rank Rating Changes", systemImage: "chart.xyaxis.line")
						
						RankRatingChart(matches: filteredUpdatesForChart)
							.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
					}
				}
				
				if !isMergedMode, let rankedPreview {
					NavigationLink {
						RankedAnalysisView(
							user: user,
							matchList: matchList,
							summary: summary,
							initialDetails: fetchedMatches
						)
					} label: {
						RankedAnalysisPreviewCard(analysis: rankedPreview)
					}
					.buttonStyle(.reconCardPress)
				}
				
				if let statistics {
					overviewCard(for: statistics)
					
					breakdownCard(
						title: "Win Rate",
						systemImage: "medal",
						headlineMetric: String(format: "%.1f%% WR", statistics.overview.winRate),
						showBaseline: true
					) {
						WinRateView(statistics: statistics)
					} preview: {
						WinRateView.overview(statistics: statistics)
					}
					
					breakdownCard(
						title: "K/D Ratio",
						systemImage: "plus.square.fill",
						headlineMetric: String(format: "%.2f K/D", statistics.overview.kdRatio)
					) {
						KDRatioView(statistics: statistics)
					} preview: {
						KDRatioView.overview(statistics: statistics)
					}
					
					breakdownCard(
						title: "Hit Distribution",
						systemImage: "scope",
						headlineMetric: String(format: "%.1f%% HS", statistics.overview.hsPercent)
					) {
						HitDistributionView(statistics: statistics)
					} preview: {
						HitDistributionView.overview(statistics: statistics, showAverageAnnotation: false)
					}
					
					breakdownCard(
						title: "Economy",
						systemImage: "creditcard.fill",
						headlineMetric: "\(Int(statistics.economy.avgLoadoutValue.rounded())) cr",
						hideXAxis: false
					) {
						EconomyView(statistics: statistics)
					} preview: {
						EconomyView.overview(statistics: statistics)
					}
					
					let playtimeText = Duration.seconds(statistics.overview.totalPlaytime)
						.formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
					breakdownCard(
						title: "Playtime Breakdown",
						systemImage: "clock",
						headlineMetric: playtimeText,
						showBaseline: true
					) {
						PlaytimeView(statistics: statistics)
					} preview: {
						PlaytimeView.overview(statistics: statistics)
					}

					NavigationLink {
						StatsHeatmapsView(
							matches: cachedFilteredMatches.isEmpty ? filteredMatches : cachedFilteredMatches,
							targetUserIDs: activeUserIDs
						)
					} label: {
						HStack(spacing: 12) {
							Image(systemName: "map.fill")
								.font(.title3.weight(.semibold))
								.foregroundStyle(.tint)
								.frame(width: 36, height: 36)
								.background { RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.tint).opacity(Double(0.14)) }

							VStack(alignment: .leading, spacing: 2) {
								Text("Heat Maps")
									.font(.headline)
									.foregroundStyle(.primary)
								Text("Kill hotspots & death zones across played maps")
									.font(.caption)
									.foregroundStyle(.secondary)
							}

							Spacer()

							Image(systemName: "chevron.right")
								.font(.caption.weight(.bold))
								.foregroundStyle(.tertiary)
						}
						.padding(14)
						.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
					}
					.buttonStyle(.reconCardPress)
				} else if fetchedMatches.isEmpty {
					emptyDataCard(
						title: "Download Matches for Statistics",
						subtitle: "Load your match history to analyze Win Rate, K/D Ratio, Economy, Playtime, and Rank Rating."
					)
				} else {
					emptyDataCard(
						title: "No Matches Match Filters",
						subtitle: "Adjust your queue, map, agent, season, or date filters to include more matches."
					)
				}
				
				statusFooter
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle(isMergedMode ? String(localized: "Merged Stats") : String(localized: "Statistics"))
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItemGroup(placement: .navigationBarTrailing) {
				Button {
					showingFilters = true
				} label: {
					Image(systemName: hasActiveFilters ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
						.foregroundStyle(.tint)
				}
				
				Button {
					showingMatchLoader = true
				} label: {
					Image(systemName: "arrow.down.circle")
						.foregroundStyle(.tint)
				}
			}
		}
		.sheet(isPresented: $showingFilters) {
			NavigationStack {
				StatisticsFilterSheet(
					availableSeasons: availableSeasons,
					excludedQueues: $excludedQueues,
					excludedMaps: $excludedMaps,
					excludedAgents: $excludedAgents,
					dateRange: $dateRange,
					selectedSeasonID: $selectedSeasonID
				)
			}
		}
		.sheet(isPresented: $showingMatchLoader) {
			NavigationStack {
				LoadingSection(matchList: matchList, fetchedMatches: $fetchedMatches)
					.navigationTitle("Load Matches")
					.navigationBarTitleDisplayMode(.inline)
					.toolbar {
						ToolbarItem(placement: .confirmationAction) {
							Button("Done") { showingMatchLoader = false }
						}
					}
			}
		}
		.task(id: matchList.matches.count) {
			let loaded = await LocalDataProvider.shared.matchDetailsManager.loadFromDiskOnly(for: matchList.matches.map(\.id))
			if !loaded.isEmpty {
				fetchedMatches = loaded
				fetchedMatchesGeneration &+= 1
			}
		}
		.task(id: updatesFilterKey) {
			let updates = matchList.matches
			let cutoff = dateRange.cutoffDate
			let excluded = excludedMaps
			let filtered = await Task.detached(priority: .userInitiated) {
				updates.filter { upd in
					if let cutoff, upd.startTime < cutoff { return false }
					if let mapID = upd.mapID, excluded.contains(mapID) { return false }
					return true
				}
			}.value
			guard !Task.isCancelled else { return }
			cachedFilteredUpdates = filtered
		}
		.onChange(of: fetchedMatches.count) { _ in
			fetchedMatchesGeneration &+= 1
		}
		.withLocalData($summary, id: user.id)
		.task(id: rankedPreviewKey) {
			guard !isMergedMode else {
				rankedPreview = nil
				return
			}
			let rankedUpdates = matchList.matches.filter { $0.isRanked && !$0.isDodge }
			guard !rankedUpdates.isEmpty else {
				rankedPreview = nil
				return
			}
			let top5IDs = Array(rankedUpdates.prefix(5).map(\.id))
			let cachedTop5 = await LocalDataProvider.shared.matchDetailsManager.loadFromDiskOnly(for: top5IDs)
			let fetchedSnapshot = fetchedMatches
			let userID = user.id
			let updates = matchList.matches
			let summarySnapshot = summary
			let seasonsSnapshot = seasons
			let previewWorker = Task.detached(priority: .userInitiated) {
				var detailsMap = Dictionary(fetchedSnapshot.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
				for match in cachedTop5 {
					detailsMap[match.id] = match
				}
				return RankedAnalysis(
					userID: userID,
					updates: updates,
					detailsByID: detailsMap,
					summary: summarySnapshot,
					seasons: seasonsSnapshot,
					window: .last5
				)
			}
			let preview = await withTaskCancellationHandler {
				await previewWorker.value
			} onCancel: {
				previewWorker.cancel()
			}
			guard !Task.isCancelled else { return }
			rankedPreview = preview
			if !isMergedMode && !hasActiveFilters, let statistics {
				StatisticsPreloadCache.shared.store(
					userID: user.id,
					matchCount: matchList.matches.count,
					fetchedMatches: fetchedMatches,
					statistics: statistics,
					rankedPreview: preview
				)
			}
		}
		.task(id: dataSourceHash) {
			if statistics != nil {
				try? await Task.sleep(for: .milliseconds(80))
				guard !Task.isCancelled else { return }
			}
			let allMatches = fetchedMatches
			if allMatches.isEmpty {
				cachedFilteredMatches = []
				statistics = nil
				return
			}
			let updates = matchList.matches
			let primaryID = user.id
			let ids = activeUserIDs
			let excludedQueuesSnapshot = excludedQueues
			let excludedMapsSnapshot = excludedMaps
			let excludedAgentsSnapshot = excludedAgents
			let cutoff = dateRange.cutoffDate
			let seasonFilter = selectedSeasonID
			let statsWorker = Task.detached(priority: .userInitiated) { () -> (matches: [MatchDetails], statistics: Statistics?) in
				let matches = allMatches.filter { match in
					guard !excludedQueuesSnapshot.contains(match.matchInfo.queueID ?? .custom) else { return false }
					guard !excludedMapsSnapshot.contains(match.matchInfo.mapID) else { return false }
					if let cutoff, match.matchInfo.gameStart < cutoff { return false }
					if let seasonFilter, match.matchInfo.seasonID != seasonFilter { return false }
					guard let player = match.players.first(where: { ids.contains($0.id) }) else { return false }
					guard player.agentID.map(excludedAgentsSnapshot.contains(_:)) != true else { return false }
					return true
				}
				guard !matches.isEmpty, !Task.isCancelled else { return (matches, nil) }
				return (
					matches,
					Statistics(userIDs: ids, primaryUserID: primaryID, matches: matches, competitiveUpdates: updates)
				)
			}
			let result = await withTaskCancellationHandler {
				await statsWorker.value
			} onCancel: {
				statsWorker.cancel()
			}
			guard !Task.isCancelled else { return }
			cachedFilteredMatches = result.matches
			statistics = result.statistics
			if !isMergedMode && !hasActiveFilters {
				StatisticsPreloadCache.shared.store(
					userID: user.id,
					matchCount: matchList.matches.count,
					fetchedMatches: fetchedMatches,
					statistics: result.statistics,
					rankedPreview: rankedPreview
				)
			}
		}
	}
	
	private var availableSeasons: [Season.ID] {
		let ids = Set(fetchedMatches.map(\.matchInfo.seasonID))
		return ids.sorted { lhs, rhs in
			let lDate = seasons?.act(lhs)?.timeSpan.start ?? Date.distantPast
			let rDate = seasons?.act(rhs)?.timeSpan.start ?? Date.distantPast
			return lDate > rDate
		}
	}
	
	private var rankedPreviewKey: Int {
		(Hasher() <- {
			$0.combine(matchList.matches.prefix(10).map(\.id))
			$0.combine(fetchedMatches.count)
			$0.combine(summary?.competitiveInfo?.bySeason?.count ?? 0)
			$0.combine(seasons?.currentAct()?.id)
		}).finalize()
	}
	
	var dataSourceHash: Int {
		(Hasher() <- {
			$0.combine(fetchedMatchesGeneration)
			$0.combine(excludedQueues)
			$0.combine(excludedMaps)
			$0.combine(excludedAgents)
			$0.combine(dateRange)
			$0.combine(selectedSeasonID)
		}).finalize()
	}
	
	// MARK: - Cards
	
	private func heroStatsStrip(for statistics: Statistics) -> some View {
		let ov = statistics.overview
		let wrColor: Color = ov.wins + ov.losses > 0
			? (ov.winRate >= Double(50) ? .valorantPositive : .valorantRed)
			: .accentColor
		let kdColor: Color = ov.totalKills + ov.totalDeaths > 0
			? (ov.kdRatio >= Double(1.0) ? .valorantPositive : .valorantRed)
			: .accentColor
		
		return HStack(spacing: 10) {
			ReconMetricTile(
				icon: "medal.fill",
				title: "Win Rate",
				value: String(format: "%.1f%%", ov.winRate),
				iconColor: wrColor,
				valueColor: wrColor,
				subtitle: String(localized: "\(ov.wins)W · \(ov.losses)L"),
				ambientTint: wrColor
			)
			
			ReconMetricTile(
				icon: "flame.fill",
				title: "K/D",
				value: String(format: "%.2f", ov.kdRatio),
				iconColor: kdColor,
				valueColor: kdColor,
				subtitle: "\(ov.totalKills)/\(ov.totalDeaths)",
				ambientTint: kdColor
			)
			
			ReconMetricTile(
				icon: "bolt.fill",
				title: "Avg ACS",
				value: "\(Int(ov.averageACS.rounded()))",
				iconColor: .valorantBlue,
				subtitle: String(localized: "\(String(format: "%.1f", ov.hsPercent))% HS"),
				ambientTint: .valorantBlue
			)
		}
	}
	
	private func overviewCard(for statistics: Statistics) -> some View {
		let ov = statistics.overview
		return NavigationLink {
			StatisticsOverviewView(statistics: statistics)
		} label: {
			VStack(alignment: .leading, spacing: 12) {
				HStack(spacing: 8) {
					Image(systemName: "chart.bar.fill")
						.font(.system(size: 13, weight: .bold))
						.foregroundStyle(.tint)
						.frame(width: 28, height: 28)
						.background { RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous).fill(.tint).opacity(Double(0.14)) }
					
					Text("Overview")
						.font(.headline.weight(.bold))
						.foregroundStyle(.primary)
					Spacer()
					Image(systemName: "chevron.right")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.secondary)
				}
				
				LazyVGrid(
					columns: [
						GridItem(.flexible(), spacing: 10),
						GridItem(.flexible(), spacing: 10),
					],
					spacing: 10
				) {
					previewTile(
						icon: "medal",
						title: "Win Rate",
						value: String(format: "%.1f%%", ov.winRate),
						trendUp: ov.wins + ov.losses > 0 ? (ov.winRate >= Double(50)) : nil
					)
					previewTile(
						icon: "plus.square.fill",
						title: "K/D",
						value: String(format: "%.2f", ov.kdRatio),
						trendUp: ov.totalKills + ov.totalDeaths > 0 ? (ov.kdRatio >= Double(1.0)) : nil
					)
					previewTile(
						icon: "scope",
						title: "HS %",
						value: String(format: "%.1f%%", ov.hsPercent),
						trendUp: nil
					)
					previewTile(
						icon: "chart.line.uptrend.xyaxis",
						title: "Avg RR",
						value: ov.avgRRChange.map { String(format: "%+.1f", $0) } ?? "—",
						trendUp: ov.avgRRChange.map { $0 >= 0 }
					)
				}
			}
			.padding(14)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		}
		.buttonStyle(.reconCardPress)
	}
	
	private func previewTile(icon: String, title: LocalizedStringKey, value: String, trendUp: Bool?) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			HStack(spacing: 5) {
				Image(systemName: icon)
					.font(.caption2.weight(.semibold))
					.foregroundStyle(.secondary)
				Text(title)
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
			}
			
			HStack(alignment: .firstTextBaseline) {
				Text(value)
					.font(.system(size: 21, weight: .bold, design: .rounded))
					.monospacedDigit()
					.foregroundStyle(.primary)
				Spacer()
				if let trendUp {
					let trendColor: Color = trendUp ? .valorantPositive : .valorantRed
					Image(systemName: trendUp ? "arrow.up" : "arrow.down")
						.font(.caption2.weight(.bold))
						.foregroundStyle(trendColor)
						.padding(.horizontal, 6)
						.padding(.vertical, 3)
						.background(trendColor.opacity(Double(0.14)), in: Capsule())
				}
			}
		}
		.padding(12)
		.frame(maxWidth: .infinity, alignment: .leading)
		.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
		.cardStroke(AppRadius.compactCard, colorScheme: colorScheme)
	}
	
	private func breakdownCard<Destination: View, Preview: View>(
		title: LocalizedStringKey,
		systemImage: String,
		headlineMetric: String? = nil,
		showBaseline: Bool = false,
		hideXAxis: Bool = true,
		@ViewBuilder destination: @escaping () -> Destination,
		@ViewBuilder preview: @escaping () -> Preview
	) -> some View {
		NavigationLink {
			destination()
		} label: {
			VStack(alignment: .leading, spacing: 12) {
				HStack(spacing: 8) {
					Image(systemName: systemImage)
						.font(.system(size: 13, weight: .bold))
						.foregroundStyle(.tint)
						.frame(width: 28, height: 28)
						.background { RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous).fill(.tint).opacity(Double(0.14)) }
					
					Text(title)
						.font(.headline.weight(.bold))
						.foregroundStyle(.primary)
					Spacer()
					if let headlineMetric {
						Text(headlineMetric)
							.font(.system(.subheadline, design: .rounded).weight(.bold))
							.monospacedDigit()
							.foregroundStyle(.secondary)
					}
					Image(systemName: "chevron.right")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.secondary)
				}
				
				Group {
					if hideXAxis {
						preview()
							.chartXAxis(.hidden)
					} else {
						preview()
					}
				}
				.frame(height: 110)
				.chartLegend(.hidden)
				.chartYAxis(.hidden)
				.overlay(alignment: .bottom) {
					if showBaseline {
						Color.primary.opacity(Double(0.1)).frame(height: 1)
					}
				}
			}
			.padding(14)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		}
		.buttonStyle(.reconCardPress)
	}
	
	private func emptyDataCard(title: LocalizedStringKey, subtitle: LocalizedStringKey) -> some View {
		VStack(spacing: 12) {
			Image(systemName: "chart.bar.xaxis")
				.font(.system(size: 38, weight: .light))
				.foregroundStyle(.tint)
			Text(title)
				.font(.headline.weight(.bold))
			Text(subtitle)
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.multilineTextAlignment(.center)
			Button {
				showingMatchLoader = true
			} label: {
				Text("Load Matches")
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.white)
					.padding(.horizontal, 18)
					.padding(.vertical, 10)
					.background(.tint, in: Capsule())
			}
			.buttonStyle(.reconCardPress)
		}
		.frame(maxWidth: .infinity)
		.padding(24)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: .accentColor)
	}
	
	@ViewBuilder
	private var statusFooter: some View {
		HStack {
			if let statistics {
				let allowed = statistics.matches.count
				let excluded = fetchedMatches.count - allowed
				if excluded > 0 {
					if allowed == 1 {
						Text("Analyzing 1 match (\(excluded) filtered)")
					} else {
						Text("Analyzing \(allowed) matches (\(excluded) filtered)")
					}
				} else {
					if allowed == 1 {
						Text("Analyzing 1 match")
					} else {
						Text("Analyzing \(allowed) matches")
					}
				}
			} else {
				Text("\(fetchedMatches.count) of \(matchList.matches.count) cached matches")
			}
			Spacer()
			Button("Manage Matches") {
				showingMatchLoader = true
			}
			.foregroundStyle(.tint)
		}
		.font(.caption.monospacedDigit())
		.foregroundStyle(.secondary)
		.padding(.horizontal, 4)
	}
	
	// MARK: - Filter Sheet
	
	private struct StatisticsFilterSheet: View {
		var availableSeasons: [Season.ID]
		@Binding var excludedQueues: Set<QueueID>
		@Binding var excludedMaps: Set<MapID>
		@Binding var excludedAgents: Set<Agent.ID>
		@Binding var dateRange: DateRangeFilter
		@Binding var selectedSeasonID: Season.ID?
		
		@Environment(\.dismiss) private var dismiss
		@Environment(\.assets) private var assets
		@Environment(\.seasons) private var seasons
		@Environment(\.colorScheme) private var colorScheme
		
		var body: some View {
			ScrollView {
				VStack(alignment: .leading, spacing: 18) {
					VStack(alignment: .leading, spacing: 8) {
						ReconSectionHeader("Date Range", systemImage: "calendar")
						
						ReconSegmentedBar(
							options: DateRangeFilter.allCases,
							selection: $dateRange,
							isScrollable: true,
							label: \.localizedName
						)
					}
					
					if !availableSeasons.isEmpty {
						VStack(alignment: .leading, spacing: 8) {
							ReconSectionHeader("Act / Season", systemImage: "flag.fill")
							
							SettingsCard {
								Menu {
									Button {
										selectedSeasonID = nil
									} label: {
										HStack {
											Text("All Acts")
											if selectedSeasonID == nil {
												Image(systemName: "checkmark")
											}
										}
									}
									
									ForEach(availableSeasons, id: \.self) { seasonID in
										let act = seasons?.act(seasonID)
										Button {
											selectedSeasonID = seasonID
										} label: {
											HStack {
												Text(act?.nameWithEpisode ?? act?.name ?? String(localized: "Unknown Act"))
												if selectedSeasonID == seasonID {
													Image(systemName: "checkmark")
												}
											}
										}
									}
								} label: {
									HStack(spacing: 12) {
										Image(systemName: "calendar.badge.clock")
											.font(.system(size: 15, weight: .semibold))
											.foregroundStyle(.tint)
											.frame(width: 28, height: 28)
											.background { RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous).fill(.tint).opacity(Double(0.14)) }
										
										Text("Season")
											.font(.body.weight(.medium))
											.foregroundStyle(.primary)
										
										Spacer(minLength: 8)
										
										let selectedAct = selectedSeasonID.flatMap { seasons?.act($0) }
										Text(selectedSeasonID == nil ? String(localized: "All Acts") : (selectedAct?.nameWithEpisode ?? selectedAct?.name ?? String(localized: "Unknown Act")))
											.font(.subheadline)
											.foregroundStyle(.secondary)
											.lineLimit(1)
										
										Image(systemName: "chevron.up.chevron.down")
											.font(.caption2.weight(.semibold))
											.foregroundStyle(.tertiary)
									}
									.padding(.horizontal, 14)
									.padding(.vertical, 12)
									.contentShape(Rectangle())
								}
								.buttonStyle(.reconCardPress)
							}
						}
					}
					
					VStack(alignment: .leading, spacing: 8) {
						ReconSectionHeader("Filters", systemImage: "line.3.horizontal.decrease.circle.fill")
						
						SettingsCard {
							FilterPicker(
								title: String(localized: "Queues", comment: "Statistics filter: button"),
								systemImage: "list.bullet",
								allAllowedLabel: String(localized: "Any Queue", comment: "Statistics filter: shown when every queue is allowed"),
								allowedLabel: { String(localized: "\($0) queues selected", comment: "Statistics Filter: shown when not every queue is allowed") },
								allowAllButton: String(localized: "Allow All Queues", defaultValue: "Allow All", comment: "Statistics Filter: button to allow all queues"),
								allowNoneButton: String(localized: "Exclude All Queues", defaultValue: "Exclude All", comment: "Statistics Filter: button to exclude all queues"),
								excluded: $excludedQueues
							)
							
							SettingsRowDivider(leadingInset: 54)
							
							FilterPicker(
								title: String(localized: "Maps", comment: "Statistics filter: button"),
								systemImage: "map",
								allAllowedLabel: String(localized: "Any Map"),
								allowedLabel: { String(localized: "\($0) maps selected") },
								allowAllButton: String(localized: "Allow All"),
								allowNoneButton: String(localized: "Exclude All"),
								excluded: $excludedMaps
							)
							
							SettingsRowDivider(leadingInset: 54)
							
							FilterPicker(
								title: String(localized: "Agents", comment: "Statistics filter: button"),
								systemImage: "person.2.fill",
								allAllowedLabel: String(localized: "Any Agent", comment: "Statistics filter: shown when every agent is allowed"),
								allowedLabel: { String(localized: "\($0) agents selected", comment: "Statistics Filter: shown when not every agent is allowed") },
								allowAllButton: String(localized: "Allow All Agents", defaultValue: "Allow All", comment: "Statistics Filter: button to allow all agents"),
								allowNoneButton: String(localized: "Exclude All Agents", defaultValue: "Exclude All", comment: "Statistics Filter: button to exclude all agents"),
								excluded: $excludedAgents
							)
						}
					}
					
					SettingsCard {
						Button(role: .destructive) {
							withAnimation {
								excludedQueues = StatisticsView.defaultExcludedQueues
								excludedMaps = []
								excludedAgents = []
								dateRange = .allTime
								selectedSeasonID = nil
							}
						} label: {
							HStack {
								SettingsIconLabel(
									icon: "arrow.counterclockwise",
									title: "Reset All Filters",
									isDestructiveStyle: true
								)
								Spacer()
							}
							.padding(.horizontal, 14)
							.padding(.vertical, 12)
							.contentShape(Rectangle())
						}
						.buttonStyle(.reconCardPress)
					}
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle("Filter Statistics")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .confirmationAction) {
					Button("Done") { dismiss() }
				}
			}
		}
	}
	
	private struct FilterPicker<ID: FilterableID>: View {
		var title: String
		var systemImage: String
		var allAllowedLabel: String
		var allowedLabel: (Int) -> String
		var allowAllButton: String
		var allowNoneButton: String
		
		@Binding var excluded: Set<ID>
		
		@Environment(\.assets) private var assets
		@Environment(\.colorScheme) private var colorScheme
		
		var body: some View {
			let all = ID.knownIDs(assets: assets)
			let allowed = Set(all).subtracting(excluded)
			NavigationLink {
				ScrollView {
					VStack(alignment: .leading, spacing: 14) {
						HStack(spacing: 10) {
							Button {
								excluded = []
							} label: {
								Text(allowAllButton)
									.font(.subheadline.weight(.semibold))
									.foregroundStyle(excluded.isEmpty ? .secondary : Color.accentColor)
									.frame(maxWidth: .infinity)
									.padding(.vertical, 10)
									.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
							}
							.buttonStyle(.reconCardPress)
							.disabled(excluded.isEmpty)
							
							Button {
								excluded = Set(all)
							} label: {
								Text(allowNoneButton)
									.font(.subheadline.weight(.semibold))
									.foregroundStyle(allowed.isEmpty ? .secondary : Color.valorantRed)
									.frame(maxWidth: .infinity)
									.padding(.vertical, 10)
									.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
							}
							.buttonStyle(.reconCardPress)
							.disabled(allowed.isEmpty)
						}
						
						let totalAll = all.count
						ForEach(Array(all.enumerated()), id: \.element) { index, id in
							listRow(for: id)
								.reconGroupedRow(
									position: .forIndex(index, count: totalAll),
									radius: AppRadius.largeCard,
									colorScheme: colorScheme,
									dividerLeadingInset: 60
								)
						}
					}
					.padding(16)
				}
				.background(Color.groupedBackground.ignoresSafeArea())
				.navigationTitle(title)
				.navigationBarTitleDisplayMode(.inline)
			} label: {
				HStack(spacing: 12) {
					Image(systemName: systemImage)
						.font(.system(size: 14, weight: .semibold))
						.foregroundStyle(.tint)
						.frame(width: 28, height: 28)
						.background { RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous).fill(.tint).opacity(Double(0.14)) }
					
					Text(title)
						.font(.body.weight(.medium))
						.foregroundStyle(.primary)
					
					Spacer(minLength: 8)
					
					Group {
						if excluded.isEmpty {
							Text(allAllowedLabel)
						} else if let allowed = allowed.onlyElement() {
							allowed.label
						} else {
							Text(allowedLabel(allowed.count))
						}
					}
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.lineLimit(1)
					
					Image(systemName: "chevron.right")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.tertiary)
				}
				.padding(.horizontal, 14)
				.padding(.vertical, 12)
				.contentShape(Rectangle())
			}
			.buttonStyle(.reconCardPress)
		}
		
		func listRow(for id: ID) -> some View {
			Button {
				excluded.formSymmetricDifference([id])
			} label: {
				HStack(spacing: 12) {
					let isAllowed = !excluded.contains(id)
					
					id.icon
						.saturation(isAllowed ? 1 : 0)
						.frame(width: 36, height: 36)
						.clipShape(RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
					
					id.label
						.font(.body.weight(.medium))
						.foregroundStyle(.primary)
						.opacity(isAllowed ? 1 : Double(0.48))
					
					Spacer()
					
					Image(systemName: isAllowed ? "checkmark.circle.fill" : "circle")
						.font(.body.weight(.semibold))
						.foregroundStyle(isAllowed ? Color.accentColor : Color.secondary.opacity(Double(0.5)))
				}
				.padding(.horizontal, 14)
				.padding(.vertical, 10)
				.contentShape(Rectangle())
			}
			.buttonStyle(.reconCardPress)
		}
	}
}

extension QueueID: @retroactive DefaultsValueConvertible {}

extension Agent.ID: FilterableID {
	static func knownIDs(assets: AssetCollection?) -> [Self] {
		assets?.agents
			.sorted {
				let lhsName = $0.key == .abilityDraftAgent ? String(localized: "Gauntlet Robot") : $0.value.displayName
				let rhsName = $1.key == .abilityDraftAgent ? String(localized: "Gauntlet Robot") : $1.value.displayName
				return lhsName < rhsName
			}
			.map(\.key) ?? []
	}
	
	var icon: some View {
		AgentImage.icon(self, teamID: nil)
	}
	
	var label: some View {
		AgentLabel(agent: self)
	}
}

#if DEBUG
@available(iOS 16.0, *)
struct StatisticsView_Previews: PreviewProvider {
	static var previews: some View {
		StatisticsView(
			user: PreviewData.user, matchList: PreviewData.matchList,
			statistics: PreviewData.statistics
		)
		.withToolbar()
	}
}
#endif
