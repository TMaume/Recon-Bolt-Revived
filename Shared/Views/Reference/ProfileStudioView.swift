import SwiftUI
import ValorantAPI

// MARK: - Profile Studio Gallery Home

struct ProfileStudioView: View {
	let userID: User.ID
	
	@LocalData var user: User?
	@LocalData var identity: Player.Identity?
	@LocalData var summary: CareerSummary?
	
	@StateObject private var store = ProfileStudioStore()
	@StateObject private var crosshairStore = SavedCrosshairStore()
	@EnvironmentObject private var favoritesManager: FavoritesManager
	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var activeDesignID: UUID?
	@State private var renamingDesign: ProfileStudioDesign?
	@State private var renameDraft = ""
	@AppStorage("AppSettings.customAccentColor") private var customAccentColorComponents = ""
	
	private let columns = [
		GridItem(.flexible(), spacing: 12),
		GridItem(.flexible(), spacing: 12),
	]
	
	init(userID: User.ID) {
		self.userID = userID
		self._user = .init(id: userID)
		self._identity = .init(id: userID)
		self._summary = .init(id: userID)
	}
	
	var body: some View {
		Group {
			if store.designs.isEmpty {
				emptyGalleryView
			} else {
				populatedGalleryView
			}
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.background {
			TransparentNavigationLink(isActive: Binding(
				get: { activeDesignID != nil },
				set: { if !$0 { activeDesignID = nil } }
			)) {
				if let id = activeDesignID,
				   let index = store.designs.firstIndex(where: { $0.id == id }) {
					ProfileStudioEditorView(
						userID: userID,
						design: $store.designs[index],
						onCommit: { store.update($0) },
						onDisappearFlush: { store.flushPendingSave() },
						crosshairStore: crosshairStore
					)
				}
			} label: {
				EmptyView()
			}
			.hidden()
		}
		.navigationTitle("Profile Studio")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .topBarTrailing) {
				HStack(spacing: 10) {
					Text("\(store.designs.count)/\(ProfileStudioStore.maxDesigns)")
						.font(.caption.weight(.bold).monospacedDigit())
						.foregroundStyle(.secondary)
					
					newCardMenu {
						Image(systemName: "plus")
							.font(.subheadline.weight(.bold))
					}
					.disabled(!store.canAddMore)
				}
			}
		}
		.withLocalData($user, id: userID, shouldAutoUpdate: true)
		.withLocalData($identity, id: userID, shouldAutoUpdate: true)
		.withLocalData($summary, id: userID, shouldAutoUpdate: true)
		.alert("Rename Card", isPresented: Binding(
			get: { renamingDesign != nil },
			set: { if !$0 { renamingDesign = nil } }
		)) {
			TextField("Card Name", text: $renameDraft)
			Button("Cancel", role: .cancel) {}
			Button("Save") {
				if let target = renamingDesign {
					store.rename(target.id, to: renameDraft)
				}
			}
		}
	}
	
	// MARK: - Empty State
	
	private var emptyGalleryView: some View {
		ScrollView {
			VStack(spacing: 24) {
				VStack(spacing: 14) {
					ZStack {
						RoundedRectangle(cornerRadius: 22, style: .continuous)
							.fill(Color.accentColor.opacity(Double(0.12)))
							.frame(width: 78, height: 78)
						Image(systemName: "rectangle.stack.badge.plus")
							.font(.system(size: 32, weight: .semibold))
							.foregroundStyle(.tint)
					}
					
					Text("No Custom Cards Yet")
						.font(.title3.weight(.bold))
						.foregroundStyle(.primary)
					
					Text("Create up to 16 unique presentation cards with your favorite skins, full agent artwork, custom badges, crosshair, and stats.")
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.multilineTextAlignment(.center)
						.padding(.horizontal, 12)
					
					Button {
						if let created = store.create(from: .blank) {
							activeDesignID = created.id
						}
					} label: {
						Label("Create First Card", systemImage: "plus")
							.font(.headline)
							.foregroundStyle(.white)
							.frame(maxWidth: .infinity)
							.padding(.vertical, 14)
							.background(TintShapeStyle.tint, in: Capsule())
					}
					.padding(.top, 4)
				}
				.padding(24)
				.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
				
				VStack(alignment: .leading, spacing: 10) {
					ReconSectionHeader("Quick Starters", systemImage: "sparkles")
					
					LazyVGrid(columns: columns, spacing: 10) {
						ForEach(ProfileStudioQuickStarter.allCases) { starter in
							Button {
								if let created = store.create(from: starter) {
									activeDesignID = created.id
								}
							} label: {
								VStack(alignment: .leading, spacing: 6) {
									Image(systemName: starter.icon)
										.font(.title3.weight(.semibold))
										.foregroundStyle(.tint)
									Text(starter.rawValue)
										.font(.subheadline.weight(.bold))
										.foregroundStyle(.primary)
										.lineLimit(1)
									Text(starter.subtitle)
										.font(.caption)
										.foregroundStyle(.secondary)
										.lineLimit(2)
										.multilineTextAlignment(.leading)
								}
								.padding(14)
								.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
								.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
							}
							.buttonStyle(.reconCardPress)
						}
					}
				}
			}
			.padding(16)
		}
	}
	
	// MARK: - Populated Gallery
	
	private var populatedGalleryView: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 16) {
				HStack {
					ReconSectionHeader("Saved Cards", systemImage: "rectangle.stack.fill")
					Spacer()
					newCardMenu {
						Label("New Card", systemImage: "plus")
							.font(.caption.weight(.bold))
							.padding(.horizontal, 12)
							.padding(.vertical, 6)
							.background(Color.accentColor.opacity(Double(0.14)), in: Capsule())
							.foregroundStyle(.tint)
					}
					.disabled(!store.canAddMore)
				}
				
				LazyVGrid(columns: columns, spacing: 12) {
					ForEach(store.designs) { item in
						galleryCardTile(for: item)
					}
					
					if store.canAddMore {
						newCardMenu {
							VStack(spacing: 8) {
								Image(systemName: "plus.circle.fill")
									.font(.title2)
									.foregroundStyle(.tint)
								Text("Create New")
									.font(.subheadline.weight(.bold))
									.foregroundStyle(.primary)
								Text("\(store.designs.count) / \(ProfileStudioStore.maxDesigns)")
									.font(.caption.monospacedDigit())
									.foregroundStyle(.secondary)
							}
							.frame(maxWidth: .infinity)
							.frame(minHeight: 164)
							.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
						}
					}
				}
			}
			.padding(16)
		}
	}
	
	private func galleryCardTile(for item: ProfileStudioDesign) -> some View {
		let accent = thumbnailAccent(for: item)
		return VStack(alignment: .leading, spacing: 8) {
			if let index = store.designs.firstIndex(where: { $0.id == item.id }) {
				NavigationLink {
					ProfileStudioEditorView(
						userID: userID,
						design: $store.designs[index],
						onCommit: { store.update($0) },
						onDisappearFlush: { store.flushPendingSave() },
						crosshairStore: crosshairStore
					)
				} label: {
					StudioMiniCardThumbnail(design: item, accent: accent)
				}
				.buttonStyle(.reconCardPress)
			}
			
			HStack(spacing: 4) {
				VStack(alignment: .leading, spacing: 2) {
					Text(item.name)
						.font(.subheadline.weight(.bold))
						.foregroundStyle(.primary)
						.lineLimit(1)
					Text("\(item.layoutMode.rawValue) • \(item.cardTheme.rawValue)")
						.font(.caption2)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
				
				Spacer(minLength: 0)
				
				Menu {
					Button {
						activeDesignID = item.id
					} label: {
						Label("Edit", systemImage: "slider.horizontal.3")
					}
					
					Button {
						renameDraft = item.name
						renamingDesign = item
					} label: {
						Label("Rename", systemImage: "pencil")
					}
					
					Button {
						store.duplicate(item)
					} label: {
						Label("Duplicate", systemImage: "doc.on.doc")
					}
					.disabled(!store.canAddMore)
					
					Button(role: .destructive) {
						store.delete(item.id)
					} label: {
						Label("Delete", systemImage: "trash")
					}
				} label: {
					Image(systemName: "ellipsis.circle")
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.padding(4)
				}
			}
		}
		.padding(10)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
	}
	
	private func newCardMenu<LabelContent: View>(@ViewBuilder label: () -> LabelContent) -> some View {
		Menu {
			ForEach(ProfileStudioQuickStarter.allCases) { starter in
				Button {
					if let created = store.create(from: starter) {
						activeDesignID = created.id
					}
				} label: {
					Label(starter.rawValue, systemImage: starter.icon)
				}
			}
		} label: {
			label()
		}
	}
	
	private func thumbnailAccent(for item: ProfileStudioDesign) -> Color {
		switch item.glowMode {
		case .app: return AppSettings.color(fromComponents: customAccentColorComponents)
		case .custom: return Color(rgbaHex: item.customColorHex) ?? AppSettings.defaultAccentColor
		case .rank: return Color(red: 0.78, green: 0.54, blue: 0.96)
		case .agent: return Color(red: 0.28, green: 0.76, blue: 0.84)
		case .none: return .gray
		}
	}
}

private struct StudioMiniCardThumbnail: View {
	let design: ProfileStudioDesign
	let accent: Color
	
	@ObservedObject private var cache = ProfileStudioThumbnailCache.shared
	@State private var thumbnail: UIImage?
	
	var body: some View {
		ZStack {
			RoundedRectangle(cornerRadius: 12, style: .continuous)
				.fill(Color(red: 0.07, green: 0.08, blue: 0.11))
			
			if let thumbnail {
				Color.clear
					.frame(height: 112)
					.overlay {
						Image(uiImage: thumbnail)
							.resizable()
							.scaledToFill()
					}
					.clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
					.overlay {
						RoundedRectangle(cornerRadius: 12, style: .continuous)
							.strokeBorder(Color.white.opacity(Double(0.10)), lineWidth: 1)
					}
			} else {
				vectorFallback
			}
		}
		.frame(height: 112)
		.task(id: "\(design.id.uuidString)-\(cache.revision[design.id, default: 0])") {
			if let mem = cache.cachedMemoryImage(for: design.id) {
				thumbnail = mem
			} else {
				thumbnail = await cache.loadThumbnail(for: design.id)
			}
		}
	}
	
	private var vectorFallback: some View {
		ZStack {
			if design.glowMode != .none {
				RadialGradient(
					colors: [accent.opacity(Double(0.35)), .clear],
					center: .topTrailing,
					startRadius: 4,
					endRadius: 90
				)
				.clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
			}
			
			VStack(alignment: .leading, spacing: 6) {
				HStack(spacing: 6) {
					RoundedRectangle(cornerRadius: 4, style: .continuous)
						.fill(accent.opacity(Double(0.32)))
						.frame(width: design.layoutMode == .banner ? 46 : 22, height: 18)
					VStack(alignment: .leading, spacing: 3) {
						Capsule().fill(Color.white.opacity(Double(0.65))).frame(width: 44, height: 4)
						Capsule().fill(Color.white.opacity(Double(0.28))).frame(width: 28, height: 3)
					}
					Spacer()
				}
				
				HStack(spacing: 5) {
					RoundedRectangle(cornerRadius: 5, style: .continuous)
						.fill(Color.white.opacity(Double(0.08)))
						.frame(height: 24)
					RoundedRectangle(cornerRadius: 5, style: .continuous)
						.fill(Color.white.opacity(Double(0.08)))
						.frame(height: 24)
				}
				
				HStack(spacing: 4) {
					ForEach(0..<min(3, max(1, design.badges.count)), id: \.self) { _ in
						Capsule()
							.fill(accent.opacity(Double(0.35)))
							.frame(width: 22, height: 6)
					}
					Spacer()
					Text(design.ratio == .story ? "9:16" : "FEED")
						.font(.system(size: 7, weight: .bold, design: .monospaced))
						.foregroundStyle(.white.opacity(Double(0.45)))
				}
			}
			.padding(10)
			
			if design.borderStyle == .neonGlow || design.borderStyle == .doubleTactical {
				RoundedRectangle(cornerRadius: 12, style: .continuous)
					.strokeBorder(accent.opacity(Double(0.65)), lineWidth: 1.2)
			} else {
				RoundedRectangle(cornerRadius: 12, style: .continuous)
					.strokeBorder(Color.white.opacity(Double(0.10)), lineWidth: 1)
			}
		}
	}
}

// MARK: - Studio Editor View

