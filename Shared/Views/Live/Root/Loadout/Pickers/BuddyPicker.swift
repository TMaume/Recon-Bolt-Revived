import SwiftUI
import ValorantAPI

struct BuddyPicker: View {
	var weapon: Weapon.ID
	@Binding var loadout: UpdatableLoadout
	var inventory: Inventory
	
	@State private var isAssigningBuddy = false
	@State private var buddyToAssign: BuddyLevel?
	@State private var search = ""
	@State private var cachedBuddyLevels: [BuddyLevel] = []
	
	@Environment(\.assets) private var assets
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	
	private struct CacheKey: Equatable {
		let ownedCount: Int
		let assetsVersion: AssetVersion?
	}
	
	private let columns = [
		GridItem(.flexible(), spacing: 10),
		GridItem(.flexible(), spacing: 10),
	]
	
	var body: some View {
		buddyList
			.confirmationDialog(
				Text("Out of instances!", comment: "Buddy Picker: alert shown when both instances of a buddy are in use"),
				isPresented: $isAssigningBuddy,
				titleVisibility: .visible,
				presenting: buddyToAssign
			) { level in
				let instances = inventory.buddies[level.id] ?? []
				ForEach(instances, id: \.self) { instance in
					if let currentOwner = loadout.currentWeapon(for: instance) {
						Button {
							guard var currentGun = loadout.guns[currentOwner],
							      var targetGun = loadout.guns[weapon] else { return }
							currentGun.buddy = nil
							targetGun.buddy = level.instance(instance)
							loadout.guns[currentOwner] = currentGun
							loadout.guns[weapon] = targetGun
							dismiss()
						} label: {
							let name = assets?.weapons[currentOwner]?.displayName ?? "Unknown Weapon"
							Text("Move from \(name)")
						}
					}
				}
			} message: { level in
				Text("Choose a weapon to take \(level.buddy.displayName) from.", comment: "Buddy Picker: alert shown when both instances of a buddy are in use")
			}
			.navigationTitle("Choose Buddy")
			.navigationBarTitleDisplayMode(.inline)
	}
	
