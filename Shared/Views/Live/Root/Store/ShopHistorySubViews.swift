import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct ResolvedShopSkinTile: Identifiable {
	var levelID: Weapon.Skin.Level.ID
	var resolved: ResolvedLevel
	var tierDisplayIcon: AssetImage?
	var tierColor: Color
	var image: AssetImage?
	var price: Int?
	
	var id: Weapon.Skin.Level.ID { levelID }
	
	static func resolve(
		levelIDs: [Weapon.Skin.Level.ID],
		prices: [Weapon.Skin.Level.ID: Int]?,
		assets: AssetCollection?
	) -> [ResolvedShopSkinTile] {
		guard let assets else { return [] }
		return levelIDs.compactMap { levelID in
			guard let resolved = assets.resolveSkin(levelID) else { return nil }
			let tier = resolved.skin.contentTierID.flatMap { assets.contentTiers[$0] }
			let tierColor = tier?.color?.opaque() ?? .accentColor
			let image = resolved.skin.chromas.first?.fullRender ?? resolved.displayIcon
			return ResolvedShopSkinTile(
				levelID: levelID,
				resolved: resolved,
				tierDisplayIcon: tier?.displayIcon,
				tierColor: tierColor,
				image: image,
				price: prices?[levelID]
			)
		}
	}
}

struct SkinWishlistHeartButton: View {
	let skinID: WeaponSkin.ID
	@EnvironmentObject private var wishlistManager: WishlistManager
	
	var body: some View {
		let isWishlisted = wishlistManager.contains(skinID)
		Button {
			wishlistManager.toggle(skinID)
		} label: {
			Image(systemName: isWishlisted ? "heart.fill" : "heart")
				.font(.caption.bold())
				.foregroundStyle(isWishlisted ? Color.valorantRed : Color.secondary.opacity(Double(0.6)))
				.frame(width: 28, height: 28)
				.contentShape(Circle())
		}
		.buttonStyle(.reconCardPress)
		.accessibilityLabel(isWishlisted ? LocalizedStringKey("Remove from Wishlist") : LocalizedStringKey("Add to Wishlist"))
	}
}

struct ShopHistoryTwoColumnGrid<Item: Identifiable, Content: View>: View {
	let items: [Item]
	@ViewBuilder let content: (Item) -> Content
	
	var body: some View {
		let rowStarts = Array(stride(from: 0, to: items.count, by: 2))
		VStack(spacing: 10) {
			ForEach(rowStarts, id: \.self) { start in
				HStack(alignment: .top, spacing: 10) {
					content(items[start])
						.frame(maxWidth: .infinity)
					if start + 1 < items.count {
						content(items[start + 1])
							.frame(maxWidth: .infinity)
					} else {
						Color.clear
							.frame(maxWidth: .infinity)
					}
				}
			}
		}
	}
}

struct ShopHistorySkinTile: View {
	let tile: ResolvedShopSkinTile
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		NavigationLink {
			SkinDetailsView(skin: tile.resolved.skin)
		} label: {
			VStack(alignment: .leading, spacing: 8) {
				HStack {
					tile.tierDisplayIcon?.view(bucket: .icon)
						.frame(width: 16, height: 16)
					Spacer()
				}
				.frame(height: 20)
				
				tile.image?.view(bucket: .icon)
					.frame(height: 52)
					.frame(maxWidth: .infinity)
				
				Text(tile.resolved.skin.displayName)
					.font(.caption.weight(.semibold))
					.foregroundColor(tile.tierColor, adjustedFor: colorScheme)
					.lineLimit(2)
					.multilineTextAlignment(.leading)
				
				if let price = tile.price {
					HStack {
						Spacer()
						CurrencyLabel(amount: price, currencyID: .valorantPoints)
							.font(.caption.weight(.semibold))
							.foregroundStyle(.secondary)
					}
				}
			}
			.padding(12)
			.frame(maxWidth: .infinity, minHeight: tile.price != nil ? 148 : 130, alignment: .topLeading)
			.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme, accentTint: tile.tierColor)
			.overlay {
				RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous)
					.strokeBorder(tile.tierColor.opacity(Double(colorScheme == .dark ? 0.34 : 0.26)), lineWidth: 0.75)
			}
		}
		.buttonStyle(.reconCardPress)
		.overlay(alignment: .topTrailing) {
			SkinWishlistHeartButton(skinID: tile.resolved.skin.id)
				.padding(6)
		}
	}
}

struct ShopHistoryBundleCard: View {
	let bundle: RecordedBundle
	var contextText: String? = nil
	var isActiveBadge: Bool = false
	
	@Environment(\.assets) private var assets
	@Environment(\.assetManager) private var assetManager
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		let info = assets?.bundles[bundle.assetID]
		let saved = max(0, bundle.baseTotalPrice - bundle.totalPrice)
		let shape = RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
		
