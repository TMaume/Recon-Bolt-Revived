import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI
import HandyOperators

struct EventTimeline: View {
	let matchData: MatchViewData
	@Binding var roundData: RoundData
	var displayRoundData: RoundData? = nil
	
	private let markerHeight = 10.0
	private let iconDistance = 16.0
	private let iconExtraDistance = 8.0
	private let iconSize = 20.0
	private let knobSize = 24.0
	
	var body: some View {
		let rendered = displayRoundData ?? roundData
		let events = rendered.events
		if let firstEvent = events.first, let lastEvent = events.last {
			let heightFromBar = max(markerHeight, knobSize)
			let heightFromIcons = iconDistance + iconSize / 2
			let horizontalInset: CGFloat = 12
			
			GeometryReader { geometry in
				let barY = geometry.size.height - heightFromBar / 2
				let usableWidth = max(1, geometry.size.width - horizontalInset * 2)
				let scaleFactor = usableWidth / max(1, lastEvent.position)
				let totalDistance = max(0.001, lastEvent.position)
				let clampedPos = max(0, min(rendered.currentPosition, totalDistance))
				
				HStack(spacing: 0) {
					Rectangle().frame(width: 1, height: 6)
						.foregroundStyle(.secondary)
					Rectangle()
						.frame(width: max(0, scaleFactor * firstEvent.position - 1))
						.foregroundStyle(.secondary)
					Rectangle()
						.foregroundStyle(.secondary)
						.frame(width: max(0, scaleFactor * max(0, clampedPos - firstEvent.position)))
					Rectangle()
						.foregroundStyle(.tertiary)
				}
				.frame(height: 2)
				.padding(.horizontal, horizontalInset)
				.position(x: geometry.size.width / 2, y: barY)
				
				ForEach(events) { event in
					eventCapsule(for: event, rendered: rendered)
						.position(x: horizontalInset + scaleFactor * event.position, y: barY)
				}
				
				Circle()
					.fill(Color.white)
					.overlay(Circle().strokeBorder(Color.black.opacity(Double(0.18)), lineWidth: 0.75))
					.frame(width: knobSize, height: knobSize)
					.shadow(color: .black.opacity(Double(0.35)), radius: 2, x: 0, y: 1)
					.position(x: horizontalInset + scaleFactor * clampedPos, y: barY)
					.allowsHitTesting(false)
				
				Color.clear
					.contentShape(Rectangle())
					.gesture(
						DragGesture(minimumDistance: 0, coordinateSpace: .named(CoordSpace.slider))
							.onChanged {
								let localX = max(0, min(usableWidth, $0.location.x - horizontalInset))
								updateCurrentPosition(to: localX, scaleFactor: scaleFactor, maxPosition: totalDistance)
							}
							.onEnded { _ in
								guard !isSnapping else { return }
								// snap to nearest event
								withAnimation(.default.speed(2)) {
									roundData.currentPosition = roundData.currentEvent?.position ?? 0
								}
							}
					)
			}
			.coordinateSpace(name: CoordSpace.slider)
			.frame(height: heightFromBar + heightFromIcons)
			.fixedSize(horizontal: false, vertical: true)
		}
	}
	
	private static let feedbackGenerator = UISelectionFeedbackGenerator()
	@State private var isSnapping = false
	
	private func updateCurrentPosition(to sliderPosition: Double, scaleFactor: Double, maxPosition: Double) {
		Self.feedbackGenerator.prepare()
		
		let position = max(0, min(maxPosition, sliderPosition / scaleFactor))
		let snapThreshold = 5.0
		let snapCandidate = roundData.events
			.map { (distance: abs($0.position - position), event: $0) }
			.sorted(on: \.distance)
			.prefix(1)
			.filter { $0.distance * scaleFactor < snapThreshold }
			.first
		
		let wasSnapping = isSnapping
		isSnapping = snapCandidate != nil
		roundData.currentPosition = snapCandidate?.event.position ?? position
		
		if isSnapping, !wasSnapping {
			Self.feedbackGenerator.selectionChanged()
		}
	}
	
	private func eventCapsule(for event: PositionedEvent, rendered: RoundData) -> some View {
		let proximity = rendered.proximity(of: event)
		let extraDistance = proximity * iconExtraDistance
		
		return Capsule()
			.frame(width: 4, height: markerHeight)
			.fixedSize()
			.overlay {
				icon(for: event.event)
					.frame(width: iconSize, height: iconSize)
					.position(x: 2, y: -iconDistance - extraDistance)
			}
			.foregroundColor(event.relativeColor)
			.onTapGesture {
				withAnimation {
					roundData.currentPosition = event.position
				}
			}
	}
	
	@ViewBuilder
	private func icon(for event: RoundEvent) -> some View {
		if let kill = event as? Kill {
			let isVictimSelf = kill.victim == matchData.myself?.id
			Image(systemName: "xmark")
				.resizable()
				.symbolVariant(isVictimSelf ? .circle : .none)
				.padding(2)
		} else if let bombEvent = event as? BombEvent {
			Image.bundledAsset("\(bombEvent.isDefusal ? "Defuse" : "Spike") Icon", renderingMode: .template)
				.resizable()
		}
	}
	
	private enum CoordSpace: Hashable {
		case slider
	}
}

#if DEBUG
struct EventTimeline_Previews: PreviewProvider {
	static var previews: some View {
		Group {
			PreviewView(matchData: PreviewData.singleMatchData, roundData: PreviewData.roundData)
			PreviewView(matchData: PreviewData.singleMatchData, roundData: PreviewData.midRoundData)
		}
		.padding()
		.previewLayout(.sizeThatFits)
	}
	
	struct PreviewView: View {
		var matchData: MatchViewData
		@State var roundData: RoundData
		
		var body: some View {
			EventTimeline(matchData: matchData, roundData: $roundData)
		}
	}
}
#endif
