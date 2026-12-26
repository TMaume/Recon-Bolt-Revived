import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct StudioVisualPickerRow: View {
	let title: LocalizedStringKey
	let valueText: String
	let image: AssetImage?
	let fallbackIcon: String
	let action: () -> Void
	
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		Button(action: action) {
			HStack(spacing: 12) {
				Text(title)
					.font(.body)
					.foregroundStyle(.primary)
					.lineLimit(1)
					.fixedSize(horizontal: true, vertical: false)
				
				Spacer(minLength: 8)
				
				HStack(spacing: 8) {
					Text(valueText)
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.lineLimit(1)
					
					Group {
						if let image {
							image.view(bucket: .icon)
								.scaledToFill()
						} else {
							Image(systemName: fallbackIcon)
								.font(.caption.weight(.semibold))
								.foregroundStyle(.secondary)
						}
					}
					.frame(width: 28, height: 28)
					.background(Color.tertiaryGroupedBackground)
					.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
					.overlay {
						RoundedRectangle(cornerRadius: 6, style: .continuous)
							.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.5)
					}
					
					Image(systemName: "chevron.right")
						.font(.caption2.weight(.bold))
						.foregroundStyle(.tertiary)
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 10)
			.contentShape(Rectangle())
		}
		.buttonStyle(.reconCardPress)
	}
}

struct StudioPlayerCardPickerSheet: View {
	let cards: [PlayerCardInfo]
	@Binding var selectedRawID: String
	let inventory: Inventory?
	
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	@State private var search = ""
	@State private var filteredCards: [PlayerCardInfo]
	
	private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)
	
	init(cards: [PlayerCardInfo], selectedRawID: Binding<String>, inventory: Inventory?) {
		self.cards = cards
		self._selectedRawID = selectedRawID
		self.inventory = inventory
		self._filteredCards = State(initialValue: cards)
	}
	
	var body: some View {
		NavigationStack {
			ScrollView {
				LazyVStack(spacing: 12) {
					LoadoutPickerSearchField(prompt: "Search player cards", text: $search)
					
					resetRow(
						title: "Equipped Card",
						subtitle: "Use your current in-game card",
						icon: "person.crop.rectangle",
						isSelected: selectedRawID.isEmpty
					) {
						selectedRawID = ""
						dismiss()
					}
					
					LazyVGrid(columns: columns, spacing: 8) {
						ForEach(filteredCards) { card in
							let isSelected = selectedRawID == card.id.description
							let isOwned = inventory?.owns(card.id) == true
							Button {
								selectedRawID = card.id.description
								dismiss()
							} label: {
								VStack(spacing: 4) {
									ZStack(alignment: .topTrailing) {
										card.smallArt.view(bucket: .icon)
											.aspectRatio(1, contentMode: .fit)
											.clipShape(RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
										if isOwned {
											Image(systemName: "checkmark.circle.fill")
												.font(.caption2)
												.foregroundStyle(Color.valorantPositive, .white)
												.padding(4)
										}
									}
									Text(card.displayName)
										.font(.caption2.weight(isSelected ? .bold : .medium))
										.foregroundStyle(.primary)
										.lineLimit(1)
								}
								.padding(6)
								.reconSurface(
									radius: AppRadius.card,
									colorScheme: colorScheme,
									accentTint: isSelected ? appAccent : nil
								)
								.overlay {
									if isSelected {
										RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
											.strokeBorder(appAccent, lineWidth: 1.5)
									}
								}
							}
							.buttonStyle(.reconCardPress)
						}
					}
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle("Player Card")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button("Close") { dismiss() }
				}
			}
			.task(id: search) {
				if search.isEmpty {
					filteredCards = cards
					return
				}
				try? await Task.sleep(nanoseconds: 120_000_000)
				guard !Task.isCancelled else { return }
				let needle = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
				let source = cards
				let matches = await Task.detached(priority: .userInitiated) {
					source.filter { $0.displayName.lowercased().contains(needle) }
				}.value
				guard !Task.isCancelled else { return }
				filteredCards = matches
			}
		}
	}
}

struct StudioBuddyPickerSheet: View {
	let buddies: [BuddyInfo]
	@Binding var selectedRawID: String
	let inventory: Inventory?
	
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	@State private var search = ""
	@State private var filteredBuddies: [BuddyInfo]
	
