import ReconBoltWidgetCore
import SwiftUI

struct AppIconPicker: View {
	@ObservedObject var manager: AppIconManager
	var accountManager: AccountManager? = nil
	@ObservedObject private var secretCodeManager = SecretCodeManager.shared
	@ObservedObject private var favorites = AppIconFavoritesStore.shared
	@Environment(\.ownsProVersion) var ownsProVersion
	@Environment(\.colorScheme) private var colorScheme
	
	@AppStorage("AppIconPicker.layoutMode") private var layoutModeRaw = AppIconLayoutMode.grid3.rawValue
	
	@State private var selectedFilter: FilterTab = .all
	@State private var searchQuery = ""
	@State private var unlockedOnly = false
	@State private var previewTarget: AppIcon?
	@State private var collapsedCategories: Set<AppIconCategory> = []
	@State var selectionError: Error?
	
	private enum FilterTab: Hashable {
		case all
		case favorites
		case category(AppIconCategory)
	}
	
	private var layoutMode: AppIconLayoutMode {
		AppIconLayoutMode(rawValue: layoutModeRaw) ?? .grid3
	}
	
	private struct CatalogSnapshot {
		let visible: [AppIcon]
		let unlocked: [AppIcon]
		let favorites: [AppIcon]
		let trimmedQuery: String
		let lowercasedQuery: String
	}
	
	private func makeSnapshot() -> CatalogSnapshot {
		let visible = AppIcon.all.filter { icon in
			if !isProud && (icon == .pride || icon == .prideDark) { return false }
			if icon.category == .secret && !secretCodeManager.isUnlocked(icon) { return false }
			return true
		}
		let unlocked = visible.filter(isAllowed)
		let favs = visible.filter { favorites.isFavorite($0) }
		let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
		return CatalogSnapshot(
			visible: visible,
			unlocked: unlocked,
			favorites: favs,
			trimmedQuery: trimmed,
			lowercasedQuery: trimmed.lowercased()
		)
	}
	
	private func isFiltering(_ snapshot: CatalogSnapshot) -> Bool {
		!snapshot.trimmedQuery.isEmpty || unlockedOnly || selectedFilter != .all
	}
	
	private func isRankLocked(_ icon: AppIcon) -> Bool {
		icon.requiredRankTier != nil && !secretCodeManager.isRankIconUnlocked(icon)
	}
	
	private func isAllowed(_ icon: AppIcon) -> Bool {
		if isRankLocked(icon) { return false }
		if icon.category == .secret && !secretCodeManager.isUnlocked(icon) { return false }
		return ownsProVersion || icon.isFree || isInSwiftUIPreview
	}
	
	private func filteredIcons(in pool: [AppIcon], snapshot: CatalogSnapshot) -> [AppIcon] {
		let query = snapshot.lowercasedQuery
		guard unlockedOnly || !query.isEmpty else { return pool }
		return pool.filter { icon in
			if unlockedOnly && !isAllowed(icon) { return false }
			if !query.isEmpty && !icon.matches(lowercasedQuery: query) { return false }
			return true
		}
	}
	
	private func displayedFlatIcons(for snapshot: CatalogSnapshot) -> [AppIcon] {
		switch selectedFilter {
		case .all:
			return filteredIcons(in: snapshot.visible, snapshot: snapshot)
		case .favorites:
			return filteredIcons(in: snapshot.favorites, snapshot: snapshot)
		case .category(let category):
			let pool = (AppIcon.byCategory[category] ?? []).filter { icon in
				if !isProud && (icon == .pride || icon == .prideDark) { return false }
				if icon.category == .secret && !secretCodeManager.isUnlocked(icon) { return false }
				return true
			}
			return filteredIcons(in: pool, snapshot: snapshot)
		}
	}
	
