import ReconBoltWidgetCore
import SwiftUI
import Charts
import ValorantAPI

struct ProgressTimelinesView: View {
	@EnvironmentObject private var accountManager: AccountManager
	@EnvironmentObject private var progressTimelineStore: ProgressTimelineStore
	@Environment(\.seasons) private var seasons
	@Environment(\.assets) private var assets
	@Environment(\.valorantLoad) private var load
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var range: ProgressTimeRange = .days90
	@State private var isRefreshing = false
	@State private var lastRefreshedAt: Date?
	@State private var lastRefreshedAccountID: User.ID?
	@Namespace private var rangeNamespace
	
	enum WalletCurrency: String, CaseIterable, Identifiable {
		case vp = "VP"
		case rp = "RP"
		case kc = "KC"
		
		var id: String { rawValue }
		
		var displayName: String {
			switch self {
			case .vp: return String(localized: "Valorant Points")
			case .rp: return String(localized: "Radianite Points")
			case .kc: return String(localized: "Kingdom Credits")
			}
		}
		
		var currencyID: Currency.ID {
			switch self {
			case .vp: return .valorantPoints
			case .rp: return .radianitePoints
			case .kc: return .kingdomCredits
			}
		}
		
		var accentColor: Color {
			switch self {
			case .vp: return .valorantRed
			case .rp: return .orange
			case .kc: return .valorantBlue
			}
		}
		
		func value(in point: ProgressTimelinePoint) -> Int? {
			switch self {
			case .vp: return point.vp
			case .rp: return point.rp
			case .kc: return point.kc
			}
		}
	}
	
