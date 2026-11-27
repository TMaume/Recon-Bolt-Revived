import SwiftUI
import ValorantAPI

struct WeaponLoadoutView: View {
	@Binding var loadout: UpdatableLoadout
	var inventory: Inventory
	
	@Environment(\.assets) private var assets
	
	private struct WeaponCategoryGroup: Identifiable {
		let id: String
		let title: LocalizedStringKey
		let weapons: [Weapon.ID]
	}
	
	private static let categorySpecs: [(id: String, title: LocalizedStringKey, categories: Set<WeaponInfo.Category>)] = [
		("sidearms", "Sidearms", [.sidearm]),
		("smgs", "SMGs", [.smg]),
		("shotguns", "Shotguns", [.shotgun]),
		("rifles", "Rifles", [.rifle]),
		("snipers", "Sniper Rifles", [.sniper]),
		("heavy", "Machine Guns", [.heavy]),
		("melee", "Melee", [.melee]),
	]
	
	private var categoryGroups: [WeaponCategoryGroup] {
		let availableIDs = Weapon.ID.orderInCollection.filter { loadout.guns[$0] != nil }
		guard let assets else {
			return [WeaponCategoryGroup(id: "all", title: "Arsenal", weapons: availableIDs)]
		}
		
		var remaining = Set(availableIDs)
		var groups: [WeaponCategoryGroup] = []
		for spec in Self.categorySpecs {
			let matching = availableIDs.filter { gunID in
				guard let weapon = assets.weapons[gunID] else { return false }
				return spec.categories.contains(weapon.category)
			}
			if !matching.isEmpty {
				groups.append(WeaponCategoryGroup(id: spec.id, title: spec.title, weapons: matching))
				remaining.subtract(matching)
			}
		}
		
		let leftovers = availableIDs.filter { remaining.contains($0) }
		if !leftovers.isEmpty {
			groups.append(WeaponCategoryGroup(id: "other", title: "Other", weapons: leftovers))
		}
		return groups
	}
	
	private let columns = [
		GridItem(.flexible(), spacing: 10),
		GridItem(.flexible(), spacing: 10),
	]
	
	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 18) {
				ForEach(categoryGroups) { group in
					VStack(alignment: .leading, spacing: 8) {
						Text(group.title)
							.font(.footnote.weight(.semibold))
							.foregroundStyle(.secondary)
							.textCase(.uppercase)
							.padding(.horizontal, 4)
						
						LazyVGrid(columns: columns, spacing: 10) {
							ForEach(group.weapons, id: \.self) { gunID in
								if let gun = Binding($loadout[dynamicMember: \.guns[gunID]]) {
									GunCell(gun: gun, loadout: $loadout, inventory: inventory)
								}
							}
						}
					}
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Weapons")
	}
	
	struct GunCell: View {
		@Binding var gun: Loadout.Gun
		@Binding var loadout: UpdatableLoadout
		var inventory: Inventory
		
		@Environment(\.assets) private var assets
		@Environment(\.colorScheme) private var colorScheme
		
		var body: some View {
			if let resolved = assets?.resolveSkin(gun.skin.level) {
				let weapon = assets?.weapons[gun.id]
				let chroma = resolved.chroma(gun.skin.chroma)
				let icon = chroma?.fullRender ?? chroma?.displayIcon ?? resolved.displayIcon
				let tier = resolved.skin.contentTierID.flatMap { assets?.contentTiers[$0] }
				let tierColor = tier?.color?.opaque()
				let buddyIcon = gun.buddy.flatMap { assets?.buddies[$0.buddy]?.displayIcon }
				
				NavigationLink {
					GunCustomizer(gun: $gun, loadout: $loadout, resolved: resolved, inventory: inventory)
				} label: {
					VStack(alignment: .leading, spacing: 8) {
						HStack(spacing: 6) {
							Text(weapon?.displayName ?? "")
								.font(.caption.weight(.semibold))
								.foregroundStyle(.secondary)
								.lineLimit(1)
							
							Spacer(minLength: 4)
							
							if let tier {
								tier.displayIcon.view(bucket: .icon)
									.frame(width: 14, height: 14)
							}
						}
						
						icon.view(bucket: .banner)
							.frame(height: 58)
							.frame(maxWidth: .infinity)
							.overlay(alignment: .bottomTrailing) {
								if let buddyIcon {
									buddyIcon.view(bucket: .icon)
										.frame(width: 26, height: 26)
										.padding(2)
										.background(
											Color.tertiaryGroupedBackground.opacity(0.9),
											in: RoundedRectangle(cornerRadius: 6, style: .continuous)
										)
								}
							}
						
						Text(resolved.skin.displayName)
							.font(.caption.weight(.semibold))
							.foregroundStyle(.primary)
							.lineLimit(1)
					}
					.padding(12)
					.frame(maxWidth: .infinity, alignment: .leading)
					.background {
						ZStack {
							Color.secondaryGroupedBackground
							if let tierColor {
								tierColor.opacity(colorScheme == .dark ? 0.08 : 0.05)
							}
						}
						.clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
					}
					.overlay {
						RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
							.strokeBorder(
								tierColor?.opacity(colorScheme == .dark ? 0.28 : 0.22)
									?? Color.cardBorder(for: colorScheme),
								lineWidth: tierColor != nil ? 0.75 : 0.5
							)
					}
				}
				.buttonStyle(.tactileRow)
			}
		}
	}
}

#if DEBUG
struct WeaponLoadoutView_Previews: PreviewProvider {
	static var previews: some View {
		WeaponLoadoutView(
			loadout: .constant(.init(PreviewData.loadout)),
			inventory: PreviewData.inventory
		)
		.withToolbar()
    }
}
#endif
