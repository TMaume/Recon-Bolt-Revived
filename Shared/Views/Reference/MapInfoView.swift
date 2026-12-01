import SwiftUI
import ValorantAPI
import CGeometry

struct MapInfoView: View {
	let map: MapInfo
	let magnificationScale = 3.0
	
	@State var fullscreenImages: AssetImageCollection?
	@State var isZoomedIn = false
	@State private var showCallouts = true
	
	@Environment(\.verticalSizeClass) private var verticalSizeClass
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		ScrollView {
			VStack(spacing: 16) {
				MapImage.splash(map.id)
					.frame(maxHeight: verticalSizeClass == .compact ? 300 : nil)
					.onTapGesture { fullscreenImages = [map.splash, map.listViewIcon] }
				
				if let coordinates = map.coordinates {
					Label(coordinates, systemImage: "location.north.circle")
						.font(.subheadline.weight(.medium))
						.foregroundStyle(.secondary)
						.monospacedDigit()
						.padding(.horizontal, 14)
						.padding(.vertical, 8)
						.background(Color.secondaryGroupedBackground, in: Capsule())
						.overlay {
							Capsule()
								.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.5)
						}
						.padding(.horizontal)
				}
				
				if map.displayIcon != nil {
					if let callouts = map.callouts, !callouts.isEmpty {
						Toggle(isOn: $showCallouts) {
							Label {
								Text("Show Callouts", comment: "Map Reference: toggle")
									.font(.subheadline.weight(.medium))
							} icon: {
								Image(systemName: "mappin.and.ellipse")
									.foregroundColor(.accentColor)
							}
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 10)
						.background(
							Color.secondaryGroupedBackground,
							in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
						)
						.cardStroke(AppRadius.card, colorScheme: colorScheme)
						.padding(.horizontal)
					}
					
					VStack(spacing: 8) {
						MagnifiableView(magnificationScale: magnificationScale) {
							MapImage.minimap(map.id)
								.overlay {
									if showCallouts {
										calloutsOverlay()
									}
								}
								.background(Material.ultraThin)
								.clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
						} onMagnifyToggle: { isZoomedIn = $0 }
							.zIndex(1)
							.frame(maxHeight: verticalSizeClass == .compact ? 300 : nil)
							.padding(.horizontal)
						
						Text("Tap or pinch to zoom", comment: "Map Reference: minimap zoom hint")
							.font(.caption)
							.foregroundStyle(.secondary)
					}
				} else {
					Text("No minimap available!", comment: "Map Reference")
						.foregroundColor(.secondary)
						.padding(.horizontal)
				}
			}
			.padding(.bottom, 20)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.lightbox(for: $fullscreenImages)
		.clipped()
		.navigationTitle(map.displayName)
		.navigationBarTitleDisplayMode(.inline)
	}
	
	@ViewBuilder
	func calloutsOverlay() -> some View {
		GeometryReader { geometry in
			let callouts = map.callouts ?? []
			ForEach(callouts.indexed(), id: \.index) { _, callout in
				Text(callout.fullName)
					.font(isZoomedIn ? .callout : .system(size: 8))
					.padding(.horizontal, isZoomedIn ? 6 : 4)
					.padding(.vertical, isZoomedIn ? 2 : 1)
					.background(.ultraThinMaterial, in: Capsule())
					.scaleEffect(isZoomedIn ? 1 / magnificationScale : 1)
					.position(map.convert(callout.point) * geometry.size)
			}
		}
	}
}

#if DEBUG
struct MapInfoView_Previews: PreviewProvider {
	static var previews: some View {
		MapInfoView(
			map: AssetManager.forPreviews.assets!.maps[.breeze]!
		)
		.withToolbar()
	}
}
#endif