	var body: some View {
		let snapshot = makeSnapshot()
		return ScrollView {
			VStack(alignment: .leading, spacing: 18) {
				activeIconHeroCard(snapshot: snapshot)
				
				filterChipsBar(snapshot: snapshot)
				
				contentBody(snapshot: snapshot)
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Choose App Icon")
		.navigationBarTitleDisplayMode(.inline)
		.searchable(
			text: $searchQuery,
			placement: .navigationBarDrawer(displayMode: .automatic),
			prompt: "Search icons, versions, ranks..."
		)
		.toolbar {
			ToolbarItemGroup(placement: .navigationBarTrailing) {
				Button {
					AppHaptics.selection()
					withAnimation(.easeInOut(duration: Double(0.18))) {
						unlockedOnly.toggle()
					}
				} label: {
					Image(systemName: unlockedOnly ? "lock.open.fill" : "lock.open")
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(unlockedOnly ? Color.accentColor : Color.primary)
				}
				.accessibilityLabel(Text("Unlocked Only"))
				
				Menu {
					ForEach(AppIconLayoutMode.allCases) { mode in
						Button {
							AppHaptics.selection()
							withAnimation(.easeInOut(duration: Double(0.18))) {
								layoutModeRaw = mode.rawValue
							}
						} label: {
							HStack {
								Label(mode.localizedTitle, systemImage: mode.systemImage)
								if layoutMode == mode {
									Image(systemName: "checkmark")
								}
							}
						}
					}
				} label: {
					Image(systemName: layoutMode.systemImage)
						.font(.subheadline.weight(.semibold))
				}
				.accessibilityLabel(Text("Layout"))
			}
		}
		.sheet(item: $previewTarget) { icon in
			let flat = displayedFlatIcons(for: snapshot)
			let pool = flat.isEmpty ? snapshot.visible : flat
			AppIconHomeScreenPreviewSheet(
				icons: pool.contains(icon) ? pool : snapshot.visible,
				previewedIcon: icon,
				manager: manager,
				favorites: favorites,
				secretCodeManager: secretCodeManager,
				ownsProVersion: ownsProVersion,
				isInPreview: isInSwiftUIPreview
			) { chosen in
				await selectIcon(chosen)
			}
		}
		.alert(Text("Could not Change App Icon!"), for: $selectionError)
		.task {
			if let accountManager {
				await secretCodeManager.syncPeakRanks(from: accountManager)
				await secretCodeManager.refreshOwnerStatus(from: accountManager)
			}
		}
	}
	
	// MARK: - Active Icon Hero Card
	
	private func activeIconHeroCard(snapshot: CatalogSnapshot) -> some View {
		let active = manager.currentIcon
		let isFav = favorites.isFavorite(active)
		return VStack(spacing: 14) {
			HStack(spacing: 14) {
				Button {
					AppHaptics.selection()
					previewTarget = active
				} label: {
					AppIcon.Thumbnail(icon: active, size: 74)
						.overlay(alignment: .bottomTrailing) {
							Image(systemName: "iphone")
								.font(.system(size: 10, weight: .bold))
								.foregroundStyle(.white)
								.frame(width: 22, height: 22)
								.background(Color.black.opacity(Double(0.65)), in: Circle())
								.offset(x: 4, y: 4)
						}
				}
				.buttonStyle(.plain)
				.accessibilityLabel(Text("Home Screen Preview"))
				
				VStack(alignment: .leading, spacing: 5) {
					HStack(spacing: 6) {
						Text(active.category.localizedTitle)
							.font(.caption2.weight(.bold))
							.textCase(.uppercase)
							.foregroundStyle(.tint)
							.padding(.horizontal, 7)
							.padding(.vertical, 2)
							.background { Capsule().fill(.tint).opacity(Double(0.14)) }
						
						if let tag = active.releaseTag {
							Text(verbatim: tag)
								.font(.caption2.weight(.semibold))
								.foregroundStyle(.secondary)
								.padding(.horizontal, 6)
								.padding(.vertical, 2)
								.background(Color.secondary.opacity(Double(0.14)), in: Capsule())
						}
						
						Spacer(minLength: 4)
						
						Text("\(snapshot.unlocked.count)/\(snapshot.visible.count) unlocked")
							.font(.caption2.weight(.semibold).monospacedDigit())
							.foregroundStyle(.secondary)
							.lineLimit(1)
					}
					
					active.name
						.font(.title3.weight(.bold))
						.foregroundStyle(.primary)
						.lineLimit(1)
					
					active.description
						.font(.caption)
						.foregroundStyle(.secondary)
						.lineLimit(2)
						.fixedSize(horizontal: false, vertical: true)
				}
			}
			
			HStack(spacing: 8) {
				Button {
					AppHaptics.selection()
					previewTarget = active
				} label: {
					Label("Preview", systemImage: "iphone")
						.font(.caption.weight(.semibold))
						.lineLimit(1)
						.foregroundStyle(.tint)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 9)
						.background { RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous).fill(.tint).opacity(Double(0.14)) }
				}
				.buttonStyle(.reconCardPress)
				
				Button {
					randomizeIcon(from: snapshot.unlocked)
				} label: {
					Label("Surprise Me", systemImage: "shuffle")
						.font(.caption.weight(.semibold))
						.lineLimit(1)
						.foregroundStyle(.primary)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 9)
						.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
				}
				.buttonStyle(.reconCardPress)
				.disabled(snapshot.unlocked.count <= 1)
				
				Button {
					AppHaptics.selection()
					withAnimation(.spring(response: Double(0.25), dampingFraction: Double(0.75))) {
						favorites.toggle(active)
					}
				} label: {
					Image(systemName: isFav ? "star.fill" : "star")
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(isFav ? Color.valorantGold : Color.secondary)
						.frame(width: 38, height: 34)
						.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
				}
				.buttonStyle(.reconCardPress)
				.accessibilityLabel(isFav ? Text("Unfavorite") : Text("Favorite"))
			}
		}
		.padding(14)
		.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme, accentTint: .accentColor)
	}
	
	// MARK: - Filter Chips Bar
	
	private func filterChipsBar(snapshot: CatalogSnapshot) -> some View {
		ScrollViewReader { proxy in
			ScrollView(.horizontal, showsIndicators: false) {
				HStack(spacing: 8) {
					filterChip(
						tab: .all,
						title: "All",
						count: snapshot.visible.count
					)
					.id(FilterTab.all)
					
					filterChip(
						tab: .favorites,
						title: "Favorites",
						systemImage: "star.fill",
						count: snapshot.favorites.isEmpty ? nil : snapshot.favorites.count
					)
					.id(FilterTab.favorites)
					
					ForEach(AppIconCategory.allCases) { category in
						let badge: String? = {
							switch category {
							case .ranks:
								let unlocked = AppIcon.rankIcons.filter { secretCodeManager.isRankIconUnlocked($0) }.count
								return "\(unlocked)/\(AppIcon.rankIcons.count)"
							case .secret:
								let unlocked = secretCodeManager.unlockedSecretIcons.count
								return unlocked > 0 ? "\(unlocked)" : nil
							default:
								return nil
							}
						}()
						filterChip(
							tab: .category(category),
							title: category.localizedTitle,
							systemImage: category.systemImage,
							badgeText: badge
						)
						.id(FilterTab.category(category))
					}
				}
				.padding(.vertical, 2)
			}
			.onChange(of: selectedFilter) { newTab in
				withAnimation(.easeInOut(duration: Double(0.2))) {
					proxy.scrollTo(newTab, anchor: .center)
				}
			}
		}
	}
	
	private func filterChip(
		tab: FilterTab,
		title: LocalizedStringKey,
		systemImage: String? = nil,
		count: Int? = nil,
		badgeText: String? = nil
	) -> some View {
		let isSelected = selectedFilter == tab
		let displayBadge = badgeText ?? count.map { "\($0)" }
		return Button {
			AppHaptics.selection()
			withAnimation(.easeInOut(duration: Double(0.18))) {
				selectedFilter = tab
			}
		} label: {
			HStack(spacing: 5) {
				if let systemImage {
					Image(systemName: systemImage)
						.font(.caption2.weight(.bold))
				}
				Text(title)
					.font(.caption.weight(isSelected ? .bold : .semibold))
					.lineLimit(1)
				if let displayBadge {
					Text(verbatim: displayBadge)
						.font(.caption2.weight(.bold).monospacedDigit())
						.opacity(Double(isSelected ? 0.85 : 0.65))
				}
			}
			.foregroundStyle(isSelected ? Color.white : Color.primary)
			.padding(.horizontal, 12)
			.padding(.vertical, 7)
			.background(
				isSelected ? Color.accentColor : Color.secondaryGroupedBackground,
				in: Capsule()
			)
			.overlay {
				Capsule()
					.strokeBorder(
						isSelected ? Color.clear : Color.cardBorder(for: colorScheme),
						lineWidth: 1
					)
			}
		}
		.buttonStyle(.plain)
	}
	
	// MARK: - Content Body
	
	@ViewBuilder
	private func contentBody(snapshot: CatalogSnapshot) -> some View {
		if selectedFilter == .all && snapshot.trimmedQuery.isEmpty {
			let pinned = filteredIcons(in: snapshot.favorites, snapshot: snapshot)
			if !pinned.isEmpty {
				VStack(alignment: .leading, spacing: 8) {
					ReconSectionHeader("Favorites", systemImage: "star.fill", tint: .valorantGold) {
						Text("\(pinned.count)")
							.font(.caption2.weight(.bold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
					
					ScrollView(.horizontal, showsIndicators: false) {
						LazyHStack(spacing: 10) {
							ForEach(pinned) { icon in
								compactFavoritePill(for: icon)
							}
						}
						.padding(.vertical, 2)
					}
				}
			}
			
			ForEach(AppIconCategory.allCases) { category in
				let pool = (AppIcon.byCategory[category] ?? []).filter { icon in
					if !isProud && (icon == .pride || icon == .prideDark) { return false }
					if icon.category == .secret && !secretCodeManager.isUnlocked(icon) { return false }
					return true
				}
				let items = filteredIcons(in: pool, snapshot: snapshot)
				if category == .secret && items.isEmpty && !unlockedOnly {
					secretPromptSection
				} else if !items.isEmpty {
					categorySection(category, icons: items)
				}
			}
		} else {
			if selectedFilter == .category(.ranks) && snapshot.trimmedQuery.isEmpty {
				rankProgressCard
			}
			if selectedFilter == .category(.secret) && snapshot.trimmedQuery.isEmpty {
				AppIconSecretCodeCard(secretCodeManager: secretCodeManager, accountManager: accountManager)
			}
			
			let icons = displayedFlatIcons(for: snapshot)
			if icons.isEmpty {
				emptyFilterState(snapshot: snapshot)
			} else {
				iconCollectionView(icons: icons)
			}
		}
	}
	
	private var secretPromptSection: some View {
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("Secret", systemImage: "key.fill", tint: .indigo)
			AppIconSecretCodeCard(secretCodeManager: secretCodeManager, accountManager: accountManager)
		}
	}
	
	private var rankProgressCard: some View {
		let unlocked = AppIcon.rankIcons.filter { secretCodeManager.isRankIconUnlocked($0) }.count
		let total = max(1, AppIcon.rankIcons.count)
		let fraction = Double(unlocked) / Double(total)
		return VStack(alignment: .leading, spacing: 8) {
			HStack {
				Label("Rank Progression", systemImage: "trophy.fill")
					.font(.subheadline.weight(.bold))
					.foregroundStyle(.primary)
				Spacer()
				Text("\(unlocked)/\(total)")
					.font(.caption.weight(.bold).monospacedDigit())
					.foregroundStyle(.tint)
			}
			
			ZStack(alignment: .leading) {
				Capsule()
					.fill(Color.secondary.opacity(Double(0.16)))
				HorizontalFillCapsuleShape(fraction: fraction)
					.fill(Color.accentColor)
			}
			.frame(height: 8)
			
			Text("Reach the peak rank on any connected account to unlock each icon. Unlocked icons persist even if an account expires.")
				.font(.caption)
				.foregroundStyle(.secondary)
		}
		.padding(14)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	private func emptyFilterState(snapshot: CatalogSnapshot) -> some View {
		VStack(spacing: 10) {
			Image(systemName: selectedFilter == .favorites ? "star.slash" : "magnifyingglass")
				.font(.title2)
				.foregroundStyle(.secondary)
			
			if selectedFilter == .favorites && snapshot.trimmedQuery.isEmpty && !unlockedOnly {
				Text("No favorites yet.")
					.font(.subheadline.weight(.semibold))
				Text("Long-press any icon to pin it here.")
					.font(.caption)
					.foregroundStyle(.secondary)
			} else {
				Text("No icons match your filter.")
					.font(.subheadline.weight(.semibold))
			}
			
			if isFiltering(snapshot) {
				Button {
					AppHaptics.selection()
					withAnimation(.easeInOut(duration: Double(0.18))) {
						searchQuery = ""
						unlockedOnly = false
						selectedFilter = .all
					}
				} label: {
					Text("Reset Filters")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.white)
						.padding(.horizontal, 14)
						.padding(.vertical, 8)
						.background(.tint, in: Capsule())
				}
				.buttonStyle(.reconCardPress)
				.padding(.top, 4)
			}
		}
		.frame(maxWidth: .infinity)
		.padding(.vertical, 28)
		.padding(.horizontal, 16)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	private func categorySection(_ category: AppIconCategory, icons: [AppIcon]) -> some View {
		let isExpanded = !collapsedCategories.contains(category)
		let badge: String = {
			if category == .ranks {
				let unlocked = icons.filter { secretCodeManager.isRankIconUnlocked($0) }.count
				return "\(unlocked)/\(icons.count)"
			}
			return "\(icons.count)"
		}()
		
		return VStack(alignment: .leading, spacing: 10) {
			Button {
				AppHaptics.selection()
				withAnimation(.spring(response: Double(0.28), dampingFraction: Double(0.84))) {
					if isExpanded {
						collapsedCategories.insert(category)
					} else {
						collapsedCategories.remove(category)
					}
				}
			} label: {
				ReconSectionHeader(category.localizedTitle, systemImage: category.systemImage) {
					HStack(spacing: 6) {
						Text(verbatim: badge)
							.font(.caption2.weight(.bold).monospacedDigit())
							.foregroundStyle(.secondary)
							.padding(.horizontal, 6)
							.padding(.vertical, 2)
							.background(Color.secondary.opacity(Double(0.14)), in: Capsule())
						
						Image(systemName: "chevron.down")
							.font(.caption2.weight(.bold))
							.foregroundStyle(.secondary)
							.rotationEffect(.degrees(Double(isExpanded ? 0 : -90)))
					}
				}
			}
			.buttonStyle(.plain)
			
			if isExpanded {
				iconCollectionView(icons: icons)
					.transition(.opacity)
				
				if category == .ranks {
					SettingsFooter("Reach the peak rank on any connected account to unlock each icon. Unlocked icons persist even if an account expires.")
				} else if category == .secret {
					AppIconSecretCodeCard(secretCodeManager: secretCodeManager, accountManager: accountManager)
				}
			}
		}
	}
	
	@ViewBuilder
	private func iconCollectionView(icons: [AppIcon]) -> some View {
		switch layoutMode {
		case .grid3:
			let cols = Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)
			LazyVGrid(columns: cols, spacing: 10) {
				ForEach(icons) { icon in
					gridTile(for: icon, isLarge: false)
				}
			}
		case .grid2:
			let cols = Array(repeating: GridItem(.flexible(), spacing: 12), count: 2)
			LazyVGrid(columns: cols, spacing: 12) {
				ForEach(icons) { icon in
					gridTile(for: icon, isLarge: true)
				}
			}
		case .list:
			LazyVStack(spacing: 8) {
				ForEach(icons) { icon in
					listRow(for: icon)
						.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
				}
			}
		}
	}
	
	private func compactFavoritePill(for icon: AppIcon) -> some View {
		let isSelected = manager.currentIcon == icon
		let allowed = isAllowed(icon)
		return Button {
			if allowed {
				Task { await selectIcon(icon) }
			} else {
				previewTarget = icon
			}
		} label: {
			VStack(spacing: 5) {
				AppIcon.Thumbnail(icon: icon, size: 54)
					.overlay {
						if isSelected {
							RoundedRectangle(cornerRadius: 54 * 0.2, style: .continuous)
								.strokeBorder(Color.accentColor, lineWidth: 2)
						}
					}
				icon.name
					.font(.system(size: 10, weight: isSelected ? .bold : .medium))
					.foregroundStyle(isSelected ? .primary : .secondary)
					.lineLimit(1)
					.frame(width: 64)
			}
		}
		.buttonStyle(.reconCardPress)
		.contextMenu { iconContextMenu(for: icon, allowed: allowed, isSelected: isSelected) }
	}
	
	private func gridTile(for icon: AppIcon, isLarge: Bool) -> some View {
		let rankLocked = isRankLocked(icon)
		let allowed = isAllowed(icon)
		let isSelected = manager.currentIcon == icon
		let isFav = favorites.isFavorite(icon)
		let thumbSize: CGFloat = isLarge ? 78 : 66
		
		return Button {
			if allowed {
				Task { await selectIcon(icon) }
			} else {
				AppHaptics.selection()
				previewTarget = icon
			}
		} label: {
			VStack(spacing: isLarge ? 8 : 6) {
				ZStack {
					AppIcon.Thumbnail(icon: icon, size: thumbSize)
						.opacity(allowed ? 1 : Double(0.55))
					
					if rankLocked {
						Image(systemName: "lock.fill")
							.font(.subheadline.weight(.bold))
							.foregroundStyle(.white)
							.frame(width: 28, height: 28)
							.background(Color.black.opacity(Double(0.55)), in: Circle())
					}
				}
				.overlay(alignment: .topTrailing) {
					if isSelected {
						Image(systemName: "checkmark.circle.fill")
							.font(.system(size: isLarge ? 18 : 16, weight: .bold))
							.foregroundStyle(.white, Color.accentColor)
							.offset(x: 5, y: -5)
					} else if isFav {
						Image(systemName: "star.fill")
							.font(.system(size: 10, weight: .bold))
							.foregroundStyle(Color.valorantGold)
							.frame(width: 18, height: 18)
							.background(Color.black.opacity(Double(0.55)), in: Circle())
							.offset(x: 4, y: -4)
					} else if !allowed && !rankLocked {
						ProExclusiveBadge()
							.scaleEffect(0.8)
							.offset(x: 4, y: -4)
					}
				}
				.overlay(alignment: .topLeading) {
					if icon.isNew && allowed && !isSelected {
						Text("NEW")
							.font(.system(size: 8, weight: .black))
							.foregroundStyle(.white)
							.padding(.horizontal, 5)
							.padding(.vertical, 2)
							.background(Color.accentColor, in: Capsule())
							.offset(x: -4, y: -4)
					}
				}
				
				VStack(spacing: 2) {
					icon.name
						.font(isLarge ? .subheadline.weight(.semibold) : .caption.weight(.semibold))
						.foregroundStyle(allowed ? .primary : .secondary)
						.lineLimit(1)
						.minimumScaleFactor(0.8)
					
					if isLarge {
						icon.description
							.font(.caption2)
							.foregroundStyle(.secondary)
							.lineLimit(2)
							.multilineTextAlignment(.center)
					} else if let tag = icon.releaseTag {
						Text(verbatim: tag)
							.font(.system(size: 9.5, weight: .semibold))
							.foregroundStyle(.secondary)
							.lineLimit(1)
					}
				}
			}
			.padding(.vertical, isLarge ? 14 : 11)
			.padding(.horizontal, 8)
			.frame(maxWidth: .infinity, maxHeight: .infinity)
			.reconSurface(
				radius: AppRadius.largeCard,
				colorScheme: colorScheme,
				accentTint: isSelected ? .accentColor : nil
			)
			.overlay {
				if isSelected {
					RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
						.strokeBorder(Color.accentColor, lineWidth: 1.75)
				}
			}
		}
		.buttonStyle(.reconCardPress)
		.contextMenu { iconContextMenu(for: icon, allowed: allowed, isSelected: isSelected) }
	}
	
	private func listRow(for icon: AppIcon) -> some View {
		let rankLocked = isRankLocked(icon)
		let allowed = isAllowed(icon)
		let isSelected = manager.currentIcon == icon
		let isFav = favorites.isFavorite(icon)
		
		return Button {
			if allowed {
				Task { await selectIcon(icon) }
			} else {
				AppHaptics.selection()
				previewTarget = icon
			}
		} label: {
			HStack(spacing: 14) {
				AppIcon.Thumbnail(icon: icon, size: 60)
				
				VStack(alignment: .leading, spacing: 4) {
					HStack(spacing: 6) {
						if rankLocked {
							Image(systemName: "lock.fill")
								.font(.caption.weight(.semibold))
								.foregroundStyle(.secondary)
						} else if !allowed {
							ProExclusiveBadge()
						}
						icon.name
							.font(.headline)
							.foregroundStyle(.primary)
						if isFav {
							Image(systemName: "star.fill")
								.font(.caption2)
								.foregroundStyle(Color.valorantGold)
						}
						if let tag = icon.releaseTag {
							Text(verbatim: tag)
								.font(.caption2.weight(.semibold))
								.foregroundStyle(.secondary)
								.padding(.horizontal, 5)
								.padding(.vertical, 1)
								.background(Color.secondary.opacity(Double(0.14)), in: Capsule())
						}
					}
					
					icon.description
						.font(.footnote)
						.foregroundStyle(.secondary)
						.fixedSize(horizontal: false, vertical: true)
				}
				
				Spacer(minLength: 8)
				
				Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
					.font(.title3)
					.foregroundStyle(isSelected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.tertiary))
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
			.contentShape(Rectangle())
		}
		.buttonStyle(.reconCardPress)
		.opacity(allowed ? 1 : Double(0.62))
		.contextMenu { iconContextMenu(for: icon, allowed: allowed, isSelected: isSelected) }
	}
	
	@ViewBuilder
	private func iconContextMenu(for icon: AppIcon, allowed: Bool, isSelected: Bool) -> some View {
		if allowed && !isSelected {
			Button {
				Task { await selectIcon(icon) }
			} label: {
				Label("Apply Icon", systemImage: "checkmark.circle")
			}
		}
		
		Button {
			previewTarget = icon
		} label: {
			Label("Home Screen Preview", systemImage: "iphone")
		}
		
		let isFav = favorites.isFavorite(icon)
		Button {
			favorites.toggle(icon)
		} label: {
			Label(isFav ? LocalizedStringKey("Unfavorite") : LocalizedStringKey("Favorite"), systemImage: isFav ? "star.slash" : "star")
		}
	}
	
	// MARK: - Actions
	
	private func selectIcon(_ icon: AppIcon) async {
		do {
			try await manager.select(icon)
			AppHaptics.selection()
		} catch {
			selectionError = error
		}
	}
	
	private func randomizeIcon(from unlockedPool: [AppIcon]) {
		let candidates = unlockedPool.filter { $0 != manager.currentIcon }
		guard let pick = candidates.randomElement() else { return }
		AppHaptics.impact(.light)
		Task {
			await selectIcon(pick)
		}
	}
}

private let isProud = !Locale.current.identifier.starts(with: "ru_")

extension AppIcon {
	struct Thumbnail: View {
		var icon: AppIcon
		var size: CGFloat = 80
		@Environment(\.colorScheme) private var colorScheme
		
		var body: some View {
			let squircle = RoundedRectangle(cornerRadius: 0.2 * size, style: .continuous)
			return Image.bundledAsset("app icons/\(icon.key ?? "AppIconReveal")")
				.resizable()
				.aspectRatio(contentMode: .fit)
				.mask { squircle }
				.overlay {
					squircle
						.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 1)
				}
				.shadow(color: .black.opacity(Double(0.1)), radius: 2, x: 0, y: 2)
				.frame(width: size, height: size)
		}
	}
}

