import ReconBoltWidgetCore
import SwiftUI

struct MapListView: View {
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		AssetsUnwrappingView { assets in
			let maps = assets.maps.values.sorted(on: \.displayName)
			
			ScrollView {
				LazyVStack(spacing: 12) {
					ForEach(maps) { map in
						NavigationLink(destination: MapInfoView(map: map)) {
							MapCell(map: map, colorScheme: colorScheme)
						}
						.buttonStyle(.reconCardPress)
					}
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 12)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
		}
		.navigationTitle("Maps")
	}
	
	struct MapCell: View {
		let map: MapInfo
		let colorScheme: ColorScheme
		
		private let cardHeight: CGFloat = 138
		
		var body: some View {
			let calloutCount = map.callouts?.count ?? 0
			
			ZStack(alignment: .bottomLeading) {
				Color.secondaryGroupedBackground
					.frame(height: cardHeight)
					.frame(maxWidth: .infinity)
					.overlay {
						map.splash.view(bucket: .medium)
							.scaledToFill()
					}
					.clipped()
				
				LinearGradient(
					colors: [.black.opacity(Double(0.08)), .black.opacity(Double(0.28)), .black.opacity(Double(0.84))],
					startPoint: .top,
					endPoint: .bottom
				)
				
				HStack(alignment: .bottom, spacing: 8) {
					VStack(alignment: .leading, spacing: 2) {
						Text(map.displayName)
							.font(.title2.weight(.heavy))
							.foregroundStyle(.white)
						
						if let coordinates = map.coordinates, !coordinates.isEmpty {
							Text(coordinates)
								.font(.caption.monospacedDigit())
								.foregroundStyle(.white.opacity(Double(0.78)))
								.lineLimit(1)
						}
					}
					
					Spacer(minLength: 8)
					
					Image(systemName: "chevron.right")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.white.opacity(Double(0.8)))
				}
				.padding(.horizontal, 14)
				.padding(.vertical, 12)
			}
			.overlay(alignment: .topTrailing) {
				if calloutCount > 0 {
					Text("\(calloutCount) callouts", comment: "Map Reference: callout count badge")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.white)
						.monospacedDigit()
						.padding(.horizontal, 10)
						.padding(.vertical, 5)
						.background(.black.opacity(Double(0.48)), in: Capsule())
						.overlay {
							Capsule()
								.strokeBorder(.white.opacity(Double(0.24)), lineWidth: 0.75)
						}
						.padding(12)
				}
			}
			.frame(height: cardHeight)
			.clipShape(RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
			.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
}

#if DEBUG
struct MapListView_Previews: PreviewProvider {
	static var previews: some View {
		MapListView()
			.withToolbar()
	}
}
#endif