	var body: some View {
		ScrollView {
			VStack(spacing: 14) {
				if let accountID = accountManager.activeAccount?.id {
					let filteredPoints = progressTimelineStore.points(for: accountID, in: range)
					let allPoints = progressTimelineStore.points(for: accountID, in: .allTime)
					let firstDate = progressTimelineStore.firstRecordedDate(for: accountID)
					
					rangePicker
					
					recordedSinceCaption(firstDate: firstDate)
					
					accountLevelCard(filtered: filteredPoints, all: allPoints)
					
					collapsibleMetricsCard(filtered: filteredPoints, all: allPoints)
					
					Text("Recon Bolt keeps one point a day for each figure, on this device only, when you open Live or a profile. Days without Recon Bolt have no point.")
						.font(.caption)
						.foregroundStyle(.secondary)
						.frame(maxWidth: .infinity, alignment: .leading)
						.padding(.horizontal, 4)
				} else {
					emptySignedOutCard
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Progress Timelines")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .topBarTrailing) {
				if isRefreshing {
					ProgressView()
				}
			}
		}
		.task(id: accountManager.activeAccount?.id) {
			await refreshTimelines(showErrorAlerts: false)
		}
		.refreshable {
			await refreshTimelines(showErrorAlerts: true)
		}
	}
	
	// MARK: - Controls & Header
	
	private var rangePicker: some View {
		HStack(spacing: 4) {
			ForEach(ProgressTimeRange.allCases) { option in
				let isSelected = (range == option)
				Button {
					withAnimation(.easeInOut(duration: Double(0.18))) {
						range = option
					}
				} label: {
					Text(option.localizedName)
						.font(.subheadline.weight(isSelected ? .semibold : .medium))
						.foregroundStyle(isSelected ? .primary : .secondary)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 7)
					.background {
						if isSelected {
							Capsule()
								.fill(Color.elevatedSegmentThumb)
								.matchedGeometryEffect(id: "timeline_range_pill", in: rangeNamespace)
						}
					}
					.contentShape(Capsule())
				}
				.buttonStyle(.plain)
			}
		}
		.padding(4)
		.background(Color.secondaryGroupedBackground, in: Capsule())
		.overlay {
			Capsule()
				.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.5)
		}
	}
	
	@ViewBuilder
	private func recordedSinceCaption(firstDate: Date?) -> some View {
		if let firstDate {
			let formatted = firstDate.formatted(.dateTime.day().month(.abbreviated).year())
			Text("Recorded on this device since \(formatted)")
				.font(.caption)
				.foregroundStyle(.secondary)
				.frame(maxWidth: .infinity, alignment: .center)
		} else {
			Text("Pull to refresh to record your current snapshot.")
				.font(.caption)
				.foregroundStyle(.secondary)
				.frame(maxWidth: .infinity, alignment: .center)
		}
	}
	
	private var emptySignedOutCard: some View {
		VStack(spacing: 8) {
			Image(systemName: "person.crop.circle.badge.exclamationmark")
				.font(.title2)
				.foregroundStyle(.secondary)
			Text("Sign in to view Progress Timelines")
				.font(.headline)
			Text("Select or sign in to an account in Settings to record your account level, leaderboard rank, and wallet over time.")
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.multilineTextAlignment(.center)
		}
		.frame(maxWidth: .infinity)
		.padding(24)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
		.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	// MARK: - Account Level Card
	
	private func accountLevelCard(
		filtered: [ProgressTimelinePoint],
		all: [ProgressTimelinePoint]
	) -> some View {
		var runningMaxValue: Double = -.greatestFiniteMagnitude
		let levelSeries: [TimelineChartDatum] = filtered.compactMap { point in
			guard let level = point.accountLevel else { return nil }
			let fractionalXP = Double(max(0, min(5_000, point.accountXP ?? 0))) / Double(5_000)
			let rawValue = Double(level) + fractionalXP
			let clampedValue = max(runningMaxValue, rawValue)
			runningMaxValue = clampedValue
			return TimelineChartDatum(
				id: point.id,
				date: point.recordedAt,
				value: clampedValue
			)
		}
		
		let latestAll = all.last(where: { $0.accountLevel != nil })
		let latestLevel = latestAll.flatMap { latest -> Int? in
			let maxLevel = all.compactMap(\.accountLevel).max()
			return maxLevel ?? latest.accountLevel
		}
		let latestXP: Int? = {
			guard let latestLevel else { return nil }
			return all.last(where: { $0.accountLevel == latestLevel && $0.accountXP != nil })?.accountXP
		}()
		
		let firstDatum = levelSeries.first
		let lastDatum = levelSeries.last
		let deltaInfo: (arrow: String?, highlight: String, detail: String) = {
			guard let first = firstDatum,
				  let last = lastDatum else {
				return (nil, String(localized: "Pull to refresh"), String(localized: "to record account level"))
			}
			let firstLevel = Int(first.value)
			let lastLevel = Int(last.value)
			let dateStr = first.date.formatted(.dateTime.day().month(.abbreviated))
			if first.id == last.id {
				return (nil, String(localized: "Recorded"), String(localized: "on \(dateStr)"))
			}
			let delta = lastLevel - firstLevel
			if delta > 0 {
				let highlight = delta == 1 ? String(localized: "1 level") : String(localized: "\(delta) levels")
				return ("arrow.up", highlight, String(localized: "since \(dateStr)"))
			} else if delta == 0 {
				return (nil, String(localized: "Same level"), String(localized: "since \(dateStr)"))
			} else {
				let absDelta = abs(delta)
				let highlight = absDelta == 1 ? String(localized: "1 level") : String(localized: "\(absDelta) levels")
				return ("arrow.down", highlight, String(localized: "since \(dateStr)"))
			}
		}()
		
		return VStack(alignment: .leading, spacing: 12) {
			HStack(alignment: .firstTextBaseline) {
				Text(latestLevel.map(String.init) ?? "—")
					.font(.system(size: 36, weight: .heavy).monospacedDigit())
					.foregroundStyle(.tint)
				Spacer()
				Text("Account Level")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
			}
			
			if let latestXP {
				let clamped = max(0, min(5_000, latestXP))
				let ratio = Double(clamped) / Double(5_000)
				
				VStack(alignment: .leading, spacing: 6) {
					ZStack(alignment: .leading) {
						Capsule()
							.fill(Color.secondary.opacity(Double(0.2)))
						if clamped > 0 {
							HorizontalFillCapsuleShape(fraction: ratio, minWidth: 6)
								.fill(.tint)
						}
					}
					.frame(height: 5)
					
					Text("\(clamped.formatted()) / \(5_000.formatted()) XP")
						.font(.caption.monospacedDigit())
						.foregroundStyle(.secondary)
				}
			}
			
			HStack(spacing: 5) {
				if let arrow = deltaInfo.arrow {
					Image(systemName: arrow)
						.font(.subheadline.weight(.bold))
				}
				Text(deltaInfo.highlight)
					.font(.headline.weight(.bold).monospacedDigit())
				Text(deltaInfo.detail)
					.font(.subheadline)
					.foregroundStyle(.secondary)
			}
			.padding(.top, 2)
			
			if !levelSeries.isEmpty {
				let values = levelSeries.map(\.value)
				let minInt = Int(floor(values.min() ?? Double(0)))
				let maxInt = Int(ceil(values.max() ?? Double(1)))
				let domainLow = Double(max(0, minInt - 1))
				let domainHigh = Double(max(minInt + 2, maxInt + 2))
				
				TimelineLineChartView(
					data: levelSeries,
					yDomain: domainLow...domainHigh,
					color: .accentColor,
					desiredYAxisCount: 3,
					yLabel: { value in
						"\(Int(value.rounded()))"
					}
				)
				.frame(height: 170)
			} else {
				TimelineChartEmptyPlaceholder(message: "No account level points in this range yet.")
			}
		}
		.padding(16)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
		.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	// MARK: - Collapsible Metrics Card
	
	private func collapsibleMetricsCard(
		filtered: [ProgressTimelinePoint],
		all: [ProgressTimelinePoint]
	) -> some View {
		let rankData = makeLeaderboardRankData(filtered: filtered, all: all)
		
		return VStack(spacing: 0) {
			CollapsibleTimelineMetricRow(
				title: String(localized: "Leaderboard Rank"),
				deltaArrow: rankData.deltaArrow,
				deltaText: rankData.deltaText,
				valueText: rankData.valueText,
				series: rankData.series,
				yDomain: rankData.yDomain,
				color: .valorantBlue,
				emptyMessage: String(localized: "No leaderboard rank points recorded in this range."),
				yLabel: { value in "#\(max(1, Int(abs(value).rounded())))" },
				icon: {
					Image(systemName: "trophy")
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.secondary)
				}
			)
			
			ForEach(WalletCurrency.allCases) { currency in
				Divider().opacity(Double(0.35)).padding(.horizontal, 16)
				let walletData = makeWalletCurrencyData(currency: currency, filtered: filtered, all: all)
				CollapsibleTimelineMetricRow(
					title: currency.displayName,
					deltaArrow: walletData.deltaArrow,
					deltaText: walletData.deltaText,
					valueText: walletData.valueText,
					series: walletData.series,
					yDomain: walletData.yDomain,
					color: currency.accentColor,
					emptyMessage: String(localized: "No \(currency.rawValue) snapshots recorded in this range yet."),
					yLabel: { value in Self.compactBalance(Int(value.rounded())) },
					icon: {
						CurrencyIconView(currencyID: currency.currencyID)
					}
				)
			}
		}
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
		.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	private func makeLeaderboardRankData(
		filtered: [ProgressTimelinePoint],
		all: [ProgressTimelinePoint]
	) -> (
		deltaArrow: String?,
		deltaText: String,
		valueText: String,
		series: [TimelineChartDatum],
		yDomain: ClosedRange<Double>
	) {
		let rankPoints = filtered.compactMap { point -> (point: ProgressTimelinePoint, rank: Int)? in
			guard let rank = point.leaderboardRank, rank > 0 else { return nil }
			return (point, rank)
		}
		let latestRank = all.last(where: { ($0.leaderboardRank ?? 0) > 0 })?.leaderboardRank
		let currentRank = rankPoints.last?.rank ?? latestRank
		let valueText = currentRank.map { "#\($0)" } ?? String(localized: "Unranked")
		
		let series: [TimelineChartDatum] = rankPoints.map { item in
			TimelineChartDatum(id: item.point.id, date: item.point.recordedAt, value: Double(-item.rank))
		}
		
		let delta: (String?, String) = {
			guard let first = rankPoints.first, let last = rankPoints.last else {
				return (nil, String(localized: "Reach Immortal+ leaderboard"))
			}
			let dateStr = first.point.recordedAt.formatted(.dateTime.day().month(.abbreviated))
			if first.point.id == last.point.id {
				return (nil, String(localized: "Recorded on \(dateStr)"))
			}
			let climbed = first.rank - last.rank
			if climbed > 0 {
				let msg = climbed == 1
					? String(localized: "1 place since \(dateStr)")
					: String(localized: "\(climbed) places since \(dateStr)")
				return ("arrow.up", msg)
			} else if climbed < 0 {
				let lost = abs(climbed)
				let msg = lost == 1
					? String(localized: "1 place since \(dateStr)")
					: String(localized: "\(lost) places since \(dateStr)")
				return ("arrow.down", msg)
			} else {
				return (nil, String(localized: "Unchanged since \(dateStr)"))
			}
		}()
		
		let ranks = rankPoints.map(\.rank)
		let minRank = ranks.min() ?? 1
		let maxRank = ranks.max() ?? 100
		let pad = max(25, (maxRank - minRank) / 5)
		let lowY = Double(-(maxRank + pad))
		let highY = Double(-max(1, minRank - pad))
		let safeHighY = max(lowY + Double(10), highY)
		
		return (delta.0, delta.1, valueText, series, lowY...safeHighY)
	}
	
	private func makeWalletCurrencyData(
		currency: WalletCurrency,
		filtered: [ProgressTimelinePoint],
		all: [ProgressTimelinePoint]
	) -> (
		deltaArrow: String?,
		deltaText: String,
		valueText: String,
		series: [TimelineChartDatum],
		yDomain: ClosedRange<Double>
	) {
		let series: [TimelineChartDatum] = filtered.compactMap { point in
			guard let amount = currency.value(in: point) else { return nil }
			return TimelineChartDatum(id: point.id, date: point.recordedAt, value: Double(amount))
		}
		
		let latestAmount = all.last(where: { currency.value(in: $0) != nil }).flatMap { currency.value(in: $0) }
		let valueText = latestAmount.map { "\($0)" } ?? "—"
		
		let firstFiltered = filtered.first(where: { currency.value(in: $0) != nil })
		let lastFiltered = filtered.last(where: { currency.value(in: $0) != nil })
		let delta: (String?, String) = {
			guard let first = firstFiltered,
				  let firstVal = currency.value(in: first),
				  let lastVal = lastFiltered.flatMap({ currency.value(in: $0) }) else {
				return (nil, String(localized: "Open Live Store or refresh"))
			}
			let dateStr = first.recordedAt.formatted(.dateTime.day().month(.abbreviated))
			if first.id == lastFiltered?.id {
				return (nil, String(localized: "Recorded on \(dateStr)"))
			}
			let diff = lastVal - firstVal
			if diff > 0 {
				return ("arrow.up", String(localized: "\(diff.formatted()) since \(dateStr)"))
			} else if diff < 0 {
				return ("arrow.down", String(localized: "\(abs(diff).formatted()) since \(dateStr)"))
			} else {
				return (nil, String(localized: "No change since \(dateStr)"))
			}
		}()
		
		let values = series.map(\.value)
		let minVal = values.min() ?? Double(0)
		let maxVal = values.max() ?? Double(100)
		let span = max(Double(50), maxVal - minVal)
		let domainLow = max(Double(0), minVal - span * Double(0.15))
		let domainHigh = max(domainLow + Double(50), maxVal + span * Double(0.15))
		
		return (delta.0, delta.1, valueText, series, domainLow...domainHigh)
	}
	
	@MainActor
	private func refreshTimelines(showErrorAlerts: Bool) async {
		guard let account = accountManager.activeAccount else { return }
		guard !isRefreshing else { return }
		let now = Date()
		if !showErrorAlerts,
		   lastRefreshedAccountID == account.id,
		   let lastRefreshedAt,
		   now.timeIntervalSince(lastRefreshedAt) < 60 {
			return
		}
		isRefreshing = true
		defer { isRefreshing = false }
		
		var recordedSummary: CareerSummary?
		let cachedSummary = LocalDataProvider.shared.careerSummaryManager.loadedObject(for: account.id)
		
		if showErrorAlerts {
			await load { client in
				async let xpTask = try? client.getAccountXP()
				async let walletTask = try? client.getStoreWallet()
				async let summaryTask = try? client.getCareerSummary(userID: account.id)
				
				let (xp, wallet, summary) = await (xpTask, walletTask, summaryTask)
				if let summary {
					LocalDataProvider.shared.careerSummaryManager.store(summary, asOf: .now)
					recordedSummary = summary
				} else {
					recordedSummary = cachedSummary
				}
				if xp != nil || wallet != nil || recordedSummary != nil {
					progressTimelineStore.recordBatch(
						accountXP: xp,
						wallet: wallet,
						summary: recordedSummary,
						seasons: seasons,
						for: account.id
					)
				}
			}
		} else {
			let client = account.client
			async let xpTask = try? client.getAccountXP()
			async let walletTask = try? client.getStoreWallet()
			async let summaryTask = try? client.getCareerSummary(userID: account.id)
			
			let (xp, wallet, summary) = await (xpTask, walletTask, summaryTask)
			if let summary {
				LocalDataProvider.shared.careerSummaryManager.store(summary, asOf: .now)
				recordedSummary = summary
			} else {
				recordedSummary = cachedSummary
			}
			if xp != nil || wallet != nil || recordedSummary != nil {
				progressTimelineStore.recordBatch(
					accountXP: xp,
					wallet: wallet,
					summary: recordedSummary,
					seasons: seasons,
					for: account.id
				)
			}
		}
		
		lastRefreshedAccountID = account.id
		lastRefreshedAt = Date()
	}
	
	// MARK: - Formatting
	
	fileprivate static func compactBalance(_ value: Int) -> String {
		if value >= 10_000 {
			return "\(value / 1_000)k"
		}
		return "\(value)"
	}
}

private struct TimelineChartDatum: Identifiable {
	var id: String
	var date: Date
	var value: Double
}

private struct CurrencyIconView: View {
	let currencyID: Currency.ID
	@Environment(\.assets) private var assets
	
	var body: some View {
		if let icon = assets?.currencies[currencyID]?.displayIcon {
			icon.view(renderingMode: .template, bucket: .icon)
				.foregroundStyle(.secondary)
				.frame(width: 20, height: 20)
		} else {
			Image(systemName: "circle.fill")
				.font(.caption)
				.foregroundStyle(.secondary)
				.frame(width: 20, height: 20)
		}
	}
}

private struct CollapsibleTimelineMetricRow<Icon: View>: View {
	let title: String
	let deltaArrow: String?
	let deltaText: String
	let valueText: String
	let series: [TimelineChartDatum]
	let yDomain: ClosedRange<Double>
	let color: Color
	let emptyMessage: String
	let yLabel: (Double) -> String
	@ViewBuilder let icon: () -> Icon
	
	@State private var isExpanded = false
	
	var body: some View {
		VStack(alignment: .leading, spacing: 12) {
			Button {
				withAnimation(.easeInOut(duration: Double(0.22))) {
					isExpanded.toggle()
				}
			} label: {
				HStack(spacing: 10) {
					Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.secondary)
						.frame(width: 12)
					
					icon()
						.frame(width: 22, height: 22)
					
					VStack(alignment: .leading, spacing: 2) {
						Text(title)
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(.primary)
							.lineLimit(1)
						
						HStack(spacing: 4) {
							if let deltaArrow {
								Image(systemName: deltaArrow)
									.font(.caption2.weight(.bold))
							}
							Text(deltaText)
								.font(.caption.monospacedDigit())
								.lineLimit(1)
						}
						.foregroundStyle(.secondary)
					}
					
					Spacer(minLength: 8)
					
					Text(valueText)
						.font(.title3.weight(.bold).monospacedDigit())
						.foregroundStyle(.primary)
						.lineLimit(1)
						.minimumScaleFactor(0.8)
					
					MiniSparklineView(values: series.map(\.value))
						.frame(width: 54, height: 26)
				}
				.contentShape(Rectangle())
			}
			.buttonStyle(.plain)
			
			if isExpanded {
				if !series.isEmpty {
					TimelineLineChartView(
						data: series,
						yDomain: yDomain,
						color: color,
						desiredYAxisCount: 3,
						yLabel: yLabel
					)
					.frame(height: 155)
					.transition(.opacity.combined(with: .move(edge: .top)))
				} else {
					TimelineChartEmptyPlaceholder(message: emptyMessage)
						.transition(.opacity)
				}
			}
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 14)
	}
}

