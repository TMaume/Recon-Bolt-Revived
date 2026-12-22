import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct ExpressionPicker: View {
	enum Tab: String, CaseIterable, Identifiable {
		case sprays = "Sprays"
		case totems = "Flex"
		
		var id: String { rawValue }
		
		var localizedTitle: String {
			switch self {
			case .sprays: return String(localized: "Sprays")
			case .totems: return String(localized: "Flex")
			}
		}
	}
	
	private enum DetailTarget: Identifiable, Hashable {
		case spray(Spray.ID)
		case totem(Totem.ID)
		
		var id: String {
			switch self {
			case .spray(let id): return "spray-\(id)"
			case .totem(let id): return "totem-\(id)"
			}
		}
	}
	
	@Binding var selection: Loadout.Expression
	var inventory: Inventory
	
	@EnvironmentObject private var accountManager: AccountManager
	@EnvironmentObject private var favoritesManager: FavoritesManager
	@EnvironmentObject private var wishlistManager: WishlistManager
	@Environment(\.assets) private var assets
	@Environment(\.dismiss) private var dismiss
	@Environment(\.valorantLoad) private var load
	@Environment(\.colorScheme) private var colorScheme
	
	@AppStorage("ExpressionPicker.spraysAsGrid") private var spraysAsGrid = false
	@State private var tab: Tab
	@State private var search = ""
	@State private var filter: LoadoutItemFilter = .favoritesAndOwned
	@State private var detailTarget: DetailTarget?
	@State private var cachedMasterSprays: (version: AssetVersion?, items: [SprayInfo]) = (nil, [])
	@State private var cachedMasterFlex: (version: AssetVersion?, items: [FlexInfo]) = (nil, [])
	@State private var cachedSprays: (total: Int, owned: Int, favs: Int, visible: [SprayInfo]) = (0, 0, 0, [])
	@State private var cachedTotems: (total: Int, owned: Int, ownedIDs: Set<Totem.ID>, visible: [FlexInfo]) = (0, 0, [], [])
	
	private struct ExpressionFilterKey: Equatable {
		let tab: Tab
		let search: String
		let filter: LoadoutItemFilter
		let favCount: Int
		let ownedSpraysCount: Int
		let ownedTotemsCount: Int
		let equippedTotem: Totem.ID?
		let assetsVersion: AssetVersion?
	}
	
	private let gridColumns = [
		GridItem(.flexible(), spacing: 10),
		GridItem(.flexible(), spacing: 10),
		GridItem(.flexible(), spacing: 10),
	]
	
	init(selection: Binding<Loadout.Expression>, inventory: Inventory) {
		self._selection = selection
		self.inventory = inventory
		self._tab = State(initialValue: selection.wrappedValue.totem != nil ? .totems : .sprays)
	}
	
	private var activeAccountID: User.ID? {
		accountManager.activeAccount?.id
	}
	
	var body: some View {
		let filterKey = ExpressionFilterKey(
			tab: tab,
			search: search,
			filter: filter,
			favCount: favoritesManager.favorites(for: activeAccountID)?.favoritedContent.count ?? 0,
			ownedSpraysCount: inventory.sprays.count,
			ownedTotemsCount: inventory.totems.count,
			equippedTotem: selection.totem,
			assetsVersion: assets?.version
		)
		
		ScrollView {
			VStack(spacing: 14) {
				LoadoutPickerSearchField(
					prompt: tab == .sprays ? LocalizedStringKey("Search sprays") : LocalizedStringKey("Search flex"),
					text: $search
				)
				
				Picker("Type", selection: $tab) {
					ForEach(Tab.allCases) { item in
						Text(item.localizedTitle).tag(item)
					}
				}
				.pickerStyle(.segmented)
				
				if tab == .sprays {
					spraysContent
				} else {
					totemsContent
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 10)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Choose Expression")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItemGroup(placement: .navigationBarTrailing) {
				if tab == .sprays {
					Button {
						withAnimation(.easeInOut(duration: Double(0.15))) {
							spraysAsGrid.toggle()
						}
					} label: {
						ZStack {
							Circle()
								.fill(Color.secondaryGroupedBackground)
								.overlay {
									Circle()
										.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.5)
								}
								.frame(width: 30, height: 30)
							Image(systemName: spraysAsGrid ? "list.bullet" : "square.grid.3x3")
								.font(.system(size: 13, weight: .semibold))
								.foregroundStyle(Color.primary)
						}
					}
					.accessibilityLabel(spraysAsGrid ? LocalizedStringKey("Switch to List View") : LocalizedStringKey("Switch to Grid View"))
				}
				
				LoadoutPickerFilterMenu(filter: $filter, includeFavorites: tab == .sprays)
			}
		}
		.onChange(of: tab) { newTab in
			if newTab == .totems && filter == .onlyFavorites {
				filter = .onlyOwned
			}
		}
		.navigationDestination(isPresented: Binding(
			get: { detailTarget != nil },
			set: { if !$0 { detailTarget = nil } }
		)) {
			if let assets, let detailTarget {
				switch detailTarget {
				case .spray(let id):
					if let spray = assets.sprays[id] {
						ExpressionDetailsView(subject: .spray(spray), inventory: inventory)
					}
				case .totem(let id):
					if let totem = assets.flex[id] {
						ExpressionDetailsView(subject: .totem(totem), inventory: inventory)
					}
				}
			}
		}
		.task(id: filterKey) {
			recomputeFilteredExpressions()
		}
		.valorantLoadTask(id: activeAccountID) { client in
			favoritesManager.cacheInventory(inventory, for: client.userID)
			await favoritesManager.refreshIfNeeded(using: client)
		}
	}
	
	private func masterSprays() -> [SprayInfo] {
		let version = assets?.version
		if cachedMasterSprays.version == version && !cachedMasterSprays.items.isEmpty {
			return cachedMasterSprays.items
		}
		let sorted = Array((assets?.sprays ?? [:]).values)
			.sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
		cachedMasterSprays = (version, sorted)
		return sorted
	}
	
	private func masterFlex() -> [FlexInfo] {
		let version = assets?.version
		if cachedMasterFlex.version == version && !cachedMasterFlex.items.isEmpty {
			return cachedMasterFlex.items
		}
		let sorted = Array((assets?.flex ?? [:]).values)
			.filter { $0.id != .none }
			.sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
		cachedMasterFlex = (version, sorted)
		return sorted
	}
	
	private func recomputeFilteredExpressions() {
		let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
		if tab == .sprays {
			let allSprays = masterSprays()
			let ownedCount = allSprays.count { inventory.sprays.contains($0.id) }
			let favCount = allSprays.count { favoritesManager.isFavorited($0.id.rawID, for: activeAccountID) }
			let visible = allSprays.filter { spray in
				let owned = inventory.sprays.contains(spray.id)
				let favorited = favoritesManager.isFavorited(spray.id.rawID, for: activeAccountID)
				guard filter.matches(isOwned: owned, isFavorited: favorited) else { return false }
				return query.isEmpty || spray.displayName.localizedCaseInsensitiveContains(query)
			}
			cachedSprays = (allSprays.count, ownedCount, favCount, visible)
		} else {
			let allFlex = masterFlex()
			var ownedFlexIDs = inventory.totems.union(FlexInfo.defaultItems)
			if let equipped = selection.totem, equipped != .none {
				ownedFlexIDs.insert(equipped)
			}
			ownedFlexIDs.remove(.none)
			let ownedCount = allFlex.count { ownedFlexIDs.contains($0.id) }
			let visible = allFlex.filter { flex in
				let owned = ownedFlexIDs.contains(flex.id)
				guard filter.matches(isOwned: owned, isFavorited: false) else { return false }
				return query.isEmpty || flex.displayName.localizedCaseInsensitiveContains(query)
			}
			cachedTotems = (allFlex.count, ownedCount, ownedFlexIDs, visible)
		}
	}
	
	// MARK: - Sprays
	
	@ViewBuilder
	private var spraysContent: some View {
		LoadoutPickerStatsPill(
			total: cachedSprays.total,
			shown: cachedSprays.visible.count,
			favorites: cachedSprays.favs,
			owned: cachedSprays.owned
		)
		
		if spraysAsGrid {
			VStack(spacing: 0) {
				clearExpressionRow
			}
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
			.cardStroke(AppRadius.card, colorScheme: colorScheme)
			
			if cachedSprays.visible.isEmpty {
				VStack(spacing: 0) {
					emptyFilterRow(label: "No matching sprays found.")
				}
				.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
				.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
			} else {
				LazyVGrid(columns: gridColumns, spacing: 10) {
					ForEach(cachedSprays.visible) { spray in
						sprayGridTile(spray)
					}
				}
			}
		} else {
			LazyVStack(spacing: 0) {
				clearExpressionRow
				
				ForEach(cachedSprays.visible) { spray in
					Divider()
						.opacity(Double(0.25))
						.padding(.leading, 16)
					
					sprayRow(spray)
				}
				
				if cachedSprays.visible.isEmpty {
					Divider()
						.opacity(Double(0.25))
						.padding(.leading, 16)
					emptyFilterRow(label: "No matching sprays found.")
				}
			}
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
			.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
	
	private func sprayGridTile(_ spray: SprayInfo) -> some View {
		let isOwned = inventory.sprays.contains(spray.id)
		let isFavorited = favoritesManager.isFavorited(spray.id.rawID, for: activeAccountID)
		let isWishlisted = wishlistManager.contains(kind: .spray, itemID: spray.id.rawID)
		let isSelected = selection.spray == spray.id
		
		return Button {
			if isOwned {
				selection = .spray(spray.id)
				dismiss()
			} else {
				detailTarget = .spray(spray.id)
			}
		} label: {
			VStack(spacing: 6) {
				spray.bestIcon.view(bucket: .icon)
					.frame(width: 68, height: 68)
					.clipShape(RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
					.opacity(isOwned ? 1 : Double(0.48))
					.frame(maxWidth: .infinity)
					.overlay(alignment: .topTrailing) {
						HStack(spacing: 3) {
							if isFavorited {
								Image(systemName: "star.fill")
									.foregroundStyle(Color.valorantGold)
							}
							if isWishlisted {
								Image(systemName: "heart.fill")
									.foregroundStyle(Color.accentColor)
							}
							if isSelected {
								Image(systemName: "checkmark.circle.fill")
									.foregroundStyle(Color.accentColor)
							}
						}
						.font(.system(size: 11, weight: .bold))
					}
				
				Text(spray.displayName)
					.font(.caption2.weight(isSelected ? .semibold : .medium))
					.foregroundStyle(isSelected ? Color.accentColor : (isOwned ? .primary : .secondary))
					.lineLimit(1)
			}
			.padding(10)
			.frame(maxWidth: .infinity)
			.background(
				Color.secondaryGroupedBackground,
				in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous)
			)
			.overlay {
				RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous)
					.strokeBorder(
						isSelected ? Color.accentColor : Color.cardBorder(for: colorScheme),
						lineWidth: isSelected ? 2 : 0.5
					)
			}
		}
		.buttonStyle(.tactileRow)
		.contextMenu {
			sprayContextMenu(spray, isOwned: isOwned, isFavorited: isFavorited, isWishlisted: isWishlisted)
		}
	}
	
	private func sprayRow(_ spray: SprayInfo) -> some View {
		let isOwned = inventory.sprays.contains(spray.id)
		let isFavorited = favoritesManager.isFavorited(spray.id.rawID, for: activeAccountID)
		let isWishlisted = wishlistManager.contains(kind: .spray, itemID: spray.id.rawID)
		let isSelected = selection.spray == spray.id
		
		return Button {
			if isOwned {
				selection = .spray(spray.id)
				dismiss()
			} else {
				detailTarget = .spray(spray.id)
			}
		} label: {
			HStack(spacing: 14) {
				spray.bestIcon.view(bucket: .icon)
					.frame(width: 44, height: 44)
					.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
					.opacity(isOwned ? 1 : Double(0.5))
				
				VStack(alignment: .leading, spacing: 2) {
					HStack(spacing: 6) {
						Text(spray.displayName)
							.font(.body)
							.foregroundStyle(isOwned ? .primary : .secondary)
							.lineLimit(1)
						
						if spray.category == .contextual {
							Text("Pre/Post")
								.font(.caption2.weight(.semibold))
								.foregroundStyle(.secondary)
								.padding(.horizontal, 6)
								.padding(.vertical, 2)
								.background(Color.tertiaryGroupedBackground, in: Capsule())
						}
					}
					
					if !isOwned {
						Text("Not Owned")
							.font(.caption2)
							.foregroundStyle(.secondary)
					}
				}
				
				Spacer(minLength: 6)
				
				if isFavorited {
					Image(systemName: "star.fill")
						.font(.caption)
						.foregroundStyle(Color.valorantGold)
				}
				if isWishlisted {
					Image(systemName: "heart.fill")
						.font(.caption)
						.foregroundStyle(Color.accentColor)
				}
				if isSelected {
					Image(systemName: "checkmark.circle.fill")
						.font(.system(size: 19))
						.foregroundStyle(Color.accentColor)
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
			.contentShape(Rectangle())
		}
		.buttonStyle(.tactileRow)
		.contextMenu {
			sprayContextMenu(spray, isOwned: isOwned, isFavorited: isFavorited, isWishlisted: isWishlisted)
		}
	}
	
	@ViewBuilder
	private func sprayContextMenu(_ spray: SprayInfo, isOwned: Bool, isFavorited: Bool, isWishlisted: Bool) -> some View {
		Button {
			detailTarget = .spray(spray.id)
		} label: {
			Label("View Details", systemImage: "info.circle")
		}
		
		if isOwned && activeAccountID != nil {
			Button {
				Task {
					await load { client in
						try await favoritesManager.toggleFavorite(itemID: spray.id.rawID, using: client)
					}
				}
			} label: {
				Label(
					isFavorited ? String(localized: "Remove Favorite") : String(localized: "Favorite"),
					systemImage: isFavorited ? "star.slash" : "star"
				)
			}
		}
		
		Button {
			wishlistManager.toggle(kind: .spray, itemID: spray.id.rawID)
		} label: {
			Label(
				isWishlisted ? String(localized: "Remove from Wishlist") : String(localized: "Add to Wishlist"),
				systemImage: isWishlisted ? "heart.slash" : "heart"
			)
		}
	}
	
	// MARK: - Totems (Flex)
	
	@ViewBuilder
	private var totemsContent: some View {
		LoadoutPickerStatsPill(
			total: cachedTotems.total,
			shown: cachedTotems.visible.count,
			favorites: nil,
			owned: cachedTotems.owned
		)
		
		LazyVStack(spacing: 0) {
			clearExpressionRow
			
			ForEach(cachedTotems.visible) { flex in
				Divider()
					.opacity(Double(0.25))
					.padding(.leading, 16)
				
				totemRow(flex, isOwned: cachedTotems.ownedIDs.contains(flex.id))
			}
			
			if cachedTotems.visible.isEmpty {
				Divider()
					.opacity(Double(0.25))
					.padding(.leading, 16)
				emptyFilterRow(label: "No matching flex items found.")
			}
		}
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
		.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	private func totemRow(_ flex: FlexInfo, isOwned: Bool) -> some View {
		let isWishlisted = wishlistManager.contains(kind: .flex, itemID: flex.id.rawID)
		let isSelected = selection.totem == flex.id
		
		return Button {
			if isOwned {
				selection = .totem(flex.id)
				dismiss()
			} else {
				detailTarget = .totem(flex.id)
			}
		} label: {
			HStack(spacing: 14) {
				Group {
					if let icon = flex.displayIcon {
						icon.view(bucket: .icon)
					} else {
						ZStack {
							Color.tertiaryGroupedBackground
							Image(systemName: "sparkles")
								.font(.subheadline)
								.foregroundStyle(.secondary)
						}
					}
				}
				.frame(width: 44, height: 44)
				.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
				.opacity(isOwned ? 1 : Double(0.5))
				
				VStack(alignment: .leading, spacing: 2) {
					Text(flex.displayName)
						.font(.body)
						.foregroundStyle(isOwned ? .primary : .secondary)
						.lineLimit(1)
					
					if !isOwned {
						Text("Not Owned")
							.font(.caption2)
							.foregroundStyle(.secondary)
					}
				}
				
				Spacer(minLength: 6)
				
				if isWishlisted {
					Image(systemName: "heart.fill")
						.font(.caption)
						.foregroundStyle(Color.accentColor)
				}
				if isSelected {
					Image(systemName: "checkmark.circle.fill")
						.font(.system(size: 19))
						.foregroundStyle(Color.accentColor)
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
			.contentShape(Rectangle())
		}
		.buttonStyle(.tactileRow)
		.contextMenu {
			Button {
				detailTarget = .totem(flex.id)
			} label: {
				Label("View Details", systemImage: "info.circle")
			}
			
			Button {
				wishlistManager.toggle(kind: .flex, itemID: flex.id.rawID)
			} label: {
				Label(
					isWishlisted ? String(localized: "Remove from Wishlist") : String(localized: "Add to Wishlist"),
					systemImage: isWishlisted ? "heart.slash" : "heart"
				)
			}
		}
	}
	
	// MARK: - Shared Rows
	
	private var clearExpressionRow: some View {
		Button {
			selection = .empty
			dismiss()
		} label: {
			HStack(spacing: 14) {
				Image(systemName: "xmark")
					.font(.system(size: 18, weight: .medium))
					.foregroundStyle(Color.accentColor)
					.frame(width: 44, height: 32)
				
				Text("No Expression")
					.font(.body)
					.foregroundStyle(.primary)
				
				Spacer()
				
				if selection.isEmpty {
					Image(systemName: "checkmark.circle.fill")
						.font(.system(size: 19))
						.foregroundStyle(Color.accentColor)
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
			.contentShape(Rectangle())
		}
		.buttonStyle(.tactileRow)
	}
	
	private func emptyFilterRow(label: LocalizedStringKey) -> some View {
		Text(label)
			.font(.subheadline)
			.foregroundStyle(.secondary)
			.frame(maxWidth: .infinity)
			.padding(.vertical, 24)
			.padding(.horizontal, 16)
	}
}
