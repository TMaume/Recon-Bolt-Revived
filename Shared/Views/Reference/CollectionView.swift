import SwiftUI
import ValorantAPI

private enum CollectionSortOption: String, CaseIterable, Identifiable {
	case rarity = "Rarity"
	case weapon = "Weapon"
	case name = "Name"
	
	var id: String { rawValue }
}

private struct OwnedCollectionSkinItem: Identifiable {
	let skin: WeaponSkin
	let weapon: WeaponInfo
	let tier: ContentTier?
	let estimatedVP: Int
	
	var id: WeaponSkin.ID { skin.id }
}

struct CollectionView: View {
	let userID: User.ID?
	
	@EnvironmentObject private var favoritesManager: FavoritesManager
	@Environment(\.assets) private var assets
	@Environment(\.valorantLoad) private var load
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var searchQuery = ""
	@State private var selectedWeaponID: Weapon.ID?
	@State private var selectedTierID: ContentTier.ID?
	@State private var sortOption: CollectionSortOption = .rarity
	@State private var allOwnedItems: [OwnedCollectionSkinItem] = []
	@State private var filteredItems: [OwnedCollectionSkinItem] = []
	@State private var availableWeapons: [WeaponInfo] = []
	@State private var availableTiers: [ContentTier] = []
	@State private var totalEstimatedVP = 0
	@State private var isRefreshing = false
	@State private var isBuildingCollection = false
	@State private var inventoryGeneration = 0
	@State private var visibleLimit = 40
	
	private struct BuildKey: Equatable {
		var hasInventory: Bool
		var inventoryGeneration: Int
		var assetVersion: AssetVersion?
	}
	
	private struct FilterKey: Equatable {
		var searchQuery: String
		var selectedWeaponID: Weapon.ID?
		var selectedTierID: ContentTier.ID?
		var sortOption: CollectionSortOption
	}
	
	private let gridColumns = [
		GridItem(.flexible(), spacing: 12),
		GridItem(.flexible(), spacing: 12),
	]
	
	private var inventory: Inventory? {
		favoritesManager.inventory(for: userID)
	}
	
