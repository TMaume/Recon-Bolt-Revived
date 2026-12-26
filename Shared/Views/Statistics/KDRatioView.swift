import ReconBoltWidgetCore
import SwiftUI
import Algorithms
import Charts
import ValorantAPI

@available(iOS 16.0, *)
struct KDRatioView: View {
	var statistics: Statistics
	
	fileprivate enum Tab: String, CaseIterable, Identifiable {
		case agents = "Agents"
		case maps = "Maps"
		case weapons = "Weapons"
		case teammates = "Teammates"
		case bestMatches = "Best Matches"
		var id: String { rawValue }
		
		var localizedName: String {
			switch self {
			case .agents: return String(localized: "Agents")
			case .maps: return String(localized: "Maps")
			case .weapons: return String(localized: "Weapons")
			case .teammates: return String(localized: "Teammates")
			case .bestMatches: return String(localized: "Best Matches")
			}
		}
	}
	
	fileprivate enum TimelineMetric: String, CaseIterable, Identifiable {
		case kd = "K/D"
		case kad = "KAD"
		var id: String { rawValue }
		
		var localizedName: String {
			switch self {
			case .kd: return String(localized: "K/D")
			case .kad: return String(localized: "KAD")
			}
		}
	}
	
	private struct SelectedMatch: Identifiable {
		let id: Match.ID
		let userID: User.ID
	}
	
	private struct RecomputeKey: Equatable {
		let matchCount: Int
		let assetsVersion: AssetVersion?
	}
	
	@State private var activeTab: Tab = .agents
	@State private var timelineMetric: TimelineMetric = .kd
	@State private var showAllBestMatches = false
	@State private var cached = CachedBreakdowns()
	@State private var selectedMatch: SelectedMatch?
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	private var kdStats: Statistics.KDRatio { statistics.kdRatio }
	
	private var availableTabs: [Tab] {
		var tabs: [Tab] = []
		if !cached.agents.isEmpty { tabs.append(.agents) }
		if !cached.maps.isEmpty { tabs.append(.maps) }
		if !cached.weapons.isEmpty { tabs.append(.weapons) }
		if !cached.premades.isEmpty { tabs.append(.teammates) }
		tabs.append(.bestMatches)
		return tabs
	}
	
