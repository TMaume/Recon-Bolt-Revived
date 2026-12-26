import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI
import HandyOperators

struct EventTimeline: View {
	let matchData: MatchViewData
	@Binding var roundData: RoundData
	var displayRoundData: RoundData? = nil
	
	private let markerHeight: CGFloat = 10
	private let iconDistance: CGFloat = 15
	private let iconLaneOffset: CGFloat = 15
	private let iconSize: CGFloat = 16
	private let knobSize: CGFloat = 22
	
	private static let feedbackGenerator = UISelectionFeedbackGenerator()
	@State private var isSnapping = false
	@State private var isPlaying = false
	@State private var playbackTask: Task<Void, Never>?
	
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	var body: some View {
		let rendered = displayRoundData ?? roundData
		let events = rendered.events
		if let firstEvent = events.first, let lastEvent = events.last {
			VStack(spacing: 10) {
				controlsHeader(rendered: rendered)
				timelineTrack(rendered: rendered, firstEvent: firstEvent, lastEvent: lastEvent)
			}
			.padding(.horizontal, 12)
			.padding(.vertical, 10)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			.onDisappear {
				stopPlayback()
			}
			.onChange(of: roundData.id) { _ in
				stopPlayback()
			}
		}
	}
	
	private func controlsHeader(rendered: RoundData) -> some View {
		let eventTotal = rendered.events.count
		let currentDisplay = min(eventTotal, rendered.currentIndex + 1)
		return HStack(spacing: 10) {
			Button {
				togglePlayback()
			} label: {
				Image(systemName: isPlaying ? "pause.fill" : "play.fill")
					.font(.subheadline.weight(.bold))
					.foregroundStyle(.white)
					.frame(width: 34, height: 34)
					.background(appAccent, in: Circle())
					.frame(width: 44, height: 44)
					.contentShape(Rectangle())
			}
			.buttonStyle(.reconCardPress)
			.accessibilityLabel(isPlaying ? "Pause replay" : "Play replay")
			
			VStack(alignment: .leading, spacing: 1) {
				formattedReplayTime(millis: Int(rendered.currentTime * Double(1000)), includeMillis: true)
					.font(.subheadline.weight(.bold).monospacedDigit())
					.foregroundStyle(.primary)
				
				Text("Event \(currentDisplay) of \(eventTotal)")
					.font(.caption2.weight(.medium).monospacedDigit())
					.foregroundStyle(.secondary)
			}
			
			Spacer()
			
			HStack(spacing: 4) {
				Button {
					stopPlayback()
					jumpEvent(offset: -1)
				} label: {
					Image(systemName: "backward.frame.fill")
						.font(.caption.weight(.bold))
						.foregroundStyle(rendered.currentIndex > 0 ? Color.primary : Color.secondary.opacity(Double(0.4)))
						.frame(width: 36, height: 36)
						.background(Color.tertiaryGroupedBackground, in: Circle())
				}
				.buttonStyle(.reconCardPress)
				.disabled(rendered.currentIndex <= 0)
				.accessibilityLabel("Previous event")
				
				Button {
					stopPlayback()
					jumpEvent(offset: 1)
				} label: {
					Image(systemName: "forward.frame.fill")
						.font(.caption.weight(.bold))
						.foregroundStyle(rendered.currentIndex < eventTotal - 1 ? Color.primary : Color.secondary.opacity(Double(0.4)))
						.frame(width: 36, height: 36)
						.background(Color.tertiaryGroupedBackground, in: Circle())
				}
				.buttonStyle(.reconCardPress)
				.disabled(rendered.currentIndex >= eventTotal - 1)
				.accessibilityLabel("Next event")
			}
		}
	}
	
