import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct ProfileStudioEditorView: View {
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
	@Environment(\.appAccent) private var appAccent
	
	enum StudioDockTab: String, CaseIterable, Identifiable {
		case style = "Style"
		case identity = "Identity"
		case loadout = "Loadout"
		case stats = "Stats"
		
		var id: String { rawValue }
		var localizedTitle: String {
			switch self {
			case .style: return String(localized: "Style")
			case .identity: return String(localized: "Identity")
			case .loadout: return String(localized: "Loadout")
			case .stats: return String(localized: "Stats")
			}
		}
	}
	
	@State private var activeDockTab: StudioDockTab = .style
	@State private var activePickerSheet: StudioInspectorPickerSheet?
	@State private var rankedPerformance: ProfileRankedPerformance?
	@State private var wallet: StoreWallet?
	@State private var inventory: Inventory?
	@State private var cachedCollectionSummary: CollectionCardSummary?
	@State private var preloadedImages: [AssetImage: UIImage] = [:]
	@State private var renderedImage: UIImage?
	@State private var isPreparing = true
	@State private var didCopyImage = false
	@State private var isSlidingBackdrop = false
	@State private var isShowingFullPreview = false
	@State private var thumbnailSaveTask: Task<Void, Never>?
	@State private var assetCache = ProfileStudioAssetCache()
	@State private var assetCacheRevision = 0
	@State private var preloadedImagesRevision = 0
	@State private var measuredCanvasHeight: CGFloat = 480
	@AppStorage("AppSettings.customAccentColor") private var customAccentColorComponents = ""
	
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
	
	private var assetCacheKey: String {
		"\(assets?.version.riotClientVersion ?? "")|\(seasons?.currentAct()?.id.description ?? "")"
	}
	
	private var selectedPlayerCard: PlayerCardInfo? {
		if !design.customCardRawID.isEmpty, let custom = assetCache.cardsByRawID[design.customCardRawID] {
			return custom
		}
		return (identity?.cardID).flatMap { assets?.playerCards[$0] }
	}
	
	private var titleText: String? {
		(identity?.titleID).flatMap { assets?.playerTitles[$0]?.titleText }
	}
	
	private var selectedAgent: AgentInfo? {
		if !design.favoriteAgentRawID.isEmpty, let agent = assetCache.agentsByRawID[design.favoriteAgentRawID] {
			return agent
		}
		return assetCache.agents.first
	}
	
	private func resolveWeapon(rawID: String, fallback: Weapon.ID) -> WeaponInfo? {
		if !rawID.isEmpty, let weapon = assetCache.weaponsByRawID[rawID] { return weapon }
		return assets?.weapons[fallback] ?? assetCache.weapons.first
	}
	
	private func skins(for weapon: WeaponInfo?) -> [WeaponSkin] {
		guard let weapon else { return [] }
		return assetCache.skinsByWeaponID[weapon.id] ?? []
	}
	
	private func resolveSkin(rawID: String, weapon: WeaponInfo?) -> WeaponSkin? {
		if !rawID.isEmpty, let skin = assetCache.skinsByRawID[rawID] { return skin }
		let list = skins(for: weapon)
		if let defaultID = weapon?.defaultSkinID, let base = list.first(where: { $0.id == defaultID }) {
			return base
		}
		return list.first
	}
	
	private var selectedWeapon: WeaponInfo? { resolveWeapon(rawID: design.favoriteWeaponRawID, fallback: .vandal) }
	private var selectedSkin: WeaponSkin? { resolveSkin(rawID: design.favoriteSkinRawID, weapon: selectedWeapon) }
	private var secondaryWeapon: WeaponInfo? { resolveWeapon(rawID: design.secondaryWeaponRawID, fallback: .melee) }
	private var selectedSecondarySkin: WeaponSkin? { resolveSkin(rawID: design.secondarySkinRawID, weapon: secondaryWeapon) }
	private var selectedBuddy: BuddyInfo? { design.favoriteBuddyRawID.isEmpty ? nil : assetCache.buddiesByRawID[design.favoriteBuddyRawID] }
	private var selectedMap: MapInfo? { design.favoriteMapRawID.isEmpty ? nil : assetCache.mapsByRawID[design.favoriteMapRawID] }
	
	private var selectedCrosshair: CrosshairProfile? {
		guard !design.savedCrosshairID.isEmpty else { return nil }
		return crosshairStore.savedCrosshairs.first(where: { $0.id.uuidString == design.savedCrosshairID })
	}
	
	private var selectedTargetTier: CompetitiveTier? {
		if design.targetRankNumber > 0, let tier = assetCache.ranksByNumber[design.targetRankNumber] {
			return tier
		}
		let currentAct = seasons?.currentAct()
		let currentNum = summary?.competitiveInfo?.inSeason(currentAct?.id)?.competitiveTier ?? 0
		if currentNum >= 3, let next = assetCache.ranks.first(where: { $0.number > currentNum }) {
			return next
		}
		return assetCache.ranks.last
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
	
	private var agentSignatureColor: Color {
		if let hexColor = selectedAgent?.backgroundGradientColors?.first?.wrappedValue {
			return hexColor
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
	
	private struct ImagePreloadKey: Equatable {
		let assetCacheRevision: Int
		let cardRawID: String
		let equippedCardID: PlayerCard.ID?
		let layoutMode: ProfileStudioLayoutMode
		let showBanner: Bool
		let agentRawID: String
		let showAgent: Bool
		let agentStyle: ProfileStudioAgentStyle
		let skinMode: ProfileStudioSkinMode
		let weaponRawID: String
		let skinRawID: String
		let secondaryWeaponRawID: String
		let secondarySkinRawID: String
		let buddyRawID: String
		let mapRawID: String
		let showRanks: Bool
		let targetRankNumber: Int
		let currentRankIcon: AssetImage?
		let peakRankIcon: AssetImage?
		let targetRankIcon: AssetImage?
		let showCurrencies: Bool
		let showTopAgents: Bool
		let topAgentIcons: [AssetImage]
		let assetVersion: String
	}
	
	private var imagePreloadKey: ImagePreloadKey {
		let data = profileData
		return ImagePreloadKey(
			assetCacheRevision: assetCacheRevision,
			cardRawID: design.customCardRawID,
			equippedCardID: identity?.cardID,
			layoutMode: design.layoutMode,
			showBanner: design.cardTheme == .blurredBanner,
			agentRawID: design.favoriteAgentRawID,
			showAgent: design.showFavoriteAgent,
			agentStyle: design.agentStyle,
			skinMode: design.skinMode,
			weaponRawID: design.favoriteWeaponRawID,
			skinRawID: design.favoriteSkinRawID,
			secondaryWeaponRawID: design.secondaryWeaponRawID,
			secondarySkinRawID: design.secondarySkinRawID,
			buddyRawID: design.favoriteBuddyRawID,
			mapRawID: design.favoriteMapRawID,
			showRanks: design.showCurrentRank || design.showPeakRank || design.showTargetRank,
			targetRankNumber: design.targetRankNumber,
			currentRankIcon: data.currentRankIcon,
			peakRankIcon: data.peakRankIcon,
			targetRankIcon: data.targetRankIcon,
			showCurrencies: design.showCurrencies && (design.showVP || design.showRP || design.showKC),
			showTopAgents: design.showTopAgents,
			topAgentIcons: data.topRankedAgents.compactMap(\.icon),
			assetVersion: assets?.version.riotClientVersion ?? ""
		)
	}
	
	private struct RenderKey: Equatable {
		let design: ProfileStudioDesign
		let customAccentColorComponents: String
		let assetCacheRevision: Int
		let preloadedImagesRevision: Int
		let rankedMatchesCount: Int
		let hasWallet: Bool
		let collectionTotalSkins: Int
		let userName: String?
		let cardID: PlayerCard.ID?
		let isSlidingBackdrop: Bool
	}
	
	private var renderTrigger: RenderKey {
		RenderKey(
			design: design,
			customAccentColorComponents: customAccentColorComponents,
			assetCacheRevision: assetCacheRevision,
			preloadedImagesRevision: preloadedImagesRevision,
			rankedMatchesCount: rankedPerformance?.matchesCount ?? 0,
			hasWallet: wallet != nil,
			collectionTotalSkins: cachedCollectionSummary?.totalSkins ?? 0,
			userName: user?.gameName,
			cardID: identity?.cardID,
			isSlidingBackdrop: isSlidingBackdrop
		)
	}
	
	// MARK: - Body
	
	var body: some View {
		VStack(spacing: 0) {
			fitToStagePreview
			
			Divider().opacity(Double(0.28))
			
			ReconSegmentedBar(
				options: StudioDockTab.allCases,
				selection: $activeDockTab,
				label: \.localizedTitle
			)
			.padding(.horizontal, 16)
			.padding(.vertical, 10)
			.background(Color.groupedBackground)
			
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
				.padding(.horizontal, 16)
				.padding(.top, 4)
				.padding(.bottom, 20)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle(design.name)
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItemGroup(placement: .topBarTrailing) {
				Button {
					if renderedImage == nil {
						renderSnapshotNow()
					}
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
		.onChange(of: design) { newValue in onCommit(newValue) }
		.onDisappear {
			thumbnailSaveTask?.cancel()
			if let renderedImage {
				ProfileStudioThumbnailCache.shared.saveThumbnail(from: renderedImage, for: design.id)
			}
			onDisappearFlush()
		}
		.sheet(item: $activePickerSheet) { sheet in
			pickerSheetContent(for: sheet)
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
		.task(id: assetCacheKey) {
			let assetsSnap = assets
			let seasonsSnap = seasons
			let built = await Task.detached(priority: .userInitiated) {
				ProfileStudioAssetCache.build(assets: assetsSnap, seasons: seasonsSnap)
			}.value
			guard !Task.isCancelled else { return }
			assetCache = built
			assetCacheRevision &+= 1
		}
		.task(id: userID) {
			await loadCachedMatchPerformance()
		}
		.task(id: "\(inventory != nil)|\(assets?.version.riotClientVersion ?? "")") {
			guard let inventory, let assets else {
				cachedCollectionSummary = nil
				return
			}
			let summary = await Task.detached(priority: .userInitiated) {
				CollectionCardSummary.build(inventory: inventory, assets: assets)
			}.value
			guard !Task.isCancelled else { return }
			cachedCollectionSummary = summary
		}
		.valorantLoadTask(id: userID) { client in
			async let fetchedWallet = try? client.getStoreWallet()
			async let fetchedInventory = try? client.getInventory()
			let (loadedWallet, inv) = await (fetchedWallet, fetchedInventory)
			if let loadedWallet { wallet = loadedWallet }
			if let inv {
				inventory = inv
				favoritesManager.cacheInventory(inv, for: userID)
			}
		}
		.task(id: imagePreloadKey) {
			await preloadAssets()
		}
		.task(id: renderTrigger) {
			await scheduleSnapshotRender()
		}
	}
	
	// MARK: - Auto-Scaled Fit-to-Stage Preview
	
	private var fitToStagePreview: some View {
		let cardNaturalWidth: CGFloat = design.ratio == .story ? 360 : 370
		let naturalHeight = max(CGFloat(design.ratio == .story ? 640 : 420), measuredCanvasHeight)
		return GeometryReader { geo in
			let availW = max(120, geo.size.width - 32)
			let availH = max(120, geo.size.height - 20)
			let scale = min(CGFloat(1), min(availW / cardNaturalWidth, availH / naturalHeight))
			
			ZStack {
				canvasView(clipCorners: true)
					.frame(width: cardNaturalWidth)
					.background(
						GeometryReader { g in
							Color.clear.preference(key: StudioCanvasHeightKey.self, value: g.size.height)
						}
					)
					.scaleEffect(scale)
					.shadow(
						color: .black.opacity(Double(colorScheme == .dark ? 0.45 : 0.16)),
						radius: colorScheme == .dark ? 14 : 8,
						y: colorScheme == .dark ? 6 : 4
					)
			}
			.frame(width: geo.size.width, height: geo.size.height)
			.clipped()
			.contentShape(Rectangle())
			.onTapGesture { isShowingFullPreview = true }
		}
		.frame(height: 252)
		.clipped()
		.background(Color.groupedBackground)
		.onPreferenceChange(StudioCanvasHeightKey.self) { height in
			if height > 0 {
				measuredCanvasHeight = height
			}
		}
		.overlay(alignment: .bottomLeading) {
			Button {
				withAnimation(.spring(response: Double(0.25), dampingFraction: Double(0.84))) {
					design.ratio = (design.ratio == .story) ? .feed : .story
					measuredCanvasHeight = design.ratio == .story ? 640 : 480
				}
			} label: {
				HStack(spacing: 4) {
					Image(systemName: "aspectratio.fill")
					Text(design.ratio.localizedTitle)
				}
				.font(.caption2.weight(.bold))
				.foregroundStyle(.white)
				.padding(.horizontal, 10)
				.padding(.vertical, 5)
				.background(.black.opacity(Double(0.55)), in: Capsule())
			}
			.buttonStyle(.reconCardPress)
			.padding(10)
		}
		.overlay(alignment: .bottomTrailing) {
			Button {
				isShowingFullPreview = true
			} label: {
				Image(systemName: "arrow.up.left.and.arrow.down.right")
					.font(.caption2.weight(.bold))
					.foregroundStyle(.white)
					.frame(width: 28, height: 28)
					.background(.black.opacity(Double(0.55)), in: Circle())
			}
			.buttonStyle(.reconCardPress)
			.padding(10)
		}
	}
	
	// MARK: - Inspector & Pickers
	
	@ViewBuilder
	private var inspectorContent: some View {
		switch activeDockTab {
		case .style:
			StudioStylePanel(
				design: $design,
				isSlidingBackdrop: $isSlidingBackdrop,
				selectedAgent: selectedAgent,
				hasAgents: !assetCache.agents.isEmpty,
				onOpenAgentPicker: { activePickerSheet = .agent },
				onRandomize: randomizeTheme
			)
		case .identity:
			StudioIdentityPanel(
				design: $design,
				selectedPlayerCard: selectedPlayerCard,
				hasPlayerCards: !assetCache.playerCards.isEmpty,
				onOpenPlayerCardPicker: { activePickerSheet = .playerCard }
			)
		case .loadout:
			StudioLoadoutPanel(
				design: $design,
				availableWeapons: assetCache.weapons,
				selectedAgent: selectedAgent,
				selectedWeapon: selectedWeapon,
				selectedSkin: selectedSkin,
				secondaryWeapon: secondaryWeapon,
				selectedSecondarySkin: selectedSecondarySkin,
				selectedBuddy: selectedBuddy,
				selectedMap: selectedMap,
				savedCrosshairs: crosshairStore.savedCrosshairs,
				hasAgents: !assetCache.agents.isEmpty,
				hasMaps: !assetCache.maps.isEmpty,
				hasBuddies: !assetCache.buddies.isEmpty,
				onOpenPicker: { activePickerSheet = $0 }
			)
		case .stats:
			StudioStatsOrderPanel(
				design: $design,
				availableRanks: assetCache.ranks,
				selectedTargetTier: selectedTargetTier,
				activeBlocks: activeBlocksInOrder,
				onMoveBlock: moveActiveBlock
			)
		}
	}
	
	@ViewBuilder
	private func pickerSheetContent(for sheet: StudioInspectorPickerSheet) -> some View {
		switch sheet {
		case .playerCard:
			StudioPlayerCardPickerSheet(
				cards: assetCache.playerCards,
				selectedRawID: $design.customCardRawID,
				inventory: inventory
			)
		case .agent:
			StudioAgentPickerSheet(
				agents: assetCache.agents,
				selectedRawID: $design.favoriteAgentRawID
			)
		case .primarySkin:
			StudioWeaponSkinPickerSheet(
				title: "Primary Skin",
				skins: skins(for: selectedWeapon),
				selectedRawID: $design.favoriteSkinRawID,
				inventory: inventory
			)
		case .secondarySkin:
			StudioWeaponSkinPickerSheet(
				title: "Second Skin",
				skins: skins(for: secondaryWeapon),
				selectedRawID: $design.secondarySkinRawID,
				inventory: inventory
			)
		case .buddy:
			StudioBuddyPickerSheet(
				buddies: assetCache.buddies,
				selectedRawID: $design.favoriteBuddyRawID,
				inventory: inventory
			)
		case .map:
			StudioMapPickerSheet(
				maps: assetCache.maps,
				selectedRawID: $design.favoriteMapRawID
			)
		}
	}
	
	private func canvasView(clipCorners: Bool, data precomputedData: ProfileCardData? = nil) -> ProfileStudioCanvas {
		let data = precomputedData ?? profileData
		return ProfileStudioCanvas(
			design: design,
			data: data,
			collection: cachedCollectionSummary,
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
	
	private var activeBlocksInOrder: [ProfileStudioBlock] {
		ProfileStudioAssetCache.activeBlocks(
			design: design,
			hasAgent: selectedAgent != nil,
			hasBuddy: selectedBuddy != nil,
			hasCrosshair: selectedCrosshair != nil,
			hasMap: selectedMap != nil,
			rankedPerformance: rankedPerformance
		)
	}
	
	private func moveActiveBlock(_ block: ProfileStudioBlock, direction: Int) {
		var full = design.blockOrder + ProfileStudioBlock.allCases.filter { !design.blockOrder.contains($0) }
		let active = activeBlocksInOrder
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
}

private extension ProfileStudioEditorView {
	// MARK: - Off-Main Loading & Decoupled Rendering
	
	private func loadCachedMatchPerformance() async {
		guard let matchList = await LocalDataProvider.shared.matchListManager.cachedObject(for: userID) else { return }
		let details = await LocalDataProvider.shared.matchDetailsManager.cachedObjects(for: matchList.matches.prefix(40).map(\.id))
		guard !Task.isCancelled else { return }
		let uid = userID
		let matches = matchList.matches
		let assetsSnap = assets
		let built = await Task.detached(priority: .userInitiated) {
			ProfileRankedPerformance.build(userID: uid, matches: matches, details: details, assets: assetsSnap)
		}.value
		guard !Task.isCancelled else { return }
		rankedPerformance = built
	}
	
	private func preloadAssets() async {
		let targets = ProfileStudioAssetCache.snapshotTargets(for: .init(
			design: design,
			data: profileData,
			selectedCard: selectedPlayerCard,
			selectedAgent: selectedAgent,
			selectedBuddy: selectedBuddy,
			selectedMap: selectedMap,
			assets: assets
		))
		let loaded = await SnapshotImageLoader.preload(targets, using: imageManager, existing: preloadedImages)
		guard !Task.isCancelled else { return }
		preloadedImages = loaded
		preloadedImagesRevision &+= 1
	}
	
	private func scheduleSnapshotRender() async {
		guard !isSlidingBackdrop else { return }
		if renderedImage != nil {
			try? await Task.sleep(nanoseconds: 500_000_000)
			guard !Task.isCancelled else { return }
		} else {
			isPreparing = true
		}
		renderSnapshotNow()
	}
	
	@MainActor
	private func renderSnapshotNow() {
		let snapshot = canvasView(clipCorners: false)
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

private struct StudioCanvasHeightKey: PreferenceKey {
	static var defaultValue: CGFloat = 0
	static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
		value = max(value, nextValue())
	}
}