private struct ProfileStudioEditorView: View {
	let userID: User.ID
	@Binding var design: ProfileStudioDesign
	var onCommit: (ProfileStudioDesign) -> Void
	var onDisappearFlush: () -> Void
	@ObservedObject var crosshairStore: SavedCrosshairStore
	
	@LocalData var user: User?
	@LocalData var identity: Player.Identity?
	@LocalData var summary: CareerSummary?
	
	@EnvironmentObject private var favoritesManager: FavoritesManager
	@Environment(\.imageManager) private var imageManager
	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var activeDockTab: DockCategory = .canvas
	@State private var rankedPerformance: ProfileRankedPerformance?
	@State private var wallet: StoreWallet?
	@State private var inventory: Inventory?
	@State private var preloadedImages: [AssetImage: UIImage] = [:]
	@State private var renderedImage: UIImage?
	@State private var isPreparing = true
	@State private var didCopyImage = false
	@State private var newBadgeText = ""
	@State private var newBadgeIcon = "star.fill"
	@State private var newBadgeColorHex = "F0054FFF"
	@State private var editingBadgeID: UUID?
	@State private var isSlidingBackdrop = false
	@State private var isShowingFullPreview = false
	@State private var thumbnailSaveTask: Task<Void, Never>?
	@AppStorage("AppSettings.customAccentColor") private var customAccentColorComponents = ""
	
	enum DockCategory: String, CaseIterable, Identifiable {
		case canvas = "Canvas"
		case identity = "Identity"
		case cosmetics = "Cosmetics"
		case ranks = "Ranks"
		case economy = "Economy"
		case badges = "Badges"
		case theme = "Theme"
		case order = "Order"
		
		var id: String { rawValue }
		
		var icon: String {
			switch self {
			case .canvas: return "aspectratio.fill"
			case .identity: return "person.text.rectangle.fill"
			case .cosmetics: return "sparkles"
			case .ranks: return "chart.bar.fill"
			case .economy: return "creditcard.fill"
			case .badges: return "tag.fill"
			case .theme: return "paintbrush.fill"
			case .order: return "arrow.up.arrow.down"
			}
		}
	}
	
	init(
		userID: User.ID,
		design: Binding<ProfileStudioDesign>,
		onCommit: @escaping (ProfileStudioDesign) -> Void,
		onDisappearFlush: @escaping () -> Void,
		crosshairStore: SavedCrosshairStore
	) {
		self.userID = userID
		self._design = design
		self.onCommit = onCommit
		self.onDisappearFlush = onDisappearFlush
		self.crosshairStore = crosshairStore
		self._user = .init(id: userID)
		self._identity = .init(id: userID)
		self._summary = .init(id: userID)
	}
	
	// MARK: - Resolved Assets
	
	private var availablePlayerCards: [PlayerCardInfo] {
		assets?.playerCards.values.sorted { $0.displayName < $1.displayName } ?? []
	}
	
	private var selectedPlayerCard: PlayerCardInfo? {
		if !design.customCardRawID.isEmpty,
		   let custom = availablePlayerCards.first(where: { $0.id.description == design.customCardRawID }) {
			return custom
		}
		return (identity?.cardID).flatMap { assets?.playerCards[$0] }
	}
	
	private var titleText: String? {
		(identity?.titleID).flatMap { assets?.playerTitles[$0]?.titleText }
	}
	
	private var availableAgents: [AgentInfo] {
		assets?.agents.values.filter(\.isPlayableCharacter).sorted { $0.displayName < $1.displayName } ?? []
	}
	
	private var selectedAgent: AgentInfo? {
		if !design.favoriteAgentRawID.isEmpty,
		   let agent = availableAgents.first(where: { $0.id.description == design.favoriteAgentRawID }) {
			return agent
		}
		return availableAgents.first
	}
	
	private var availableWeapons: [WeaponInfo] {
		let all = assets.map { Array($0.weapons.values) } ?? []
		let ordered = Weapon.ID.orderInCollection.compactMap { assets?.weapons[$0] }
		return ordered.isEmpty ? all.sorted { $0.displayName < $1.displayName } : ordered
	}
	
	private func resolveWeapon(rawID: String, fallback: Weapon.ID) -> WeaponInfo? {
		if !rawID.isEmpty, let w = availableWeapons.first(where: { $0.id.description == rawID }) {
			return w
		}
		return assets?.weapons[fallback] ?? availableWeapons.first
	}
	
	private func skins(for weapon: WeaponInfo?) -> [WeaponSkin] {
		(weapon?.skins ?? [])
			.filter { !$0.displayName.lowercased().contains("random") }
			.sorted { $0.displayName < $1.displayName }
	}
	
	private func resolveSkin(rawID: String, weapon: WeaponInfo?) -> WeaponSkin? {
		let list = skins(for: weapon)
		if !rawID.isEmpty, let matched = list.first(where: { $0.id.description == rawID }) {
			return matched
		}
		if let defaultID = weapon?.defaultSkinID, let base = list.first(where: { $0.id == defaultID }) {
			return base
		}
		return list.first
	}
	
	private var selectedWeapon: WeaponInfo? { resolveWeapon(rawID: design.favoriteWeaponRawID, fallback: .vandal) }
	private var primarySkins: [WeaponSkin] { skins(for: selectedWeapon) }
	private var selectedSkin: WeaponSkin? { resolveSkin(rawID: design.favoriteSkinRawID, weapon: selectedWeapon) }
	
	private var secondaryWeapon: WeaponInfo? { resolveWeapon(rawID: design.secondaryWeaponRawID, fallback: .melee) }
	private var secondarySkins: [WeaponSkin] { skins(for: secondaryWeapon) }
	private var selectedSecondarySkin: WeaponSkin? { resolveSkin(rawID: design.secondarySkinRawID, weapon: secondaryWeapon) }
	
	private var availableBuddies: [BuddyInfo] {
		assets?.buddies.values.sorted { $0.displayName < $1.displayName } ?? []
	}
	
	private var selectedBuddy: BuddyInfo? {
		guard !design.favoriteBuddyRawID.isEmpty else { return nil }
		return availableBuddies.first(where: { $0.id.description == design.favoriteBuddyRawID })
	}
	
	private var availableMaps: [MapInfo] {
		assets?.maps.values.sorted { $0.displayName < $1.displayName } ?? []
	}
	
	private var selectedMap: MapInfo? {
		guard !design.favoriteMapRawID.isEmpty else { return nil }
		return availableMaps.first(where: { "\($0.id)" == design.favoriteMapRawID })
	}
	
	private var selectedCrosshair: CrosshairProfile? {
		guard !design.savedCrosshairID.isEmpty else { return nil }
		return crosshairStore.savedCrosshairs.first(where: { $0.id.uuidString == design.savedCrosshairID })
	}
	
	private var availableRanks: [CompetitiveTier] {
		(seasons?.currentTiers()?.tiers.values.filter { $0.number >= 3 } ?? [])
			.sorted { $0.number < $1.number }
	}
	
	private var selectedTargetTier: CompetitiveTier? {
		if design.targetRankNumber > 0, let tier = availableRanks.first(where: { $0.number == design.targetRankNumber }) {
			return tier
		}
		let currentAct = seasons?.currentAct()
		let currentNum = summary?.competitiveInfo?.inSeason(currentAct?.id)?.competitiveTier ?? 0
		if currentNum >= 3, let next = availableRanks.first(where: { $0.number > currentNum }) {
			return next
		}
		return availableRanks.last
	}
	
	private var profileData: ProfileCardData {
		ProfileCardData.build(
			user: user,
			titleText: titleText,
			accountLevel: identity?.accountLevel ?? 0,
			summary: summary,
			seasons: seasons,
			assets: assets,
			showRiotID: design.showRiotID,
			favoriteAgent: selectedAgent,
			favoriteSkin: selectedSkin,
			secondarySkin: selectedSecondarySkin,
			targetTier: selectedTargetTier,
			rankedPerformance: rankedPerformance
		)
	}
	
	private var collectionSummary: CollectionCardSummary? {
		guard let inv = inventory ?? favoritesManager.inventory(for: userID) else { return nil }
		return CollectionCardSummary.build(inventory: inv, assets: assets)
	}
	
	private var agentSignatureColor: Color {
		if let color = selectedAgent?.backgroundGradientColors?.first?.wrappedValue {
			return color
		}
		return AppSettings.defaultAccentColor
	}
	
	private var resolvedGlowColor: Color {
		switch design.glowMode {
		case .app: return AppSettings.color(fromComponents: customAccentColorComponents)
		case .rank: return profileData.currentRankColor
		case .agent: return agentSignatureColor
		case .custom: return Color(rgbaHex: design.customColorHex) ?? AppSettings.defaultAccentColor
		case .none: return .clear
		}
	}
	
	private struct RenderKey: Equatable {
		let design: ProfileStudioDesign
		let customAccentColorComponents: String
		let rankedMatchesCount: Int
		let hasWallet: Bool
		let collectionTotalSkins: Int
		let userName: String?
		let cardID: PlayerCard.ID?
		let titleID: PlayerTitle.ID?
		let accountLevel: Int
		let isSlidingBackdrop: Bool
	}
	
	private var renderTrigger: RenderKey {
		RenderKey(
			design: design,
			customAccentColorComponents: customAccentColorComponents,
			rankedMatchesCount: rankedPerformance?.matchesCount ?? 0,
			hasWallet: wallet != nil,
			collectionTotalSkins: collectionSummary?.totalSkins ?? 0,
			userName: user?.gameName,
			cardID: identity?.cardID,
			titleID: identity?.titleID,
			accountLevel: identity?.accountLevel ?? 0,
			isSlidingBackdrop: isSlidingBackdrop
		)
	}
	
	// MARK: - Body
	
	var body: some View {
		VStack(spacing: 0) {
			// Fixed-height pinned live preview tray
			ScrollView(.vertical, showsIndicators: false) {
				canvasView(clipCorners: true)
					.frame(maxWidth: 370)
					.shadow(
						color: .black.opacity(Double(colorScheme == .dark ? 0.45 : 0.16)),
						radius: colorScheme == .dark ? 14 : 8,
						y: colorScheme == .dark ? 6 : 4
					)
					.padding(.horizontal, 16)
					.padding(.vertical, 10)
			}
			.frame(height: 268)
			.frame(maxWidth: .infinity)
			.background(Color.groupedBackground)
			
			Divider()
			
			// Horizontal Icon Dock
			ScrollView(.horizontal, showsIndicators: false) {
				HStack(spacing: 8) {
					ForEach(DockCategory.allCases) { tab in
						let isSelected = activeDockTab == tab
						Button {
							activeDockTab = tab
						} label: {
							HStack(spacing: 6) {
								Image(systemName: tab.icon)
									.font(.caption.weight(.bold))
								Text(tab.rawValue)
									.font(.caption.weight(.semibold))
							}
							.padding(.horizontal, 12)
							.padding(.vertical, 8)
							.background(
								isSelected ? Color.accentColor : Color.secondaryGroupedBackground,
								in: Capsule()
							)
							.foregroundStyle(isSelected ? .white : .primary)
						}
						.buttonStyle(.plain)
					}
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 10)
			}
			.background(Color.groupedBackground)
			
			Divider()
			
			// Inspector Panel
			ScrollView {
				VStack(spacing: 14) {
					inspectorContent
					
					ShareCardActionButtons(
						renderedImage: renderedImage,
						isPreparing: isPreparing,
						shareTitle: "Share Studio Card",
						previewTitle: design.name,
						didCopyImage: $didCopyImage
					)
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
		}
		.navigationTitle(design.name)
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .topBarTrailing) {
				Button {
					isShowingFullPreview = true
				} label: {
					Image(systemName: "arrow.up.left.and.arrow.down.right")
				}
				.accessibilityLabel("Expand Preview")
			}
		}
		.withLocalData($user, id: userID, shouldAutoUpdate: true)
		.withLocalData($identity, id: userID, shouldAutoUpdate: true)
		.withLocalData($summary, id: userID, shouldAutoUpdate: true)
		.onChange(of: design) { newValue in
			onCommit(newValue)
		}
		.onDisappear {
			thumbnailSaveTask?.cancel()
			if let renderedImage {
				ProfileStudioThumbnailCache.shared.saveThumbnail(from: renderedImage, for: design.id)
			}
			onDisappearFlush()
		}
		.sheet(isPresented: $isShowingFullPreview) {
			NavigationStack {
				ScrollView {
					canvasView(clipCorners: true)
						.frame(maxWidth: 370)
						.padding(16)
						.frame(maxWidth: .infinity)
				}
				.background(Color.groupedBackground.ignoresSafeArea())
				.navigationTitle(design.name)
				.navigationBarTitleDisplayMode(.inline)
				.toolbar {
					ToolbarItem(placement: .cancellationAction) {
						Button("Done") { isShowingFullPreview = false }
					}
				}
			}
		}
		.task(id: userID) {
			await loadCachedMatchPerformance()
		}
		.valorantLoadTask(id: userID) { client in
			async let fetchedWallet = try? client.getStoreWallet()
			async let fetchedInventory = try? client.getInventory()
			let (w, inv) = await (fetchedWallet, fetchedInventory)
			if let w { wallet = w }
			if let inv {
				inventory = inv
				favoritesManager.cacheInventory(inv, for: userID)
			}
		}
		.task(id: renderTrigger) {
			await prepareAndRender()
		}
	}
	
