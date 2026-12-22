import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

enum CollectionCategory: String, CaseIterable, Identifiable {
	case skins = "Skins"
	case buddies = "Buddies"
	case banners = "Banners"
	
	var id: String { rawValue }
	
	var localizedTitle: LocalizedStringKey {
		LocalizedStringKey(rawValue)
	}
	
	var localizedName: String {
		switch self {
		case .skins: return String(localized: "Skins")
		case .buddies: return String(localized: "Buddies")
		case .banners: return String(localized: "Banners")
		}
	}
	
	var symbol: String {
		switch self {
		case .skins: return "square.stack.3d.up.fill"
		case .buddies: return "tag.fill"
		case .banners: return "rectangle.stack.person.crop.fill"
		}
	}
}

enum CollectionSortOption: String, CaseIterable, Identifiable {
	case rarity = "Rarity"
	case weapon = "Weapon"
	case name = "Name"
	
	var id: String { rawValue }
	var localizedTitle: LocalizedStringKey { LocalizedStringKey(rawValue) }
}

enum CollectionBuddySortOption: String, CaseIterable, Identifiable {
	case name = "Name"
	case quantity = "Most Owned"
	
	var id: String { rawValue }
	var localizedTitle: LocalizedStringKey { LocalizedStringKey(rawValue) }
}

enum CollectionBannerSortOption: String, CaseIterable, Identifiable {
	case nameAsc = "Name (A–Z)"
	case nameDesc = "Name (Z–A)"
	
	var id: String { rawValue }
	var localizedTitle: LocalizedStringKey { LocalizedStringKey(rawValue) }
}

struct OwnedCollectionSkinItem: Identifiable {
	let skin: WeaponSkin
	let weapon: WeaponInfo
	let tier: ContentTier?
	let estimatedVP: Int
	
	var id: WeaponSkin.ID { skin.id }
}

struct OwnedCollectionBuddyItem: Identifiable {
	let id: Weapon.Buddy.ID
	let buddy: BuddyInfo
	let level: BuddyLevel
	let ownedCount: Int
}

struct OwnedCollectionCardItem: Identifiable {
	let card: PlayerCardInfo
	
	var id: PlayerCard.ID { card.id }
}

struct CollectionSummaryHeroCard: View {
	let category: CollectionCategory
	let skinCount: Int
	let totalEstimatedVP: Int
	let availableTiers: [ContentTier]
	let tierCounts: [ContentTier.ID?: Int]
	let buddyCount: Int
	let buddyInstanceCount: Int
	let bannerCount: Int
	
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		VStack(alignment: .leading, spacing: 12) {
			HStack(spacing: 14) {
				Image(systemName: category.symbol)
					.font(.system(size: 18, weight: .bold))
					.foregroundStyle(Color.accentColor)
					.frame(width: 42, height: 42)
					.background(
						Color.accentColor.opacity(Double(0.14)),
						in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
					)
				
				VStack(alignment: .leading, spacing: 3) {
					Text(headlineTitle)
						.font(.title3.weight(.bold).monospacedDigit())
						.foregroundStyle(.primary)
					Text(subtitleText)
						.font(.caption.weight(.semibold).monospacedDigit())
						.foregroundStyle(.secondary)
				}
				
				Spacer()
			}
			
			if category == .skins, !availableTiers.isEmpty {
				ScrollView(.horizontal, showsIndicators: false) {
					HStack(spacing: 8) {
						ForEach(availableTiers) { tier in
							let count = tierCounts[tier.id] ?? 0
							if count > 0 {
								let tint = tier.color?.opaque() ?? Color.secondary
								HStack(spacing: 5) {
									tier.displayIcon.view(bucket: .icon)
										.frame(width: 14, height: 14)
									Text("\(count)")
										.font(.caption2.weight(.bold).monospacedDigit())
										.foregroundStyle(.primary)
								}
								.padding(.horizontal, 9)
								.padding(.vertical, 5)
								.background(tint.opacity(Double(0.16)), in: Capsule())
							}
						}
					}
				}
			}
		}
		.padding(16)
		.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme, accentTint: .accentColor)
	}
	
	private var headlineTitle: String {
		switch category {
		case .skins:
			return String(localized: "\(skinCount) Owned Skins")
		case .buddies:
			return String(localized: "\(buddyCount) Owned Gun Buddies")
		case .banners:
			return String(localized: "\(bannerCount) Owned Banners")
		}
	}
	
	private var subtitleText: String {
		switch category {
		case .skins:
			return String(localized: "Est. Value ~\(totalEstimatedVP.formatted()) VP")
		case .buddies:
			return String(localized: "\(buddyInstanceCount) Total Instances")
		case .banners:
			return String(localized: "Player Cards in your inventory")
		}
	}
}

