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
	
	public var unit: CGFloat { size / 32 }
	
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
	public func tierIcon(info: CompetitiveTier?) -> some View {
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
	public func progressView(for tierInfo: CompetitiveTier?, rankedRating: Int) -> some View {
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
	public func peakRankIcon(using info: CompetitiveTier) -> some View {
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
