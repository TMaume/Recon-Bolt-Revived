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
					.opacity(isOwned ? 1 : 0.45)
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
							.background(Color.black.opacity(0.62), in: Capsule())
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
			if isOwned && activeAccountID != nil {
				Button {
					Task {
						await load { client in
							try await favoritesManager.toggleFavorite(itemID: card.id.rawID, using: client)
						}
					}
				} label: {
					Label(
						isFavorited ? "Remove Favorite" : "Favorite",
						systemImage: isFavorited ? "star.slash" : "star"
					)
				}
			}
		}
	}
}

extension PlayerCardInfo: SimpleSearchableAsset {
	static let assetPath = \AssetCollection.playerCards
	static let inventoryPath = \Inventory.cards
	
	var searchableText: String { displayName }
}