struct CollectionSkinCard: View, Equatable {
	let item: OwnedCollectionSkinItem
	let inventory: Inventory?
	@Environment(\.colorScheme) private var colorScheme
	
	static func == (lhs: CollectionSkinCard, rhs: CollectionSkinCard) -> Bool {
		lhs.item.id == rhs.item.id
	}
	
	var body: some View {
		let tierColor = item.tier?.color?.opaque()
		let shape = RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
		NavigationLink {
			SkinDetailsView(skin: item.skin, inventory: inventory)
		} label: {
			VStack(alignment: .leading, spacing: 10) {
				HStack(alignment: .center) {
					if let tier = item.tier {
						tier.displayIcon.view(bucket: .icon)
							.frame(width: 18, height: 18)
					} else {
						Color.clear.frame(width: 18, height: 18)
					}
					Spacer()
					Text(item.weapon.displayName)
						.font(.caption2.weight(.semibold))
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
				
				let chroma = item.skin.chromas.first
				(chroma?.fullRender ?? chroma?.displayIcon ?? item.skin.displayIcon)?
					.view(bucket: .widgetCard)
					.frame(height: 62)
					.frame(maxWidth: .infinity)
					.padding(.horizontal, 4)
				
				Text(item.skin.displayName)
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.primary)
					.multilineTextAlignment(.leading)
					.lineLimit(2)
					.frame(maxWidth: .infinity, alignment: .leading)
			}
			.padding(12)
			.frame(maxWidth: .infinity, minHeight: 158, alignment: .topLeading)
			.background(Color.secondaryGroupedBackground, in: shape)
			.overlay {
				shape.strokeBorder(
					(tierColor ?? Color.primary).opacity(Double(tierColor != nil ? (colorScheme == .dark ? 0.35 : 0.28) : 0.10)),
					lineWidth: 0.75
				)
			}
		}
		.buttonStyle(.reconCardPress)
	}
}

struct CollectionBuddyCard: View, Equatable {
	let item: OwnedCollectionBuddyItem
	let onTap: () -> Void
	@Environment(\.colorScheme) private var colorScheme
	
	static func == (lhs: CollectionBuddyCard, rhs: CollectionBuddyCard) -> Bool {
		lhs.item.id == rhs.item.id && lhs.item.ownedCount == rhs.item.ownedCount
	}
	
	var body: some View {
		Button(action: onTap) {
			VStack(spacing: 8) {
				ZStack(alignment: .topTrailing) {
					item.buddy.displayIcon.view(bucket: .icon)
						.frame(height: 64)
						.frame(maxWidth: .infinity)
						.padding(.top, 4)
					
					if item.ownedCount > 1 {
						Text("×\(item.ownedCount)")
							.font(.caption2.weight(.bold).monospacedDigit())
							.foregroundStyle(.white)
							.padding(.horizontal, 6)
							.padding(.vertical, 2)
							.background(Color.accentColor, in: Capsule())
					}
				}
				
				Text(item.buddy.displayName)
					.font(.caption.weight(.semibold))
					.foregroundStyle(.primary)
					.multilineTextAlignment(.center)
					.lineLimit(2)
					.frame(maxWidth: .infinity)
			}
			.padding(10)
			.frame(maxWidth: .infinity, minHeight: 126, alignment: .top)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		}
		.buttonStyle(.reconCardPress)
	}
}

struct CollectionBannerCard: View, Equatable {
	let item: OwnedCollectionCardItem
	let onTap: () -> Void
	@Environment(\.colorScheme) private var colorScheme
	
	static func == (lhs: CollectionBannerCard, rhs: CollectionBannerCard) -> Bool {
		lhs.item.id == rhs.item.id
	}
	
	var body: some View {
		Button(action: onTap) {
			VStack(alignment: .leading, spacing: 0) {
				Color.tertiaryGroupedBackground
					.aspectRatio(452.0 / 128.0, contentMode: .fit)
					.frame(maxWidth: .infinity)
					.overlay {
						item.card.wideArt.view(bucket: .banner)
							.scaledToFill()
					}
					.clipped()
				
				HStack(spacing: 8) {
					Text(item.card.displayName)
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.primary)
						.lineLimit(1)
					Spacer()
					Image(systemName: "chevron.right")
						.font(.caption2.weight(.semibold))
						.foregroundStyle(.tertiary)
				}
				.padding(.horizontal, 12)
				.padding(.vertical, 10)
			}
			.clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		}
		.buttonStyle(.reconCardPress)
	}
}