	private func canvasView(clipCorners: Bool, data precomputedData: ProfileCardData? = nil) -> ProfileStudioCanvas {
		let data = precomputedData ?? profileData
		return ProfileStudioCanvas(
			design: design,
			data: data,
			collection: collectionSummary,
			wallet: wallet,
			crosshair: selectedCrosshair,
			mapName: selectedMap?.displayName,
			buddyName: selectedBuddy?.displayName,
			glowColor: resolvedGlowColor,
			agentGradientColor: agentSignatureColor,
			agentGradientColors: (selectedAgent?.backgroundGradientColors ?? []).reversed().compactMap(\.wrappedValue),
			smallCardImage: (selectedPlayerCard?.smallArt).flatMap { preloadedImages[$0] },
			wideCardImage: (selectedPlayerCard?.wideArt).flatMap { preloadedImages[$0] },
			largeCardImage: selectedPlayerCard?.largeArt.flatMap { preloadedImages[$0] },
			currentRankImage: data.currentRankIcon.flatMap { preloadedImages[$0] },
			targetRankImage: data.targetRankIcon.flatMap { preloadedImages[$0] },
			peakRankImage: data.peakRankIcon.flatMap { preloadedImages[$0] },
			agentImage: data.favoriteAgentIcon.flatMap { preloadedImages[$0] },
			agentFullPortrait: selectedAgent?.fullPortrait.flatMap { preloadedImages[$0] },
			agentBackgroundImage: selectedAgent?.background.flatMap { preloadedImages[$0] },
			skinImage: data.favoriteSkinIcon.flatMap { preloadedImages[$0] },
			secondarySkinImage: data.secondarySkinIcon.flatMap { preloadedImages[$0] },
			buddyImage: (selectedBuddy?.displayIcon).flatMap { preloadedImages[$0] },
			mapImage: (selectedMap?.listViewIcon).flatMap { preloadedImages[$0] },
			topAgentImages: data.topRankedAgents.compactMap { agent in
				agent.icon.flatMap { preloadedImages[$0] }.map { (agent.name, $0) }
			},
			vpIcon: (assets?.currencies[.valorantPoints]?.displayIcon).flatMap { preloadedImages[$0] },
			rpIcon: (assets?.currencies[.radianitePoints]?.displayIcon).flatMap { preloadedImages[$0] },
			kcIcon: (assets?.currencies[.kingdomCredits]?.displayIcon).flatMap { preloadedImages[$0] },
			clipCorners: clipCorners
		)
	}
	
	// MARK: - Inspector Sections
	
