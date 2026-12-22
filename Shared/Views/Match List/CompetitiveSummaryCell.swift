import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI
import HandyOperators

struct CompetitiveSummaryCell: View {
	let summary: CareerSummary?
	var showThisActFooter: Bool = true
	
	@Environment(\.seasons) private var seasons
	@Environment(\.colorScheme) private var colorScheme
	
	private let artworkSize = 96.0
	private let primaryFont = Font.callout.weight(.semibold)
	private let secondaryFont = Font.caption
	
	var body: some View {
		TransparentNavigationLink {
			if let summary {
				CareerSummaryView(summary: summary)
			}
		} label: {
			VStack(spacing: 12) {
				HStack(alignment: .rankIcon, spacing: 12) {
					currentActInfo
						.frame(maxWidth: .infinity)
					
					if summary?.peakRank(seasons: seasons) != nil {
						Divider()
							.frame(height: 92)
					}
					
					peakInfo
						.frame(maxWidth: .infinity)
				}
				.overlay(alignment: .topTrailing) {
					Image(systemName: "chevron.right")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.tertiary)
						.padding(.trailing, 4)
						.padding(.top, 2)
						.opacity(summary == nil ? 0 : 1)
				}
				.frame(maxWidth: .infinity)
				
				if showThisActFooter,
				   let act = seasons?.currentAct(),
				   let info = summary?.competitiveInfo?.inSeason(act.id),
				   info.gameCount > 0 {
					Divider()
					let wr = Double(info.winCount) * Double(100) / Double(info.gameCount)
					HStack {
						Text("This Act")
							.foregroundStyle(.secondary)
						Spacer()
						Text(String(format: "%.1f%%", wr))
							.foregroundStyle(Color.valorantBlue)
							.fontWeight(.semibold)
						Text("\(info.winCount) / \(info.gameCount)")
							.foregroundStyle(.secondary)
					}
					.font(.caption.monospacedDigit())
				}
			}
			.padding(.vertical, 12)
			.padding(.horizontal, 8)
			.aligningListRowSeparator()
			.updatingGameConfig()
		}
		.disabled(summary == nil)
	}
	
	@ViewBuilder
	private var currentActInfo: some View {
		VStack(spacing: 4) {
			let act = seasons?.currentAct()
			let info = summary?.competitiveInfo?.inSeason(act?.id)
			let tierInfo = seasons?.tierInfo(number: info?.competitiveTier, in: act)
			
			SeasonLabel(season: act?.id)
				.font(secondaryFont)
			
			RankInfoView(summary: summary, size: artworkSize, lineWidth: 5, shouldFallBackOnPrevious: false)
				.alignmentGuide(.rankIcon) { $0[VerticalAlignment.center] }
			
			Group {
				if let tierInfo {
					Text(tierInfo.name)
						.font(primaryFont)
						.multilineTextAlignment(.center)
						.lineLimit(2)
						.minimumScaleFactor(0.85)
				} else {
					Text("Unknown Rank", comment: "Match List: should never appear unless assets are missing/outdated")
						.foregroundStyle(.secondary)
						.font(primaryFont)
						.multilineTextAlignment(.center)
				}
				
				Text("\(info?.adjustedRankedRating ?? 0) RR")
					.font(secondaryFont.monospacedDigit())
					.foregroundStyle(.secondary)
			}
			.placeholder(if: summary == nil)
			
			if let info, info.leaderboardRank > 0 {
				LeaderboardRankView(rank: info.leaderboardRank, tierInfo: tierInfo)
			}
		}
	}
	
	@ViewBuilder
	private var peakInfo: some View {
		if
			let peakRank = summary?.peakRank(seasons: seasons),
			let info = seasons?.tierInfo(peakRank)
		{
			VStack(spacing: 4) {
				SeasonLabel(season: peakRank.season)
					.font(secondaryFont)
				
				PeakRankIcon(
					peakRank: peakRank, tierInfo: info,
					size: artworkSize,
					borderOpacity: colorScheme == .dark ? 0.4 : 1 // it's very light, so this helps maintain the same contrast
				)
				
				VStack(spacing: 4) {
					Text(info.name)
						.font(primaryFont)
						.multilineTextAlignment(.center)
						.lineLimit(2)
						.minimumScaleFactor(0.85)
					Text("Lifetime Peak")
						.font(secondaryFont)
						.foregroundStyle(.secondary)
				}
			}
		}
	}
}

#if DEBUG
struct CompetitiveSummaryCell_Previews: PreviewProvider, PreviewProviderWithAssets {
	static func previews(assets: AssetCollection) -> some View {
		let act = assets.seasons.with(PreviewData.gameConfig).currentAct()!
		
		CompetitiveSummaryCell(summary: PreviewData.summary)
			.buttonStyle(.navigationLinkPreview)
			.previewLayout(.sizeThatFits)
			.previewDisplayName("Single Cell")
		
		List {
			Section {
				CompetitiveSummaryCell(summary: nil)
				
				CompetitiveSummaryCell(summary: PreviewData.summary <- {
					$0.competitiveInfo!.bySeason = $0.competitiveInfo!.bySeason!
						.filter { $0.key == act.id }
				})
			}
			
			Section {
				CompetitiveSummaryCell(summary: PreviewData.summary)
			}
			
			Section {
				CompetitiveSummaryCell(summary: PreviewData.summary <- {
					$0.competitiveInfo!.bySeason![act.id] = .init(
						seasonID: act.id,
						leaderboardRank: 152,
						competitiveTier: 27,
						rankedRating: 543
					)
				})
			}
			
			Section {
				CompetitiveSummaryCell(summary: PreviewData.summary <- {
					$0.competitiveInfo!.bySeason![act.id] = .init(seasonID: act.id, competitiveTier: 20, rankedRating: 32)
				})
			}
		}
		.withToolbar()
		.previewDisplayName("List")
	}
}
#endif