	private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)
	
	init(buddies: [BuddyInfo], selectedRawID: Binding<String>, inventory: Inventory?) {
		self.buddies = buddies
		self._selectedRawID = selectedRawID
		self.inventory = inventory
		self._filteredBuddies = State(initialValue: buddies)
	}
	
	var body: some View {
		NavigationStack {
			ScrollView {
				LazyVStack(spacing: 12) {
					LoadoutPickerSearchField(prompt: "Search gun buddies", text: $search)
					
					resetRow(
						title: "None",
						subtitle: "Hide gun buddy from card",
						icon: "nosign",
						isSelected: selectedRawID.isEmpty
					) {
						selectedRawID = ""
						dismiss()
					}
					
					LazyVGrid(columns: columns, spacing: 8) {
						ForEach(filteredBuddies) { buddy in
							let isSelected = selectedRawID == buddy.id.description
							Button {
								selectedRawID = buddy.id.description
								dismiss()
							} label: {
								VStack(spacing: 4) {
									buddy.displayIcon.view(bucket: .icon)
										.scaledToFit()
										.frame(height: 56)
										.frame(maxWidth: .infinity)
									Text(buddy.displayName)
										.font(.caption2.weight(isSelected ? .bold : .medium))
										.foregroundStyle(.primary)
										.lineLimit(1)
								}
								.padding(8)
								.reconSurface(
									radius: AppRadius.card,
									colorScheme: colorScheme,
									accentTint: isSelected ? appAccent : nil
								)
								.overlay {
									if isSelected {
										RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
											.strokeBorder(appAccent, lineWidth: 1.5)
									}
								}
							}
							.buttonStyle(.reconCardPress)
						}
					}
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle("Gun Buddy")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button("Close") { dismiss() }
				}
			}
			.task(id: search) {
				if search.isEmpty {
					filteredBuddies = buddies
					return
				}
				try? await Task.sleep(nanoseconds: 120_000_000)
				guard !Task.isCancelled else { return }
				let needle = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
				let source = buddies
				let matches = await Task.detached(priority: .userInitiated) {
					source.filter { $0.displayName.lowercased().contains(needle) }
				}.value
				guard !Task.isCancelled else { return }
				filteredBuddies = matches
			}
		}
	}
}

struct StudioWeaponSkinPickerSheet: View {
	let title: LocalizedStringKey
	let skins: [WeaponSkin]
	@Binding var selectedRawID: String
	let inventory: Inventory?
	
	@Environment(\.dismiss) private var dismiss
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	@State private var search = ""
	@State private var filteredSkins: [WeaponSkin]
	
	init(
		title: LocalizedStringKey,
		skins: [WeaponSkin],
		selectedRawID: Binding<String>,
		inventory: Inventory?
	) {
		self.title = title
		self.skins = skins
		self._selectedRawID = selectedRawID
		self.inventory = inventory
		self._filteredSkins = State(initialValue: skins)
	}
	
	var body: some View {
		NavigationStack {
			ScrollView {
				LazyVStack(spacing: 0) {
					LoadoutPickerSearchField(prompt: "Search skins", text: $search)
						.padding(.bottom, 12)
					
					resetRow(
						title: "Standard (No Skin)",
						subtitle: "Show the default weapon model",
						icon: "circle.dashed",
						isSelected: selectedRawID.isEmpty
					) {
						selectedRawID = ""
						dismiss()
					}
					.padding(.bottom, 12)
					
					ForEach(Array(filteredSkins.enumerated()), id: \.element.id) { index, skin in
						let isSelected = selectedRawID == skin.id.description
						let isOwned = inventory.map { inv in skin.levels.contains { inv.owns($0.id) } } ?? false
						let tierIcon = skin.contentTierID.flatMap { assets?.contentTiers[$0]?.displayIcon }
						Button {
							selectedRawID = skin.id.description
							dismiss()
						} label: {
							HStack(spacing: 12) {
								(skin.chromas.first?.fullRender ?? skin.displayIcon)?.view(bucket: .banner)
									.scaledToFit()
									.frame(width: 82, height: 34)
								
								VStack(alignment: .leading, spacing: 2) {
									HStack(spacing: 5) {
										if let tierIcon {
											tierIcon.view(bucket: .icon)
												.frame(width: 14, height: 14)
										}
										Text(skin.displayName)
											.font(.subheadline.weight(isSelected ? .bold : .medium))
											.foregroundStyle(.primary)
											.lineLimit(1)
									}
									if isOwned {
										Text("Owned")
											.font(.caption2.weight(.semibold))
											.foregroundStyle(Color.valorantPositive)
									}
								}
								
								Spacer(minLength: 4)
								
								if isSelected {
									Image(systemName: "checkmark.circle.fill")
										.foregroundStyle(appAccent)
								}
							}
							.padding(.horizontal, 14)
							.padding(.vertical, 10)
							.contentShape(Rectangle())
							.reconGroupedRow(
								position: .forIndex(index, count: filteredSkins.count),
								radius: AppRadius.largeCard,
								colorScheme: colorScheme,
								dividerLeadingInset: 108
							)
						}
						.buttonStyle(.reconCardPress)
					}
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle(title)
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button("Close") { dismiss() }
				}
			}
			.task(id: search) {
				if search.isEmpty {
					filteredSkins = skins
					return
				}
				try? await Task.sleep(nanoseconds: 120_000_000)
				guard !Task.isCancelled else { return }
				let needle = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
				let source = skins
				let matches = await Task.detached(priority: .userInitiated) {
					source.filter { $0.displayName.lowercased().contains(needle) }
				}.value
				guard !Task.isCancelled else { return }
				filteredSkins = matches
			}
		}
	}
}

