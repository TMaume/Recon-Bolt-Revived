import SwiftUI
import ValorantAPI

public struct SeasonLabel: View {
	public let season: Act.ID?
	
	@Environment(\.assets) private var assets
	
	public init(season: Act.ID?) {
		self.season = season
	}
	
	public var body: some View {
		if let season, let act = assets?.seasons.acts[season] {
			HStack(spacing: 4) {
				if let episode = act.episode {
					let shortEpisode = episode.name
						.replacingOccurrences(of: "EPISODE", with: "EP", options: .caseInsensitive)
						.replacingOccurrences(of: "SEASON 20", with: "V", options: .caseInsensitive)
						.replacingOccurrences(of: "SEASON ", with: "V", options: .caseInsensitive)
					Text(shortEpisode)
						.fontWeight(.medium)
					Text("//")
						.foregroundStyle(.tertiary)
				}
				Text(act.name)
			}
			.foregroundStyle(.secondary)
			.lineLimit(1)
			.minimumScaleFactor(0.8)
		}
	}
}

public struct PeakRankIcon: View {
	public var peakRank: RankSnapshot
	public var tierInfo: CompetitiveTier
	public var size: CGFloat
	public var borderOpacity: CGFloat = 1
	public var borderBlendMode: BlendMode = .normal
	
	@Environment(\.assets) private var assets
	
	public init(
		peakRank: RankSnapshot,
		tierInfo: CompetitiveTier,
		size: CGFloat,
		borderOpacity: CGFloat = 1,
		borderBlendMode: BlendMode = .normal
	) {
		self.peakRank = peakRank
		self.tierInfo = tierInfo
		self.size = size
		self.borderOpacity = borderOpacity
		self.borderBlendMode = borderBlendMode
	}
	
	public var body: some View {
		ZStack {
			// this border helps add some padding to the rank triangle to justify showing it at a smaller size, hiding the low resolution
			assets?.seasons.acts[peakRank.season]?
				.borders.last?.fullImage.view(bucket: size <= 64 ? .icon : .widgetCard)
				.opacity(borderOpacity)
				.blendMode(borderBlendMode)
			
			let triangle = tierInfo.rankTriangleUpwards?.view(shouldLoadImmediately: true)
				.scaleEffect(0.65, anchor: .init(x: 0.5, y: 0.5)) // visually tweaked to look just right
				.alignmentGuide(.rankIcon) { $0[VerticalAlignment.center] }
			if size > 48 {
				triangle
					.shadow(color: .black.opacity(Double(0.2)), radius: 4, x: 0, y: 4)
			} else {
				triangle
			}
		}
		.frame(width: size, height: size)
	}
}

public extension VerticalAlignment {
	static let rankIcon = Self(NewID.self)
	
	private enum NewID: AlignmentID {
		static func defaultValue(in context: ViewDimensions) -> CGFloat {
			context.height / 2
		}
	}
}