	@ViewBuilder
	private var inspectorContent: some View {
		switch activeDockTab {
		case .canvas:
			SettingsCard {
				menuPickerRow("Ratio", selection: $design.ratio) {
					ForEach(ProfileStudioRatio.allCases) { r in Text(r.rawValue).tag(r) }
				}
				SettingsRowDivider(leadingInset: 16)
				menuPickerRow("Layout", selection: $design.layoutMode) {
					ForEach(ProfileStudioLayoutMode.allCases) { l in Text(l.rawValue).tag(l) }
				}
				SettingsRowDivider(leadingInset: 16)
				menuPickerRow("Tile Style", selection: $design.tileStyle) {
					ForEach(ProfileStudioTileStyle.allCases) { t in Text(t.rawValue).tag(t) }
				}
				SettingsRowDivider(leadingInset: 16)
				menuPickerRow("Footer", selection: $design.footerStyle) {
					ForEach(ProfileStudioFooterStyle.allCases) { f in Text(f.rawValue).tag(f) }
				}
			}
			
		case .theme:
			VStack(spacing: 12) {
				SettingsCard {
					menuPickerRow("Background", selection: $design.cardTheme) {
						ForEach(ProfileStudioTheme.allCases) { t in Text(t.rawValue).tag(t) }
					}
					SettingsRowDivider(leadingInset: 16)
					menuPickerRow("Glow", selection: $design.glowMode) {
						ForEach(ProfileStudioGlowMode.allCases) { g in Text(g.rawValue).tag(g) }
					}
					if design.glowMode == .agent && !availableAgents.isEmpty {
						SettingsRowDivider(leadingInset: 16)
						menuPickerRow("Glow Agent", selection: Binding(
							get: { selectedAgent?.id.description ?? "" },
							set: { design.favoriteAgentRawID = $0 }
						)) {
							ForEach(availableAgents) { agent in
								Text(agent.displayName).tag(agent.id.description)
							}
						}
					}
					if design.glowMode == .custom {
						SettingsRowDivider(leadingInset: 16)
						ColorPicker("Custom Glow Color", selection: Binding(
							get: { Color(rgbaHex: design.customColorHex) ?? AppSettings.defaultAccentColor },
							set: { design.customColorHex = $0.rgbaHexString }
						), supportsOpacity: false)
						.padding(.horizontal, 16)
						.padding(.vertical, 10)
					}
					SettingsRowDivider(leadingInset: 16)
					menuPickerRow("Border", selection: $design.borderStyle) {
						ForEach(ProfileStudioBorderStyle.allCases) { b in Text(b.rawValue).tag(b) }
					}
					SettingsRowDivider(leadingInset: 16)
					menuPickerRow("Typography", selection: $design.typography) {
						ForEach(ProfileStudioTypography.allCases) { typo in Text(typo.rawValue).tag(typo) }
					}
				}
				
				if design.cardTheme == .blurredBanner {
					SettingsCard {
						VStack(alignment: .leading, spacing: 6) {
							HStack {
								Text("Banner Opacity")
								Spacer()
								Text("\(Int(design.backdropOpacity * 100))%")
									.font(.caption.monospacedDigit())
									.foregroundStyle(.secondary)
							}
							Slider(value: $design.backdropOpacity, in: 0.1...0.85) { editing in
								isSlidingBackdrop = editing
							}
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 10)
						
						SettingsRowDivider(leadingInset: 16)
						VStack(alignment: .leading, spacing: 6) {
							HStack {
								Text("Banner Blur")
								Spacer()
								Text("\(Int(design.backdropBlur)) pt")
									.font(.caption.monospacedDigit())
									.foregroundStyle(.secondary)
							}
							Slider(value: $design.backdropBlur, in: 0...30) { editing in
								isSlidingBackdrop = editing
							}
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 10)
					}
				}
				
				SettingsCard {
					Button {
						randomizeTheme()
					} label: {
						HStack {
							Spacer()
							Label("Randomize Style", systemImage: "dice.fill")
								.font(.subheadline.weight(.bold))
							Spacer()
						}
						.padding(.vertical, 12)
					}
				}
			}
			
		case .identity:
			SettingsCard {
				if !availablePlayerCards.isEmpty {
					menuPickerRow("Player Card", selection: $design.customCardRawID) {
						Text("Equipped").tag("")
						ForEach(availablePlayerCards) { card in
							Text(card.displayName).tag(card.id.description)
						}
					}
					SettingsRowDivider(leadingInset: 16)
				}
				toggleRow("Show Riot ID", isOn: $design.showRiotID)
				SettingsRowDivider(leadingInset: 16)
				toggleRow("Level & Title", isOn: $design.showLevelAndTitle)
				SettingsRowDivider(leadingInset: 16)
				HStack(spacing: 12) {
					Text("Personal Note")
						.lineLimit(1)
						.fixedSize(horizontal: true, vertical: false)
					Spacer(minLength: 8)
					TextField("e.g. EU • Controller • LFT", text: $design.customTagline)
						.multilineTextAlignment(.trailing)
						.foregroundStyle(.secondary)
				}
				.frame(minHeight: 32)
				.padding(.horizontal, 16)
				.padding(.vertical, 8)
			}
			
		case .badges:
			VStack(spacing: 12) {
				if !design.badges.isEmpty {
					SettingsCard {
						ForEach(Array(design.badges.enumerated()), id: \.element.id) { idx, badge in
							if idx > 0 { SettingsRowDivider(leadingInset: 16) }
							HStack(spacing: 10) {
								Image(systemName: badge.icon)
									.foregroundStyle(Color(rgbaHex: badge.hexColor) ?? .white)
								Text(badge.text)
									.font(.subheadline.weight(.semibold))
								Spacer()
								Button {
									editingBadgeID = badge.id
									newBadgeText = badge.text
									newBadgeIcon = badge.icon
									newBadgeColorHex = badge.hexColor
								} label: {
									Image(systemName: editingBadgeID == badge.id ? "pencil.circle.fill" : "pencil")
										.font(.caption)
										.foregroundStyle(.tint)
								}
								Button(role: .destructive) {
									if editingBadgeID == badge.id {
										editingBadgeID = nil
										newBadgeText = ""
									}
									design.badges.removeAll { $0.id == badge.id }
								} label: {
									Image(systemName: "trash")
										.font(.caption)
										.foregroundStyle(.red)
								}
							}
							.padding(.horizontal, 16)
							.padding(.vertical, 12)
						}
					}
				}
				
				if design.badges.count < 4 || editingBadgeID != nil {
					SettingsCard {
						HStack(spacing: 12) {
							Text("Label")
								.lineLimit(1)
								.fixedSize(horizontal: true, vertical: false)
							Spacer(minLength: 8)
							TextField("e.g. LFT, EU, Controller", text: $newBadgeText)
								.multilineTextAlignment(.trailing)
						}
						.frame(minHeight: 32)
						.padding(.horizontal, 16)
						.padding(.vertical, 8)
						
						SettingsRowDivider(leadingInset: 16)
						VStack(alignment: .leading, spacing: 8) {
							Text("Icon")
								.font(.subheadline)
							LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 7), spacing: 8) {
								ForEach(ProfileStudioBadge.availableIcons, id: \.self) { sym in
									let isPicked = newBadgeIcon == sym
									Button {
										newBadgeIcon = sym
									} label: {
										Image(systemName: sym)
											.font(.system(size: 14, weight: .semibold))
											.frame(width: 34, height: 34)
											.background(
												isPicked ? Color.accentColor.opacity(Double(0.20)) : Color.secondaryGroupedBackground,
												in: RoundedRectangle(cornerRadius: 8, style: .continuous)
											)
											.foregroundStyle(isPicked ? Color.accentColor : .primary)
											.overlay {
												if isPicked {
													RoundedRectangle(cornerRadius: 8, style: .continuous)
														.strokeBorder(Color.accentColor, lineWidth: 1.5)
												}
											}
									}
									.buttonStyle(.plain)
								}
							}
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 10)
						
						SettingsRowDivider(leadingInset: 16)
						HStack(spacing: 10) {
							Text("Color")
								.font(.subheadline)
							Spacer()
							ForEach(ProfileStudioBadge.presetColors, id: \.hex) { preset in
								let isPicked = newBadgeColorHex == preset.hex
								Button {
									newBadgeColorHex = preset.hex
								} label: {
									Circle()
										.fill(Color(rgbaHex: preset.hex) ?? .white)
										.frame(width: 22, height: 22)
										.overlay {
											if isPicked {
												Circle().strokeBorder(.white, lineWidth: 2)
											}
										}
								}
								.buttonStyle(.plain)
							}
							ColorPicker("", selection: Binding(
								get: { Color(rgbaHex: newBadgeColorHex) ?? .white },
								set: { newBadgeColorHex = $0.rgbaHexString }
							), supportsOpacity: false)
							.labelsHidden()
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 10)
						
						SettingsRowDivider(leadingInset: 16)
						HStack(spacing: 12) {
							if editingBadgeID != nil {
								Button("Cancel", role: .cancel) {
									editingBadgeID = nil
									newBadgeText = ""
								}
								.foregroundStyle(.secondary)
								Spacer()
							}
							Button {
								let trimmed = newBadgeText.trimmingCharacters(in: .whitespacesAndNewlines)
								guard !trimmed.isEmpty else { return }
								if let editID = editingBadgeID,
								   let idx = design.badges.firstIndex(where: { $0.id == editID }) {
									design.badges[idx].text = trimmed
									design.badges[idx].icon = newBadgeIcon
									design.badges[idx].hexColor = newBadgeColorHex
									editingBadgeID = nil
								} else {
									design.badges.append(ProfileStudioBadge(text: trimmed, icon: newBadgeIcon, hexColor: newBadgeColorHex))
								}
								newBadgeText = ""
							} label: {
								HStack {
									if editingBadgeID == nil { Spacer() }
									Label(
										editingBadgeID != nil ? "Update Badge" : "Add Badge (\(design.badges.count)/4)",
										systemImage: editingBadgeID != nil ? "checkmark.circle.fill" : "plus.circle.fill"
									)
									.font(.subheadline.weight(.bold))
									if editingBadgeID == nil { Spacer() }
								}
								.padding(.vertical, 12)
							}
							.disabled(newBadgeText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
						}
						.padding(.horizontal, 16)
					}
				}
			}
			
		case .cosmetics:
			VStack(spacing: 12) {
				SettingsCard {
					toggleRow("Show Agent", isOn: $design.showFavoriteAgent)
					if design.showFavoriteAgent {
						SettingsRowDivider(leadingInset: 16)
						menuPickerRow("Agent Style", selection: $design.agentStyle) {
							ForEach(ProfileStudioAgentStyle.allCases) { s in Text(s.rawValue).tag(s) }
						}
						if !availableAgents.isEmpty {
							SettingsRowDivider(leadingInset: 16)
							menuPickerRow("Agent", selection: Binding(
								get: { selectedAgent?.id.description ?? "" },
								set: { design.favoriteAgentRawID = $0 }
							)) {
								ForEach(availableAgents) { agent in
									Text(agent.displayName).tag(agent.id.description)
								}
							}
						}
					}
				}
				
				SettingsCard {
					menuPickerRow("Skins", selection: $design.skinMode) {
						ForEach(ProfileStudioSkinMode.allCases) { mode in Text(mode.rawValue).tag(mode) }
					}
					if design.skinMode != .none && !availableWeapons.isEmpty {
						SettingsRowDivider(leadingInset: 16)
						menuPickerRow("Primary Weapon", selection: Binding(
							get: { selectedWeapon?.id.description ?? "" },
							set: {
								design.favoriteWeaponRawID = $0
								design.favoriteSkinRawID = ""
							}
						)) {
							ForEach(availableWeapons) { w in Text(w.displayName).tag(w.id.description) }
						}
						if !primarySkins.isEmpty {
							SettingsRowDivider(leadingInset: 16)
							menuPickerRow("Primary Skin", selection: $design.favoriteSkinRawID) {
								Text("Standard (No Skin)").tag("")
								ForEach(primarySkins) { s in Text(s.displayName).tag(s.id.description) }
							}
						}
					}
					if design.skinMode == .dual && !availableWeapons.isEmpty {
						SettingsRowDivider(leadingInset: 16)
						menuPickerRow("Second Weapon", selection: Binding(
							get: { secondaryWeapon?.id.description ?? "" },
							set: {
								design.secondaryWeaponRawID = $0
								design.secondarySkinRawID = ""
							}
						)) {
							ForEach(availableWeapons) { w in Text(w.displayName).tag(w.id.description) }
						}
						if !secondarySkins.isEmpty {
							SettingsRowDivider(leadingInset: 16)
							menuPickerRow("Second Skin", selection: $design.secondarySkinRawID) {
								Text("Standard (No Skin)").tag("")
								ForEach(secondarySkins) { s in Text(s.displayName).tag(s.id.description) }
							}
						}
					}
				}
				
				SettingsCard {
					if !crosshairStore.savedCrosshairs.isEmpty {
						menuPickerRow("Crosshair", selection: $design.savedCrosshairID) {
							Text("None").tag("")
							ForEach(crosshairStore.savedCrosshairs) { ch in
								Text(ch.name).tag(ch.id.uuidString)
							}
						}
						if !design.savedCrosshairID.isEmpty {
							SettingsRowDivider(leadingInset: 16)
							toggleRow("Show Crosshair Code", isOn: $design.showCrosshairCode)
						}
						SettingsRowDivider(leadingInset: 16)
					}
					if !availableMaps.isEmpty {
						menuPickerRow("Favorite Map", selection: $design.favoriteMapRawID) {
							Text("None").tag("")
							ForEach(availableMaps) { m in Text(m.displayName).tag("\(m.id)") }
						}
						SettingsRowDivider(leadingInset: 16)
					}
					if !availableBuddies.isEmpty {
						menuPickerRow("Gun Buddy", selection: $design.favoriteBuddyRawID) {
							Text("None").tag("")
							ForEach(availableBuddies) { b in Text(b.displayName).tag(b.id.description) }
						}
					}
				}
			}
			
		case .ranks:
			VStack(spacing: 12) {
				SettingsCard {
					toggleRow("Current Rank & RR", isOn: $design.showCurrentRank)
					SettingsRowDivider(leadingInset: 16)
					toggleRow("Lifetime Peak", isOn: $design.showPeakRank)
					SettingsRowDivider(leadingInset: 16)
					toggleRow("Target Rank", isOn: $design.showTargetRank)
					if design.showTargetRank && !availableRanks.isEmpty {
						SettingsRowDivider(leadingInset: 16)
						menuPickerRow("Target", selection: Binding(
							get: { selectedTargetTier?.number ?? 0 },
							set: { design.targetRankNumber = $0 }
						)) {
							ForEach(availableRanks, id: \.number) { t in Text(t.name).tag(t.number) }
						}
					}
				}
				
				SettingsCard {
					toggleRow("Current Act Win Rate", isOn: $design.showActStats)
					SettingsRowDivider(leadingInset: 16)
					toggleRow("Lifetime Career Totals", isOn: $design.showCareerTotals)
					SettingsRowDivider(leadingInset: 16)
					toggleRow("Performance (K/D • HS% • ACS)", isOn: $design.showPerformance)
					SettingsRowDivider(leadingInset: 16)
					toggleRow("Recent Form (5G)", isOn: $design.showRecentForm)
					SettingsRowDivider(leadingInset: 16)
					toggleRow("Top Ranked Agents", isOn: $design.showTopAgents)
				}
			}
			
		case .economy:
			VStack(spacing: 12) {
				SettingsCard {
					toggleRow("Show Currencies", isOn: $design.showCurrencies)
					if design.showCurrencies {
						SettingsRowDivider(leadingInset: 16)
						toggleRow("VALORANT Points (VP)", isOn: $design.showVP)
						SettingsRowDivider(leadingInset: 16)
						toggleRow("Radianite Points (RP)", isOn: $design.showRP)
						SettingsRowDivider(leadingInset: 16)
						toggleRow("Kingdom Credits (KC)", isOn: $design.showKC)
					}
				}
				
				SettingsCard {
					menuPickerRow("Collection Stats", selection: $design.collectionMode) {
						ForEach(ProfileStudioCollectionMode.allCases) { m in Text(m.rawValue).tag(m) }
					}
				}
			}
			
		case .order:
			let active = activeBlocksInOrder
			if active.isEmpty {
				SettingsCard {
					Text("No active blocks yet. Enable blocks in Cosmetics, Ranks, Economy, or Badges.")
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.padding(16)
						.frame(maxWidth: .infinity, alignment: .leading)
				}
			} else {
				SettingsCard {
					ForEach(Array(active.enumerated()), id: \.element) { idx, block in
						if idx > 0 { SettingsRowDivider(leadingInset: 16) }
						HStack(spacing: 10) {
							Image(systemName: block.icon)
								.foregroundStyle(.tint)
								.frame(width: 20)
							Text(block.rawValue)
								.font(.subheadline.weight(.medium))
								.lineLimit(1)
							Spacer(minLength: 4)
							
							HStack(spacing: 10) {
								Button {
									moveActiveBlock(block, direction: -1)
								} label: {
									Image(systemName: "chevron.up")
										.font(.caption.weight(.bold))
								}
								.disabled(idx == 0)
								
								Button {
									moveActiveBlock(block, direction: 1)
								} label: {
									Image(systemName: "chevron.down")
										.font(.caption.weight(.bold))
								}
								.disabled(idx == active.count - 1)
							}
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 10)
					}
				}
			}
		}
	}
	
	private func menuPickerRow<Selection: Hashable, Content: View>(
		_ title: LocalizedStringKey,
		selection: Binding<Selection>,
		@ViewBuilder content: () -> Content
	) -> some View {
		HStack(spacing: 12) {
			Text(title)
				.lineLimit(1)
				.fixedSize(horizontal: true, vertical: false)
			Spacer(minLength: 8)
			Picker(title, selection: selection) {
				content()
			}
			.pickerStyle(.menu)
			.lineLimit(1)
		}
		.frame(minHeight: 32)
		.padding(.horizontal, 16)
		.padding(.vertical, 8)
	}
	
	private func toggleRow(_ title: LocalizedStringKey, isOn: Binding<Bool>) -> some View {
		Toggle(title, isOn: isOn)
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
	}
	
	private var activeBlocksInOrder: [ProfileStudioBlock] {
		let stored = design.blockOrder + ProfileStudioBlock.allCases.filter { !design.blockOrder.contains($0) }
		return stored.filter { isBlockActive($0) }
	}
	
	private func isBlockActive(_ block: ProfileStudioBlock) -> Bool {
		switch block {
		case .badges: return !design.badges.isEmpty
		case .ranks: return design.showCurrentRank || design.showPeakRank || design.showTargetRank
		case .agent: return design.showFavoriteAgent && dataAvailableAgent
		case .skins: return design.skinMode != .none
		case .buddy: return selectedBuddy != nil
		case .crosshair: return selectedCrosshair != nil
		case .map: return selectedMap != nil
		case .performance: return design.showPerformance && rankedPerformance != nil
		case .recentForm: return (design.showRecentForm && !(rankedPerformance?.recentWins.isEmpty ?? true)) || (design.showTopAgents && !(rankedPerformance?.topAgents.isEmpty ?? true))
		case .stats: return design.showActStats || design.showCareerTotals
		case .currencies: return design.showCurrencies && (design.showVP || design.showRP || design.showKC)
		case .collection: return design.collectionMode != .none
		}
	}
	
	private var dataAvailableAgent: Bool {
		selectedAgent != nil
	}
	
	private func moveActiveBlock(_ block: ProfileStudioBlock, direction: Int) {
		var full = design.blockOrder + ProfileStudioBlock.allCases.filter { !design.blockOrder.contains($0) }
		let active = full.filter { isBlockActive($0) }
		guard let activeIdx = active.firstIndex(of: block) else { return }
		let targetActiveIdx = activeIdx + direction
		guard active.indices.contains(targetActiveIdx) else { return }
		let partner = active[targetActiveIdx]
		guard let idxA = full.firstIndex(of: block),
			  let idxB = full.firstIndex(of: partner) else { return }
		full.swapAt(idxA, idxB)
		design.blockOrder = full
	}
	
	private func randomizeTheme() {
		design.cardTheme = ProfileStudioTheme.allCases.randomElement() ?? .tactical
		design.borderStyle = ProfileStudioBorderStyle.allCases.randomElement() ?? .hairline
		design.typography = ProfileStudioTypography.allCases.randomElement() ?? .modern
		design.tileStyle = ProfileStudioTileStyle.allCases.randomElement() ?? .softRounded
		design.glowMode = [.app, .rank, .agent, .custom].randomElement() ?? .app
		if design.glowMode == .custom, let preset = ProfileStudioBadge.presetColors.randomElement() {
			design.customColorHex = preset.hex
		}
	}
	
	// MARK: - Data & Snapshot Preload
	
	@MainActor
	private func loadCachedMatchPerformance() async {
		guard let matchList = await LocalDataProvider.shared.matchListManager.cachedObject(for: userID) else { return }
		let details = await LocalDataProvider.shared.matchDetailsManager.cachedObjects(for: matchList.matches.prefix(40).map(\.id))
		guard !Task.isCancelled else { return }
		rankedPerformance = ProfileRankedPerformance.build(userID: userID, matches: matchList.matches, details: details, assets: assets)
	}
	
	@MainActor
	private func prepareAndRender() async {
		guard !isSlidingBackdrop else { return }
		
		if renderedImage != nil {
			try? await Task.sleep(nanoseconds: 180_000_000)
			guard !Task.isCancelled else { return }
		} else {
			isPreparing = true
		}
		
		let data = profileData
		var targets: [SnapshotImageTarget] = []
		if design.layoutMode == .compact || design.layoutMode == .centered,
		   let small = selectedPlayerCard?.smallArt {
			targets.append(.init(asset: small, bucket: .icon))
		}
		if design.layoutMode == .banner || design.backdropOpacity > 0.01,
		   let wide = selectedPlayerCard?.wideArt {
			targets.append(.init(asset: wide, bucket: .banner))
		}
		if design.layoutMode == .poster || design.backdropOpacity > 0.01,
		   let large = selectedPlayerCard?.largeArt {
			targets.append(.init(asset: large, bucket: .full))
		}
		
		if design.showCurrentRank, let icon = data.currentRankIcon {
			targets.append(.init(asset: icon, bucket: .icon))
		}
		if design.showTargetRank, let icon = data.targetRankIcon {
			targets.append(.init(asset: icon, bucket: .icon))
		}
		if design.showPeakRank, let icon = data.peakRankIcon {
			targets.append(.init(asset: icon, bucket: .icon))
		}
		if design.showFavoriteAgent {
			if let icon = data.favoriteAgentIcon {
				targets.append(.init(asset: icon, bucket: .icon))
			}
			if design.agentStyle == .encyclopedia || design.agentStyle == .brightPortrait || design.agentStyle == .encyclopediaGradient {
				if let full = selectedAgent?.fullPortrait { targets.append(.init(asset: full, bucket: .full)) }
				if let bg = selectedAgent?.background { targets.append(.init(asset: bg, bucket: .full)) }
			}
		}
		if design.skinMode != .none, let icon = data.favoriteSkinIcon {
			targets.append(.init(asset: icon, bucket: .banner))
		}
		if design.skinMode == .dual, let icon = data.secondarySkinIcon {
			targets.append(.init(asset: icon, bucket: .banner))
		}
		if let icon = selectedBuddy?.displayIcon {
			targets.append(.init(asset: icon, bucket: .icon))
		}
		if let icon = selectedMap?.listViewIcon {
			targets.append(.init(asset: icon, bucket: .banner))
		}
		if design.showTopAgents {
			for agent in data.topRankedAgents {
				if let icon = agent.icon { targets.append(.init(asset: icon, bucket: .icon)) }
			}
		}
		if design.showCurrencies {
			if design.showVP, let vp = assets?.currencies[.valorantPoints]?.displayIcon {
				targets.append(.init(asset: vp, bucket: .icon))
			}
			if design.showRP, let rp = assets?.currencies[.radianitePoints]?.displayIcon {
				targets.append(.init(asset: rp, bucket: .icon))
			}
			if design.showKC, let kc = assets?.currencies[.kingdomCredits]?.displayIcon {
				targets.append(.init(asset: kc, bucket: .icon))
			}
		}
		
		let loaded = await SnapshotImageLoader.preload(targets, using: imageManager, existing: preloadedImages)
		guard !Task.isCancelled else { return }
		preloadedImages = loaded
		
		let snapshot = canvasView(clipCorners: false, data: data)
		let width: CGFloat = design.ratio == .story ? 360 : 370
		let image = ShareCardRenderer.render(snapshot, width: width)
		renderedImage = image
		isPreparing = false
		if let image {
			let designID = design.id
			thumbnailSaveTask?.cancel()
			thumbnailSaveTask = Task { @MainActor in
				try? await Task.sleep(nanoseconds: 1_000_000_000)
				guard !Task.isCancelled else { return }
				ProfileStudioThumbnailCache.shared.saveThumbnail(from: image, for: designID)
			}
		}
	}
}

