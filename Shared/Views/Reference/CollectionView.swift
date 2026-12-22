import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct CollectionView: View {
	let userID: User.ID?
	
	@EnvironmentObject private var favoritesManager: FavoritesManager
	@Environment(\.assets) private var assets
	@Environment(\.valorantLoad) private var load
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var selectedCategory: CollectionCategory = .skins
	@State private var searchQuery = ""
	@State private var selectedWeaponID: Weapon.ID?
	@State private var selectedTierID: ContentTier.ID?
	@State private var sortOption: CollectionSortOption = .rarity
	@State private var buddySortOption: CollectionBuddySortOption = .name
	@State private var bannerSortOption: CollectionBannerSortOption = .nameAsc
	
	@State private var allOwnedItems: [OwnedCollectionSkinItem] = []
	@State private var filteredItems: [OwnedCollectionSkinItem] = []
	@State private var allOwnedBuddies: [OwnedCollectionBuddyItem] = []
	@State private var filteredBuddies: [OwnedCollectionBuddyItem] = []
	@State private var allOwnedCards: [OwnedCollectionCardItem] = []
	@State private var filteredCards: [OwnedCollectionCardItem] = []
	
	@State private var inspectingBuddy: OwnedCollectionBuddyItem?
	@State private var previewingCard: PlayerCardInfo?
	@State private var availableWeapons: [WeaponInfo] = []
	@State private var availableTiers: [ContentTier] = []
	@State private var tierCounts: [ContentTier.ID?: Int] = [:]
	@State private var totalEstimatedVP = 0
	@State private var totalBuddyInstances = 0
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
		var selectedCategory: CollectionCategory
		var searchQuery: String
		var selectedWeaponID: Weapon.ID?
		var selectedTierID: ContentTier.ID?
		var sortOption: CollectionSortOption
		var buddySortOption: CollectionBuddySortOption
		var bannerSortOption: CollectionBannerSortOption
	}
	
	private let skinGridColumns = [
		GridItem(.flexible(), spacing: 12),
		GridItem(.flexible(), spacing: 12),
	]
	
	private let buddyGridColumns = [
		GridItem(.flexible(), spacing: 10),
		GridItem(.flexible(), spacing: 10),
		GridItem(.flexible(), spacing: 10),
	]
	
	private var inventory: Inventory? {
		favoritesManager.inventory(for: userID)
	}
	
	private var hasAnyOwnedItems: Bool {
		!allOwnedItems.isEmpty || !allOwnedBuddies.isEmpty || !allOwnedCards.isEmpty
	}
	
	private var isSelectedCategoryEmpty: Bool {
		switch selectedCategory {
		case .skins: return allOwnedItems.isEmpty
		case .buddies: return allOwnedBuddies.isEmpty
		case .banners: return allOwnedCards.isEmpty
		}
	}
	
	private var searchPrompt: Text {
		switch selectedCategory {
		case .skins:
			return Text("Search owned skins or weapons")
		case .buddies:
			return Text("Search owned gun buddies")
		case .banners:
			return Text("Search owned banners")
		}
	}
	
	var body: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 16) {
				if userID == nil {
					signedOutCard
				} else if inventory == nil || (isBuildingCollection && !hasAnyOwnedItems) {
					loadingCard
				} else {
					ReconSegmentedBar(
						options: CollectionCategory.allCases,
						selection: $selectedCategory,
						label: \.localizedName,
						icon: \.symbol
					)
					
					if isSelectedCategoryEmpty {
						emptyCollectionCard
					} else {
						CollectionSummaryHeroCard(
							category: selectedCategory,
							skinCount: allOwnedItems.count,
							totalEstimatedVP: totalEstimatedVP,
							availableTiers: availableTiers,
							tierCounts: tierCounts,
							buddyCount: allOwnedBuddies.count,
							buddyInstanceCount: totalBuddyInstances,
							bannerCount: allOwnedCards.count
						)
						if selectedCategory == .skins {
							filterControls
						}
						categoryContentGrid
					}
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Collection")
		.navigationBarTitleDisplayMode(.inline)
		.searchable(text: $searchQuery, prompt: searchPrompt)
		.toolbar { toolbarItems }
		.sheet(item: $inspectingBuddy) { item in
			BuddyInspectorSheet(buddy: item.buddy, level: item.level, inventory: inventory)
		}
		.sheet(item: $previewingCard) { card in
			PlayerCardFormatsPreviewSheet(card: card, isOwned: true)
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
			selectedCategory: selectedCategory,
			searchQuery: searchQuery,
			selectedWeaponID: selectedWeaponID,
			selectedTierID: selectedTierID,
			sortOption: sortOption,
			buddySortOption: buddySortOption,
			bannerSortOption: bannerSortOption
		)) {
			if !searchQuery.isEmpty {
				try? await Task.sleep(nanoseconds: 120_000_000)
				if Task.isCancelled { return }
			}
			applyFiltersAndSort()
		}
	}
	
	@ToolbarContentBuilder
	private var toolbarItems: some ToolbarContent {
		ToolbarItemGroup(placement: .navigationBarTrailing) {
			if selectedCategory == .skins, !availableTiers.isEmpty {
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
				sortMenuContent
			} label: {
				Image(systemName: "arrow.up.arrow.down")
			}
			.accessibilityLabel("Sort Collection")
		}
	}
	
	@ViewBuilder
	private var sortMenuContent: some View {
		switch selectedCategory {
		case .skins:
			ForEach(CollectionSortOption.allCases) { option in
				Button {
					sortOption = option
				} label: {
					if sortOption == option {
						Label(option.localizedTitle, systemImage: "checkmark")
					} else {
						Text(option.localizedTitle)
					}
				}
			}
		case .buddies:
			ForEach(CollectionBuddySortOption.allCases) { option in
				Button {
					buddySortOption = option
				} label: {
					if buddySortOption == option {
						Label(option.localizedTitle, systemImage: "checkmark")
					} else {
						Text(option.localizedTitle)
					}
				}
			}
		case .banners:
			ForEach(CollectionBannerSortOption.allCases) { option in
				Button {
					bannerSortOption = option
				} label: {
					if bannerSortOption == option {
						Label(option.localizedTitle, systemImage: "checkmark")
					} else {
						Text(option.localizedTitle)
					}
				}
			}
		}
	}
	
	private var filterControls: some View {
		ScrollView(.horizontal, showsIndicators: false) {
			HStack(spacing: 8) {
				weaponFilterPill(title: String(localized: "All Weapons"), weaponID: nil)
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
	private var categoryContentGrid: some View {
		switch selectedCategory {
		case .skins:
			if filteredItems.isEmpty {
				noMatchesCard("No matching owned skins.")
			} else {
				let displayed = Array(filteredItems.prefix(visibleLimit))
				LazyVGrid(columns: skinGridColumns, spacing: 12) {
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
		case .buddies:
			if filteredBuddies.isEmpty {
				noMatchesCard("No matching owned gun buddies.")
			} else {
				let displayed = Array(filteredBuddies.prefix(visibleLimit))
				LazyVGrid(columns: buddyGridColumns, spacing: 10) {
					ForEach(displayed) { item in
						CollectionBuddyCard(item: item) {
							inspectingBuddy = item
						}
						.equatable()
						.onAppear {
							if item.id == displayed.last?.id, visibleLimit < filteredBuddies.count {
								visibleLimit += 45
							}
						}
					}
				}
			}
		case .banners:
			if filteredCards.isEmpty {
				noMatchesCard("No matching owned banners.")
			} else {
				let displayed = Array(filteredCards.prefix(visibleLimit))
				LazyVStack(spacing: 12) {
					ForEach(displayed) { item in
						CollectionBannerCard(item: item) {
							previewingCard = item.card
						}
						.equatable()
						.onAppear {
							if item.id == displayed.last?.id, visibleLimit < filteredCards.count {
								visibleLimit += 30
							}
						}
					}
				}
			}
		}
	}
}

private extension CollectionView {
	func noMatchesCard(_ message: LocalizedStringKey) -> some View {
		Text(message)
			.font(.subheadline)
			.foregroundStyle(.secondary)
			.frame(maxWidth: .infinity)
			.padding(24)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
	}
	
	var signedOutCard: some View {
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
	
	var loadingCard: some View {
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
	
	var emptyCollectionCard: some View {
		VStack(spacing: 8) {
			Image(systemName: selectedCategory.symbol)
				.font(.title2)
				.foregroundStyle(.secondary)
			Text(emptyStateTitle)
				.font(.headline)
			Text("Pull to refresh to sync your VALORANT inventory.")
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.multilineTextAlignment(.center)
		}
		.frame(maxWidth: .infinity)
		.padding(24)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	var emptyStateTitle: LocalizedStringKey {
		switch selectedCategory {
		case .skins: return "No Purchased Skins Found"
		case .buddies: return "No Gun Buddies Found"
		case .banners: return "No Banners Found"
		}
	}

	func forceRefreshInventory() async {
		guard !isRefreshing else { return }
		isRefreshing = true
		defer { isRefreshing = false }
		await load { client in
			let loaded = try await client.getInventory()
			favoritesManager.cacheInventory(loaded, for: client.userID)
			inventoryGeneration &+= 1
		}
	}
	
	func rebuildAllOwnedItems() async {
		guard let inventory, let assets else {
			allOwnedItems = []
			filteredItems = []
			allOwnedBuddies = []
			filteredBuddies = []
			allOwnedCards = []
			filteredCards = []
			availableWeapons = []
			availableTiers = []
			tierCounts = [:]
			totalEstimatedVP = 0
			totalBuddyInstances = 0
			return
		}
		isBuildingCollection = true
		defer { isBuildingCollection = false }
		
		let built = await Task.detached(priority: .userInitiated) {
			var items: [OwnedCollectionSkinItem] = []
			var weaponMap: [Weapon.ID: WeaponInfo] = [:]
			var tierMap: [ContentTier.ID: ContentTier] = [:]
			var tierTotals: [ContentTier.ID?: Int] = [:]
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
					tierTotals[tier?.id, default: 0] += 1
					items.append(OwnedCollectionSkinItem(skin: skin, weapon: weapon, tier: tier, estimatedVP: estVP))
				}
			}
			
			var buddyBuckets: [Weapon.Buddy.ID: (buddy: BuddyInfo, level: BuddyLevel, count: Int)] = [:]
			var instanceTotal = 0
			for (levelID, instances) in inventory.buddies where !instances.isEmpty {
				guard let buddy = assets.resolveBuddy(levelID) else { continue }
				instanceTotal += instances.count
				if var existing = buddyBuckets[buddy.id] {
					existing.count += instances.count
					buddyBuckets[buddy.id] = existing
				} else {
					buddyBuckets[buddy.id] = (buddy, BuddyLevel(id: levelID, buddy: buddy), instances.count)
				}
			}
			let buddyItems = buddyBuckets.values.map {
				OwnedCollectionBuddyItem(id: $0.buddy.id, buddy: $0.buddy, level: $0.level, ownedCount: $0.count)
			}
			
			let cardItems = inventory.cards.compactMap { cardID in
				assets.playerCards[cardID].map(OwnedCollectionCardItem.init(card:))
			}
			
			let weapons = weaponMap.values.sorted { $0.displayName < $1.displayName }
			let tiers = tierMap.values.sorted { $0.rank > $1.rank }
			return (items, weapons, tiers, tierTotals, vpTotal, buddyItems, instanceTotal, cardItems)
		}.value
		
		guard !Task.isCancelled else { return }
		allOwnedItems = built.0
		availableWeapons = built.1
		availableTiers = built.2
		tierCounts = built.3
		totalEstimatedVP = built.4
		allOwnedBuddies = built.5
		totalBuddyInstances = built.6
		allOwnedCards = built.7
		applyFiltersAndSort()
	}
	
	func applyFiltersAndSort() {
		let needle = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
		visibleLimit = 40
		switch selectedCategory {
		case .skins:
			filterAndSortSkins(needle: needle)
		case .buddies:
			filterAndSortBuddies(needle: needle)
		case .banners:
			filterAndSortBanners(needle: needle)
		}
	}
	
	func filterAndSortSkins(needle: String) {
		let matching = allOwnedItems.filter { item in
			if let selectedWeaponID, item.weapon.id != selectedWeaponID { return false }
			if let selectedTierID, item.tier?.id != selectedTierID { return false }
			if !needle.isEmpty {
				return item.skin.displayName.localizedCaseInsensitiveContains(needle)
					|| item.weapon.displayName.localizedCaseInsensitiveContains(needle)
			}
			return true
		}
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
	
	func filterAndSortBuddies(needle: String) {
		let matching = allOwnedBuddies.filter { item in
			needle.isEmpty || item.buddy.displayName.localizedCaseInsensitiveContains(needle)
		}
		filteredBuddies = switch buddySortOption {
		case .name:
			matching.sorted { $0.buddy.displayName < $1.buddy.displayName }
		case .quantity:
			matching.sorted { lhs, rhs in
				if lhs.ownedCount != rhs.ownedCount { return lhs.ownedCount > rhs.ownedCount }
				return lhs.buddy.displayName < rhs.buddy.displayName
			}
		}
	}
	
	func filterAndSortBanners(needle: String) {
		let matching = allOwnedCards.filter { item in
			needle.isEmpty || item.card.displayName.localizedCaseInsensitiveContains(needle)
		}
		filteredCards = switch bannerSortOption {
		case .nameAsc:
			matching.sorted { $0.card.displayName < $1.card.displayName }
		case .nameDesc:
			matching.sorted { $0.card.displayName > $1.card.displayName }
		}
	}
}
