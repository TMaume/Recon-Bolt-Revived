import ReconBoltWidgetCore
import SwiftUI

struct LeaderboardRankView: View {
	var rank: Int
	var tierInfo: CompetitiveTier?
	
	var body: some View {
		let baseColor = tierInfo?.backgroundColor ?? .gray
		
		Text("Rank \(rank)")
			.font(.callout.weight(.semibold).monospacedDigit())
			.foregroundStyle(.white)
			.padding(.horizontal, 10)
			.padding(.vertical, 4)
			.background {
				Capsule()
					.fill(
						LinearGradient(
							colors: [
								baseColor.darkened(strength: 0.2),
								baseColor.darkened(strength: 0.38),
							],
							startPoint: .top,
							endPoint: .bottom
						)
					)
			}
			.overlay {
				Capsule()
					.strokeBorder(.white.opacity(Double(0.25)), lineWidth: 0.75)
			}
			.fixedSize()
	}
}

#if DEBUG
struct LeaderboardRankView_Previews: PreviewProviderWithAssets {
	static func previews(assets: AssetCollection) -> some View {
		let act = assets.seasons.with(PreviewData.gameConfig).currentAct()!
		let ranks = assets.seasons.competitiveTiers[act.competitiveTiers]!
		let distinctlyColoredTiers = ranks.tiers.values
			.filter { $0.number % 3 == 0 }
			.sorted(on: \.number)
		
		VStack {
			LeaderboardRankView(rank: 69420)
			ForEach(distinctlyColoredTiers, id: \.number) { tier in
				LeaderboardRankView(rank: tier.number, tierInfo: tier)
			}
		}
		.padding()
		.previewLayout(.sizeThatFits)
	}
}
#endif