		NavigationLink {
			BundleDetailsView(recordedBundle: bundle, historyContextText: contextText)
		} label: {
			if let info {
				Color.secondaryGroupedBackground
					.aspectRatio(16.0 / 9.0, contentMode: .fit)
					.frame(maxWidth: .infinity)
					.overlay {
						info.displayIcon.view(aspectRatio: 16.0 / 9.0, bucket: .medium)
							.scaledToFill()
					}
					.clipped()
					.overlay {
						LinearGradient(
							stops: [
								.init(color: .clear, location: 0.18),
								.init(color: .black.opacity(Double(0.42)), location: 0.56),
								.init(color: .black.opacity(Double(0.88)), location: 1.0),
							],
							startPoint: .top,
							endPoint: .bottom
						)
					}
					.overlay(alignment: .topLeading) {
						if isActiveBadge || contextText != nil {
							HStack(spacing: 5) {
								Image(systemName: isActiveBadge ? "sparkles" : "clock")
								if isActiveBadge {
									Text("Active Bundle")
								} else if let contextText {
									Text(contextText)
								}
							}
							.font(.caption2.weight(.semibold))
							.foregroundStyle(.white)
							.padding(.horizontal, 9)
							.padding(.vertical, 4)
							.background(
								(isActiveBadge ? Color.accentColor : Color.black.opacity(Double(0.55))),
								in: Capsule()
							)
							.padding(10)
						}
					}
					.overlay(alignment: .topTrailing) {
						if saved > 0 {
							Text("-\(saved.formatted())")
								.font(.caption2.weight(.bold).monospacedDigit())
								.foregroundStyle(.white)
								.padding(.horizontal, 8)
								.padding(.vertical, 4)
								.background(Color.valorantPositive.opacity(Double(0.85)), in: Capsule())
								.padding(10)
						}
					}
					.overlay(alignment: .bottomLeading) {
						HStack(alignment: .bottom, spacing: 10) {
							VStack(alignment: .leading, spacing: 2) {
								Text(info.displayName)
									.font(.headline.weight(.bold))
									.foregroundStyle(.white)
									.lineLimit(1)
								
								if let subtext = info.extraDescription, !subtext.isEmpty {
									Text(subtext)
										.font(.caption2)
										.foregroundStyle(.white.opacity(Double(0.78)))
										.lineLimit(1)
								} else if !bundle.items.isEmpty {
									Text("\(bundle.items.count) items")
										.font(.caption2)
										.foregroundStyle(.white.opacity(Double(0.78)))
								}
							}
							
							Spacer(minLength: 8)
							
							HStack(spacing: 5) {
								CurrencyLabel(amount: bundle.totalPrice, currencyID: bundle.currencyID)
									.font(.caption.weight(.bold))
								Image(systemName: "chevron.right")
									.font(.caption2.weight(.bold))
									.foregroundStyle(.white.opacity(Double(0.78)))
							}
							.foregroundStyle(.white)
							.padding(.horizontal, 10)
							.padding(.vertical, 6)
							.background(Color.accentColor, in: Capsule())
						}
						.padding(12)
					}
					.clipShape(shape)
					.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
			} else {
				HStack(spacing: 12) {
					Image(systemName: "bag.fill")
						.font(.system(size: 18, weight: .semibold))
						.foregroundStyle(Color.accentColor)
						.frame(width: 44, height: 44)
						.background(Color.accentColor.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
					
					VStack(alignment: .leading, spacing: 3) {
						Text("Featured Bundle")
							.font(.subheadline.weight(.bold))
							.foregroundStyle(.primary)
						
						if let contextText {
							Text(contextText)
								.font(.caption)
								.foregroundStyle(.secondary)
						} else if !bundle.items.isEmpty {
							Text("\(bundle.items.count) items")
								.font(.caption)
								.foregroundStyle(.secondary)
						}
					}
					
					Spacer(minLength: 8)
					
					if bundle.totalPrice > 0 {
						CurrencyLabel(amount: bundle.totalPrice, currencyID: bundle.currencyID)
							.font(.subheadline.weight(.bold))
							.foregroundStyle(.primary)
					}
					
					Image(systemName: "chevron.right")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.tertiary)
				}
				.padding(14)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
		}
		.buttonStyle(.reconCardPress)
		.task(id: bundle.assetID) {
			if assets?.bundles[bundle.assetID] == nil {
				await assetManager?.fetchMissingBundleIfNeeded(id: bundle.assetID)
			}
		}
	}
}

struct ShopHistoryAccessoryStrip: View {
	let offers: [RecordedAccessoryOffer]
	
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var previewingCard: PlayerCardInfo?
	@State private var inspectingBuddy: BuddyLevel?
	@State private var previewingTitle: PlayerTitleInfo?
	
	private enum ResolvedAccessory: Identifiable {
		case card(id: String, card: PlayerCardInfo, cost: Int?)
		case buddy(id: String, buddy: BuddyInfo, levelID: Weapon.Buddy.Level.ID, cost: Int?)
		case spray(id: String, spray: SprayInfo, cost: Int?)
		case flex(id: String, flex: FlexInfo, cost: Int?)
		case title(id: String, title: PlayerTitleInfo, cost: Int?)
		
		var id: String {
			switch self {
			case .card(let id, _, _),
				 .buddy(let id, _, _, _),
				 .spray(let id, _, _),
				 .flex(let id, _, _),
				 .title(let id, _, _):
				return id
			}
		}
	}
	
	private var resolvedItems: [ResolvedAccessory] {
		guard let assets else { return [] }
		return offers.compactMap { offer in
			if let card = offer.card, let info = assets.playerCards[card] {
				return .card(id: "card-\(offer.itemID)", card: info, cost: offer.cost)
			}
			if let buddyLevel = offer.buddy, let info = assets.resolveBuddy(buddyLevel) {
				return .buddy(id: "buddy-\(offer.itemID)", buddy: info, levelID: buddyLevel, cost: offer.cost)
			}
			if let spray = offer.spray, let info = assets.sprays[spray] {
				return .spray(id: "spray-\(offer.itemID)", spray: info, cost: offer.cost)
			}
			if let totem = offer.totem, let info = assets.flex[totem] {
				return .flex(id: "flex-\(offer.itemID)", flex: info, cost: offer.cost)
			}
			if let title = offer.title, let info = assets.playerTitles[title] {
				return .title(id: "title-\(offer.itemID)", title: info, cost: offer.cost)
			}
			return nil
		}
	}
	
	var body: some View {
		let items = resolvedItems
		if !items.isEmpty {
			ScrollView(.horizontal, showsIndicators: false) {
				HStack(spacing: 10) {
					ForEach(items) { item in
						accessoryChip(for: item)
					}
				}
				.padding(.vertical, 2)
			}
			.sheet(item: $previewingCard) { card in
				PlayerCardFormatsPreviewSheet(card: card)
			}
			.sheet(item: $inspectingBuddy) { level in
				BuddyInspectorSheet(buddy: level.buddy, level: level)
			}
			.sheet(item: $previewingTitle) { title in
				PlayerTitlePreviewSheet(title: title)
			}
		}
	}
	
	@ViewBuilder
	private func accessoryChip(for item: ResolvedAccessory) -> some View {
		switch item {
		case .card(_, let card, let cost):
			Button {
				previewingCard = card
			} label: {
				chipBody(
					title: card.displayName,
					subtitle: "Player Card",
					cost: cost,
					icon: {
						card.smallArt.view(bucket: .icon)
							.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
					}
				)
			}
			.buttonStyle(.reconCardPress)
			
		case .buddy(_, let buddy, let levelID, let cost):
			Button {
				inspectingBuddy = BuddyLevel(id: levelID, buddy: buddy)
			} label: {
				chipBody(
					title: buddy.displayName,
					subtitle: "Gun Buddy",
					cost: cost,
					icon: {
						buddy.displayIcon.view(bucket: .icon)
					}
				)
			}
			.buttonStyle(.reconCardPress)
			
		case .spray(_, let spray, let cost):
			NavigationLink {
				ExpressionDetailsView(subject: .spray(spray))
			} label: {
				chipBody(
					title: spray.displayName,
					subtitle: "Spray",
					cost: cost,
					icon: {
						spray.bestIcon.view(bucket: .icon)
					}
				)
			}
			.buttonStyle(.reconCardPress)
			
		case .flex(_, let flex, let cost):
			NavigationLink {
				ExpressionDetailsView(subject: .totem(flex))
			} label: {
				chipBody(
					title: flex.displayName,
					subtitle: "Flex",
					cost: cost,
					icon: {
						flex.displayIcon?.view(bucket: .icon)
					}
				)
			}
			.buttonStyle(.reconCardPress)
			
		case .title(_, let title, let cost):
			Button {
				previewingTitle = title
			} label: {
				chipBody(
					title: title.titleText ?? title.displayName ?? String(localized: "Title"),
					subtitle: "Player Title",
					cost: cost,
					icon: {
						Image.bundledAsset("Player Title", renderingMode: .template)
							.resizable()
							.scaledToFit()
							.foregroundStyle(.secondary)
							.padding(7)
					}
				)
			}
			.buttonStyle(.reconCardPress)
		}
	}
	
