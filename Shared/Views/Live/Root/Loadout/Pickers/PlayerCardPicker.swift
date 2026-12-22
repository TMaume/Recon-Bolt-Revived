import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct PlayerCardPicker: View {
	@Binding var selection: PlayerCard.ID
	var inventory: Inventory
	
	@EnvironmentObject private var accountManager: AccountManager
	@EnvironmentObject private var favoritesManager: FavoritesManager
	@Environment(\.assets) private var assets
	@Environment(\.dismiss) private var dismiss
	@Environment(\.valorantLoad) private var load
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var search = ""
	@State private var filter: LoadoutItemFilter = .favoritesAndOwned
	@State private var cachedCards: [PlayerCardInfo] = []
	@State private var cachedStats: (total: Int, shown: Int, favs: Int, owned: Int) = (0, 0, 0, 0)
	@State private var previewCard: PlayerCardInfo?
	
	private struct FilterKey: Equatable {
		let search: String
		let filter: LoadoutItemFilter
		let favCount: Int
		let ownedCount: Int
		let assetsVersion: AssetVersion?
	}
	
	private var activeAccountID: User.ID? {
		accountManager.activeAccount?.id
	}
	
	private let columns = [
		GridItem(.flexible(), spacing: 10),
		GridItem(.flexible(), spacing: 10),
		GridItem(.flexible(), spacing: 10),
	]
	
	var body: some View {
		AssetsUnwrappingView { assets in
			let key = FilterKey(
				search: search,
				filter: filter,
				favCount: favoritesManager.favorites(for: activeAccountID)?.favoritedContent.count ?? 0,
				ownedCount: inventory.cards.count,
				assetsVersion: assets.version
			)
			
			ScrollView {
				VStack(spacing: 14) {
					VStack(alignment: .leading, spacing: 8) {
						PlayerCardImage.wide(selection)
							.clipShape(RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
							.cardStroke(AppRadius.compactCard, colorScheme: colorScheme)
							.contextMenu {
								if let equippedCard = assets.playerCards[selection] {
									Button {
										previewCard = equippedCard
									} label: {
										Label("Preview All Formats", systemImage: "rectangle.3.group")
									}
								}
							}
						
						if let equippedCard = assets.playerCards[selection] {
							Text("Equipped: \(equippedCard.displayName)")
								.font(.caption.weight(.medium))
								.foregroundStyle(.secondary)
								.padding(.horizontal, 4)
						}
					}
					
					LoadoutPickerSearchField(prompt: "Search player cards", text: $search)
					
					LoadoutPickerStatsPill(
						total: cachedStats.total,
						shown: cachedStats.shown,
						favorites: cachedStats.favs,
						owned: cachedStats.owned
					)
					
					if cachedCards.isEmpty {
						VStack(spacing: 10) {
							Text("No matching player cards")
								.font(.headline)
							Text("Adjust your search or filter to see more cards.")
								.font(.subheadline)
								.foregroundStyle(.secondary)
							if filter != .all {
								Button("Show All Cards") {
									filter = .all
								}
								.font(.subheadline.weight(.semibold))
								.buttonStyle(.bordered)
							}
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
							ForEach(cachedCards, id: \.id) { card in
								cardTile(card, assets: assets)
							}
						}
					}
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle("Choose Card")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .navigationBarTrailing) {
					LoadoutPickerFilterMenu(filter: $filter)
				}
			}
			.task(id: key) {
				let allCards = Array(assets.playerCards.values)
				let ownedCount = allCards.count { inventory.cards.contains($0.id) }
				let favCount = allCards.count { favoritesManager.isFavorited($0.id.rawID, for: activeAccountID) }
				let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
				
				let visible = allCards
					.filter { card in
						let owned = inventory.cards.contains(card.id)
						let favorited = favoritesManager.isFavorited(card.id.rawID, for: activeAccountID)
						guard filter.matches(isOwned: owned, isFavorited: favorited) else { return false }
						return query.isEmpty || card.displayName.localizedCaseInsensitiveContains(query)
					}
					.sorted { lhs, rhs in
						let lhsOwned = inventory.cards.contains(lhs.id)
						let rhsOwned = inventory.cards.contains(rhs.id)
						if lhsOwned != rhsOwned { return lhsOwned }
						let lhsFav = favoritesManager.isFavorited(lhs.id.rawID, for: activeAccountID)
						let rhsFav = favoritesManager.isFavorited(rhs.id.rawID, for: activeAccountID)
						if lhsFav != rhsFav { return lhsFav }
						return lhs.displayName.localizedCaseInsensitiveCompare(rhs.displayName) == .orderedAscending
					}
				
				cachedCards = visible
				cachedStats = (allCards.count, visible.count, favCount, ownedCount)
			}
			.valorantLoadTask(id: activeAccountID) { client in
				favoritesManager.cacheInventory(inventory, for: client.userID)
				await favoritesManager.refreshIfNeeded(using: client)
			}
			.sheet(item: $previewCard) { card in
				let isOwned = inventory.cards.contains(card.id)
				let isSelected = selection == card.id
				PlayerCardFormatsPreviewSheet(
					card: card,
					isOwned: isOwned,
					isSelected: isSelected,
					onEquip: {
						selection = card.id
						dismiss()
					}
				)
			}
		}
	}
	
	private func cardTile(_ card: PlayerCardInfo, assets: AssetCollection) -> some View {
		let isSelected = selection == card.id
		let isOwned = inventory.cards.contains(card.id)
		let isFavorited = favoritesManager.isFavorited(card.id.rawID, for: activeAccountID)
		
		return Button {
			guard isOwned else { return }
			selection = card.id
			dismiss()
		} label: {
			VStack(spacing: 6) {
				card.smallArt.view(bucket: .icon)
					.aspectRatio(1, contentMode: .fill)
					.clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
					.opacity(isOwned ? 1 : Double(0.45))
					.overlay {
						RoundedRectangle(cornerRadius: 10, style: .continuous)
							.strokeBorder(
								isSelected ? Color.accentColor : Color.cardBorder(for: colorScheme),
								lineWidth: isSelected ? 2.5 : 0.5
							)
					}
					.overlay(alignment: .topTrailing) {
						if isSelected || isFavorited || !isOwned {
							HStack(spacing: 3) {
								if isFavorited {
									Image(systemName: "star.fill")
										.foregroundStyle(Color.valorantGold)
								}
								if isSelected {
									Image(systemName: "checkmark.circle.fill")
										.foregroundStyle(Color.accentColor)
								} else if !isOwned {
									Image(systemName: "lock.fill")
										.foregroundStyle(.white)
								}
							}
							.font(.system(size: 10, weight: .bold))
							.padding(4)
							.background(Color.black.opacity(Double(0.62)), in: Capsule())
							.padding(4)
						}
					}
				
				Text(card.displayName)
					.font(.caption2.weight(isSelected ? .semibold : .regular))
					.foregroundStyle(isSelected ? Color.accentColor : (isOwned ? .primary : .secondary))
					.lineLimit(1)
			}
		}
		.buttonStyle(.tactileRow)
		.contextMenu {
			Button {
				previewCard = card
			} label: {
				Label("Preview All Formats", systemImage: "rectangle.3.group")
			}
			
			if isOwned && !isSelected {
				Button {
					selection = card.id
					dismiss()
				} label: {
					Label("Equip Card", systemImage: "checkmark.circle")
				}
			}
			
			if isOwned && activeAccountID != nil {
				Button {
					Task {
						await load { client in
							try await favoritesManager.toggleFavorite(itemID: card.id.rawID, using: client)
						}
					}
				} label: {
					Label(
						isFavorited ? String(localized: "Remove Favorite") : String(localized: "Favorite"),
						systemImage: isFavorited ? "star.slash" : "star"
					)
				}
			}
		}
	}
}

struct PlayerCardFormatsPreviewSheet: View {
	let card: PlayerCardInfo
	var isOwned: Bool? = nil
	var isSelected: Bool = false
	var onEquip: (() -> Void)? = nil
	
	@EnvironmentObject private var accountManager: AccountManager
	@EnvironmentObject private var favoritesManager: FavoritesManager
	@EnvironmentObject private var wishlistManager: WishlistManager
	@Environment(\.valorantLoad) private var load
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	
	private var activeAccountID: User.ID? {
		accountManager.activeAccount?.id
	}
	
	private var effectiveIsOwned: Bool {
		if let isOwned { return isOwned }
		return favoritesManager.inventory(for: activeAccountID)?.cards.contains(card.id) ?? false
	}
	
	private var isFavorited: Bool {
		favoritesManager.isFavorited(card.id.rawID, for: activeAccountID)
	}
	
	private var isWishlisted: Bool {
		wishlistManager.contains(kind: .card, itemID: card.id.rawID)
	}
	
	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(alignment: .leading, spacing: 18) {
					formatSection(title: "Horizontal Banner", subtitle: "Loading Screen & Header") {
						card.wideArt.view(bucket: .banner)
							.aspectRatio(452 / 128, contentMode: .fit)
							.frame(maxWidth: .infinity)
							.clipShape(RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
							.cardStroke(AppRadius.compactCard, colorScheme: colorScheme)
					}
					
					formatSection(title: "Square Icon", subtitle: "1:1 · Friends & Scoreboard") {
						HStack(spacing: 14) {
							card.smallArt.view(bucket: .icon)
								.frame(width: 132, height: 132)
								.clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
								.cardStroke(AppRadius.card, colorScheme: colorScheme)
							
							VStack(alignment: .leading, spacing: 8) {
								Text(card.displayName)
									.font(.headline)
									.foregroundStyle(.primary)
								
								statusPill
							}
							.frame(maxWidth: .infinity, alignment: .leading)
						}
					}
					
					formatSection(title: "Vertical Banner", subtitle: "Lobby & Pre-Game Roster") {
						HStack {
							Spacer(minLength: 0)
							if let largeArt = card.largeArt {
								largeArt.view(bucket: .full)
									.aspectRatio(268 / 640, contentMode: .fit)
									.frame(maxWidth: 230)
									.clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
									.cardStroke(AppRadius.card, colorScheme: colorScheme)
							} else {
								VStack(spacing: 8) {
									Image(systemName: "rectangle.portrait.slash")
										.font(.title2)
										.foregroundStyle(.secondary)
									Text("Vertical format unavailable for this card")
										.font(.subheadline)
										.foregroundStyle(.secondary)
										.multilineTextAlignment(.center)
								}
								.frame(maxWidth: .infinity)
								.padding(.vertical, 36)
								.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
							}
							Spacer(minLength: 0)
						}
					}
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle(card.displayName)
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button {
						dismiss()
					} label: {
						Image(systemName: "xmark")
							.font(.subheadline.weight(.bold))
							.foregroundStyle(.tint)
					}
				}
				
				if effectiveIsOwned && !isSelected, let onEquip {
					ToolbarItem(placement: .confirmationAction) {
						Button("Equip") {
							dismiss()
							onEquip()
						}
						.font(.subheadline.weight(.semibold))
					}
				} else if onEquip == nil {
					ToolbarItemGroup(placement: .navigationBarTrailing) {
						if effectiveIsOwned && activeAccountID != nil {
							LoadoutActionCircleButton(
								icon: isFavorited ? "star.fill" : "star",
								isActive: isFavorited,
								activeColor: .accentColor,
								isLoading: favoritesManager.isLoading(card.id.rawID)
							) {
								Task {
									await load { client in
										try await favoritesManager.toggleFavorite(itemID: card.id.rawID, using: client)
									}
								}
							}
						}
						
						LoadoutActionCircleButton(
							icon: isWishlisted ? "heart.fill" : "heart",
							isActive: isWishlisted,
							activeColor: .accentColor
						) {
							wishlistManager.toggle(kind: .card, itemID: card.id.rawID)
						}
					}
				}
			}
			.valorantLoadTask(id: activeAccountID) { client in
				if isOwned == nil {
					async let favsTask: Void = favoritesManager.refreshIfNeeded(using: client)
					async let invTask: Void = favoritesManager.refreshInventoryIfNeeded(using: client)
					_ = await (favsTask, invTask)
				} else {
					await favoritesManager.refreshIfNeeded(using: client)
				}
			}
		}
	}
	
	private var statusPill: some View {
		let owned = effectiveIsOwned
		let label: LocalizedStringKey = isSelected
			? LocalizedStringKey("Equipped")
			: (owned ? LocalizedStringKey("Owned") : LocalizedStringKey("Not Owned"))
		let color: Color = isSelected ? .accentColor : (owned ? .valorantPositive : .secondary)
		return Label(label, systemImage: isSelected ? "checkmark.circle.fill" : (owned ? "checkmark" : "lock.fill"))
			.font(.caption.weight(.bold))
			.foregroundStyle(color)
			.padding(.horizontal, 10)
			.padding(.vertical, 5)
			.background(color.opacity(Double(0.14)), in: Capsule())
	}
	
	private func formatSection<Content: View>(
		title: LocalizedStringKey,
		subtitle: LocalizedStringKey,
		@ViewBuilder content: () -> Content
	) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			HStack(alignment: .firstTextBaseline) {
				Text(title)
					.font(.caption.weight(.semibold))
					.textCase(.uppercase)
					.foregroundStyle(.secondary)
				Spacer()
				Text(subtitle)
					.font(.caption2)
					.foregroundStyle(.tertiary)
			}
			.padding(.horizontal, 4)
			
			content()
				.padding(14)
				.frame(maxWidth: .infinity, alignment: .leading)
				.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		}
	}
}

extension PlayerCardInfo: SimpleSearchableAsset {
	static let assetPath = \AssetCollection.playerCards
	static let inventoryPath = \Inventory.cards
	
	var searchableText: String { displayName }
}
