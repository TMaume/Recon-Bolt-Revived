import ReconBoltWidgetCore
import SwiftUI
import CGeometry

struct EventMap: View, Animatable {
	let matchData: MatchViewData
	var roundData: RoundData
	let magnificationScale = 3.0
	
	var animatableData: Double {
		get { roundData.currentPosition }
		set { roundData.currentPosition = newValue }
	}
	
	@State private var isZoomedIn = false
	
	@Environment(\.verticalSizeClass) private var verticalSizeClass
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.assets) private var assets
	
	var body: some View {
		if let map = assets?.maps[matchData.details.matchInfo.mapID] {
			VStack(alignment: .leading, spacing: 8) {
				ReconSectionHeader("Tactical Map", systemImage: "map.fill") {
					HStack(spacing: 4) {
						Image(systemName: isZoomedIn ? "minus.magnifyingglass" : "plus.magnifyingglass")
							.font(.system(size: 10, weight: .bold))
						Text(isZoomedIn ? LocalizedStringKey("3× Zoom") : LocalizedStringKey("Hold to Zoom"))
							.scaledFont(size: 10, weight: .semibold, relativeTo: .caption2, maxSize: 12)
					}
					.foregroundStyle(isZoomedIn ? Color.primary : Color.secondary)
					.padding(.horizontal, 8)
					.padding(.vertical, 3)
					.background(Color.tertiaryGroupedBackground, in: Capsule())
				}
				
				MagnifiableView {
					MapImage.minimap(map.id)
						.overlay(markersOverlay(in: map))
						.background(Color(red: Double(0.08), green: Double(0.11), blue: Double(0.15)))
						.clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
						.overlay(
							RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
								.strokeBorder(Color.white.opacity(Double(0.12)), lineWidth: 1)
						)
						.environment(\.colorScheme, .dark)
				} onMagnifyToggle: { isZoomedIn = $0 }
					.zIndex(1)
					.frame(maxWidth: 800, maxHeight: verticalSizeClass == .compact ? 300 : nil)
					.padding(8)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
		}
	}
	
	@Namespace private var markers
	
	func markersOverlay(in map: MapInfo) -> some View {
		GeometryReader { geometry in
			ForEach(roundData.interpolatedLocations()) { location in
				marker(for: location)
					.fixedSize()
					.background {
						if isZoomedIn, let agentID = location.agentID {
							AgentImage.icon(agentID, teamID: location.teamID, isOVariant: location.isOVariant)
								.frame(width: 24, height: 24)
								.offset(x: 0, y: -24)
						}
					}
					.matchedGeometryEffect(id: location.id, in: markers)
					.foregroundColor(location.relativeColor)
					.shadow(color: .black.opacity(Double(0.5)), radius: 1, x: 0, y: 1)
					.font(.system(size: 12).bold())
					.scaleEffect(isZoomedIn ? 1.5 / magnificationScale : 1)
					.position(map.convert(location.position) * geometry.size)
			}
		}
	}
	
	@ViewBuilder
	private func marker(for location: DisplayedPlayerLocation) -> some View {
		let isActor = location.id == roundData.currentEvent?.event.actor
		if location.isDead {
			Image(systemName: "xmark")
		} else if let angle = location.angle {
			Image.bundledAsset("MapPlayer", renderingMode: .template)
				.foregroundStyle(isActor ? .primary : .secondary)
				.rotationEffect(.radians(angle))
		} else {
			Image(systemName: "circle")
				.foregroundStyle(isActor ? .primary : .secondary)
		}
	}
}

#if DEBUG
struct EventMap_Previews: PreviewProvider {
	static var previews: some View {
		ScrollView {
			let matchData = PreviewData.singleMatchData
			let roundData = RoundData(round: 6, in: PreviewData.singleMatchData)
			RoundInfoView(
				matchData: matchData,
				roundData: .constant(roundData)
			)
			.padding()
		}
	}
}
#endif
