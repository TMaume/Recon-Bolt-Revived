import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct BuddyPicker: View {
	enum BuddyFilter: String, CaseIterable, Identifiable {
		case all = "All Buddies"
		case owned = "Owned"
		case available = "Available (Free)"
		case equipped = "Equipped"
		case favorites = "Favorites"
		case unowned = "Not Owned"
		
		var id: String { rawValue }
		
		var localizedTitle: String {
			switch self {
			case .all: return String(localized: "All Buddies")
			case .owned: return String(localized: "Owned")
			case .available: return String(localized: "Available (Free)")
			case .equipped: return String(localized: "Equipped")
			case .favorites: return String(localized: "Favorites")
			case .unowned: return String(localized: "Not Owned")
			}
		}
	}
	
	enum BuddySort: String, CaseIterable, Identifiable {
		case ownedFirst = "Owned First"
		case availableFirst = "Available First"
		case equippedFirst = "Equipped First"
		case nameAscending = "Name (A–Z)"
		case nameDescending = "Name (Z–A)"
		
		var id: String { rawValue }
		
		var localizedTitle: String {
			switch self {
			case .ownedFirst: return String(localized: "Owned First")
			case .availableFirst: return String(localized: "Available First")
			case .equippedFirst: return String(localized: "Equipped First")
			case .nameAscending: return String(localized: "Name (A–Z)")
			case .nameDescending: return String(localized: "Name (Z–A)")
			}
		}
	}
	
	var weapon: Weapon.ID
	@Binding var loadout: UpdatableLoadout
	var inventory: Inventory
	
	@State private var isAssigningBuddy = false
	@State private var buddyToAssign: BuddyLevel?
	@State private var inspectedBuddy: BuddyLevel?
	@State private var search = ""
	@State private var filter: BuddyFilter = .owned
	@State private var sort: BuddySort = .ownedFirst
	@State private var cachedBuddyLevels: [BuddyLevel] = []
	@State private var cachedStats: (total: Int, shown: Int, favs: Int, owned: Int) = (0, 0, 0, 0)
	
	@EnvironmentObject private var accountManager: AccountManager
	@EnvironmentObject private var favoritesManager: FavoritesManager
	@Environment(\.valorantLoad) private var load
	@Environment(\.assets) private var assets
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	
	private var activeAccountID: User.ID? {
		accountManager.activeAccount?.id
	}
	
	private struct CacheKey: Equatable {
		let search: String
		let filter: BuddyFilter
		let sort: BuddySort
		let ownedCount: Int
		let favCount: Int
		let equippedHash: Int
		let assetsVersion: AssetVersion?
	}
	
	private let columns = [
		GridItem(.flexible(), spacing: 10),
		GridItem(.flexible(), spacing: 10),
	]
	
	private var isDefaultFilterAndSort: Bool {
		filter == .owned && sort == .ownedFirst
	}
	
	var body: some View {
		buddyList
			.confirmationDialog(
				Text("Out of instances!", comment: "Buddy Picker: alert shown when both instances of a buddy are in use"),
				isPresented: $isAssigningBuddy,
				titleVisibility: .visible,
				presenting: buddyToAssign
			) { level in
				let instances = inventory.buddies[level.id] ?? []
				ForEach(instances, id: \.self) { instance in
					if let currentOwner = loadout.currentWeapon(for: instance) {
						Button {
							guard var currentGun = loadout.guns[currentOwner],
							      var targetGun = loadout.guns[weapon] else { return }
							currentGun.buddy = nil
							targetGun.buddy = level.instance(instance)
							loadout.guns[currentOwner] = currentGun
							loadout.guns[weapon] = targetGun
							dismiss()
						} label: {
							let name = assets?.weapons[currentOwner]?.displayName ?? "Unknown Weapon"
							Text("Move from \(name)")
						}
					}
				}
			} message: { level in
				Text("Choose a weapon to take \(level.buddy.displayName) from.", comment: "Buddy Picker: alert shown when both instances of a buddy are in use")
			}
			.navigationTitle("Choose Buddy")
			.navigationBarTitleDisplayMode(.inline)
	}
	
	@ViewBuilder
	private var buddyList: some View {
		AssetsUnwrappingView { assets in
			let equippedHash = loadout.guns.values.compactMap(\.buddy?.instance.rawID).hashValue
			let key = CacheKey(
				search: search,
				filter: filter,
				sort: sort,
				ownedCount: inventory.buddies.count,
				favCount: favoritesManager.favorites(for: activeAccountID)?.favoritedContent.count ?? 0,
				equippedHash: equippedHash,
				assetsVersion: assets.version
			)
			let visible = cachedBuddyLevels
			let equippedSelection = loadout.guns[weapon]?.buddy?.instance
			
			ScrollView {
				VStack(spacing: 14) {
					LoadoutPickerSearchField(prompt: "Search buddies", text: $search)
					
					LoadoutPickerStatsPill(
						total: cachedStats.total,
						shown: cachedStats.shown,
						favorites: cachedStats.favs,
						owned: cachedStats.owned
					)
					
					if !isDefaultFilterAndSort {
						HStack(spacing: 8) {
							Label("\(filter.localizedTitle) · \(sort.localizedTitle)", systemImage: "arrow.up.arrow.down")
								.font(.caption.weight(.medium))
								.foregroundStyle(.secondary)
								.lineLimit(1)
							Spacer()
							Button("Reset") {
								filter = .owned
								sort = .ownedFirst
							}
							.font(.caption.weight(.semibold))
							.foregroundStyle(Color.accentColor)
						}
						.padding(.horizontal, 14)
						.padding(.vertical, 8)
						.background(Color.secondaryGroupedBackground, in: Capsule())
						.overlay {
							Capsule()
								.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.5)
						}
					}
					
					if search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && filter != .unowned {
						Button {
							if var gun = loadout.guns[weapon] {
								gun.buddy = nil
								loadout.guns[weapon] = gun
							}
							dismiss()
						} label: {
							HStack(spacing: 12) {
								Image(systemName: "xmark")
									.font(.subheadline.weight(.semibold))
									.foregroundStyle(Color.accentColor)
									.frame(width: 28, height: 28)
									.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
								
								Text(String(localized: "No Buddy", comment: "Buddy picker: option at the top to select no buddy"))
									.font(.body.weight(.medium))
									.foregroundStyle(.primary)
								
								Spacer()
								
								if loadout.guns[weapon]?.buddy == nil {
									Image(systemName: "checkmark.circle.fill")
										.foregroundStyle(Color.accentColor)
								}
							}
							.padding(.horizontal, 14)
							.padding(.vertical, 12)
							.background(
								Color.secondaryGroupedBackground,
								in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
							)
							.cardStroke(AppRadius.card, colorScheme: colorScheme)
						}
						.buttonStyle(.tactileRow)
					}
					
					if visible.isEmpty {
						VStack(spacing: 10) {
							Text("No matching buddies")
								.font(.headline)
							Text("Adjust your search or filter to see more buddies.")
								.font(.subheadline)
								.foregroundStyle(.secondary)
							if filter != .all {
								Button("Show All Buddies") {
									filter = .all
								}
								.font(.subheadline.weight(.semibold))
								.buttonStyle(.bordered)
								.padding(.top, 2)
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
							ForEach(visible) { level in
								buddyTile(level, equippedSelection: equippedSelection, assets: assets)
							}
						}
					}
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.toolbar {
				ToolbarItem(placement: .navigationBarTrailing) {
					sortAndFilterMenu
				}
			}
			.task(id: key) {
				refreshVisibleBuddies(assets: assets)
			}
			.valorantLoadTask(id: activeAccountID) { client in
				favoritesManager.cacheInventory(inventory, for: client.userID)
				await favoritesManager.refreshIfNeeded(using: client)
			}
			.sheet(item: $inspectedBuddy) { level in
				let isOwned = !(inventory.buddies[level.id]?.isEmpty ?? true)
				let targetWeaponName = assets.weapons[weapon]?.displayName
				BuddyInspectorSheet(
					buddy: level.buddy,
					level: level,
					inventory: inventory,
					loadout: loadout,
					targetWeaponName: targetWeaponName,
					onEquip: isOwned ? {
						assign(level)
					} : nil
				)
			}
		}
	}
	
	private var sortAndFilterMenu: some View {
		let isModified = !isDefaultFilterAndSort
		return Menu {
			Section("Filter") {
				ForEach(BuddyFilter.allCases) { option in
					Button {
						filter = option
					} label: {
						HStack {
							Text(option.localizedTitle)
							if filter == option {
								Image(systemName: "checkmark")
							}
						}
					}
				}
			}
			
			Section("Sort") {
				ForEach(BuddySort.allCases) { option in
					Button {
						sort = option
					} label: {
						HStack {
							Text(option.localizedTitle)
							if sort == option {
								Image(systemName: "checkmark")
							}
						}
					}
				}
			}
		} label: {
			ZStack {
				Circle()
					.fill(isModified ? Color.accentColor : Color.secondaryGroupedBackground)
					.overlay {
						Circle()
							.strokeBorder(
								LinearGradient(
									colors: isModified
										? [Color.accentColor.opacity(Double(0.75)), Color.accentColor.opacity(Double(0.2))]
										: (colorScheme == .dark
											? [Color.white.opacity(Double(0.16)), Color.white.opacity(Double(0.04))]
											: [Color.black.opacity(Double(0.08)), Color.black.opacity(Double(0.02))]),
									startPoint: .top,
									endPoint: .bottom
								),
								lineWidth: 0.75
							)
					}
					.frame(width: 30, height: 30)
				
				Image(systemName: "arrow.up.arrow.down")
					.font(.system(size: 13, weight: .semibold))
					.foregroundStyle(isModified ? Color.white : Color.primary)
			}
		}
	}
	
	private func buddyTile(
		_ level: BuddyLevel,
		equippedSelection: Weapon.Buddy.Instance.ID?,
		assets: AssetCollection
	) -> some View {
		let instances = inventory.buddies[level.id] ?? []
		let isOwned = !instances.isEmpty
		let isSelected = instances.contains { $0 == equippedSelection }
		let isFavorited = isBuddyFavorited(level)
		let status = availabilityStatus(for: instances, equippedHere: isSelected, assets: assets)
		
		return Button {
			if isOwned {
				assign(level)
			} else {
				inspectedBuddy = level
			}
		} label: {
			VStack(spacing: 8) {
				level.buddy.displayIcon.view(bucket: .icon)
					.frame(width: 56, height: 56)
					.frame(maxWidth: .infinity)
					.opacity(isOwned ? Double(1) : Double(0.48))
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
										.foregroundStyle(.secondary)
								}
							}
							.font(.system(size: 11, weight: .bold))
						}
					}
				
				Text(level.buddy.displayName)
					.font(.caption.weight(.semibold))
					.foregroundStyle(isOwned ? .primary : .secondary)
					.lineLimit(1)
				
				Text(status.label)
					.font(.caption2.weight(.medium))
					.foregroundStyle(status.color)
					.padding(.horizontal, 8)
					.padding(.vertical, 2)
					.background(status.color.opacity(Double(0.12)), in: Capsule())
					.lineLimit(1)
			}
			.padding(12)
			.frame(maxWidth: .infinity)
			.background(
				Color.secondaryGroupedBackground,
				in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
			)
			.overlay {
				RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
					.strokeBorder(
						isSelected ? Color.accentColor : Color.cardBorder(for: colorScheme),
						lineWidth: isSelected ? 1.5 : 0.5
					)
			}
		}
		.buttonStyle(.tactileRow)
		.contextMenu {
			Button {
				inspectedBuddy = level
			} label: {
				Label("Inspect Buddy", systemImage: "eye")
			}
			
			if isOwned {
				Button {
					assign(level)
				} label: {
					Label("Equip Buddy", systemImage: "checkmark.circle")
				}
			}
			
			if isOwned && activeAccountID != nil {
				Button {
					Task {
						await load { client in
							try await toggleBuddyFavorite(level, using: client)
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
	
	private func refreshVisibleBuddies(assets: AssetCollection) {
		let allLevels = assets.buddies.values
			.filter { !$0.levels.isEmpty }
			.map(BuddyLevel.init)
		
		let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
		let ownedCount = allLevels.count { !(inventory.buddies[$0.id]?.isEmpty ?? true) }
		let favCount = allLevels.count { isBuddyFavorited($0) }
		
		func freeInstances(for level: BuddyLevel) -> Int {
			let instances = inventory.buddies[level.id] ?? []
			return instances.count { loadout.currentWeapon(for: $0) == nil }
		}
		
		func equippedInstances(for level: BuddyLevel) -> Int {
			let instances = inventory.buddies[level.id] ?? []
			return instances.count { loadout.currentWeapon(for: $0) != nil }
		}
		
		let filtered = allLevels.filter { level in
			let instances = inventory.buddies[level.id] ?? []
			let isOwned = !instances.isEmpty
			let isFav = isBuddyFavorited(level)
			
			let matchesFilter: Bool = {
				switch filter {
				case .all:
					return true
				case .owned:
					return isOwned
				case .available:
					return isOwned && freeInstances(for: level) > 0
				case .equipped:
					return isOwned && equippedInstances(for: level) > 0
				case .favorites:
					return isFav
				case .unowned:
					return !isOwned
				}
			}()
			
			guard matchesFilter else { return false }
			return query.isEmpty || level.buddy.displayName.localizedCaseInsensitiveContains(query)
		}
		
		let sorted = filtered.sorted { lhs, rhs in
			let lhsOwned = !(inventory.buddies[lhs.id]?.isEmpty ?? true)
			let rhsOwned = !(inventory.buddies[rhs.id]?.isEmpty ?? true)
			let lhsFav = isBuddyFavorited(lhs)
			let rhsFav = isBuddyFavorited(rhs)
			
			switch sort {
			case .ownedFirst:
				if lhsOwned != rhsOwned { return lhsOwned }
				if lhsFav != rhsFav { return lhsFav }
				let lFree = freeInstances(for: lhs) > 0
				let rFree = freeInstances(for: rhs) > 0
				if lFree != rFree { return lFree }
				return lhs.buddy.displayName.localizedCaseInsensitiveCompare(rhs.buddy.displayName) == .orderedAscending
				
			case .availableFirst:
				if lhsOwned != rhsOwned { return lhsOwned }
				let lFree = freeInstances(for: lhs)
				let rFree = freeInstances(for: rhs)
				if lFree != rFree { return lFree > rFree }
				return lhs.buddy.displayName.localizedCaseInsensitiveCompare(rhs.buddy.displayName) == .orderedAscending
				
			case .equippedFirst:
				let lEq = equippedInstances(for: lhs) > 0
				let rEq = equippedInstances(for: rhs) > 0
				if lEq != rEq { return lEq }
				if lhsOwned != rhsOwned { return lhsOwned }
				return lhs.buddy.displayName.localizedCaseInsensitiveCompare(rhs.buddy.displayName) == .orderedAscending
				
			case .nameAscending:
				return lhs.buddy.displayName.localizedCaseInsensitiveCompare(rhs.buddy.displayName) == .orderedAscending
				
			case .nameDescending:
				return lhs.buddy.displayName.localizedCaseInsensitiveCompare(rhs.buddy.displayName) == .orderedDescending
			}
		}
		
		cachedBuddyLevels = sorted
		cachedStats = (allLevels.count, sorted.count, favCount, ownedCount)
	}
	
	private func isBuddyFavorited(_ level: BuddyLevel) -> Bool {
		favoritesManager.isFavorited(level.id.rawID, for: activeAccountID)
			|| favoritesManager.isFavorited(level.buddy.id.rawID, for: activeAccountID)
	}
	
	private func toggleBuddyFavorite(_ level: BuddyLevel, using client: ValorantClient) async throws {
		let targetID: LowercaseUUID = favoritesManager.isFavorited(level.buddy.id.rawID, for: activeAccountID)
			? level.buddy.id.rawID
			: level.id.rawID
		try await favoritesManager.toggleFavorite(itemID: targetID, using: client)
	}
	
	private func availabilityStatus(
		for instances: [Weapon.Buddy.Instance.ID],
		equippedHere: Bool,
		assets: AssetCollection
	) -> (label: String, color: Color) {
		guard !instances.isEmpty else {
			return (String(localized: "Not Owned"), .secondary)
		}
		let freeCount = instances.count { loadout.currentWeapon(for: $0) == nil }
		if freeCount > 0 {
			return (String(localized: "\(freeCount) free"), .valorantPositive)
		}
		if equippedHere {
			return (String(localized: "Equipped"), .accentColor)
		}
		let owners = instances.compactMap { loadout.currentWeapon(for: $0) }
		if let firstOwner = owners.first, let name = assets.weapons[firstOwner]?.displayName {
			return (owners.count == 1 ? String(localized: "Equipped: \(name)") : String(localized: "In use"), .orange)
		}
		return (String(localized: "In use"), .orange)
	}
	
	func assign(_ level: BuddyLevel) {
		let instances = inventory.buddies[level.id] ?? []
		let unassigned = instances.first { instance in
			return loadout.currentWeapon(for: instance) == nil
		}
		
		if let instance = unassigned {
			guard var gun = loadout.guns[weapon] else { return }
			gun.buddy = level.instance(instance)
			loadout.guns[weapon] = gun
			dismiss()
		} else {
			buddyToAssign = level
			isAssigningBuddy = true
		}
	}
}

struct BuddyInspectorSheet: View {
	let buddy: BuddyInfo
	let level: BuddyLevel
	var inventory: Inventory? = nil
	var loadout: UpdatableLoadout? = nil
	var targetWeaponName: String? = nil
	var onEquip: (() -> Void)? = nil
	
	@EnvironmentObject private var accountManager: AccountManager
	@EnvironmentObject private var favoritesManager: FavoritesManager
	@EnvironmentObject private var wishlistManager: WishlistManager
	@Environment(\.valorantLoad) private var load
	@Environment(\.assets) private var assets
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	
	private var activeAccountID: User.ID? {
		accountManager.activeAccount?.id
	}
	
	private var effectiveInventory: Inventory? {
		inventory ?? favoritesManager.inventory(for: activeAccountID)
	}
	
	private var instances: [Weapon.Buddy.Instance.ID] {
		if let direct = effectiveInventory?.buddies[level.id], !direct.isEmpty {
			return direct
		}
		return buddy.levels.flatMap { effectiveInventory?.buddies[$0.id] ?? [] }
	}
	
	private var isOwned: Bool {
		!instances.isEmpty
	}
	
	private var isFavorited: Bool {
		favoritesManager.isFavorited(level.id.rawID, for: activeAccountID)
			|| favoritesManager.isFavorited(buddy.id.rawID, for: activeAccountID)
	}
	
	private var isWishlisted: Bool {
		wishlistManager.contains(kind: .buddy, itemID: buddy.id.rawID)
	}
	
	var body: some View {
		let freeCount = loadout.map { current in instances.count { current.currentWeapon(for: $0) == nil } } ?? 0
		let equippedWeapons: [(weaponID: Weapon.ID, name: String)] = loadout.map { current in
			instances.compactMap { instance in
				guard let wID = current.currentWeapon(for: instance) else { return nil }
				let wName = assets?.weapons[wID]?.displayName ?? String(localized: "Weapon")
				return (wID, wName)
			}
		} ?? []
		
		NavigationStack {
			ScrollView {
				VStack(alignment: .leading, spacing: 18) {
					// Hero buddy artwork card
					VStack(spacing: 14) {
						ZStack {
							ReconAmbientWash(
								color: isOwned ? .accentColor : .secondary,
								opacity: colorScheme == .dark ? Double(0.18) : Double(0.08),
								center: .center,
								radius: 130
							)
							
							buddy.displayIcon.view(bucket: .full)
								.frame(width: 180, height: 180)
								.padding(.vertical, 8)
						}
						
						HStack(spacing: 10) {
							let statusColor: Color = isOwned ? .valorantPositive : .secondary
							Label(
								isOwned ? String(localized: "Owned") : String(localized: "Not Owned"),
								systemImage: isOwned ? "checkmark.circle.fill" : "lock.fill"
							)
							.font(.caption.weight(.bold))
							.foregroundStyle(statusColor)
							.padding(.horizontal, 10)
							.padding(.vertical, 5)
							.background(statusColor.opacity(Double(0.14)), in: Capsule())
							
							if isOwned && activeAccountID != nil {
								Button {
									Task {
										await load { client in
											let targetID: LowercaseUUID = favoritesManager.isFavorited(buddy.id.rawID, for: activeAccountID)
												? buddy.id.rawID
												: level.id.rawID
											try await favoritesManager.toggleFavorite(itemID: targetID, using: client)
										}
									}
								} label: {
									Label(
										isFavorited ? String(localized: "Favorited") : String(localized: "Favorite"),
										systemImage: isFavorited ? "star.fill" : "star"
									)
									.font(.caption.weight(.bold))
									.foregroundStyle(isFavorited ? Color.valorantGold : .secondary)
									.padding(.horizontal, 10)
									.padding(.vertical, 5)
									.background(
										(isFavorited ? Color.valorantGold : Color.secondary).opacity(Double(0.14)),
										in: Capsule()
									)
								}
								.buttonStyle(.reconCardPress)
							}
						}
					}
					.padding(16)
					.frame(maxWidth: .infinity)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
					
					if loadout != nil {
						// Instances & equipped weapons
						VStack(alignment: .leading, spacing: 8) {
							ReconSectionHeader("Instances & Loadout", systemImage: "tag.fill")
							
							VStack(spacing: 0) {
								HStack(spacing: 0) {
									instanceStatColumn(value: "\(instances.count)", label: "Owned Instances", color: .primary)
									Divider().frame(height: 28).opacity(Double(0.28))
									instanceStatColumn(value: "\(freeCount)", label: "Available", color: freeCount > 0 ? .valorantPositive : .secondary)
								}
								.padding(.vertical, 14)
								
								Divider().opacity(Double(0.25))
								
								if equippedWeapons.isEmpty {
									HStack(spacing: 10) {
										Image(systemName: "minus.circle")
											.foregroundStyle(.secondary)
										Text("Not currently equipped on any weapon")
											.font(.subheadline)
											.foregroundStyle(.secondary)
										Spacer()
									}
									.padding(14)
								} else {
									VStack(spacing: 0) {
										ForEach(Array(equippedWeapons.enumerated()), id: \.offset) { index, item in
											HStack(spacing: 12) {
												WeaponImage.killStreamIcon(item.weaponID)
													.scaledToFit()
													.frame(width: 56, height: 22)
													.foregroundStyle(.primary)
												Text(item.name)
													.font(.subheadline.weight(.semibold))
												Spacer()
												Text("Equipped")
													.font(.caption.weight(.semibold))
													.foregroundStyle(Color.accentColor)
											}
											.padding(.horizontal, 14)
											.padding(.vertical, 11)
											
											if index < equippedWeapons.count - 1 {
												Divider().opacity(Double(0.22)).padding(.leading, 14)
											}
										}
									}
								}
							}
							.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
						}
					} else if isOwned {
						VStack(alignment: .leading, spacing: 8) {
							ReconSectionHeader("Inventory", systemImage: "tag.fill")
							
							HStack(spacing: 0) {
								instanceStatColumn(value: "\(instances.count)", label: "Owned Instances", color: .valorantPositive)
							}
							.padding(.vertical, 14)
							.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
						}
					}
					
					if isOwned, let onEquip {
						Button {
							dismiss()
							onEquip()
						} label: {
							Group {
								if let targetWeaponName {
									Text("Equip on \(targetWeaponName)")
								} else {
									Text("Equip Buddy")
								}
							}
							.font(.headline)
								.foregroundStyle(.white)
								.frame(maxWidth: .infinity)
								.padding(.vertical, 14)
								.background(Color.accentColor, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
						}
						.buttonStyle(.reconCardPress)
					}
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle(buddy.displayName)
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
				
				if loadout == nil {
					ToolbarItem(placement: .navigationBarTrailing) {
						LoadoutActionCircleButton(
							icon: isWishlisted ? "heart.fill" : "heart",
							isActive: isWishlisted,
							activeColor: .accentColor
						) {
							wishlistManager.toggle(kind: .buddy, itemID: buddy.id.rawID)
						}
					}
				}
			}
			.valorantLoadTask(id: activeAccountID) { client in
				if let inventory {
					favoritesManager.cacheInventory(inventory, for: client.userID)
					await favoritesManager.refreshIfNeeded(using: client)
				} else {
					async let favsTask: Void = favoritesManager.refreshIfNeeded(using: client)
					async let invTask: Void = favoritesManager.refreshInventoryIfNeeded(using: client)
					_ = await (favsTask, invTask)
				}
			}
		}
	}
	
	private func instanceStatColumn(value: String, label: LocalizedStringKey, color: Color) -> some View {
		VStack(spacing: 3) {
			Text(value)
				.font(.title3.weight(.bold).monospacedDigit())
				.foregroundStyle(color)
			Text(label)
				.font(.caption2.weight(.semibold))
				.foregroundStyle(.secondary)
		}
		.frame(maxWidth: .infinity)
	}
}

extension BuddyLevel: SearchableAsset {
	var searchableText: String { buddy.displayName }
}
