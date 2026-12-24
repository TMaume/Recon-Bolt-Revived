import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

enum LoadoutShareCardKind: String, Identifiable {
	case profile
	case loadout
	case collection
	
	var id: String { rawValue }
}

enum SkinRarityTier: Int, CaseIterable, Identifiable {
	case ultra = 0
	case exclusive = 1
	case premium = 2
	case deluxe = 3
	case select = 4
	
	var id: Int { rawValue }
	
	var title: String {
		switch self {
		case .ultra: return String(localized: "ULTRA")
		case .exclusive: return String(localized: "EXCLUSIVE")
		case .premium: return String(localized: "PREMIUM")
		case .deluxe: return String(localized: "DELUXE")
		case .select: return String(localized: "SELECT")
		}
	}
	
	var accentColor: Color {
		switch self {
		case .ultra: return Color(red: 0.98, green: 0.80, blue: 0.28)
		case .exclusive: return Color(red: 0.96, green: 0.56, blue: 0.24)
		case .premium: return Color(red: 0.80, green: 0.42, blue: 0.78)
		case .deluxe: return Color(red: 0.14, green: 0.78, blue: 0.64)
		case .select: return Color(red: 0.36, green: 0.62, blue: 0.94)
		}
	}
	
	var tileTint: Color {
		switch self {
		case .ultra: return Color(red: 0.27, green: 0.22, blue: 0.10)
		case .exclusive: return Color(red: 0.28, green: 0.17, blue: 0.11)
		case .premium: return Color(red: 0.20, green: 0.14, blue: 0.24)
		case .deluxe: return Color(red: 0.10, green: 0.22, blue: 0.20)
		case .select: return Color(red: 0.13, green: 0.18, blue: 0.26)
		}
	}
	
	init?(contentTier: ContentTier) {
		let lower = contentTier.name.lowercased()
		if lower.contains("exclusive") {
			self = .exclusive
		} else if lower.contains("ultra") {
			self = .ultra
		} else if lower.contains("premium") {
			self = .premium
		} else if lower.contains("deluxe") {
			self = .deluxe
		} else if lower.contains("select") {
			self = .select
		} else {
			switch contentTier.rank {
			case 4: self = .ultra
			case 3: self = .exclusive
			case 2: self = .premium
			case 1: self = .deluxe
			case 0: self = .select
			default: return nil
			}
		}
	}
}

// MARK: - Share Loadout Card Sheet

struct ShareLoadoutCardSheet: View {
	let loadout: UpdatableLoadout
	let user: User?
	
	@Environment(\.imageManager) private var imageManager
	@Environment(\.assets) private var assets
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var scope: WeaponScope = .featured
	@State private var showRiotID = true
	@State private var showBuddies = true
	@State private var preloadedImages: [AssetImage: UIImage] = [:]
	@State private var renderedImage: UIImage?
	@State private var isPreparing = true
	@State private var didCopyImage = false
	@AppStorage("ShareCard.useDefaultAccentGlow") private var useDefaultGlow = false
	
	enum WeaponScope: String, CaseIterable, Identifiable {
		case featured = "Featured (6)"
		case all = "All Weapons"
		
		var id: String { rawValue }
		
		var localizedTitle: String {
			switch self {
			case .featured: return String(localized: "Featured (6)")
			case .all: return String(localized: "All Weapons")
			}
		}
	}
	
	private static let featuredWeaponIDs: [Weapon.ID] = [
		.vandal, .phantom, .melee, .operator, .frenzy, .sheriff
	]
	
	private var entries: [LoadoutShareWeaponEntry] {
		guard let assets else { return [] }
		let ids: [Weapon.ID]
		if scope == .featured {
			ids = Self.featuredWeaponIDs.filter { loadout.guns[$0] != nil }
		} else {
			let ordered = Self.featuredWeaponIDs + Weapon.ID.orderInCollection.filter { !Self.featuredWeaponIDs.contains($0) }
			ids = ordered.filter { loadout.guns[$0] != nil }
		}
		
		return ids.compactMap { gunID in
			guard let gun = loadout.guns[gunID],
			      let resolved = assets.resolveSkin(gun.skin.level)
			else { return nil }
			
			let chroma = resolved.chroma(gun.skin.chroma)
			let skinImage = chroma?.fullRender ?? chroma?.displayIcon ?? resolved.displayIcon
			let buddyImage = (showBuddies && gunID != .melee)
				? gun.buddy.flatMap { assets.buddies[$0.buddy]?.displayIcon }
				: nil
			let contentTier = resolved.skin.contentTierID.flatMap { assets.contentTiers[$0] }
			let tier = contentTier.flatMap(SkinRarityTier.init(contentTier:))
			
			return LoadoutShareWeaponEntry(
				id: gunID,
				skinName: resolved.skin.displayName,
				rarityTitle: tier?.title ?? String(localized: "STANDARD"),
				rarityIcon: contentTier?.displayIcon,
				accentColor: tier?.accentColor ?? Color(white: 0.62),
				tileTint: tier?.tileTint ?? Color(white: 0.16),
				skinImage: skinImage,
				buddyImage: buddyImage
			)
		}
	}
	
	private var cardSmallImage: AssetImage? {
		assets?.playerCards[loadout.identity.card]?.smallArt
	}
	
	private var titleText: String? {
		assets?.playerTitles[loadout.identity.title]?.titleText
	}
	
	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(spacing: 18) {
					LoadoutShareCardCanvas(
						gameName: showRiotID ? (user?.gameName ?? String(localized: "Player")) : nil,
						tagLine: showRiotID ? user?.tagLine : nil,
						titleText: titleText,
						cardImage: cardSmallImage.flatMap { preloadedImages[$0] },
						entries: entries,
						preloadedImages: preloadedImages,
						isCompactGrid: scope == .all
					)
					.frame(maxWidth: 380)
					.shadow(
						color: .black.opacity(colorScheme == .dark ? Double(0.45) : Double(0.16)),
						radius: colorScheme == .dark ? 20 : 12,
						y: colorScheme == .dark ? 10 : 6
					)
					
					controlsSection
					
					ShareCardDefaultGlowToggle(useDefaultGlow: $useDefaultGlow)
					
					ShareCardActionButtons(
						renderedImage: renderedImage,
						isPreparing: isPreparing,
						shareTitle: "Share Loadout Card",
						previewTitle: String(localized: "VALORANT Loadout"),
						didCopyImage: $didCopyImage
					)
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle("Share Loadout")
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
			}
			.task(id: renderTrigger) {
				await prepareAndRender()
			}
		}
	}
	
	private var renderTrigger: String {
		"\(scope.rawValue)-\(showRiotID)-\(showBuddies)-\(useDefaultGlow)"
	}
	
	private var controlsSection: some View {
		VStack(spacing: 12) {
			Picker("Weapons", selection: $scope) {
				ForEach(WeaponScope.allCases) { option in
					Text(option.localizedTitle).tag(option)
				}
			}
			.pickerStyle(.segmented)
			
			SettingsCard {
				Toggle("Show Riot ID", isOn: $showRiotID)
					.padding(.horizontal, 16)
					.padding(.vertical, 12)
				SettingsRowDivider(leadingInset: 16)
				Toggle("Show Buddies", isOn: $showBuddies)
					.padding(.horizontal, 16)
					.padding(.vertical, 12)
			}
		}
	}
	
	@MainActor
	private func prepareAndRender() async {
		if renderedImage != nil {
			try? await Task.sleep(nanoseconds: 160_000_000)
			guard !Task.isCancelled else { return }
		} else {
			isPreparing = true
		}
		var targets: [SnapshotImageTarget] = []
		if let cardSmallImage {
			targets.append(.init(asset: cardSmallImage, bucket: .icon))
		}
		for entry in entries {
			if let skin = entry.skinImage { targets.append(.init(asset: skin, bucket: .banner)) }
			if let buddy = entry.buddyImage { targets.append(.init(asset: buddy, bucket: .icon)) }
			if let rarityIcon = entry.rarityIcon { targets.append(.init(asset: rarityIcon, bucket: .icon)) }
		}
		
		let loaded = await SnapshotImageLoader.preload(targets, using: imageManager, existing: preloadedImages)
		guard !Task.isCancelled else { return }
		preloadedImages = loaded
		
		let snapshot = LoadoutShareCardCanvas(
			gameName: showRiotID ? (user?.gameName ?? "Player") : nil,
			tagLine: showRiotID ? user?.tagLine : nil,
			titleText: titleText,
			cardImage: cardSmallImage.flatMap { loaded[$0] },
			entries: entries,
			preloadedImages: loaded,
			isCompactGrid: scope == .all,
			clipCorners: false
		)
		
		await Task.yield()
		guard !Task.isCancelled else { return }
		
		renderedImage = ShareCardRenderer.render(snapshot)
		isPreparing = false
	}
}

private struct LoadoutShareWeaponEntry: Identifiable {
	let id: Weapon.ID
	let skinName: String
	let rarityTitle: String
	let rarityIcon: AssetImage?
	let accentColor: Color
	let tileTint: Color
	let skinImage: AssetImage?
	let buddyImage: AssetImage?
}

private struct LoadoutShareCardCanvas: View {
	let gameName: String?
	let tagLine: String?
	let titleText: String?
	let cardImage: UIImage?
	let entries: [LoadoutShareWeaponEntry]
	let preloadedImages: [AssetImage: UIImage]
	let isCompactGrid: Bool
	var clipCorners: Bool = true
	
	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			HStack(alignment: .top, spacing: 12) {
				VStack(alignment: .leading, spacing: 3) {
					Text("LOADOUT")
						.font(.system(size: 11, weight: .semibold))
						.tracking(1.2)
						.foregroundStyle(.white.opacity(Double(0.45)))
					
					if let gameName {
						HStack(spacing: 3) {
							Text(AppSettings.isStreamerModeEnabled ? "•••••" : gameName)
								.font(.system(size: 17, weight: .bold))
								.foregroundStyle(.white)
							
							if AppSettings.isStreamerModeEnabled {
								Text(verbatim: "#••••")
									.font(.system(size: 17, weight: .medium))
									.foregroundStyle(.white.opacity(Double(0.45)))
							} else if let tagLine, !tagLine.isEmpty {
								Text("#\(tagLine)")
									.font(.system(size: 17, weight: .medium))
									.foregroundStyle(.white.opacity(Double(0.45)))
							}
						}
						.lineLimit(1)
					} else {
						Text("VALORANT Agent Loadout")
							.font(.system(size: 16, weight: .bold))
							.foregroundStyle(.white)
					}
					
					if let titleText, !titleText.isEmpty {
						Text(titleText)
							.font(.system(size: 12, weight: .semibold))
							.foregroundStyle(Color(red: 0.90, green: 0.80, blue: 0.45))
							.lineLimit(1)
					}
				}
				
				Spacer()
				
				Group {
					if let cardImage {
						Image(uiImage: cardImage)
							.resizable()
							.scaledToFill()
					} else {
						ZStack {
							Color(red: 0.24, green: 0.26, blue: 0.27)
							Image(systemName: "person.fill")
								.font(.system(size: 22))
								.foregroundStyle(.white.opacity(Double(0.45)))
						}
					}
				}
				.frame(width: 52, height: 52)
				.clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
				.overlay {
					RoundedRectangle(cornerRadius: 12, style: .continuous)
						.stroke(.white.opacity(Double(0.12)), lineWidth: 1)
				}
			}
			
			let columns = isCompactGrid
				? [
					GridItem(.flexible(), spacing: 7),
					GridItem(.flexible(), spacing: 7),
					GridItem(.flexible(), spacing: 7),
				]
				: [
					GridItem(.flexible(), spacing: 8),
					GridItem(.flexible(), spacing: 8),
				]
			
			LazyVGrid(
				columns: columns,
				spacing: isCompactGrid ? 7 : 8
			) {
				ForEach(entries) { entry in
					weaponTile(entry)
				}
			}
			
