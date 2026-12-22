import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct WishlistView: View {
	@EnvironmentObject private var wishlistManager: WishlistManager
	@EnvironmentObject private var accountManager: AccountManager
	@EnvironmentObject private var shopHistoryStore: ShopHistoryStore
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var showingPicker = false
	@State private var isCheckingShop = false
	@State private var checkFeedback: String?
	@State private var fullscreenImages: AssetImageCollection?
	@State private var sortOption: WishlistSortOption = .addedOrder
	@State private var cachedResolvedItems: [ResolvedWishlistItem] = []
	@State private var cachedAppearanceTextByID: [String: String] = [:]
	@State private var cachedAppearanceDatesByID: [String: Date] = [:]
	@State private var cachedEstimatedSkinsVP = 0
	@State private var cachedInShopNowItems: [InShopNowItem] = []
	@State private var cachedActiveShopExpiry: Date?
	
	private enum WishlistSortOption: String, CaseIterable, Identifiable {
		case addedOrder = "Default Order"
		case rarity = "Rarity"
		case longestAbsent = "Longest Absent"
		
		var id: String { rawValue }
		
		var localizedTitle: String {
			switch self {
			case .addedOrder: return String(localized: "Default Order")
			case .rarity: return String(localized: "Rarity")
			case .longestAbsent: return String(localized: "Longest Absent")
			}
		}
	}
	
	private struct InShopNowItem: Identifiable {
		var item: ResolvedWishlistItem
		var price: Int?
		var currencyID: Currency.ID
		var id: String { item.id }
	}
	
	private struct ResolveKey: Equatable {
		var entries: [WishlistEntry]
		var shopHistoryRevision: Int
		var accountID: User.ID?
		var assetVersion: AssetVersion?
	}
	
	private enum ResolvedWishlistItem: Identifiable {
		case skin(entry: WishlistEntry, skin: WeaponSkin, weapon: WeaponInfo)
		case buddy(entry: WishlistEntry, buddy: BuddyInfo)
		case spray(entry: WishlistEntry, spray: SprayInfo)
		case card(entry: WishlistEntry, card: PlayerCardInfo)
		case title(entry: WishlistEntry, title: PlayerTitleInfo)
		case flex(entry: WishlistEntry, flex: FlexInfo)
		
		var id: String { "\(entry.kind.rawValue)-\(entry.itemID)" }
		
		var entry: WishlistEntry {
			switch self {
			case .skin(let e, _, _),
				 .buddy(let e, _),
				 .spray(let e, _),
				 .card(let e, _),
				 .title(let e, _),
				 .flex(let e, _):
				return e
			}
		}
	}
	
	private func buildResolvedItems() -> [ResolvedWishlistItem] {
		guard let assets else { return [] }
		let needsSkin = wishlistManager.entries.contains { $0.kind == .skin }
		let skinByID: [WeaponSkin.ID: (WeaponSkin, WeaponInfo)]
		if needsSkin {
			var map: [WeaponSkin.ID: (WeaponSkin, WeaponInfo)] = [:]
			for weapon in assets.weapons.values {
				for skin in weapon.skins {
					map[skin.id] = (skin, weapon)
				}
			}
			skinByID = map
		} else {
			skinByID = [:]
		}
		return wishlistManager.entries.compactMap { entry in
			switch entry.kind {
			case .skin:
				guard let (skin, weapon) = skinByID[entry.skinID] else { return nil }
				return .skin(entry: entry, skin: skin, weapon: weapon)
			case .buddy:
				guard let buddy = assets.buddies[Weapon.Buddy.ID(rawID: entry.itemID)] else { return nil }
				return .buddy(entry: entry, buddy: buddy)
			case .spray:
				guard let spray = assets.sprays[Spray.ID(rawID: entry.itemID)] else { return nil }
				return .spray(entry: entry, spray: spray)
			case .card:
				guard let card = assets.playerCards[PlayerCard.ID(rawID: entry.itemID)] else { return nil }
				return .card(entry: entry, card: card)
			case .title:
				guard let title = assets.playerTitles[PlayerTitle.ID(rawID: entry.itemID)] else { return nil }
				return .title(entry: entry, title: title)
			case .flex:
				guard let flex = assets.flex[Totem.ID(rawID: entry.itemID)] else { return nil }
				return .flex(entry: entry, flex: flex)
			}
		}
	}
	
	private var columns: [GridItem] {
		[
			GridItem(.flexible(), spacing: 12),
			GridItem(.flexible(), spacing: 12),
		]
	}
	
	var body: some View {
		ScrollView {
			VStack(spacing: 16) {
				dailyCheckCard
				
				if let checkFeedback {
					HStack(spacing: 10) {
						Image(systemName: "sparkles")
							.foregroundStyle(Color.accentColor)
						Text(checkFeedback)
							.font(.subheadline)
							.foregroundStyle(.primary)
						Spacer()
					}
					.padding(14)
					.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme, accentTint: .accentColor)
				}
				
				if !cachedInShopNowItems.isEmpty {
					inShopNowSection
				}
				
				if cachedResolvedItems.isEmpty {
					emptyStateCard
				} else {
					if cachedEstimatedSkinsVP > 0 {
						wishlistBudgetSummaryCard
					}
					categorizedWishlistSections
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Wishlist")
		.navigationBarTitleDisplayMode(.inline)
		.task(id: ResolveKey(
			entries: wishlistManager.entries,
			shopHistoryRevision: shopHistoryStore.revision,
			accountID: accountManager.activeAccount?.id,
			assetVersion: assets?.version
		)) {
			let items = buildResolvedItems()
			cachedResolvedItems = items
			let accountID = accountManager.activeAccount?.id
			var texts: [String: String] = [:]
			var dates: [String: Date] = [:]
			var estimatedVP = 0
			for item in items {
				let stats = shopHistoryStore.appearanceStats(
					for: item.entry,
					accountID: accountID,
					assets: assets
				)
				texts[item.id] = formattedAppearanceText(stats)
				if let lastSeen = stats.lastSeenDate {
					dates[item.id] = lastSeen
				}
				if case .skin(_, let skin, let weapon) = item {
					let tier = skin.contentTierID.flatMap { assets?.contentTiers[$0] }
					estimatedVP += ContentTier.estimatedVP(for: tier, isMelee: weapon.category == .melee)
				}
			}
			cachedAppearanceTextByID = texts
			cachedAppearanceDatesByID = dates
			cachedEstimatedSkinsVP = estimatedVP
			updateInShopNow(items: items, accountID: accountID)
		}
		.lightbox(for: $fullscreenImages)
		.toolbar {
			ToolbarItemGroup(placement: .primaryAction) {
				Menu {
					ForEach(WishlistSortOption.allCases) { option in
						Button {
							sortOption = option
						} label: {
							if sortOption == option {
								Label(option.localizedTitle, systemImage: "checkmark")
							} else {
								Text(option.localizedTitle)
							}
						}
					}
				} label: {
					Image(systemName: "arrow.up.arrow.down")
				}
				.accessibilityLabel("Sort Wishlist")
				
				Button {
					showingPicker = true
				} label: {
					Image(systemName: "plus")
				}
			}
		}
		.sheet(isPresented: $showingPicker) {
			NavigationStack {
				WishlistItemPicker()
					.toolbar {
						ToolbarItem(placement: .cancellationAction) {
							Button("Done") { showingPicker = false }
						}
					}
			}
		}
	}
	
	private var wishlistBudgetSummaryCard: some View {
		HStack(spacing: 10) {
			Image(systemName: "wallet.pass.fill")
				.font(.subheadline.weight(.semibold))
				.foregroundStyle(Color.accentColor)
			Text("Est. Wishlist Total")
				.font(.subheadline.weight(.medium))
				.foregroundStyle(.secondary)
			Spacer()
			Text("~\(cachedEstimatedSkinsVP.formatted()) VP")
				.font(.subheadline.weight(.bold).monospacedDigit())
				.foregroundStyle(.primary)
		}
		.padding(.horizontal, 14)
		.padding(.vertical, 11)
		.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme)
	}
	
	private var dailyCheckCard: some View {
		let lastCheck = shopHistoryStore.lastDailyCheckAt
		let checkAccounts = max(1, shopHistoryStore.lastDailyCheckAccountCount)
		let storedCount = accountManager.storedAccounts.count
		
		return HStack(spacing: 12) {
			Image(systemName: lastCheck != nil ? "checkmark.circle.fill" : "clock.fill")
				.font(.system(size: 22))
				.foregroundStyle(lastCheck != nil ? Color.valorantPositive : Color.secondary)
			
			VStack(alignment: .leading, spacing: 2) {
				Text("Daily Check")
					.font(.headline)
				
				if let lastCheck {
					Group {
						if Calendar.current.isDateInToday(lastCheck) {
							let timeLabel = lastCheck.formatted(date: .omitted, time: .shortened)
							if checkAccounts == 1 {
								Text("Checked today at \(timeLabel) · 1 account")
							} else {
								Text("Checked today at \(timeLabel) · \(checkAccounts) accounts")
							}
						} else {
							let dateLabel = lastCheck.formatted(date: .abbreviated, time: .shortened)
							if checkAccounts == 1 {
								Text("Checked \(dateLabel) · 1 account")
							} else {
								Text("Checked \(dateLabel) · \(checkAccounts) accounts")
							}
						}
					}
					.font(.caption)
					.foregroundStyle(.secondary)
				} else {
					Text(storedCount > 0 ? LocalizedStringKey("Tap Check Now to scan your shop") : LocalizedStringKey("Sign in to check your daily shop"))
						.font(.caption)
						.foregroundStyle(.secondary)
				}
			}
			
			Spacer(minLength: 8)
			
			Button {
				Task { await checkNow() }
			} label: {
				HStack(spacing: 6) {
					if isCheckingShop {
						ProgressView()
							.controlSize(.small)
					} else {
						Text("Check Now")
							.font(.subheadline.weight(.semibold))
					}
				}
				.foregroundStyle(Color.accentColor)
				.padding(.horizontal, 14)
				.padding(.vertical, 8)
				.background(Color.accentColor.opacity(Double(0.18)), in: Capsule())
			}
			.buttonStyle(.reconCardPress)
			.disabled(isCheckingShop || storedCount == 0)
		}
		.padding(16)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: lastCheck != nil ? .valorantPositive : .accentColor)
	}
	
	private func sortedWishlistItems(_ items: [ResolvedWishlistItem]) -> [ResolvedWishlistItem] {
		switch sortOption {
		case .addedOrder:
			return items
		case .rarity:
			return items.sorted { lhs, rhs in
				tierRank(for: lhs) > tierRank(for: rhs)
			}
		case .longestAbsent:
			return items.sorted { lhs, rhs in
				let leftDate = cachedAppearanceDatesByID[lhs.id] ?? .distantPast
				let rightDate = cachedAppearanceDatesByID[rhs.id] ?? .distantPast
				return leftDate < rightDate
			}
		}
	}
	
	private func tierRank(for item: ResolvedWishlistItem) -> Int {
		guard case .skin(_, let skin, _) = item,
			  let tierID = skin.contentTierID,
			  let tier = assets?.contentTiers[tierID] else {
			return -1
		}
		return tier.rank
	}
	
	private var emptyStateCard: some View {
		VStack(spacing: 12) {
			Image(systemName: "heart.text.square")
				.font(.system(size: 36, weight: .light))
				.foregroundStyle(Color.accentColor)
			Text("No Wishlisted Items")
				.font(.headline.weight(.bold))
			Text("Tap + to add weapon skins, buddies, sprays, cards, or titles to your wishlist and track when they appear in your shop.")
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.multilineTextAlignment(.center)
			
			Button {
				showingPicker = true
			} label: {
				HStack(spacing: 6) {
					Image(systemName: "plus")
					Text("Add to Wishlist")
				}
				.font(.subheadline.weight(.semibold))
				.foregroundStyle(.white)
				.padding(.horizontal, 16)
				.padding(.vertical, 9)
				.background(Color.accentColor, in: Capsule())
			}
			.buttonStyle(.reconCardPress)
			.padding(.top, 2)
		}
		.frame(maxWidth: .infinity)
		.padding(24)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: .accentColor)
	}
	
	private var inShopNowSection: some View {
		VStack(alignment: .leading, spacing: 10) {
			ReconSectionHeader("In Your Shop Now", systemImage: "sparkles") {
				if let expiry = cachedActiveShopExpiry {
					HStack(spacing: 4) {
						Image(systemName: "clock")
						CountdownText(target: expiry)
					}
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
				}
			}
			
			LazyVGrid(columns: columns, spacing: 12) {
				ForEach(cachedInShopNowItems) { entry in
					inShopNowCard(for: entry)
				}
			}
		}
	}
	
	private var categorizedWishlistSections: some View {
		let categories: [(kind: WishlistItemKind, title: LocalizedStringKey, icon: String)] = [
			(.skin, "Skins", "wand.and.stars"),
			(.buddy, "Buddies", "tag.fill"),
			(.spray, "Sprays", "paintbrush.fill"),
			(.card, "Player Cards", "person.crop.rectangle"),
			(.title, "Titles", "textformat"),
			(.flex, "Flex", "hand.raised.fill"),
		]
		let grouped = Dictionary(grouping: cachedResolvedItems, by: { $0.entry.kind })
		
		return VStack(spacing: 16) {
			ForEach(categories, id: \.kind) { category in
				if let items = grouped[category.kind], !items.isEmpty {
					VStack(alignment: .leading, spacing: 10) {
						ReconSectionHeader(category.title, systemImage: category.icon) {
							Text("\(items.count)")
								.font(.caption.weight(.bold).monospacedDigit())
								.foregroundStyle(.secondary)
						}
						
						LazyVGrid(columns: columns, spacing: 12) {
							ForEach(sortedWishlistItems(items)) { item in
								wishlistCard(for: item)
							}
						}
					}
				}
			}
		}
	}
	
	@ViewBuilder
	private func inShopNowCard(for shopItem: InShopNowItem) -> some View {
		switch shopItem.item {
		case .skin(let entry, let skin, _):
			let tier = skin.contentTierID.flatMap { assets?.contentTiers[$0] }
			let tierColor = tier?.color?.opaque() ?? .accentColor
			let image = skin.chromas.first?.fullRender ?? skin.displayIcon ?? skin.levels.first?.displayIcon
			
			NavigationLink {
				SkinDetailsView(skin: skin)
			} label: {
				VStack(alignment: .leading, spacing: 8) {
					HStack {
						tier?.displayIcon.view(bucket: .icon)
							.frame(width: 20, height: 20)
						Spacer()
					}
					.frame(height: 22)
					
					Spacer(minLength: 4)
					
					image?.view(bucket: .medium)
						.frame(height: 64)
						.frame(maxWidth: .infinity)
					
					Spacer(minLength: 4)
					
					VStack(alignment: .leading, spacing: 4) {
						Text(skin.displayName)
							.font(.subheadline.weight(.semibold))
							.foregroundColor(tierColor, adjustedFor: colorScheme)
							.lineLimit(2)
							.multilineTextAlignment(.leading)
						
						if let price = shopItem.price {
							HStack {
								Spacer()
								CurrencyLabel(amount: price, currencyID: shopItem.currencyID)
									.font(.caption.weight(.semibold))
									.foregroundStyle(.secondary)
							}
						}
					}
				}
				.padding(14)
				.frame(maxWidth: .infinity, minHeight: 204, alignment: .topLeading)
				.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: tierColor)
				.overlay {
					RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
						.strokeBorder(tierColor.opacity(colorScheme == .dark ? Double(0.34) : Double(0.26)), lineWidth: 0.75)
				}
			}
			.buttonStyle(.reconCardPress)
			.overlay(alignment: .topTrailing) {
				wishlistRemoveHeart(tint: Color.valorantRed) {
					wishlistManager.remove(kind: .skin, itemID: entry.itemID)
				}
				.padding(10)
			}
			
		default:
			wishlistCard(for: shopItem.item)
		}
	}
	
	@ViewBuilder
	private func wishlistCard(for item: ResolvedWishlistItem) -> some View {
		let statsText = cachedAppearanceTextByID[item.id] ?? String(localized: "Never in your shop")
		
		switch item {
		case .skin(let entry, let skin, let weapon):
			let tier = skin.contentTierID.flatMap { assets?.contentTiers[$0] }
			let tierColor = tier?.color?.opaque() ?? .accentColor
			let image = skin.chromas.first?.fullRender ?? skin.displayIcon ?? skin.levels.first?.displayIcon
			
			NavigationLink {
				SkinDetailsView(skin: skin)
			} label: {
				VStack(alignment: .leading, spacing: 8) {
					HStack {
						tier?.displayIcon.view(bucket: .icon)
							.frame(width: 20, height: 20)
						Spacer()
					}
					.frame(height: 22)
					
					Spacer(minLength: 4)
					
					image?.view(bucket: .medium)
						.frame(height: 64)
						.frame(maxWidth: .infinity)
					
					Spacer(minLength: 4)
					
					VStack(alignment: .leading, spacing: 2) {
						Text(skin.displayName)
							.font(.subheadline.weight(.semibold))
							.foregroundColor(tierColor, adjustedFor: colorScheme)
							.lineLimit(2)
							.multilineTextAlignment(.leading)
						
						Text(weapon.displayName)
							.font(.caption)
							.foregroundColor(tierColor, adjustedFor: colorScheme)
							.opacity(Double(0.8))
							.lineLimit(1)
						
						Text(statsText)
							.font(.caption2)
							.foregroundStyle(.secondary)
							.lineLimit(2)
							.padding(.top, 2)
					}
				}
				.padding(14)
				.frame(maxWidth: .infinity, minHeight: 204, alignment: .topLeading)
				.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: tierColor)
				.overlay {
					RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
						.strokeBorder(tierColor.opacity(colorScheme == .dark ? Double(0.34) : Double(0.26)), lineWidth: 0.75)
				}
			}
			.buttonStyle(.reconCardPress)
			.overlay(alignment: .topTrailing) {
				wishlistRemoveHeart(tint: tierColor) {
					wishlistManager.remove(kind: .skin, itemID: entry.itemID)
				}
				.padding(10)
			}
			.contextMenu {
				Button(role: .destructive) {
					wishlistManager.remove(kind: .skin, itemID: entry.itemID)
				} label: {
					Label("Remove from Wishlist", systemImage: "heart.slash")
				}
			}
			
		case .buddy(let entry, let buddy):
			accessoryActionCard(
				entry: entry,
				title: buddy.displayName,
				subtitle: "Gun Buddy",
				statsText: statsText,
				image: buddy.displayIcon
			) {
				fullscreenImages = AssetImageCollection(images: [buddy.displayIcon])
			}
			
		case .spray(let entry, let spray):
			accessoryLinkCard(
				entry: entry,
				title: spray.displayName,
				subtitle: "Spray",
				statsText: statsText,
				image: spray.bestIcon
			) {
				ExpressionDetailsView(subject: .spray(spray))
			}
			
		case .card(let entry, let card):
			accessoryActionCard(
				entry: entry,
				title: card.displayName,
				subtitle: "Player Card",
				statsText: statsText,
				image: card.smallArt
			) {
				fullscreenImages = AssetImageCollection(images: [card.largeArt, card.wideArt, card.smallArt])
			}
			
		case .title(let entry, let title):
			accessoryCardBody(
				title: title.titleText ?? title.displayName ?? String(localized: "Title"),
				subtitle: "Player Title",
				statsText: statsText,
				image: nil
			)
			.overlay(alignment: .topTrailing) {
				wishlistRemoveHeart(tint: .accentColor) {
					wishlistManager.remove(kind: entry.kind, itemID: entry.itemID)
				}
				.padding(10)
			}
			.contextMenu {
				Button(role: .destructive) {
					wishlistManager.remove(kind: entry.kind, itemID: entry.itemID)
				} label: {
					Label("Remove from Wishlist", systemImage: "heart.slash")
				}
			}
			
		case .flex(let entry, let flex):
			accessoryLinkCard(
				entry: entry,
				title: flex.displayName,
				subtitle: "Flex",
				statsText: statsText,
				image: flex.displayIcon
			) {
				ExpressionDetailsView(subject: .totem(flex))
			}
		}
	}
	
	private func wishlistRemoveHeart(tint: Color, action: @escaping () -> Void) -> some View {
		Button(action: action) {
			Image(systemName: "heart.fill")
				.font(.subheadline.weight(.semibold))
				.foregroundColor(tint, adjustedFor: colorScheme)
				.frame(width: 30, height: 30)
				.contentShape(Circle())
		}
		.buttonStyle(.reconCardPress)
		.accessibilityLabel("Remove from Wishlist")
	}
	
	private func accessoryLinkCard<Destination: View>(
		entry: WishlistEntry,
		title: String,
		subtitle: LocalizedStringKey,
		statsText: String,
		image: AssetImage?,
		@ViewBuilder destination: () -> Destination
	) -> some View {
		NavigationLink(destination: destination) {
			accessoryCardBody(title: title, subtitle: subtitle, statsText: statsText, image: image)
		}
		.buttonStyle(.reconCardPress)
		.overlay(alignment: .topTrailing) {
			wishlistRemoveHeart(tint: .accentColor) {
				wishlistManager.remove(kind: entry.kind, itemID: entry.itemID)
			}
			.padding(10)
		}
		.contextMenu {
			Button(role: .destructive) {
				wishlistManager.remove(kind: entry.kind, itemID: entry.itemID)
			} label: {
				Label("Remove from Wishlist", systemImage: "heart.slash")
			}
		}
	}
	
	private func accessoryActionCard(
		entry: WishlistEntry,
		title: String,
		subtitle: LocalizedStringKey,
		statsText: String,
		image: AssetImage?,
		onTap: @escaping () -> Void
	) -> some View {
		Button(action: onTap) {
			accessoryCardBody(title: title, subtitle: subtitle, statsText: statsText, image: image)
		}
		.buttonStyle(.reconCardPress)
		.overlay(alignment: .topTrailing) {
			wishlistRemoveHeart(tint: .accentColor) {
				wishlistManager.remove(kind: entry.kind, itemID: entry.itemID)
			}
			.padding(10)
		}
		.contextMenu {
			Button(role: .destructive) {
				wishlistManager.remove(kind: entry.kind, itemID: entry.itemID)
			} label: {
				Label("Remove from Wishlist", systemImage: "heart.slash")
			}
		}
	}
	
	private func accessoryCardBody(
		title: String,
		subtitle: LocalizedStringKey,
		statsText: String,
		image: AssetImage?
	) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			Color.clear
				.frame(height: 22)
			
			Spacer(minLength: 4)
			
			Group {
				if let image {
					image.view(bucket: .icon)
						.clipShape(RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
				} else {
					Image.bundledAsset("Player Title", renderingMode: .template)
						.resizable()
						.scaledToFit()
						.foregroundStyle(.secondary)
				}
			}
			.frame(height: 64)
			.frame(maxWidth: .infinity)
			
			Spacer(minLength: 4)
			
			VStack(alignment: .leading, spacing: 2) {
				Text(title)
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.primary)
					.lineLimit(2)
					.multilineTextAlignment(.leading)
				
				Text(subtitle)
					.font(.caption)
					.foregroundStyle(.secondary)
					.lineLimit(1)
				
				Text(statsText)
					.font(.caption2)
					.foregroundStyle(.secondary)
					.lineLimit(2)
					.padding(.top, 2)
			}
		}
		.padding(14)
		.frame(maxWidth: .infinity, minHeight: 204, alignment: .topLeading)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
	}
	
	private func updateInShopNow(items: [ResolvedWishlistItem], accountID: User.ID?) {
		let accountDays = shopHistoryStore.days(for: accountID)
		guard let activeDay = accountDays.first(where: { $0.isCurrentlyActive }) else {
			cachedActiveShopExpiry = nil
			cachedInShopNowItems = []
			return
		}
		cachedActiveShopExpiry = activeDay.expiryDate
		
		var matched: [InShopNowItem] = []
		var seenIDs: Set<String> = []
		
		// Match daily skin offers
		var skinPriceBySkinID: [WeaponSkin.ID: Int] = [:]
		for levelID in activeDay.offerSkinLevelIDs {
			if let resolved = assets?.resolveSkin(levelID),
			   let price = activeDay.offerPrices?[levelID] {
				skinPriceBySkinID[resolved.skin.id] = price
			}
		}
		let activeSkinIDs: Set<WeaponSkin.ID> = Set(
			activeDay.offerSkinLevelIDs.compactMap { assets?.resolveSkin($0)?.skin.id }
		)
		for item in items {
			if case .skin(_, let skin, _) = item,
			   activeSkinIDs.contains(skin.id),
			   seenIDs.insert(item.id).inserted {
				matched.append(InShopNowItem(
					item: item,
					price: skinPriceBySkinID[skin.id],
					currencyID: .valorantPoints
				))
			}
		}
		
		// Match accessory offers
		if let accessories = activeDay.accessoryOffers {
			var accCostByKey: [String: Int] = [:]
			var activeAccKeys: Set<String> = []
			for offer in accessories {
				let kind: WishlistItemKind?
				let resolvedID: LowercaseUUID
				switch offer.itemTypeID {
				case .buddies:
					kind = .buddy
					resolvedID = assets?.resolveBuddy(.init(rawID: offer.itemID))?.id.rawID ?? offer.itemID
				case .sprays:
					kind = .spray
					resolvedID = offer.itemID
				case .cards:
					kind = .card
					resolvedID = offer.itemID
				case .titles:
					kind = .title
					resolvedID = offer.itemID
				case .totems:
					kind = .flex
					resolvedID = offer.itemID
				default:
					kind = nil
					resolvedID = offer.itemID
				}
				if let kind {
					let key = "\(kind.rawValue)-\(resolvedID)"
					activeAccKeys.insert(key)
					if let cost = offer.cost {
						accCostByKey[key] = cost
					}
				}
			}
			for item in items where item.entry.kind != .skin {
				if activeAccKeys.contains(item.id), seenIDs.insert(item.id).inserted {
					matched.append(InShopNowItem(
						item: item,
						price: accCostByKey[item.id],
						currencyID: .kingdomCredits
					))
				}
			}
		}
		
		cachedInShopNowItems = matched
	}
	
	private func formattedAppearanceText(_ stats: WishlistAppearanceStats) -> String {
		guard stats.count > 0, let lastSeen = stats.lastSeenDate else {
			return String(localized: "Never in your shop")
		}
		let daysAgo = max(0, Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: lastSeen), to: Calendar.current.startOfDay(for: Date())).day ?? 0)
		if daysAgo == 0 {
			return stats.count == 1
				? String(localized: "Today · once")
				: String(localized: "Today · \(stats.count) times")
		} else if daysAgo == 1 {
			return stats.count == 1
				? String(localized: "Yesterday · once")
				: String(localized: "Yesterday · \(stats.count) times")
		} else {
			return stats.count == 1
				? String(localized: "\(daysAgo) days ago · once")
				: String(localized: "\(daysAgo) days ago · \(stats.count) times")
		}
	}
	
	@MainActor
	private func checkNow() async {
		guard !isCheckingShop else { return }
		isCheckingShop = true
		checkFeedback = nil
		defer { isCheckingShop = false }
		
		let accounts = accountManager.storedAccounts
		var checkedCount = 0
		var matchedNames: [String] = []
		
		for accountID in accounts {
			guard let client = accountManager.makeReadOnlyClient(for: accountID) else { continue }
			do {
				let storefront = try await client.getStorefront()
				checkedCount += 1
				shopHistoryStore.record(storefront: storefront, for: accountID)
				await StoreNotificationManager.shared.processObservedStorefront(
					storefront,
					for: accountID,
					fetchDate: Date(),
					assets: assets,
					wishlistEntries: wishlistManager.entries,
					isBackground: false
				)
				
				let matches = wishlistManager.matchingDailyOffers(in: storefront, assets: assets)
				for match in matches {
					if !matchedNames.contains(match.skin.displayName) {
						matchedNames.append(match.skin.displayName)
					}
				}
				if let accessoryOffers = storefront.accessoryStore.offers {
					for accOffer in accessoryOffers where wishlistManager.isOfferWishlisted(accOffer.offer, assets: assets) {
						if let name = accessoryTitle(for: accOffer.offer.rewards.first) {
							if !matchedNames.contains(name) {
								matchedNames.append(name)
							}
						}
					}
				}
			} catch {
				AppLogger.store.error("wishlist daily check failed for \(accountID, privacy: .private): \(String(describing: error), privacy: .private)")
			}
		}
		
		if checkedCount > 0 {
			shopHistoryStore.recordDailyCheck(accountCount: checkedCount)
			if matchedNames.isEmpty {
				checkFeedback = checkedCount == 1
					? String(localized: "Checked 1 account — no wishlist matches in today's shop.")
					: String(localized: "Checked \(checkedCount) accounts — no wishlist matches in today's shop.")
			} else {
				checkFeedback = String(localized: "Found in today's shop: \(matchedNames.joined(separator: ", "))")
			}
		} else {
			checkFeedback = String(localized: "Could not connect to Riot Store. Try refreshing your session in Settings.")
		}
	}
	
	private func accessoryTitle(for reward: StoreOffer.Reward?) -> String? {
		guard let reward, let assets else { return nil }
		if let buddy = reward.buddy { return assets.resolveBuddy(buddy)?.displayName }
		if let spray = reward.spray { return assets.sprays[spray]?.displayName }
		if let card = reward.card { return assets.playerCards[card]?.displayName }
		if let title = reward.title { return assets.playerTitles[title]?.displayName }
		if let totem = reward.totem { return assets.flex[totem]?.displayName }
		return nil
	}
}

