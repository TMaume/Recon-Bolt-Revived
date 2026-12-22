import SwiftUI
import WidgetKit
import Intents
import ValorantAPI
import HandyOperators
import ReconBoltWidgetCore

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
		.supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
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
	
	@ViewBuilder
	func contents(for info: RankInfo) -> some View {
		let act = seasons?.currentAct()
		let tierTint = info.tierInfo?.backgroundColor?.opaque() ?? info.tierInfo?.color?.opaque() ?? widgetAccent
		
		switch widgetFamily {
		case .accessoryCircular:
			accessoryCircularContent(info: info, act: act)
		case .accessoryRectangular:
			accessoryRectangularContent(info: info, act: act)
		case .accessoryInline:
			accessoryInlineContent(info: info, act: act)
		default:
			VStack(spacing: 8) {
				WidgetHeaderBar(
					icon: "shield.lefthalf.filled",
					title: isSmall ? "Rank" : "Competitive Rank"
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
	}
	
	private func smallRankCard(info: RankInfo, act: Act?, tierTint: Color) -> some View {
		WidgetInnerCard(radius: WidgetLayout.cardRadius, ambientTint: widgetAccent) {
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
		WidgetInnerCard(radius: WidgetLayout.compactRadius, ambientTint: widgetAccent) {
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
	
	private func rankRatingLabel(info: RankInfo, act: Act?) -> String {
		let current = info.summary.competitiveInfo?.inSeason(act?.id)
		if let current, current.leaderboardRank > 0 {
			return "#\(current.leaderboardRank)"
		}
		return "\(info.rankedRating) RR"
	}
	
	private func accessoryCircularContent(info: RankInfo, act: Act?) -> some View {
		let current = info.summary.competitiveInfo?.inSeason(act?.id)
		let isLeaderboard = (current?.leaderboardRank ?? 0) > 0
		let progress = isLeaderboard ? Double(1) : Double(min(100, max(0, info.rankedRating))) / Double(100)
		let centerText = isLeaderboard ? "#\(current!.leaderboardRank)" : "\(info.rankedRating)"
		let bottomLabel = isLeaderboard ? "TOP" : "RR"
		
		return Gauge(value: progress, in: Double(0)...Double(1)) {
			Text(bottomLabel)
		} currentValueLabel: {
			Text(centerText)
				.font(.system(size: 13, weight: .bold, design: .rounded))
				.monospacedDigit()
				.minimumScaleFactor(0.65)
		}
		.gaugeStyle(.accessoryCircular)
	}
	
	private func accessoryRectangularContent(info: RankInfo, act: Act?) -> some View {
		let rankName = info.tierInfo?.name ?? "Unranked"
		let ratingText = rankRatingLabel(info: info, act: act)
		let progress = Double(min(100, max(0, info.rankedRating))) / Double(100)
		
		return VStack(alignment: .leading, spacing: 3) {
			HStack(spacing: 4) {
				Image(systemName: "shield.lefthalf.filled")
					.font(.caption2.weight(.bold))
				Text(rankName)
					.font(.caption.weight(.bold))
					.lineLimit(1)
					.minimumScaleFactor(0.75)
				Spacer(minLength: 4)
				if shouldShowRankRating {
					Text(ratingText)
						.font(.caption2.weight(.heavy).monospacedDigit())
						.lineLimit(1)
						.fixedSize(horizontal: true, vertical: false)
				}
			}
			
			ProgressView(value: progress, total: Double(1))
			
			if let seasons,
			   let peakRank = info.summary.peakRank(seasons: seasons),
			   let peakInfo = seasons.tierInfo(peakRank) {
				Text("Peak: \(peakInfo.name)")
					.font(.caption2)
					.foregroundStyle(.secondary)
					.lineLimit(1)
					.minimumScaleFactor(0.8)
			} else if let act {
				Text(act.name)
					.font(.caption2)
					.foregroundStyle(.secondary)
					.lineLimit(1)
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
	
	private func accessoryInlineContent(info: RankInfo, act: Act?) -> some View {
		let rankName = info.tierInfo?.name ?? "Unranked"
		let ratingText = rankRatingLabel(info: info, act: act)
		return Label("\(rankName) · \(ratingText)", systemImage: "shield.lefthalf.filled")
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