			ShareCardFooterRow()
		}
		.padding(18)
		.background { ShareCardBackdrop() }
		.modifier(ShareCardChromeModifier(clipCorners: clipCorners))
	}
	
	private func weaponTile(_ entry: LoadoutShareWeaponEntry) -> some View {
		let artHeight: CGFloat = isCompactGrid ? 26 : 38
		return VStack(spacing: isCompactGrid ? 4 : 7) {
			HStack(spacing: 4) {
				if let buddyAsset = entry.buddyImage, let buddyUI = preloadedImages[buddyAsset] {
					Image(uiImage: buddyUI)
						.resizable()
						.scaledToFit()
						.frame(width: isCompactGrid ? 14 : 22, height: isCompactGrid ? 14 : 22)
				}
				
				if let skinAsset = entry.skinImage, let skinUI = preloadedImages[skinAsset] {
					Image(uiImage: skinUI)
						.resizable()
						.scaledToFit()
						.frame(maxWidth: .infinity, maxHeight: artHeight)
				} else {
					Image(systemName: "scope")
						.font(.system(size: isCompactGrid ? 14 : 20))
						.foregroundStyle(.white.opacity(Double(0.35)))
						.frame(maxWidth: .infinity, maxHeight: artHeight)
				}
			}
			.frame(height: artHeight)
			
			VStack(spacing: 2) {
				Text(entry.skinName)
					.font(.system(size: isCompactGrid ? 9.5 : 11.5, weight: .bold))
					.foregroundStyle(.white)
					.lineLimit(1)
					.minimumScaleFactor(0.7)
				
				HStack(spacing: 3) {
					if let rarityIcon = entry.rarityIcon, let rarityUI = preloadedImages[rarityIcon] {
						Image(uiImage: rarityUI)
							.resizable()
							.scaledToFit()
							.frame(width: 9, height: 9)
					}
					Text(entry.rarityTitle)
						.font(.system(size: isCompactGrid ? 7.5 : 8.5, weight: .bold))
						.tracking(isCompactGrid ? 0.4 : 0.8)
						.foregroundStyle(entry.accentColor)
						.lineLimit(1)
				}
			}
		}
		.padding(.horizontal, isCompactGrid ? 7 : 10)
		.padding(.vertical, isCompactGrid ? 8 : 12)
		.frame(maxWidth: .infinity)
		.background(entry.tileTint.opacity(Double(0.92)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: 14, style: .continuous)
				.strokeBorder(entry.accentColor.opacity(Double(0.38)), lineWidth: 1)
		}
	}
}

// MARK: - Share Collection Card Sheet

struct ShareCollectionCardSheet: View {
	let inventory: Inventory
	let user: User?
	
	@Environment(\.assets) private var assets
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var showRiotID = false
	@State private var renderedImage: UIImage?
	@State private var isPreparing = true
	@State private var didCopyImage = false
	@AppStorage("ShareCard.useDefaultAccentGlow") private var useDefaultGlow = false
	@State private var cachedSummary: CollectionCardSummary?
	
	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(spacing: 18) {
					if let summary = cachedSummary {
						CollectionShareCardCanvas(
							summary: summary,
							riotID: showRiotID ? user.map { "\($0.gameName) #\($0.tagLine)" } : nil
						)
						.frame(maxWidth: 380)
						.shadow(
							color: .black.opacity(Double(colorScheme == .dark ? 0.45 : 0.16)),
							radius: colorScheme == .dark ? 20 : 12,
							y: colorScheme == .dark ? 10 : 6
						)
					} else {
						ProgressView()
							.frame(maxWidth: 380, minHeight: 220)
							.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
					}
					
					SettingsCard {
						Toggle("Show Riot ID", isOn: $showRiotID)
							.padding(.horizontal, 16)
							.padding(.vertical, 12)
					}
					
					ShareCardDefaultGlowToggle(useDefaultGlow: $useDefaultGlow)
					
					ShareCardActionButtons(
						renderedImage: renderedImage,
						isPreparing: isPreparing,
						shareTitle: "Share Collection Card",
						previewTitle: String(localized: "VALORANT Collection"),
						didCopyImage: $didCopyImage
					)
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle("Share Collection")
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
			}
			.task(id: assets?.version) {
				let inv = inventory
				let assetsSnapshot = assets
				let worker = Task.detached(priority: .userInitiated) {
					CollectionCardSummary.build(inventory: inv, assets: assetsSnapshot)
				}
				let built = await withTaskCancellationHandler {
					await worker.value
				} onCancel: {
					worker.cancel()
				}
				guard !Task.isCancelled else { return }
				cachedSummary = built
			}
			.task(id: "\(showRiotID)-\(useDefaultGlow)-\(assets?.version.riotClientVersion ?? "")") {
				await renderSnapshot()
			}
		}
	}
	
	@MainActor
	private func renderSnapshot() async {
		renderedImage = nil
		isPreparing = true
		let resolvedSummary: CollectionCardSummary
		if let cachedSummary {
			resolvedSummary = cachedSummary
		} else {
			let inv = inventory
			let assetsSnapshot = assets
			let worker = Task.detached(priority: .userInitiated) {
				CollectionCardSummary.build(inventory: inv, assets: assetsSnapshot)
			}
			let built = await withTaskCancellationHandler {
				await worker.value
			} onCancel: {
				worker.cancel()
			}
			guard !Task.isCancelled else { return }
			cachedSummary = built
			resolvedSummary = built
		}
		let snapshot = CollectionShareCardCanvas(
			summary: resolvedSummary,
			riotID: showRiotID ? user.map { "\($0.gameName) #\($0.tagLine)" } : nil,
			clipCorners: false
		)
		
		await Task.yield()
		guard !Task.isCancelled else { return }
		
		renderedImage = ShareCardRenderer.render(snapshot)
		isPreparing = false
	}
}

struct CollectionCardSummary {
	var totalSkins: Int
	var countsByTier: [SkinRarityTier: Int]
	var agentsCount: Int
	var cardsCount: Int
	var spraysCount: Int
	var buddiesCount: Int
	
	var highlightTier: (tier: SkinRarityTier, count: Int)? {
		for tier in SkinRarityTier.allCases {
			let count = countsByTier[tier, default: 0]
			if count > 0 {
				return (tier, count)
			}
		}
		return nil
	}
	
	var maxTierCount: Int {
		max(1, countsByTier.values.max() ?? 1)
	}
	
	static func build(inventory: Inventory, assets: AssetCollection?) -> CollectionCardSummary {
		var counts: [SkinRarityTier: Int] = [:]
		if let assets {
			for weapon in assets.weapons.values {
				for skin in weapon.skins {
					guard skin.id != weapon.defaultSkinID, !skin.themeID.isFree else { continue }
					let ownsSkin = skin.levels.contains { inventory.owns($0.id) }
					guard ownsSkin else { continue }
					if let tierID = skin.contentTierID,
					   let contentTier = assets.contentTiers[tierID],
					   let rarity = SkinRarityTier(contentTier: contentTier) {
						counts[rarity, default: 0] += 1
					}
				}
			}
		}
		
		let total = counts.values.reduce(0, +)
		return CollectionCardSummary(
			totalSkins: total,
			countsByTier: counts,
			agentsCount: inventory.agents.count,
			cardsCount: inventory.cards.count,
			spraysCount: inventory.sprays.count,
			buddiesCount: inventory.buddies.count
		)
	}
}

private struct CollectionShareCardCanvas: View {
	let summary: CollectionCardSummary
	let riotID: String?
	var clipCorners: Bool = true
	
	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			HStack(alignment: .top) {
				VStack(alignment: .leading, spacing: 4) {
					HStack(spacing: 6) {
						Text("MY COLLECTION")
							.font(.system(size: 11, weight: .semibold))
							.tracking(1.2)
							.foregroundStyle(.white.opacity(Double(0.45)))
						
						if let riotID, !riotID.isEmpty {
							Text("· \(riotID)")
								.font(.system(size: 11, weight: .semibold))
								.foregroundStyle(.white.opacity(Double(0.65)))
								.lineLimit(1)
						}
					}
					
					Text("\(summary.totalSkins)")
						.font(.system(size: 48, weight: .heavy, design: .rounded))
						.monospacedDigit()
						.foregroundStyle(.white)
					
					Text("WEAPON SKINS")
						.font(.system(size: 11, weight: .bold))
						.tracking(1.0)
						.foregroundStyle(.white.opacity(Double(0.5)))
				}
				
				Spacer()
				
				if let highlight = summary.highlightTier {
					VStack(alignment: .trailing, spacing: 2) {
						Text("\(highlight.count)")
							.font(.system(size: 20, weight: .bold, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(.white)
						
						Text(highlight.tier.title)
							.font(.system(size: 9.5, weight: .bold))
							.tracking(0.8)
							.foregroundStyle(highlight.tier.accentColor)
					}
				}
			}
			
			VStack(alignment: .leading, spacing: 12) {
				Text("SKINS BY RARITY")
					.font(.system(size: 10.5, weight: .bold))
					.tracking(1.1)
					.foregroundStyle(.white.opacity(Double(0.45)))
				
				VStack(spacing: 11) {
					ForEach(SkinRarityTier.allCases) { tier in
						let count = summary.countsByTier[tier, default: 0]
						let fraction = Double(count) / Double(summary.maxTierCount)
						
						HStack(spacing: 10) {
							Circle()
								.fill(tier.accentColor)
								.frame(width: 7, height: 7)
							
							Text(tier.title)
								.font(.system(size: 11.5, weight: .semibold))
								.foregroundStyle(.white.opacity(Double(0.88)))
								.frame(width: 82, alignment: .leading)
							
							ZStack(alignment: .leading) {
								Capsule()
									.fill(.white.opacity(Double(0.08)))
								
								if count > 0 {
									HorizontalFillCapsuleShape(fraction: fraction, minWidth: 8)
										.fill(tier.accentColor)
								}
							}
							.frame(height: 6)
							
							Text("\(count)")
								.font(.system(size: 12, weight: .semibold, design: .rounded))
								.monospacedDigit()
								.foregroundStyle(.white.opacity(Double(0.78)))
								.frame(minWidth: 26, alignment: .trailing)
						}
					}
				}
			}
			.padding(16)
			.background(Color.white.opacity(Double(0.045)), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
			.overlay {
				RoundedRectangle(cornerRadius: 16, style: .continuous)
					.stroke(.white.opacity(Double(0.08)), lineWidth: 1)
			}
			
			HStack(spacing: 0) {
				summaryStatColumn(value: summary.agentsCount, label: "AGENTS")
				Divider().frame(height: 30).overlay(.white.opacity(Double(0.10)))
				summaryStatColumn(value: summary.cardsCount, label: "CARDS")
				Divider().frame(height: 30).overlay(.white.opacity(Double(0.10)))
				summaryStatColumn(value: summary.spraysCount, label: "SPRAYS")
				Divider().frame(height: 30).overlay(.white.opacity(Double(0.10)))
				summaryStatColumn(value: summary.buddiesCount, label: "BUDDIES")
			}
			.padding(.vertical, 13)
			.background(Color.white.opacity(Double(0.045)), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
			.overlay {
				RoundedRectangle(cornerRadius: 16, style: .continuous)
					.stroke(.white.opacity(Double(0.08)), lineWidth: 1)
			}
			
			ShareCardFooterRow()
		}
		.padding(18)
		.background { ShareCardBackdrop() }
		.modifier(ShareCardChromeModifier(clipCorners: clipCorners))
	}
	
	private func summaryStatColumn(value: Int, label: LocalizedStringKey) -> some View {
		VStack(spacing: 3) {
			Text("\(value)")
				.font(.system(size: 20, weight: .bold, design: .rounded))
				.monospacedDigit()
				.foregroundStyle(.white)
			
			Text(label)
				.font(.system(size: 9.5, weight: .semibold))
				.tracking(0.6)
				.foregroundStyle(.white.opacity(Double(0.45)))
		}
		.frame(maxWidth: .infinity)
	}
}

// MARK: - Shared Card Chrome & Image Preloader

struct ShareCardBackdrop: View {
	static let baseColor = Color(red: 0.06, green: 0.06, blue: 0.08)
	
	var glowOverride: Color? = nil
	
	@AppStorage("AppSettings.customAccentColor")
	private var customAccentColorComponents = ""
	
	@AppStorage("ShareCard.useDefaultAccentGlow")
	private var useDefaultGlow = false
	
	private var glowColor: Color {
		if let glowOverride {
			return glowOverride
		}
		return useDefaultGlow ? AppSettings.defaultAccentColor : AppSettings.color(fromComponents: customAccentColorComponents)
	}
	
	var body: some View {
		ZStack {
			Self.baseColor
			
			LinearGradient(
				colors: [
					Color(red: 0.08, green: 0.08, blue: 0.10),
					Self.baseColor,
				],
				startPoint: .topLeading,
				endPoint: .bottomTrailing
			)
			
			if glowColor != .clear {
				RadialGradient(
					colors: [
						glowColor.opacity(Double(0.24)),
						Color.clear,
					],
					center: .topTrailing,
					startRadius: 10,
					endRadius: 260
				)
			}
		}
	}
}

struct ShareCardWatermarkBadge: View {
	var body: some View {
		ZStack {
			RoundedRectangle(cornerRadius: 8, style: .continuous)
				.fill(Color.white.opacity(Double(0.06)))
			RoundedRectangle(cornerRadius: 8, style: .continuous)
				.stroke(Color.white.opacity(Double(0.09)), lineWidth: 1)
			Image(systemName: "bolt.shield.fill")
				.font(.system(size: 13, weight: .bold))
				.foregroundStyle(Color(red: 0.94, green: 0.25, blue: 0.36).opacity(Double(0.55)))
		}
		.frame(width: 28, height: 28)
	}
}

struct ShareCardFooterRow: View {
	var body: some View {
		HStack {
			Text("Recon Bolt Revived")
				.font(.system(size: 10, weight: .semibold))
				.tracking(0.8)
				.foregroundStyle(.white.opacity(Double(0.32)))
			Spacer()
			ShareCardWatermarkBadge()
		}
	}
}

struct ShareCardDefaultGlowToggle: View {
	@AppStorage("AppSettings.customAccentColor")
	private var customAccentColorComponents = ""
	
	@Binding var useDefaultGlow: Bool
	
	var body: some View {
		if !customAccentColorComponents.isEmpty {
			SettingsCard {
				Toggle("Use Default Glow Color", isOn: $useDefaultGlow)
					.padding(.horizontal, 16)
					.padding(.vertical, 12)
			}
		}
	}
}

struct ShareCardChromeModifier: ViewModifier {
	let clipCorners: Bool
	
	func body(content: Content) -> some View {
		if clipCorners {
			content
				.clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
				.overlay {
					RoundedRectangle(cornerRadius: 24, style: .continuous)
						.strokeBorder(.white.opacity(Double(0.08)), lineWidth: 1)
				}
		} else {
			content
		}
	}
}

enum ShareCardRenderer {
	@MainActor
	static func render<Content: View>(
		_ content: Content,
		width: CGFloat = 370,
		scale: CGFloat = 3.0
	) -> UIImage? {
		let wrapped = content
			.frame(width: width)
			.background(ShareCardBackdrop.baseColor)
			.preferredColorScheme(.dark)
		let renderer = ImageRenderer(content: wrapped)
		renderer.scale = scale
		renderer.isOpaque = true
		return renderer.uiImage
	}
}

struct ShareCardActionButtons: View {
	let renderedImage: UIImage?
	let isPreparing: Bool
	let shareTitle: LocalizedStringKey
	let previewTitle: String
	@Binding var didCopyImage: Bool
	
	var body: some View {
		if let renderedImage {
			let swiftUIImage = Image(uiImage: renderedImage)
			VStack(spacing: 10) {
				ShareLink(
					item: swiftUIImage,
					preview: SharePreview(previewTitle, image: swiftUIImage)
				) {
					Label(shareTitle, systemImage: "square.and.arrow.up")
						.font(.headline)
						.foregroundStyle(.white)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 15)
						.background(TintShapeStyle.tint, in: Capsule())
				}
				
				Button {
					UIPasteboard.general.image = renderedImage
					AppHaptics.impact(.light)
					withAnimation { didCopyImage = true }
					DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) {
						withAnimation { didCopyImage = false }
					}
				} label: {
					Label(
						didCopyImage ? String(localized: "Copied to Clipboard") : String(localized: "Copy Image"),
						systemImage: didCopyImage ? "checkmark" : "doc.on.doc"
					)
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.tint)
					.frame(maxWidth: .infinity)
					.padding(.vertical, 13)
					.background(Color.secondaryGroupedBackground, in: Capsule())
				}
				.buttonStyle(.plain)
			}
		} else if isPreparing {
			ProgressView("Rendering card...")
				.padding(.vertical, 12)
		}
	}
}

