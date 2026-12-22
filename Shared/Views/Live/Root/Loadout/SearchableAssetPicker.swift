import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct SearchableAssetPicker<Item: SearchableAsset, RowContent: View, Deselector: View>: View {
	var allItems: [Item.ID: Item]
	var ownedItems: Set<Item.ID>
	@ViewBuilder var rowContent: (Item) -> RowContent
	@ViewBuilder var deselector: () -> Deselector
	
	@State private var search = ""
	@State private var cachedSortedOwned: [Item] = []
	@Environment(\.colorScheme) private var colorScheme
	
	private struct CacheKey: Equatable {
		let allCount: Int
		let ownedItems: Set<Item.ID>
	}
	
	private var sortedOwned: [Item] {
		if !cachedSortedOwned.isEmpty || ownedItems.isEmpty {
			return cachedSortedOwned
		}
		return ownedItems
			.compactMap { allItems[$0] }
			.sorted(on: \.sortValue)
	}
	
	var body: some View {
		let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
		let results = query.isEmpty
			? sortedOwned
			: sortedOwned.filter { $0.searchableText.localizedCaseInsensitiveContains(query) }
		
		ScrollView {
			VStack(alignment: .leading, spacing: 14) {
				LoadoutPickerSearchField(prompt: String(localized: "Search", comment: "Search placeholder"), text: $search)
				
				if query.isEmpty, Deselector.self != EmptyView.self {
					deselector()
						.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
				}
				
				if results.isEmpty && !query.isEmpty {
					VStack(spacing: 6) {
						Text("No matching items")
							.font(.headline)
						Text("Try adjusting your search.")
							.font(.subheadline)
							.foregroundStyle(.secondary)
					}
					.frame(maxWidth: .infinity)
					.padding(.vertical, 28)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				} else if !results.isEmpty {
					LazyVStack(spacing: 0) {
						ForEach(Array(results.enumerated()), id: \.element.id) { index, item in
							if index > 0 {
								SettingsRowDivider(leadingInset: 14)
							}
							rowContent(item)
						}
					}
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				}
				
				VStack(alignment: .leading, spacing: 2) {
					Text("\(ownedItems.count)/\(allItems.count) owned", comment: "Loadout Item Picker: number of items owned out of all such items in the game")
					let missing = ownedItems.lazy.filter { allItems[$0] == nil }.count
					if missing > 0 {
						Text("\(missing) hidden due to outdated assets", comment: "Loadout Item Picker: number of hidden items—this should never show nowadays")
					}
				}
				.font(.footnote.monospacedDigit())
				.foregroundStyle(.secondary)
				.padding(.horizontal, 6)
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.task(id: CacheKey(allCount: allItems.count, ownedItems: ownedItems)) {
			cachedSortedOwned = ownedItems
				.compactMap { allItems[$0] }
				.sorted(on: \.sortValue)
		}
	}
}

struct SelectableRow<Content: View>: View {
	var isSelected: Bool
	var select: () -> Void
	@ViewBuilder var content: () -> Content
	
	var body: some View {
		Button(action: select) {
			HStack(spacing: 12) {
				content()
					.foregroundColor(.primary)
				Spacer(minLength: 8)
				Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
					.font(.body.weight(.semibold))
					.foregroundStyle(isSelected ? Color.accentColor : Color.secondary.opacity(Double(0.35)))
			}
			.padding(.horizontal, 14)
			.padding(.vertical, 11)
			.contentShape(Rectangle())
		}
		.buttonStyle(.reconCardPress)
	}
}

extension SelectableRow {
	init<Item: Equatable>(
		selection: Binding<Item>,
		item: Item,
		@ViewBuilder content: @escaping () -> Content
	) {
		self.init(
			isSelected: selection.wrappedValue == item,
			select: { selection.wrappedValue = item },
			content: content
		)
	}
}

struct SimpleSearchableAssetPicker<Item: SimpleSearchableAsset, RowContent: View>: View {
	var inventory: Inventory
	@ViewBuilder var rowContent: (Item) -> RowContent
	
	var body: some View {
		AssetsUnwrappingView { assets in
			SearchableAssetPicker(
				allItems: assets[keyPath: Item.assetPath],
				ownedItems: inventory[keyPath: Item.inventoryPath].union(Item.defaultItems)
			) { item in
				rowContent(item)
			} deselector: {}
		}
	}
}

protocol SearchableAsset: Identifiable {
	associatedtype SortValue: Comparable
	
	var searchableText: String { get }
	var sortValue: SortValue { get }
}

extension SearchableAsset where SortValue == String {
	var sortValue: SortValue { searchableText }
}

protocol SimpleSearchableAsset: SearchableAsset {
	static var assetPath: KeyPath<AssetCollection, [ID: Self]> { get }
	static var inventoryPath: KeyPath<Inventory, Set<ID>> { get }
	static var defaultItems: [ID] { get }
}

extension SimpleSearchableAsset {
	static var defaultItems: [ID] { [] }
}

extension FlexInfo: SimpleSearchableAsset {
	static let assetPath = \AssetCollection.flex
	static let inventoryPath = \Inventory.totems
	static let defaultItems: [Totem.ID] = [.statComFlex]
	
	var searchableText: String { displayName }
}

extension FlexInfo? {
	func label() -> some View {
		UnwrappingView(
			value: self?.displayName,
			placeholder: Text("Unknown Flex", comment: "placeholder")
		)
	}
}