	var body: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 16) {
				if userID == nil {
					signedOutCard
				} else if inventory == nil || (isBuildingCollection && allOwnedItems.isEmpty) {
					loadingCard
				} else if allOwnedItems.isEmpty {
					emptyCollectionCard
				} else {
					summaryHeroCard
					filterControls
					skinsGrid
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Collection")
		.navigationBarTitleDisplayMode(.inline)
		.searchable(text: $searchQuery, prompt: Text("Search owned skins or weapons"))
		.toolbar {
			ToolbarItemGroup(placement: .navigationBarTrailing) {
				if !availableTiers.isEmpty {
					Menu {
						Button {
							selectedTierID = nil
						} label: {
							if selectedTierID == nil {
								Label("All Tiers", systemImage: "checkmark")
							} else {
								Text("All Tiers")
							}
						}
						ForEach(availableTiers) { tier in
							Button {
								selectedTierID = tier.id
							} label: {
								if selectedTierID == tier.id {
									Label(tier.name, systemImage: "checkmark")
								} else {
									Text(tier.name)
								}
							}
						}
					} label: {
						Image(systemName: selectedTierID == nil ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
					}
					.accessibilityLabel("Filter by Rarity")
				}
				
				Menu {
					ForEach(CollectionSortOption.allCases) { option in
						Button {
							sortOption = option
						} label: {
							if sortOption == option {
								Label(option.rawValue, systemImage: "checkmark")
							} else {
								Text(option.rawValue)
							}
						}
					}
				} label: {
					Image(systemName: "arrow.up.arrow.down")
				}
				.accessibilityLabel("Sort Collection")
			}
		}
		.valorantLoadTask(id: userID) { client in
			await favoritesManager.refreshInventoryIfNeeded(using: client)
		}
		.refreshable {
			await forceRefreshInventory()
		}
		.task(id: BuildKey(
			hasInventory: inventory != nil,
			inventoryGeneration: inventoryGeneration,
			assetVersion: assets?.version
		)) {
			await rebuildAllOwnedItems()
		}
		.task(id: FilterKey(
			searchQuery: searchQuery,
			selectedWeaponID: selectedWeaponID,
			selectedTierID: selectedTierID,
			sortOption: sortOption
		)) {
			if !searchQuery.isEmpty {
				try? await Task.sleep(nanoseconds: 120_000_000)
				if Task.isCancelled { return }
			}
			applyFiltersAndSort()
		}
	}
	
	private var summaryHeroCard: some View {
		let tierCounts = Dictionary(grouping: allOwnedItems, by: { $0.tier?.id })
		return VStack(alignment: .leading, spacing: 12) {
			HStack(spacing: 14) {
				Image(systemName: "square.stack.3d.up.fill")
					.font(.system(size: 18, weight: .bold))
					.foregroundStyle(Color.accentColor)
					.frame(width: 42, height: 42)
					.background(Color.accentColor.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
				
				VStack(alignment: .leading, spacing: 3) {
					Text("\(allOwnedItems.count) Owned Skins")
						.font(.title3.weight(.bold).monospacedDigit())
						.foregroundStyle(.primary)
					Text("Est. Value ~\(totalEstimatedVP.formatted()) VP")
						.font(.caption.weight(.semibold).monospacedDigit())
						.foregroundStyle(.secondary)
				}
				
				Spacer()
			}
			
			if !availableTiers.isEmpty {
				ScrollView(.horizontal, showsIndicators: false) {
					HStack(spacing: 8) {
						ForEach(availableTiers) { tier in
							let count = tierCounts[tier.id]?.count ?? 0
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
	
	private var filterControls: some View {
		ScrollView(.horizontal, showsIndicators: false) {
			HStack(spacing: 8) {
				weaponFilterPill(title: "All Weapons", weaponID: nil)
				ForEach(availableWeapons) { weapon in
					weaponFilterPill(title: weapon.displayName, weaponID: weapon.id)
				}
			}
		}
	}
	
	private func weaponFilterPill(title: String, weaponID: Weapon.ID?) -> some View {
		let isActive = selectedWeaponID == weaponID
		return Button {
			withAnimation(.easeInOut(duration: Double(0.15))) {
				selectedWeaponID = weaponID
			}
		} label: {
			Text(title)
				.font(.caption.weight(.semibold))
				.foregroundStyle(isActive ? .white : .secondary)
				.padding(.horizontal, 12)
				.padding(.vertical, 7)
				.background(
					isActive ? Color.accentColor : Color.secondary.opacity(Double(0.14)),
					in: Capsule()
				)
		}
		.buttonStyle(.plain)
	}
	
	@ViewBuilder
	private var skinsGrid: some View {
		if filteredItems.isEmpty {
			Text("No matching owned skins.")
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.frame(maxWidth: .infinity)
				.padding(24)
				.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		} else {
			let displayed = Array(filteredItems.prefix(visibleLimit))
			LazyVGrid(columns: gridColumns, spacing: 12) {
				ForEach(displayed) { item in
					CollectionSkinCard(item: item, inventory: inventory)
						.equatable()
						.onAppear {
							if item.id == displayed.last?.id, visibleLimit < filteredItems.count {
								visibleLimit += 40
							}
						}
				}
			}
		}
	}
	
	private var signedOutCard: some View {
		VStack(spacing: 8) {
			Image(systemName: "person.crop.circle.badge.exclamationmark")
				.font(.title2)
				.foregroundStyle(.secondary)
			Text("Sign in to view your collection")
				.font(.headline)
		}
		.frame(maxWidth: .infinity)
		.padding(28)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	private var loadingCard: some View {
		HStack(spacing: 12) {
			ProgressView()
			Text("Loading your inventory...")
				.font(.subheadline)
				.foregroundStyle(.secondary)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(20)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	private var emptyCollectionCard: some View {
		VStack(spacing: 8) {
			Image(systemName: "square.stack.3d.up")
				.font(.title2)
				.foregroundStyle(.secondary)
			Text("No Purchased Skins Found")
				.font(.headline)
			Text("Pull to refresh to sync your owned VALORANT skins.")
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.multilineTextAlignment(.center)
		}
		.frame(maxWidth: .infinity)
		.padding(24)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	private func forceRefreshInventory() async {
		guard !isRefreshing else { return }
		isRefreshing = true
		defer { isRefreshing = false }
		await load { client in
			let loaded = try await client.getInventory()
			favoritesManager.cacheInventory(loaded, for: client.userID)
			inventoryGeneration &+= 1
		}
	}
	
	private func rebuildAllOwnedItems() async {
		guard let inventory, let assets else {
			allOwnedItems = []
			filteredItems = []
			availableWeapons = []
			availableTiers = []
			totalEstimatedVP = 0
			return
		}
		isBuildingCollection = true
		defer { isBuildingCollection = false }
		
		let built = await Task.detached(priority: .userInitiated) {
			var items: [OwnedCollectionSkinItem] = []
			var weaponMap: [Weapon.ID: WeaponInfo] = [:]
			var tierMap: [ContentTier.ID: ContentTier] = [:]
			var vpTotal = 0
			
			for weapon in assets.weapons.values {
				let isMelee = weapon.category == .melee
				for skin in weapon.skins where !skin.themeID.isFree {
					guard skin.levels.contains(where: { inventory.owns($0.id) }) else { continue }
					let tier = skin.contentTierID.flatMap { assets.contentTiers[$0] }
					let estVP = ContentTier.estimatedVP(for: tier, isMelee: isMelee)
					vpTotal += estVP
					weaponMap[weapon.id] = weapon
					if let tier {
						tierMap[tier.id] = tier
					}
					items.append(OwnedCollectionSkinItem(skin: skin, weapon: weapon, tier: tier, estimatedVP: estVP))
				}
			}
			let weapons = weaponMap.values.sorted { $0.displayName < $1.displayName }
			let tiers = tierMap.values.sorted { $0.rank > $1.rank }
			return (items, weapons, tiers, vpTotal)
		}.value
		
		guard !Task.isCancelled else { return }
		allOwnedItems = built.0
		availableWeapons = built.1
		availableTiers = built.2
		totalEstimatedVP = built.3
		applyFiltersAndSort()
	}
	
	private func applyFiltersAndSort() {
		let needle = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
		let matching = allOwnedItems.filter { item in
			if let selectedWeaponID, item.weapon.id != selectedWeaponID { return false }
			if let selectedTierID, item.tier?.id != selectedTierID { return false }
			if !needle.isEmpty {
				return item.skin.displayName.localizedCaseInsensitiveContains(needle)
					|| item.weapon.displayName.localizedCaseInsensitiveContains(needle)
			}
			return true
		}
		
		visibleLimit = 40
		filteredItems = switch sortOption {
		case .rarity:
			matching.sorted { lhs, rhs in
				let lRank = lhs.tier?.rank ?? -1
				let rRank = rhs.tier?.rank ?? -1
				if lRank != rRank { return lRank > rRank }
				return lhs.skin.displayName < rhs.skin.displayName
			}
		case .weapon:
			matching.sorted { lhs, rhs in
				if lhs.weapon.displayName != rhs.weapon.displayName {
					return lhs.weapon.displayName < rhs.weapon.displayName
				}
				return lhs.skin.displayName < rhs.skin.displayName
			}
		case .name:
			matching.sorted { $0.skin.displayName < $1.skin.displayName }
		}
	}
}

private struct CollectionSkinCard: View, Equatable {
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