private struct MiniSparklineView: View {
	let values: [Double]
	
	var body: some View {
		MiniSparklineShape(values: values)
			.stroke(
				Color.secondary.opacity(Double(0.75)),
				style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)
			)
	}
}

private struct MiniSparklineShape: Shape {
	let values: [Double]
	
	func path(in rect: CGRect) -> Path {
		var path = Path()
		guard values.count >= 2 else {
			if values.count == 1 {
				let midY = rect.midY
				path.move(to: CGPoint(x: rect.minX, y: midY))
				path.addLine(to: CGPoint(x: rect.maxX, y: midY))
			}
			return path
		}
		let minVal = values.min() ?? Double(0)
		let maxVal = values.max() ?? Double(0)
		let span = maxVal - minVal
		let insetRect = rect.insetBy(dx: 1, dy: 2)
		
		for (index, val) in values.enumerated() {
			let x = insetRect.minX + insetRect.width * (CGFloat(index) / CGFloat(values.count - 1))
			let normalized = span > Double(0) ? CGFloat((val - minVal) / span) : CGFloat(0.5)
			let y = insetRect.maxY - insetRect.height * normalized
			let pt = CGPoint(x: x, y: y)
			if index == 0 {
				path.move(to: pt)
			} else {
				path.addLine(to: pt)
			}
		}
		return path
	}
}

