import SwiftUI
import ValorantAPI

struct SeasonLabel: View {
	let season: Act.ID?
	
	@Environment(\.assets) private var assets
	
	var body: some View {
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

struct PeakRankIcon: View {
	var peakRank: RankSnapshot
	var tierInfo: CompetitiveTier
	var size: CGFloat
	var borderOpacity: CGFloat = 1
	var borderBlendMode: BlendMode = .normal
	
	@Environment(\.assets) private var assets
	
	var body: some View {
		ZStack {
			// this border helps add some padding to the rank triangle to justify showing it at a smaller size, hiding the low resolution
			assets?.seasons.acts[peakRank.season]?
				.borders.last?.fullImage.view()
				.opacity(borderOpacity)
				.blendMode(borderBlendMode)
			
			let triangle = tierInfo.rankTriangleUpwards?.view(shouldLoadImmediately: true)
				.scaleEffect(0.65, anchor: .init(x: 0.5, y: 0.5)) // visually tweaked to look just right
				.alignmentGuide(.rankIcon) { $0[VerticalAlignment.center] }
			if size > 48 {
				triangle
					.shadow(color: .black.opacity(0.2), radius: 4, x: 0, y: 4)
			} else {
				triangle
			}
		}
		.frame(width: size, height: size)
	}
}

extension VerticalAlignment {
	static let rankIcon = Self(NewID.self)
	
	private enum NewID: AlignmentID {
		static func defaultValue(in context: ViewDimensions) -> CGFloat {
			context.height / 2
		}
	}
}
