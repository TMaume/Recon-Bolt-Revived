import ReconBoltWidgetCore
import SwiftUI

struct AgentListView: View {
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var search = ""
	@State private var debouncedSearch = ""
	@State private var selectedRole: AgentInfo.Role.ID? = nil
	
	private let columns = [
		GridItem(.flexible(), spacing: 12),
		GridItem(.flexible(), spacing: 12),
	]
	
	var body: some View {
		AssetsUnwrappingView { assets in
			let query = debouncedSearch.trimmingCharacters(in: .whitespacesAndNewlines)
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
							roleChip(title: String(localized: "All"), icon: nil, isSelected: selectedRole == nil) {
								withAnimation(.spring(response: Double(0.28), dampingFraction: Double(0.84))) {
									selectedRole = nil
								}
							}
							
							ForEach(roles, id: \.id) { role in
								roleChip(title: role.displayName, icon: role.displayIcon, isSelected: selectedRole == role.id) {
									withAnimation(.spring(response: Double(0.28), dampingFraction: Double(0.84))) {
										selectedRole = role.id
									}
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
						.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
						.padding(.horizontal, 16)
					} else {
						LazyVGrid(columns: columns, spacing: 12) {
							ForEach(filteredAgents) { agent in
								NavigationLink(destination: AgentInfoView(agent: agent)) {
									agentCard(for: agent)
								}
								.buttonStyle(.reconCardPress)
							}
						}
						.padding(.horizontal, 16)
					}
				}
				.padding(.vertical, 12)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.searchable(text: $search, prompt: Text("Search agents"))
			.task(id: search) {
				if search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
					debouncedSearch = ""
					return
				}
				try? await Task.sleep(nanoseconds: 120_000_000)
				guard !Task.isCancelled else { return }
				debouncedSearch = search
			}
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
			.padding(.horizontal, 13)
			.padding(.vertical, 7)
			.background(
				isSelected ? Color.accentColor : Color.secondaryGroupedBackground,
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
	
	private func agentCard(for agent: AgentInfo) -> some View {
		let rawColors = (agent.backgroundGradientColors ?? []).compactMap(\.wrappedValue)
		let gradientColors = rawColors.isEmpty
			? [Color.accentColor.opacity(Double(0.45)), Color.secondaryGroupedBackground]
			: rawColors
		
		return Color.secondaryGroupedBackground
			.frame(height: 196)
			.frame(maxWidth: .infinity)
			.overlay {
				OKLCHGradient.linearGradient(
					colors: gradientColors.map { $0.opacity(colorScheme == .dark ? Double(0.55) : Double(0.42)) },
					smoothing: Double(0.28),
					startPoint: .topLeading,
					endPoint: .bottomTrailing
				)
			}
			.overlay {
				AgentImage.fullPortrait(agent.id, bucket: .medium)
					.scaledToFill()
					.frame(height: 220)
					.offset(y: 12)
			}
			.clipped()
			.overlay {
				LinearGradient(
					colors: [.clear, .clear, .black.opacity(Double(0.84))],
					startPoint: .top,
					endPoint: .bottom
				)
			}
			.overlay(alignment: .topTrailing) {
				if let role = agent.role {
					role.displayIcon.view(renderingMode: .template, bucket: .icon)
						.frame(width: 14, height: 14)
						.foregroundStyle(.white)
						.padding(7)
						.background(.black.opacity(Double(0.45)), in: Circle())
						.overlay {
							Circle()
								.strokeBorder(.white.opacity(Double(0.22)), lineWidth: 0.75)
						}
						.padding(10)
				}
			}
			.overlay(alignment: .bottomLeading) {
				VStack(alignment: .leading, spacing: 2) {
					if let role = agent.role {
						Text(role.displayName)
							.font(.system(size: 10, weight: .bold))
							.tracking(1.0)
							.textCase(.uppercase)
							.foregroundStyle(.white.opacity(Double(0.76)))
							.lineLimit(1)
					}
					
					Text(agent.displayName)
						.font(.headline.weight(.heavy))
						.foregroundStyle(.white)
						.lineLimit(1)
				}
				.padding(12)
			}
			.clipShape(RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
			.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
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