	private var recomputeKey: RecomputeKey {
		RecomputeKey(matchCount: statistics.matches.count, assetsVersion: assets?.version)
	}
	
	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 0) {
				ReconSectionHeader("Performance Timeline", systemImage: "chart.xyaxis.line")
					.padding(.bottom, 8)
				
				ReconSegmentedBar(
					options: TimelineMetric.allCases,
					selection: $timelineMetric,
					label: { $0.localizedName }
				)
				.padding(.bottom, 8)
				
				KDTimelineChartCard(
					points: timelineMetric == .kd ? cached.kdPoints : cached.kadPoints,
					metric: timelineMetric,
					overallKD: statistics.overview.kdRatio,
					overallKAD: statistics.overview.kadRatio,
					colorScheme: colorScheme
				)
				.equatable()
				.padding(.bottom, 18)
				
				ReconSegmentedBar(
					options: availableTabs,
					selection: $activeTab,
					isScrollable: true,
					label: { $0.localizedName }
				)
				.padding(.bottom, 18)
				
				Group {
					switch activeTab {
					case .agents:
						byAgentSection
					case .maps:
						byMapSection
					case .weapons:
						if !cached.weapons.isEmpty {
							byWeaponSection
						}
					case .teammates:
						byPremadeSection
					case .bestMatches:
						bestMatchesSection
					}
				}
				.transaction { $0.animation = nil }
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("K/D Ratio")
		.navigationBarTitleDisplayMode(.inline)
		.navigationDestination(
			isPresented: Binding(
				get: { selectedMatch != nil },
				set: { if !$0 { selectedMatch = nil } }
			)
		) {
			if let selectedMatch {
				MatchDetailsContainer(matchID: selectedMatch.id, userID: selectedMatch.userID)
			}
		}
		.task(id: recomputeKey) {
			await recomputeBreakdowns()
		}
	}
	
	private func recomputeBreakdowns() async {
		let statsSnapshot = statistics
		let mapNames = assets?.maps.mapValues(\.displayName) ?? [:]
		let worker = Task.detached(priority: .userInitiated) {
			CachedBreakdowns.build(from: statsSnapshot, mapNames: mapNames)
		}
		let built = await withTaskCancellationHandler {
			await worker.value
		} onCancel: {
			worker.cancel()
		}
		guard !Task.isCancelled else { return }
		cached = built
		if !availableTabs.contains(activeTab), let first = availableTabs.first {
			activeTab = first
		}
		
		let premadeIDs = built.premades.map(\.id)
		if !premadeIDs.isEmpty {
			_ = await LocalDataProvider.shared.userManager.cachedObjects(for: premadeIDs)
		}
	}
	
	// MARK: - Sections
	
	@ViewBuilder
	private var byAgentSection: some View {
		let rows = cached.agents
		if !rows.isEmpty {
			ReconSectionHeader("By Agent", systemImage: "person.fill")
				.padding(.bottom, 8)
			
			let count = rows.count
			ForEach(rows.indexed(), id: \.element.id) { index, row in
				KDAgentRowView(row: row)
					.equatable()
					.reconGroupedRow(
						position: .forIndex(index, count: count),
						radius: AppRadius.largeCard,
						colorScheme: colorScheme,
						dividerLeadingInset: 58
					)
			}
		}
	}
	
	@ViewBuilder
	private var byMapSection: some View {
		let rows = cached.maps
		if !rows.isEmpty {
			ReconSectionHeader("By Map", systemImage: "map.fill")
				.padding(.bottom, 8)
			
			let count = rows.count
			ForEach(rows.indexed(), id: \.element.id) { index, row in
				KDMapRowView(row: row)
					.equatable()
					.reconGroupedRow(
						position: .forIndex(index, count: count),
						radius: AppRadius.largeCard,
						colorScheme: colorScheme,
						dividerLeadingInset: 68
					)
			}
		}
	}
	
	@ViewBuilder
	private var byWeaponSection: some View {
		let rows = cached.weapons
		ReconSectionHeader("By Weapon", systemImage: "scope")
			.padding(.bottom, 8)
		
		let count = rows.count
		ForEach(rows.indexed(), id: \.element.id) { index, row in
			KDWeaponRowView(row: row)
				.equatable()
				.reconGroupedRow(
					position: .forIndex(index, count: count),
					radius: AppRadius.largeCard,
					colorScheme: colorScheme,
					dividerLeadingInset: 14
				)
		}
	}
	
	@ViewBuilder
	private var byPremadeSection: some View {
		let rows = cached.premades
		ReconSectionHeader("By Premade Teammate", systemImage: "person.2.fill")
			.padding(.bottom, 8)
		
		if rows.isEmpty {
			Text("No games played with premade teammates.")
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.padding(16)
				.frame(maxWidth: .infinity, alignment: .leading)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		} else {
			let count = rows.count
			ForEach(rows.indexed(), id: \.element.id) { index, row in
				KDPremadeRowView(row: row)
					.equatable()
					.reconGroupedRow(
						position: .forIndex(index, count: count),
						radius: AppRadius.largeCard,
						colorScheme: colorScheme,
						dividerLeadingInset: 14
					)
			}
		}
	}
	
	@ViewBuilder
	private var bestMatchesSection: some View {
		let topMatches = cached.topMatches
		if !topMatches.isEmpty {
			let limit = showAllBestMatches ? min(topMatches.count, 30) : 8
			let visible = Array(topMatches.prefix(limit))
			let hasToggle = topMatches.count > 8
			let totalRows = visible.count + (hasToggle ? 1 : 0)
			
			ReconSectionHeader("Your Best Matches", systemImage: "star.fill")
				.padding(.bottom, 8)
			
			ForEach(visible.indexed(), id: \.element.id) { index, row in
				Button {
					selectedMatch = SelectedMatch(id: row.id, userID: row.subjectID)
				} label: {
					KDBestMatchRowView(row: row)
						.equatable()
				}
				.buttonStyle(.tactileRow)
				.reconGroupedRow(
					position: .forIndex(index, count: totalRows),
					radius: AppRadius.largeCard,
					colorScheme: colorScheme,
					dividerLeadingInset: 56
				)
			}
			
			if hasToggle {
				Button {
					withAnimation(.easeInOut(duration: Double(0.2))) {
						showAllBestMatches.toggle()
					}
				} label: {
					HStack {
						Text(showAllBestMatches ? String(localized: "Show Top 8") : String(localized: "Show All \(min(topMatches.count, 30))"))
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(.tint)
						Spacer()
						Image(systemName: showAllBestMatches ? "chevron.up" : "chevron.down")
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
			}
		}
	}
	
	// MARK: - Overview Preview
	
	static func overview(statistics: Statistics) -> some View {
		let entries = statistics.kdRatio.byMatch
		return Group {
			if entries.isEmpty {
				Text("Not enough data!")
					.font(.caption)
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity, minHeight: 80)
			} else {
				let plotted = downsamplePoints(entries.map(\.kd), maxPoints: 60)
				let chartPoints = plotted.count == 1 ? [plotted[0], KDChartPoint(id: 1, value: plotted[0].value)] : plotted
				Chart {
					RuleMark(y: .value("Break-even", Double(1.0)))
						.foregroundStyle(.secondary.opacity(Double(0.4)))
						.lineStyle(.init(lineWidth: 1, dash: [3, 3]))
					
					ForEach(chartPoints) { point in
						LineMark(
							x: .value("Match", point.id),
							y: .value("K/D", point.value)
						)
						.foregroundStyle(.tint)
						.interpolationMethod(.monotone)
						
						AreaMark(
							x: .value("Match", point.id),
							y: .value("K/D", point.value)
						)
						.foregroundStyle(
							LinearGradient(
								colors: [Color.accentColor.opacity(Double(0.26)), Color.accentColor.opacity(Double(0.02))],
								startPoint: .top,
								endPoint: .bottom
							)
						)
						.interpolationMethod(.monotone)
					}
				}
				.frame(height: 110)
			}
		}
	}
}

