import SwiftUI

struct AgentListView: View {
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var search = ""
	@State private var selectedRole: AgentInfo.Role.ID? = nil
	
	private let columns = [
		GridItem(.flexible(), spacing: 10),
		GridItem(.flexible(), spacing: 10),
	]
	
	var body: some View {
		AssetsUnwrappingView { assets in
			let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
			let allAgents = assets.agents.values
				.filter(\.isPlayableCharacter)
				.sorted(on: \.displayName)
			let roles = allAgents
				.compactMap(\.role)
				.reduce(into: [AgentInfo.Role]()) { acc, role in
					if !acc.contains(where: { $0.id == role.id }) {
						acc.append(role)
					}
				}
				.sorted(on: \.displayName)
			let filteredAgents = allAgents.filter { agent in
				if let selectedRole, agent.role?.id != selectedRole { return false }
				return query.isEmpty || agent.displayName.localizedCaseInsensitiveContains(query)
			}
			
			ScrollView {
				VStack(alignment: .leading, spacing: 16) {
					ScrollView(.horizontal, showsIndicators: false) {
						HStack(spacing: 8) {
							roleChip(title: "All", icon: nil, isSelected: selectedRole == nil) {
								selectedRole = nil
							}
							
							ForEach(roles, id: \.id) { role in
								roleChip(title: role.displayName, icon: role.displayIcon, isSelected: selectedRole == role.id) {
									selectedRole = role.id
								}
							}
						}
						.padding(.horizontal, 16)
					}
					
					if filteredAgents.isEmpty {
						VStack(spacing: 6) {
							Text("No matching agents")
								.font(.headline)
							Text("Try adjusting your search or role filter.")
								.font(.subheadline)
								.foregroundStyle(.secondary)
						}
						.frame(maxWidth: .infinity)
						.padding(.vertical, 32)
						.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
						.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
						.padding(.horizontal, 16)
					} else {
						LazyVGrid(columns: columns, spacing: 10) {
							ForEach(filteredAgents) { agent in
								NavigationLink(destination: AgentInfoView(agent: agent)) {
									agentCard(for: agent)
								}
								.buttonStyle(.tactileRow)
							}
						}
						.padding(.horizontal, 16)
					}
				}
				.padding(.vertical, 12)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.searchable(text: $search, prompt: Text("Search agents"))
		}
		.navigationTitle("Agents")
	}
	
	private func roleChip(
		title: String,
		icon: AssetImage?,
		isSelected: Bool,
		action: @escaping () -> Void
	) -> some View {
		Button(action: action) {
			HStack(spacing: 6) {
				if let icon {
					icon.view(renderingMode: .template, bucket: .icon)
						.frame(width: 14, height: 14)
				}
				Text(title)
					.font(.subheadline.weight(.semibold))
			}
			.foregroundStyle(isSelected ? Color.white : Color.primary)
			.padding(.horizontal, 12)
			.padding(.vertical, 7)
			.background(
				isSelected ? Color.accentColor : Color.secondaryGroupedBackground,
				in: Capsule()
			)
			.overlay {
				if !isSelected {
					Capsule()
						.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.5)
				}
			}
		}
		.buttonStyle(.tactileRow)
	}
	
	private func agentCard(for agent: AgentInfo) -> some View {
		HStack(spacing: 12) {
			SquareAgentIcon(agentID: agent.id)
				.frame(width: 48, height: 48)
				.clipShape(RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
			
			VStack(alignment: .leading, spacing: 3) {
				Text(agent.displayName)
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.primary)
					.lineLimit(1)
				
				if let role = agent.role {
					HStack(spacing: 4) {
						role.displayIcon.view(renderingMode: .template, bucket: .icon)
							.frame(width: 11, height: 11)
						Text(role.displayName)
							.font(.caption)
							.lineLimit(1)
					}
					.foregroundStyle(.secondary)
				}
			}
			
			Spacer(minLength: 0)
		}
		.padding(12)
		.frame(maxWidth: .infinity, alignment: .leading)
		.background(
			Color.secondaryGroupedBackground,
			in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
		)
		.cardStroke(AppRadius.card, colorScheme: colorScheme)
	}
}

#if DEBUG
struct AgentListView_Previews: PreviewProvider {
	static var previews: some View {
		AgentListView()
			.withToolbar()
	}
}
#endif