@MainActor
final class AppIconManager: ObservableObject {
	@Published private(set) var currentIcon = getCurrent()
	
	init() {}
	
	private static func getCurrent() -> AppIcon {
		let key = UIApplication.shared.alternateIconName
		return AppIcon.all.first { $0.key == key } ?? {
			AppLogger.app.warning("unknown selected icon: \(key ?? "<nil>", privacy: .public)")
			return .default
		}()
	}
	
	func select(_ icon: AppIcon) async throws {
		try await UIApplication.shared.setAlternateIconName(icon.key)
		currentIcon = icon
	}
}

struct AppIcon: Identifiable, Equatable {
	static let rankIcons = [
		rankIron, rankBronze, rankSilver,
		rankGold, rankPlatinum, rankDiamond,
		rankAscendant, rankImmortal, rankRadiant,
	]
	static let secretIcons = [
		france, chrome, template, sunset, marbleBlackGold, marbleWhiteGold,
		christmasRed, christmasBlue, notebookSketch,
	]
	static let all = [
		`default`, revived, og,
		damascus, tacticalHeatmap, wrappedGold,
		blueprintDark, blueprintBlue,
		stealthCrimson, obsidianCrimson,
		rankIron, rankBronze, rankSilver,
		rankGold, rankPlatinum, rankDiamond,
		rankAscendant, rankImmortal, rankRadiant,
		france, chrome, template, sunset, marbleBlackGold, marbleWhiteGold,
		christmasRed, christmasBlue, notebookSketch,
		proBlue, prideDark, pride,
	]
	static let byCategory: [AppIconCategory: [AppIcon]] = Dictionary(grouping: all, by: \.category)
	