	@ViewBuilder
	private var buddyList: some View {
		AssetsUnwrappingView { assets in
			let key = CacheKey(ownedCount: inventory.buddies.count, assetsVersion: assets.version)
			let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
			let baseLevels = cachedBuddyLevels.isEmpty
				? computeOwnedLevels(assets: assets)
				: cachedBuddyLevels
			let visible = query.isEmpty
				? baseLevels
				: baseLevels.filter { $0.buddy.displayName.localizedCaseInsensitiveContains(query) }
			let equippedSelection = loadout.guns[weapon]?.buddy?.instance
			
			ScrollView {
				VStack(spacing: 14) {
					LoadoutPickerSearchField(prompt: "Search buddies", text: $search)
					
					if query.isEmpty {
						Button {
							if var gun = loadout.guns[weapon] {
								gun.buddy = nil
								loadout.guns[weapon] = gun
							}
							dismiss()
						} label: {
							HStack(spacing: 12) {
								Image(systemName: "xmark")
									.font(.subheadline.weight(.semibold))
									.foregroundStyle(Color.accentColor)
									.frame(width: 28, height: 28)
									.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
								
								Text(String(localized: "No Buddy", comment: "Buddy picker: option at the top to select no buddy"))
									.font(.body.weight(.medium))
									.foregroundStyle(.primary)
								
								Spacer()
								
								if loadout.guns[weapon]?.buddy == nil {
									Image(systemName: "checkmark.circle.fill")
										.foregroundStyle(Color.accentColor)
								}
							}
							.padding(.horizontal, 14)
							.padding(.vertical, 12)
							.background(
								Color.secondaryGroupedBackground,
								in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
							)
							.cardStroke(AppRadius.card, colorScheme: colorScheme)
						}
						.buttonStyle(.tactileRow)
					}
					
					if visible.isEmpty {
						VStack(spacing: 6) {
							Text("No matching buddies")
								.font(.headline)
							Text("Try a different search.")
								.font(.subheadline)
								.foregroundStyle(.secondary)
						}
						.frame(maxWidth: .infinity)
						.padding(.vertical, 32)
						.background(
							Color.secondaryGroupedBackground,
							in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
						)
						.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
					} else {
						LazyVGrid(columns: columns, spacing: 10) {
							ForEach(visible) { level in
								let instances = inventory.buddies[level.id] ?? []
								let isSelected = instances.contains { $0 == equippedSelection }
								let status = availabilityStatus(for: instances, equippedHere: isSelected, assets: assets)
								
								Button {
									assign(level)
								} label: {
									VStack(spacing: 8) {
										level.buddy.displayIcon.view(bucket: .icon)
											.frame(width: 56, height: 56)
											.frame(maxWidth: .infinity)
											.overlay(alignment: .topTrailing) {
												if isSelected {
													Image(systemName: "checkmark.circle.fill")
														.font(.system(size: 18))
														.foregroundStyle(Color.accentColor)
												}
											}
										
										Text(level.buddy.displayName)
											.font(.caption.weight(.semibold))
											.foregroundStyle(.primary)
											.lineLimit(1)
										
										Text(status.label)
											.font(.caption2.weight(.medium))
											.foregroundStyle(status.color)
											.padding(.horizontal, 8)
											.padding(.vertical, 2)
											.background(status.color.opacity(0.12), in: Capsule())
											.lineLimit(1)
									}
									.padding(12)
									.frame(maxWidth: .infinity)
									.background(
										Color.secondaryGroupedBackground,
										in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
									)
									.overlay {
										RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
											.strokeBorder(
												isSelected ? Color.accentColor : Color.cardBorder(for: colorScheme),
												lineWidth: isSelected ? 1.5 : 0.5
											)
									}
								}
								.buttonStyle(.tactileRow)
							}
						}
					}
					
					Text("\(inventory.buddies.count)/\(assets.buddies.count) owned")
						.font(.caption.monospacedDigit())
						.foregroundStyle(.secondary)
						.frame(maxWidth: .infinity, alignment: .leading)
						.padding(.horizontal, 4)
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.task(id: key) {
				cachedBuddyLevels = computeOwnedLevels(assets: assets)
			}
		}
	}
	
	private func computeOwnedLevels(assets: AssetCollection) -> [BuddyLevel] {
		var levelsByID: [Weapon.Buddy.Level.ID: BuddyLevel] = [:]
		levelsByID.reserveCapacity(assets.buddies.count)
		for buddy in assets.buddies.values {
			let level = BuddyLevel(buddy)
			levelsByID[level.id] = level
		}
		return inventory.buddies.keys
			.compactMap { levelsByID[$0] }
			.sorted(on: \.sortValue)
	}
	
	private func availabilityStatus(
		for instances: [Weapon.Buddy.Instance.ID],
		equippedHere: Bool,
		assets: AssetCollection
	) -> (label: String, color: Color) {
		let freeCount = instances.count { loadout.currentWeapon(for: $0) == nil }
		if freeCount > 0 {
			return ("\(freeCount) free", .valorantPositive)
		}
		if equippedHere {
			return ("Equipped", .accentColor)
		}
		let owners = instances.compactMap { loadout.currentWeapon(for: $0) }
		if let firstOwner = owners.first, let name = assets.weapons[firstOwner]?.displayName {
			return (owners.count == 1 ? "Equipped: \(name)" : "In use", .orange)
		}
		return ("In use", .orange)
	}
	
	func assign(_ level: BuddyLevel) {
		let instances = inventory.buddies[level.id] ?? []
		let unassigned = instances.first { instance in
			return loadout.currentWeapon(for: instance) == nil
		}
		
		if let instance = unassigned {
			guard var gun = loadout.guns[weapon] else { return }
			gun.buddy = level.instance(instance)
			loadout.guns[weapon] = gun
			dismiss()
		} else {
			buddyToAssign = level
			isAssigningBuddy = true
		}
	}
}

extension BuddyLevel: SearchableAsset {
	var searchableText: String { buddy.displayName }
}
