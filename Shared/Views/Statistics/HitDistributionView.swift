import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI
import Charts
import Collections
import HandyOperators

private typealias Tally = Statistics.WinRate.Tally

@available(iOS 16.0, *)
struct HitDistributionView: View {
	typealias Tally = Statistics.HitDistribution.Tally
	
	var statistics: Statistics
	
	@State var smoothing = 0.0
	@State private var expandedCategories: Set<WeaponInfo.Category> = []
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	var distribution: Statistics.HitDistribution {
		statistics.hitDistribution
	}
	
	var body: some View {
		ScrollView {
			if distribution.byMatch.isEmpty {
				VStack(spacing: 10) {
					Image(systemName: "scope")
						.font(.largeTitle)
						.foregroundStyle(Color.accentColor)
					Text("Not enough data!", comment: "Hit Distribution Stats: error")
						.font(.title3.bold())
					Text("Select more matches to see data on hit distribution. Deathmatch, Escalation, and other modes don't provide the necessary information.", comment: "Hit Distribution Stats: error")
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.multilineTextAlignment(.center)
				}
				.frame(maxWidth: .infinity)
				.padding(24)
				.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
				.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
				.padding(.horizontal, 16)
				.padding(.vertical, 12)
			} else {
				LazyVStack(alignment: .leading, spacing: 18) {
					chartOverTimeSection
					
					overallSection
					
					byWeaponSection
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 12)
			}
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle(Text("Hit Distribution", comment: "Hit Distribution Stats: title"))
		.navigationBarTitleDisplayMode(.inline)
	}
	
	private var chartOverTimeSection: some View {
		let count = distribution.byMatch.count
		return VStack(alignment: .leading, spacing: 8) {
			Text("Distribution Over Time", comment: "Hit Distribution Stats: section")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.secondary)
				.textCase(.uppercase)
				.padding(.horizontal, 4)
			
			VStack(spacing: 12) {
				ChartOverTime(
					distribution: distribution,
					smoothingWindowSize: Int(ceil(pow(smoothingLogBase, smoothing)))
				)
				.frame(height: 190)
				
				Divider().opacity(Double(0.25))
				
				HStack(spacing: 12) {
					Text("Smoothing", comment: "Hit Distribution Stats: smoothing slider")
						.font(.subheadline.weight(.medium))
					
					Slider(
						value: $smoothing,
						in: 0...max(1, log(CGFloat(max(2, distribution.byMatch.count) - 1)) / log(smoothingLogBase)),
						step: 1
					)
				}
			}
			.padding(14)
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
			.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
			
			Text("Data from \(count) game(s) (\(statistics.matches.count - count) skipped lacking data)", comment: "Hit Distribution Stats")
				.font(.footnote.monospacedDigit())
				.foregroundStyle(.secondary)
				.padding(.horizontal, 4)
		}
	}
	
	private var overallSection: some View {
		VStack(alignment: .leading, spacing: 8) {
			Text("Overall", comment: "Hit Distribution Stats: section")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.secondary)
				.textCase(.uppercase)
				.padding(.horizontal, 4)
			
			VStack(spacing: 12) {
				distributionGrid(for: distribution.overall)
			}
			.padding(14)
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
			.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
	
	func distributionGrid(for tally: Tally) -> some View {
		VStack(spacing: 8) {
			distributionBar(Text("Head", comment: "Hit Distribution Stats: region"), count: tally.headshots, from: tally, color: .valorantSelf)
			distributionBar(Text("Body", comment: "Hit Distribution Stats: region"), count: tally.bodyshots, from: tally, color: .valorantBlue)
			distributionBar(Text("Legs", comment: "Hit Distribution Stats: region"), count: tally.legshots, from: tally, color: .valorantRed)
			
			Divider().opacity(Double(0.25))
			
			HStack {
				Text("Total", comment: "Hit Distribution Stats: region")
					.fontWeight(.semibold)
				Spacer()
				Text("\(tally.total) hits", comment: "Hit Distribution Stats: hit count")
					.monospacedDigit()
			}
			.font(.footnote)
			.foregroundStyle(.secondary)
		}
	}
	
	private func distributionBar(_ name: Text, count: Int, from tally: Tally, color: Color) -> some View {
		let total = max(1, tally.total)
		let fraction = Double(count) / Double(total)
		return VStack(spacing: 4) {
			HStack(spacing: 8) {
				HStack(spacing: 6) {
					Circle()
						.fill(color)
						.frame(width: 7, height: 7)
					name
						.font(.subheadline.weight(.medium))
				}
				
				Spacer()
				
				Text("\(count) hits", comment: "Hit Distribution Stats: hit count")
					.font(.caption)
					.foregroundStyle(.secondary)
				
				Text(fraction, format: .precisePercent)
					.font(.subheadline.weight(.semibold))
					.frame(minWidth: 54, alignment: .trailing)
			}
			.monospacedDigit()
			
			ZStack(alignment: .leading) {
				Capsule()
					.fill(Color.secondary.opacity(Double(0.18)))
				if count > 0 {
					HorizontalFillCapsuleShape(fraction: fraction, minWidth: 4)
						.fill(color)
				}
			}
			.frame(height: 6)
		}
	}
	
	private struct WeaponCategoryGroup: Identifiable {
		let category: WeaponInfo.Category
		let weapons: [(key: Weapon.ID, value: Tally)]
		let totalTally: Tally
		var id: WeaponInfo.Category { category }
	}
	
	private var weaponCategoryGroups: [WeaponCategoryGroup] {
		let fallbackCategory = WeaponInfo.Category(rawValue: "Other")
		let grouped = Dictionary(grouping: distribution.byWeapon) { element in
			assets?.weapons[element.key]?.category ?? fallbackCategory
		}
		return grouped.map { category, items in
			let sortedWeapons = items.sorted { $0.value.total > $1.value.total }
			let totalTally = sortedWeapons.reduce(into: Tally()) { $0 += $1.value }
			return WeaponCategoryGroup(category: category, weapons: sortedWeapons, totalTally: totalTally)
		}
		.sorted { $0.totalTally.total > $1.totalTally.total }
	}
	
	private var byWeaponSection: some View {
		let groups = weaponCategoryGroups
		return VStack(alignment: .leading, spacing: 8) {
			Text("By Weapon", comment: "Hit Distribution Stats: section")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.secondary)
				.textCase(.uppercase)
				.padding(.horizontal, 4)
			
			LazyVStack(spacing: 12) {
				ForEach(groups) { group in
					weaponCategoryCard(for: group)
				}
			}
			
			Text("Unfortunately, Valorant doesn't store information about which weapon was used for each hit. All we get is the weapon you started the round with and what weapon you used for each kill. Recon Bolt guesses the weapon involved in each damage based on this information, but it cannot be perfect (and neither can any other tracker).", comment: "Hit Distribution Stats: footnote")
				.font(.footnote)
				.foregroundStyle(.secondary)
				.frame(maxWidth: .infinity, alignment: .leading)
				.padding(.horizontal, 4)
		}
	}
	