	// Core
	static let `default` = Self(
		key: nil, isFree: true,
		name: Text("Reveal", comment: "App Icon Name"),
		description: Text("Inspired by Sova's wall-reveal glow in crimson, rose, and gold.", comment: "App Icon Description: reveal"),
		category: .core,
		releaseTag: "v2.7",
		searchKeywords: ["reveal", "sova", "default", "crimson", "rose", "gold", "v2.7"]
	)
	static let revived = Self(
		key: "AppIconRevived", isFree: true,
		name: Text("Revived", comment: "App Icon Name"),
		description: Text("The refreshed Recon Bolt Revived emblem.", comment: "App Icon Description: revived"),
		category: .core,
		searchKeywords: ["revived", "default", "core"]
	)
	static let og = Self(
		key: "AppIconOG", isFree: true,
		name: Text("OG", comment: "App Icon Name"),
		description: Text("The original classic Recon Bolt icon.", comment: "App Icon Description: og"),
		category: .core,
		searchKeywords: ["og", "classic", "original", "legacy"]
	)
	
	// Editions
	static let damascus = Self(
		key: "AppIconDamascus", isFree: true,
		name: Text("Damascus", comment: "App Icon Name"),
		description: Text("Forged dark Damascus steel with a satin platinum Recon Bolt inlay.", comment: "App Icon Description: damascus"),
		category: .editions,
		releaseTag: "v2.7",
		isNew: true,
		searchKeywords: ["damascus", "steel", "dark", "platinum", "metal", "v2.7"]
	)
	static let tacticalHeatmap = Self(
		key: "AppIconTacticalHeatmap", isFree: true,
		name: Text("Heatmap", comment: "App Icon Name"),
		description: Text("Thermal emerald-to-crimson gradient over a tactical minimap grid.", comment: "App Icon Description: tactical heatmap"),
		category: .editions,
		releaseTag: "v2.6",
		searchKeywords: ["tactical", "heatmap", "thermal", "emerald", "crimson", "minimap", "v2.6"]
	)
	static let wrappedGold = Self(
		key: "AppIconWrappedGold", isFree: true,
		name: Text("Wrapped Gold", comment: "App Icon Name"),
		description: Text("Warm brushed obsidian and champagne gold honoring Act Wrapped.", comment: "App Icon Description: wrapped gold"),
		category: .editions,
		releaseTag: "v2.6",
		searchKeywords: ["wrapped", "gold", "champagne", "obsidian", "v2.6"]
	)
	static let blueprintDark = Self(
		key: "AppIconBlueprintDark", isFree: true,
		name: Text("Blueprint Dark", comment: "App Icon Name"),
		description: Text("Dark slate tactical blueprint with glowing grid lines and crimson dart.", comment: "App Icon Description: blueprint dark"),
		category: .editions,
		releaseTag: "v2.5",
		searchKeywords: ["blueprint", "dark", "slate", "grid", "v2.5"]
	)
	static let blueprintBlue = Self(
		key: "AppIconBlueprintBlue", isFree: true,
		name: Text("Blueprint Blue", comment: "App Icon Name"),
		description: Text("Architectural cyan-blue blueprint with fine grid markings and white dart.", comment: "App Icon Description: blueprint blue"),
		category: .editions,
		releaseTag: "v2.5",
		searchKeywords: ["blueprint", "blue", "cyan", "grid", "v2.5"]
	)
	static let stealthCrimson = Self(
		key: "AppIconStealthCrimson", isFree: true,
		name: Text("White Dart", comment: "App Icon Name"),
		description: Text("Glowing crimson rings with a sharp white Recon Bolt dart on dark slate.", comment: "App Icon Description: white dart"),
		category: .editions,
		releaseTag: "v2.4",
		searchKeywords: ["white", "dart", "stealth", "crimson", "red", "ring", "glow", "v2.4"]
	)
	static let obsidianCrimson = Self(
		key: "AppIconObsidianCrimson", isFree: true,
		name: Text("Red Dart", comment: "App Icon Name"),
		description: Text("Silver-white rings with a glowing crimson Recon Bolt dart on dark slate.", comment: "App Icon Description: red dart"),
		category: .editions,
		releaseTag: "v2.4",
		searchKeywords: ["red", "dart", "obsidian", "crimson", "silver", "white", "v2.4"]
	)
	
