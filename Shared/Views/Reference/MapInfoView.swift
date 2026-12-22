import ReconBoltWidgetCore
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
			VStack(alignment: .leading, spacing: 18) {
				heroCard
				
				if map.displayIcon != nil {
					VStack(alignment: .leading, spacing: 10) {
						ReconSectionHeader("Tactical Minimap", systemImage: "map.fill") {
							if let count = map.callouts?.count, count > 0 {
								Text("\(count) callouts")
									.font(.caption.weight(.bold).monospacedDigit())
									.foregroundStyle(.secondary)
							}
						}
						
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
							.padding(.horizontal, 14)
							.padding(.vertical, 10)
							.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
						}
						
						VStack(spacing: 8) {
							MagnifiableView(magnificationScale: magnificationScale) {
								MapImage.minimap(map.id)
									.overlay {
										if showCallouts {
											calloutsOverlay()
										}
									}
									.padding(10)
									.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
									.clipShape(RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
							} onMagnifyToggle: { isZoomedIn = $0 }
								.zIndex(1)
								.frame(maxHeight: verticalSizeClass == .compact ? 300 : nil)
							
							Text("Tap or pinch to zoom", comment: "Map Reference: minimap zoom hint")
								.font(.caption)
								.foregroundStyle(.secondary)
								.frame(maxWidth: .infinity, alignment: .center)
						}
					}
				} else {
					VStack(spacing: 8) {
						Image(systemName: "map.fill")
							.font(.title2)
							.foregroundStyle(.secondary)
						Text("No minimap available!", comment: "Map Reference")
							.font(.subheadline.weight(.medium))
							.foregroundStyle(.secondary)
					}
					.frame(maxWidth: .infinity)
					.padding(24)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.lightbox(for: $fullscreenImages)
		.clipped()
		.navigationTitle(map.displayName)
		.navigationBarTitleDisplayMode(.inline)
	}
	
	private var heroCard: some View {
		let shape = RoundedRectangle(cornerRadius: AppRadius.hero, style: .continuous)
		return MapImage.splash(map.id)
			.aspectRatio(16 / 9, contentMode: .fill)
			.frame(maxWidth: .infinity, maxHeight: verticalSizeClass == .compact ? 260 : 220)
			.clipped()
			.overlay {
				LinearGradient(
					colors: [.clear, .black.opacity(Double(0.25)), .black.opacity(Double(0.86))],
					startPoint: .top,
					endPoint: .bottom
				)
			}
			.overlay(alignment: .topTrailing) {
				HStack(spacing: 6) {
					if let tactical = map.tacticalDescription, !tactical.isEmpty {
						Text(tactical)
							.font(.caption2.weight(.bold))
							.foregroundStyle(.white)
							.padding(.horizontal, 9)
							.padding(.vertical, 4)
							.background(.black.opacity(Double(0.45)), in: Capsule())
					}
					
					Image(systemName: "arrow.up.left.and.arrow.down.right")
						.font(.caption.weight(.bold))
						.foregroundStyle(.white)
						.padding(7)
						.background(.black.opacity(Double(0.45)), in: Circle())
				}
				.padding(12)
			}
			.overlay(alignment: .bottomLeading) {
				VStack(alignment: .leading, spacing: 3) {
					Text(map.displayName)
						.font(.title2.weight(.heavy))
						.foregroundStyle(.white)
					
					if let coordinates = map.coordinates, !coordinates.isEmpty {
						Label(coordinates, systemImage: "location.north.circle")
							.font(.caption.weight(.medium).monospacedDigit())
							.foregroundStyle(.white.opacity(Double(0.82)))
					}
				}
				.padding(14)
			}
			.clipShape(shape)
			.cardStroke(AppRadius.hero, colorScheme: colorScheme)
			.shadow(
				color: colorScheme == .light ? .black.opacity(Double(0.10)) : .clear,
				radius: 10, x: 0, y: 4
			)
			.contentShape(shape)
			.onTapGesture { fullscreenImages = [map.splash, map.listViewIcon] }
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
