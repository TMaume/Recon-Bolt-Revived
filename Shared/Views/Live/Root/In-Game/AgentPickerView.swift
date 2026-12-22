import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct AgentPickerView: View {
	@Binding var pregameInfo: LivePregameInfo
	let userID: User.ID
	let inventory: Inventory
	var onDodge: () -> Void = {}
	
	@State private var isConfirmingDodge = false
	@State private var isDodging = false
	
	@Environment(\.valorantLoad) private var load
	@Environment(\.assets) private var assets
	
	@ScaledMetric private var agentSize = 50
	
	var body: some View {
		let ownPlayer = pregameInfo.team.players.firstElement(withID: userID)!
		let gameModeInfo = assets?.gameModes[pregameInfo.modeID]
		let isVotingBased = gameModeInfo?.gameRuleOverride(for: .majorityVoteAgents) == true
		let takenAgents = isVotingBased ? [] : Set(
			pregameInfo.team.players
				.filter(\.isLockedIn)
				.filter { $0.id != userID }
				.map { $0.agentID! }
		)
		
		let hasSelectedAgent = ownPlayer.isLockedIn
		
		VStack(spacing: 24) {
			let selectedAgentID = ownPlayer.agentID
			
			HStack(spacing: 12) {
				AsyncButton {
					await load {
						pregameInfo = try await $0.lockInAgent(selectedAgentID!, in: pregameInfo.id)
					}
					ReviewManager.registerUsage(points: 10)
					ReviewManager.requestReviewIfAppropriate()
				} label: {
					let agentName = selectedAgentID
						.flatMap { assets?.agents[$0] }?
						.displayName
					
					if let agentName {
						Text("Lock In \(agentName)")
							.bold()
							.lineLimit(1)
							.frame(maxWidth: .infinity)
					} else {
						Text("Lock In")
							.bold()
							.lineLimit(1)
							.frame(maxWidth: .infinity)
					}
				}
				.buttonStyle(.borderedProminent)
				.disabled(selectedAgentID == nil || takenAgents.contains(selectedAgentID!))
				.disabled(hasSelectedAgent) // can't move this out because then it'd affect the relock gesture too
				
				Spacer(minLength: 4)
				
				Button(role: .destructive) {
					isConfirmingDodge = true
				} label: {
					Label("Dodge", systemImage: "rectangle.portrait.and.arrow.right")
						.font(.subheadline.weight(.semibold))
						.lineLimit(1)
						.opacity(isDodging ? Double(0.25) : 1)
						.overlay {
							if isDodging {
								ProgressView()
							}
						}
				}
				.buttonStyle(.bordered)
				.tint(.red)
				.disabled(isDodging)
				.confirmationDialog(
					"Dodge Match?",
					isPresented: $isConfirmingDodge,
					titleVisibility: .visible
				) {
					Button("Dodge Match", role: .destructive) {
						isDodging = true
						Task {
							defer { isDodging = false }
							await load {
								try await $0.quitPregameMatch(pregameInfo.id)
								onDodge()
							}
						}
					}
				} message: {
					Text("Quitting during agent select may result in a queue penalty or RR loss.")
				}
			}
			
			if let agents = assets?.agents.values {
				let sortedAgents = agents
					.filter(\.isPlayableCharacter)
					.sorted(on: \.displayName)
					.movingToFront { inventory.owns($0.id) }
				
				let gridSpacing = 12.0
				LazyVGrid(columns: [.init(
					.adaptive(minimum: agentSize, maximum: agentSize),
					spacing: gridSpacing, alignment: .center
				)], spacing: gridSpacing) {
					ForEach(sortedAgents) { agent in
						agentButton(
							for: agent,
							selectedAgentID: selectedAgentID,
							isTaken: takenAgents.contains(agent.id)
						)
					}
					
					// random agent
					AsyncButton {
						await load {
							guard let agent = inventory.agents.subtracting(takenAgents).randomElement() else { return }
							pregameInfo = try await $0.pickAgent(agent, in: pregameInfo.id)
						}
					} label: {
						gridButton(isSelected: false) {
							Image(systemName: "questionmark")
								.font(.system(size: agentSize * 0.65, weight: .bold))
								.foregroundColor(.white)
								.frame(width: agentSize, height: agentSize)
						}
					}
				}
				.padding(4)
				.disabled(hasSelectedAgent)
			}
		}
		.disabled(pregameInfo.state != .agentSelectActive)
		.padding()
	}
	
	@ViewBuilder
	func agentButton(for agent: AgentInfo, selectedAgentID: Agent.ID?, isTaken: Bool) -> some View {
		let ownsAgent = inventory.owns(agent.id)
		AsyncButton {
			await load {
				pregameInfo = try await $0.pickAgent(agent.id, in: pregameInfo.id)
			}
		} label: {
			gridButton(isSelected: agent.id == selectedAgentID) {
				agent.displayIcon.view(outlineRadius: 1.5, shouldLoadImmediately: true)
					.compositingGroup()
					.opacity(ownsAgent ? 1 : Double(0.5))
					.opacity(isTaken ? Double(0.8) : 1)
			}
		}
		.disabled(!ownsAgent || isTaken)
	}
	
	@ViewBuilder
	func gridButton<Content: View>(isSelected: Bool, @ViewBuilder content: () -> Content) -> some View {
		let lineWidth = isSelected ? 2.5 : 1.0
		let cornerRadius = 10.0
		let backgroundInset = 2.0
		content()
			.clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
			.background(
				RoundedRectangle(cornerRadius: max(0, cornerRadius - backgroundInset), style: .continuous)
					.fill(Color.primary.opacity(Double(0.08)))
					.padding(backgroundInset)
			)
			.overlay(
				RoundedRectangle(cornerRadius: cornerRadius + lineWidth, style: .continuous)
					.strokeBorder(
						isSelected ? Color.valorantSelf : Color.primary.opacity(Double(0.16)),
						lineWidth: lineWidth
					)
					.padding(-lineWidth)
			)
	}
}

#if DEBUG
struct AgentPickerView_Previews: PreviewProvider, PreviewProviderWithAssets {
	static func previews(assets: AssetCollection) -> some View {
		AgentPickerView(
			pregameInfo: .constant(PreviewData.pregameInfo),
			userID: PreviewData.userID,
			inventory: PreviewData.inventory
		)
		.previewLayout(.sizeThatFits)
	}
}
#endif
