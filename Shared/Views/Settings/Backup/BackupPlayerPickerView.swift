import SwiftUI
import ValorantAPI

struct BackupPlayerPickerView: View {
	let players: [BackupSelectablePlayer]
	@Binding var selectedPlayerIDs: Set<User.ID>
	
	@State private var searchText = ""
	@State private var cachedGroupedRoles: [GroupedRoleSection] = []
	@State private var cachedOwnAndBookmarkedIDs: Set<User.ID> = []
	
	private struct GroupedRoleSection: Identifiable {
		let role: BackupPlayerSummary.Role
		let list: [BackupSelectablePlayer]
		let playerIDs: Set<User.ID>
		var id: BackupPlayerSummary.Role { role }
	}
	
	private struct FilterKey: Equatable {
		let players: [BackupSelectablePlayer]
		let searchText: String
	}
	
	private var allPlayerIDs: Set<User.ID> {
		Set(players.map(\.id))
	}
	
	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 20) {
				SettingsCard {
					ScrollView(.horizontal, showsIndicators: false) {
						HStack(spacing: 10) {
							quickButton(title: "All (\(players.count))") {
								selectedPlayerIDs = allPlayerIDs
							}
							if !cachedOwnAndBookmarkedIDs.isEmpty && cachedOwnAndBookmarkedIDs.count < players.count {
								quickButton(title: "Mine & Bookmarks") {
									selectedPlayerIDs = cachedOwnAndBookmarkedIDs
								}
							}
							quickButton(title: "None") {
								selectedPlayerIDs.removeAll()
							}
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 12)
					}
				}
				
				if cachedGroupedRoles.isEmpty {
					SettingsCard {
						HStack(spacing: 10) {
							Image(systemName: "magnifyingglass")
								.foregroundStyle(.secondary)
							Text("No players match your search.")
								.font(.subheadline)
								.foregroundStyle(.secondary)
							Spacer()
						}
						.padding(16)
					}
				} else {
					ForEach(cachedGroupedRoles) { group in
						VStack(alignment: .leading, spacing: 8) {
							HStack {
								SettingsSectionHeader(LocalizedStringKey(group.role.sectionTitle))
								
								Spacer()
								
								let allGroupSelected = !group.playerIDs.isEmpty && group.playerIDs.isSubset(of: selectedPlayerIDs)
								Button(allGroupSelected ? "Deselect" : "Select All") {
									if allGroupSelected {
										selectedPlayerIDs.subtract(group.playerIDs)
									} else {
										selectedPlayerIDs.formUnion(group.playerIDs)
									}
								}
								.font(.caption.weight(.semibold))
								.padding(.trailing, 8)
							}
							
							SettingsCard {
								ForEach(Array(group.list.enumerated()), id: \.element.id) { index, player in
									playerRow(player)
									if index < group.list.count - 1 {
										SettingsRowDivider(leadingInset: 50)
									}
								}
							}
						}
					}
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.searchable(text: $searchText, prompt: "Search player name or UUID")
		.navigationTitle("Select Players")
		.navigationBarTitleDisplayMode(.inline)
		.task(id: players) {
			cachedOwnAndBookmarkedIDs = Set(
				players.filter { $0.role == .account || $0.role == .bookmark }.map(\.id)
			)
		}
		.task(id: FilterKey(players: players, searchText: searchText)) {
			recomputeGroups()
		}
	}
	
	private func recomputeGroups() {
		let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
		let filtered: [BackupSelectablePlayer]
		if query.isEmpty {
			filtered = players
		} else {
			filtered = players.filter { player in
				player.displayName.localizedCaseInsensitiveContains(query)
					|| player.gameName.localizedCaseInsensitiveContains(query)
					|| player.tagLine.localizedCaseInsensitiveContains(query)
					|| player.id.description.localizedCaseInsensitiveContains(query)
			}
		}
		
		var byRole: [BackupPlayerSummary.Role: [BackupSelectablePlayer]] = [:]
		for player in filtered {
			byRole[player.role, default: []].append(player)
		}
		let allRoles: [BackupPlayerSummary.Role] = [.account, .bookmark, .cached]
		cachedGroupedRoles = allRoles.compactMap { role in
			guard let list = byRole[role], !list.isEmpty else { return nil }
			return GroupedRoleSection(
				role: role,
				list: list,
				playerIDs: Set(list.map(\.id))
			)
		}
	}
	
	private func quickButton(title: String, action: @escaping () -> Void) -> some View {
		Button(action: action) {
			Text(title)
				.font(.caption.weight(.semibold))
				.foregroundStyle(.tint)
				.padding(.horizontal, 12)
				.padding(.vertical, 7)
				.background(Color.accentColor.opacity(0.14), in: Capsule())
		}
		.buttonStyle(.reconCardPress)
	}
	
	private func playerRow(_ player: BackupSelectablePlayer) -> some View {
		let isSelected = selectedPlayerIDs.contains(player.id)
		return Button {
			if isSelected {
				selectedPlayerIDs.remove(player.id)
			} else {
				selectedPlayerIDs.insert(player.id)
			}
		} label: {
			HStack(spacing: 12) {
				Image(systemName: player.role.icon)
					.font(.system(size: 16))
					.foregroundStyle(.tint)
					.frame(width: 22)
				
				VStack(alignment: .leading, spacing: 2) {
					Text(player.displayName)
						.font(.body)
						.foregroundStyle(.primary)
						.lineLimit(1)
					
					HStack(spacing: 6) {
						Text("\(player.matchCount) match\(player.matchCount == 1 ? "" : "es")")
						if let bytes = player.estimatedBytes, bytes > 0 {
							Text("•")
							Text(bytes, format: .byteCount(style: .file))
						}
					}
					.font(.caption.monospacedDigit())
					.foregroundStyle(.secondary)
				}
				
				Spacer()
				
				Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
					.font(.system(size: 20))
					.foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
			.contentShape(Rectangle())
		}
		.buttonStyle(.reconCardPress)
	}
}