// MARK: - Studio Card Canvas

private struct ProfileStudioCanvas: View {
	let design: ProfileStudioDesign
	let data: ProfileCardData
	let collection: CollectionCardSummary?
	let wallet: StoreWallet?
	let crosshair: CrosshairProfile?
	let mapName: String?
	let buddyName: String?
	let glowColor: Color
	let agentGradientColor: Color
	let agentGradientColors: [Color]
	let smallCardImage: UIImage?
	let wideCardImage: UIImage?
	let largeCardImage: UIImage?
	let currentRankImage: UIImage?
	let targetRankImage: UIImage?
	let peakRankImage: UIImage?
	let agentImage: UIImage?
	let agentFullPortrait: UIImage?
	let agentBackgroundImage: UIImage?
	let skinImage: UIImage?
	let secondarySkinImage: UIImage?
	let buddyImage: UIImage?
	let mapImage: UIImage?
	let topAgentImages: [(String, UIImage)]
	let vpIcon: UIImage?
	let rpIcon: UIImage?
	let kcIcon: UIImage?
	var clipCorners: Bool = true
	
	private let badgeIconColor = Color(red: 0.98, green: 0.95, blue: 0.80)
	
	private var tileCornerRadius: CGFloat {
		switch design.tileStyle {
		case .softRounded, .outline: return 14
		case .tacticalSharp: return 4
		case .minimalist: return 10
		}
	}
	
	private var fontDesign: Font.Design {
		switch design.typography {
		case .modern: return .rounded
		case .mono: return .monospaced
		case .editorial: return .serif
		}
	}
	
	var body: some View {
		VStack(alignment: design.layoutMode == .centered ? .center : .leading, spacing: 11) {
			if design.layoutMode == .poster {
				posterBodyLayout
			} else {
				headerSection
				
				let trimmedTag = design.customTagline.trimmingCharacters(in: .whitespacesAndNewlines)
				if !trimmedTag.isEmpty {
					Text(trimmedTag)
						.font(.system(size: 11.5, weight: .semibold, design: fontDesign))
						.foregroundStyle(.white.opacity(Double(0.84)))
						.lineLimit(2)
						.frame(maxWidth: .infinity, alignment: design.layoutMode == .centered ? .center : .leading)
				}
				
				ForEach(orderedVisibleBlocks) { block in
					blockView(for: block)
				}
			}
			
			if design.ratio == .story {
				Spacer(minLength: 12)
			}
			
			footerView
		}
		.padding(18)
		.frame(minHeight: design.ratio == .story ? 620 : nil, alignment: .top)
		.background { cardBackground }
		.modifier(ShareCardChromeModifier(clipCorners: clipCorners))
		.overlay { borderOverlay }
	}
	
	private var orderedVisibleBlocks: [ProfileStudioBlock] {
		design.blockOrder + ProfileStudioBlock.allCases.filter { !design.blockOrder.contains($0) }
	}
	
	private func isCanvasBlockActive(_ block: ProfileStudioBlock) -> Bool {
		switch block {
		case .badges: return !design.badges.isEmpty
		case .ranks: return design.showCurrentRank || design.showPeakRank || design.showTargetRank
		case .agent: return design.showFavoriteAgent && data.favoriteAgentName != nil
		case .skins:
			return (design.skinMode == .single && data.favoriteSkinName != nil)
				|| (design.skinMode == .dual && (data.favoriteSkinName != nil || data.secondarySkinName != nil))
		case .buddy: return buddyImage != nil || buddyName != nil
		case .crosshair: return crosshair != nil
		case .map: return mapName != nil
		case .performance: return design.showPerformance && data.rankedPerformance != nil
		case .recentForm:
			return (design.showRecentForm && !(data.rankedPerformance?.recentWins.isEmpty ?? true))
				|| (design.showTopAgents && !topAgentImages.isEmpty)
		case .stats: return design.showActStats || design.showCareerTotals
		case .currencies: return design.showCurrencies && wallet != nil
		case .collection: return design.collectionMode != .none && collection != nil
		}
	}
	
	private var posterBodyLayout: some View {
		let active = orderedVisibleBlocks.filter { isCanvasBlockActive($0) }
		let compactCandidates: Set<ProfileStudioBlock> = [.badges, .ranks, .agent, .crosshair, .map, .buddy]
		let rightColumnBlocks = Array(active.filter { compactCandidates.contains($0) }.prefix(3))
		let rightSet = Set(rightColumnBlocks)
		let bottomFullWidthBlocks = active.filter { !rightSet.contains($0) }
		
		return VStack(alignment: .leading, spacing: 10) {
			HStack(alignment: .top, spacing: 12) {
				posterLeftColumn
				
				VStack(alignment: .leading, spacing: 9) {
					let trimmedTag = design.customTagline.trimmingCharacters(in: .whitespacesAndNewlines)
					if !trimmedTag.isEmpty {
						Text(trimmedTag)
							.font(.system(size: 11, weight: .semibold, design: fontDesign))
							.foregroundStyle(.white.opacity(Double(0.84)))
							.lineLimit(2)
					}
					
					ForEach(rightColumnBlocks) { block in
						blockView(for: block, inNarrowColumn: true)
					}
				}
				.frame(maxWidth: .infinity, alignment: .topLeading)
			}
			.fixedSize(horizontal: false, vertical: true)
			
			ForEach(bottomFullWidthBlocks) { block in
				blockView(for: block, inNarrowColumn: false)
			}
		}
	}
	
	private var posterLeftColumn: some View {
		ZStack(alignment: .bottomLeading) {
			Color.clear
				.frame(width: 124)
				.frame(maxHeight: .infinity)
				.overlay {
					if let img = largeCardImage ?? smallCardImage {
						Image(uiImage: img)
							.resizable()
							.scaledToFill()
					} else {
						ZStack {
							Color(red: 0.16, green: 0.18, blue: 0.24)
							Image(systemName: "person.fill")
								.font(.system(size: 40))
								.foregroundStyle(.white.opacity(Double(0.45)))
						}
					}
				}
				.clipped()
			
			LinearGradient(
				colors: [Color.clear, Color.black.opacity(Double(0.88))],
				startPoint: .center,
				endPoint: .bottom
			)
			
			VStack(alignment: .leading, spacing: 3) {
				if design.showLevelAndTitle && data.accountLevel > 0 {
					HStack {
						Spacer()
						Text("LVL \(data.accountLevel)")
							.font(.system(size: 9, weight: .bold, design: fontDesign))
							.monospacedDigit()
							.foregroundStyle(.white)
							.padding(.horizontal, 7)
							.padding(.vertical, 3)
							.background(.black.opacity(Double(0.55)), in: Capsule())
					}
				}
				Spacer(minLength: 0)
				if let gameName = data.gameName {
					Text(gameName)
						.font(.system(size: 15.5, weight: .heavy, design: fontDesign))
						.foregroundStyle(.white)
						.lineLimit(1)
						.minimumScaleFactor(0.7)
					if let tag = data.tagLine, !tag.isEmpty {
						Text("#\(tag)")
							.font(.system(size: 10.5, weight: .semibold, design: fontDesign))
							.foregroundStyle(.white.opacity(Double(0.65)))
							.lineLimit(1)
					}
				} else {
					Text("VALORANT")
						.font(.system(size: 15, weight: .heavy, design: fontDesign))
						.foregroundStyle(.white)
				}
				if design.showLevelAndTitle, let title = data.titleText, !title.isEmpty {
					Text(title)
						.font(.system(size: 10, weight: .medium, design: fontDesign))
						.foregroundStyle(.white.opacity(Double(0.75)))
						.lineLimit(1)
				}
			}
			.padding(10)
		}
		.frame(width: 124)
		.frame(minHeight: 220, maxHeight: .infinity)
		.clipShape(RoundedRectangle(cornerRadius: tileCornerRadius, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: tileCornerRadius, style: .continuous)
				.stroke(.white.opacity(Double(0.14)), lineWidth: 1)
		}
	}
	
	// MARK: - Themes & Borders
	
