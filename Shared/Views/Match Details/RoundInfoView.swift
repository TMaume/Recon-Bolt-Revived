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
				roundContextCard
					.padding(.top, 8)
				
				roundPillSelector
				
				if let roundData = Binding($roundData) {
					RoundInfoView(matchData: matchData, roundData: roundData)
						.padding(.vertical, 4)
				}
			}
			.padding(.horizontal, 16)
			.padding(.bottom, 20)
			.clipped()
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
		guard matchData.details.roundResults.indices.contains(roundNumber) else { return }
		roundData = .init(round: roundNumber, in: matchData)
	}
	
	private var roundContextCard: some View {
		let roundCount = matchData.details.roundResults.count
		let summary = roundData?.summary
		let outcomeColor: Color = {
			guard let summary else { return .secondary }
			if summary.outcome == .surrendered { return .secondary }
			return summary.allyWon ? .valorantBlue : .valorantRed
		}()
		
		return HStack(spacing: 10) {
			roundStepButton(step: -1)
			
			VStack(spacing: 4) {
				HStack(spacing: 6) {
					Text("Round \(roundNumber + 1) of \(roundCount)", comment: "Round Details: header")
						.font(.subheadline.weight(.heavy).monospacedDigit())
					
					if let summary {
						Text(summary.allyWon ? LocalizedStringKey("WON") : LocalizedStringKey("LOST"))
							.scaledFont(size: 9.5, weight: .black, relativeTo: .caption2, maxSize: 12)
							.foregroundStyle(outcomeColor)
							.padding(.horizontal, 6)
							.padding(.vertical, 2)
							.background(outcomeColor.opacity(Double(0.15)), in: Capsule())
					}
				}
				
				if let summary {
					HStack(spacing: 6) {
						Text("\(summary.allyScore)–\(summary.enemyScore)")
							.font(.caption.weight(.bold).monospacedDigit())
							.foregroundStyle(.primary)
						
						Text("·")
							.foregroundStyle(.secondary)
						
						Text(summary.isAttacking ? LocalizedStringKey("ATK") : LocalizedStringKey("DEF"))
							.font(.caption.weight(.semibold))
							.foregroundStyle(.secondary)
						
						Text("·")
							.foregroundStyle(.secondary)
						
						Image(systemName: RoundOutcomeStyle.iconName(for: summary.outcome))
							.font(.system(size: 10, weight: .semibold))
							.foregroundStyle(outcomeColor)
						
						Text(RoundOutcomeStyle.label(for: summary.outcome, plantSite: summary.plantSite))
							.font(.caption)
							.foregroundStyle(.secondary)
							.lineLimit(1)
					}
				}
			}
			.frame(maxWidth: .infinity)
			
			roundStepButton(step: 1)
		}
		.padding(.horizontal, 10)
		.padding(.vertical, 8)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: outcomeColor)
	}
	
	private var roundPillSelector: some View {
		let halfLength = matchData.details.roundStructure?.roundsPerHalf ?? 12
		return ScrollViewReader { proxy in
			ScrollView(.horizontal, showsIndicators: false) {
				HStack(spacing: 6) {
					ForEach(matchData.details.roundResults.indices, id: \.self) { index in
						if index == halfLength {
							phaseDividerPill("HT")
						} else if index == halfLength * 2 {
							phaseDividerPill("OT")
						}
						roundPill(index: index)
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
	
	private func roundPill(index: Int) -> some View {
		let result = matchData.details.roundResults[index]
		let isSelected = index == roundNumber
		let teamColor = matchData.relativeColor(of: result.winningTeam) ?? .secondary
		
		return Button {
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
		.buttonStyle(.reconCardPress)
		.id(index)
	}
	
	private func phaseDividerPill(_ title: LocalizedStringKey) -> some View {
		Text(title)
			.scaledFont(size: 9.5, weight: .black, relativeTo: .caption2, maxSize: 12)
			.foregroundStyle(.secondary)
			.padding(.horizontal, 6)
			.padding(.vertical, 4)
			.background(Color.tertiaryGroupedBackground, in: Capsule())
	}
	
	private func roundStepButton(step: Int) -> some View {
		let isEnabled = matchData.details.roundResults.indices.contains(roundNumber + step)
		return Button {
			withAnimation(.easeInOut(duration: Double(0.2))) {
				roundNumber += step
			}
		} label: {
			Image(systemName: step > 0 ? "chevron.forward" : "chevron.backward")
				.font(.subheadline.weight(.bold))
				.foregroundStyle(isEnabled ? Color.primary : Color.secondary.opacity(Double(0.35)))
				.frame(width: 34, height: 34)
				.background(Color.tertiaryGroupedBackground, in: Circle())
				.overlay(Circle().strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.5))
				.frame(width: 44, height: 44)
				.contentShape(Rectangle())
		}
		.buttonStyle(.reconCardPress)
		.disabled(!isEnabled)
		.accessibilityLabel(step > 0 ? "Next round" : "Previous round")
	}
}

struct RoundInfoView: View {
	let matchData: MatchViewData
	@Binding var roundData: RoundData
	
	@Environment(\.colorScheme) private var colorScheme
	@AppStorage(AppSettings.PrivacyKeys.streamerMode) private var streamerMode = false
	
	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			AnimatedRoundStageView(
				matchData: matchData,
				renderedRoundData: roundData,
				roundData: $roundData
			)
			
			VStack(alignment: .leading, spacing: 8) {
				ReconSectionHeader("Round Events", systemImage: "list.bullet") {
					Text("\(roundData.events.count)")
						.font(.caption.weight(.bold).monospacedDigit())
						.foregroundStyle(.secondary)
				}
				
				if roundData.events.isEmpty {
					Text("No recorded events in this round.")
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.frame(maxWidth: .infinity)
						.padding(20)
						.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				} else {
					LazyVStack(spacing: 8) {
						ForEach(Array(roundData.events.enumerated()), id: \.element.id) { index, event in
							EventRow(
								event: event,
								matchData: matchData,
								isActive: index == roundData.currentIndex,
								isFuture: index > roundData.currentIndex,
								streamerMode: streamerMode,
								colorScheme: colorScheme
							) {
								withAnimation(.easeInOut(duration: Double(0.22))) {
									roundData.currentPosition = event.position
								}
							}
							.equatable()
						}
					}
				}
			}
		}
	}
}

private struct AnimatedRoundStageView: View, Animatable {
	let matchData: MatchViewData
	var renderedRoundData: RoundData
	@Binding var roundData: RoundData
	
	var animatableData: Double {
		get { renderedRoundData.currentPosition }
		set { renderedRoundData.currentPosition = newValue }
	}
	
	var body: some View {
		VStack(spacing: 12) {
			EventMap(matchData: matchData, roundData: renderedRoundData)
			
			EventTimeline(
				matchData: matchData,
				roundData: $roundData,
				displayRoundData: renderedRoundData
			)
		}
	}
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
		AnyView(formattedReplayTime(millis: roundTimeMillis))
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
