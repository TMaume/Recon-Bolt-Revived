import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

// MARK: - Studio Editor View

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
		
		var localizedTitle: LocalizedStringKey {
			LocalizedStringKey(rawValue)
		}
		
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
	
	private struct EditorAssetCache {
		var playerCards: [PlayerCardInfo] = []
		var agents: [AgentInfo] = []
		var weapons: [WeaponInfo] = []
		var skinsByWeaponID: [Weapon.ID: [WeaponSkin]] = [:]
		var buddies: [BuddyInfo] = []
		var maps: [MapInfo] = []
		var ranks: [CompetitiveTier] = []
		
		static func build(assets: AssetCollection?, seasons: SeasonCollection.Accessor?) -> EditorAssetCache {
			let playerCards = assets?.playerCards.values.sorted { $0.displayName < $1.displayName } ?? []
			let agents = assets?.agents.values.filter(\.isPlayableCharacter).sorted { $0.displayName < $1.displayName } ?? []
			let allWeapons = assets.map { Array($0.weapons.values) } ?? []
			let orderedWeapons = Weapon.ID.orderInCollection.compactMap { assets?.weapons[$0] }
			let weapons = orderedWeapons.isEmpty ? allWeapons.sorted { $0.displayName < $1.displayName } : orderedWeapons
			var skinsByWeaponID: [Weapon.ID: [WeaponSkin]] = Dictionary(minimumCapacity: weapons.count)
			for weapon in weapons {
				skinsByWeaponID[weapon.id] = weapon.skins
					.filter { !$0.displayName.lowercased().contains("random") }
					.sorted { $0.displayName < $1.displayName }
			}
			let buddies = assets?.buddies.values.sorted { $0.displayName < $1.displayName } ?? []
			let maps = assets?.maps.values.sorted { $0.displayName < $1.displayName } ?? []
			let ranks = (seasons?.currentTiers()?.tiers.values.filter { $0.number >= 3 } ?? [])
				.sorted { $0.number < $1.number }
			return EditorAssetCache(
				playerCards: playerCards,
				agents: agents,
				weapons: weapons,
				skinsByWeaponID: skinsByWeaponID,
				buddies: buddies,
				maps: maps,
				ranks: ranks
			)
		}
	}
	
	@State private var assetCache = EditorAssetCache()
	
	private var assetCacheKey: String {
		"\(assets?.version.riotClientVersion ?? "")|\(seasons?.currentAct()?.id.description ?? "")"
	}
	
	private var availablePlayerCards: [PlayerCardInfo] {
		assetCache.playerCards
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
		assetCache.agents
	}
	
	private var selectedAgent: AgentInfo? {
		if !design.favoriteAgentRawID.isEmpty,
		   let agent = availableAgents.first(where: { $0.id.description == design.favoriteAgentRawID }) {
			return agent
		}
		return availableAgents.first
	}
	
	private var availableWeapons: [WeaponInfo] {
		assetCache.weapons
	}
	
	private func resolveWeapon(rawID: String, fallback: Weapon.ID) -> WeaponInfo? {
		if !rawID.isEmpty, let w = availableWeapons.first(where: { $0.id.description == rawID }) {
			return w
		}
		return assets?.weapons[fallback] ?? availableWeapons.first
	}
	
	private func skins(for weapon: WeaponInfo?) -> [WeaponSkin] {
		guard let weapon else { return [] }
		return assetCache.skinsByWeaponID[weapon.id] ?? []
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
		assetCache.buddies
	}
	
	private var selectedBuddy: BuddyInfo? {
		guard !design.favoriteBuddyRawID.isEmpty else { return nil }
		return availableBuddies.first(where: { $0.id.description == design.favoriteBuddyRawID })
	}
	
	private var availableMaps: [MapInfo] {
		assetCache.maps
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
		assetCache.ranks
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
								Text(tab.localizedTitle)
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
		.task(id: assetCacheKey) {
			assetCache = EditorAssetCache.build(assets: assets, seasons: seasons)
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
					ForEach(ProfileStudioRatio.allCases) { r in Text(r.localizedTitle).tag(r) }
				}
				SettingsRowDivider(leadingInset: 16)
				menuPickerRow("Layout", selection: $design.layoutMode) {
					ForEach(ProfileStudioLayoutMode.allCases) { l in Text(l.localizedTitle).tag(l) }
				}
				SettingsRowDivider(leadingInset: 16)
				menuPickerRow("Tile Style", selection: $design.tileStyle) {
					ForEach(ProfileStudioTileStyle.allCases) { t in Text(t.localizedTitle).tag(t) }
				}
				SettingsRowDivider(leadingInset: 16)
				menuPickerRow("Footer", selection: $design.footerStyle) {
					ForEach(ProfileStudioFooterStyle.allCases) { f in Text(f.localizedTitle).tag(f) }
				}
			}
			
		case .theme:
			VStack(spacing: 12) {
				SettingsCard {
					menuPickerRow("Background", selection: $design.cardTheme) {
						ForEach(ProfileStudioTheme.allCases) { t in Text(t.localizedTitle).tag(t) }
					}
					SettingsRowDivider(leadingInset: 16)
					menuPickerRow("Glow", selection: $design.glowMode) {
						ForEach(ProfileStudioGlowMode.allCases) { g in Text(g.localizedTitle).tag(g) }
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
						ForEach(ProfileStudioBorderStyle.allCases) { b in Text(b.localizedTitle).tag(b) }
					}
					SettingsRowDivider(leadingInset: 16)
					menuPickerRow("Typography", selection: $design.typography) {
						ForEach(ProfileStudioTypography.allCases) { typo in Text(typo.localizedTitle).tag(typo) }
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
										editingBadgeID != nil
											? String(localized: "Update Badge")
											: String(localized: "Add Badge (\(design.badges.count)/4)"),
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
							ForEach(ProfileStudioAgentStyle.allCases) { s in Text(s.localizedTitle).tag(s) }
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
						ForEach(ProfileStudioSkinMode.allCases) { mode in Text(mode.localizedTitle).tag(mode) }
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
						ForEach(ProfileStudioCollectionMode.allCases) { m in Text(m.localizedTitle).tag(m) }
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
							Text(block.localizedTitle)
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

// MARK: - Studio Layout Helpers

struct StudioFlowLayout: Layout {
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

struct StudioTileChrome: ViewModifier {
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