	private func weaponCategoryCard(for group: WeaponCategoryGroup) -> some View {
		let isExpanded = expandedCategories.contains(group.category)
		let hsFraction = Double(group.totalTally.headshots) / Double(max(1, group.totalTally.total))
		
		return VStack(spacing: 0) {
			Button {
				withAnimation(.easeInOut(duration: Double(0.2))) {
					if isExpanded {
						expandedCategories.remove(group.category)
					} else {
						expandedCategories.insert(group.category)
					}
				}
			} label: {
				HStack(spacing: 10) {
					VStack(alignment: .leading, spacing: 2) {
						Text(group.category.localizedTitle)
							.font(.headline.weight(.bold))
							.foregroundStyle(.primary)
						Text("\(group.weapons.count) weapons", comment: "Hit Distribution Stats: weapon count in category")
							.font(.caption)
							.foregroundStyle(.secondary)
					}
					
					Spacer()
					
					VStack(alignment: .trailing, spacing: 2) {
						Text("\(group.totalTally.total) hits", comment: "Hit Distribution Stats: hit count")
							.font(.subheadline.weight(.semibold).monospacedDigit())
							.foregroundStyle(.primary)
						Text("\(hsFraction, format: .precisePercent) HS", comment: "Hit Distribution Stats: category headshot rate")
							.font(.caption.monospacedDigit())
							.foregroundStyle(.secondary)
					}
					
					Image(systemName: "chevron.down")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.tertiary)
						.rotationEffect(.degrees(Double(isExpanded ? 180 : 0)))
				}
				.padding(14)
				.contentShape(Rectangle())
			}
			.buttonStyle(.plain)
			
			if isExpanded {
				ForEach(group.weapons, id: \.key) { weapon, tally in
					Divider()
						.opacity(Double(0.25))
						.padding(.horizontal, 14)
					
					weaponRow(for: weapon, tally: tally)
						.padding(14)
				}
			}
		}
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
		.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	@ScaledMetric(relativeTo: .headline) private var weaponIconHeight = 28
	
	func weaponRow(for weapon: Weapon.ID, tally: Tally) -> some View {
		VStack(spacing: 10) {
			HStack {
				Stats.WeaponLabel(weapon: weapon)
					.font(.headline.weight(.bold))
					.foregroundStyle(.primary)
				
				Spacer()
				
				WeaponImage.killStreamIcon(weapon)
					.frame(maxHeight: weaponIconHeight)
					.foregroundColor(.valorantRed)
			}
			
			distributionGrid(for: tally)
		}
	}
	
	struct ChartOverTime: View {
		var distribution: Statistics.HitDistribution
		var smoothingWindowSize: Int
		var showAverageAnnotation: Bool = true
		
		@State private var cachedSmoothed: [FractionalTally] = []
		
		private struct SmoothKey: Equatable {
			let matchCount: Int
			let windowSize: Int
		}
		
		private var smoothKey: SmoothKey {
			SmoothKey(matchCount: distribution.byMatch.count, windowSize: smoothingWindowSize)
		}
		