enum ProfileCardStyle: String, CaseIterable, Identifiable {
	case showcase = "Showcase"
	case idCard = "ID Card"
	case ranked = "Ranked"
	
	var id: String { rawValue }
	
	var localizedTitle: String {
		switch self {
		case .showcase: return String(localized: "Showcase")
		case .idCard: return String(localized: "ID Card")
		case .ranked: return String(localized: "Ranked")
		}
	}
}

enum ProfileModularArtStyle: String, CaseIterable, Identifiable {
	case banner = "Banner"
	case portrait = "Poster"
	case compact = "Compact"
	case none = "Minimal"
	
	var id: String { rawValue }
	
	var localizedTitle: String {
		switch self {
		case .banner: return String(localized: "Banner")
		case .portrait: return String(localized: "Poster")
		case .compact: return String(localized: "Compact")
		case .none: return String(localized: "Minimal")
		}
	}
}

enum ProfileCardTheme: String, CaseIterable, Identifiable {
	case tactical = "Tactical"
	case blurredBanner = "Blurred Banner"
	case accentBorder = "Neon Border"
	case glass = "Frosted Glass"
	
	var id: String { rawValue }
	
	var localizedTitle: String {
		switch self {
		case .tactical: return String(localized: "Tactical")
		case .blurredBanner: return String(localized: "Blurred Banner")
		case .accentBorder: return String(localized: "Neon Border")
		case .glass: return String(localized: "Frosted Glass")
		}
	}
}

enum ProfileGlowMode: String, CaseIterable, Identifiable {
	case app = "App Color"
	case rank = "Rank Color"
	case defaultRed = "Default"
	case none = "Off"
	
	var id: String { rawValue }
	
	var localizedTitle: String {
		switch self {
		case .app: return String(localized: "App Color")
		case .rank: return String(localized: "Rank Color")
		case .defaultRed: return String(localized: "Default")
		case .none: return String(localized: "Off")
		}
	}
}

enum ProfileSkinShowcaseMode: String, CaseIterable, Identifiable {
	case none = "None"
	case single = "Single Skin"
	case dual = "Dual Loadout"
	
	var id: String { rawValue }
	
	var localizedTitle: String {
		switch self {
		case .none: return String(localized: "None")
		case .single: return String(localized: "Single Skin")
		case .dual: return String(localized: "Dual Loadout")
		}
	}
}

enum ProfileStatsMode: String, CaseIterable, Identifiable {
	case none = "None"
	case act = "Current Act"
	case both = "Act & Career"
	case performance = "K/D • HS% • ACS"
	
	var id: String { rawValue }
	
	var localizedTitle: String {
		switch self {
		case .none: return String(localized: "None")
		case .act: return String(localized: "Current Act")
		case .both: return String(localized: "Act & Career")
		case .performance: return String(localized: "K/D • HS% • ACS")
		}
	}
}

struct ProfileCardOptions: Equatable {
	var style: ProfileCardStyle = .showcase
	var modularArt: ProfileModularArtStyle = .banner
	var cardTheme: ProfileCardTheme = .tactical
	var glowMode: ProfileGlowMode = .app
	var showLevelAndTitle: Bool = true
	var showCurrentRank: Bool = true
	var showTargetRank: Bool = true
	var showPeakRank: Bool = false
	var showFavoriteAgent: Bool = true
	var skinMode: ProfileSkinShowcaseMode = .single
	var statsMode: ProfileStatsMode = .none
	var showRecentForm: Bool = false
	var customTagline: String = ""
}

struct ShareProfileCardSheet: View {
	let user: User?
	let cardID: PlayerCard.ID?
	let titleID: PlayerTitle.ID?
	let accountLevel: Int
	let summary: CareerSummary?
	var isOwnAccount: Bool = true
	var isEmbedded: Bool = false
	
	@Environment(\.imageManager) private var imageManager
	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var showRiotID = true
	@AppStorage("ProfileShare.v2.style") private var style: ProfileCardStyle = .showcase
	@AppStorage("ProfileShare.v2.modularArt") private var modularArt: ProfileModularArtStyle = .banner
	@AppStorage("ProfileShare.v2.cardTheme") private var cardTheme: ProfileCardTheme = .tactical
	@AppStorage("ProfileShare.v2.glowMode") private var glowMode: ProfileGlowMode = .app
	@AppStorage("ProfileShare.showLevelAndTitle") private var showLevelAndTitle = true
	@AppStorage("ProfileShare.showCurrentRank") private var showCurrentRank = true
	@AppStorage("ProfileShare.showTargetRank") private var showTargetRank = true
	@AppStorage("ProfileShare.showPeakRank") private var showPeakRank = false
	@AppStorage("ProfileShare.showFavoriteAgent") private var showFavoriteAgent = true
	@AppStorage("ProfileShare.v2.skinMode") private var skinMode: ProfileSkinShowcaseMode = .single
	@AppStorage("ProfileShare.v2.statsMode") private var statsMode: ProfileStatsMode = .none
	@AppStorage("ProfileShare.v2.showRecentForm") private var showRecentForm = false
	@AppStorage("ProfileShare.v2.customTagline") private var customTagline = ""
	@AppStorage("ProfileShare.favoriteAgentID") private var favoriteAgentRawID = ""
	@AppStorage("ProfileShare.favoriteWeaponID") private var favoriteWeaponRawID = ""
	@AppStorage("ProfileShare.favoriteSkinID") private var favoriteSkinRawID = ""
	@AppStorage("ProfileShare.secondaryWeaponID") private var secondaryWeaponRawID = ""
	@AppStorage("ProfileShare.secondarySkinID") private var secondarySkinRawID = ""
	@AppStorage("ProfileShare.targetRankNumber") private var targetRankNumber = 0
	@AppStorage("AppSettings.customAccentColor") private var customAccentColorComponents = ""
	@State private var rankedPerformance: ProfileRankedPerformance?
	@State private var preloadedImages: [AssetImage: UIImage] = [:]
	@State private var renderedImage: UIImage?
	@State private var isPreparing = true
	@State private var didCopyImage = false
	@State private var assetCache = AssetCatalogCache()
	
	private struct AssetCatalogCache {
		var agents: [AgentInfo] = []
		var weapons: [WeaponInfo] = []
		var skinsByWeaponID: [Weapon.ID: [WeaponSkin]] = [:]
		var ranks: [CompetitiveTier] = []
		
		static func build(assets: AssetCollection?, seasons: SeasonCollection.Accessor?) -> AssetCatalogCache {
			let agents = assets?.agents.values.sorted { $0.displayName < $1.displayName } ?? []
			let allWeapons = assets.map { Array($0.weapons.values) } ?? []
			let orderedWeapons = Weapon.ID.orderInCollection.compactMap { assets?.weapons[$0] }
			let weapons = orderedWeapons.isEmpty ? allWeapons.sorted { $0.displayName < $1.displayName } : orderedWeapons
			var skinsByWeaponID: [Weapon.ID: [WeaponSkin]] = Dictionary(minimumCapacity: weapons.count)
			for weapon in weapons {
				skinsByWeaponID[weapon.id] = weapon.skins
					.filter { !$0.displayName.lowercased().contains("random") }
					.sorted { $0.displayName < $1.displayName }
			}
			let ranks = (seasons?.currentTiers()?.tiers.values.filter { $0.number >= 3 } ?? [])
				.sorted { $0.number < $1.number }
			return AssetCatalogCache(
				agents: agents,
				weapons: weapons,
				skinsByWeaponID: skinsByWeaponID,
				ranks: ranks
			)
		}
	}
	
	private var assetCacheKey: String {
		"\(assets?.version.riotClientVersion ?? "")|\(seasons?.currentAct()?.id.description ?? "")"
	}
	
	private var playerCard: PlayerCardInfo? {
		cardID.flatMap { assets?.playerCards[$0] }
	}
	
	private var cardSmallImage: AssetImage? { playerCard?.smallArt }
	private var cardWideImage: AssetImage? { playerCard?.wideArt }
	private var cardLargeImage: AssetImage? { playerCard?.largeArt }
	
	private var titleText: String? {
		titleID.flatMap { assets?.playerTitles[$0]?.titleText }
	}
	
	private var availableAgents: [AgentInfo] {
		assetCache.agents
	}
	