struct StudioAgentPickerSheet: View {
	let agents: [AgentInfo]
	@Binding var selectedRawID: String
	
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	@State private var search = ""
	
	private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)
	
	private var filtered: [AgentInfo] {
		let needle = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
		guard !needle.isEmpty else { return agents }
		return agents.filter { $0.displayName.lowercased().contains(needle) }
	}
	
	var body: some View {
		NavigationStack {
			ScrollView {
				LazyVStack(spacing: 12) {
					LoadoutPickerSearchField(prompt: "Search agents", text: $search)
					LazyVGrid(columns: columns, spacing: 8) {
						ForEach(filtered) { agent in
							let isSelected = selectedRawID == agent.id.description
							Button {
								selectedRawID = agent.id.description
								dismiss()
							} label: {
								VStack(spacing: 4) {
									agent.displayIcon.view(bucket: .icon)
										.frame(width: 56, height: 56)
										.clipShape(RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
									Text(agent.displayName)
										.font(.caption.weight(isSelected ? .bold : .medium))
										.foregroundStyle(.primary)
										.lineLimit(1)
								}
								.padding(8)
								.frame(maxWidth: .infinity)
								.reconSurface(
									radius: AppRadius.card,
									colorScheme: colorScheme,
									accentTint: isSelected ? appAccent : nil
								)
								.overlay {
									if isSelected {
										RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
											.strokeBorder(appAccent, lineWidth: 1.5)
									}
								}
							}
							.buttonStyle(.reconCardPress)
						}
					}
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle("Agent")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button("Close") { dismiss() }
				}
			}
		}
	}
}

struct StudioMapPickerSheet: View {
	let maps: [MapInfo]
	@Binding var selectedRawID: String
	
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	@State private var search = ""
	
	private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 2)
	
	private var filtered: [MapInfo] {
		let needle = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
		guard !needle.isEmpty else { return maps }
		return maps.filter { $0.displayName.lowercased().contains(needle) }
	}
	
	var body: some View {
		NavigationStack {
			ScrollView {
				LazyVStack(spacing: 12) {
					LoadoutPickerSearchField(prompt: "Search maps", text: $search)
					
					resetRow(
						title: "None",
						subtitle: "Hide favorite map from card",
						icon: "nosign",
						isSelected: selectedRawID.isEmpty
					) {
						selectedRawID = ""
						dismiss()
					}
					
					LazyVGrid(columns: columns, spacing: 8) {
						ForEach(filtered) { map in
							let isSelected = selectedRawID == "\(map.id)"
							Button {
								selectedRawID = "\(map.id)"
								dismiss()
							} label: {
								ZStack(alignment: .bottomLeading) {
									map.listViewIcon.view(bucket: .banner)
										.aspectRatio(16 / 9, contentMode: .fill)
										.frame(height: 82)
										.clipped()
									LinearGradient(
										colors: [.clear, .black.opacity(Double(0.75))],
										startPoint: .top,
										endPoint: .bottom
									)
									Text(map.displayName)
										.font(.caption.weight(.bold))
										.foregroundStyle(.white)
										.padding(8)
								}
								.clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
								.overlay {
									RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
										.strokeBorder(isSelected ? appAccent : Color.cardBorder(for: colorScheme), lineWidth: isSelected ? 2 : 0.75)
								}
							}
							.buttonStyle(.reconCardPress)
						}
					}
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle("Favorite Map")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button("Close") { dismiss() }
				}
			}
		}
	}
}

private func resetRow(
	title: LocalizedStringKey,
	subtitle: LocalizedStringKey,
	icon: String,
	isSelected: Bool,
	action: @escaping () -> Void
) -> some View {
	Button(action: action) {
		StudioResetRowContent(title: title, subtitle: subtitle, icon: icon, isSelected: isSelected)
	}
	.buttonStyle(.reconCardPress)
}

private struct StudioResetRowContent: View {
	let title: LocalizedStringKey
	let subtitle: LocalizedStringKey
	let icon: String
	let isSelected: Bool
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	var body: some View {
		HStack(spacing: 12) {
			Image(systemName: icon)
				.font(.subheadline.weight(.bold))
				.foregroundStyle(isSelected ? appAccent : .secondary)
				.frame(width: 34, height: 34)
				.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
			VStack(alignment: .leading, spacing: 1) {
				Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
				Text(subtitle).font(.caption).foregroundStyle(.secondary)
			}
			Spacer()
			if isSelected {
				Image(systemName: "checkmark.circle.fill").foregroundStyle(appAccent)
			}
		}
		.padding(12)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
	}
}