	@ViewBuilder
	private var cardBackground: some View {
		switch design.cardTheme {
		case .tactical:
			ShareCardBackdrop(glowOverride: glowColor)
		case .dualGlow:
			ZStack {
				ShareCardBackdrop.baseColor
				if glowColor != .clear {
					RadialGradient(
						colors: [glowColor.opacity(Double(0.30)), .clear],
						center: .topTrailing,
						startRadius: 10,
						endRadius: 240
					)
					RadialGradient(
						colors: [agentGradientColor.opacity(Double(0.22)), .clear],
						center: .bottomLeading,
						startRadius: 10,
						endRadius: 240
					)
				}
			}
		case .blurredBanner:
			ZStack {
				ShareCardBackdrop.baseColor
				if let bg = wideCardImage ?? smallCardImage {
					Color.clear
						.overlay {
							Image(uiImage: bg)
								.resizable()
								.scaledToFill()
								.blur(radius: CGFloat(design.backdropBlur))
								.scaleEffect(1.18)
						}
						.clipped()
						.opacity(design.backdropOpacity)
				}
				LinearGradient(
					colors: [Color.black.opacity(Double(0.40)), Color.black.opacity(Double(0.82))],
					startPoint: .top,
					endPoint: .bottom
				)
			}
		case .luminous:
			let primaryTint = glowColor == .clear ? agentGradientColor : glowColor
			ZStack {
				LinearGradient(
					colors: [
						primaryTint.opacity(Double(0.55)),
						Color(red: 0.16, green: 0.19, blue: 0.30),
						agentGradientColor.opacity(Double(0.42))
					],
					startPoint: .topLeading,
					endPoint: .bottomTrailing
				)
				RadialGradient(
					colors: [.white.opacity(Double(0.18)), .clear],
					center: .topTrailing,
					startRadius: 10,
					endRadius: 260
				)
			}
		case .tacticalGrid:
			ZStack {
				ShareCardBackdrop(glowOverride: glowColor)
				Canvas { context, size in
					let step: CGFloat = 22
					var path = Path()
					var x: CGFloat = 0
					while x <= size.width {
						path.move(to: CGPoint(x: x, y: 0))
						path.addLine(to: CGPoint(x: x, y: size.height))
						x += step
					}
					var y: CGFloat = 0
					while y <= size.height {
						path.move(to: CGPoint(x: 0, y: y))
						path.addLine(to: CGPoint(x: size.width, y: y))
						y += step
					}
					context.stroke(path, with: .color(.white.opacity(Double(0.045))), lineWidth: 0.7)
				}
			}
		case .scanlines:
			ZStack {
				ShareCardBackdrop(glowOverride: glowColor)
				Canvas { context, size in
					var path = Path()
					var y: CGFloat = 0
					while y <= size.height {
						path.move(to: CGPoint(x: 0, y: y))
						path.addLine(to: CGPoint(x: size.width, y: y))
						y += 4
					}
					context.stroke(path, with: .color(.black.opacity(Double(0.24))), lineWidth: 1.5)
				}
			}
		case .frostedGlass:
			ZStack {
				Color(red: 0.10, green: 0.11, blue: 0.15)
				LinearGradient(
					colors: [Color.white.opacity(Double(0.10)), Color.white.opacity(Double(0.02))],
					startPoint: .topLeading,
					endPoint: .bottomTrailing
				)
				if glowColor != .clear {
					RadialGradient(
						colors: [glowColor.opacity(Double(0.28)), .clear],
						center: .topTrailing,
						startRadius: 10,
						endRadius: 260
					)
				}
			}
		}
	}
	
	@ViewBuilder
	private var borderOverlay: some View {
		let accent = glowColor == .clear ? data.currentRankColor : glowColor
		let radius: CGFloat = clipCorners ? 24 : 0
		switch design.borderStyle {
		case .none:
			EmptyView()
		case .hairline:
			if clipCorners {
				RoundedRectangle(cornerRadius: radius, style: .continuous)
					.strokeBorder(Color.white.opacity(Double(0.10)), lineWidth: 1)
			}
		case .doubleTactical:
			RoundedRectangle(cornerRadius: radius, style: .continuous)
				.strokeBorder(accent.opacity(Double(0.45)), lineWidth: 1)
				.padding(4)
		case .neonGlow:
			RoundedRectangle(cornerRadius: radius, style: .continuous)
				.strokeBorder(accent.opacity(Double(0.75)), lineWidth: 1.5)
		}
	}
	
	// MARK: - Header
	
	@ViewBuilder
	private var headerSection: some View {
		switch design.layoutMode {
		case .banner:
			ZStack(alignment: .bottomLeading) {
				Color.clear
					.frame(height: 104)
					.overlay {
						if let img = wideCardImage ?? smallCardImage {
							Image(uiImage: img).resizable().scaledToFill()
						}
					}
					.clipped()
				LinearGradient(colors: [.clear, Color.black.opacity(Double(0.84))], startPoint: .top, endPoint: .bottom)
				VStack(alignment: .leading, spacing: 4) {
					if design.showLevelAndTitle && data.accountLevel > 0 {
						HStack {
							Spacer()
							Text("LVL \(data.accountLevel)")
								.font(.system(size: 10, weight: .bold, design: fontDesign))
								.monospacedDigit()
								.foregroundStyle(.white)
								.padding(.horizontal, 8)
								.padding(.vertical, 3)
								.background(.black.opacity(Double(0.55)), in: Capsule())
						}
					}
					Spacer(minLength: 0)
					playerNameRow(fontSize: 19)
					if design.showLevelAndTitle, let title = data.titleText, !title.isEmpty {
						Text(title)
							.font(.system(size: 11.5, weight: .medium, design: fontDesign))
							.foregroundStyle(.white.opacity(Double(0.75)))
							.lineLimit(1)
					}
				}
				.padding(12)
			}
			.frame(height: 104)
			.clipShape(RoundedRectangle(cornerRadius: tileCornerRadius, style: .continuous))
			
		case .poster:
			HStack(spacing: 12) {
				Color.clear
					.frame(width: 72, height: 100)
					.overlay {
						if let img = largeCardImage ?? smallCardImage {
							Image(uiImage: img).resizable().scaledToFill()
						}
					}
					.clipShape(RoundedRectangle(cornerRadius: tileCornerRadius, style: .continuous))
				identityHeader(centered: false)
			}
			
		case .compact:
			HStack(spacing: 12) {
				Color.clear
					.frame(width: 52, height: 52)
					.overlay {
						if let smallCardImage { Image(uiImage: smallCardImage).resizable().scaledToFill() }
					}
					.clipShape(RoundedRectangle(cornerRadius: tileCornerRadius, style: .continuous))
				identityHeader(centered: false)
			}
			
		case .centered:
			VStack(spacing: 8) {
				if let smallCardImage {
					Color.clear
						.frame(width: 62, height: 62)
						.overlay { Image(uiImage: smallCardImage).resizable().scaledToFill() }
						.clipShape(Circle())
						.overlay(Circle().stroke(Color.white.opacity(Double(0.18)), lineWidth: 1.5))
				}
				identityHeader(centered: true)
			}
			.frame(maxWidth: .infinity)
			
		case .minimal:
			identityHeader(centered: false)
		}
	}
	
	@ViewBuilder
	private func identityHeader(centered: Bool) -> some View {
		if centered {
			VStack(spacing: 3) {
				playerNameRow(fontSize: 20)
				if design.showLevelAndTitle {
					HStack(spacing: 6) {
						if let title = data.titleText, !title.isEmpty {
							Text(title)
								.font(.system(size: 11.5, weight: .medium, design: fontDesign))
								.foregroundStyle(.white.opacity(Double(0.65)))
						}
						if data.accountLevel > 0 {
							Text("• LVL \(data.accountLevel)")
								.font(.system(size: 11, weight: .bold, design: fontDesign))
								.foregroundStyle(.white.opacity(Double(0.55)))
						}
					}
				}
			}
		} else {
			HStack(alignment: .top, spacing: 8) {
				VStack(alignment: .leading, spacing: 3) {
					Text("PLAYER PROFILE")
						.font(.system(size: 9.5, weight: .semibold, design: fontDesign))
						.tracking(1.1)
						.foregroundStyle(.white.opacity(Double(0.45)))
					playerNameRow(fontSize: 19)
					if design.showLevelAndTitle, let title = data.titleText, !title.isEmpty {
						Text(title)
							.font(.system(size: 12, weight: .medium, design: fontDesign))
							.foregroundStyle(.white.opacity(Double(0.62)))
							.lineLimit(1)
					}
				}
				Spacer(minLength: 4)
				if design.showLevelAndTitle && data.accountLevel > 0 {
					VStack(alignment: .trailing, spacing: 1) {
						Text("\(data.accountLevel)")
							.font(.system(size: 18, weight: .heavy, design: fontDesign))
							.monospacedDigit()
							.foregroundStyle(.white)
						Text("LEVEL")
							.font(.system(size: 9, weight: .semibold, design: fontDesign))
							.tracking(0.8)
							.foregroundStyle(.white.opacity(Double(0.45)))
					}
				}
			}
		}
	}
	
	@ViewBuilder
	private func playerNameRow(fontSize: CGFloat) -> some View {
		if let gameName = data.gameName {
			HStack(spacing: 4) {
				Text(gameName)
					.font(.system(size: fontSize, weight: .heavy, design: fontDesign))
					.foregroundStyle(.white)
				if let tag = data.tagLine, !tag.isEmpty {
					Text("#\(tag)")
						.font(.system(size: fontSize, weight: .medium, design: fontDesign))
						.foregroundStyle(.white.opacity(Double(0.5)))
				}
			}
			.lineLimit(1)
			.minimumScaleFactor(0.75)
		} else {
			Text("VALORANT Player")
				.font(.system(size: fontSize - 1, weight: .heavy, design: fontDesign))
				.foregroundStyle(.white)
		}
	}
	
	// MARK: - Reorderable Blocks
	
	@ViewBuilder
	private func blockView(for block: ProfileStudioBlock, inNarrowColumn: Bool = false) -> some View {
		switch block {
		case .badges:
			if !design.badges.isEmpty { badgesStrip }
		case .ranks:
			if design.showCurrentRank || design.showPeakRank || design.showTargetRank {
				ranksSection(stackVertically: inNarrowColumn)
			}
		case .agent:
			if design.showFavoriteAgent, let agentName = data.favoriteAgentName {
				switch design.agentStyle {
				case .encyclopedia, .brightPortrait, .encyclopediaGradient:
					encyclopediaAgentHero(
						name: agentName,
						role: data.favoriteAgentRole,
						style: design.agentStyle,
						inNarrowColumn: inNarrowColumn
					)
				case .compact:
					compactAgentBlock(name: agentName, role: data.favoriteAgentRole)
				}
			}
		case .skins:
			if design.skinMode == .single, let skinName = data.favoriteSkinName {
				skinBlock(label: "FAVORITE SKIN", name: skinName, image: skinImage, height: 38, showBuddy: true)
			} else if design.skinMode == .dual, (data.favoriteSkinName != nil || data.secondarySkinName != nil) {
				HStack(spacing: 10) {
					if let skinName = data.favoriteSkinName {
						skinBlock(label: "PRIMARY", name: skinName, image: skinImage, height: 30, showBuddy: true)
					}
					if let secName = data.secondarySkinName {
						skinBlock(label: "SECONDARY", name: secName, image: secondarySkinImage, height: 30, showBuddy: false)
					}
				}
				.fixedSize(horizontal: false, vertical: true)
			}
		case .buddy:
			if buddyImage != nil || buddyName != nil {
				buddyBlock
			}
		case .crosshair:
			if let crosshair {
				crosshairBlock(crosshair)
			}
		case .map:
			if let mapName {
				favoriteMapBlock(name: mapName)
			}
		case .performance:
			if design.showPerformance, let perf = data.rankedPerformance {
				performanceStrip(perf)
			}
		case .recentForm:
			if (design.showRecentForm && !(data.rankedPerformance?.recentWins.isEmpty ?? true)) || (design.showTopAgents && !topAgentImages.isEmpty) {
				formAndTopAgentsRow
			}
		case .stats:
			if design.showActStats || design.showCareerTotals {
				statsSection
			}
		case .currencies:
			if design.showCurrencies, let wallet {
				currenciesRow(wallet)
			}
		case .collection:
			if design.collectionMode == .summary, let collection {
				collectionSummaryStrip(collection)
			} else if design.collectionMode == .rarity, let collection {
				collectionRarityCard(collection)
			}
		}
	}
	
	private var buddyBlock: some View {
		HStack(spacing: 12) {
			if let buddyImage {
				Image(uiImage: buddyImage)
					.resizable()
					.scaledToFit()
					.frame(width: 34, height: 34)
			}
			VStack(alignment: .leading, spacing: 2) {
				Text("GUN BUDDY")
					.font(.system(size: 8, weight: .bold, design: fontDesign))
					.tracking(0.8)
					.foregroundStyle(.white.opacity(Double(0.45)))
				if let buddyName {
					Text(buddyName)
						.font(.system(size: 13.5, weight: .bold, design: fontDesign))
						.foregroundStyle(.white)
						.lineLimit(1)
						.minimumScaleFactor(0.7)
				}
			}
			Spacer()
		}
		.padding(.horizontal, 12)
		.padding(.vertical, 9)
		.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
	}
	