	private func timelineTrack(
		rendered: RoundData,
		firstEvent: PositionedEvent,
		lastEvent: PositionedEvent
	) -> some View {
		let events = rendered.events
		let heightFromBar = max(markerHeight, knobSize)
		let heightFromIcons = iconDistance + iconLaneOffset + iconSize / 2 + 4
		let horizontalInset: CGFloat = 12
		
		return GeometryReader { geometry in
			let barY = geometry.size.height - heightFromBar / 2
			let usableWidth = max(1, geometry.size.width - horizontalInset * 2)
			let totalDistance = max(0.001, lastEvent.position)
			let scaleFactor = usableWidth / totalDistance
			let clampedPos = max(0, min(rendered.currentPosition, totalDistance))
			let lanes = Self.computeIconLanes(for: events, scaleFactor: scaleFactor)
			
			HStack(spacing: 0) {
				Rectangle().frame(width: 1, height: 6)
					.foregroundStyle(.secondary)
				Rectangle()
					.frame(width: max(0, scaleFactor * firstEvent.position - 1))
					.foregroundStyle(.secondary)
				Rectangle()
					.foregroundStyle(appAccent)
					.frame(width: max(0, scaleFactor * max(0, clampedPos - firstEvent.position)))
				Rectangle()
					.foregroundStyle(.tertiary)
			}
			.frame(height: 2.5)
			.padding(.horizontal, horizontalInset)
			.position(x: geometry.size.width / 2, y: barY)
			
			ForEach(Array(events.enumerated()), id: \.element.id) { index, event in
				let lane = index < lanes.count ? lanes[index] : 0
				eventCapsule(for: event, lane: lane)
					.position(x: horizontalInset + scaleFactor * event.position, y: barY)
			}
			
			Circle()
				.fill(Color.white)
				.overlay(Circle().strokeBorder(appAccent, lineWidth: 2))
				.frame(width: knobSize, height: knobSize)
				.shadow(color: .black.opacity(Double(0.28)), radius: 3, x: 0, y: 1)
				.position(x: horizontalInset + scaleFactor * clampedPos, y: barY)
				.allowsHitTesting(false)
			
			Color.clear
				.contentShape(Rectangle())
				.gesture(
					DragGesture(minimumDistance: 0, coordinateSpace: .named(CoordSpace.slider))
						.onChanged { value in
							stopPlayback()
							let localX = max(0, min(usableWidth, value.location.x - horizontalInset))
							updateCurrentPosition(to: localX, scaleFactor: scaleFactor, maxPosition: totalDistance)
						}
						.onEnded { _ in
							guard !isSnapping else { return }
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
	
	private static func computeIconLanes(for events: [PositionedEvent], scaleFactor: CGFloat) -> [Int] {
		var lanes = Array(repeating: 0, count: events.count)
		var lastLaneX: [CGFloat] = [-100, -100]
		let minSpacing: CGFloat = 18
		for (index, event) in events.enumerated() {
			let posX = CGFloat(event.position) * scaleFactor
			if posX - lastLaneX[0] >= minSpacing {
				lanes[index] = 0
				lastLaneX[0] = posX
			} else if posX - lastLaneX[1] >= minSpacing {
				lanes[index] = 1
				lastLaneX[1] = posX
			} else {
				let pick = lastLaneX[0] <= lastLaneX[1] ? 0 : 1
				lanes[index] = pick
				lastLaneX[pick] = posX
			}
		}
		return lanes
	}
	
	private func togglePlayback() {
		if isPlaying {
			stopPlayback()
			return
		}
		let lower = roundData.bounds.lowerBound
		let upper = roundData.bounds.upperBound
		guard upper > lower else { return }
		if roundData.currentPosition >= upper - 0.01 {
			roundData.currentPosition = lower
		}
		isPlaying = true
		let totalRange = upper - lower
		let durationSeconds = max(Double(4), min(Double(16), Double(roundData.events.count) * Double(1.35)))
		playbackTask = Task { @MainActor in
			let frameInterval: UInt64 = 33_333_333 // ~30 Hz
			var lastTick = Date()
			while !Task.isCancelled {
				try? await Task.sleep(nanoseconds: frameInterval)
				guard !Task.isCancelled else { break }
				let now = Date()
				let delta = now.timeIntervalSince(lastTick)
				lastTick = now
				let step = (delta / durationSeconds) * totalRange
				let next = roundData.currentPosition + step
				if next >= upper {
					roundData.currentPosition = upper
					isPlaying = false
					break
				}
				roundData.currentPosition = next
			}
			playbackTask = nil
		}
	}
	
	private func stopPlayback() {
		playbackTask?.cancel()
		playbackTask = nil
		if isPlaying {
			isPlaying = false
		}
	}
	
	private func jumpEvent(offset: Int) {
		let targetIndex = max(0, min(roundData.events.count - 1, roundData.currentIndex + offset))
		guard roundData.events.indices.contains(targetIndex) else { return }
		withAnimation(.easeInOut(duration: Double(0.22))) {
			roundData.currentPosition = roundData.events[targetIndex].position
		}
	}
	
	private func updateCurrentPosition(to sliderPosition: Double, scaleFactor: Double, maxPosition: Double) {
		Self.feedbackGenerator.prepare()
		
		let position = max(0, min(maxPosition, sliderPosition / scaleFactor))
		let snapThreshold: Double = 5
		let snapCandidate = roundData.events
			.map { (distance: abs($0.position - position), event: $0) }
			.sorted(on: \.distance)
			.prefix(1)
			.first { $0.distance * scaleFactor < snapThreshold }
		
		let wasSnapping = isSnapping
		isSnapping = snapCandidate != nil
		roundData.currentPosition = snapCandidate?.event.position ?? position
		
		if isSnapping, !wasSnapping {
			Self.feedbackGenerator.selectionChanged()
		}
	}
	
	private func eventCapsule(for event: PositionedEvent, lane: Int) -> some View {
		let extraOffset = CGFloat(lane) * iconLaneOffset
		return Capsule()
			.frame(width: 4, height: markerHeight)
			.fixedSize()
			.overlay {
				icon(for: event.event)
					.frame(width: iconSize, height: iconSize)
					.position(x: 2, y: -iconDistance - extraOffset)
			}
			.foregroundColor(event.relativeColor)
			.onTapGesture {
				stopPlayback()
				withAnimation(.easeInOut(duration: Double(0.22))) {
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
				.padding(1.5)
		} else if let bombEvent = event as? BombEvent {
			Image.bundledAsset("\(bombEvent.isDefusal ? "Defuse" : "Spike") Icon", renderingMode: .template)
				.resizable()
		}
	}
	
	private enum CoordSpace: Hashable {
		case slider
	}
}

@ViewBuilder
func formattedReplayTime(millis: Int, includeMillis: Bool = false) -> some View {
	let inSeconds = millis / 1000
	let seconds = inSeconds % 60
	let secondsPart = "\(seconds)".zeroPadded(toLength: 2)
	let minutes = inSeconds / 60
	
	HStack(spacing: 0) {
		if includeMillis {
			let millisPart = "\(millis % 1000)".zeroPadded(toLength: 3)
			Text(
				"\(minutes):\(secondsPart).\(millisPart)",
				comment: "Time Formatting: minutes, seconds, & milliseconds (used in round details view)"
			)
		} else {
			Text(
				"\(minutes):\(secondsPart)",
				comment: "Time Formatting: minutes & seconds (used in round details view)"
			)
		}
	}
	.monospacedDigit()
}
