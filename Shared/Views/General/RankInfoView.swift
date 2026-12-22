import SwiftUI
import WidgetKit
import ValorantAPI
import HandyOperators

public struct RankInfoView: View {
	public let summary: CareerSummary?
	public var dataOverride: CareerSummary.SeasonInfo?
	
	public var size = 64.0
	public var lineWidth = 4.0
	public var shouldShowProgress = true
	public var shouldFadeUnranked = false
	public var shouldFallBackOnPrevious = true
	
	public init(
		summary: CareerSummary?,
		dataOverride: CareerSummary.SeasonInfo? = nil,
		size: Double = 64.0,
		lineWidth: Double = 4.0,
		shouldShowProgress: Bool = true,
		shouldFadeUnranked: Bool = false,
		shouldFallBackOnPrevious: Bool = true
	) {
		self.summary = summary
		self.dataOverride = dataOverride
		self.size = size
		self.lineWidth = lineWidth
		self.shouldShowProgress = shouldShowProgress
		self.shouldFadeUnranked = shouldFadeUnranked
		self.shouldFallBackOnPrevious = shouldFallBackOnPrevious
	}
	
	var unit: CGFloat { size / 32 }
	
	@Environment(\.seasons) private var seasons
	@Environment(\.widgetRenderingMode) private var widgetRenderingMode
	
	public var body: some View {
		ZStack {
			if let summary {
				let act = seasons?.currentAct()
				let info = summary.competitiveInfo?.inSeason(act?.id)
				let tier = info?.competitiveTier ?? 0
				let tierInfo = seasons?.tierInfo(number: tier, in: act)
				
				if shouldShowProgress {
					progressView(for: tierInfo, rankedRating: info?.adjustedRankedRating ?? 0)
				}
				
				ZStack {
					if
						tier == 0,
						shouldFallBackOnPrevious,
						let peakRankInfo = summary.peakRankInfo(seasons: seasons)
					{
						peakRankIcon(using: peakRankInfo)
					} else {
						tierIcon(info: tierInfo)
					}
				}
				.scaleEffect(shouldShowProgress ? 0.7 : 1)
			} else if let info = dataOverride {
				let tierInfo = seasons?.tierInfo(number: info.competitiveTier, in: info.seasonID)
				
				if shouldShowProgress {
					progressView(for: tierInfo, rankedRating: info.adjustedRankedRating)
				}
				
				tierIcon(info: tierInfo)
					.scaleEffect(shouldShowProgress ? 0.7 : 1)
			} else {
				let thickerWidth = lineWidth * 1.5
				
				ZStack {
					Circle().foregroundColor(.primary.opacity(Double(0.08)))
					Circle().strokeBorder(.primary.opacity(Double(0.14)), lineWidth: 1)
				}
				.padding(-0.5 * thickerWidth)
			}
		}
		.padding(lineWidth)
		.frame(width: size, height: size)
	}
	
	@ViewBuilder
	func tierIcon(info: CompetitiveTier?) -> some View {
		let base = CompetitiveTierImage(tierInfo: info)
			.opacity(shouldFadeUnranked && info?.number == 0 ? Double(0.5) : 1)
		if size > 48 {
			base
				.shadow(color: .white.opacity(Double(0.35)), radius: max(0.5, unit * 0.75))
				.shadow(color: .black.opacity(Double(0.2)), radius: 2 * unit, x: 0, y: 2 * unit)
		} else {
			base
		}
	}
	
	private static let darkening: CGFloat = 0.25
	
	@ViewBuilder
	func progressView(for tierInfo: CompetitiveTier?, rankedRating: Int) -> some View {
		CircularProgressView(lineWidth: lineWidth) {
			CircularProgressLayer(
				end: CGFloat(rankedRating) / 100,
				shouldKnockOutSurroundings: true,
				color: .white, opacity: 0.5, blendMode: .plusLighter
			)
		} base: {
			Color.white.opacity(Self.darkening).blendMode(.plusLighter)
		} background: {
			if RuntimeEnvironment.isWidgetExtension && widgetRenderingMode == .accented {
				Color.white.opacity(Double(0.10))
			} else {
				Self.darkenedBackground(for: tierInfo)
			}
		}
	}
	
	public static func darkenedBackground(for tierInfo: CompetitiveTier?) -> some View {
		ZStack {
			tierInfo?.backgroundColor
			Color.black.opacity(darkening).blendMode(.plusDarker)
		}
	}
	