	private func chipBody<IconView: View>(
		title: String,
		subtitle: LocalizedStringKey,
		cost: Int?,
		@ViewBuilder icon: () -> IconView
	) -> some View {
		HStack(spacing: 10) {
			icon()
				.frame(width: 40, height: 40)
				.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
				.clipShape(RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
			
			VStack(alignment: .leading, spacing: 2) {
				Text(title)
					.font(.caption.weight(.semibold))
					.foregroundStyle(.primary)
					.lineLimit(1)
				
				if let cost {
					HStack(spacing: 4) {
						Text(subtitle)
						Text("·")
						CurrencyLabel(amount: cost, currencyID: .kingdomCredits)
					}
					.font(.caption2)
					.foregroundStyle(.secondary)
					.lineLimit(1)
				} else {
					Text(subtitle)
						.font(.caption2)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
			}
			
			Image(systemName: "chevron.right")
				.font(.caption2.weight(.semibold))
				.foregroundStyle(.tertiary)
		}
		.padding(.horizontal, 10)
		.padding(.vertical, 8)
		.frame(minWidth: 185, maxWidth: 235, alignment: .leading)
		.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme)
	}
}

struct ShopHistoryAccessoryList: View {
	let offers: [RecordedAccessoryOffer]
	@State private var fullscreenImages: AssetImageCollection?
	
	var body: some View {
		VStack(spacing: 10) {
			ForEach(Array(offers.enumerated()), id: \.offset) { _, offer in
				StoreItemView(item: offer, fullscreenImages: $fullscreenImages) {
					if let cost = offer.cost {
						CurrencyLabel(amount: cost, currencyID: .kingdomCredits)
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(.secondary)
					}
				}
			}
		}
		.lightbox(for: $fullscreenImages)
	}
}

struct ShopHistoryDayContentView: View {
	let day: ShopHistoryDay
	var fallbackBundles: [RecordedBundle] = []
	
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var dailyTiles: [ResolvedShopSkinTile] = []
	@State private var nightMarketTiles: [ResolvedShopSkinTile] = []
	
	private struct ResolveKey: Equatable {
		var dayID: String
		var offerLevels: [Weapon.Skin.Level.ID]
		var offerPrices: [Weapon.Skin.Level.ID: Int]?
		var nmLevels: [Weapon.Skin.Level.ID]?
		var nmPrices: [Weapon.Skin.Level.ID: Int]?
		var assetVersion: AssetVersion?
	}
	
	private var effectiveBundles: [RecordedBundle] {
		if let recorded = day.bundles, !recorded.isEmpty {
			return recorded
		}
		return fallbackBundles
	}
	
