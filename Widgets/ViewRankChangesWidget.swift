import SwiftUI
import WidgetKit
import Intents
import ValorantAPI
import ReconBoltWidgetCore

struct ViewRankChangesWidget: Widget {
	var body: some WidgetConfiguration {
		IntentConfiguration(
			kind: WidgetKind.viewRankChanges.rawValue,
			intent: ViewRankChangesIntent.self,
			provider: RankChangesEntryProvider()
		) { entry in
			RankChangesEntryView(entry: entry)
				.reloadingOnTap(.viewRankChanges)
		}
		.reconWidgetConfiguration()
		.supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
		.configurationDisplayName(Text("Rank Changes", comment: "Rank Changes Widget: title"))
		.description(Text("View your rank rating changes.", comment: "Rank Changes Widget: description"))
	}
}

struct RankChangesEntryView: TimelineEntryView {
	let entry: RankChangesEntryProvider.Entry
	
	@Environment(\.widgetFamily) private var widgetFamily
	
	private var isSmall: Bool { widgetFamily == .systemSmall }
	private var maxCount: Int { isSmall ? 10 : 20 }
	
	@ViewBuilder
	func contents(for info: RankChangesInfo) -> some View {
		let ranked = Array(info.matches.matches.lazy.filter(\.isRanked).prefix(maxCount))
		let delta = ranked.reduce(0) { $0 + $1.ratingEarned }
		let wins = ranked.count { $0.ratingEarned > 0 }
		let losses = ranked.count { $0.ratingEarned < 0 }
		let deltaColor: Color = delta > 0 ? .valorantPositive : (delta < 0 ? .valorantRed : .secondary)
		let deltaText = delta > 0 ? "+\(delta) RR" : "\(delta) RR"
		
		switch widgetFamily {
		case .accessoryInline:
			Label("RR \(deltaText) (\(wins)W–\(losses)L)", systemImage: "chart.line.uptrend.xyaxis")
		case .accessoryRectangular:
			accessoryRectangularContent(ranked: ranked, wins: wins, losses: losses, deltaText: deltaText)
		default:
			VStack(spacing: 8) {
				WidgetHeaderBar(icon: "chart.line.uptrend.xyaxis", title: "RR Trend") {
					HStack(spacing: 4) {
						if !isSmall && (wins + losses) > 0 {
							WidgetBadgePill(text: "\(wins)W-\(losses)L", color: .secondary)
						}
						WidgetBadgePill(text: deltaText, color: deltaColor)
					}
				}
				
				WidgetInnerCard(radius: WidgetLayout.cardRadius, ambientTint: widgetAccent) {
					RankRatingChart(
						matches: info.matches.matches,
						maxCount: maxCount,
						isWidgetMode: true
					)
				}
				.frame(maxWidth: .infinity, maxHeight: .infinity)
			}
			.padding(isSmall ? WidgetLayout.outerPaddingSmall : WidgetLayout.outerPadding)
		}
	}
	
	private func accessoryRectangularContent(
		ranked: [CompetitiveUpdate],
		wins: Int,
		losses: Int,
		deltaText: String
	) -> some View {
		let recent = ranked.prefix(4).map { update -> String in
			let v = update.ratingEarned
			return v > 0 ? "+\(v)" : "\(v)"
		}.joined(separator: " · ")
		
		return VStack(alignment: .leading, spacing: 2) {
			HStack(spacing: 4) {
				Image(systemName: "chart.line.uptrend.xyaxis")
					.font(.caption2.weight(.bold))
				Text("RR TREND")
					.font(.caption2.weight(.heavy))
				Spacer(minLength: 2)
				Text(deltaText)
					.font(.caption2.weight(.heavy).monospacedDigit())
					.fixedSize(horizontal: true, vertical: false)
			}
			if ranked.isEmpty {
				Text("No recent ranked matches")
					.font(.caption2)
					.foregroundStyle(.secondary)
			} else {
				Text("\(wins)W–\(losses)L · Last \(ranked.count) games")
					.font(.caption2.monospacedDigit())
					.lineLimit(1)
					.minimumScaleFactor(0.8)
				Text(recent)
					.font(.caption2.monospacedDigit())
					.foregroundStyle(.secondary)
					.lineLimit(1)
					.minimumScaleFactor(0.75)
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}

#if DEBUG
struct ViewRankChangesWidget_Previews: PreviewProvider {
	static var previews: some View {
		let view = RankChangesEntryView(entry: .mocked(
			value: .init(matches: MatchList(userID: User.ID(), matches: []))
		))
		Group {
			view.previewContext(WidgetPreviewContext(family: .systemSmall))
				.previewDisplayName("Small")
			view.previewContext(WidgetPreviewContext(family: .systemMedium))
				.previewDisplayName("Medium")
		}
	}
}
#endif
