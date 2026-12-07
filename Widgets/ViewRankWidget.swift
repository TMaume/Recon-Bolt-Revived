import SwiftUI
import WidgetKit
import Intents
import ValorantAPI
import HandyOperators
import ReconBoltCore

struct ViewRankWidget: Widget {
	var body: some WidgetConfiguration {
		IntentConfiguration(
			kind: WidgetKind.viewRank.rawValue,
			intent: ViewRankIntent.self,
			provider: RankEntryProvider()
		) { entry in
			RankEntryView(entry: entry)
				.reloadingOnTap(.viewRank)
		}
		.reconWidgetConfiguration()
		.supportedFamilies([.systemSmall, .systemMedium])
		.configurationDisplayName(Text("Rank", comment: "Rank Widget: title"))
		.description(Text("View your current and peak competitive rank.", comment: "Rank Widget: description"))
	}
}

struct RankEntryView: TimelineEntryView {
	var entry: RankEntryProvider.Entry
	
	@Environment(\.widgetFamily) private var widgetFamily
	@Environment(\.seasons) private var seasons
	@Environment(\.colorScheme) private var colorScheme
	
	private var isSmall: Bool { widgetFamily == .systemSmall }
	private var shouldShowActName: Bool { configuration.showActName != 0 }
	private var shouldShowRankName: Bool { configuration.showRankName != 0 }
	private var shouldShowRankRating: Bool { configuration.showRankRating != 0 }
	
	func ambientColor(for value: RankInfo) -> Color? {
		value.tierInfo?.backgroundColor?.opaque() ?? value.tierInfo?.color?.opaque()
	}
	
	func contents(for info: RankInfo) -> some View {
		let act = seasons?.currentAct()
		let tierTint = info.tierInfo?.backgroundColor?.opaque() ?? info.tierInfo?.color?.opaque() ?? widgetAccent
		
		return VStack(spacing: 8) {
			WidgetHeaderBar(
				icon: "shield.lefthalf.filled",
				title: isSmall ? "Rank" : "Competitive Rank",
				iconColor: tierTint
			) {
				if shouldShowActName, let act {
					Text(act.name)
						.font(.system(size: 9.5, weight: .bold))
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
			}
			
			if isSmall {
				smallRankCard(info: info, act: act, tierTint: tierTint)
			} else {
				HStack(spacing: 8) {
					currentRankCard(info: info, act: act, tierTint: tierTint)
					peakRankCard(summary: info.summary)
				}
			}
		}
		.padding(isSmall ? WidgetLayout.outerPaddingSmall : WidgetLayout.outerPadding)
	}
	
	private func smallRankCard(info: RankInfo, act: Act?, tierTint: Color) -> some View {
		WidgetInnerCard(radius: WidgetLayout.cardRadius, ambientTint: tierTint) {
			VStack(spacing: 6) {
				RankInfoView(
					summary: info.summary,
					size: 62,
					lineWidth: 4.5,
					shouldFallBackOnPrevious: true
				)
				
				VStack(spacing: 2) {
					if shouldShowRankName, let rank = info.tierInfo {
						Text(rank.name)
							.font(.subheadline.weight(.bold))
							.foregroundStyle(.primary)
							.lineLimit(1)
							.minimumScaleFactor(0.75)
					}
					
					if shouldShowRankRating {
						ratingBadge(info: info, act: act, tint: tierTint)
					}
				}
			}
			.padding(.horizontal, 8)
			.padding(.vertical, 8)
			.frame(maxWidth: .infinity, maxHeight: .infinity)
		}
	}
	
	private func currentRankCard(info: RankInfo, act: Act?, tierTint: Color) -> some View {
		WidgetInnerCard(radius: WidgetLayout.compactRadius, ambientTint: tierTint) {
			VStack(spacing: 5) {
				RankInfoView(
					summary: info.summary,
					size: 56,
					lineWidth: 4.0,
					shouldFallBackOnPrevious: false
				)
				
				if shouldShowRankName, let rank = info.tierInfo {
					Text(rank.name)
						.font(.caption.weight(.bold))
						.foregroundStyle(.primary)
						.lineLimit(1)
						.minimumScaleFactor(0.75)
				}
				
				if shouldShowRankRating {
					ratingBadge(info: info, act: act, tint: tierTint)
				}
			}
			.padding(8)
			.frame(maxWidth: .infinity, maxHeight: .infinity)
		}
	}
	
	@ViewBuilder
	private func peakRankCard(summary: CareerSummary) -> some View {
		if let seasons,
		   let peakRank = summary.peakRank(seasons: seasons),
		   let peakInfo = seasons.tierInfo(peakRank) {
			let peakTint = peakInfo.backgroundColor?.opaque() ?? peakInfo.color?.opaque() ?? .valorantGold
			WidgetInnerCard(radius: WidgetLayout.compactRadius, ambientTint: peakTint) {
				VStack(spacing: 5) {
					PeakRankIcon(
						peakRank: peakRank,
						tierInfo: peakInfo,
						size: 56,
						borderOpacity: 0.75,
						borderBlendMode: colorScheme == .dark ? .plusLighter : .normal
					)
					
					if shouldShowRankName {
						Text(peakInfo.name)
							.font(.caption.weight(.bold))
							.foregroundStyle(.primary)
							.lineLimit(1)
							.minimumScaleFactor(0.75)
					}
					
					if shouldShowRankRating {
						HStack(spacing: 4) {
							Text("Peak")
								.font(.system(size: 9, weight: .bold))
								.textCase(.uppercase)
							SeasonLabel(season: peakRank.season)
								.font(.system(size: 9.5, weight: .semibold))
						}
						.foregroundStyle(.secondary)
						.lineLimit(1)
					}
				}
				.padding(8)
				.frame(maxWidth: .infinity, maxHeight: .infinity)
			}
		}
	}
	
	@ViewBuilder
	private func ratingBadge(info: RankInfo, act: Act?, tint: Color) -> some View {
		let current = info.summary.competitiveInfo?.inSeason(act?.id)
		let label: String = {
			if let current, current.leaderboardRank > 0 {
				return "#\(current.leaderboardRank)"
			}
			return "\(info.rankedRating) RR"
		}()
		WidgetBadgePill(text: label, color: tint)
	}
}

#if DEBUG
struct ViewRankWidget_Previews: PreviewProvider {
	static var previews: some View {
		let view = RankEntryView(entry: .mocked(error: FakeError.blankPreview))
		Group {
			view.previewContext(WidgetPreviewContext(family: .systemSmall))
				.previewDisplayName("Small")
			view.previewContext(WidgetPreviewContext(family: .systemMedium))
				.previewDisplayName("Medium")
		}
	}
}
#endif
