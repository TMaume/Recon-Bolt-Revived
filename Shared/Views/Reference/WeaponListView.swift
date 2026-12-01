import SwiftUI
import ValorantAPI

struct WeaponListView: View {
	@Environment(\.colorScheme) private var colorScheme
	
	private static let categoryOrder: [WeaponInfo.Category] = [
		.sidearm, .smg, .shotgun, .rifle, .sniper, .heavy, .melee,
	]
	
	private let columns = [
		GridItem(.flexible(), spacing: 10),
		GridItem(.flexible(), spacing: 10),
	]
	
	var body: some View {
		AssetsUnwrappingView { assets in
			let grouped = categorizedWeapons(from: assets)
			
			ScrollView {
				LazyVStack(alignment: .leading, spacing: 20) {
					ForEach(grouped, id: \.category) { section in
						VStack(alignment: .leading, spacing: 10) {
							ReconSectionHeader(LocalizedStringKey(section.category.localizedTitle))
							
							LazyVGrid(columns: columns, spacing: 10) {
								ForEach(section.weapons) { weapon in
									NavigationLink(destination: WeaponInfoView(weapon: weapon)) {
										weaponCard(for: weapon)
									}
									.buttonStyle(.reconCardPress)
								}
							}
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
	
	private func weaponCard(for weapon: WeaponInfo) -> some View {
		let skinCount = max(0, weapon.skins.count - 2)
		
		return VStack(alignment: .leading, spacing: 8) {
			HStack(alignment: .center, spacing: 6) {
				Text(weapon.displayName)
					.font(.subheadline.weight(.bold))
					.foregroundStyle(.primary)
					.lineLimit(1)
				
				Spacer(minLength: 4)
				
				if let price = weapon.shopData?.price {
					Text(
						price == 0
						? String(localized: "Free", comment: "Weapon Reference: sidearm/melee price")
						: "\(price)"
					)
					.font(.caption2.weight(.bold).monospacedDigit())
					.foregroundStyle(.secondary)
					.padding(.horizontal, 7)
					.padding(.vertical, 3)
					.background(Color.tertiaryGroupedBackground, in: Capsule())
				}
			}
			
			ZStack {
				ReconAmbientWash(
					color: .accentColor,
					opacity: colorScheme == .dark ? Double(0.12) : Double(0.06),
					center: .center,
					radius: 90
				)
				
				weapon.displayIcon.view(bucket: .medium)
					.scaledToFit()
					.padding(.horizontal, 4)
			}
			.frame(height: 62)
			.frame(maxWidth: .infinity)
			
			HStack(spacing: 4) {
				Text("\(skinCount) skins", comment: "Weapon Reference: skin count subtitle")
					.font(.caption.monospacedDigit())
					.foregroundStyle(.secondary)
					.lineLimit(1)
				
				Spacer(minLength: 4)
				
				Image(systemName: "chevron.right")
					.font(.caption2.weight(.semibold))
					.foregroundStyle(.tertiary)
			}
		}
		.padding(12)
		.frame(maxWidth: .infinity, alignment: .leading)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		.contentShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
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