private struct TimelineLineChartView: View {
	let data: [TimelineChartDatum]
	let yDomain: ClosedRange<Double>
	let color: Color
	let desiredYAxisCount: Int
	let yLabel: (Double) -> String
	
	var body: some View {
		let showPoints = data.count <= 45
		
		let baseChart = Chart(data) { entry in
			AreaMark(
				x: .value("Date", entry.date),
				yStart: .value("Baseline", yDomain.lowerBound),
				yEnd: .value("Value", entry.value)
			)
			.foregroundStyle(
				LinearGradient(
					colors: [color.opacity(Double(0.22)), color.opacity(Double(0.01))],
					startPoint: .top,
					endPoint: .bottom
				)
			)
			
			LineMark(
				x: .value("Date", entry.date),
				y: .value("Value", entry.value)
			)
			.foregroundStyle(color)
			.lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
			
			if showPoints {
				PointMark(
					x: .value("Date", entry.date),
					y: .value("Value", entry.value)
				)
				.foregroundStyle(color)
				.symbolSize(22)
			}
		}
		.chartYScale(domain: yDomain)
		.chartYAxis {
			AxisMarks(position: .trailing, values: .automatic(desiredCount: desiredYAxisCount)) { value in
				AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [2, 3]))
					.foregroundStyle(Color.secondary.opacity(Double(0.25)))
				if let number = value.as(Double.self) {
					AxisValueLabel {
						Text(yLabel(number))
							.font(.caption2.monospacedDigit())
							.foregroundStyle(.secondary)
					}
				}
			}
		}
		.chartXAxis {
			AxisMarks(values: .automatic(desiredCount: 3)) { _ in
				AxisGridLine(stroke: StrokeStyle(lineWidth: 1, dash: [2, 3]))
					.foregroundStyle(Color.secondary.opacity(Double(0.25)))
				AxisValueLabel(format: .dateTime.day().month(.abbreviated))
					.font(.caption2)
					.foregroundStyle(.secondary)
			}
		}
		
		if data.count == 1, let singleDate = data.first?.date {
			let start = Calendar.current.date(byAdding: .day, value: -1, to: singleDate) ?? singleDate
			let end = Calendar.current.date(byAdding: .day, value: 1, to: singleDate) ?? singleDate
			baseChart.chartXScale(domain: start...end)
		} else {
			baseChart
		}
	}
}

private struct TimelineChartEmptyPlaceholder: View {
	let message: String
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		Text(message)
			.font(.caption)
			.foregroundStyle(.secondary)
			.frame(maxWidth: .infinity, minHeight: 72, alignment: .center)
			.padding(.horizontal, 12)
			.background(
				Color.tertiaryGroupedBackground.opacity(Double(0.65)),
				in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
			)
			.cardStroke(AppRadius.nested, colorScheme: colorScheme)
	}
}

#if DEBUG
struct ProgressTimelinesView_Previews: PreviewProvider {
	static var previews: some View {
		NavigationStack {
			ProgressTimelinesView()
		}
		.environmentObject(AccountManager.mocked)
		.environmentObject(ProgressTimelineStore())
		.withToolbar()
	}
}
#endif