	private var selectedAgent: AgentInfo? {
		if !favoriteAgentRawID.isEmpty, let agent = availableAgents.first(where: { $0.id.description == favoriteAgentRawID }) {
			return agent
		}
		return availableAgents.first
	}
	
	private var availableWeapons: [WeaponInfo] {
		assetCache.weapons
	}
	
	private func resolveWeapon(rawID: String, fallback: Weapon.ID) -> WeaponInfo? {
		if !rawID.isEmpty, let weapon = availableWeapons.first(where: { $0.id.description == rawID }) {
			return weapon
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
	
	private var availableStyles: [ProfileCardStyle] {
		isOwnAccount ? ProfileCardStyle.allCases : [.idCard, .ranked]
	}
	
	private var effectiveStyle: ProfileCardStyle {
		availableStyles.contains(style) ? style : .idCard
	}
	
	private var selectedWeapon: WeaponInfo? { resolveWeapon(rawID: favoriteWeaponRawID, fallback: .vandal) }
	private var availableSkinsForSelectedWeapon: [WeaponSkin] { skins(for: selectedWeapon) }
	private var selectedSkin: WeaponSkin? { resolveSkin(rawID: favoriteSkinRawID, weapon: selectedWeapon) }
	
	private var secondaryWeapon: WeaponInfo? { resolveWeapon(rawID: secondaryWeaponRawID, fallback: .melee) }
	private var availableSkinsForSecondaryWeapon: [WeaponSkin] { skins(for: secondaryWeapon) }
	private var secondarySkin: WeaponSkin? { resolveSkin(rawID: secondarySkinRawID, weapon: secondaryWeapon) }
	
	private var availableRanks: [CompetitiveTier] {
		assetCache.ranks
	}
	
	private var selectedTargetTier: CompetitiveTier? {
		if targetRankNumber > 0, let tier = availableRanks.first(where: { $0.number == targetRankNumber }) {
			return tier
		}
		let currentAct = seasons?.currentAct()
		let currentNum = summary?.competitiveInfo?.inSeason(currentAct?.id)?.competitiveTier ?? 0
		if currentNum >= 3, let next = availableRanks.first(where: { $0.number > currentNum }) {
			return next
		}
		return availableRanks.last
	}
	
	private func resolvedGlowColor(for data: ProfileCardData) -> Color {
		switch glowMode {
		case .app:
			return AppSettings.color(fromComponents: customAccentColorComponents)
		case .rank:
			return data.currentRankColor
		case .defaultRed:
			return AppSettings.defaultAccentColor
		case .none:
			return .clear
		}
	}
	
	private var resolvedGlowColor: Color {
		resolvedGlowColor(for: profileData)
	}
	
	private var options: ProfileCardOptions {
		ProfileCardOptions(
			style: effectiveStyle,
			modularArt: modularArt,
			cardTheme: cardTheme,
			glowMode: glowMode,
			showLevelAndTitle: showLevelAndTitle,
			showCurrentRank: showCurrentRank,
			showTargetRank: showTargetRank,
			showPeakRank: showPeakRank,
			showFavoriteAgent: showFavoriteAgent,
			skinMode: skinMode,
			statsMode: statsMode,
			showRecentForm: showRecentForm,
			customTagline: customTagline
		)
	}
	
	private var renderTrigger: String {
		"\(showRiotID)-\(effectiveStyle.rawValue)-\(modularArt.rawValue)-\(cardTheme.rawValue)-\(glowMode.rawValue)-\(showLevelAndTitle)-\(showCurrentRank)-\(showTargetRank)-\(showPeakRank)-\(showFavoriteAgent)-\(skinMode.rawValue)-\(statsMode.rawValue)-\(showRecentForm)-\(customTagline)-\(favoriteAgentRawID)-\(favoriteWeaponRawID)-\(favoriteSkinRawID)-\(secondaryWeaponRawID)-\(secondarySkinRawID)-\(targetRankNumber)-\(customAccentColorComponents)-\(rankedPerformance?.matchesCount ?? 0)"
	}
	
	private var profileData: ProfileCardData {
		ProfileCardData.build(
			user: user,
			titleText: titleText,
			accountLevel: accountLevel,
			summary: summary,
			seasons: seasons,
			assets: assets,
			showRiotID: showRiotID,
			favoriteAgent: selectedAgent,
			favoriteSkin: selectedSkin,
			secondarySkin: secondarySkin,
			targetTier: selectedTargetTier,
			rankedPerformance: rankedPerformance
		)
	}
	
	var body: some View {
		Group {
			if isEmbedded {
				studioContent
			} else {
				NavigationStack {
					studioContent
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
						}
				}
			}
		}
		.task(id: assetCacheKey) {
			assetCache = AssetCatalogCache.build(assets: assets, seasons: seasons)
		}
		.task(id: user?.id) {
			await loadRankedPerformance()
		}
		.task(id: renderTrigger) {
			await prepareAndRender()
		}
	}
	
	private var studioContent: some View {
		let data = profileData
		return VStack(spacing: 0) {
			// Pinned fixed-height preview tray so toggling options never shifts controls below
			ScrollView(.vertical, showsIndicators: false) {
				ProfileShareCardCanvas(
					data: data,
					options: options,
					glowColor: resolvedGlowColor(for: data),
					smallCardImage: cardSmallImage.flatMap { preloadedImages[$0] },
					wideCardImage: cardWideImage.flatMap { preloadedImages[$0] },
					largeCardImage: cardLargeImage.flatMap { preloadedImages[$0] },
					currentRankImage: data.currentRankIcon.flatMap { preloadedImages[$0] },
					targetRankImage: data.targetRankIcon.flatMap { preloadedImages[$0] },
					peakRankImage: data.peakRankIcon.flatMap { preloadedImages[$0] },
					agentImage: data.favoriteAgentIcon.flatMap { preloadedImages[$0] },
					skinImage: data.favoriteSkinIcon.flatMap { preloadedImages[$0] },
					secondarySkinImage: data.secondarySkinIcon.flatMap { preloadedImages[$0] },
					topAgentImages: data.topRankedAgents.compactMap { agent in
						agent.icon.flatMap { preloadedImages[$0] }.map { (agent.name, $0) }
					}
				)
				.frame(maxWidth: 370)
				.shadow(
					color: .black.opacity(Double(colorScheme == .dark ? 0.45 : 0.16)),
					radius: colorScheme == .dark ? 16 : 10,
					y: colorScheme == .dark ? 8 : 5
				)
				.padding(.horizontal, 16)
				.padding(.vertical, 10)
			}
			.frame(height: 268)
			.frame(maxWidth: .infinity)
			.background(Color.groupedBackground)
			
			Divider()
			
			ScrollView {
				VStack(spacing: 14) {
					controlsSection
					
					ShareCardActionButtons(
						renderedImage: renderedImage,
						isPreparing: isPreparing,
						shareTitle: "Share Profile Card",
						previewTitle: String(localized: "VALORANT Profile"),
						didCopyImage: $didCopyImage
					)
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
		}
		.navigationTitle(isEmbedded ? String(localized: "Profile Studio") : String(localized: "Share Profile"))
		.navigationBarTitleDisplayMode(.inline)
	}
	
	private var controlsSection: some View {
		VStack(spacing: 12) {
			Picker("Format", selection: Binding(
				get: { effectiveStyle },
				set: { style = $0 }
			)) {
				ForEach(availableStyles) { option in
					Text(option.localizedTitle).tag(option)
				}
			}
			.pickerStyle(.segmented)
			
			SettingsCard {
				Toggle("Show Riot ID", isOn: $showRiotID)
					.padding(.horizontal, 16)
					.padding(.vertical, 12)
				
				SettingsRowDivider(leadingInset: 16)
				menuPickerRow("Glow", selection: $glowMode) {
					ForEach(ProfileGlowMode.allCases) { mode in
						Text(mode.localizedTitle).tag(mode)
					}
				}
			}
			
			if effectiveStyle == .showcase {
				cosmeticPickersCard
			}
		}
	}
	
	private var cosmeticPickersCard: some View {
		SettingsCard {
			if !availableAgents.isEmpty {
				menuPickerRow("Main Agent", selection: Binding(
					get: { selectedAgent?.id.description ?? "" },
					set: { favoriteAgentRawID = $0 }
				)) {
					ForEach(availableAgents) { agent in
						Text(agent.displayName).tag(agent.id.description)
					}
				}
			}
			
			if !availableWeapons.isEmpty {
				SettingsRowDivider(leadingInset: 16)
				menuPickerRow("Favorite Weapon", selection: Binding(
					get: { selectedWeapon?.id.description ?? "" },
					set: {
						favoriteWeaponRawID = $0
						favoriteSkinRawID = ""
					}
				)) {
					ForEach(availableWeapons) { weapon in
						Text(weapon.displayName).tag(weapon.id.description)
					}
				}
			}
			
			if !availableSkinsForSelectedWeapon.isEmpty {
				SettingsRowDivider(leadingInset: 16)
				menuPickerRow("Favorite Skin", selection: $favoriteSkinRawID) {
					Text("Standard (No Skin)").tag("")
					ForEach(availableSkinsForSelectedWeapon) { skin in
						Text(skin.displayName).tag(skin.id.description)
					}
				}
			}
			
			if !availableRanks.isEmpty {
				SettingsRowDivider(leadingInset: 16)
				menuPickerRow("Target Rank", selection: Binding(
					get: { selectedTargetTier?.number ?? 0 },
					set: { targetRankNumber = $0 }
				)) {
					ForEach(availableRanks, id: \.number) { tier in
						Text(tier.name).tag(tier.number)
					}
				}
			}
		}
	}
	
	private var studioBuilderCard: some View {
		VStack(spacing: 12) {
			SettingsCard {
				menuPickerRow("Theme", selection: $cardTheme) {
					ForEach(ProfileCardTheme.allCases) { theme in
						Text(theme.localizedTitle).tag(theme)
					}
				}
				
				SettingsRowDivider(leadingInset: 16)
				menuPickerRow("Layout", selection: $modularArt) {
					ForEach(ProfileModularArtStyle.allCases) { art in
						Text(art.localizedTitle).tag(art)
					}
				}
				
				SettingsRowDivider(leadingInset: 16)
				HStack(spacing: 12) {
					Text("Personal Tag")
						.lineLimit(1)
						.fixedSize(horizontal: true, vertical: false)
					Spacer(minLength: 8)
					TextField("e.g. EU • Controller • LFT", text: $customTagline)
						.multilineTextAlignment(.trailing)
						.foregroundStyle(.secondary)
				}
				.frame(minHeight: 32)
				.padding(.horizontal, 16)
				.padding(.vertical, 8)
			}
			
			SettingsCard {
				menuPickerRow("Skins", selection: $skinMode) {
					ForEach(ProfileSkinShowcaseMode.allCases) { mode in
						Text(mode.localizedTitle).tag(mode)
					}
				}
				
				SettingsRowDivider(leadingInset: 16)
				menuPickerRow("Stats", selection: $statsMode) {
					ForEach(ProfileStatsMode.allCases) { mode in
						Text(mode.localizedTitle).tag(mode)
					}
				}
				
				SettingsRowDivider(leadingInset: 16)
				toggleRow("Level & Title", isOn: $showLevelAndTitle)
				SettingsRowDivider(leadingInset: 16)
				toggleRow("Current Rank", isOn: $showCurrentRank)
				SettingsRowDivider(leadingInset: 16)
				toggleRow("Target Rank", isOn: $showTargetRank)
				SettingsRowDivider(leadingInset: 16)
				toggleRow("Lifetime Peak", isOn: $showPeakRank)
				SettingsRowDivider(leadingInset: 16)
				toggleRow("Main Agent", isOn: $showFavoriteAgent)
				SettingsRowDivider(leadingInset: 16)
				toggleRow("Recent Form (5G)", isOn: $showRecentForm)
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
	
	@MainActor
	private func loadRankedPerformance() async {
		guard let userID = user?.id else { return }
		guard let matchList = await LocalDataProvider.shared.matchListManager.cachedObject(for: userID) else { return }
		let details = await LocalDataProvider.shared.matchDetailsManager.cachedObjects(for: matchList.matches.prefix(40).map(\.id))
		guard !Task.isCancelled else { return }
		let matches = matchList.matches
		let assetsSnapshot = assets
		let worker = Task.detached(priority: .userInitiated) {
			ProfileRankedPerformance.build(userID: userID, matches: matches, details: details, assets: assetsSnapshot)
		}
		let built = await withTaskCancellationHandler {
			await worker.value
		} onCancel: {
			worker.cancel()
		}
		guard !Task.isCancelled else { return }
		rankedPerformance = built
	}
	
	@MainActor
	private func prepareAndRender() async {
		if renderedImage != nil {
			try? await Task.sleep(nanoseconds: 160_000_000)
			guard !Task.isCancelled else { return }
		} else {
			isPreparing = true
		}
		var targets: [SnapshotImageTarget] = []
		if let cardSmallImage {
			targets.append(.init(asset: cardSmallImage, bucket: .icon))
		}
		if let cardWideImage {
			targets.append(.init(asset: cardWideImage, bucket: .banner))
		}
		if let cardLargeImage {
			targets.append(.init(asset: cardLargeImage, bucket: .full))
		}
		let data = profileData
		if let currentRankIcon = data.currentRankIcon {
			targets.append(.init(asset: currentRankIcon, bucket: .icon))
		}
		if let targetRankIcon = data.targetRankIcon {
			targets.append(.init(asset: targetRankIcon, bucket: .icon))
		}
		if let peakRankIcon = data.peakRankIcon {
			targets.append(.init(asset: peakRankIcon, bucket: .icon))
		}
		if let agentIcon = data.favoriteAgentIcon {
			targets.append(.init(asset: agentIcon, bucket: .icon))
		}
		if let skinIcon = data.favoriteSkinIcon {
			targets.append(.init(asset: skinIcon, bucket: .banner))
		}
		if let secSkinIcon = data.secondarySkinIcon {
			targets.append(.init(asset: secSkinIcon, bucket: .banner))
		}
		for agent in data.topRankedAgents {
			if let icon = agent.icon {
				targets.append(.init(asset: icon, bucket: .icon))
			}
		}
		let loaded = await SnapshotImageLoader.preload(targets, using: imageManager, existing: preloadedImages)
		guard !Task.isCancelled else { return }
		preloadedImages = loaded
		
		let snapshot = ProfileShareCardCanvas(
			data: data,
			options: options,
			glowColor: resolvedGlowColor,
			smallCardImage: cardSmallImage.flatMap { loaded[$0] },
			wideCardImage: cardWideImage.flatMap { loaded[$0] },
			largeCardImage: cardLargeImage.flatMap { loaded[$0] },
			currentRankImage: data.currentRankIcon.flatMap { loaded[$0] },
			targetRankImage: data.targetRankIcon.flatMap { loaded[$0] },
			peakRankImage: data.peakRankIcon.flatMap { loaded[$0] },
			agentImage: data.favoriteAgentIcon.flatMap { loaded[$0] },
			skinImage: data.favoriteSkinIcon.flatMap { loaded[$0] },
			secondarySkinImage: data.secondarySkinIcon.flatMap { loaded[$0] },
			topAgentImages: data.topRankedAgents.compactMap { agent in
				agent.icon.flatMap { loaded[$0] }.map { (agent.name, $0) }
			},
			clipCorners: false
		)
		
		await Task.yield()
		guard !Task.isCancelled else { return }
		
		renderedImage = ShareCardRenderer.render(snapshot)
		isPreparing = false
	}
}

struct ProfileRankedPerformance {
	struct TopAgent {
		let name: String
		let icon: AssetImage?
		let games: Int
	}
	
	let matchesCount: Int
	let kdRatio: Double
	let hsPercent: Int
	let acs: Int
	let recentWins: [Bool]
	let topAgents: [TopAgent]
	
	static func build(
		userID: User.ID,
		matches: [CompetitiveUpdate],
		details: [MatchDetails],
		assets: AssetCollection?
	) -> ProfileRankedPerformance? {
		let detailsByID = Dictionary(details.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
		let competitiveMatches = matches.filter { update in
			if let d = detailsByID[update.id] {
				return d.matchInfo.queueID == .competitive
			}
			return update.isRanked
		}
		guard !competitiveMatches.isEmpty else { return nil }
		
		var recentWins: [Bool] = []
		var totalKills = 0
		var totalDeaths = 0
		var totalScore = 0
		var totalRounds = 0
		var totalHeadshots = 0
		var totalHits = 0
		var agentCounts: [Agent.ID: Int] = [:]
		
		for update in competitiveMatches {
			guard let match = detailsByID[update.id],
				  let player = match.players.first(where: { $0.id == userID })
			else { continue }
			
			if recentWins.count < 5 {
				let won = match.teams.first(where: { $0.id == player.teamID })?.won ?? false
				recentWins.append(won)
			}
			
			totalKills += player.stats?.kills ?? 0
			totalDeaths += player.stats?.deaths ?? 0
			totalScore += player.stats?.score ?? 0
			totalRounds += player.stats?.roundsPlayed ?? match.roundResults.count
			if let agentID = player.agentID {
				agentCounts[agentID, default: 0] += 1
			}
			
			for round in match.roundResults {
				guard let ps = round.playerStats.first(where: { $0.subject == userID }) else { continue }
				for dmg in ps.damageDealt {
					totalHeadshots += dmg.headshots
					totalHits += dmg.headshots + dmg.bodyshots + dmg.legshots
				}
			}
		}
		
		guard totalRounds > 0 || !recentWins.isEmpty else { return nil }
		
		let kd = totalDeaths > 0 ? Double(totalKills) / Double(totalDeaths) : Double(totalKills)
		let hs = totalHits > 0 ? Int((Double(totalHeadshots) * 100.0 / Double(totalHits)).rounded()) : 0
		let acs = totalRounds > 0 ? Int((Double(totalScore) / Double(totalRounds)).rounded()) : 0
		
		let topAgents = agentCounts
			.sorted { $0.value > $1.value }
			.prefix(3)
			.compactMap { entry -> TopAgent? in
				guard let info = assets?.agents[entry.key] else { return nil }
				return TopAgent(name: info.displayName, icon: info.displayIcon, games: entry.value)
			}
		
		return ProfileRankedPerformance(
			matchesCount: competitiveMatches.count,
			kdRatio: kd,
			hsPercent: hs,
			acs: acs,
			recentWins: recentWins,
			topAgents: topAgents
		)
	}
}

struct ProfileCardData {
	let gameName: String?
	let tagLine: String?
	let titleText: String?
	let accountLevel: Int
	let currentRankName: String
	let currentRankColor: Color
	let currentRankIcon: AssetImage?
	let currentRR: Int?
	let currentActLabel: String?
	let nextRankName: String?
	let rrToNextRank: Int?
	let targetRankName: String
	let targetRankColor: Color
	let targetRankIcon: AssetImage?
	let peakRankName: String
	let peakRankColor: Color
	let peakRankIcon: AssetImage?
	let peakActLabel: String?
	let favoriteAgentName: String?
	let favoriteAgentRole: String?
	let favoriteAgentIcon: AssetImage?
	let favoriteSkinName: String?
	let favoriteSkinIcon: AssetImage?
	let secondarySkinName: String?
	let secondarySkinIcon: AssetImage?
	let actGames: Int
	let actWins: Int
	let lifetimeGames: Int
	let lifetimeWins: Int
	let rankedPerformance: ProfileRankedPerformance?
	
	var topRankedAgents: [ProfileRankedPerformance.TopAgent] {
		rankedPerformance?.topAgents ?? []
	}
	
	var displayGames: Int { actGames > 0 ? actGames : lifetimeGames }
	var displayWins: Int { actGames > 0 ? actWins : lifetimeWins }
	
	var displayWinRatePercent: Int {
		Self.winRate(wins: displayWins, games: displayGames)
	}
	
	var actWinRatePercent: Int {
		Self.winRate(wins: actWins, games: actGames)
	}
	
	var lifetimeWinRatePercent: Int {
		Self.winRate(wins: lifetimeWins, games: lifetimeGames)
	}
	
	var currentRRProgress: Double {
		guard let currentRR else { return 0 }
		return Double(min(max(currentRR, 0), 100)) / 100.0
	}
	
	private static func winRate(wins: Int, games: Int) -> Int {
		guard games > 0 else { return 0 }
		return Int((Double(wins) * 100.0 / Double(games)).rounded())
	}
	
	static func build(
		user: User?,
		titleText: String?,
		accountLevel: Int,
		summary: CareerSummary?,
		seasons: SeasonCollection.Accessor?,
		assets: AssetCollection?,
		showRiotID: Bool,
		favoriteAgent: AgentInfo?,
		favoriteSkin: WeaponSkin?,
		secondarySkin: WeaponSkin?,
		targetTier: CompetitiveTier?,
		rankedPerformance: ProfileRankedPerformance?
	) -> ProfileCardData {
		let currentAct = seasons?.currentAct()
		let currentInfo = summary?.competitiveInfo?.inSeason(currentAct?.id)
		let currentTierNum = currentInfo?.competitiveTier ?? 0
		let currentTier = seasons?.tierInfo(number: currentTierNum, in: currentAct)
		
		let nextTier: CompetitiveTier? = {
			guard currentTierNum >= 3 else { return nil }
			return seasons?.currentTiers()?.tiers.values
				.filter { $0.number > currentTierNum }
				.sorted { $0.number < $1.number }
				.first
		}()
		
		let currentRR = currentTierNum > 0 ? currentInfo?.adjustedRankedRating : nil
		let rrToNext: Int? = {
			guard let currentRR, nextTier != nil else { return nil }
			return max(1, 100 - currentRR)
		}()
		
		let peakRank = summary?.peakRank(seasons: seasons)
		let peakTier = peakRank.flatMap { seasons?.tierInfo($0) }
		let peakAct = peakRank.flatMap { seasons?.act($0.season) }
		
		let bySeason = summary?.competitiveInfo?.bySeason ?? [:]
		let actGames = currentInfo?.gameCount ?? 0
		let actWins = currentInfo?.winCountIncludingPlacements ?? 0
		let lifetime = bySeason.values.reduce((wins: 0, games: 0)) { acc, item in
			(acc.wins + item.winCountIncludingPlacements, acc.games + item.gameCount)
		}
		
		let skinImage = favoriteSkin?.chromas.first?.fullRender ?? favoriteSkin?.displayIcon
		let secSkinImage = secondarySkin?.chromas.first?.fullRender ?? secondarySkin?.displayIcon
		
		return ProfileCardData(
			gameName: showRiotID ? (user?.gameName ?? String(localized: "Player")) : nil,
			tagLine: showRiotID ? user?.tagLine : nil,
			titleText: titleText,
			accountLevel: accountLevel,
			currentRankName: currentTier?.name ?? String(localized: "Unranked"),
			currentRankColor: rankAccentColor(for: currentTier),
			currentRankIcon: currentTier?.icon,
			currentRR: currentRR,
			currentActLabel: currentAct.map(formattedActLabel),
			nextRankName: nextTier?.name,
			rrToNextRank: rrToNext,
			targetRankName: targetTier?.name ?? String(localized: "Radiant"),
			targetRankColor: rankAccentColor(for: targetTier),
			targetRankIcon: targetTier?.icon,
			peakRankName: peakTier?.name ?? String(localized: "Unranked"),
			peakRankColor: rankAccentColor(for: peakTier),
			peakRankIcon: peakTier?.icon,
			peakActLabel: peakAct.map(formattedActLabel),
			favoriteAgentName: favoriteAgent?.displayName,
			favoriteAgentRole: favoriteAgent?.role?.displayName,
			favoriteAgentIcon: favoriteAgent?.displayIcon,
			favoriteSkinName: favoriteSkin?.displayName,
			favoriteSkinIcon: skinImage,
			secondarySkinName: secondarySkin?.displayName,
			secondarySkinIcon: secSkinImage,
			actGames: actGames,
			actWins: actWins,
			lifetimeGames: lifetime.games,
			lifetimeWins: lifetime.wins,
			rankedPerformance: rankedPerformance
		)
	}
	
	private static func formattedActLabel(_ act: Act) -> String {
		if let episode = act.episode {
			return "\(episode.name) – \(act.name)".uppercased()
		}
		return act.name.uppercased()
	}
	
	private static func rankAccentColor(for tier: CompetitiveTier?) -> Color {
		guard let name = tier?.name.lowercased() else {
			return Color.white.opacity(Double(0.65))
		}
		if name.contains("radiant") { return Color(red: 1.00, green: 0.90, blue: 0.45) }
		if name.contains("immortal") { return Color(red: 0.92, green: 0.30, blue: 0.45) }
		if name.contains("ascendant") { return Color(red: 0.16, green: 0.84, blue: 0.56) }
		if name.contains("diamond") { return Color(red: 0.78, green: 0.54, blue: 0.96) }
		if name.contains("platinum") { return Color(red: 0.28, green: 0.76, blue: 0.84) }
		if name.contains("gold") { return Color(red: 0.95, green: 0.76, blue: 0.28) }
		if name.contains("silver") { return Color(red: 0.78, green: 0.82, blue: 0.86) }
		if name.contains("bronze") { return Color(red: 0.76, green: 0.54, blue: 0.34) }
		if name.contains("iron") { return Color(red: 0.58, green: 0.58, blue: 0.60) }
		return Color.white.opacity(Double(0.65))
	}
}

private struct ProfileShareCardCanvas: View {
	let data: ProfileCardData
	let options: ProfileCardOptions
	let glowColor: Color
	let smallCardImage: UIImage?
	let wideCardImage: UIImage?
	let largeCardImage: UIImage?
	let currentRankImage: UIImage?
	let targetRankImage: UIImage?
	let peakRankImage: UIImage?
	let agentImage: UIImage?
	let skinImage: UIImage?
	let secondarySkinImage: UIImage?
	let topAgentImages: [(String, UIImage)]
	var clipCorners: Bool = true
	
	private let badgeIconColor = Color(red: 0.98, green: 0.95, blue: 0.80)
	
	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			switch options.style {
			case .showcase:
				showcaseLayout
			case .idCard:
				idCardLayout
			case .ranked:
				rankedLayout
			}
			
			ShareCardFooterRow()
		}
		.padding(18)
		.background { ShareCardBackdrop(glowOverride: glowColor) }
		.modifier(ShareCardChromeModifier(clipCorners: clipCorners))
	}
	
	// MARK: - 3 Preset Layouts
	
	private var showcaseLayout: some View {
		HStack(alignment: .top, spacing: 12) {
			showcasePortraitPoster
			
			VStack(spacing: 10) {
				rankJourneyCard
				
				if let agentName = data.favoriteAgentName {
					mainAgentCard(name: agentName, role: data.favoriteAgentRole)
				}
				
				if let skinName = data.favoriteSkinName {
					favoriteSkinCard(name: skinName, imageHeight: 42)
				}
			}
		}
		.fixedSize(horizontal: false, vertical: true)
	}
	
	private var idCardLayout: some View {
		VStack(alignment: .leading, spacing: 14) {
			identityHeader(showLevelAndTitle: true)
			
			HStack(spacing: 12) {
				cardSquareView(width: 110, height: 130)
				
				VStack(spacing: 10) {
					currentRankTile(showRRBar: false)
					peakRankTile()
				}
			}
			.fixedSize(horizontal: false, vertical: true)
			
			statsStrip(games: data.displayGames, wins: data.displayWins, winRate: data.displayWinRatePercent)
		}
	}
	
	private var rankedLayout: some View {
		VStack(alignment: .leading, spacing: 12) {
			HStack(spacing: 12) {
				cardSquareView(width: 48, height: 48)
				identityHeader(showLevelAndTitle: true)
			}
			
			rankedHeroBlock
			
			if let perf = data.rankedPerformance {
				rankedPerformanceStrip(perf)
				
				if !perf.recentWins.isEmpty || !topAgentImages.isEmpty {
					rankedFormAndAgentsRow(recentWins: perf.recentWins)
				}
			}
			
			rankedComparisonBarsCard
		}
	}
	
	// MARK: - Showcase Components
	
	private var showcasePortraitPoster: some View {
		ZStack(alignment: .bottomLeading) {
			Color.clear
				.frame(width: 124)
				.frame(maxHeight: .infinity)
				.overlay {
					if let image = largeCardImage ?? smallCardImage {
						Image(uiImage: image)
							.resizable()
							.scaledToFill()
					} else {
						ZStack {
							Color(red: 0.16, green: 0.18, blue: 0.24)
							Image(systemName: "person.fill")
								.font(.system(size: 42))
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
			
			VStack(alignment: .leading, spacing: 4) {
				if data.accountLevel > 0 {
					HStack {
						Spacer()
						Text("LVL \(data.accountLevel)")
							.font(.system(size: 9, weight: .bold, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(.white)
							.padding(.horizontal, 7)
							.padding(.vertical, 3)
							.background(.black.opacity(Double(0.55)), in: Capsule())
							.overlay(Capsule().stroke(.white.opacity(Double(0.18)), lineWidth: 1))
					}
				}
				
				Spacer(minLength: 0)
				
				if let gameName = data.gameName {
					Text(AppSettings.isStreamerModeEnabled ? "•••••" : gameName)
						.font(.system(size: 16, weight: .heavy))
						.foregroundStyle(.white)
						.lineLimit(1)
						.minimumScaleFactor(0.7)
					
					if AppSettings.isStreamerModeEnabled {
						Text(verbatim: "#••••")
							.font(.system(size: 11, weight: .semibold))
							.foregroundStyle(.white.opacity(Double(0.65)))
							.lineLimit(1)
					} else if let tagLine = data.tagLine, !tagLine.isEmpty {
						Text("#\(tagLine)")
							.font(.system(size: 11, weight: .semibold))
							.foregroundStyle(.white.opacity(Double(0.65)))
							.lineLimit(1)
					}
				} else {
					Text("VALORANT")
						.font(.system(size: 15, weight: .heavy))
						.foregroundStyle(.white)
				}
				
				if let titleText = data.titleText, !titleText.isEmpty {
					Text(titleText)
						.font(.system(size: 10.5, weight: .medium))
						.foregroundStyle(.white.opacity(Double(0.75)))
						.lineLimit(1)
				}
			}
			.padding(10)
		}
		.frame(width: 124)
		.frame(minHeight: 230, maxHeight: .infinity)
		.clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: 16, style: .continuous)
				.stroke(.white.opacity(Double(0.14)), lineWidth: 1)
		}
	}
	
	private var rankJourneyCard: some View {
		VStack(alignment: .leading, spacing: 8) {
			HStack(spacing: 8) {
				rankIconView(currentRankImage, fallbackIcon: "chart.xyaxis.line", size: 24)
				
				VStack(alignment: .leading, spacing: 1) {
					Text("CURRENT")
						.font(.system(size: 8, weight: .bold))
						.tracking(0.8)
						.foregroundStyle(.white.opacity(Double(0.45)))
					Text(data.currentRankName)
						.font(.system(size: 13, weight: .bold))
						.foregroundStyle(data.currentRankColor)
						.lineLimit(1)
						.minimumScaleFactor(0.65)
				}
				
				Spacer(minLength: 4)
				
				if let rr = data.currentRR {
					Text("\(rr) RR")
						.font(.system(size: 11, weight: .bold, design: .rounded))
						.monospacedDigit()
						.foregroundStyle(.white.opacity(Double(0.75)))
						.fixedSize(horizontal: true, vertical: false)
				}
			}
			
			if data.currentRR != nil {
				rrProgressBar(progress: data.currentRRProgress, tint: data.currentRankColor)
			}
			
			Divider().overlay(.white.opacity(Double(0.08)))
			
			HStack(spacing: 8) {
				rankIconView(targetRankImage, fallbackIcon: "target", size: 22)
				
				VStack(alignment: .leading, spacing: 1) {
					Text("TARGET")
						.font(.system(size: 8, weight: .bold))
						.tracking(0.8)
						.foregroundStyle(.white.opacity(Double(0.45)))
					Text(data.targetRankName)
						.font(.system(size: 12.5, weight: .bold))
						.foregroundStyle(data.targetRankColor)
						.lineLimit(1)
						.minimumScaleFactor(0.65)
				}
				
				Spacer(minLength: 4)
				
				Image(systemName: "flag.checkered")
					.font(.system(size: 11, weight: .semibold))
					.foregroundStyle(.white.opacity(Double(0.35)))
			}
		}
		.padding(11)
		.background(Color.white.opacity(Double(0.055)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: 14, style: .continuous)
				.stroke(.white.opacity(Double(0.08)), lineWidth: 1)
		}
	}
	
	private func mainAgentCard(name: String, role: String?) -> some View {
		HStack(spacing: 10) {
			Color.clear
				.frame(width: 38, height: 38)
				.overlay {
					if let agentImage {
						Image(uiImage: agentImage)
							.resizable()
							.scaledToFill()
					} else {
						Image(systemName: "person.crop.circle.fill")
							.font(.system(size: 22))
							.foregroundStyle(.white.opacity(Double(0.6)))
					}
				}
				.background(Color.white.opacity(Double(0.06)), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
				.clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
			
			VStack(alignment: .leading, spacing: 2) {
				Text("MAIN AGENT")
					.font(.system(size: 8.5, weight: .bold))
					.tracking(0.8)
					.foregroundStyle(.white.opacity(Double(0.45)))
				
				Text(name)
					.font(.system(size: 14, weight: .bold))
					.foregroundStyle(.white)
					.lineLimit(1)
					.minimumScaleFactor(0.8)
				
				if let role {
					Text(role)
						.font(.system(size: 10, weight: .medium))
						.foregroundStyle(.white.opacity(Double(0.55)))
						.lineLimit(1)
				}
			}
			
			Spacer(minLength: 0)
		}
		.padding(.horizontal, 11)
		.padding(.vertical, 9)
		.frame(maxWidth: .infinity, alignment: .leading)
		.background(Color.white.opacity(Double(0.055)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: 14, style: .continuous)
				.stroke(.white.opacity(Double(0.08)), lineWidth: 1)
		}
	}
	
	private func favoriteSkinCard(name: String, imageHeight: CGFloat) -> some View {
		VStack(alignment: .leading, spacing: 6) {
			Text("FAVORITE SKIN")
				.font(.system(size: 8.5, weight: .bold))
				.tracking(0.8)
				.foregroundStyle(.white.opacity(Double(0.45)))
			
			if let skinImage {
				Color.clear
					.frame(height: imageHeight)
					.overlay {
						Image(uiImage: skinImage)
							.resizable()
							.scaledToFit()
					}
					.clipped()
			}
			
			Text(name)
				.font(.system(size: 12.5, weight: .bold))
				.foregroundStyle(.white)
				.lineLimit(1)
				.minimumScaleFactor(0.75)
		}
		.padding(.horizontal, 11)
		.padding(.vertical, 9)
		.frame(maxWidth: .infinity, alignment: .leading)
		.background(Color.white.opacity(Double(0.055)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: 14, style: .continuous)
				.stroke(.white.opacity(Double(0.08)), lineWidth: 1)
		}
	}
	
	// MARK: - Ranked Dashboard Components
	
	private var rankedHeroBlock: some View {
		VStack(alignment: .leading, spacing: 12) {
			HStack(spacing: 14) {
				rankIconView(currentRankImage, fallbackIcon: "chart.xyaxis.line", size: 46)
				
				VStack(alignment: .leading, spacing: 2) {
					Text("CURRENT RANK")
						.font(.system(size: 9.5, weight: .bold))
						.tracking(0.9)
						.foregroundStyle(.white.opacity(Double(0.45)))
					
					Text(data.currentRankName)
						.font(.system(size: 19, weight: .heavy))
						.foregroundStyle(data.currentRankColor)
						.lineLimit(1)
						.minimumScaleFactor(0.65)
					
					if let actLabel = data.currentActLabel {
						Text(actLabel)
							.font(.system(size: 9.5, weight: .semibold))
							.tracking(0.5)
							.foregroundStyle(.white.opacity(Double(0.45)))
							.lineLimit(1)
							.minimumScaleFactor(0.75)
					}
				}
				
				Spacer(minLength: 4)
				
				VStack(alignment: .trailing, spacing: 4) {
					Text("PEAK")
						.font(.system(size: 8.5, weight: .bold))
						.tracking(0.8)
						.foregroundStyle(.white.opacity(Double(0.45)))
					HStack(spacing: 5) {
						rankIconView(peakRankImage, fallbackIcon: "medal.fill", size: 16)
						Text(data.peakRankName)
							.font(.system(size: 11, weight: .bold))
							.foregroundStyle(data.peakRankColor)
							.lineLimit(1)
							.fixedSize(horizontal: true, vertical: false)
					}
					.padding(.horizontal, 8)
					.padding(.vertical, 4)
					.background(Color.white.opacity(Double(0.06)), in: Capsule())
				}
				.fixedSize(horizontal: true, vertical: false)
			}
			
			if let rr = data.currentRR {
				VStack(alignment: .leading, spacing: 5) {
					HStack {
						Text("RANK RATING")
							.font(.system(size: 9, weight: .bold))
							.tracking(0.8)
							.foregroundStyle(.white.opacity(Double(0.45)))
						Spacer()
						if let rrToNext = data.rrToNextRank, let nextRank = data.nextRankName {
							Text("\(rrToNext) RR to \(nextRank)")
								.font(.system(size: 10, weight: .semibold))
								.foregroundStyle(data.currentRankColor.opacity(Double(0.9)))
								.lineLimit(1)
								.minimumScaleFactor(0.75)
						}
						Text("\(rr) / 100 RR")
							.font(.system(size: 12, weight: .bold, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(.white)
							.fixedSize(horizontal: true, vertical: false)
					}
					rrProgressBar(progress: data.currentRRProgress, tint: data.currentRankColor, height: 7)
				}
			}
		}
		.padding(14)
		.background(Color.white.opacity(Double(0.055)), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: 16, style: .continuous)
				.stroke(.white.opacity(Double(0.08)), lineWidth: 1)
		}
	}
	
	private var dualSkinShowcaseRow: some View {
		HStack(spacing: 10) {
			if let skinName = data.favoriteSkinName {
				skinMiniTile(label: "PRIMARY", name: skinName, image: skinImage)
			}
			if let secName = data.secondarySkinName {
				skinMiniTile(label: "SECONDARY", name: secName, image: secondarySkinImage)
			}
		}
		.fixedSize(horizontal: false, vertical: true)
	}
	
	private func skinMiniTile(label: LocalizedStringKey, name: String, image: UIImage?) -> some View {
		VStack(alignment: .leading, spacing: 5) {
			Text(label)
				.font(.system(size: 8, weight: .bold))
				.tracking(0.8)
				.foregroundStyle(.white.opacity(Double(0.45)))
			
			if let image {
				Color.clear
					.frame(height: 30)
					.overlay {
						Image(uiImage: image)
							.resizable()
							.scaledToFit()
					}
					.clipped()
			}
			
			Text(name)
				.font(.system(size: 11.5, weight: .bold))
				.foregroundStyle(.white)
				.lineLimit(1)
				.minimumScaleFactor(0.7)
		}
		.padding(.horizontal, 10)
		.padding(.vertical, 8)
		.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
		.background(Color.white.opacity(Double(0.055)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: 14, style: .continuous)
				.stroke(.white.opacity(Double(0.08)), lineWidth: 1)
		}
	}
	
	private func rankedPerformanceStrip(_ perf: ProfileRankedPerformance) -> some View {
		HStack(spacing: 0) {
			statColumn(value: String(format: "%.2f", perf.kdRatio), label: "K/D RATIO")
			Divider().frame(height: 28).overlay(.white.opacity(Double(0.10)))
			statColumn(value: "\(perf.hsPercent)%", label: "HEADSHOT")
			Divider().frame(height: 28).overlay(.white.opacity(Double(0.10)))
			statColumn(value: "\(perf.acs)", label: "AVG ACS")
		}
		.padding(.vertical, 12)
		.background(Color.white.opacity(Double(0.055)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: 14, style: .continuous)
				.stroke(.white.opacity(Double(0.08)), lineWidth: 1)
		}
	}
	
	private func rankedFormAndAgentsRow(recentWins: [Bool]) -> some View {
		HStack(spacing: 10) {
			if !recentWins.isEmpty {
				recentFormCard(recentWins: recentWins)
			}
			
			if !topAgentImages.isEmpty {
				VStack(alignment: .leading, spacing: 6) {
					Text("TOP AGENTS")
						.font(.system(size: 8.5, weight: .bold))
						.tracking(0.8)
						.foregroundStyle(.white.opacity(Double(0.45)))
					
					HStack(spacing: 6) {
						ForEach(Array(topAgentImages.prefix(3).enumerated()), id: \.offset) { _, item in
							Image(uiImage: item.1)
								.resizable()
								.scaledToFill()
								.frame(width: 26, height: 26)
								.background(Color.white.opacity(Double(0.06)), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
								.clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
						}
					}
				}
				.padding(.horizontal, 12)
				.padding(.vertical, 10)
				.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
				.background(Color.white.opacity(Double(0.055)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
				.overlay {
					RoundedRectangle(cornerRadius: 14, style: .continuous)
						.stroke(.white.opacity(Double(0.08)), lineWidth: 1)
				}
			}
		}
		.fixedSize(horizontal: false, vertical: true)
	}
	
	private func recentFormCard(recentWins: [Bool]) -> some View {
		VStack(alignment: .leading, spacing: 6) {
			Text("RECENT FORM")
				.font(.system(size: 8.5, weight: .bold))
				.tracking(0.8)
				.foregroundStyle(.white.opacity(Double(0.45)))
			
			HStack(spacing: 5) {
				ForEach(Array(recentWins.enumerated()), id: \.offset) { _, won in
					Text(won ? LocalizedStringKey("W") : LocalizedStringKey("L"))
						.font(.system(size: 10, weight: .heavy, design: .rounded))
						.foregroundStyle(.white)
						.frame(width: 22, height: 22)
						.background(
							(won ? Color.valorantPositive : Color.valorantRed).opacity(Double(0.85)),
							in: RoundedRectangle(cornerRadius: 6, style: .continuous)
						)
				}
			}
		}
		.padding(.horizontal, 12)
		.padding(.vertical, 10)
		.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
		.background(Color.white.opacity(Double(0.055)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: 14, style: .continuous)
				.stroke(.white.opacity(Double(0.08)), lineWidth: 1)
		}
	}
	
	private var rankedComparisonBarsCard: some View {
		VStack(spacing: 12) {
			winRateBarRow(
				title: "CURRENT ACT",
				games: data.displayGames,
				wins: data.displayWins,
				winRate: data.displayWinRatePercent,
				tint: data.currentRankColor
			)
			
			Divider().overlay(.white.opacity(Double(0.08)))
			
			winRateBarRow(
				title: "LIFETIME CAREER",
				games: data.lifetimeGames,
				wins: data.lifetimeWins,
				winRate: data.lifetimeWinRatePercent,
				tint: data.peakRankColor
			)
		}
		.padding(14)
		.background(Color.white.opacity(Double(0.055)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: 14, style: .continuous)
				.stroke(.white.opacity(Double(0.08)), lineWidth: 1)
		}
	}
	
	private func winRateBarRow(title: LocalizedStringKey, games: Int, wins: Int, winRate: Int, tint: Color) -> some View {
		VStack(alignment: .leading, spacing: 6) {
			HStack {
				Text(title)
					.font(.system(size: 9.5, weight: .bold))
					.tracking(0.8)
					.foregroundStyle(.white.opacity(Double(0.5)))
				Spacer()
				Text("\(wins)W – \(max(0, games - wins))L  (\(games)G)")
					.font(.system(size: 11, weight: .semibold, design: .rounded))
					.monospacedDigit()
					.foregroundStyle(.white.opacity(Double(0.75)))
				Text("\(winRate)%")
					.font(.system(size: 13, weight: .heavy, design: .rounded))
					.monospacedDigit()
					.foregroundStyle(.white)
			}
			
			rrProgressBar(progress: Double(min(max(winRate, 0), 100)) / 100.0, tint: tint, height: 6)
		}
	}
	
	// MARK: - Shared Building Blocks
	
	private func wideBannerHeader(showLevelAndTitle: Bool) -> some View {
		ZStack(alignment: .bottomLeading) {
			Color.clear
				.frame(height: 112)
				.overlay {
					if let wideCardImage {
						Image(uiImage: wideCardImage)
							.resizable()
							.scaledToFill()
					} else if let smallCardImage {
						Image(uiImage: smallCardImage)
							.resizable()
							.scaledToFill()
					} else {
						LinearGradient(
							colors: [Color(red: 0.16, green: 0.18, blue: 0.24), Color(red: 0.08, green: 0.09, blue: 0.12)],
							startPoint: .topLeading,
							endPoint: .bottomTrailing
						)
					}
				}
				.clipped()
			
			LinearGradient(
				colors: [Color.clear, Color.black.opacity(Double(0.84))],
				startPoint: .top,
				endPoint: .bottom
			)
			
			VStack(alignment: .leading, spacing: 6) {
				if showLevelAndTitle && data.accountLevel > 0 {
					HStack {
						Spacer()
						Text("LVL \(data.accountLevel)")
							.font(.system(size: 10, weight: .bold, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(.white)
							.padding(.horizontal, 8)
							.padding(.vertical, 3)
							.background(.black.opacity(Double(0.55)), in: Capsule())
							.overlay(Capsule().stroke(.white.opacity(Double(0.16)), lineWidth: 1))
					}
				}
				
				Spacer(minLength: 0)
				
				VStack(alignment: .leading, spacing: 2) {
					playerNameRow(fontSize: 20)
					if showLevelAndTitle, let titleText = data.titleText, !titleText.isEmpty {
						Text(titleText)
							.font(.system(size: 12, weight: .medium))
							.foregroundStyle(.white.opacity(Double(0.76)))
							.lineLimit(1)
					}
				}
			}
			.padding(12)
		}
		.frame(height: 112)
		.clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: 14, style: .continuous)
				.stroke(.white.opacity(Double(0.12)), lineWidth: 1)
		}
	}
	
	private func cosmeticShowcaseRow(showAgent: Bool, showSkin: Bool) -> some View {
		HStack(spacing: 10) {
			if showAgent, let agentName = data.favoriteAgentName {
				HStack(spacing: 10) {
					Group {
						if let agentImage {
							Image(uiImage: agentImage)
								.resizable()
								.scaledToFill()
						} else {
							Image(systemName: "person.crop.circle.fill")
								.font(.system(size: 22))
								.foregroundStyle(.white.opacity(Double(0.6)))
						}
					}
					.frame(width: 36, height: 36)
					.background(Color.white.opacity(Double(0.06)), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
					.clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
					
					VStack(alignment: .leading, spacing: 2) {
						Text("MAIN AGENT")
							.font(.system(size: 8.5, weight: .bold))
							.tracking(0.8)
							.foregroundStyle(.white.opacity(Double(0.45)))
						
						Text(agentName)
							.font(.system(size: 14, weight: .bold))
							.foregroundStyle(.white)
							.lineLimit(1)
							.minimumScaleFactor(0.8)
						
						if let role = data.favoriteAgentRole {
							Text(role)
								.font(.system(size: 10, weight: .medium))
								.foregroundStyle(.white.opacity(Double(0.55)))
								.lineLimit(1)
						}
					}
					
					Spacer(minLength: 0)
				}
				.padding(.horizontal, 12)
				.padding(.vertical, 10)
				.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
				.background(Color.white.opacity(Double(0.055)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
				.overlay {
					RoundedRectangle(cornerRadius: 14, style: .continuous)
						.stroke(.white.opacity(Double(0.08)), lineWidth: 1)
				}
			}
			
			if showSkin, let skinName = data.favoriteSkinName {
				VStack(alignment: .leading, spacing: 6) {
					Text("FAVORITE SKIN")
						.font(.system(size: 8.5, weight: .bold))
						.tracking(0.8)
						.foregroundStyle(.white.opacity(Double(0.45)))
					
					if let skinImage {
						Color.clear
							.frame(height: 28)
							.overlay {
								Image(uiImage: skinImage)
									.resizable()
									.scaledToFit()
							}
							.clipped()
					}
					
					Text(skinName)
						.font(.system(size: 12.5, weight: .bold))
						.foregroundStyle(.white)
						.lineLimit(1)
						.minimumScaleFactor(0.75)
				}
				.padding(.horizontal, 12)
				.padding(.vertical, 10)
				.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
				.background(Color.white.opacity(Double(0.055)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
				.overlay {
					RoundedRectangle(cornerRadius: 14, style: .continuous)
						.stroke(.white.opacity(Double(0.08)), lineWidth: 1)
				}
			}
		}
		.fixedSize(horizontal: false, vertical: true)
	}
	
	private func identityHeader(showLevelAndTitle: Bool) -> some View {
		HStack(alignment: .top, spacing: 12) {
			VStack(alignment: .leading, spacing: 3) {
				Text("PLAYER PROFILE")
					.font(.system(size: 11, weight: .semibold))
					.tracking(1.2)
					.foregroundStyle(.white.opacity(Double(0.45)))
				
				playerNameRow(fontSize: 21)
				
				if showLevelAndTitle, let titleText = data.titleText, !titleText.isEmpty {
					Text(titleText)
						.font(.system(size: 12.5, weight: .medium))
						.foregroundStyle(.white.opacity(Double(0.62)))
						.lineLimit(1)
				}
			}
			
			Spacer(minLength: 8)
			
			if showLevelAndTitle && data.accountLevel > 0 {
				VStack(alignment: .trailing, spacing: 1) {
					Text("\(data.accountLevel)")
						.font(.system(size: 20, weight: .heavy, design: .rounded))
						.monospacedDigit()
						.foregroundStyle(.white)
					
					Text("LEVEL")
						.font(.system(size: 9.5, weight: .semibold))
						.tracking(0.8)
						.foregroundStyle(.white.opacity(Double(0.45)))
				}
			}
		}
	}
	
	@ViewBuilder
	private func playerNameRow(fontSize: CGFloat) -> some View {
		if let gameName = data.gameName {
			HStack(spacing: 4) {
				Text(AppSettings.isStreamerModeEnabled ? "•••••" : gameName)
					.font(.system(size: fontSize, weight: .heavy))
					.foregroundStyle(.white)
				
				if AppSettings.isStreamerModeEnabled {
					Text(verbatim: "#••••")
						.font(.system(size: fontSize, weight: .medium))
						.foregroundStyle(.white.opacity(Double(0.50)))
				} else if let tagLine = data.tagLine, !tagLine.isEmpty {
					Text("#\(tagLine)")
						.font(.system(size: fontSize, weight: .medium))
						.foregroundStyle(.white.opacity(Double(0.50)))
				}
			}
			.lineLimit(1)
			.minimumScaleFactor(0.75)
		} else {
			Text("VALORANT Player")
				.font(.system(size: fontSize - 1, weight: .heavy))
				.foregroundStyle(.white)
		}
	}
	
	private func cardSquareView(width: CGFloat, height: CGFloat) -> some View {
		cardImageContainer(image: smallCardImage, fallbackIconSize: width * 0.42, width: width, height: height)
	}
	
	private func cardPortraitView(width: CGFloat, height: CGFloat) -> some View {
		cardImageContainer(image: largeCardImage ?? smallCardImage, fallbackIconSize: 42, width: width, height: height)
	}
	
	private func cardImageContainer(image: UIImage?, fallbackIconSize: CGFloat, width: CGFloat, height: CGFloat) -> some View {
		Color.clear
			.frame(width: width, height: height)
			.overlay {
				if let image {
					Image(uiImage: image)
						.resizable()
						.scaledToFill()
				} else {
					ZStack {
						Color(red: 0.21, green: 0.29, blue: 0.28)
						Image(systemName: "person.fill")
							.font(.system(size: fallbackIconSize))
							.foregroundStyle(.white.opacity(Double(0.55)))
					}
				}
			}
			.clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
			.overlay {
				RoundedRectangle(cornerRadius: 14, style: .continuous)
					.stroke(.white.opacity(Double(0.10)), lineWidth: 1)
			}
	}
	
	private func currentRankTile(showRRBar: Bool) -> some View {
		rankTile(
			rankImage: currentRankImage,
			fallbackIcon: "chart.xyaxis.line",
			header: "CURRENT RANK",
			rankName: data.currentRankName,
			rankColor: data.currentRankColor,
			rr: data.currentRR,
			rrProgress: showRRBar ? data.currentRRProgress : nil,
			actLabel: data.currentActLabel
		)
	}
	
	private func targetRankTile() -> some View {
		rankTile(
			rankImage: targetRankImage,
			fallbackIcon: "target",
			header: "TARGET RANK",
			rankName: data.targetRankName,
			rankColor: data.targetRankColor,
			rr: nil,
			rrProgress: nil,
			actLabel: String(localized: "SEASON GOAL")
		)
	}
	
	private func peakRankTile() -> some View {
		rankTile(
			rankImage: peakRankImage,
			fallbackIcon: "medal.fill",
			header: "LIFETIME PEAK",
			rankName: data.peakRankName,
			rankColor: data.peakRankColor,
			rr: nil,
			rrProgress: nil,
			actLabel: data.peakActLabel
		)
	}
	
	private var currentRankProgressCard: some View {
		VStack(alignment: .leading, spacing: 10) {
			HStack(spacing: 12) {
				rankIconView(currentRankImage, fallbackIcon: "chart.xyaxis.line", size: 38)
				
				VStack(alignment: .leading, spacing: 2) {
					Text("CURRENT RANK")
						.font(.system(size: 9.5, weight: .bold))
						.tracking(0.9)
						.foregroundStyle(.white.opacity(Double(0.45)))
					
					Text(data.currentRankName)
						.font(.system(size: 19, weight: .bold))
						.foregroundStyle(data.currentRankColor)
				}
				
				Spacer()
				
				VStack(alignment: .trailing, spacing: 2) {
					if let rr = data.currentRR {
						Text("\(rr) RR")
							.font(.system(size: 16, weight: .heavy, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(.white)
					}
					if let actLabel = data.currentActLabel {
						Text(actLabel)
							.font(.system(size: 9, weight: .semibold))
							.tracking(0.4)
							.foregroundStyle(.white.opacity(Double(0.45)))
					}
				}
			}
			
			if data.currentRR != nil {
				rrProgressBar(progress: data.currentRRProgress, tint: data.currentRankColor)
			}
		}
		.padding(.horizontal, 14)
		.padding(.vertical, 12)
		.background(Color.white.opacity(Double(0.055)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: 14, style: .continuous)
				.stroke(.white.opacity(Double(0.08)), lineWidth: 1)
		}
	}
	
	private var careerComparisonCard: some View {
		VStack(spacing: 10) {
			HStack(spacing: 0) {
				statColumn(value: "\(data.displayGames)", label: "ACT GAMES")
				Divider().frame(height: 28).overlay(.white.opacity(Double(0.10)))
				statColumn(value: "\(data.displayWins)", label: "ACT WINS")
				Divider().frame(height: 28).overlay(.white.opacity(Double(0.10)))
				statColumn(value: "\(data.displayWinRatePercent) %", label: "ACT WR")
			}
			
			Divider().overlay(.white.opacity(Double(0.08)))
			
			HStack(spacing: 0) {
				statColumn(value: "\(data.lifetimeGames)", label: "CAREER GAMES")
				Divider().frame(height: 28).overlay(.white.opacity(Double(0.10)))
				statColumn(value: "\(data.lifetimeWins)", label: "CAREER WINS")
				Divider().frame(height: 28).overlay(.white.opacity(Double(0.10)))
				statColumn(value: "\(data.lifetimeWinRatePercent) %", label: "CAREER WR")
			}
		}
		.padding(.vertical, 12)
		.background(Color.white.opacity(Double(0.055)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: 14, style: .continuous)
				.stroke(.white.opacity(Double(0.08)), lineWidth: 1)
		}
	}
	
	private func statsStrip(games: Int, wins: Int, winRate: Int) -> some View {
		HStack(spacing: 0) {
			statColumn(value: "\(games)", label: "GAMES")
			Divider().frame(height: 30).overlay(.white.opacity(Double(0.10)))
			statColumn(value: "\(wins)", label: "WINS")
			Divider().frame(height: 30).overlay(.white.opacity(Double(0.10)))
			statColumn(value: "\(winRate) %", label: "WIN RATE")
		}
		.padding(.vertical, 14)
		.background(Color.white.opacity(Double(0.055)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: 14, style: .continuous)
				.stroke(.white.opacity(Double(0.08)), lineWidth: 1)
		}
	}
	
	private func rrProgressBar(progress: Double, tint: Color, height: CGFloat = 5) -> some View {
		GeometryReader { geo in
			ZStack(alignment: .leading) {
				Capsule()
					.fill(Color.white.opacity(Double(0.10)))
				Capsule()
					.fill(tint)
					.frame(width: max(4, geo.size.width * CGFloat(progress)))
			}
		}
		.frame(height: height)
	}
	
	private func rankIconView(_ image: UIImage?, fallbackIcon: String, size: CGFloat) -> some View {
		Group {
			if let image {
				Image(uiImage: image)
					.resizable()
					.scaledToFit()
			} else {
				Image(systemName: fallbackIcon)
					.font(.system(size: size * 0.62, weight: .semibold))
					.foregroundStyle(badgeIconColor)
			}
		}
		.frame(width: size, height: size)
	}
	
	private func rankTile(
		rankImage: UIImage?,
		fallbackIcon: String,
		header: LocalizedStringKey,
		rankName: String,
		rankColor: Color,
		rr: Int?,
		rrProgress: Double?,
		actLabel: String?
	) -> some View {
		HStack(spacing: 10) {
			rankIconView(rankImage, fallbackIcon: fallbackIcon, size: 30)
			
			VStack(alignment: .leading, spacing: 2) {
				Text(header)
					.font(.system(size: 9, weight: .bold))
					.tracking(0.9)
					.foregroundStyle(.white.opacity(Double(0.45)))
				
				Text(rankName)
					.font(.system(size: 15, weight: .bold))
					.foregroundStyle(rankColor)
					.lineLimit(1)
					.minimumScaleFactor(0.65)
				
				if let rr {
					Text("\(rr) RR")
						.font(.system(size: 11, weight: .semibold))
						.monospacedDigit()
						.foregroundStyle(.white.opacity(Double(0.65)))
				}
				
				if let rrProgress, rr != nil {
					rrProgressBar(progress: rrProgress, tint: rankColor)
						.padding(.top, 2)
				}
				
				if let actLabel, !actLabel.isEmpty {
					Text(actLabel)
						.font(.system(size: 9, weight: .semibold))
						.tracking(0.4)
						.foregroundStyle(.white.opacity(Double(0.42)))
						.lineLimit(1)
						.minimumScaleFactor(0.8)
				}
			}
			
			Spacer(minLength: 0)
		}
		.padding(.horizontal, 12)
		.padding(.vertical, 10)
		.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
		.background(Color.white.opacity(Double(0.055)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: 14, style: .continuous)
				.stroke(.white.opacity(Double(0.08)), lineWidth: 1)
		}
	}
	
	private func statColumn(value: String, label: LocalizedStringKey) -> some View {
		VStack(spacing: 3) {
			Text(value)
				.font(.system(size: 19, weight: .bold, design: .rounded))
				.monospacedDigit()
				.foregroundStyle(.white)
			
			Text(label)
				.font(.system(size: 9.5, weight: .semibold))
				.tracking(0.6)
				.foregroundStyle(.white.opacity(Double(0.45)))
		}
		.frame(maxWidth: .infinity)
	}
}

struct SnapshotImageTarget {
	let asset: AssetImage
	let bucket: ImageBucket
}

enum SnapshotImageLoader {
	@MainActor
	static func preload(
		_ targets: [SnapshotImageTarget],
		using imageManager: ImageManager,
		existing: [AssetImage: UIImage]
	) async -> [AssetImage: UIImage] {
		var result = existing
		var missing: [SnapshotImageTarget] = []
		var seen: Set<AssetImage> = []
		for target in targets where result[target.asset] == nil && seen.insert(target.asset).inserted {
			if let cached = imageManager.cachedImage(for: target.asset, bucket: target.bucket) {
				result[target.asset] = cached
			} else {
				missing.append(target)
			}
		}
		guard !missing.isEmpty else { return result }
		
		await withTaskGroup(of: (AssetImage, UIImage?).self) { group in
			var nextIndex = 0
			let maxConcurrent = 4
			for _ in 0..<min(maxConcurrent, missing.count) {
				let target = missing[nextIndex]
				nextIndex += 1
				group.addTask {
					let loaded = await imageManager.awaitImage(for: target.asset, bucket: target.bucket)
					return (target.asset, loaded)
				}
			}
			for await (asset, loaded) in group {
				if let loaded {
					result[asset] = loaded
				}
				if nextIndex < missing.count {
					let nextTarget = missing[nextIndex]
					nextIndex += 1
					group.addTask {
						let loaded = await imageManager.awaitImage(for: nextTarget.asset, bucket: nextTarget.bucket)
						return (nextTarget.asset, loaded)
					}
				}
			}
		}
		return result
	}
}
