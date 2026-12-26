import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI
import Charts
import Collections
import CGeometry

private typealias WinRate = Statistics.WinRate
private typealias Tally = WinRate.Tally
private typealias Side = WinRate.Side

@available(iOS 16.0, *)
struct WinRateView: View {
	private enum Tab: String, CaseIterable, Identifiable {
		case overTime = "Over Time"
		case map = "Map"
		case side = "Side"
		case loadoutDelta = "Loadout Delta"
		case agent = "Agent"
		case teammate = "Teammate"
		var id: String { rawValue }
		
		var localizedName: String {
			switch self {
			case .overTime: return String(localized: "Over Time")
			case .map: return String(localized: "Map")
			case .side: return String(localized: "Side")
			case .loadoutDelta: return String(localized: "Loadout Delta")
			case .agent: return String(localized: "Agent")
			case .teammate: return String(localized: "Teammate")
			}
		}
	}
	
	private enum StartingSideOption: String, CaseIterable, Identifiable {
		case total
		case attacking
		case defending
		
		var id: String { rawValue }
		
		var side: Side? {
			switch self {
			case .total: return nil
			case .attacking: return .attacking
			case .defending: return .defending
			}
		}
		
		init(side: Side?) {
			switch side {
			case nil: self = .total
			case .attacking: self = .attacking
			case .defending: self = .defending
			}
		}
		
		var localizedName: String {
			switch self {
			case .total: return String(localized: "Total", comment: "Win Rate Stats: side name")
			case .attacking: return String(localized: "Attacking", comment: "Win Rate Stats: side name")
			case .defending: return String(localized: "Defending", comment: "Win Rate Stats: side name")
			}
		}
	}
	
	fileprivate enum AgentSort: String, CaseIterable, Identifiable {
		case matches = "Matches"
		case winRate = "Win Rate"
		var id: String { rawValue }
		
		var localizedTitle: LocalizedStringKey {
			switch self {
			case .matches: return "Matches"
			case .winRate: return "Win Rate"
			}
		}
	}
	
	private struct CacheKey: Equatable {
		let matchCount: Int
		let timeGrouping: DateBinSize
		let startingSide: Side?
		let agentSort: AgentSort
		let assetsVersion: AssetVersion?
	}
	
	var statistics: Statistics
	var winRate: Statistics.WinRate { statistics.winRate }
	
	@AppStorage("WinRateView.shouldNormalize")
	var shouldNormalize = false
	@State private var activeTab: Tab = .overTime
	@State private var agentSort: AgentSort = .matches
	@State var timeGrouping = DateBinSize.day
	@State private var startingSideFilter: Side?
	@State private var cached = CachedWinRateData()
	
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@ScaledMetric(relativeTo: .callout)
	private var mapRowHeight = 35
	
	var stacking: MarkStackingMethod {
		shouldNormalize ? .normalized : .standard
	}
	
	private var availableTabs: [Tab] {
		var tabs: [Tab] = [.overTime, .map, .side, .loadoutDelta]
		if !winRate.byAgent.isEmpty {
			tabs.append(.agent)
		}
		if !winRate.byPremade.isEmpty {
			tabs.append(.teammate)
		}
		return tabs
	}
	
	private var cacheKey: CacheKey {
		CacheKey(
			matchCount: statistics.matches.count,
			timeGrouping: timeGrouping,
			startingSide: startingSideFilter,
			agentSort: agentSort,
			assetsVersion: assets?.version
		)
	}
	