	var body: some View {
		VStack(alignment: .leading, spacing: 18) {
			VStack(alignment: .leading, spacing: 10) {
				ReconSectionHeader("Daily Offers", systemImage: "sparkles") {
					if day.isCurrentlyActive, let expiry = day.expiryDate {
						HStack(spacing: 4) {
							Image(systemName: "clock")
							CountdownText(target: expiry)
						}
						.font(.caption.weight(.semibold))
						.foregroundStyle(.secondary)
					} else {
						Text(day.rotationDisplayDate.formatted(date: .abbreviated, time: .omitted))
							.font(.caption2)
							.foregroundStyle(.secondary)
					}
				}
				
				if !dailyTiles.isEmpty {
					ShopHistoryTwoColumnGrid(items: dailyTiles) { tile in
						ShopHistorySkinTile(tile: tile)
					}
					.padding(12)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				}
			}
			
			if !effectiveBundles.isEmpty {
				VStack(alignment: .leading, spacing: 10) {
					ReconSectionHeader("Featured Bundle", systemImage: "bag.fill") {
						if effectiveBundles.count > 1 {
							Text("\(effectiveBundles.count)")
								.font(.caption.weight(.bold).monospacedDigit())
								.foregroundStyle(.secondary)
						}
					}
					
					ForEach(effectiveBundles) { bundle in
						ShopHistoryBundleCard(
							bundle: bundle,
							contextText: day.rotationDisplayDate.formatted(date: .abbreviated, time: .omitted),
							isActiveBadge: day.isCurrentlyActive
						)
					}
				}
			}
			
			if !nightMarketTiles.isEmpty {
				VStack(alignment: .leading, spacing: 10) {
					ReconSectionHeader("Night Market", systemImage: "moon.stars.fill") {
						Text("\(nightMarketTiles.count)")
							.font(.caption.weight(.bold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
					
					ShopHistoryTwoColumnGrid(items: nightMarketTiles) { tile in
						ShopHistorySkinTile(tile: tile)
					}
					.padding(12)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: .valorantGold)
				}
			}
			
			if let accessories = day.accessoryOffers, !accessories.isEmpty {
				VStack(alignment: .leading, spacing: 10) {
					ReconSectionHeader("Accessory Shop", systemImage: "tag.fill") {
						Text("\(accessories.count)")
							.font(.caption.weight(.bold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
					
					ShopHistoryAccessoryList(offers: accessories)
				}
			}
		}
		.task(id: ResolveKey(
			dayID: day.id,
			offerLevels: day.offerSkinLevelIDs,
			offerPrices: day.offerPrices,
			nmLevels: day.nightMarketLevelIDs,
			nmPrices: day.nightMarketPrices,
			assetVersion: assets?.version
		)) {
			dailyTiles = ResolvedShopSkinTile.resolve(
				levelIDs: day.offerSkinLevelIDs,
				prices: day.offerPrices,
				assets: assets
			)
			if let nm = day.nightMarketLevelIDs, !nm.isEmpty {
				nightMarketTiles = ResolvedShopSkinTile.resolve(
					levelIDs: nm,
					prices: day.nightMarketPrices,
					assets: assets
				)
			} else {
				nightMarketTiles = []
			}
		}
	}
}

struct ShopHistoryDayDetailView: View {
	let day: ShopHistoryDay
	var fallbackBundles: [RecordedBundle] = []
	
	var body: some View {
		ScrollView {
			ShopHistoryDayContentView(day: day, fallbackBundles: fallbackBundles)
				.padding(.horizontal, 16)
				.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle(day.rotationDisplayDate.formatted(date: .abbreviated, time: .omitted))
		.navigationBarTitleDisplayMode(.inline)
	}
}

struct ShopHistoryDaySummary: Identifiable {
	var day: ShopHistoryDay
	var fallbackBundles: [RecordedBundle]
	var skins: [SkinSummary]
	var bundleNames: [String]
	var hasNightMarket: Bool
	var accessoryCount: Int
	var formattedDate: String
	var searchableText: String
	
	var id: String { "\(day.accountID.rawID)-\(day.id)" }
	
	struct SkinSummary: Identifiable {
		var id: Weapon.Skin.Level.ID
		var skinName: String
		var weaponName: String
		var image: AssetImage?
		var tierColor: Color
	}
	
	static func build(
		for day: ShopHistoryDay,
		fallbackBundles: [RecordedBundle],
		assets: AssetCollection?
	) -> ShopHistoryDaySummary {
		let skins: [SkinSummary] = day.offerSkinLevelIDs.compactMap { levelID in
			guard let resolved = assets?.resolveSkin(levelID) else { return nil }
			let tier = resolved.skin.contentTierID.flatMap { assets?.contentTiers[$0] }
			let tierColor = tier?.color?.opaque() ?? .accentColor
			let image = resolved.skin.chromas.first?.fullRender ?? resolved.displayIcon
			return SkinSummary(
				id: levelID,
				skinName: resolved.skin.displayName,
				weaponName: resolved.weapon.displayName,
				image: image,
				tierColor: tierColor
			)
		}
		let bundles = (day.bundles?.isEmpty == false) ? (day.bundles ?? []) : fallbackBundles
		let bundleNames = bundles.compactMap { assets?.bundles[$0.assetID]?.displayName }
		let formattedDate = day.rotationDisplayDate.formatted(date: .abbreviated, time: .omitted)
		let searchableText = (skins.flatMap { [$0.skinName, $0.weaponName] } + bundleNames)
			.joined(separator: "\n")
			.lowercased()
		return ShopHistoryDaySummary(
			day: day,
			fallbackBundles: fallbackBundles,
			skins: skins,
			bundleNames: bundleNames,
			hasNightMarket: !(day.nightMarketLevelIDs ?? []).isEmpty,
			accessoryCount: day.accessoryOffers?.count ?? 0,
			formattedDate: formattedDate,
			searchableText: searchableText
		)
	}
}

struct ShopHistoryCompactDayRow: View {
	let summary: ShopHistoryDaySummary
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		NavigationLink {
			ShopHistoryDayDetailView(day: summary.day, fallbackBundles: summary.fallbackBundles)
		} label: {
			VStack(alignment: .leading, spacing: 10) {
				HStack(spacing: 6) {
					Text(summary.formattedDate)
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.primary)
					
					if summary.day.isCurrentlyActive {
						badge("Today", tint: .accentColor)
					}
					if !summary.fallbackBundles.isEmpty || !(summary.day.bundles ?? []).isEmpty {
						badge("Bundle", tint: .valorantBlue)
					}
					if summary.hasNightMarket {
						badge("NM", tint: .valorantGold)
					}
					if summary.accessoryCount > 0 {
						badge("Acc", tint: .secondary)
					}
					
					Spacer()
					
					Image(systemName: "chevron.right")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.tertiary)
				}
				
				HStack(spacing: 6) {
					ForEach(summary.skins.prefix(4)) { skin in
						VStack(spacing: 4) {
							skin.image?.view(bucket: .icon)
								.frame(height: 26)
								.frame(maxWidth: .infinity)
							
							Text(skin.skinName)
								.font(.system(size: 10, weight: .medium))
								.foregroundStyle(.secondary)
								.lineLimit(1)
						}
						.padding(.horizontal, 6)
						.padding(.vertical, 6)
						.frame(maxWidth: .infinity)
						.background(
							skin.tierColor.opacity(Double(colorScheme == .dark ? 0.14 : 0.08)),
							in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
						)
					}
				}
			}
			.padding(12)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		}
		.buttonStyle(.reconCardPress)
	}
	
	private func badge(_ text: LocalizedStringKey, tint: Color) -> some View {
		Text(text)
			.font(.system(size: 10, weight: .bold))
			.foregroundStyle(tint)
			.padding(.horizontal, 6)
			.padding(.vertical, 2)
			.background(tint.opacity(Double(0.14)), in: Capsule())
	}
}

struct ShopHistoryDailyListView: View {
	@EnvironmentObject private var shopHistoryStore: ShopHistoryStore
	@EnvironmentObject private var accountManager: AccountManager
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var search = ""
	@State private var displayLimit = 30
	@State private var allSummaries: [ShopHistoryDaySummary] = []
	@State private var filteredSummaries: [ShopHistoryDaySummary] = []
	
	private struct BuildKey: Equatable {
		var revision: Int
		var accountID: User.ID?
		var assetVersion: AssetVersion?
	}
	
	var body: some View {
		ScrollView {
			LazyVStack(spacing: 10) {
				let visible = Array(filteredSummaries.prefix(displayLimit))
				if visible.isEmpty {
					VStack(spacing: 8) {
						Image(systemName: "magnifyingglass")
							.font(.title2)
							.foregroundStyle(.secondary)
						Text(search.isEmpty ? LocalizedStringKey("No Daily Shops Recorded") : LocalizedStringKey("No Matching Rotations"))
							.font(.headline)
					}
					.frame(maxWidth: .infinity)
					.padding(28)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				} else {
					ForEach(Array(visible.enumerated()), id: \.element.id) { index, summary in
						ShopHistoryCompactDayRow(summary: summary)
							.onAppear {
								if index >= visible.count - 6, filteredSummaries.count > displayLimit {
									displayLimit += 30
								}
							}
					}
					
					if filteredSummaries.count > displayLimit {
						Button {
							displayLimit += 30
						} label: {
							Text("Load More (\(filteredSummaries.count - displayLimit) remaining)")
								.font(.subheadline.weight(.semibold))
								.foregroundStyle(Color.accentColor)
								.frame(maxWidth: .infinity)
								.padding(.vertical, 12)
								.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
						}
						.buttonStyle(.reconCardPress)
					}
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.searchable(text: $search, prompt: Text("Search skins, weapons, or bundles"))
		.navigationTitle("Daily Offers")
		.navigationBarTitleDisplayMode(.inline)
		.task(id: BuildKey(
			revision: shopHistoryStore.revision,
			accountID: accountManager.activeAccount?.id,
			assetVersion: assets?.version
		)) {
			let accountID = accountManager.activeAccount?.id
			let allDaysSnapshot = shopHistoryStore.days
			let assetsSnapshot = assets
			let built = await Task.detached(priority: .userInitiated) {
				let accountDays = ShopHistoryStore.computeDays(from: allDaysSnapshot, for: accountID)
				let index = ShopHistoryStore.computeCalendarIndex(from: allDaysSnapshot, accountID: accountID)
				return accountDays.map { day in
					ShopHistoryDaySummary.build(
						for: day,
						fallbackBundles: index.bundlesByDayID[day.id] ?? [],
						assets: assetsSnapshot
					)
				}
			}.value
			guard !Task.isCancelled else { return }
			allSummaries = built
			applyFilter()
		}
		.task(id: search) {
			if !search.isEmpty {
				try? await Task.sleep(nanoseconds: 120_000_000)
				if Task.isCancelled { return }
			}
			displayLimit = 30
			applyFilter()
		}
	}
	
	private func applyFilter() {
		let needle = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
		guard !needle.isEmpty else {
			filteredSummaries = allSummaries
			return
		}
		filteredSummaries = allSummaries.filter { $0.searchableText.contains(needle) }
	}
}

struct ShopHistoryBundlesView: View {
	@EnvironmentObject private var shopHistoryStore: ShopHistoryStore
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var search = ""
	@State private var displayLimit = 15
	@State private var allModels: [BundleRowModel] = []
	@State private var filteredModels: [BundleRowModel] = []
	
	private struct BuildKey: Equatable {
		var revision: Int
		var assetVersion: AssetVersion?
	}
	
	private struct BundleRowModel: Identifiable {
		var id: StoreBundle.Asset.ID { entry.id }
		var entry: BundleHistoryEntry
		var contextText: String
		var searchableText: String
	}
	
	var body: some View {
		ScrollView {
			VStack(spacing: 14) {
				let displayed = Array(filteredModels.prefix(displayLimit))
				if displayed.isEmpty {
					VStack(spacing: 10) {
						Image(systemName: "bag")
							.font(.system(size: 34, weight: .light))
							.foregroundStyle(Color.accentColor)
						Text(allModels.isEmpty ? LocalizedStringKey("No Bundle History Yet") : LocalizedStringKey("No Matching Bundles"))
							.font(.headline)
						Text(allModels.isEmpty
							? LocalizedStringKey("Featured bundles are archived automatically whenever you check your Store in Recon Bolt.")
							: LocalizedStringKey("Try searching for another bundle or skin name."))
							.font(.subheadline)
							.foregroundStyle(.secondary)
							.multilineTextAlignment(.center)
					}
					.frame(maxWidth: .infinity)
					.padding(24)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				} else {
					LazyVStack(spacing: 14) {
						ForEach(displayed) { model in
							ShopHistoryBundleCard(
								bundle: model.entry.bundle,
								contextText: model.contextText,
								isActiveBadge: model.entry.isCurrentlyActive
							)
						}
					}
					
					if filteredModels.count > displayLimit {
						Button {
							displayLimit += 15
						} label: {
							Text("Show More (\(filteredModels.count - displayLimit) remaining)")
								.font(.subheadline.weight(.semibold))
								.foregroundStyle(Color.accentColor)
								.frame(maxWidth: .infinity)
								.padding(.vertical, 12)
								.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
						}
						.buttonStyle(.plain)
					}
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.searchable(text: $search, prompt: Text("Search bundles or items"))
		.navigationTitle("Bundles")
		.navigationBarTitleDisplayMode(.inline)
		.task(id: BuildKey(revision: shopHistoryStore.revision, assetVersion: assets?.version)) {
			let allDaysSnapshot = shopHistoryStore.days
			let assetsSnapshot = assets
			let built = await Task.detached(priority: .userInitiated) {
				let entries = ShopHistoryStore.computeBundleHistory(from: allDaysSnapshot)
				let cal = Calendar.current
				return entries.map { entry in
					BundleRowModel(
						entry: entry,
						contextText: Self.dateRangeLabel(for: entry, calendar: cal),
						searchableText: Self.buildSearchableText(for: entry, assets: assetsSnapshot)
					)
				}
			}.value
			guard !Task.isCancelled else { return }
			allModels = built
			applyFilter()
		}
		.task(id: search) {
			if !search.isEmpty {
				try? await Task.sleep(nanoseconds: 120_000_000)
				guard !Task.isCancelled else { return }
			}
			displayLimit = 15
			applyFilter()
		}
	}
	
	private func applyFilter() {
		guard !search.isEmpty else {
			filteredModels = allModels
			return
		}
		filteredModels = allModels.filter {
			$0.searchableText.localizedCaseInsensitiveContains(search)
		}
	}
	
	private nonisolated static func buildSearchableText(for entry: BundleHistoryEntry, assets: AssetCollection?) -> String {
		guard let assets else { return "" }
		var parts: [String] = []
		if let info = assets.bundles[entry.bundle.assetID] {
			parts.append(info.displayName)
			if let extra = info.extraDescription, !extra.isEmpty {
				parts.append(extra)
			}
		}
		for item in entry.bundle.items {
			if let skinLevel = item.skinLevel, let resolved = assets.resolveSkin(skinLevel) {
				parts.append(resolved.skin.displayName)
				parts.append(resolved.weapon.displayName)
			} else if let buddy = item.buddy, let info = assets.resolveBuddy(buddy) {
				parts.append(info.displayName)
			} else if let card = item.card, let info = assets.playerCards[card] {
				parts.append(info.displayName)
			} else if let spray = item.spray, let info = assets.sprays[spray] {
				parts.append(info.displayName)
			} else if let title = item.title, let info = assets.playerTitles[title] {
				if let text = info.titleText ?? info.displayName {
					parts.append(text)
				}
			} else if let totem = item.totem, let info = assets.flex[totem] {
				parts.append(info.displayName)
			}
		}
		return parts.joined(separator: "\n")
	}
	
	private nonisolated static func dateRangeLabel(for entry: BundleHistoryEntry, calendar: Calendar) -> String {
		if calendar.isDate(entry.firstSeenDate, inSameDayAs: entry.lastSeenDate) {
			return entry.lastSeenDate.formatted(date: .abbreviated, time: .omitted)
		}
		let start = entry.firstSeenDate.formatted(.dateTime.day().month(.abbreviated))
		let end = entry.lastSeenDate.formatted(.dateTime.day().month(.abbreviated))
		return "\(start) – \(end)"
	}
}

struct SkinSeenRowModel: Identifiable {
	var id: WeaponSkin.ID { stat.id }
	var stat: SkinFrequencyStat
	var subtitle: String
	var countText: String
	var relativeDateText: String
	var image: AssetImage?
	var isWishlisted: Bool
	
	static func build(
		from stat: SkinFrequencyStat,
		isWishlisted: Bool,
		referenceDate: Date = Date(),
		calendar: Calendar = .current
	) -> SkinSeenRowModel {
		let subtitle: String
		if let avgDays = stat.averageIntervalDays {
			subtitle = avgDays == 1
				? String(localized: "Usually every 1 day")
				: String(localized: "Usually every \(avgDays) days")
		} else {
			subtitle = stat.weapon.displayName
		}
		return SkinSeenRowModel(
			stat: stat,
			subtitle: subtitle,
			countText: "\(stat.count)×",
			relativeDateText: ShopHistoryRelativeDateFormatter.label(for: stat.lastSeenDate, referenceDate: referenceDate, calendar: calendar),
			image: stat.skin.chromas.first?.fullRender ?? stat.skin.displayIcon ?? stat.skin.levels.first?.displayIcon,
			isWishlisted: isWishlisted
		)
	}
}

struct AccessorySeenRowModel: Identifiable {
	var id: String { stat.id }
	var stat: AccessoryFrequencyStat
	var subtitle: String
	var countText: String
	var relativeDateText: String
	var isWishlisted: Bool
	
	static func build(
		from stat: AccessoryFrequencyStat,
		isWishlisted: Bool,
		referenceDate: Date = Date(),
		calendar: Calendar = .current
	) -> AccessorySeenRowModel {
		let subtitle: String
		if let avgDays = stat.averageIntervalDays {
			subtitle = String(localized: "\(stat.categoryLabel) · every \(avgDays)d")
		} else {
			subtitle = stat.categoryLabel
		}
		return AccessorySeenRowModel(
			stat: stat,
			subtitle: subtitle,
			countText: "\(stat.count)×",
			relativeDateText: ShopHistoryRelativeDateFormatter.label(for: stat.lastSeenDate, referenceDate: referenceDate, calendar: calendar),
			isWishlisted: isWishlisted
		)
	}
}

private enum ShopHistoryRelativeDateFormatter {
	static func label(for date: Date, referenceDate: Date = Date(), calendar: Calendar = .current) -> String {
		if calendar.isDateInToday(date) { return String(localized: "Today") }
		if calendar.isDateInYesterday(date) { return String(localized: "Yesterday") }
		let days = max(2, calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: referenceDate)).day ?? 2)
		return String(localized: "\(days) days ago")
	}
}

struct ShopHistorySkinsSeenView: View {
	enum SortMode: String, CaseIterable, Identifiable {
		case mostSeen = "Most Seen"
		case recent = "Recent"
		case alphabetical = "A–Z"
		
		var id: String { rawValue }
		
		var localizedTitle: String {
			switch self {
			case .mostSeen: return String(localized: "Most Seen")
			case .recent: return String(localized: "Recent")
			case .alphabetical: return String(localized: "A–Z")
			}
		}
	}
	
	@EnvironmentObject private var shopHistoryStore: ShopHistoryStore
	@EnvironmentObject private var accountManager: AccountManager
	@EnvironmentObject private var wishlistManager: WishlistManager
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var search = ""
	@State private var sortMode: SortMode = .mostSeen
	@State private var displayLimit = 25
	@State private var allModels: [SkinSeenRowModel] = []
	@State private var visibleModels: [SkinSeenRowModel] = []
	
	private struct BuildKey: Equatable {
		var revision: Int
		var accountID: User.ID?
		var assetVersion: AssetVersion?
		var wishlistCount: Int
	}
	
	var body: some View {
		ScrollView {
			VStack(spacing: 12) {
				Picker("Sort", selection: $sortMode) {
					ForEach(SortMode.allCases) { mode in
						Text(mode.localizedTitle).tag(mode)
					}
				}
				.pickerStyle(.segmented)
				
				let displayed = Array(visibleModels.prefix(displayLimit))
				if displayed.isEmpty {
					VStack(spacing: 8) {
						Image(systemName: "magnifyingglass")
							.font(.title2)
							.foregroundStyle(.secondary)
						Text("No Skins Found")
							.font(.headline)
					}
					.frame(maxWidth: .infinity)
					.padding(28)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				} else {
					LazyVStack(spacing: 8) {
						ForEach(displayed) { model in
							SkinSeenRow(model: model)
						}
					}
					
					if visibleModels.count > displayLimit {
						Button {
							displayLimit += 25
						} label: {
							Text("Show More (\(visibleModels.count - displayLimit) remaining)")
								.font(.subheadline.weight(.semibold))
								.foregroundStyle(Color.accentColor)
								.frame(maxWidth: .infinity)
								.padding(.vertical, 12)
								.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
						}
						.buttonStyle(.plain)
					}
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.searchable(text: $search, prompt: Text("Search seen skins"))
		.navigationTitle("Skins Seen")
		.navigationBarTitleDisplayMode(.inline)
		.task(id: BuildKey(
			revision: shopHistoryStore.revision,
			accountID: accountManager.activeAccount?.id,
			assetVersion: assets?.version,
			wishlistCount: wishlistManager.entries.count
		)) {
			let allDaysSnapshot = shopHistoryStore.days
			let accountID = accountManager.activeAccount?.id
			let assetsSnapshot = assets
			let wishlistedIDs = Set(wishlistManager.entries.compactMap { $0.kind == .skin ? $0.skinID : nil })
			let built = await Task.detached(priority: .userInitiated) {
				let stats = ShopHistoryStore.computeSkinFrequencies(
					from: allDaysSnapshot,
					accountID: accountID,
					assets: assetsSnapshot
				)
				let now = Date()
				let cal = Calendar.current
				return stats.map {
					SkinSeenRowModel.build(
						from: $0,
						isWishlisted: wishlistedIDs.contains($0.skin.id),
						referenceDate: now,
						calendar: cal
					)
				}
			}.value
			guard !Task.isCancelled else { return }
			allModels = built
			applyFilterAndSort()
		}
		.task(id: search) {
			if !search.isEmpty {
				try? await Task.sleep(nanoseconds: 120_000_000)
				guard !Task.isCancelled else { return }
			}
			displayLimit = 25
			applyFilterAndSort()
		}
		.onChange(of: sortMode) { _ in
			displayLimit = 25
			applyFilterAndSort()
		}
	}
	
	private func applyFilterAndSort() {
		let filtered: [SkinSeenRowModel]
		if search.isEmpty {
			filtered = allModels
		} else {
			filtered = allModels.filter {
				$0.stat.skin.displayName.localizedCaseInsensitiveContains(search)
					|| $0.stat.weapon.displayName.localizedCaseInsensitiveContains(search)
			}
		}
		
		switch sortMode {
		case .mostSeen:
			visibleModels = filtered
		case .recent:
			visibleModels = filtered.sorted { lhs, rhs in
				if lhs.stat.lastSeenDate != rhs.stat.lastSeenDate {
					return lhs.stat.lastSeenDate > rhs.stat.lastSeenDate
				}
				return lhs.stat.count > rhs.stat.count
			}
		case .alphabetical:
			visibleModels = filtered.sorted {
				$0.stat.skin.displayName.localizedStandardCompare($1.stat.skin.displayName) == .orderedAscending
			}
		}
	}
}

struct SkinSeenRow: View {
	let model: SkinSeenRowModel
	
	var body: some View {
		NavigationLink {
			SkinDetailsView(skin: model.stat.skin)
		} label: {
			HStack(spacing: 12) {
				model.image?.view(bucket: .icon)
					.frame(width: 54, height: 28)
				
				VStack(alignment: .leading, spacing: 2) {
					HStack(spacing: 5) {
						if model.isWishlisted {
							Image(systemName: "heart.fill")
								.font(.caption2)
								.foregroundStyle(Color.valorantRed)
						}
						Text(model.stat.skin.displayName)
							.font(.subheadline.weight(.medium))
							.foregroundStyle(.primary)
							.lineLimit(1)
					}
					
					Text(model.subtitle)
						.font(.caption)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
				
				Spacer(minLength: 8)
				
				VStack(alignment: .trailing, spacing: 2) {
					Text(model.countText)
						.font(.subheadline.weight(.semibold).monospacedDigit())
						.foregroundStyle(.primary)
					
					Text(model.relativeDateText)
						.font(.caption2)
						.foregroundStyle(.secondary)
				}
			}
			.padding(.horizontal, 14)
			.frame(height: 58)
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
			.contentShape(RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
		}
		.buttonStyle(.plain)
	}
}

struct ShopHistoryAccessoriesSeenView: View {
	enum SortMode: String, CaseIterable, Identifiable {
		case mostSeen = "Most Seen"
		case recent = "Recent"
		case alphabetical = "A–Z"
		
		var id: String { rawValue }
		
		var localizedTitle: String {
			switch self {
			case .mostSeen: return String(localized: "Most Seen")
			case .recent: return String(localized: "Recent")
			case .alphabetical: return String(localized: "A–Z")
			}
		}
	}
	
	@EnvironmentObject private var shopHistoryStore: ShopHistoryStore
	@EnvironmentObject private var accountManager: AccountManager
	@EnvironmentObject private var wishlistManager: WishlistManager
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var search = ""
	@State private var sortMode: SortMode = .mostSeen
	@State private var displayLimit = 25
	@State private var allModels: [AccessorySeenRowModel] = []
	@State private var visibleModels: [AccessorySeenRowModel] = []
	
	@State private var previewingCard: PlayerCardInfo?
	@State private var inspectingBuddy: BuddyLevel?
	@State private var previewingTitle: PlayerTitleInfo?
	
	private struct BuildKey: Equatable {
		var revision: Int
		var accountID: User.ID?
		var assetVersion: AssetVersion?
		var wishlistCount: Int
	}
	
	var body: some View {
		ScrollView {
			VStack(spacing: 12) {
				Picker("Sort", selection: $sortMode) {
					ForEach(SortMode.allCases) { mode in
						Text(mode.localizedTitle).tag(mode)
					}
				}
				.pickerStyle(.segmented)
				
				let displayed = Array(visibleModels.prefix(displayLimit))
				if displayed.isEmpty {
					VStack(spacing: 8) {
						Image(systemName: allModels.isEmpty ? "tag" : "magnifyingglass")
							.font(.title2)
							.foregroundStyle(.secondary)
						Text(allModels.isEmpty ? LocalizedStringKey("No Accessories Seen Yet") : LocalizedStringKey("No Accessories Found"))
							.font(.headline)
						if allModels.isEmpty {
							Text("Accessory shop offers are archived automatically whenever you check your Store.")
								.font(.subheadline)
								.foregroundStyle(.secondary)
								.multilineTextAlignment(.center)
						}
					}
					.frame(maxWidth: .infinity)
					.padding(28)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				} else {
					LazyVStack(spacing: 8) {
						ForEach(displayed) { model in
							accessoryRow(for: model)
						}
					}
					
					if visibleModels.count > displayLimit {
						Button {
							displayLimit += 25
						} label: {
							Text("Show More (\(visibleModels.count - displayLimit) remaining)")
								.font(.subheadline.weight(.semibold))
								.foregroundStyle(Color.accentColor)
								.frame(maxWidth: .infinity)
								.padding(.vertical, 12)
								.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
						}
						.buttonStyle(.plain)
					}
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.searchable(text: $search, prompt: Text("Search seen accessories"))
		.navigationTitle("Accessories Seen")
		.navigationBarTitleDisplayMode(.inline)
		.sheet(item: $previewingCard) { card in
			PlayerCardFormatsPreviewSheet(card: card)
		}
		.sheet(item: $inspectingBuddy) { level in
			BuddyInspectorSheet(buddy: level.buddy, level: level)
		}
		.sheet(item: $previewingTitle) { title in
			PlayerTitlePreviewSheet(title: title)
		}
		.task(id: BuildKey(
			revision: shopHistoryStore.revision,
			accountID: accountManager.activeAccount?.id,
			assetVersion: assets?.version,
			wishlistCount: wishlistManager.entries.count
		)) {
			let allDaysSnapshot = shopHistoryStore.days
			let accountID = accountManager.activeAccount?.id
			let assetsSnapshot = assets
			let wishlistedKeys = Set(wishlistManager.entries.compactMap { entry -> String? in
				guard entry.kind != .skin else { return nil }
				return "\(entry.kind.rawValue)-\(entry.itemID)"
			})
			let built = await Task.detached(priority: .userInitiated) {
				let stats = ShopHistoryStore.computeAccessoryFrequencies(
					from: allDaysSnapshot,
					accountID: accountID,
					assets: assetsSnapshot
				)
				let now = Date()
				let cal = Calendar.current
				return stats.map {
					AccessorySeenRowModel.build(
						from: $0,
						isWishlisted: wishlistedKeys.contains($0.id),
						referenceDate: now,
						calendar: cal
					)
				}
			}.value
			guard !Task.isCancelled else { return }
			allModels = built
			applyFilterAndSort()
		}
		.task(id: search) {
			if !search.isEmpty {
				try? await Task.sleep(nanoseconds: 120_000_000)
				guard !Task.isCancelled else { return }
			}
			displayLimit = 25
			applyFilterAndSort()
		}
		.onChange(of: sortMode) { _ in
			displayLimit = 25
			applyFilterAndSort()
		}
	}
	
	@ViewBuilder
	private func accessoryRow(for model: AccessorySeenRowModel) -> some View {
		switch model.stat.kind {
		case .spray:
			if let info = assets?.sprays[.init(rawID: model.stat.itemID)] {
				NavigationLink {
					ExpressionDetailsView(subject: .spray(info))
				} label: {
					AccessorySeenRowLabel(model: model)
				}
				.buttonStyle(.plain)
			} else {
				AccessorySeenRowLabel(model: model)
			}
			
		case .flex:
			if let info = assets?.flex[.init(rawID: model.stat.itemID)] {
				NavigationLink {
					ExpressionDetailsView(subject: .totem(info))
				} label: {
					AccessorySeenRowLabel(model: model)
				}
				.buttonStyle(.plain)
			} else {
				AccessorySeenRowLabel(model: model)
			}
			
		case .card:
			Button {
				if let card = assets?.playerCards[.init(rawID: model.stat.itemID)] {
					previewingCard = card
				}
			} label: {
				AccessorySeenRowLabel(model: model)
			}
			.buttonStyle(.plain)
			
		case .buddy:
			Button {
				if let buddy = assets?.buddies[.init(rawID: model.stat.itemID)] {
					let levelID = model.stat.levelID ?? buddy.levels.first?.id ?? .init(rawID: model.stat.itemID)
					inspectingBuddy = BuddyLevel(id: levelID, buddy: buddy)
				}
			} label: {
				AccessorySeenRowLabel(model: model)
			}
			.buttonStyle(.plain)
			
		case .title:
			Button {
				if let title = assets?.playerTitles[.init(rawID: model.stat.itemID)] {
					previewingTitle = title
				}
			} label: {
				AccessorySeenRowLabel(model: model)
			}
			.buttonStyle(.plain)
			
		case .skin:
			AccessorySeenRowLabel(model: model)
		}
	}
	
	private func applyFilterAndSort() {
		let filtered: [AccessorySeenRowModel]
		if search.isEmpty {
			filtered = allModels
		} else {
			filtered = allModels.filter {
				$0.stat.displayName.localizedCaseInsensitiveContains(search)
					|| $0.stat.categoryLabel.localizedCaseInsensitiveContains(search)
			}
		}
		
		switch sortMode {
		case .mostSeen:
			visibleModels = filtered
		case .recent:
			visibleModels = filtered.sorted { lhs, rhs in
				if lhs.stat.lastSeenDate != rhs.stat.lastSeenDate {
					return lhs.stat.lastSeenDate > rhs.stat.lastSeenDate
				}
				return lhs.stat.count > rhs.stat.count
			}
		case .alphabetical:
			visibleModels = filtered.sorted {
				$0.stat.displayName.localizedStandardCompare($1.stat.displayName) == .orderedAscending
			}
		}
	}
}

struct AccessorySeenRowLabel: View {
	let model: AccessorySeenRowModel
	
	var body: some View {
		HStack(spacing: 12) {
			Group {
				if let image = model.stat.image {
					image.view(bucket: .icon)
				} else {
					Image.bundledAsset("Player Title", renderingMode: .template)
						.resizable()
						.scaledToFit()
						.foregroundStyle(.secondary)
						.padding(7)
				}
			}
			.frame(width: 40, height: 40)
			.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
			.clipShape(RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
			
			VStack(alignment: .leading, spacing: 2) {
				HStack(spacing: 5) {
					if model.isWishlisted {
						Image(systemName: "heart.fill")
							.font(.caption2)
							.foregroundStyle(Color.valorantRed)
					}
					Text(model.stat.displayName)
						.font(.subheadline.weight(.medium))
						.foregroundStyle(.primary)
						.lineLimit(1)
				}
				
				Text(model.subtitle)
					.font(.caption)
					.foregroundStyle(.secondary)
					.lineLimit(1)
			}
			
			Spacer(minLength: 8)
			
			VStack(alignment: .trailing, spacing: 2) {
				Text(model.countText)
					.font(.subheadline.weight(.semibold).monospacedDigit())
					.foregroundStyle(.primary)
				
				Text(model.relativeDateText)
					.font(.caption2)
					.foregroundStyle(.secondary)
			}
			
			Image(systemName: "chevron.right")
				.font(.caption2.weight(.semibold))
				.foregroundStyle(.tertiary)
		}
		.padding(.horizontal, 14)
		.frame(height: 58)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
		.contentShape(RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
	}
}

struct ShopHistoryNightMarketsView: View {
	@EnvironmentObject private var shopHistoryStore: ShopHistoryStore
	@EnvironmentObject private var accountManager: AccountManager
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var entries: [(market: NightMarketHistoryEntry, tiles: [ResolvedShopSkinTile])] = []
	
	private struct BuildKey: Equatable {
		var revision: Int
		var accountID: User.ID?
		var assetVersion: AssetVersion?
	}
	
	private func dateRangeLabel(for market: NightMarketHistoryEntry) -> String {
		if Calendar.current.isDate(market.firstSeenDate, inSameDayAs: market.lastSeenDate) {
			return market.lastSeenDate.formatted(date: .complete, time: .omitted)
		}
		let start = market.firstSeenDate.formatted(date: .abbreviated, time: .omitted)
		let end = market.lastSeenDate.formatted(date: .abbreviated, time: .omitted)
		return "\(start) – \(end)"
	}
	
	var body: some View {
		ScrollView {
			LazyVStack(spacing: 14) {
				if entries.isEmpty {
					VStack(spacing: 8) {
						Image(systemName: "moon.stars")
							.font(.system(size: 32, weight: .light))
							.foregroundStyle(Color.valorantGold)
						Text("No Night Markets Recorded")
							.font(.headline)
					}
					.frame(maxWidth: .infinity)
					.padding(24)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				} else {
					ForEach(entries, id: \.market.id) { entry in
						VStack(alignment: .leading, spacing: 10) {
							HStack {
								Text(dateRangeLabel(for: entry.market))
									.font(.subheadline.weight(.semibold))
								Spacer()
								Text("\(entry.tiles.count) offers")
									.font(.caption2.weight(.bold))
									.foregroundStyle(Color.valorantGold)
									.padding(.horizontal, 8)
									.padding(.vertical, 3)
									.background(Color.valorantGold.opacity(Double(0.15)), in: Capsule())
							}
							
							ShopHistoryTwoColumnGrid(items: entry.tiles) { tile in
								ShopHistorySkinTile(tile: tile)
							}
						}
						.padding(14)
						.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: .valorantGold)
					}
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Night Markets")
		.navigationBarTitleDisplayMode(.inline)
		.task(id: BuildKey(
			revision: shopHistoryStore.revision,
			accountID: accountManager.activeAccount?.id,
			assetVersion: assets?.version
		)) {
			let markets = shopHistoryStore.nightMarketHistory(for: accountManager.activeAccount?.id)
			entries = markets.compactMap { market in
				let tiles = ResolvedShopSkinTile.resolve(
					levelIDs: market.levelIDs,
					prices: market.prices,
					assets: assets
				)
				return tiles.isEmpty ? nil : (market: market, tiles: tiles)
			}
		}
	}
}