	// Secret
	static let france = Self(
		key: "AppIconFrance", isFree: true,
		name: Text("France", comment: "App Icon Name"),
		description: Text("Tricolor edition celebrating the French community.", comment: "App Icon Description: france"),
		category: .secret,
		searchKeywords: ["france", "french", "tricolor", "bleu", "blanc", "rouge", "secret"]
	)
	static let chrome = Self(
		key: "AppIconChrome", isFree: true,
		name: Text("Chrome", comment: "App Icon Name"),
		description: Text("Liquid metallic chrome finish with razor-sharp reflections.", comment: "App Icon Description: chrome"),
		category: .secret,
		searchKeywords: ["chrome", "metal", "silver", "liquid", "secret"]
	)
	static let template = Self(
		key: "AppIconTemplate", isFree: true,
		name: Text("Template", comment: "App Icon Name"),
		description: Text("Minimalist template edition of the Recon Bolt icon.", comment: "App Icon Description: template"),
		category: .secret,
		searchKeywords: ["template", "minimal", "secret"]
	)
	static let sunset = Self(
		key: "AppIconSunset", isFree: true,
		name: Text("Sunset", comment: "App Icon Name"),
		description: Text("Sunset palm gradient with a glowing white Recon Bolt emblem.", comment: "App Icon Description: sunset"),
		category: .secret,
		searchKeywords: ["sunset", "palm", "orange", "purple", "secret"]
	)
	static let marbleBlackGold = Self(
		key: "AppIconMarbleBlackGold", isFree: true,
		name: Text("Black Gold Marble", comment: "App Icon Name"),
		description: Text("Obsidian Calacatta marble with gold veins and a brushed gold emblem.", comment: "App Icon Description: black gold marble"),
		category: .secret,
		searchKeywords: ["marble", "black", "gold", "obsidian", "calacatta", "secret"]
	)
	static let marbleWhiteGold = Self(
		key: "AppIconMarbleWhiteGold", isFree: true,
		name: Text("White Gold Marble", comment: "App Icon Name"),
		description: Text("White Calacatta marble with gold veins and an antique gold emblem.", comment: "App Icon Description: white gold marble"),
		category: .secret,
		searchKeywords: ["marble", "white", "gold", "calacatta", "secret"]
	)
	static let christmasRed = Self(
		key: "AppIconChristmasRed", isFree: true,
		name: Text("Holiday Crimson", comment: "App Icon Name"),
		description: Text("Festive wreath on deep crimson with a candy-cane Recon Bolt arrow.", comment: "App Icon Description: holiday crimson"),
		category: .secret,
		releaseTag: "Holiday",
		isNew: true,
		searchKeywords: ["holiday", "christmas", "noel", "navidad", "red", "crimson", "wreath", "candy", "secret"]
	)
	static let christmasBlue = Self(
		key: "AppIconChristmasBlue", isFree: true,
		name: Text("Holiday Navy", comment: "App Icon Name"),
		description: Text("Festive wreath on midnight navy with a candy-cane Recon Bolt arrow.", comment: "App Icon Description: holiday navy"),
		category: .secret,
		releaseTag: "Holiday",
		isNew: true,
		searchKeywords: ["holiday", "christmas", "noel", "navidad", "blue", "navy", "wreath", "candy", "secret"]
	)
	static let notebookSketch = Self(
		key: "AppIconNotebookSketch", isFree: true,
		name: Text("Notebook Sketch", comment: "App Icon Name"),
		description: Text("Hand-drawn blue ballpoint ink sketch of Recon Bolt on graph paper.", comment: "App Icon Description: notebook sketch"),
		category: .secret,
		isNew: true,
		searchKeywords: ["notebook", "sketch", "cahier", "croquis", "cuaderno", "boceto", "pen", "stylo", "ink", "paper", "grid", "graph", "blue", "secret", "reconbold"]
	)
	
