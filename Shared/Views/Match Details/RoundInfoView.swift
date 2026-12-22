import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI
import CGeometry
import HandyOperators

struct RoundInfoContainer: View {
	let matchData: MatchViewData
	
	@State var roundNumber = 0
	@State var roundData: RoundData? = nil
	
	@Environment(\.horizontalSizeClass) var horizontalSizeClass
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		ScrollView {
			VStack(spacing: 12) {
				roundChooser
					.padding(.top)
				
				roundPillSelector
				
				if let roundData = Binding($roundData) {
					Divider()
					
					RoundInfoView(matchData: matchData, roundData: roundData)
						.padding(.vertical, 8)
				}
			}
			.padding(.horizontal)
			.clipped() // keep the map zoom in bounds
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.onAppear(perform: updateRoundData)
		.onDisappear {
			ReviewManager.registerUsage(points: 20)
			ReviewManager.requestReviewIfAppropriate()
		}
		.onChange(of: roundNumber) { _ in updateRoundData() }
		.navigationTitle(Text("Round Details", comment: "Round Details: title"))
		.navigationBarTitleDisplayMode(.inline)
	}
	
	private func updateRoundData() {
		guard roundNumber != roundData?.result.number else { return }
		roundData = .init(round: roundNumber, in: matchData)
	}
	
	var roundChooser: some View {
		HStack {
			let roundCount = matchData.details.roundResults.count
			
			roundStepButton(step: -1)
			
			Spacer()
			
			Text("Round \(roundNumber + 1) of \(roundCount)", comment: "Round Details: header")
				.font(.headline.monospacedDigit())
				.fontWeight(.semibold)
			
			Spacer()
			
			roundStepButton(step: +1)
		}
	}
	
	private var roundPillSelector: some View {
		ScrollViewReader { proxy in
			ScrollView(.horizontal, showsIndicators: false) {
				HStack(spacing: 6) {
					ForEach(matchData.details.roundResults.indices, id: \.self) { index in
						let result = matchData.details.roundResults[index]
						let isSelected = index == roundNumber
						let teamColor = matchData.relativeColor(of: result.winningTeam) ?? .secondary
						
						Button {
							withAnimation(.easeInOut(duration: Double(0.2))) {
								roundNumber = index
							}
						} label: {
							Text("R\(index + 1)")
								.font(.caption.weight(.bold).monospacedDigit())
								.foregroundStyle(isSelected ? Color.white : teamColor)
								.padding(.horizontal, 10)
								.padding(.vertical, 6)
								.background(
									isSelected ? teamColor : teamColor.opacity(Double(0.14)),
									in: Capsule()
								)
								.overlay(
									Capsule()
										.strokeBorder(
											isSelected ? Color.clear : teamColor.opacity(Double(0.32)),
											lineWidth: 0.75
										)
								)
						}
						.buttonStyle(.plain)
						.id(index)
					}
				}
				.padding(.vertical, 2)
			}
			.onChange(of: roundNumber) { target in
				withAnimation(.easeInOut(duration: Double(0.2))) {
					proxy.scrollTo(target, anchor: .center)
				}
			}
		}
	}
	
	func roundStepButton(step: Int) -> some View {
		Button {
			roundNumber += step
		} label: {
			Image(systemName: step > 0 ? "chevron.forward" : "chevron.backward")
				.frame(maxWidth: .infinity)
				.aspectRatio(1, contentMode: .fit)
				.padding(8)
				.background(Color.secondaryGroupedBackground, in: Circle())
				.overlay(Circle().strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.5))
		}
		.disabled(!matchData.details.roundResults.indices.contains(roundNumber + step))
	}
}

struct RoundInfoView: View {
	let matchData: MatchViewData
	
	@Binding var roundData: RoundData
	
	@ScaledMetric private var rowHeight = 40
	