struct WishlistItemPicker: View {
	@EnvironmentObject private var wishlistManager: WishlistManager
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var selectedCategory: WishlistItemKind = .skin
	@State private var search = ""
	@State private var selectedWeaponID: Weapon.ID?
	@State private var cachedBaseKey: BaseKey?
	@State private var cachedBaseItems: [PickerRowItem] = []
	@State private var cachedVisibleItems: [PickerRowItem] = []
	
	private struct BaseKey: Equatable {
		var category: WishlistItemKind
		var assetVersion: AssetVersion?
	}
	
	private struct FilterKey: Equatable {
		var category: WishlistItemKind
		var weaponID: Weapon.ID?
		var search: String
		var assetVersion: AssetVersion?
	}
	
	private struct PickerRowItem: Identifiable {
		enum Target {
			case skin(WeaponSkin.ID, weaponID: Weapon.ID)
			case other(kind: WishlistItemKind, itemID: LowercaseUUID)
		}
		
		let id: String
		let target: Target
		let title: String
		let subtitle: String
		let extraSearchText: String?
		let image: AssetImage?
	}
	
	var body: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 14) {
				LoadoutPickerSearchField(
					prompt: Self.searchPrompt(for: selectedCategory),
					text: $search
				)
				
				ReconSegmentedBar(
					options: WishlistItemKind.allCases,
					selection: $selectedCategory,
					isScrollable: true,
					label: \.displayName
				)
				
				if let assets {
					if selectedCategory == .skin {
						skinFilterSection(assets: assets)
					}
					
					ReconSectionHeader(Self.sectionTitle(for: selectedCategory), systemImage: "heart.fill") {
						Text("\(cachedVisibleItems.count)")
							.font(.caption.weight(.bold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
					
					if cachedVisibleItems.isEmpty {
						VStack(spacing: 6) {
							Text("No matching items")
								.font(.headline)
							Text("Try adjusting your search or filter.")
								.font(.subheadline)
								.foregroundStyle(.secondary)
						}
						.frame(maxWidth: .infinity)
						.padding(.vertical, 28)
						.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
					} else {
						LazyVStack(spacing: 0) {
							ForEach(Array(cachedVisibleItems.enumerated()), id: \.element.id) { index, item in
								if index > 0 {
									SettingsRowDivider(leadingInset: 76)
								}
								
								let wishlisted: Bool = switch item.target {
								case .skin(let skinID, _):
									wishlistManager.contains(skinID)
								case .other(let kind, let itemID):
									wishlistManager.contains(kind: kind, itemID: itemID)
								}
								
								pickerToggleRow(
									title: item.title,
									subtitle: item.subtitle,
									image: item.image,
									isWishlisted: wishlisted
								) {
									switch item.target {
									case .skin(let skinID, _):
										wishlistManager.toggle(skinID)
									case .other(let kind, let itemID):
										wishlistManager.toggle(kind: kind, itemID: itemID)
									}
								}
							}
						}
						.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
					}
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Add to Wishlist")
		.navigationBarTitleDisplayMode(.inline)
		.task(id: FilterKey(
			category: selectedCategory,
			weaponID: selectedWeaponID,
			search: search,
			assetVersion: assets?.version
		)) {
			rebuildVisibleItems()
		}
	}
	
	private func rebuildVisibleItems() {
		guard let assets else {
			cachedBaseKey = nil
			cachedBaseItems = []
			cachedVisibleItems = []
			return
		}
		
		let baseKey = BaseKey(category: selectedCategory, assetVersion: assets.version)
		let baseItems: [PickerRowItem]
		if cachedBaseKey == baseKey {
			baseItems = cachedBaseItems
		} else {
			baseItems = Self.buildBaseItems(for: selectedCategory, assets: assets)
			cachedBaseKey = baseKey
			cachedBaseItems = baseItems
		}
		
		let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
		let filterWeaponID = (selectedCategory == .skin) ? selectedWeaponID : nil
		if filterWeaponID == nil, query.isEmpty {
			cachedVisibleItems = baseItems
			return
		}
		
		cachedVisibleItems = baseItems.filter { item in
			if let filterWeaponID {
				guard case .skin(_, let weaponID) = item.target, weaponID == filterWeaponID else {
					return false
				}
			}
			guard !query.isEmpty else { return true }
			return item.title.localizedCaseInsensitiveContains(query)
				|| item.subtitle.localizedCaseInsensitiveContains(query)
				|| (item.extraSearchText?.localizedCaseInsensitiveContains(query) == true)
		}
	}
	
	private static func buildBaseItems(for category: WishlistItemKind, assets: AssetCollection) -> [PickerRowItem] {
		switch category {
		case .skin:
			let weapons = Weapon.ID.orderInCollection.compactMap { assets.weapons[$0] }
			return weapons.flatMap { weapon in
				weapon.skins
					.filter { !$0.themeID.isFree }
					.map { skin in
						PickerRowItem(
							id: skin.id.rawID.description,
							target: .skin(skin.id, weaponID: weapon.id),
							title: skin.displayName,
							subtitle: weapon.displayName,
							extraSearchText: nil,
							image: skin.displayIcon ?? skin.levels.first?.displayIcon
						)
					}
			}
			.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
		case .buddy:
			return assets.buddies.values.map { buddy in
				PickerRowItem(
					id: buddy.id.rawID.description,
					target: .other(kind: .buddy, itemID: buddy.id.rawID),
					title: buddy.displayName,
					subtitle: String(localized: "Gun Buddy"),
					extraSearchText: nil,
					image: buddy.displayIcon
				)
			}
			.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
		case .spray:
			return assets.sprays.values.map { spray in
				PickerRowItem(
					id: spray.id.rawID.description,
					target: .other(kind: .spray, itemID: spray.id.rawID),
					title: spray.displayName,
					subtitle: String(localized: "Spray"),
					extraSearchText: nil,
					image: spray.bestIcon
				)
			}
			.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
		case .card:
			return assets.playerCards.values.map { card in
				PickerRowItem(
					id: card.id.rawID.description,
					target: .other(kind: .card, itemID: card.id.rawID),
					title: card.displayName,
					subtitle: String(localized: "Player Card"),
					extraSearchText: nil,
					image: card.smallArt
				)
			}
			.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
		case .title:
			return assets.playerTitles.values
				.filter { $0.displayName?.isEmpty == false }
				.map { title in
					PickerRowItem(
						id: title.id.rawID.description,
						target: .other(kind: .title, itemID: title.id.rawID),
						title: title.titleText ?? title.displayName ?? String(localized: "Title"),
						subtitle: title.displayName ?? String(localized: "Player Title"),
						extraSearchText: title.displayName,
						image: nil
					)
				}
				.sorted { $0.subtitle.localizedCaseInsensitiveCompare($1.subtitle) == .orderedAscending }
		case .flex:
			return assets.flex.values
				.filter { $0.id != .none }
				.map { flex in
					PickerRowItem(
						id: flex.id.rawID.description,
						target: .other(kind: .flex, itemID: flex.id.rawID),
						title: flex.displayName,
						subtitle: String(localized: "Flex"),
						extraSearchText: nil,
						image: flex.displayIcon
					)
				}
				.sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
		}
	}
	
	private func skinFilterSection(assets: AssetCollection) -> some View {
		let weapons = Weapon.ID.orderInCollection.compactMap { assets.weapons[$0] }
		return ScrollView(.horizontal, showsIndicators: false) {
			HStack(spacing: 8) {
				filterChip(title: String(localized: "All"), isSelected: selectedWeaponID == nil) {
					selectedWeaponID = nil
				}
				ForEach(weapons) { weapon in
					filterChip(title: weapon.displayName, isSelected: selectedWeaponID == weapon.id) {
						selectedWeaponID = weapon.id
					}
				}
			}
			.padding(.vertical, 2)
		}
	}
	
	private func pickerToggleRow(
		title: String,
		subtitle: String,
		image: AssetImage?,
		isWishlisted: Bool,
		toggle: @escaping () -> Void
	) -> some View {
		Button(action: toggle) {
			HStack(spacing: 12) {
				Group {
					if let image {
						image.view(bucket: .icon)
							.scaledToFit()
							.padding(4)
					} else {
						Image.bundledAsset("Player Title", renderingMode: .template)
							.resizable()
							.scaledToFit()
							.foregroundStyle(.secondary)
							.padding(8)
					}
				}
				.frame(width: 56, height: 38)
				.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
				
				VStack(alignment: .leading, spacing: 2) {
					Text(title)
						.font(.subheadline.weight(.medium))
						.foregroundStyle(.primary)
						.lineLimit(1)
					Text(subtitle)
						.font(.caption)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
				
				Spacer()
				
				Image(systemName: isWishlisted ? "heart.fill" : "heart")
					.foregroundStyle(isWishlisted ? Color.accentColor : .secondary)
			}
			.padding(.horizontal, 14)
			.padding(.vertical, 10)
			.contentShape(Rectangle())
		}
		.buttonStyle(.reconCardPress)
	}
	
	private static func searchPrompt(for category: WishlistItemKind) -> LocalizedStringKey {
		switch category {
		case .skin: return "Search skins"
		case .buddy: return "Search buddies"
		case .spray: return "Search sprays"
		case .card: return "Search player cards"
		case .title: return "Search titles"
		case .flex: return "Search flex"
		}
	}
	
	private static func sectionTitle(for category: WishlistItemKind) -> LocalizedStringKey {
		switch category {
		case .skin: return "Skins"
		case .buddy: return "Buddies"
		case .spray: return "Sprays"
		case .card: return "Cards"
		case .title: return "Titles"
		case .flex: return "Flex"
		}
	}
	
	private func filterChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
		Button(action: action) {
			Text(title)
				.font(.caption.weight(.semibold))
				.padding(.horizontal, 12)
				.padding(.vertical, 7)
				.background(isSelected ? Color.accentColor : Color.secondaryGroupedBackground, in: Capsule())
				.foregroundStyle(isSelected ? .white : .primary)
				.overlay {
					if !isSelected {
						Capsule()
							.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.75)
					}
				}
		}
		.buttonStyle(.reconCardPress)
	}
}