	private func collectionSummaryStrip(_ summary: CollectionCardSummary) -> some View {
		HStack(spacing: 0) {
			statCol("\(summary.totalSkins)", "SKINS")
			Divider().frame(height: 24).overlay(.white.opacity(Double(0.1)))
			statCol("\(summary.agentsCount)", "AGENTS")
			Divider().frame(height: 24).overlay(.white.opacity(Double(0.1)))
			statCol("\(summary.cardsCount)", "CARDS")
			Divider().frame(height: 24).overlay(.white.opacity(Double(0.1)))
			statCol("\(summary.spraysCount)", "SPRAYS")
		}
		.padding(.vertical, 10)
		.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
	}
	
	private func collectionRarityCard(_ summary: CollectionCardSummary) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			HStack {
				Text("SKIN COLLECTION")
					.font(.system(size: 8.5, weight: .bold, design: fontDesign))
					.tracking(0.8)
					.foregroundStyle(.white.opacity(Double(0.45)))
				Spacer()
				Text("\(summary.totalSkins) Total")
					.font(.system(size: 10.5, weight: .bold, design: fontDesign))
					.foregroundStyle(.white.opacity(Double(0.7)))
			}
			
			HStack(spacing: 6) {
				ForEach(SkinRarityTier.allCases) { tier in
					let count = summary.countsByTier[tier, default: 0]
					VStack(spacing: 2) {
						Text("\(count)")
							.font(.system(size: 14, weight: .bold, design: fontDesign))
							.monospacedDigit()
							.foregroundStyle(tier.accentColor)
						Text(tier.title)
							.font(.system(size: 7.5, weight: .bold, design: fontDesign))
							.foregroundStyle(.white.opacity(Double(0.5)))
							.lineLimit(1)
							.minimumScaleFactor(0.7)
					}
					.frame(maxWidth: .infinity)
				}
			}
		}
		.padding(.horizontal, 12)
		.padding(.vertical, 12)
		.frame(maxWidth: .infinity)
		.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
	}
	
	private func rankIconView(_ image: UIImage?, fallback: String, size: CGFloat) -> some View {
		Group {
			if let image {
				Image(uiImage: image).resizable().scaledToFit()
			} else {
				Image(systemName: fallback).font(.system(size: size * 0.62)).foregroundStyle(badgeIconColor)
			}
		}
		.frame(width: size, height: size)
	}
	
	// MARK: - Block Implementations
	
	private var badgesStrip: some View {
		StudioFlowLayout(spacing: 6) {
			ForEach(design.badges.prefix(4)) { badge in
				let c = Color(rgbaHex: badge.hexColor) ?? .white
				HStack(spacing: 5) {
					Image(systemName: badge.icon)
						.font(.system(size: 9.5, weight: .bold))
						.foregroundStyle(c)
					Text(badge.text)
						.font(.system(size: 10.5, weight: .bold, design: fontDesign))
						.foregroundStyle(.white)
						.lineLimit(1)
						.minimumScaleFactor(0.75)
				}
				.padding(.horizontal, 9)
				.padding(.vertical, 5)
				.background(c.opacity(Double(0.16)), in: Capsule())
				.overlay(Capsule().stroke(c.opacity(Double(0.45)), lineWidth: 1))
			}
		}
		.frame(maxWidth: .infinity, alignment: design.layoutMode == .centered ? .center : .leading)
	}
	
	@ViewBuilder
	private func ranksSection(stackVertically: Bool) -> some View {
		let tiles: [(String, String, Color, UIImage?, String, Int?)] = {
			var list: [(String, String, Color, UIImage?, String, Int?)] = []
			if design.showCurrentRank {
				list.append(("CURRENT", data.currentRankName, data.currentRankColor, currentRankImage, "chart.xyaxis.line", data.currentRR))
			}
			if design.showPeakRank {
				list.append(("PEAK", data.peakRankName, data.peakRankColor, peakRankImage, "medal.fill", nil))
			}
			if design.showTargetRank {
				list.append(("TARGET", data.targetRankName, data.targetRankColor, targetRankImage, "target", nil))
			}
			return list
		}()
		
		if stackVertically {
			VStack(spacing: 7) {
				ForEach(Array(tiles.enumerated()), id: \.offset) { _, tile in
					rankMiniTile(tile)
				}
			}
		} else if tiles.count == 2 {
			HStack(spacing: 10) {
				rankMiniTile(tiles[0])
				rankMiniTile(tiles[1])
			}
			.fixedSize(horizontal: false, vertical: true)
		} else if tiles.count == 3 {
			VStack(spacing: 10) {
				HStack(spacing: 10) {
					rankMiniTile(tiles[0])
					rankMiniTile(tiles[1])
				}
				.fixedSize(horizontal: false, vertical: true)
				rankMiniTile(tiles[2])
			}
		} else if let only = tiles.first {
			rankMiniTile(only)
		}
	}
	
	private func rankMiniTile(_ info: (label: String, name: String, color: Color, image: UIImage?, fallback: String, rr: Int?)) -> some View {
		HStack(spacing: 8) {
			Group {
				if let img = info.image {
					Image(uiImage: img).resizable().scaledToFit()
				} else {
					Image(systemName: info.fallback).font(.system(size: 16)).foregroundStyle(badgeIconColor)
				}
			}
			.frame(width: 26, height: 26)
			
			VStack(alignment: .leading, spacing: 2) {
				Text(info.label)
					.font(.system(size: 8.5, weight: .bold, design: fontDesign))
					.tracking(0.8)
					.foregroundStyle(.white.opacity(Double(0.45)))
					.lineLimit(1)
					.minimumScaleFactor(0.6)
				Text(info.name)
					.font(.system(size: 13.5, weight: .bold, design: fontDesign))
					.foregroundStyle(info.color)
					.lineLimit(1)
					.minimumScaleFactor(0.55)
				if let rr = info.rr {
					VStack(alignment: .leading, spacing: 3) {
						Text("\(rr) RR")
							.font(.system(size: 10.5, weight: .semibold, design: fontDesign))
							.monospacedDigit()
							.foregroundStyle(.white.opacity(Double(0.65)))
							.lineLimit(1)
							.minimumScaleFactor(0.7)
						ZStack(alignment: .leading) {
							Capsule()
								.fill(.white.opacity(Double(0.12)))
							HorizontalFillCapsuleShape(
								fraction: Double(min(max(rr, 0), 100)) / Double(100),
								minWidth: 4
							)
							.fill(info.color)
						}
						.frame(height: 3.5)
					}
				}
			}
			Spacer(minLength: 0)
		}
		.padding(.horizontal, 10)
		.padding(.vertical, 8)
		.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
		.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
	}
	
	private func encyclopediaAgentHero(
		name: String,
		role: String?,
		height: CGFloat = 118,
		style: ProfileStudioAgentStyle = .encyclopedia,
		inNarrowColumn: Bool = false
	) -> some View {
		let isBright = style == .brightPortrait
		let isAgentGradient = style == .encyclopediaGradient
		let useLightTextChrome = isBright || isAgentGradient
		
		return ZStack(alignment: .bottomLeading) {
			if isAgentGradient {
				if !agentGradientColors.isEmpty {
					LinearGradient(
						stops: zip(agentGradientColors, [0, 0.4, 0.8, 1]).map(Gradient.Stop.init),
						startPoint: .top,
						endPoint: .bottom
					)
				} else {
					LinearGradient(
						colors: [agentGradientColor, agentGradientColor.opacity(Double(0.45))],
						startPoint: .top,
						endPoint: .bottom
					)
				}
			} else if isBright {
				LinearGradient(
					colors: [
						agentGradientColor.opacity(Double(0.82)),
						agentGradientColor.opacity(Double(0.44)),
						Color(red: 0.16, green: 0.18, blue: 0.28).opacity(Double(0.88))
					],
					startPoint: .topLeading,
					endPoint: .bottomTrailing
				)
				RadialGradient(
					colors: [.white.opacity(Double(0.28)), .clear],
					center: .trailing,
					startRadius: 5,
					endRadius: 130
				)
			} else {
				LinearGradient(
					colors: [agentGradientColor.opacity(Double(0.35)), Color.black.opacity(Double(0.55))],
					startPoint: .topLeading,
					endPoint: .bottomTrailing
				)
			}
			
			if let agentBackgroundImage {
				Color.clear
					.frame(height: height)
					.overlay(alignment: .trailing) {
						Image(uiImage: agentBackgroundImage)
							.resizable()
							.scaledToFit()
							.opacity(Double(useLightTextChrome ? 0.32 : 0.28))
					}
					.clipped()
			}
			
			if let agentFullPortrait {
				Color.clear
					.frame(height: height)
					.overlay(alignment: .trailing) {
						Image(uiImage: agentFullPortrait)
							.resizable()
							.scaledToFill()
							.frame(width: inNarrowColumn ? 116 : 150, height: height + 22, alignment: .top)
							.offset(x: 8, y: 12)
					}
					.clipped()
			}
			
			LinearGradient(
				colors: [
					isBright
						? agentGradientColor.opacity(Double(0.42))
						: (isAgentGradient ? Color.black.opacity(Double(0.42)) : Color.black.opacity(Double(0.75))),
					.clear
				],
				startPoint: .leading,
				endPoint: .trailing
			)
			
			VStack(alignment: .leading, spacing: 3) {
				Text("MAIN AGENT")
					.font(.system(size: 8.5, weight: .bold, design: fontDesign))
					.tracking(1.0)
					.foregroundStyle(.white.opacity(Double(useLightTextChrome ? 0.85 : 0.60)))
					.lineLimit(1)
					.minimumScaleFactor(0.7)
				Text(name.uppercased())
					.font(.system(size: inNarrowColumn ? 18 : 20, weight: .black, design: fontDesign))
					.foregroundStyle(.white)
					.lineLimit(1)
					.minimumScaleFactor(0.65)
					.shadow(color: .black.opacity(Double(useLightTextChrome ? 0.45 : 0.0)), radius: 4, y: 1)
				if let role {
					Text(role)
						.font(.system(size: 11, weight: .semibold, design: fontDesign))
						.foregroundStyle(useLightTextChrome ? .white.opacity(Double(0.92)) : agentGradientColor)
						.lineLimit(1)
						.minimumScaleFactor(0.7)
				}
			}
			.padding(inNarrowColumn ? 11 : 14)
		}
		.frame(height: height)
		.clipShape(RoundedRectangle(cornerRadius: tileCornerRadius, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: tileCornerRadius, style: .continuous)
				.stroke(agentGradientColor.opacity(Double(useLightTextChrome ? 0.65 : 0.35)), lineWidth: useLightTextChrome ? 1.2 : 1)
		}
	}
	
	private func compactAgentBlock(name: String, role: String?) -> some View {
		HStack(spacing: 10) {
			Color.clear
				.frame(width: 34, height: 34)
				.overlay {
					if let agentImage { Image(uiImage: agentImage).resizable().scaledToFill() }
				}
				.background(Color.white.opacity(Double(0.06)), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
				.clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
			
			VStack(alignment: .leading, spacing: 1) {
				Text("MAIN AGENT")
					.font(.system(size: 8, weight: .bold, design: fontDesign))
					.tracking(0.8)
					.foregroundStyle(.white.opacity(Double(0.45)))
					.lineLimit(1)
				Text(name)
					.font(.system(size: 13.5, weight: .bold, design: fontDesign))
					.foregroundStyle(.white)
					.lineLimit(1)
					.minimumScaleFactor(0.7)
			}
			Spacer(minLength: 4)
			if let role {
				Text(role)
					.font(.system(size: 11, weight: .medium, design: fontDesign))
					.foregroundStyle(.white.opacity(Double(0.55)))
					.lineLimit(1)
					.minimumScaleFactor(0.7)
			}
		}
		.padding(.horizontal, 12)
		.padding(.vertical, 9)
		.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
	}
	
	private func skinBlock(label: String, name: String, image: UIImage?, height: CGFloat, showBuddy: Bool) -> some View {
		VStack(alignment: .leading, spacing: 5) {
			HStack {
				Text(label)
					.font(.system(size: 8, weight: .bold, design: fontDesign))
					.tracking(0.8)
					.foregroundStyle(.white.opacity(Double(0.45)))
				Spacer()
				if showBuddy, let buddyImage {
					Image(uiImage: buddyImage)
						.resizable()
						.scaledToFit()
						.frame(width: 18, height: 18)
				}
			}
			if let image {
				Color.clear
					.frame(height: height)
					.overlay { Image(uiImage: image).resizable().scaledToFit() }
					.clipped()
			}
			Text(name)
				.font(.system(size: 12, weight: .bold, design: fontDesign))
				.foregroundStyle(.white)
				.lineLimit(1)
				.minimumScaleFactor(0.7)
		}
		.padding(.horizontal, 11)
		.padding(.vertical, 8)
		.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
		.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
	}
	
	private func crosshairBlock(_ profile: CrosshairProfile) -> some View {
		HStack(spacing: 12) {
			CrosshairCanvasView(layer: profile.primary, scale: 1.8)
				.frame(width: 44, height: 44)
				.background(Color.black.opacity(Double(0.45)), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
				.overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(.white.opacity(Double(0.10)), lineWidth: 1))
			
			VStack(alignment: .leading, spacing: 2) {
				Text("CROSSHAIR")
					.font(.system(size: 8, weight: .bold, design: fontDesign))
					.tracking(0.8)
					.foregroundStyle(.white.opacity(Double(0.45)))
				Text(profile.name)
					.font(.system(size: 13.5, weight: .bold, design: fontDesign))
					.foregroundStyle(.white)
					.lineLimit(1)
					.minimumScaleFactor(0.7)
				if design.showCrosshairCode && !profile.shareCode.isEmpty {
					Text(profile.shareCode)
						.font(.system(size: 9.5, weight: .medium, design: .monospaced))
						.foregroundStyle(.white.opacity(Double(0.55)))
						.lineLimit(1)
						.truncationMode(.middle)
				}
			}
			Spacer()
			Image(systemName: "scope")
				.font(.caption)
				.foregroundStyle(.white.opacity(Double(0.35)))
		}
		.padding(.horizontal, 12)
		.padding(.vertical, 8)
		.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
	}
	
	private func favoriteMapBlock(name: String, height: CGFloat = 46) -> some View {
		ZStack(alignment: .leading) {
			if let mapImage {
				Color.clear
					.frame(height: height)
					.overlay { Image(uiImage: mapImage).resizable().scaledToFill() }
					.clipped()
					.opacity(Double(0.45))
			}
			LinearGradient(colors: [Color.black.opacity(Double(0.78)), .clear], startPoint: .leading, endPoint: .trailing)
			HStack {
				VStack(alignment: .leading, spacing: 1) {
					Text("FAVORITE MAP")
						.font(.system(size: 8, weight: .bold, design: fontDesign))
						.tracking(0.8)
						.foregroundStyle(.white.opacity(Double(0.55)))
					Text(name)
						.font(.system(size: 14, weight: .bold, design: fontDesign))
						.foregroundStyle(.white)
						.lineLimit(1)
						.minimumScaleFactor(0.7)
				}
				Spacer()
				Image(systemName: "map.fill")
					.font(.caption)
					.foregroundStyle(.white.opacity(Double(0.55)))
			}
			.padding(.horizontal, 12)
		}
		.frame(height: height)
		.clipShape(RoundedRectangle(cornerRadius: tileCornerRadius, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: tileCornerRadius, style: .continuous)
				.stroke(.white.opacity(Double(0.10)), lineWidth: 1)
		}
	}
	
	private func performanceStrip(_ perf: ProfileRankedPerformance) -> some View {
		HStack(spacing: 0) {
			statCol(String(format: "%.2f", perf.kdRatio), "K/D")
			Divider().frame(height: 24).overlay(.white.opacity(Double(0.1)))
			statCol("\(perf.hsPercent)%", "HS %")
			Divider().frame(height: 24).overlay(.white.opacity(Double(0.1)))
			statCol("\(perf.acs)", "AVG ACS")
		}
		.padding(.vertical, 10)
		.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
	}
	
	private var formAndTopAgentsRow: some View {
		HStack(spacing: 10) {
			if design.showRecentForm, let wins = data.rankedPerformance?.recentWins, !wins.isEmpty {
				VStack(alignment: .leading, spacing: 6) {
					Text("RECENT FORM")
						.font(.system(size: 8, weight: .bold, design: fontDesign))
						.tracking(0.8)
						.foregroundStyle(.white.opacity(Double(0.45)))
					HStack(spacing: 4) {
						ForEach(Array(wins.suffix(5).enumerated()), id: \.offset) { _, won in
							Text(won ? "W" : "L")
								.font(.system(size: 9.5, weight: .heavy, design: fontDesign))
								.foregroundStyle(.white)
								.frame(width: 20, height: 20)
								.background((won ? Color.valorantPositive : Color.valorantRed).opacity(Double(0.85)), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
						}
					}
				}
				.padding(10)
				.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
				.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
			}
			
			if design.showTopAgents && !topAgentImages.isEmpty {
				VStack(alignment: .leading, spacing: 6) {
					Text("TOP AGENTS")
						.font(.system(size: 8, weight: .bold, design: fontDesign))
						.tracking(0.8)
						.foregroundStyle(.white.opacity(Double(0.45)))
					HStack(spacing: 6) {
						ForEach(Array(topAgentImages.prefix(3).enumerated()), id: \.offset) { _, item in
							Image(uiImage: item.1)
								.resizable()
								.scaledToFill()
								.frame(width: 24, height: 24)
								.background(Color.white.opacity(Double(0.06)), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
								.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
						}
					}
				}
				.padding(10)
				.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
				.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
			}
		}
		.fixedSize(horizontal: false, vertical: true)
	}
	
	private var statsSection: some View {
		HStack(spacing: 0) {
			if design.showActStats {
				statCol("\(data.displayGames)", "ACT GAMES")
				Divider().frame(height: 24).overlay(.white.opacity(Double(0.1)))
				statCol("\(data.displayWinRatePercent)%", "ACT WR")
			}
			if design.showActStats && design.showCareerTotals {
				Divider().frame(height: 24).overlay(.white.opacity(Double(0.1)))
			}
			if design.showCareerTotals {
				statCol("\(data.lifetimeWins)", "CAREER WINS")
				Divider().frame(height: 24).overlay(.white.opacity(Double(0.1)))
				statCol("\(data.lifetimeWinRatePercent)%", "CAREER WR")
			}
		}
		.padding(.vertical, 10)
		.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
	}
	
	@ViewBuilder
	private func currenciesRow(_ wallet: StoreWallet) -> some View {
		let items: [(String, Int, UIImage?)] = {
			var res: [(String, Int, UIImage?)] = []
			if design.showVP { res.append(("VP", wallet[.valorantPoints], vpIcon)) }
			if design.showRP { res.append(("RP", wallet[.radianitePoints], rpIcon)) }
			if design.showKC { res.append(("KC", wallet[.kingdomCredits], kcIcon)) }
			return res
		}()
		
		if !items.isEmpty {
			HStack(spacing: 8) {
				ForEach(items, id: \.0) { item in
					HStack(spacing: 6) {
						if let img = item.2 {
							Image(uiImage: img)
								.resizable()
								.renderingMode(.template)
								.scaledToFit()
								.frame(width: 14, height: 14)
								.foregroundStyle(glowColor == .clear ? .white : glowColor)
						}
						Text(item.1.formatted())
							.font(.system(size: 12.5, weight: .bold, design: fontDesign))
							.monospacedDigit()
							.foregroundStyle(.white)
							.lineLimit(1)
							.minimumScaleFactor(0.65)
						Text(item.0)
							.font(.system(size: 9.5, weight: .semibold, design: fontDesign))
							.foregroundStyle(.white.opacity(Double(0.5)))
							.lineLimit(1)
					}
					.padding(.horizontal, 10)
					.padding(.vertical, 8)
					.frame(maxWidth: .infinity)
					.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
				}
			}
		}
	}
	
	@ViewBuilder
	private func collectionBlock(_ summary: CollectionCardSummary) -> some View {
		if design.collectionMode == .summary {
			HStack(spacing: 0) {
				statCol("\(summary.totalSkins)", "SKINS")
				Divider().frame(height: 24).overlay(.white.opacity(Double(0.1)))
				statCol("\(summary.agentsCount)", "AGENTS")
				Divider().frame(height: 24).overlay(.white.opacity(Double(0.1)))
				statCol("\(summary.cardsCount)", "CARDS")
				Divider().frame(height: 24).overlay(.white.opacity(Double(0.1)))
				statCol("\(summary.spraysCount)", "SPRAYS")
			}
			.padding(.vertical, 10)
			.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
		} else if design.collectionMode == .rarity {
			VStack(alignment: .leading, spacing: 6) {
				HStack {
					Text("SKIN COLLECTION")
						.font(.system(size: 8.5, weight: .bold, design: fontDesign))
						.tracking(0.8)
						.foregroundStyle(.white.opacity(Double(0.45)))
					Spacer()
					Text("\(summary.totalSkins) Total")
						.font(.system(size: 10.5, weight: .bold, design: fontDesign))
						.foregroundStyle(.white.opacity(Double(0.7)))
				}
				
				HStack(spacing: 6) {
					ForEach(SkinRarityTier.allCases) { tier in
						let count = summary.countsByTier[tier, default: 0]
						VStack(spacing: 2) {
							Text("\(count)")
								.font(.system(size: 13, weight: .bold, design: fontDesign))
								.monospacedDigit()
								.foregroundStyle(tier.accentColor)
							Text(tier.title)
								.font(.system(size: 7.5, weight: .bold, design: fontDesign))
								.foregroundStyle(.white.opacity(Double(0.5)))
								.lineLimit(1)
								.minimumScaleFactor(0.7)
						}
						.frame(maxWidth: .infinity)
					}
				}
			}
			.padding(.horizontal, 12)
			.padding(.vertical, 9)
			.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
		}
	}
	
	@ViewBuilder
	private var footerView: some View {
		switch design.footerStyle {
		case .full:
			ShareCardFooterRow()
		case .iconOnly:
			HStack {
				Spacer()
				ShareCardWatermarkBadge()
			}
		case .hidden:
			EmptyView()
		}
	}
	
	private func statCol(_ value: String, _ label: String) -> some View {
		VStack(spacing: 2) {
			Text(value)
				.font(.system(size: 15, weight: .bold, design: fontDesign))
				.monospacedDigit()
				.foregroundStyle(.white)
				.lineLimit(1)
				.minimumScaleFactor(0.7)
			Text(label)
				.font(.system(size: 8.5, weight: .semibold, design: fontDesign))
				.tracking(0.5)
				.foregroundStyle(.white.opacity(Double(0.45)))
				.lineLimit(1)
				.minimumScaleFactor(0.65)
		}
		.frame(maxWidth: .infinity)
	}
}

private struct StudioFlowLayout: Layout {
	var spacing: CGFloat = 6
	
	func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
		let maxWidth = proposal.width ?? .infinity
		var x: CGFloat = 0
		var y: CGFloat = 0
		var rowHeight: CGFloat = 0
		var usedWidth: CGFloat = 0
		
		for subview in subviews {
			let size = subview.sizeThatFits(.unspecified)
			if x > 0 && x + size.width > maxWidth {
				x = 0
				y += rowHeight + spacing
				rowHeight = 0
			}
			x += size.width + spacing
			usedWidth = max(usedWidth, x - spacing)
			rowHeight = max(rowHeight, size.height)
		}
		return CGSize(width: proposal.width ?? usedWidth, height: y + rowHeight)
	}
	
	func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
		var x = bounds.minX
		var y = bounds.minY
		var rowHeight: CGFloat = 0
		
		for subview in subviews {
			let size = subview.sizeThatFits(.unspecified)
			if x > bounds.minX && x + size.width > bounds.maxX {
				x = bounds.minX
				y += rowHeight + spacing
				rowHeight = 0
			}
			subview.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
			x += size.width + spacing
			rowHeight = max(rowHeight, size.height)
		}
	}
}

private struct StudioTileChrome: ViewModifier {
	let style: ProfileStudioTileStyle
	let radius: CGFloat
	
	func body(content: Content) -> some View {
		switch style {
		case .softRounded, .tacticalSharp:
			content
				.background(Color.white.opacity(Double(0.055)), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
				.overlay {
					RoundedRectangle(cornerRadius: radius, style: .continuous)
						.stroke(.white.opacity(Double(0.08)), lineWidth: 1)
				}
		case .outline:
			content
				.overlay {
					RoundedRectangle(cornerRadius: radius, style: .continuous)
						.stroke(.white.opacity(Double(0.18)), lineWidth: 1)
				}
		case .minimalist:
			content
				.background(Color.white.opacity(Double(0.03)), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
		}
	}
}
