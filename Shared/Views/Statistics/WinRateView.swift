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
	
	private enum AgentSort: String, CaseIterable, Identifiable {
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
	
	var statistics: Statistics
	var winRate: Statistics.WinRate { statistics.winRate }
	
	@AppStorage("WinRateView.shouldNormalize")
	var shouldNormalize = false
	@State private var activeTab: Tab = .overTime
	@State private var agentSort: AgentSort = .matches
	@State var timeGrouping = DateBinSize.day
	@State private var startingSideFilter: Side?
	
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@ScaledMetric(relativeTo: .callout)
	private var mapRowHeight = 35
	
	@ScaledMetric(relativeTo: .caption2)
	private var sideRowHeight = 25
	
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
				LazyVStack(alignment: .leading, spacing: 18) {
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
						cardSection(title: String(localized: "Rounds by Side", comment: "Win Rate Stats: section")) {
							roundsBySide()
						}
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
    }
	
	private func cardSection<Content: View>(
		title: String,
		@ViewBuilder content: () -> Content
	) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader(LocalizedStringKey(title), systemImage: "chart.bar.fill")
			
			VStack(alignment: .leading, spacing: 12) {
				content()
			}
			.padding(14)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
	
	@ViewBuilder
	private var byAgentSection: some View {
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
				if abs(lWR - rWR) > 0.0001 { return lWR > rWR }
				if lhs.value.wins != rhs.value.wins { return lhs.value.wins > rhs.value.wins }
				return lhs.value.total > rhs.value.total
			}
		}
		
		VStack(alignment: .leading, spacing: 8) {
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
			
			LazyVStack(spacing: 0) {
				ForEach(sortedAgents.indexed(), id: \.element.key) { index, item in
					HStack(spacing: 10) {
						AgentImage.icon(item.key, teamID: nil)
							.frame(width: 28, height: 28)
							.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
						AgentLabel(agent: item.key)
						Spacer()
						VStack(alignment: .trailing, spacing: 2) {
							if item.value.total > 0 {
								Text(item.value.winFraction, format: .precisePercent)
									.font(.subheadline.weight(.bold).monospacedDigit())
							}
							Text("\(item.value.wins)W – \(item.value.losses)L")
								.font(.caption.monospacedDigit())
								.foregroundStyle(.secondary)
						}
					}
					.padding(14)
					
					if index < sortedAgents.endIndex - 1 {
						Divider().opacity(Double(0.22)).padding(.leading, 52)
					}
				}
			}
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
	
	private var byPremadeSection: some View {
		let topMates = Array(winRate.byPremade.sorted(by: { $0.value.total > $1.value.total }).prefix(10))
		return VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("By Premade Teammate", systemImage: "person.2.fill")
			
			LazyVStack(spacing: 0) {
				ForEach(topMates.indexed(), id: \.element.key) { index, item in
					HStack {
						UserLabel(userID: item.key)
						Spacer()
						VStack(alignment: .trailing, spacing: 2) {
							if item.value.total > 0 {
								Text(item.value.winFraction, format: .precisePercent)
									.font(.subheadline.weight(.bold).monospacedDigit())
							}
							Text("\(item.value.wins)W – \(item.value.losses)L")
								.font(.caption.monospacedDigit())
								.foregroundStyle(.secondary)
						}
					}
					.padding(14)
					
					if index < topMates.endIndex - 1 {
						Divider().opacity(Double(0.22)).padding(.leading, 14)
					}
				}
			}
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
	
	@ViewBuilder
	func chartOverTime() -> some View {
		ChartOverTime(winRate: winRate, stacking: stacking, timeGrouping: timeGrouping)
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
	
	@ViewBuilder
	func byMap() -> some View {
		Group {
			let data: [MapID: Tally] = startingSideFilter.map { winRate.byStartingSide[$0] ?? [:] } ?? winRate.byMap
			winRateByMap(entries: [(String(localized: "All Maps"), data.values.reduce(into: .zero, +=) )])
				.chartLegend(.hidden)
			
			let maps = winRate.byMap.keys
			winRateByMap(entries: maps.map { map in (name(for: map), data[map] ?? .zero) })
				.chartYScale(domain: .automatic(dataType: String.self) { $0.sort() })
		}
		.chartForegroundStyleScale(Tally.foregroundStyleScale)
		.chartXScale(domain: .automatic(dataType: Int.self) { domain in
			if !shouldNormalize, startingSideFilter != nil {
				let max = winRate.byStartingSide.values
					.lazy
					.flatMap(\.values)
					.map(\.total)
					.max() ?? 0
				domain.append(max) // consistent scale across views
			}
		})
		.chartXAxis { maybePercentageLabels() }
		.chartYAxis { boldLabels() }
		.aligningListRowSeparator()
		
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
	
	private func winRateByMap(entries: [(map: String, tally: Tally)]) -> some View {
		Chart(entries, id: \.map) { map, tally in
			marks(for: tally, y: .value("Map", map))
		}
		.chartPlotStyle { $0
			.frame(height: .init(entries.count) * mapRowHeight)
		}
		.chartOverlay { chart in
			ForEach(entries, id: \.map) { map, tally in
				chart.rowLabel(y: map) {
					Group {
						if tally.total > 0 {
							Text(tally.winFraction, format: .precisePercent)
						} else {
							Text("No data", comment: "Win Rate Stats: by map")
						}
					}
					.padding(.horizontal, 0.15 * mapRowHeight)
				}
			}
		}
	}
	
	@ViewBuilder
	func roundsBySide() -> some View {
		let total: [Side: Tally] = winRate.roundsBySide.values
			.reduce(into: [:]) { $0.merge($1, uniquingKeysWith: +) }
		let maps = winRate.roundsBySide.sorted { name(for: $0.key) }
		let maxRounds = max(
			1,
			winRate.roundsBySide.values
				.lazy
				.flatMap(\.values)
				.map(\.total)
				.max() ?? 1
		)
		let totalMaxRounds = max(1, Side.allCases.compactMap { total[$0]?.total }.max() ?? 1)
		
		VStack(alignment: .leading, spacing: 12) {
			HStack(spacing: 12) {
				legendDot(color: .valorantBlue, title: String(localized: "Wins", comment: "Win Rate Stats: chart legend"))
				legendDot(color: .valorantSelf, title: String(localized: "Draws", comment: "Win Rate Stats: chart legend"))
				legendDot(color: .valorantRed, title: String(localized: "Losses", comment: "Win Rate Stats: chart legend"))
			}
			.font(.caption2.weight(.medium))
			.foregroundStyle(.secondary)
			
			roundsBySideRow(
				title: String(localized: "All Maps"),
				bySide: total,
				scaleDenominator: totalMaxRounds
			)
			
			if !maps.isEmpty {
				Divider().opacity(Double(0.35))
				
				ForEach(maps.indexed(), id: \.element.key) { index, item in
					roundsBySideRow(
						title: name(for: item.key),
						bySide: item.value,
						scaleDenominator: maxRounds
					)
					
					if index < maps.endIndex - 1 {
						Divider().opacity(Double(0.22))
					}
				}
			}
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
	
	private func roundsBySideRow(title: String, bySide: [Side: Tally], scaleDenominator: Int) -> some View {
		VStack(alignment: .leading, spacing: 6) {
			Text(title)
				.font(.subheadline.weight(.semibold))
			
			ForEach(Side.allCases, id: \.self) { side in
				let tally = bySide[side] ?? .zero
				let fillFraction: Double = {
					guard tally.total > 0 else { return 0 }
					return shouldNormalize
						? 1
						: Double(tally.total) / Double(max(1, scaleDenominator))
				}()
				let winShare = tally.total > 0 ? Double(tally.wins) / Double(tally.total) : 0
				let drawShare = tally.total > 0 ? Double(tally.draws) / Double(tally.total) : 0
				
				HStack(spacing: 8) {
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
	}
	
	private func sortedMaps(_ keys: some Sequence<MapID?>) -> [MapID?] {
		keys.sorted { $0.map(name(for:)) ?? "" }
	}
	
	@ViewBuilder
	func roundsByLoadoutDelta() -> some View {
		RoundsByLoadoutDeltaChart(winRate: winRate, stacking: stacking)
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
	
	private func marks<Y: Plottable>(for tally: Tally, y: PlottableValue<Y>) -> some ChartContent {
		ForEach(tally.data(), id: \.key) { key, count in
			BarMark(x: .value("Count", count), y: y, stacking: stacking)
				.foregroundStyle(by: .value("Outcome", key))
		}
	}
	
	func value(for map: MapID) -> PlottableValue<String> {
		.value("Map", name(for: map))
	}
	
	func name(for map: MapID) -> String {
		assets?.maps[map]?.displayName ?? map.rawValue
	}
	
	struct ChartOverTime: View {
		var winRate: Statistics.WinRate
		var stacking: MarkStackingMethod
		var timeGrouping: DateBinSize
		
		var body: some View {
			Chart {
				// transposing the data like this means we can let Charts group the data automatically, stacking up all outcomes of one type before any of the next type
				let data: [(day: Date, entry: Tally.Entry)] = winRate.byDay
					.map { day, tally in tally.data().map { (day, $0) } }
					.flatTransposed()
				
				ForEach(data.indexed(), id: \.index) { index, data in
					BarMark(
						x: .value("Day", data.day, unit: timeGrouping.component),
						y: .value("Count", data.entry.count),
						stacking: stacking
					)
					.foregroundStyle(by: .value("Outcome", data.entry.key))
				}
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
		ChartOverTime(
			winRate: statistics.winRate,
			stacking: .standard,
			timeGrouping: .smallestThatFits(statistics.winRate.byDay.keys)
		)
		.frame(height: 110)
	}
}

@available(iOS 16.0, *)
private struct RoundsByLoadoutDeltaChart: View {
	var winRate: Statistics.WinRate
	var stacking: MarkStackingMethod
	
	@State private var focusedDelta: Range<Int>?
	
	var body: some View {
		Chart {
			let data: [(delta: Int, entry: Tally.Entry)] = winRate.roundsByLoadoutDelta
				.map { delta, tally in tally.data().map { (delta, $0) } }
				.flatTransposed()
			
			ForEach(data.indexed(), id: \.index) { _, item in
				let delta = item.delta
				let entry = item.entry
				BarMark(
					x: .value("Loadout Delta", binRange(forDelta: delta)),
					y: .value("Count", entry.count),
					stacking: stacking
				)
				.foregroundStyle(by: .value("Outcome", entry.key))
				.opacity(focusedDelta.map { $0.contains(delta) } == false ? 0.5 : 1)
			}
		}
		.chartForegroundStyleScale(Tally.foregroundStyleScale)
		.chartXAxisLabel(String(localized: "Value Difference (credits)", comment: "Win Rate Stats by Loadout Delta"), alignment: .center)
		.chartPlotStyle { $0.frame(height: 200).clipped() }
		.chartLegend(.hidden)
		.withChartXGesture { focusedDelta = $0.map(binRange(forDelta:)) }
		.overlay(alignment: .topLeading) {
			focusedValueInfo()
				.padding(-8)
		}
	}
	
	@ViewBuilder
	private func focusedValueInfo() -> some View {
		if let focusedDelta {
			let tally = winRate.roundsByLoadoutDelta
				.lazy
				.filter { focusedDelta.contains($0.key) }
				.map(\.value)
				.reduce(into: .zero, +=)
			
			VStack(alignment: .leading) {
				Text("\(focusedDelta.lowerBound) to \(focusedDelta.upperBound) credits", comment: "Win Rate Stats by Loadout Delta: focused value (drag on graph)")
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
	
	private let deltaBinSize = 200
	private func binRange(forDelta delta: Int) -> Range<Int> {
		let offset = deltaBinSize / 2
		let bin = (Double(delta + offset) / Double(deltaBinSize)).rounded(.down)
		let midpoint = Int(bin) * deltaBinSize
		return midpoint - offset ..< midpoint + offset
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
					.opacity(Double(0.75))
					.shadow(color: Color(.systemBackground).opacity(Double(0.5)), radius: 1, y: 1)
					.blendMode(.hardLight)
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
private enum MatchOutcomeKey: Plottable {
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