		private func computeSmoothed() -> [FractionalTally] {
			distribution.byMatch
				.reversed()
				.windows(ofCount: smoothingWindowSize)
				.map { window in
					window.reduce(into: FractionalTally()) { $0 += $1.tally }
				}
			<- {
				if $0.count == 1 {
					$0.append(contentsOf: $0)
				}
			}
		}
		
		var body: some View {
			let average = distribution.overall.total > 0
				? Double(distribution.overall.headshots) / Double(distribution.overall.total)
				: 0
			let percentage = average.formatted(.precisePercent)
			let smoothed = cachedSmoothed.isEmpty ? computeSmoothed() : cachedSmoothed
			
			Chart {
				ForEach(smoothed.indices, id: \.self) { index in
					ForEach(smoothed[index].data(), id: \.key) { key, hits in
						AreaMark(x: .value("Match", index), y: .value("Hits", hits), stacking: .normalized)
							.foregroundStyle(by: .value("Part", key))
					}
				}
				
				RuleMark(y: .value("Hits", 100 * (1 - average)))
					.lineStyle(.init(lineWidth: 1, dash: [4, 2]))
					.annotation(position: .bottom) {
						if showAverageAnnotation {
							Text("Average: \(percentage)", comment: "Hit Distribution Stats: average HS%")
								.font(.caption.monospacedDigit())
								.foregroundStyle(.negative)
						}
					}
					.foregroundStyle(.negative)
			}
			.chartPlotStyle {
				$0.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
			}
			.chartXAxis(.hidden)
			.chartYAxis {
				AxisMarks(position: .trailing, values: [0, 50, 100]) { value in
					if let pct = value.as(Int.self) {
						AxisValueLabel {
							Text("\(pct)%")
								.font(.caption2.monospacedDigit())
								.foregroundStyle(.secondary)
						}
					}
				}
			}
			.chartForegroundStyleScale([
				HitRegionKey.legs: Color.valorantRed,
				HitRegionKey.body: Color.valorantBlue,
				HitRegionKey.head: Color.valorantSelf,
			])
			.onAppear {
				cachedSmoothed = computeSmoothed()
			}
			.task(id: smoothKey) {
				cachedSmoothed = computeSmoothed()
			}
		}
	}
}

@available(iOS 16.0, *)
extension HitDistributionView {
	init(statistics: Statistics) {
		let smoothingWindowSize = max(1, statistics.hitDistribution.byMatch.count / 5)
		self.init(
			statistics: statistics,
			smoothing: floor(log(CGFloat(smoothingWindowSize)) / log(smoothingLogBase))
		)
	}
	
	static func overview(statistics: Statistics, showAverageAnnotation: Bool = true) -> ChartOverTime? {
		.init(
			distribution: statistics.hitDistribution,
			smoothingWindowSize: max(1, statistics.hitDistribution.byMatch.count / 5),
			showAverageAnnotation: showAverageAnnotation
		)
	}
}

private let smoothingLogBase = 1.5

private struct FractionalTally {
	var headshots: Double = 0.0
	var bodyshots: Double = 0.0
	var legshots: Double = 0.0
	
	static func += (lhs: inout Self, rhs: Self) {
		lhs.headshots += rhs.headshots
		lhs.bodyshots += rhs.bodyshots
		lhs.legshots += rhs.legshots
	}
	
	static func += (lhs: inout Self, rhs: Statistics.HitDistribution.Tally) {
		lhs += rhs.normalized()
	}
	
	@available(iOS 16.0, *)
	func data() -> [(key: HitRegionKey, hits: Double)] {
		[ // order matters
			(.legs, legshots),
			(.body, bodyshots),
			(.head, headshots),
		]
	}
}

@available(iOS 16.0, *)
private enum HitRegionKey: Plottable {
	case legs, body, head
	
	init?(primitivePlottable: String) {
		switch primitivePlottable {
		case Self.legs.primitivePlottable: self = .legs
		case Self.body.primitivePlottable: self = .body
		case Self.head.primitivePlottable: self = .head
		default: return nil
		}
	}
	
	var primitivePlottable: String {
		switch self {
		case .legs:
			return String(localized: "Legs")
		case .body:
			return String(localized: "Body")
		case .head:
			return String(localized: "Head")
		}
	}
}
private extension Statistics.HitDistribution.Tally {
	func normalized() -> FractionalTally {
		.init(
			headshots: Double(headshots) / .init(total),
			bodyshots: Double(bodyshots) / .init(total),
			legshots: Double(legshots) / .init(total)
		)
	}
}

@available(iOS 16.0, *)
extension Match.ID: @retroactive Plottable {
	public var primitivePlottable: String {
		description
	}
	
	public init?(primitivePlottable: String) {
		self.init(primitivePlottable)
	}
}

#if DEBUG
@available(iOS 16.0, *)
struct HitDistributionView_Previews: PreviewProvider {
	static var previews: some View {
		HitDistributionView(statistics: PreviewData.statistics)
			.withToolbar()
		
		HitDistributionView(statistics: .init(userID: PreviewData.userID, matches: [PreviewData.singleMatch]))
			.withToolbar()
	}
}
#endif
