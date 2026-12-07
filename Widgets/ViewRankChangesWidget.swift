import SwiftUI
import WidgetKit
import Intents
import ValorantAPI
import ReconBoltCore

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
		.supportedFamilies([.systemSmall, .systemMedium])
		.configurationDisplayName(Text("Rank Changes", comment: "Rank Changes Widget: title"))
		.description(Text("View your rank rating changes.", comment: "Rank Changes Widget: description"))
	}
}

struct RankChangesEntryView: TimelineEntryView {
	let entry: RankChangesEntryProvider.Entry
	
	@Environment(\.widgetFamily) private var widgetFamily
	
	private var isSmall: Bool { widgetFamily == .systemSmall }
	private var maxCount: Int { isSmall ? 10 : 20 }
	
	func ambientColor(for value: RankChangesInfo) -> Color? {
		let delta = netDelta(for: value.matches.matches)
		if delta > 0 { return .valorantPositive }
		if delta < 0 { return .valorantRed }
		return nil
	}
	
	func contents(for info: RankChangesInfo) -> some View {
		let ranked = Array(info.matches.matches.lazy.filter(\.isRanked).prefix(maxCount))
		let delta = ranked.reduce(0) { $0 + $1.ratingEarned }
		let wins = ranked.count { $0.ratingEarned > 0 }
		let losses = ranked.count { $0.ratingEarned < 0 }
		let deltaColor: Color = delta > 0 ? .valorantPositive : (delta < 0 ? .valorantRed : .secondary)
		let deltaText = delta > 0 ? "+\(delta) RR" : "\(delta) RR"
		
		return VStack(spacing: 8) {
			WidgetHeaderBar(icon: "chart.line.uptrend.xyaxis", title: "RR Trend", iconColor: deltaColor) {
				HStack(spacing: 4) {
					if !isSmall && (wins + losses) > 0 {
						WidgetBadgePill(text: "\(wins)W-\(losses)L", color: .secondary)
					}
					WidgetBadgePill(text: deltaText, color: deltaColor)
				}
			}
			
			WidgetInnerCard(radius: WidgetLayout.cardRadius) {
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
	
	private func netDelta(for matches: [CompetitiveUpdate]) -> Int {
		matches.lazy.filter(\.isRanked).prefix(maxCount).reduce(0) { $0 + $1.ratingEarned }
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