	var body: some View {
		AnimatedRoundInfoContent(
			matchData: matchData,
			renderedRoundData: roundData,
			roundData: $roundData,
			rowHeight: rowHeight
		)
	}
}

private struct AnimatedRoundInfoContent: View, Animatable {
	let matchData: MatchViewData
	var renderedRoundData: RoundData
	@Binding var roundData: RoundData
	let rowHeight: CGFloat
	
	var animatableData: Double {
		get { renderedRoundData.currentPosition }
		set { renderedRoundData.currentPosition = newValue }
	}
	
	var body: some View {
		VStack {
			EventMap(matchData: matchData, roundData: renderedRoundData)
			
			VStack {
				EventTimeline(
					matchData: matchData,
					roundData: $roundData,
					displayRoundData: renderedRoundData
				)
				
				formattedTime(millis: Int(renderedRoundData.currentTime * 1000), includeMillis: true)
			}
			
			eventList
		}
	}
	
	var eventList: some View {
		VStack(spacing: 0) {
			ForEach(renderedRoundData.events.indexed(), id: \.element.id) { index, event in
				// how long ago this event was (0 for current and future events)
				let distance = max(0, Double(renderedRoundData.currentIndex - index) + renderedRoundData.progress)
				// how strongly to apply perspective scale
				let tanBase: Double = 5
				let distanceScale: Double = atan2(tanBase, distance + 1) / atan(tanBase)
				let spacing = 4 * distanceScale
				// how much of its usual vertical space the row itself receives
				let heightFactor = renderedRoundData.currentPosition < event.position ? 1 : renderedRoundData.proximity(of: event)
				
				EventRow(event: event, matchData: matchData, opacity: distanceScale, roundData: $roundData)
					.frame(height: rowHeight)
					.scaleEffect(distanceScale, anchor: .top)
					.padding(.bottom, (heightFactor - 1) * rowHeight + spacing)
					.zIndex(event.position)
			}
		}
	}
}

// I tried to get DateComponentsFormatter working as I needed, but it just doesn't cover my use case:
// • you can't pad to minutes with just one zero (.dropTrailing appears to work but drops the seconds if they're zero)
// • you can't have it show milliseconds (only… nanoseconds)
// this solution isn't very localization-friendly unfortunately
@ViewBuilder
private func formattedTime(millis: Int, includeMillis: Bool = false) -> some View {
	let inSeconds = millis / 1000
	let seconds = inSeconds % 60
	let secondsPart = "\(seconds)".zeroPadded(toLength: 2)
	let minutes = inSeconds / 60
	
	HStack(spacing: 0) {
		if includeMillis {
			let millisPart = "\(millis % 1000)".zeroPadded(toLength: 3)
			Text("\(minutes):\(secondsPart).\(millisPart)", comment: "Time Formatting: minutes, seconds, & milliseconds (used in round details view)")
				.foregroundStyle(.secondary)
		} else {
			Text("\(minutes):\(secondsPart)", comment: "Time Formatting: minutes & seconds (used in round details view)")
		}
	}
	.monospacedDigit()
}

extension String {
	func zeroPadded(toLength length: Int) -> Self {
		let toPad = length - count
		guard toPad > 0 else { return self }
		return .init(repeating: "0", count: toPad) + self
	}
}

extension RoundEvent {
	func formattedTime() -> AnyView {
		AnyView(ReconBoltCore.formattedTime(millis: roundTimeMillis))
	}
}

#if DEBUG
struct RoundInfoView_Previews: PreviewProvider {
	static var previews: some View {
		let matchData = PreviewData.singleMatchData
		let roundData = RoundData(round: 12, in: matchData) <- {
			let eventNumber = 8
			let progress = 0.6
			$0.currentPosition = (1 - progress) * $0.events[eventNumber].position
			+ progress * $0.events[eventNumber + 1].position
		}
		
		RoundInfoContainer(matchData: matchData, roundNumber: roundData.result.number, roundData: roundData)
			.withToolbar()
	}
}
#endif
