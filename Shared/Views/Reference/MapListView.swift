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
						.buttonStyle(.tactileRow)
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
		
		private let cardHeight: CGFloat = 92
		
		var body: some View {
			let calloutCount = map.callouts?.count ?? 0
			
			ZStack(alignment: .bottomLeading) {
				Color.secondaryGroupedBackground
					.frame(height: cardHeight)
					.frame(maxWidth: .infinity)
					.overlay {
						map.splash.view(bucket: .banner)
							.scaledToFill()
					}
					.clipped()
				
				LinearGradient(
					colors: [.black.opacity(0.12), .black.opacity(0.76)],
					startPoint: .top,
					endPoint: .bottom
				)
				
				HStack(alignment: .center, spacing: 8) {
					VStack(alignment: .leading, spacing: 2) {
						Text(map.displayName)
							.font(.title3.weight(.bold))
							.foregroundStyle(.white)
						
						if let coordinates = map.coordinates, !coordinates.isEmpty {
							Text(coordinates)
								.font(.caption)
								.foregroundStyle(.white.opacity(0.78))
								.monospacedDigit()
								.lineLimit(1)
						}
					}
					
					Spacer(minLength: 8)
					
					if calloutCount > 0 {
						Text("\(calloutCount) callouts", comment: "Map Reference: callout count badge")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.white)
							.monospacedDigit()
							.padding(.horizontal, 10)
							.padding(.vertical, 5)
							.background(.black.opacity(0.45), in: Capsule())
							.overlay {
								Capsule()
									.strokeBorder(.white.opacity(0.22), lineWidth: 0.5)
							}
					}
					
					Image(systemName: "chevron.right")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.white.opacity(0.75))
				}
				.padding(.horizontal, 14)
				.padding(.vertical, 12)
			}
			.frame(height: cardHeight)
			.clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
			.cardStroke(AppRadius.card, colorScheme: colorScheme)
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