// MARK: - Precomputed Models

private struct KDChartPoint: Identifiable, Equatable {
	let id: Int
	let value: Double
}

private func downsamplePoints(_ values: [Double], maxPoints: Int) -> [KDChartPoint] {
	guard values.count > maxPoints, maxPoints > 1 else {
		return values.enumerated().map { KDChartPoint(id: $0.offset + 1, value: $0.element) }
	}
	var result: [KDChartPoint] = []
	result.reserveCapacity(maxPoints)
	let bucketSize = Double(values.count) / Double(maxPoints)
	for bucketIndex in 0..<maxPoints {
		let start = Int(Double(bucketIndex) * bucketSize)
		let end = min(values.count, max(start + 1, Int(Double(bucketIndex + 1) * bucketSize)))
		var sum = Double(0)
		for idx in start..<end {
			sum += values[idx]
		}
		result.append(KDChartPoint(id: bucketIndex + 1, value: sum / Double(end - start)))
	}
	return result
}

private struct PreparedAgentRow: Identifiable, Equatable {
	let id: Agent.ID
	let subtitle: String
	let kdText: String
	let kdPositive: Bool
	let detailText: String
}

private struct PreparedMapRow: Identifiable, Equatable {
	let id: MapID
	let mapName: String
	let subtitle: String
	let kdText: String
	let kdPositive: Bool
	let detailText: String
}

private struct PreparedWeaponRow: Identifiable, Equatable {
	let id: Weapon.ID
	let killsText: String
	let detailText: String
}

private struct PreparedPremadeRow: Identifiable, Equatable {
	let id: User.ID
	let summaryText: String
	let kdText: String
}

private struct PreparedBestMatchRow: Identifiable, Equatable {
	let id: Match.ID
	let subjectID: User.ID
	let agentID: Agent.ID?
	let mapName: String
	let dateText: String
	let kdText: String
	let kdPositive: Bool
	let detailText: String
}

private struct CachedBreakdowns {
	var kdPoints: [KDChartPoint] = []
	var kadPoints: [KDChartPoint] = []
	var agents: [PreparedAgentRow] = []
	var maps: [PreparedMapRow] = []
	var weapons: [PreparedWeaponRow] = []
	var premades: [PreparedPremadeRow] = []
	var topMatches: [PreparedBestMatchRow] = []
	
	private static let dateFormatter: DateFormatter = {
		let formatter = DateFormatter()
		formatter.dateStyle = .medium
		formatter.timeStyle = .short
		return formatter
	}()
	
