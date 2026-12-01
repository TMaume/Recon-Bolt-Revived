import SwiftUI
import ValorantAPI

struct StatisticsContainer: View {
	var user: User
	var matchList: MatchList
	
	@Environment(\.ownsProVersion) private var ownsProVersion
	@Environment(\.deepLink) private var deepLink
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		if #available(iOS 16.0, *) {
			if ownsProVersion {
				StatisticsView(user: user, matchList: matchList)
			} else {
				ZStack {
					Color.groupedBackground.ignoresSafeArea()
					
					VStack(spacing: 14) {
						Image(systemName: "chart.bar.xaxis")
							.font(.largeTitle)
							.foregroundStyle(Color.accentColor)
						
						Text("Statistics not available!", comment: "Statistics Pro purchase prompt")
							.multilineTextAlignment(.center)
							.font(.title2.weight(.bold))
						
						Text("Statistics require \(Text("Recon Bolt Pro").fontWeight(.medium)), a one-time purchase including a variety of features. Want to give them a look?", comment: "Statistics Pro purchase prompt: 'Recon Bolt Pro' is inserted in the placeholder with a bolder font.")
							.font(.subheadline)
							.foregroundStyle(.secondary)
							.multilineTextAlignment(.center)
						
						Button {
							deepLink(.storefront)
						} label: {
							HStack(spacing: 6) {
								Text("View Store in Settings", comment: "Statistics Pro purchase prompt: button")
								Image(systemName: "chevron.forward")
							}
							.frame(maxWidth: .infinity)
						}
						.buttonStyle(.borderedProminent)
						.controlSize(.large)
						.fontWeight(.semibold)
						.padding(.top, 4)
					}
					.padding(22)
					.frame(maxWidth: 420)
					.background(
						Color.secondaryGroupedBackground,
						in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
					)
					.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
					.padding(20)
				}
				.navigationTitle("Statistics")
			}
		} else {
			ZStack {
				Color.groupedBackground.ignoresSafeArea()
				
				VStack(spacing: 8) {
					Text("Statistics not available!", comment: "Statistics error for iOS <16")
						.font(.title3.weight(.bold))
					Text("This feature requires iOS 16 or newer.", comment: "Statistics error for iOS <16")
						.font(.subheadline)
						.foregroundStyle(.secondary)
				}
				.padding(22)
				.frame(maxWidth: 420)
				.background(
					Color.secondaryGroupedBackground,
					in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
				)
				.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
				.padding(20)
			}
			.navigationTitle("Statistics")
		}
	}
}

#if DEBUG
@available(iOS 16.0, *)
struct StatisticsViewWrapper_Previews: PreviewProvider {
	static var previews: some View {
		StatisticsContainer(user: PreviewData.user, matchList: PreviewData.matchList)
			.withToolbar()
			.previewDisplayName("Container")
	}
}
#endif
