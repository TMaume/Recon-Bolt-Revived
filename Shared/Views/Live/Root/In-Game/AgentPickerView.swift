import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct AgentPickerState: Equatable {
	let selectedAgentID: Agent.ID?
	let isLockedIn: Bool
	let takenAgentIDs: Set<Agent.ID>
	let isAgentSelectActive: Bool
	let ownedAgentIDs: Set<Agent.ID>
	let selectedRole: ValorantRoleKind?
}

struct AgentPickerView: View, Equatable {
	let state: AgentPickerState
	let agentsByRole: [ValorantRoleKind: [AgentInfo]]
	let allOrderedAgents: [AgentInfo]
	let onSelectRole: (ValorantRoleKind?) -> Void
	let onPickAgent: (Agent.ID) -> Void
	let onPickRandom: () -> Void
	
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	private let gridColumns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)
	
	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.state == rhs.state
			&& lhs.allOrderedAgents.count == rhs.allOrderedAgents.count
	}
	
	private var displayedAgents: [AgentInfo] {
		if let role = state.selectedRole {
			return agentsByRole[role] ?? []
		}
		return allOrderedAgents
	}
	
	var body: some View {
		VStack(alignment: .leading, spacing: 12) {
			roleFilterStrip
			
			LazyVGrid(columns: gridColumns, spacing: 10) {
				ForEach(displayedAgents) { agent in
					agentTile(for: agent)
				}
				
				if state.selectedRole == nil && !allOrderedAgents.isEmpty {
					randomTile
				}
			}
			.disabled(state.isLockedIn || !state.isAgentSelectActive)
		}
	}
	
	private var roleFilterStrip: some View {
		ScrollView(.horizontal, showsIndicators: false) {
			HStack(spacing: 6) {
				roleChip(title: String(localized: "All"), icon: "square.grid.2x2.fill", tint: appAccent, isSelected: state.selectedRole == nil) {
					onSelectRole(nil)
				}
				ForEach(ValorantRoleKind.allCases) { role in
					roleChip(
						title: role.displayName,
						icon: role.iconName,
						tint: role.accentColor,
						isSelected: state.selectedRole == role
					) {
						onSelectRole(state.selectedRole == role ? nil : role)
					}
				}
			}
		}
	}
	
	private func roleChip(
		title: String,
		icon: String,
		tint: Color,
		isSelected: Bool,
		action: @escaping () -> Void
	) -> some View {
		Button(action: action) {
			HStack(spacing: 5) {
				Image(systemName: icon)
					.font(.system(size: 10.5, weight: .bold))
				Text(title)
					.font(.caption.weight(isSelected ? .bold : .semibold))
					.lineLimit(1)
			}
			.foregroundStyle(isSelected ? Color.white : Color.primary)
			.padding(.horizontal, 11)
			.padding(.vertical, 6.5)
			.background(
				isSelected ? tint : Color.secondaryGroupedBackground,
				in: Capsule()
			)
			.overlay {
				if !isSelected {
					Capsule()
						.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.75)
				}
			}
		}
		.buttonStyle(.reconCardPress)
	}
	
	private func agentTile(for agent: AgentInfo) -> some View {
		let isOwned = state.ownedAgentIDs.contains(agent.id)
		let isTaken = state.takenAgentIDs.contains(agent.id)
		let isSelected = state.selectedAgentID == agent.id
		let isInteractive = isOwned && !isTaken && !state.isLockedIn && state.isAgentSelectActive
		
		return Button {
			onPickAgent(agent.id)
		} label: {
			VStack(spacing: 4) {
				ZStack(alignment: .topTrailing) {
					agent.displayIcon.view(outlineRadius: 0, shouldLoadImmediately: true)
						.aspectRatio(1, contentMode: .fit)
						.padding(4)
						.opacity((!isOwned || isTaken) ? Double(0.35) : 1)
					
					if isTaken {
						Image(systemName: "lock.fill")
							.font(.system(size: 9, weight: .bold))
							.foregroundStyle(.white)
							.frame(width: 18, height: 18)
							.background(Color.valorantRed, in: Circle())
							.padding(4)
					} else if !isOwned {
						Image(systemName: "lock.slash.fill")
							.font(.system(size: 9, weight: .bold))
							.foregroundStyle(.white)
							.frame(width: 18, height: 18)
							.background(Color.black.opacity(Double(0.65)), in: Circle())
							.padding(4)
					} else if isSelected {
						Image(systemName: state.isLockedIn ? "checkmark.circle.fill" : "circle.inset.filled")
							.font(.system(size: 13, weight: .bold))
							.foregroundStyle(state.isLockedIn ? Color.valorantPositive : appAccent)
							.padding(4)
					}
				}
				.frame(maxWidth: .infinity)
				.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
				.overlay {
					RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
						.strokeBorder(
							isSelected
								? (state.isLockedIn ? Color.valorantPositive : appAccent)
								: Color.cardBorder(for: colorScheme),
							lineWidth: isSelected ? 2 : 0.75
						)
				}
				
				Text(agent.displayName)
					.font(.caption2.weight(isSelected ? .bold : .medium))
					.foregroundStyle((!isOwned || isTaken) ? .secondary : .primary)
					.lineLimit(1)
					.minimumScaleFactor(0.8)
			}
		}
		.buttonStyle(.reconCardPress)
		.disabled(!isInteractive)
	}
	
	private var randomTile: some View {
		Button(action: onPickRandom) {
			VStack(spacing: 4) {
				ZStack {
					Color.tertiaryGroupedBackground
					Image(systemName: "shuffle")
						.font(.title3.weight(.bold))
						.foregroundStyle(appAccent)
				}
				.aspectRatio(1, contentMode: .fit)
				.clipShape(RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
				.overlay {
					RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
						.strokeBorder(appAccent.opacity(Double(0.35)), lineWidth: 1)
				}
				
				Text("Random")
					.font(.caption2.weight(.semibold))
					.foregroundStyle(appAccent)
					.lineLimit(1)
			}
		}
		.buttonStyle(.reconCardPress)
	}
}