	static func build(from statistics: Statistics, mapNames: [MapID: String]) -> Self {
		let kdStats = statistics.kdRatio
		let kdPoints = downsamplePoints(kdStats.byMatch.map(\.kd), maxPoints: 120)
		let kadPoints = downsamplePoints(kdStats.byMatch.map(\.kad), maxPoints: 120)
		
		let agents = kdStats.byAgent
			.sorted { $0.value.matches > $1.value.matches }
			.map { agentID, tally in
				let wr = Int(tally.winRate.rounded())
				let subtitle = tally.matches == 1
					? String(localized: "1 match · \(wr)% WR")
					: String(localized: "\(tally.matches) matches · \(wr)% WR")
				return PreparedAgentRow(
					id: agentID,
					subtitle: subtitle,
					kdText: String(format: "%.2f K/D", tally.kd),
					kdPositive: tally.kd >= Double(1.0),
					detailText: "ACS \(tally.acs) · HS \(Int(tally.hsPercent.rounded()))%"
				)
			}
		
		let maps = kdStats.byMap
			.sorted { $0.value.matches > $1.value.matches }
			.map { mapID, tally in
				PreparedMapRow(
					id: mapID,
					mapName: mapNames[mapID] ?? mapID.rawValue,
					subtitle: "\(tally.wins)W – \(tally.losses)L · \(Int(tally.winRate.rounded()))%",
					kdText: String(format: "%.2f K/D", tally.kd),
					kdPositive: tally.kd >= Double(1.0),
					detailText: "ADR \(tally.adr) · KAD \(String(format: "%.2f", tally.kad))"
				)
			}
		
		let weapons = kdStats.byWeapon
			.sorted { $0.value.kills > $1.value.kills }
			.prefix(12)
			.map { weaponID, tally in
				PreparedWeaponRow(
					id: weaponID,
					killsText: "\(tally.kills) kills",
					detailText: "HS \(Int(tally.hsPercent.rounded()))% · \(tally.damage) dmg"
				)
			}
		
		let premades = kdStats.byPremade
			.sorted { $0.value.matches > $1.value.matches }
			.prefix(8)
			.map { userID, tally in
				PreparedPremadeRow(
					id: userID,
					summaryText: "\(tally.matches) games · \(Int(tally.winRate.rounded()))% WR",
					kdText: String(format: "%.2f K/D", tally.kd)
				)
			}
		
		let topMatches = kdStats.byMatch
			.sorted { lhs, rhs in
				if lhs.kd != rhs.kd { return lhs.kd > rhs.kd }
				return lhs.kills > rhs.kills
			}
			.prefix(30)
			.map { entry in
				PreparedBestMatchRow(
					id: entry.id,
					subjectID: statistics.subjectID(for: entry.id),
					agentID: entry.agentID,
					mapName: mapNames[entry.mapID] ?? entry.mapID.rawValue,
					dateText: dateFormatter.string(from: entry.startTime),
					kdText: String(format: "%.2f K/D", entry.kd),
					kdPositive: entry.kd >= Double(1.0),
					detailText: "\(entry.kills)/\(entry.deaths)/\(entry.assists) · \(entry.acs) ACS"
				)
			}
		
		return Self(
			kdPoints: kdPoints,
			kadPoints: kadPoints,
			agents: agents,
			maps: maps,
			weapons: Array(weapons),
			premades: Array(premades),
			topMatches: Array(topMatches)
		)
	}
}

// MARK: - Isolated Equatable Subviews

@available(iOS 16.0, *)
private struct KDTimelineChartCard: View, Equatable {
	let points: [KDChartPoint]
	let metric: KDRatioView.TimelineMetric
	let overallKD: Double
	let overallKAD: Double
	let colorScheme: ColorScheme
	
	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			if points.isEmpty {
				Text("No match combat data available.")
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.padding(20)
			} else {
				Chart {
					RuleMark(y: .value("Break-even", Double(1.0)))
						.foregroundStyle(.secondary.opacity(Double(0.45)))
						.lineStyle(.init(lineWidth: 1, dash: [4, 3]))
					
					ForEach(points) { point in
						LineMark(
							x: .value("Match", point.id),
							y: .value(metric.localizedName, point.value)
						)
						.foregroundStyle(.tint)
						.interpolationMethod(.monotone)
						
						AreaMark(
							x: .value("Match", point.id),
							y: .value(metric.localizedName, point.value)
						)
						.foregroundStyle(
							LinearGradient(
								colors: [Color.accentColor.opacity(Double(0.28)), Color.accentColor.opacity(Double(0.02))],
								startPoint: .top,
								endPoint: .bottom
							)
						)
						.interpolationMethod(.monotone)
					}
				}
				.frame(height: 170)
				.chartYAxis {
					AxisMarks(position: .leading)
				}
				.chartXAxis(.hidden)
				
				HStack {
					Label("Overall K/D: \(String(format: "%.2f", overallKD))", systemImage: "scope")
					Spacer()
					Text("KAD: \(String(format: "%.2f", overallKAD))")
				}
				.font(.caption.monospacedDigit())
				.foregroundStyle(.secondary)
			}
		}
		.padding(14)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
}

