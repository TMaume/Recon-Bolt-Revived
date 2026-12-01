import SwiftUI
import ValorantAPI

struct WeaponListView: View {
	@Environment(\.colorScheme) private var colorScheme
	@ScaledMetric(relativeTo: .title2) private var weaponIconHeight = 34
	
	private static let categoryOrder: [WeaponInfo.Category] = [
		.sidearm, .smg, .shotgun, .rifle, .sniper, .heavy, .melee,
	]
	
	var body: some View {
		AssetsUnwrappingView { assets in
			let grouped = categorizedWeapons(from: assets)
			
			ScrollView {
				LazyVStack(alignment: .leading, spacing: 18) {
					ForEach(grouped, id: \.category) { section in
						VStack(alignment: .leading, spacing: 8) {
							Text(section.category.localizedTitle)
								.font(.headline)
								.padding(.horizontal, 4)
							
							VStack(spacing: 0) {
								ForEach(section.weapons.indexed(), id: \.element.id) { index, weapon in
									if index > 0 {
										Divider()
											.padding(.leading, 16)
									}
									
									NavigationLink(destination: WeaponInfoView(weapon: weapon)) {
										row(for: weapon)
									}
									.buttonStyle(.tactileRow)
								}
							}
							.background(
								Color.secondaryGroupedBackground,
								in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
							)
							.cardStroke(AppRadius.card, colorScheme: colorScheme)
						}
					}
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 12)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
		}
		.navigationTitle("Weapons")
	}
	
	private func categorizedWeapons(from assets: AssetCollection) -> [(category: WeaponInfo.Category, weapons: [WeaponInfo])] {
		let orderedWeapons = Weapon.ID.orderInCollection.compactMap { assets.weapons[$0] }
		let byCategory = Dictionary(grouping: orderedWeapons, by: \.category)
		let extraCategories = byCategory.keys
			.filter { !Self.categoryOrder.contains($0) }
			.sorted { $0.rawValue < $1.rawValue }
		
		return (Self.categoryOrder + extraCategories).compactMap { category in
			guard let weapons = byCategory[category], !weapons.isEmpty else { return nil }
			return (category, weapons)
		}
	}
	
	func row(for weapon: WeaponInfo) -> some View {
		HStack(spacing: 12) {
			VStack(alignment: .leading, spacing: 3) {
				Text(weapon.displayName)
					.font(.headline)
					.foregroundStyle(.primary)
				
				HStack(spacing: 6) {
					if let price = weapon.shopData?.price {
						Text(
							price == 0
							? String(localized: "Free", comment: "Weapon Reference: sidearm/melee price")
							: String(localized: "\(price) credits", comment: "Weapon Reference: price")
						)
					}
					
					if weapon.shopData != nil {
						Text("•")
							.foregroundStyle(.tertiary)
					}
					
					let skinCount = max(0, weapon.skins.count - 2)
					Text("\(skinCount) skins", comment: "Weapon Reference: skin count subtitle")
				}
				.font(.caption)
				.foregroundStyle(.secondary)
				.monospacedDigit()
			}
			
			Spacer(minLength: 8)
			
			WeaponImage.killStreamIcon(weapon.id)
				.frame(maxWidth: 120, maxHeight: weaponIconHeight)
				.foregroundColor(.valorantRed)
			
			Image(systemName: "chevron.right")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.tertiary)
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 12)
		.contentShape(Rectangle())
	}
}

private extension WeaponInfo.Category {
	var localizedTitle: String {
		switch self {
		case .sidearm:
			return String(localized: "Sidearms", comment: "Weapon Reference: category")
		case .smg:
			return String(localized: "SMGs", comment: "Weapon Reference: category")
		case .shotgun:
			return String(localized: "Shotguns", comment: "Weapon Reference: category")
		case .rifle:
			return String(localized: "Rifles", comment: "Weapon Reference: category")
		case .sniper:
			return String(localized: "Sniper Rifles", comment: "Weapon Reference: category")
		case .heavy:
			return String(localized: "Heavy", comment: "Weapon Reference: category")
		case .melee:
			return String(localized: "Melee", comment: "Weapon Reference: category")
		default:
			return rawValue
		}
	}
}

#if DEBUG
struct WeaponListView_Previews: PreviewProvider {
	static var previews: some View {
		WeaponListView()
			.withToolbar()
	}
}
#endif