	var body: some View {
		VStack(spacing: 0) {
			ReconSegmentedBar(
				options: availableTabs,
				selection: $activeTab,
				isScrollable: true,
				label: { $0.localizedName }
			)
			.padding(.horizontal, 16)
			.padding(.top, 8)
			.padding(.bottom, 8)
			
			Divider()
				.opacity(Double(0.25))
			
			ScrollView {
				LazyVStack(alignment: .leading, spacing: 0) {
					switch activeTab {
					case .overTime:
						cardSection(title: String(localized: "Over Time", comment: "Win Rate Stats: section")) {
							chartOverTime()
						}
					case .map:
						cardSection(title: String(localized: "By Map", comment: "Win Rate Stats: section")) {
							byMap()
						}
					case .side:
						roundsBySideSection
					case .loadoutDelta:
						cardSection(title: String(localized: "Rounds by Loadout Delta", comment: "Win Rate Stats: section")) {
							roundsByLoadoutDelta()
						}
					case .agent:
						if !winRate.byAgent.isEmpty {
							byAgentSection
						}
					case .teammate:
						if !winRate.byPremade.isEmpty {
							byPremadeSection
						}
					}
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 12)
			}
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.toolbar {
			if activeTab != .agent && activeTab != .teammate {
				ToolbarItem(placement: .navigationBarTrailing) {
					Button {
						withAnimation(.easeInOut) {
							shouldNormalize.toggle()
						}
					} label: {
						Label(
							shouldNormalize ? String(localized: "Normalized") : String(localized: "Raw Counts"),
							systemImage: shouldNormalize ? "percent" : "chart.bar"
						)
					}
				}
			}
		}
		.navigationTitle("Win Rate")
		.navigationBarTitleDisplayMode(.inline)
		.task(id: cacheKey) {
			await recomputeCache()
		}
	}
	
	private func recomputeCache() async {
		let winRateSnapshot = winRate
		let mapNames = assets?.maps.mapValues(\.displayName) ?? [:]
		let grouping = timeGrouping
		let side = startingSideFilter
		let sort = agentSort
		let worker = Task.detached(priority: .userInitiated) {
			CachedWinRateData.build(
				from: winRateSnapshot,
				mapNames: mapNames,
				timeGrouping: grouping,
				startingSide: side,
				agentSort: sort
			)
		}
		let built = await withTaskCancellationHandler {
			await worker.value
		} onCancel: {
			worker.cancel()
		}
		guard !Task.isCancelled else { return }
		cached = built
		
		let premadeIDs = built.topPremades.map(\.id)
		if !premadeIDs.isEmpty {
			_ = await LocalDataProvider.shared.userManager.cachedObjects(for: premadeIDs)
		}
	}
	
	@ViewBuilder
	private func cardSection<Content: View>(
		title: String,
		@ViewBuilder content: () -> Content
	) -> some View {
		ReconSectionHeader(LocalizedStringKey(title), systemImage: "chart.bar.fill")
			.padding(.bottom, 8)
		
		VStack(alignment: .leading, spacing: 12) {
			content()
		}
		.padding(14)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	// MARK: - By Agent (Flattened)
	
	@ViewBuilder
	private var byAgentSection: some View {
		let rows = cached.sortedAgents
		ReconSectionHeader("By Agent", systemImage: "person.fill") {
			Menu {
				ForEach(AgentSort.allCases) { option in
					Button {
						agentSort = option
					} label: {
						if agentSort == option {
							Label(option.localizedTitle, systemImage: "checkmark")
						} else {
							Text(option.localizedTitle)
						}
					}
				}
			} label: {
				HStack(spacing: 4) {
					Text(agentSort.localizedTitle)
					Image(systemName: "chevron.up.chevron.down")
				}
				.font(.caption.weight(.semibold))
				.foregroundStyle(.tint)
			}
		}
		.padding(.bottom, 8)
		
		let count = rows.count
		ForEach(rows.indexed(), id: \.element.id) { index, row in
			WinRateAgentRowView(row: row)
				.equatable()
				.reconGroupedRow(
					position: .forIndex(index, count: count),
					radius: AppRadius.largeCard,
					colorScheme: colorScheme,
					dividerLeadingInset: 52
				)
		}
	}
	
	// MARK: - By Premade (Flattened)
	
	@ViewBuilder
	private var byPremadeSection: some View {
		let rows = cached.topPremades
		ReconSectionHeader("By Premade Teammate", systemImage: "person.2.fill")
			.padding(.bottom, 8)
		
		let count = rows.count
		ForEach(rows.indexed(), id: \.element.id) { index, row in
			WinRatePremadeRowView(row: row)
				.equatable()
				.reconGroupedRow(
					position: .forIndex(index, count: count),
					radius: AppRadius.largeCard,
					colorScheme: colorScheme,
					dividerLeadingInset: 14
				)
		}
	}
	
	// MARK: - Over Time
	
	@ViewBuilder
	func chartOverTime() -> some View {
		ChartOverTime(
			marks: cached.timeMarks,
			timeGrouping: timeGrouping,
			isNormalized: shouldNormalize
		)
		.equatable()
		.chartYAxis { maybePercentageLabels() }
		.frame(height: 180)
		
		Divider().opacity(Double(0.25))
		
		HStack {
			Text("Group by", comment: "Stats: date grouping size picker")
				.font(.subheadline.weight(.medium))
			Spacer()
			Picker(
				String(localized: "Group by", comment: "Stats: date grouping size picker"),
				selection: $timeGrouping
			) {
				ForEach(DateBinSize.allCases) { size in
					Text(size.name).tag(size)
				}
			}
			.pickerStyle(.menu)
		}
	}
	
	// MARK: - By Map
	
	@ViewBuilder
	func byMap() -> some View {
		Group {
			let allMapsEntry = [WinRateMapEntry(map: String(localized: "All Maps"), tally: cached.allMapsTally)]
			WinRateByMapChart(
				entries: allMapsEntry,
				isNormalized: shouldNormalize,
				mapRowHeight: mapRowHeight,
				maxRoundsOverride: nil
			)
			.equatable()
			.chartLegend(.hidden)
			
			Divider()
			
			WinRateByMapChart(
				entries: cached.byMapEntries,
				isNormalized: shouldNormalize,
				mapRowHeight: mapRowHeight,
				maxRoundsOverride: shouldNormalize ? nil : cached.byMapMaxRounds
			)
			.equatable()
			.chartXAxis { maybePercentageLabels() }
			.chartYAxis { boldLabels() }
		}
		
		VStack(spacing: 8) {
			Text("Starting Side:", comment: "Win Rate Stats")
				.font(.callout)
				.frame(maxWidth: .infinity, alignment: .leading)
			let sideBinding = Binding<StartingSideOption>(
				get: { StartingSideOption(side: startingSideFilter) },
				set: { startingSideFilter = $0.side }
			)
			ReconSegmentedBar(
				options: StartingSideOption.allCases,
				selection: sideBinding,
				label: { $0.localizedName }
			)
			
			Text("Filtering by starting side will exclude any matches in single-round modes like Deathmatch, Escalation, etc.")
				.font(.footnote)
				.foregroundStyle(.secondary)
				.frame(maxWidth: .infinity, alignment: .leading)
		}
	}
	
	// MARK: - Rounds by Side (Flattened)
	
	@ViewBuilder
	private var roundsBySideSection: some View {
		let sideRows = cached.roundsBySideRows
		let allMapsRow = WinRateSideRowModel(
			id: "all",
			title: String(localized: "All Maps"),
			attacking: cached.roundsBySideTotal[.attacking] ?? .zero,
			defending: cached.roundsBySideTotal[.defending] ?? .zero,
			scaleDenominator: cached.roundsBySideTotalMax
		)
		let totalCount = 1 + sideRows.count
		
		ReconSectionHeader("Rounds by Side", systemImage: "chart.bar.fill")
			.padding(.bottom, 8)
		
		VStack(alignment: .leading, spacing: 10) {
			HStack(spacing: 12) {
				legendDot(color: .valorantBlue, title: String(localized: "Wins", comment: "Win Rate Stats: chart legend"))
				legendDot(color: .valorantSelf, title: String(localized: "Draws", comment: "Win Rate Stats: chart legend"))
				legendDot(color: .valorantRed, title: String(localized: "Losses", comment: "Win Rate Stats: chart legend"))
			}
			.font(.caption2.weight(.medium))
			.foregroundStyle(.secondary)
			
			RoundsBySideRowCardView(row: allMapsRow, shouldNormalize: shouldNormalize)
				.equatable()
		}
		.padding(14)
		.reconGroupedRow(
			position: totalCount <= 1 ? .single : .top,
			radius: AppRadius.largeCard,
			colorScheme: colorScheme,
			dividerLeadingInset: 14,
			showsDivider: !sideRows.isEmpty
		)
		
		ForEach(sideRows.indexed(), id: \.element.id) { index, row in
			RoundsBySideRowCardView(row: row, shouldNormalize: shouldNormalize)
				.equatable()
				.padding(.horizontal, 14)
				.padding(.vertical, 12)
				.reconGroupedRow(
					position: index == sideRows.count - 1 ? .bottom : .middle,
					radius: AppRadius.largeCard,
					colorScheme: colorScheme,
					dividerLeadingInset: 14
				)
		}
	}
	
	private func legendDot(color: Color, title: String) -> some View {
		HStack(spacing: 4) {
			Circle()
				.fill(color)
				.frame(width: 7, height: 7)
			Text(title)
		}
	}
	
	// MARK: - Rounds by Loadout Delta
	
	@ViewBuilder
	func roundsByLoadoutDelta() -> some View {
		RoundsByLoadoutDeltaChart(
			marks: cached.loadoutDeltaMarks,
			binsByMidpoint: cached.loadoutDeltaBins,
			isNormalized: shouldNormalize
		)
		.padding(.top)
		
		Text("Loadout Delta is computed as the difference between the average loadout value of players on each team. For example, a loadout delta of +1000 means your team's loadouts were an average of 1000 credits more valuable than the enemy team's in that round.")
			.font(.footnote)
			.foregroundStyle(.secondary)
	}
	
	private func boldLabels() -> some AxisContent {
		AxisMarks(preset: .aligned) { value in
			if let str = value.as(String.self) {
				AxisValueLabel {
					Text(str)
						.font(.callout.weight(.medium))
						.foregroundColor(.primary)
				}
			}
		}
	}
	
	private func maybePercentageLabels() -> some AxisContent {
		AxisMarks { value in
			if let intValue = value.as(Int.self) {
				AxisValueLabel {
					if shouldNormalize {
						Text("\(intValue)%")
					} else {
						Text("\(intValue)")
					}
				}
			}
			AxisGridLine()
			AxisTick()
		}
	}
	
	struct ChartOverTime: View, Equatable {
		var marks: [TimeChartMark]
		var timeGrouping: DateBinSize
		var isNormalized: Bool
		
		var body: some View {
			let stacking: MarkStackingMethod = isNormalized ? .normalized : .standard
			Chart(marks) { mark in
				BarMark(
					x: .value("Day", mark.bucketDate, unit: timeGrouping.component),
					y: .value("Count", mark.count),
					stacking: stacking
				)
				.foregroundStyle(by: .value("Outcome", mark.outcome))
			}
			.chartForegroundStyleScale(Tally.foregroundStyleScale)
		}
	}
}

@available(iOS 16.0, *)
extension WinRateView {
	init(statistics: Statistics) {
		self.init(
			statistics: statistics,
			timeGrouping: .smallestThatFits(statistics.winRate.byDay.keys)
		)
	}
	
	static func overview(statistics: Statistics) -> some View {
		let grouping = DateBinSize.smallestThatFits(statistics.winRate.byDay.keys)
		let marks = CachedWinRateData.buildTimeMarks(from: statistics.winRate.byDay, grouping: grouping)
		return ChartOverTime(
			marks: marks,
			timeGrouping: grouping,
			isNormalized: false
		)
		.frame(height: 110)
	}
}

// MARK: - Precomputed Models

@available(iOS 16.0, *)
struct TimeChartMark: Identifiable, Equatable {
	let id: Int
	let bucketDate: Date
	let outcome: MatchOutcomeKey
	let count: Int
}

private struct WinRateMapEntry: Identifiable, Equatable {
	var id: String { map }
	let map: String
	let tally: Tally
}

private struct WinRateAgentRow: Identifiable, Equatable {
	let id: Agent.ID
	let tally: Tally
}

private struct WinRatePremadeRow: Identifiable, Equatable {
	let id: User.ID
	let tally: Tally
}

private struct WinRateSideRowModel: Identifiable, Equatable {
	let id: String
	let title: String
	let attacking: Tally
	let defending: Tally
	let scaleDenominator: Int
}

@available(iOS 16.0, *)
private struct DeltaBarMark: Identifiable, Equatable {
	let id: Int
	let midpoint: Int
	let outcome: MatchOutcomeKey
	let count: Int
}

@available(iOS 16.0, *)
private struct CachedWinRateData {
	var timeMarks: [TimeChartMark] = []
	var byMapEntries: [WinRateMapEntry] = []
	var allMapsTally: Tally = .zero
	var byMapMaxRounds: Int = 0
	var roundsBySideTotal: [Side: Tally] = [:]
	var roundsBySideTotalMax: Int = 1
	var roundsBySideRows: [WinRateSideRowModel] = []
	var loadoutDeltaBins: [Int: Tally] = [:]
	var loadoutDeltaMarks: [DeltaBarMark] = []
	var sortedAgents: [WinRateAgentRow] = []
	var topPremades: [WinRatePremadeRow] = []
	
	static let deltaBinSize = 200
	
	static func binMidpoint(forDelta delta: Int) -> Int {
		let offset = deltaBinSize / 2
		let bin = (Double(delta + offset) / Double(deltaBinSize)).rounded(.down)
		return Int(bin) * deltaBinSize
	}
	
	static func buildTimeMarks(from byDay: [Date: Tally], grouping: DateBinSize) -> [TimeChartMark] {
		let calendar = Calendar.current
		var buckets: [Date: Tally] = [:]
		for (day, tally) in byDay {
			let start = calendar.dateInterval(of: grouping.component, for: day)?.start ?? day
			buckets[start, default: .zero] += tally
		}
		let sortedBuckets = buckets.sorted { $0.key < $1.key }
		var marks: [TimeChartMark] = []
		marks.reserveCapacity(sortedBuckets.count * 3)
		var nextID = 0
		for (date, tally) in sortedBuckets {
			for (outcome, count) in tally.data() {
				marks.append(TimeChartMark(id: nextID, bucketDate: date, outcome: outcome, count: count))
				nextID += 1
			}
		}
		return marks
	}
	
	static func build(
		from winRate: Statistics.WinRate,
		mapNames: [MapID: String],
		timeGrouping: DateBinSize,
		startingSide: Side?,
		agentSort: WinRateView.AgentSort
	) -> Self {
		let timeMarks = buildTimeMarks(from: winRate.byDay, grouping: timeGrouping)
		
		let mapSource: [MapID: Tally] = startingSide.map { winRate.byStartingSide[$0] ?? [:] } ?? winRate.byMap
		let allMapsTally = mapSource.values.reduce(into: .zero, +=)
		let byMapEntries = mapSource
			.map { WinRateMapEntry(map: mapNames[$0.key] ?? $0.key.rawValue, tally: $0.value) }
			.sorted { $0.map < $1.map }
		let byMapMaxRounds = winRate.byStartingSide.values
			.lazy
			.flatMap(\.values)
			.map(\.total)
			.max() ?? 0
		
		let roundsTotal: [Side: Tally] = winRate.roundsBySide.values
			.reduce(into: [:]) { $0.merge($1, uniquingKeysWith: +) }
		let totalMaxRounds = max(1, Side.allCases.compactMap { roundsTotal[$0]?.total }.max() ?? 1)
		let maxRounds = max(
			1,
			winRate.roundsBySide.values.lazy.flatMap(\.values).map(\.total).max() ?? 1
		)
		let roundsBySideRows = winRate.roundsBySide
			.map { mapID, bySide in
				WinRateSideRowModel(
					id: mapID.rawValue,
					title: mapNames[mapID] ?? mapID.rawValue,
					attacking: bySide[.attacking] ?? .zero,
					defending: bySide[.defending] ?? .zero,
					scaleDenominator: maxRounds
				)
			}
			.sorted { $0.title < $1.title }
		
		var deltaBins: [Int: Tally] = [:]
		for (delta, tally) in winRate.roundsByLoadoutDelta {
			deltaBins[binMidpoint(forDelta: delta), default: .zero] += tally
		}
		let sortedDelta = deltaBins.sorted { $0.key < $1.key }
		var deltaMarks: [DeltaBarMark] = []
		deltaMarks.reserveCapacity(sortedDelta.count * 3)
		var nextDeltaID = 0
		for (midpoint, tally) in sortedDelta {
			for (outcome, count) in tally.data() {
				deltaMarks.append(DeltaBarMark(id: nextDeltaID, midpoint: midpoint, outcome: outcome, count: count))
				nextDeltaID += 1
			}
		}
		
		let sortedAgents = winRate.byAgent.sorted { lhs, rhs in
			switch agentSort {
			case .matches:
				if lhs.value.total != rhs.value.total { return lhs.value.total > rhs.value.total }
				return lhs.value.wins > rhs.value.wins
			case .winRate:
				let lDecided = lhs.value.wins + lhs.value.losses
				let rDecided = rhs.value.wins + rhs.value.losses
				let lWR = lDecided > 0 ? Double(lhs.value.wins) / Double(lDecided) : Double(-1)
				let rWR = rDecided > 0 ? Double(rhs.value.wins) / Double(rDecided) : Double(-1)
				if abs(lWR - rWR) > Double(0.0001) { return lWR > rWR }
				if lhs.value.wins != rhs.value.wins { return lhs.value.wins > rhs.value.wins }
				return lhs.value.total > rhs.value.total
			}
		}
		.map { WinRateAgentRow(id: $0.key, tally: $0.value) }
		
		let topPremades = winRate.byPremade
			.sorted { $0.value.total > $1.value.total }
			.prefix(10)
			.map { WinRatePremadeRow(id: $0.key, tally: $0.value) }
		
		return Self(
			timeMarks: timeMarks,
			byMapEntries: byMapEntries,
			allMapsTally: allMapsTally,
			byMapMaxRounds: byMapMaxRounds,
			roundsBySideTotal: roundsTotal,
			roundsBySideTotalMax: totalMaxRounds,
			roundsBySideRows: roundsBySideRows,
			loadoutDeltaBins: deltaBins,
			loadoutDeltaMarks: deltaMarks,
			sortedAgents: sortedAgents,
			topPremades: Array(topPremades)
		)
	}
}

// MARK: - Isolated Equatable Subviews

@available(iOS 16.0, *)
private struct WinRateByMapChart: View, Equatable {
	let entries: [WinRateMapEntry]
	let isNormalized: Bool
	let mapRowHeight: CGFloat
	let maxRoundsOverride: Int?
	
	var body: some View {
		let stacking: MarkStackingMethod = isNormalized ? .normalized : .standard
		Chart(entries) { entry in
			ForEach(entry.tally.data(), id: \.key) { key, count in
				BarMark(x: .value("Count", count), y: .value("Map", entry.map), stacking: stacking)
					.foregroundStyle(by: .value("Outcome", key))
			}
		}
		.chartForegroundStyleScale(Tally.foregroundStyleScale)
		.chartXScale(domain: .automatic(dataType: Int.self) { domain in
			if !isNormalized, let maxRoundsOverride, maxRoundsOverride > 0 {
				domain.append(maxRoundsOverride)
			}
		})
		.chartPlotStyle {
			$0.frame(height: CGFloat(max(1, entries.count)) * mapRowHeight)
		}
		.chartOverlay { chart in
			ForEach(entries) { entry in
				chart.rowLabel(y: entry.map) {
					Group {
						if entry.tally.total > 0 {
							Text(entry.tally.winFraction, format: .precisePercent)
						} else {
							Text("No data", comment: "Win Rate Stats: by map")
						}
					}
					.padding(.horizontal, 0.15 * mapRowHeight)
				}
			}
		}
	}
}

private struct RoundsBySideRowCardView: View, Equatable {
	let row: WinRateSideRowModel
	let shouldNormalize: Bool
	
	var body: some View {
		VStack(alignment: .leading, spacing: 6) {
			Text(row.title)
				.font(.subheadline.weight(.semibold))
			
			sideBar(side: .attacking, tally: row.attacking)
			sideBar(side: .defending, tally: row.defending)
		}
	}
	
	private func sideBar(side: Side, tally: Tally) -> some View {
		let fillFraction: Double = {
			guard tally.total > 0 else { return 0 }
			return shouldNormalize
				? 1
				: Double(tally.total) / Double(max(1, row.scaleDenominator))
		}()
		let winShare = tally.total > 0 ? Double(tally.wins) / Double(tally.total) : 0
		let drawShare = tally.total > 0 ? Double(tally.draws) / Double(tally.total) : 0
		
		return HStack(spacing: 8) {
			Text(side.name)
				.font(.caption)
				.foregroundStyle(.secondary)
				.frame(width: 72, alignment: .leading)
				.lineLimit(1)
			
			ZStack(alignment: .leading) {
				Capsule()
					.fill(Color.secondary.opacity(Double(0.14)))
				
				if tally.total > 0 {
					HorizontalFillCapsuleShape(fraction: fillFraction, minWidth: 6)
						.fill(Color.valorantRed)
					
					if winShare + drawShare > 0 {
						HorizontalFillCapsuleShape(fraction: fillFraction * (winShare + drawShare), minWidth: 0)
							.fill(Color.valorantSelf)
					}
					
					if winShare > 0 {
						HorizontalFillCapsuleShape(fraction: fillFraction * winShare, minWidth: 0)
							.fill(Color.valorantBlue)
					}
				}
			}
			.frame(height: 10)
			
			Group {
				if tally.total > 0 {
					Text(tally.winFraction, format: .precisePercent)
				} else {
					Text("—")
				}
			}
			.font(.caption2.weight(.semibold).monospacedDigit())
			.frame(width: 48, alignment: .trailing)
		}
	}
}

private struct WinRateAgentRowView: View, Equatable {
	let row: WinRateAgentRow
	
	var body: some View {
		HStack(spacing: 10) {
			AgentImage.icon(row.id, teamID: nil)
				.frame(width: 28, height: 28)
				.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
			AgentLabel(agent: row.id)
			Spacer()
			VStack(alignment: .trailing, spacing: 2) {
				if row.tally.total > 0 {
					Text(row.tally.winFraction, format: .precisePercent)
						.font(.subheadline.weight(.bold).monospacedDigit())
				}
				Text("\(row.tally.wins)W – \(row.tally.losses)L")
					.font(.caption.monospacedDigit())
					.foregroundStyle(.secondary)
			}
		}
		.padding(14)
	}
}

private struct WinRatePremadeRowView: View, Equatable {
	let row: WinRatePremadeRow
	
	var body: some View {
		HStack {
			UserLabel(userID: row.id, shouldAutoUpdate: false)
			Spacer()
			VStack(alignment: .trailing, spacing: 2) {
				if row.tally.total > 0 {
					Text(row.tally.winFraction, format: .precisePercent)
						.font(.subheadline.weight(.bold).monospacedDigit())
				}
				Text("\(row.tally.wins)W – \(row.tally.losses)L")
					.font(.caption.monospacedDigit())
					.foregroundStyle(.secondary)
			}
		}
		.padding(14)
	}
}

@available(iOS 16.0, *)
private struct RoundsByLoadoutDeltaChart: View {
	let marks: [DeltaBarMark]
	let binsByMidpoint: [Int: Tally]
	let isNormalized: Bool
	
	@State private var focusedMidpoint: Int?
	
	private let deltaBinSize = CachedWinRateData.deltaBinSize
	
	var body: some View {
		LoadoutDeltaBarsChart(
			marks: marks,
			isNormalized: isNormalized,
			focusedMidpoint: focusedMidpoint,
			deltaBinSize: deltaBinSize
		)
		.equatable()
		.withChartXGesture { (rawValue: Int?) in
			let next = rawValue.map(CachedWinRateData.binMidpoint(forDelta:))
			if next != focusedMidpoint {
				focusedMidpoint = next
			}
		}
		.overlay(alignment: .topLeading) {
			focusedValueInfo()
				.padding(-8)
		}
	}
	
	@ViewBuilder
	private func focusedValueInfo() -> some View {
		if let focusedMidpoint {
			let offset = deltaBinSize / 2
			let lower = focusedMidpoint - offset
			let upper = focusedMidpoint + offset
			let tally = binsByMidpoint[focusedMidpoint] ?? .zero
			
			VStack(alignment: .leading) {
				Text("\(lower) to \(upper) credits", comment: "Win Rate Stats by Loadout Delta: focused value (drag on graph)")
					.font(.footnote)
					.foregroundStyle(.secondary)
				HStack {
					if tally != .zero {
						Text("\(tally.winFraction, format: .precisePercent) won", comment: "Win Rate Stats by Loadout Delta: focused value (drag on graph); placeholder is replaced by the percentage of rounds won, e.g. '57.3% won'.")
						Text("(\(tally.wins) – \(tally.losses))", comment: "Win Rate Stats by Loadout Delta: focused value (drag on graph)")
							.foregroundStyle(.secondary)
					} else {
						Text("No data", comment: "Win Rate Stats by Loadout Delta: focused value (drag on graph)")
							.foregroundStyle(.secondary)
					}
				}
				.font(.callout.bold())
			}
			.monospacedDigit()
			.padding(8)
			.background(.regularMaterial, in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
		}
	}
}

@available(iOS 16.0, *)
private struct LoadoutDeltaBarsChart: View, Equatable {
	let marks: [DeltaBarMark]
	let isNormalized: Bool
	let focusedMidpoint: Int?
	let deltaBinSize: Int
	
	var body: some View {
		let stacking: MarkStackingMethod = isNormalized ? .normalized : .standard
		let offset = deltaBinSize / 2
		Chart(marks) { item in
			BarMark(
				x: .value("Loadout Delta", (item.midpoint - offset) ..< (item.midpoint + offset)),
				y: .value("Count", item.count),
				stacking: stacking
			)
			.foregroundStyle(by: .value("Outcome", item.outcome))
			.opacity(focusedMidpoint.map { $0 == item.midpoint } == false ? Double(0.5) : Double(1))
		}
		.chartForegroundStyleScale(Tally.foregroundStyleScale)
		.chartXAxisLabel(
			String(localized: "Value Difference (credits)", comment: "Win Rate Stats by Loadout Delta"),
			alignment: .center
		)
		.chartPlotStyle { $0.frame(height: 200).clipped() }
		.chartLegend(.hidden)
	}
}

@available(iOS 16.0, *)
private extension ChartProxy {
	func rowLabel<Label: View>(
		y: some Plottable,
		@ViewBuilder label: @escaping () -> Label
	) -> some View {
		GeometryReader { geometry in
			if let yRange = positionRange(forY: y) {
				let plotArea = geometry[plotAreaFrame]
				label()
					.font(.caption2)
					.monospacedDigit()
					.foregroundStyle(.primary)
					.opacity(Double(0.85))
					.shadow(color: Color(.systemBackground).opacity(Double(0.6)), radius: 1, y: 1)
					.frame(width: plotArea.width, height: yRange.upperBound - yRange.lowerBound, alignment: .leading)
					.position(x: plotArea.midX, y: (yRange.lowerBound + yRange.upperBound) / 2)
			}
		}
	}
}

@available(iOS 16.0, *)
private extension View {
	func withChartXGesture<Value: Plottable>(onPan: @escaping (Value?) -> Void) -> some View {
		chartOverlay { chart in
			GeometryReader { geometry in
				Color.clear.contentShape(Rectangle()).gesture(
					DragGesture()
						.onChanged { gesture in
							let plotLocation = gesture.location - geometry[chart.plotAreaFrame].origin
							onPan(chart.value(atX: plotLocation.dx))
						}
						.onEnded { _ in onPan(nil) }
				)
			}
		}
	}
}

extension Side {
	var name: String {
		switch self {
		case .attacking:
			return String(localized: "Attacking", comment: "Win Rate Stats: side name")
		case .defending:
			return String(localized: "Defending", comment: "Win Rate Stats: side name")
		}
	}
}

@available(iOS 16.0, *)
private extension Tally {
	typealias Entry = (key: MatchOutcomeKey, count: Int)
	
	var winFraction: Double {
		.init(wins) / .init(total)
	}
	
	func data() -> [Entry] {
		[
			(.wins, wins),
			(.draws, draws),
			(.losses, losses),
		]
	}
	
	static let foregroundStyleScale: KeyValuePairs<MatchOutcomeKey, Color> = [
		.wins: .valorantBlue,
		.draws: .valorantSelf,
		.losses: .valorantRed,
	]
}

@available(iOS 16.0, *)
enum MatchOutcomeKey: Plottable {
	case wins, draws, losses
	
	init?(primitivePlottable: String) {
		switch primitivePlottable {
		case Self.wins.primitivePlottable: self = .wins
		case Self.draws.primitivePlottable: self = .draws
		case Self.losses.primitivePlottable: self = .losses
		default: return nil
		}
	}
	
	var primitivePlottable: String {
		switch self {
		case .wins:
			return String(localized: "Wins", comment: "Win Rate Stats: chart legend")
		case .draws:
			return String(localized: "Draws", comment: "Win Rate Stats: chart legend")
		case .losses:
			return String(localized: "Losses", comment: "Win Rate Stats: chart legend")
		}
	}
}

#if DEBUG
@available(iOS 16.0, *)
struct WinRateView_Previews: PreviewProvider {
	static var previews: some View {
		WinRateView(statistics: PreviewData.statistics, timeGrouping: .year)
			.withToolbar()
		WinRateView(statistics: PreviewData.statistics, timeGrouping: .year)
			.withToolbar()
			.environment(\.locale, .init(identifier: "de-DE"))
		WinRateView(statistics: .init(userID: PreviewData.userID, matches: [PreviewData.surrenderedMatch]))
			.withToolbar()
	}
}
#endif