private struct KDAgentRowView: View, Equatable {
	let row: PreparedAgentRow
	
	var body: some View {
		HStack(spacing: 10) {
			AgentImage.icon(row.id, teamID: nil)
				.frame(width: 34, height: 34)
				.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
				.clipShape(RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
			
			VStack(alignment: .leading, spacing: 2) {
				AgentLabel(agent: row.id)
					.font(.subheadline.weight(.semibold))
				Text(row.subtitle)
					.font(.caption.monospacedDigit())
					.foregroundStyle(.secondary)
			}
			
			Spacer()
			
			VStack(alignment: .trailing, spacing: 2) {
				Text(row.kdText)
					.font(.subheadline.weight(.bold).monospacedDigit())
					.foregroundStyle(row.kdPositive ? Color.valorantBlue : Color.valorantRed)
				Text(row.detailText)
					.font(.caption2.monospacedDigit())
					.foregroundStyle(.secondary)
			}
		}
		.padding(14)
	}
}

private struct KDMapRowView: View, Equatable {
	let row: PreparedMapRow
	
	var body: some View {
		HStack(spacing: 10) {
			MapImage.splash(row.id, bucket: .icon)
				.aspectRatio(contentMode: .fill)
				.frame(width: 44, height: 30)
				.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
			
			VStack(alignment: .leading, spacing: 2) {
				Text(row.mapName)
					.font(.subheadline.weight(.semibold))
				Text(row.subtitle)
					.font(.caption.monospacedDigit())
					.foregroundStyle(.secondary)
			}
			
			Spacer()
			
			VStack(alignment: .trailing, spacing: 2) {
				Text(row.kdText)
					.font(.subheadline.weight(.bold).monospacedDigit())
					.foregroundStyle(row.kdPositive ? Color.valorantBlue : Color.valorantRed)
				Text(row.detailText)
					.font(.caption2.monospacedDigit())
					.foregroundStyle(.secondary)
			}
		}
		.padding(14)
	}
}

private struct KDWeaponRowView: View, Equatable {
	let row: PreparedWeaponRow
	
	var body: some View {
		HStack(spacing: 12) {
			WeaponImage.killStreamIcon(row.id)
				.scaledToFit()
				.foregroundStyle(.secondary)
				.frame(width: 52, height: 20)
			
			Stats.WeaponLabel(weapon: row.id)
				.font(.subheadline.weight(.semibold))
			
			Spacer()
			
			VStack(alignment: .trailing, spacing: 2) {
				Text(row.killsText)
					.font(.subheadline.weight(.bold).monospacedDigit())
				Text(row.detailText)
					.font(.caption2.monospacedDigit())
					.foregroundStyle(.secondary)
			}
		}
		.padding(14)
	}
}

private struct KDPremadeRowView: View, Equatable {
	let row: PreparedPremadeRow
	
	var body: some View {
		HStack {
			UserLabel(userID: row.id, shouldAutoUpdate: false)
				.font(.subheadline.weight(.semibold))
			Spacer()
			VStack(alignment: .trailing, spacing: 2) {
				Text(row.summaryText)
					.font(.caption.weight(.semibold).monospacedDigit())
				Text(row.kdText)
					.font(.caption2.monospacedDigit())
					.foregroundStyle(.secondary)
			}
		}
		.padding(14)
	}
}

private struct KDBestMatchRowView: View, Equatable {
	let row: PreparedBestMatchRow
	
	var body: some View {
		HStack(spacing: 10) {
			if let agentID = row.agentID {
				AgentImage.icon(agentID, teamID: nil)
					.frame(width: 32, height: 32)
					.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
					.clipShape(RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
			}
			
			VStack(alignment: .leading, spacing: 2) {
				Text(row.mapName)
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.primary)
				Text(row.dateText)
					.font(.caption.monospacedDigit())
					.foregroundStyle(.secondary)
			}
			
			Spacer()
			
			VStack(alignment: .trailing, spacing: 2) {
				Text(row.kdText)
					.font(.subheadline.weight(.bold).monospacedDigit())
					.foregroundStyle(row.kdPositive ? Color.valorantBlue : Color.valorantRed)
				Text(row.detailText)
					.font(.caption2.monospacedDigit())
					.foregroundStyle(.secondary)
			}
			
			Image(systemName: "chevron.right")
				.font(.caption2.weight(.semibold))
				.foregroundStyle(.secondary)
		}
		.padding(14)
		.contentShape(Rectangle())
	}
}