	// Ranks
	static let rankIron = Self(
		key: "AppIconRankIron", isFree: true,
		name: Text("Iron", comment: "App Icon Name"),
		description: Text("Unlock by reaching Iron peak rank.", comment: "App Icon Description: rank iron"),
		requiredRankTier: 3,
		category: .ranks,
		searchKeywords: ["iron", "fer", "hierro", "rank", "rang"]
	)
	static let rankBronze = Self(
		key: "AppIconRankBronze", isFree: true,
		name: Text("Bronze", comment: "App Icon Name"),
		description: Text("Unlock by reaching Bronze peak rank.", comment: "App Icon Description: rank bronze"),
		requiredRankTier: 6,
		category: .ranks,
		searchKeywords: ["bronze", "bronce", "rank", "rang"]
	)
	static let rankSilver = Self(
		key: "AppIconRankSilver", isFree: true,
		name: Text("Silver", comment: "App Icon Name"),
		description: Text("Unlock by reaching Silver peak rank.", comment: "App Icon Description: rank silver"),
		requiredRankTier: 9,
		category: .ranks,
		searchKeywords: ["silver", "argent", "plata", "rank", "rang"]
	)
	static let rankGold = Self(
		key: "AppIconRankGold", isFree: true,
		name: Text("Gold", comment: "App Icon Name"),
		description: Text("Unlock by reaching Gold peak rank.", comment: "App Icon Description: rank gold"),
		requiredRankTier: 12,
		category: .ranks,
		searchKeywords: ["gold", "or", "oro", "rank", "rang"]
	)
	static let rankPlatinum = Self(
		key: "AppIconRankPlatinum", isFree: true,
		name: Text("Platinum", comment: "App Icon Name"),
		description: Text("Unlock by reaching Platinum peak rank.", comment: "App Icon Description: rank platinum"),
		requiredRankTier: 15,
		category: .ranks,
		searchKeywords: ["platinum", "platine", "platino", "rank", "rang"]
	)
	static let rankDiamond = Self(
		key: "AppIconRankDiamond", isFree: true,
		name: Text("Diamond", comment: "App Icon Name"),
		description: Text("Unlock by reaching Diamond peak rank.", comment: "App Icon Description: rank diamond"),
		requiredRankTier: 18,
		category: .ranks,
		searchKeywords: ["diamond", "diamant", "diamante", "rank", "rang"]
	)
	static let rankAscendant = Self(
		key: "AppIconRankAscendant", isFree: true,
		name: Text("Ascendant", comment: "App Icon Name"),
		description: Text("Unlock by reaching Ascendant peak rank.", comment: "App Icon Description: rank ascendant"),
		requiredRankTier: 21,
		category: .ranks,
		searchKeywords: ["ascendant", "ascension", "ascendente", "rank", "rang"]
	)
	static let rankImmortal = Self(
		key: "AppIconRankImmortal", isFree: true,
		name: Text("Immortal", comment: "App Icon Name"),
		description: Text("Unlock by reaching Immortal peak rank.", comment: "App Icon Description: rank immortal"),
		requiredRankTier: 24,
		category: .ranks,
		searchKeywords: ["immortal", "immortel", "inmortal", "rank", "rang"]
	)
	static let rankRadiant = Self(
		key: "AppIconRankRadiant", isFree: true,
		name: Text("Radiant", comment: "App Icon Name"),
		description: Text("Unlock by reaching Radiant peak rank.", comment: "App Icon Description: rank radiant"),
		requiredRankTier: 27,
		category: .ranks,
		searchKeywords: ["radiant", "radiante", "rank", "rang"]
	)
	