	@ViewBuilder
	func peakRankIcon(using info: CompetitiveTier) -> some View {
		// perceptual centering
		VStack {
			info.rankTriangleUpwards?.view(shouldLoadImmediately: true)
			Spacer(minLength: 0)
		}
		.aspectRatio(shouldShowProgress ? 0.85 : 1.0, contentMode: .fit)
		.shadow(color: .black.opacity(Double(0.2)), radius: 2 * unit, x: 0, y: 2 * unit)
		.overlay {
			VStack {
				Spacer(minLength: 0)
				Image(systemName: "clock")
					.resizable()
					.aspectRatio(contentMode: .fit)
			}
			.aspectRatio(0.33, contentMode: .fit) // align with the bottom of the triangle (when there's no progress shown)
			.font(.body.bold())
			.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
			.foregroundColor(.white)
			.shadow(color: .black.opacity(Double(0.5)), radius: 2 * unit, x: 0, y: 1 * unit)
		}
	}
}

#if DEBUG
@available(iOS 16.0, *)
struct RankInfoView_Previews: PreviewProvider, PreviewProviderWithAssets {
	static func previews(assets: AssetCollection) -> some View {
		let act = assets.seasons.with(PreviewData.gameConfig).currentAct()!
		let def = CareerSummary.SeasonInfo(seasonID: act.id)
		let ranks = assets.seasons.tiers(in: act)
		
		func summary(forTier tier: Int) -> CareerSummary {
			PreviewData.summary <- {
				$0.competitiveInfo!.bySeason![act.id, default: def]
					.competitiveTier = tier
			}
		}
		
		let basicSummary = summary(forTier: 19) <- {
			$0.competitiveInfo!.bySeason![act.id]!.rankedRating = 69
		}
		
		// compiler took ages to type check this so i broke it up </3
		
		@ViewBuilder
		func edgeCases() -> some View {
			RankInfoView(summary: basicSummary, shouldShowProgress: false)
			RankInfoView(summary: basicSummary <- { $0.infoByQueue = [:] })
			RankInfoView(summary: summary(forTier: 0), shouldFallBackOnPrevious: false)
			RankInfoView(summary: summary(forTier: 0), shouldFallBackOnPrevious: true)
			RankInfoView(summary: basicSummary)
			RankInfoView(summary: nil)
			
			Group {
				RankInfoView(summary: summary(forTier: 19), shouldShowProgress: false, shouldFallBackOnPrevious: true)
				RankInfoView(summary: summary(forTier: 0), shouldShowProgress: false, shouldFallBackOnPrevious: true)
			}
			.padding(.horizontal, 64)
			.background(Color.primary.opacity(Double(0.2)))
		}
		
		func differentSizes() -> some View {
			ForEach([32, 64, 96, 128] as [CGFloat], id: \.self) { (size: CGFloat) in
				HStack {
					RankInfoView(summary: basicSummary, size: size)
					RankInfoView(summary: basicSummary, size: size, shouldShowProgress: false)
					RankInfoView(summary: summary(forTier: 0), size: size, shouldShowProgress: false)
					RankInfoView(summary: summary(forTier: 0), size: size)
				}
				.background(Color.primary.opacity(Double(0.1)))
			}
		}
		
		func gridContents() -> some View {
			ForEach(ranks.tiers.values.map(\.number).sorted().chunks(ofCount: 3), id: \.self) { tiers in
				GridRow {
					ForEach(tiers, id: \.self) { tier in
						// this would be equivalent, but i want to test this overload too
						//RankInfoView(summary: summary(forTier: $0), shouldFallBackOnPrevious: false)
						RankInfoView(summary: nil, dataOverride: .init(
							seasonID: act.id,
							actRank: tier,
							competitiveTier: tier,
							rankedRating: 69
						))
						.gridCellColumns(tiers.count == 1 ? 3 : 1)
						.frame(height: 64)
					}
				}
			}
		}
		
		return Group {
			VStack {
				edgeCases()
			}
			.fixedSize(horizontal: false, vertical: true)
			.previewDisplayName("Edge Cases")
			
			VStack {
				differentSizes()
			}
			.previewDisplayName("Sizes")
			
			Grid(alignment: .center) {
				gridContents()
			}
			.padding()
			.frame(width: 250)
			.previewDisplayName("Grid")
		}
		.previewLayout(.sizeThatFits)
	}
}
#endif