	// Legacy Pro / Special
	static let proBlue = Self(
		key: "AppIconProBlue", isFree: false,
		name: Text("Pro Blue", comment: "App Icon Name"),
		description: Text("Legacy Pro blue Recon Bolt edition.", comment: "App Icon Description: pro blue"),
		category: .legacy,
		searchKeywords: ["pro", "blue", "legacy"]
	)
	static let prideDark = Self(
		key: "AppIconPrideDark", isFree: false,
		name: Text("Pride Dark", comment: "App Icon Name"),
		description: Text("Dark pride edition of the classic Recon Bolt icon.", comment: "App Icon Description: pride dark"),
		category: .legacy,
		searchKeywords: ["pride", "rainbow", "dark", "special", "legacy"]
	)
	static let pride = Self(
		key: "AppIconPride", isFree: Calendar.current.date(.now, matchesComponents: .init(month: 6)),
		name: Text("Pride", comment: "App Icon Name"),
		description: Text("Pride edition of the classic Recon Bolt icon.", comment: "App Icon Description: pride"),
		category: .legacy,
		searchKeywords: ["pride", "rainbow", "special", "legacy"]
	)
	
	var key: String?
	var isFree: Bool
	var name: Text
	var description: Text
	var requiredRankTier: Int? = nil
	var category: AppIconCategory = .core
	var releaseTag: String? = nil
	var isNew: Bool = false
	var searchKeywords: [String] = []
	let searchableText: String
	
	init(
		key: String?,
		isFree: Bool,
		name: Text,
		description: Text,
		requiredRankTier: Int? = nil,
		category: AppIconCategory = .core,
		releaseTag: String? = nil,
		isNew: Bool = false,
		searchKeywords: [String] = []
	) {
		self.key = key
		self.isFree = isFree
		self.name = name
		self.description = description
		self.requiredRankTier = requiredRankTier
		self.category = category
		self.releaseTag = releaseTag
		self.isNew = isNew
		self.searchKeywords = searchKeywords
		var parts: [String] = [category.rawValue]
		if let key { parts.append(key) }
		if let releaseTag { parts.append(releaseTag) }
		parts.append(contentsOf: searchKeywords)
		self.searchableText = parts.joined(separator: " ").lowercased()
	}
	
	var id: String {
		key ?? ""
	}
	
	func matches(lowercasedQuery: String) -> Bool {
		searchableText.contains(lowercasedQuery)
	}
	
	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.key == rhs.key
	}
}

#if DEBUG
struct AppIconPicker_Previews: PreviewProvider {
	static var previews: some View {
		AppIconPicker(manager: AppIconManager())
			.withToolbar()
	}
}
#endif
