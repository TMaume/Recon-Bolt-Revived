import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct ShopHistoryView: View {
	@EnvironmentObject private var shopHistoryStore: ShopHistoryStore
	@EnvironmentObject private var accountManager: AccountManager
	@EnvironmentObject private var wishlistManager: WishlistManager
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var search = ""
	@State private var showingCalendar = false
	
	@State private var cachedScopeKey: ScopeKey?
	@State private var cachedHistory: [ShopHistoryDay] = []
	@State private var cachedDaySummaries: [ShopHistoryDaySummary] = []
	@State private var cachedAllFrequencies: [SkinFrequencyStat] = []
	@State private var cachedAccessorySeenCount = 0
	@State private var cachedBundles: [BundleHistoryEntry] = []
	@State private var cachedLatestTiles: [ResolvedShopSkinTile] = []
	@State private var cachedLatestBundles: [RecordedBundle] = []
	@State private var cachedNightMarketCount = 0
	
	@State private var cachedMatchingBundles: [BundleHistoryEntry] = []
	@State private var cachedMatchingFrequencies: [SkinFrequencyStat] = []
	@State private var cachedMatchingSkinModels: [SkinSeenRowModel] = []
	@State private var cachedMatchingDays: [ShopHistoryDaySummary] = []
	
	private struct ScopeKey: Equatable {
		var revision: Int
		var accountID: User.ID?
		var assetVersion: AssetVersion?
	}
	
	private struct FilterKey: Equatable {
		var revision: Int
		var accountID: User.ID?
		var search: String
		var assetVersion: AssetVersion?
	}
	
	var body: some View {
		ScrollView {
			LazyVStack(spacing: 16) {
				if cachedHistory.isEmpty && cachedBundles.isEmpty {
					emptyStateCard
				} else if !search.isEmpty {
					searchResultsContent
				} else {
					summaryCard
					
					if let latest = cachedHistory.first {
						latestShopSection(day: latest)
						FromYourWishlistSection(day: latest)
					} else if let latestBundle = cachedBundles.first {
						VStack(alignment: .leading, spacing: 10) {
							ReconSectionHeader("Latest Bundle", systemImage: "bag.fill")
							ShopHistoryBundleCard(
								bundle: latestBundle.bundle,
								contextText: latestBundle.lastSeenDate.formatted(date: .abbreviated, time: .omitted),
								isActiveBadge: latestBundle.isCurrentlyActive
							)
						}
					}
					
					historyNavigationCard
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.searchable(text: $search, prompt: Text("Search skins, weapons, or bundles"))
		.navigationTitle("Shop History")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .navigationBarTrailing) {
				Button {
					showingCalendar = true
				} label: {
					Image(systemName: "calendar")
				}
				.accessibilityLabel("Shop Calendar")
			}
		}
		.sheet(isPresented: $showingCalendar) {
			ShopHistoryCalendarSheet()
		}
		.task(id: FilterKey(
			revision: shopHistoryStore.revision,
			accountID: accountManager.activeAccount?.id,
			search: search,
			assetVersion: assets?.version
		)) {
			if !search.isEmpty {
				try? await Task.sleep(nanoseconds: 120_000_000)
				if Task.isCancelled { return }
			}
			await recomputeState()
		}
	}
	
	private func recomputeState() async {
		let accountID = accountManager.activeAccount?.id
		let scopeKey = ScopeKey(
			revision: shopHistoryStore.revision,
			accountID: accountID,
			assetVersion: assets?.version
		)
		let assetsSnapshot = assets
		
		if cachedScopeKey != scopeKey {
			let allDaysSnapshot = shopHistoryStore.days
			let built = await Task.detached(priority: .userInitiated) {
				let history = ShopHistoryStore.computeDays(from: allDaysSnapshot, for: accountID)
				let frequencies = ShopHistoryStore.computeSkinFrequencies(from: allDaysSnapshot, accountID: accountID, assets: assetsSnapshot)
				let accessoryCount = ShopHistoryStore.computeAccessoryFrequencies(from: allDaysSnapshot, accountID: accountID, assets: assetsSnapshot).count
				let bundles = ShopHistoryStore.computeBundleHistory(from: allDaysSnapshot)
				let nightMarketCount = ShopHistoryStore.computeNightMarketHistory(from: allDaysSnapshot, accountID: accountID).count
				let calendarIndex = ShopHistoryStore.computeCalendarIndex(from: allDaysSnapshot, accountID: accountID)
				let daySummaries = history.map { day in
					ShopHistoryDaySummary.build(
						for: day,
						fallbackBundles: calendarIndex.bundlesByDayID[day.id] ?? [],
						assets: assetsSnapshot
					)
				}
				let latestTiles: [ResolvedShopSkinTile]
				let latestBundles: [RecordedBundle]
				if let latest = history.first {
					latestTiles = ResolvedShopSkinTile.resolve(
						levelIDs: latest.offerSkinLevelIDs,
						prices: latest.offerPrices,
						assets: assetsSnapshot
					)
					if let recorded = latest.bundles, !recorded.isEmpty {
						latestBundles = recorded
					} else {
						latestBundles = ShopHistoryStore.computeBundles(from: allDaysSnapshot, forDayID: latest.id, preferredAccountID: accountID)
					}
				} else {
					latestTiles = []
					latestBundles = []
				}
				return (history, frequencies, accessoryCount, bundles, nightMarketCount, daySummaries, latestTiles, latestBundles)
			}.value
			guard !Task.isCancelled else { return }
			cachedScopeKey = scopeKey
			cachedHistory = built.0
			cachedAllFrequencies = built.1
			cachedAccessorySeenCount = built.2
			cachedBundles = built.3
			cachedNightMarketCount = built.4
			cachedDaySummaries = built.5
			cachedLatestTiles = built.6
			cachedLatestBundles = built.7
		}
		
		let needle = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
		guard !needle.isEmpty else {
			cachedMatchingBundles = []
			cachedMatchingFrequencies = []
			cachedMatchingSkinModels = []
			cachedMatchingDays = []
			return
		}
		
		cachedMatchingBundles = cachedBundles.filter { entry in
			if let info = assets?.bundles[entry.bundle.assetID],
			   info.displayName.localizedCaseInsensitiveContains(search)
				|| (info.extraDescription?.localizedCaseInsensitiveContains(search) ?? false) {
				return true
			}
			return false
		}
		
		let freqMatches = cachedAllFrequencies.filter { stat in
			stat.skin.displayName.localizedCaseInsensitiveContains(search)
				|| stat.weapon.displayName.localizedCaseInsensitiveContains(search)
		}
		cachedMatchingFrequencies = freqMatches
		cachedMatchingSkinModels = freqMatches.prefix(12).map { stat in
			SkinSeenRowModel.build(from: stat, isWishlisted: false)
		}
		
		cachedMatchingDays = cachedDaySummaries.filter { $0.searchableText.contains(needle) }
	}
	
	private var emptyStateCard: some View {
		VStack(spacing: 10) {
			Image(systemName: "clock.arrow.circlepath")
				.font(.system(size: 36, weight: .light))
				.foregroundStyle(Color.accentColor)
			Text("No Shop History Yet")
				.font(.headline)
			Text("Each time you check your Store in Recon Bolt, today's daily offers, featured bundles, accessories, and Night Market are archived here automatically.")
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.multilineTextAlignment(.center)
		}
		.frame(maxWidth: .infinity)
		.padding(24)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: .accentColor)
	}
	
	private var summaryCard: some View {
		let firstDate = cachedHistory.last?.rotationDisplayDate ?? cachedBundles.last?.firstSeenDate
		var parts: [String] = []
		if !cachedHistory.isEmpty {
			parts.append(String(localized: "\(cachedHistory.count) daily"))
		}
		if !cachedBundles.isEmpty {
			parts.append(cachedBundles.count == 1 ? String(localized: "1 bundle") : String(localized: "\(cachedBundles.count) bundles"))
		}
		if cachedNightMarketCount > 0 {
			parts.append(cachedNightMarketCount == 1 ? String(localized: "1 night market") : String(localized: "\(cachedNightMarketCount) night markets"))
		}
		
		let wishlistSeenCount = cachedAllFrequencies.count(where: { wishlistManager.contains($0.skin.id) })
		let topFrequency = cachedAllFrequencies.first
		
		return VStack(alignment: .leading, spacing: 12) {
			HStack(spacing: 14) {
				Image(systemName: "clock.arrow.circlepath")
					.font(.system(size: 18, weight: .bold))
					.foregroundStyle(Color.accentColor)
					.frame(width: 42, height: 42)
					.background(Color.accentColor.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
				
				VStack(alignment: .leading, spacing: 3) {
					Group {
						if cachedHistory.count == 1 {
							Text("1 shop recorded")
						} else {
							Text("\(cachedHistory.count) shops recorded")
						}
					}
					.font(.title3.weight(.bold).monospacedDigit())
					.foregroundStyle(.primary)
					
					if let firstDate, !parts.isEmpty {
						Text("Since \(firstDate.formatted(.dateTime.day().month(.wide))) · \(parts.joined(separator: " · "))")
							.font(.caption)
							.foregroundStyle(.secondary)
					}
				}
			}
			
			if !cachedAllFrequencies.isEmpty {
				HStack(spacing: 8) {
					historyStatPill(
						title: "Unique Skins",
						value: "\(cachedAllFrequencies.count)",
						icon: "square.grid.2x2.fill"
					)
					historyStatPill(
						title: "Wishlist Hits",
						value: "\(wishlistSeenCount)",
						icon: "heart.fill"
					)
					if let topFrequency {
						historyStatPill(
							title: "Most Seen",
							value: "\(topFrequency.count)×",
							icon: "flame.fill"
						)
					}
				}
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(16)
		.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme, accentTint: .accentColor)
	}
	
	private func historyStatPill(title: LocalizedStringKey, value: String, icon: String) -> some View {
		VStack(alignment: .leading, spacing: 2) {
			HStack(spacing: 4) {
				Image(systemName: icon)
					.font(.caption2)
					.foregroundStyle(Color.accentColor)
				Text(title)
					.font(.caption2)
					.foregroundStyle(.secondary)
					.lineLimit(1)
			}
			Text(value)
				.font(.subheadline.weight(.bold).monospacedDigit())
				.foregroundStyle(.primary)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(.horizontal, 10)
		.padding(.vertical, 8)
		.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
	}
	
	private func latestShopSection(day: ShopHistoryDay) -> some View {
		VStack(alignment: .leading, spacing: 14) {
			VStack(alignment: .leading, spacing: 10) {
				ReconSectionHeader(day.isCurrentlyActive ? LocalizedStringKey("Today") : LocalizedStringKey("Latest Shop"), systemImage: "sparkles") {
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
				
				if !cachedLatestTiles.isEmpty {
					ShopHistoryTwoColumnGrid(items: cachedLatestTiles) { tile in
						ShopHistorySkinTile(tile: tile)
					}
					.padding(12)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				}
			}
			
			if !cachedLatestBundles.isEmpty {
				VStack(alignment: .leading, spacing: 8) {
					ReconSectionHeader("Featured Bundle", systemImage: "bag.fill")
					
					ForEach(cachedLatestBundles) { bundle in
						ShopHistoryBundleCard(
							bundle: bundle,
							contextText: day.rotationDisplayDate.formatted(date: .abbreviated, time: .omitted),
							isActiveBadge: day.isCurrentlyActive
						)
					}
				}
			}
			
			if let accessories = day.accessoryOffers, !accessories.isEmpty {
				VStack(alignment: .leading, spacing: 8) {
					ReconSectionHeader("Accessory Shop", systemImage: "tag.fill") {
						Text("\(accessories.count)")
							.font(.caption.weight(.bold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
					
					ShopHistoryAccessoryStrip(offers: accessories)
				}
			}
			
			if let nm = day.nightMarketLevelIDs, !nm.isEmpty {
				NavigationLink {
					ShopHistoryDayDetailView(day: day, fallbackBundles: cachedLatestBundles)
				} label: {
					HStack(spacing: 12) {
						Image(systemName: "moon.stars.fill")
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(Color.valorantGold)
							.frame(width: 30, height: 30)
							.background(Color.valorantGold.opacity(Double(0.15)), in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
						
						VStack(alignment: .leading, spacing: 2) {
							Text("Night Market")
								.font(.subheadline.weight(.semibold))
								.foregroundStyle(.primary)
							Text("\(nm.count) discounted offers recorded")
								.font(.caption)
								.foregroundStyle(.secondary)
						}
						
						Spacer()
						
						Image(systemName: "chevron.right")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.tertiary)
					}
					.padding(.horizontal, 14)
					.padding(.vertical, 12)
					.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: .valorantGold)
				}
				.buttonStyle(.reconCardPress)
			}
		}
	}
	
	private var historyNavigationCard: some View {
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("History", systemImage: "archivebox.fill")
			
			VStack(spacing: 0) {
				NavigationLink {
					ShopHistoryDailyListView()
				} label: {
					historyRow(
						icon: "calendar",
						title: "Daily Offers",
						count: cachedHistory.count
					)
				}
				.buttonStyle(.reconCardPress)
				
				Divider()
					.opacity(Double(0.25))
					.padding(.leading, 56)
				
				NavigationLink {
					ShopHistoryBundlesView()
				} label: {
					historyRow(
						icon: "bag.fill",
						title: "Bundles",
						count: cachedBundles.count
					)
				}
				.buttonStyle(.reconCardPress)
				
				Divider()
					.opacity(Double(0.25))
					.padding(.leading, 56)
				
				NavigationLink {
					ShopHistorySkinsSeenView()
				} label: {
					historyRow(
						icon: "square.grid.2x2.fill",
						title: "Skins Seen",
						count: cachedAllFrequencies.count
					)
				}
				.buttonStyle(.reconCardPress)
				
				Divider()
					.opacity(Double(0.25))
					.padding(.leading, 56)
				
				NavigationLink {
					ShopHistoryAccessoriesSeenView()
				} label: {
					historyRow(
						icon: "tag.fill",
						title: "Accessories Seen",
						count: cachedAccessorySeenCount
					)
				}
				.buttonStyle(.reconCardPress)
				
				if cachedNightMarketCount > 0 {
					Divider()
						.opacity(Double(0.25))
						.padding(.leading, 56)
					
					NavigationLink {
						ShopHistoryNightMarketsView()
					} label: {
						historyRow(
							icon: "moon.stars.fill",
							title: "Night Markets",
							count: cachedNightMarketCount
						)
					}
					.buttonStyle(.reconCardPress)
				}
			}
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
	
	private func historyRow(icon: String, title: LocalizedStringKey, count: Int) -> some View {
		HStack(spacing: 12) {
			Image(systemName: icon)
				.font(.subheadline.weight(.semibold))
				.foregroundStyle(Color.accentColor)
				.frame(width: 28, height: 28)
				.background(Color.accentColor.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
			
			Text(title)
				.font(.body.weight(.medium))
				.foregroundStyle(.primary)
			
			Spacer()
			
			Text("\(count)")
				.font(.subheadline.monospacedDigit())
				.foregroundStyle(.secondary)
			
			Image(systemName: "chevron.right")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.tertiary)
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 13)
		.contentShape(Rectangle())
	}
	
	@ViewBuilder
	private var searchResultsContent: some View {
		let hasAny = !cachedMatchingBundles.isEmpty || !cachedMatchingFrequencies.isEmpty || !cachedMatchingDays.isEmpty
		if !hasAny {
			VStack(spacing: 8) {
				Image(systemName: "magnifyingglass")
					.font(.title2)
					.foregroundStyle(.secondary)
				Text("No Matching Results")
					.font(.headline)
				Text("Try another skin, weapon, or bundle name.")
					.font(.subheadline)
					.foregroundStyle(.secondary)
			}
			.frame(maxWidth: .infinity)
			.padding(28)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		} else {
			if !cachedMatchingBundles.isEmpty {
				VStack(alignment: .leading, spacing: 8) {
					ReconSectionHeader("Bundles", systemImage: "bag.fill") {
						Text("\(cachedMatchingBundles.count)")
							.font(.caption.weight(.bold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
					
					ForEach(cachedMatchingBundles.prefix(5)) { entry in
						ShopHistoryBundleCard(
							bundle: entry.bundle,
							contextText: entry.lastSeenDate.formatted(date: .abbreviated, time: .omitted),
							isActiveBadge: entry.isCurrentlyActive
						)
					}
				}
			}
			
			if !cachedMatchingFrequencies.isEmpty {
				VStack(alignment: .leading, spacing: 8) {
					ReconSectionHeader("Skins Seen", systemImage: "square.grid.2x2.fill") {
						Text("\(cachedMatchingFrequencies.count)")
							.font(.caption.weight(.bold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
					
					LazyVStack(spacing: 8) {
						ForEach(cachedMatchingSkinModels) { model in
							SkinSeenRow(model: model)
						}
					}
				}
			}
			
			if !cachedMatchingDays.isEmpty {
				VStack(alignment: .leading, spacing: 8) {
					ReconSectionHeader("Daily Offers", systemImage: "calendar") {
						Text("\(cachedMatchingDays.count)")
							.font(.caption.weight(.bold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
					
					ForEach(cachedMatchingDays.prefix(20)) { summary in
						ShopHistoryCompactDayRow(summary: summary)
					}
				}
			}
		}
	}
}

private struct FromYourWishlistSection: View {
	let day: ShopHistoryDay
	
	@EnvironmentObject private var shopHistoryStore: ShopHistoryStore
	@EnvironmentObject private var accountManager: AccountManager
	@EnvironmentObject private var wishlistManager: WishlistManager
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var previewingCard: PlayerCardInfo?
	@State private var inspectingBuddy: BuddyLevel?
	@State private var previewingTitle: PlayerTitleInfo?
	@State private var cachedMatches: [MatchedWishlistOffer] = []
	
	private struct MatchKey: Equatable {
		var dayID: String
		var revision: Int
		var wishlistCount: Int
		var accountID: User.ID?
		var assetVersion: AssetVersion?
	}
	
	private enum MatchedWishlistOffer: Identifiable {
		case skin(resolved: ResolvedLevel, count: Int)
		case card(card: PlayerCardInfo, count: Int)
		case buddy(buddy: BuddyInfo, levelID: Weapon.Buddy.Level.ID, count: Int)
		case spray(spray: SprayInfo, count: Int)
		case flex(flex: FlexInfo, count: Int)
		case title(title: PlayerTitleInfo, count: Int)
		
		var id: String {
			switch self {
			case .skin(let resolved, _): return "skin-\(resolved.skin.id.rawID)"
			case .card(let card, _): return "card-\(card.id.rawID)"
			case .buddy(let buddy, _, _): return "buddy-\(buddy.id.rawID)"
			case .spray(let spray, _): return "spray-\(spray.id.rawID)"
			case .flex(let flex, _): return "flex-\(flex.id.rawID)"
			case .title(let title, _): return "title-\(title.id.rawID)"
			}
		}
	}
	
	private func computeMatchedOffers() -> [MatchedWishlistOffer] {
		guard let assets else { return [] }
		let accountID = accountManager.activeAccount?.id
		var items: [MatchedWishlistOffer] = []
		var seenIDs: Set<String> = []
		
		for levelID in day.offerSkinLevelIDs {
			guard let resolved = assets.resolveSkin(levelID),
				  wishlistManager.contains(resolved.skin.id) else { continue }
			let item = MatchedWishlistOffer.skin(
				resolved: resolved,
				count: shopHistoryStore.appearanceCount(for: resolved.skin.id, accountID: accountID, assets: assets)
			)
			if seenIDs.insert(item.id).inserted {
				items.append(item)
			}
		}
		
		if let accessories = day.accessoryOffers {
			for offer in accessories {
				if let cardID = offer.card,
				   wishlistManager.contains(kind: .card, itemID: cardID.rawID),
				   let info = assets.playerCards[cardID] {
					let count = shopHistoryStore.appearanceStats(
						for: WishlistEntry(kind: .card, itemID: cardID.rawID),
						accountID: accountID,
						assets: assets
					).count
					let item = MatchedWishlistOffer.card(card: info, count: count)
					if seenIDs.insert(item.id).inserted {
						items.append(item)
					}
				} else if let buddyLevel = offer.buddy,
						  let info = assets.resolveBuddy(buddyLevel),
						  wishlistManager.contains(kind: .buddy, itemID: info.id.rawID) {
					let count = shopHistoryStore.appearanceStats(
						for: WishlistEntry(kind: .buddy, itemID: info.id.rawID),
						accountID: accountID,
						assets: assets
					).count
					let item = MatchedWishlistOffer.buddy(buddy: info, levelID: buddyLevel, count: count)
					if seenIDs.insert(item.id).inserted {
						items.append(item)
					}
				} else if let sprayID = offer.spray,
						  wishlistManager.contains(kind: .spray, itemID: sprayID.rawID),
						  let info = assets.sprays[sprayID] {
					let count = shopHistoryStore.appearanceStats(
						for: WishlistEntry(kind: .spray, itemID: sprayID.rawID),
						accountID: accountID,
						assets: assets
					).count
					let item = MatchedWishlistOffer.spray(spray: info, count: count)
					if seenIDs.insert(item.id).inserted {
						items.append(item)
					}
				} else if let totemID = offer.totem,
						  wishlistManager.contains(kind: .flex, itemID: totemID.rawID),
						  let info = assets.flex[totemID] {
					let count = shopHistoryStore.appearanceStats(
						for: WishlistEntry(kind: .flex, itemID: totemID.rawID),
						accountID: accountID,
						assets: assets
					).count
					let item = MatchedWishlistOffer.flex(flex: info, count: count)
					if seenIDs.insert(item.id).inserted {
						items.append(item)
					}
				} else if let titleID = offer.title,
						  wishlistManager.contains(kind: .title, itemID: titleID.rawID),
						  let info = assets.playerTitles[titleID] {
					let count = shopHistoryStore.appearanceStats(
						for: WishlistEntry(kind: .title, itemID: titleID.rawID),
						accountID: accountID,
						assets: assets
					).count
					let item = MatchedWishlistOffer.title(title: info, count: count)
					if seenIDs.insert(item.id).inserted {
						items.append(item)
					}
				}
			}
		}
		
		return items
	}
	
	var body: some View {
		Group {
			if !cachedMatches.isEmpty {
				VStack(alignment: .leading, spacing: 8) {
					ReconSectionHeader("From Your Wishlist", systemImage: "heart.fill")
					
					VStack(spacing: 0) {
						ForEach(Array(cachedMatches.enumerated()), id: \.element.id) { index, match in
							matchedRow(for: match)
							
							if index < cachedMatches.count - 1 {
								Divider()
									.opacity(Double(0.25))
									.padding(.leading, 82)
							}
						}
					}
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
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
		.task(id: MatchKey(
			dayID: day.id,
			revision: shopHistoryStore.revision,
			wishlistCount: wishlistManager.entries.count,
			accountID: accountManager.activeAccount?.id,
			assetVersion: assets?.version
		)) {
			cachedMatches = computeMatchedOffers()
		}
	}
	
	@ViewBuilder
	private func matchedRow(for match: MatchedWishlistOffer) -> some View {
		switch match {
		case .skin(let resolved, let count):
			let image = resolved.skin.chromas.first?.fullRender ?? resolved.displayIcon
			NavigationLink {
				SkinDetailsView(skin: resolved.skin)
			} label: {
				rowBody(
					title: resolved.skin.displayName,
					count: count,
					image: image,
					fallbackSystemIcon: nil
				)
			}
			.buttonStyle(.reconCardPress)
			
		case .card(let card, let count):
			Button {
				previewingCard = card
			} label: {
				rowBody(
					title: card.displayName,
					count: count,
					image: card.smallArt,
					fallbackSystemIcon: nil
				)
			}
			.buttonStyle(.reconCardPress)
			
		case .buddy(let buddy, let levelID, let count):
			Button {
				inspectingBuddy = BuddyLevel(id: levelID, buddy: buddy)
			} label: {
				rowBody(
					title: buddy.displayName,
					count: count,
					image: buddy.displayIcon,
					fallbackSystemIcon: nil
				)
			}
			.buttonStyle(.reconCardPress)
			
		case .spray(let spray, let count):
			NavigationLink {
				ExpressionDetailsView(subject: .spray(spray))
			} label: {
				rowBody(
					title: spray.displayName,
					count: count,
					image: spray.bestIcon,
					fallbackSystemIcon: nil
				)
			}
			.buttonStyle(.reconCardPress)
			
		case .flex(let flex, let count):
			NavigationLink {
				ExpressionDetailsView(subject: .totem(flex))
			} label: {
				rowBody(
					title: flex.displayName,
					count: count,
					image: flex.displayIcon,
					fallbackSystemIcon: nil
				)
			}
			.buttonStyle(.reconCardPress)
			
		case .title(let title, let count):
			Button {
				previewingTitle = title
			} label: {
				rowBody(
					title: title.titleText ?? title.displayName ?? "Title",
					count: count,
					image: nil,
					fallbackSystemIcon: "textformat"
				)
			}
			.buttonStyle(.reconCardPress)
		}
	}
	
	private func rowBody(
		title: String,
		count: Int,
		image: AssetImage?,
		fallbackSystemIcon: String?
	) -> some View {
		HStack(spacing: 12) {
			if let image {
				image.view(bucket: .icon)
					.frame(width: 54, height: 28)
			} else if let fallbackSystemIcon {
				Image(systemName: fallbackSystemIcon)
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.secondary)
					.frame(width: 54, height: 28)
			}
			
			VStack(alignment: .leading, spacing: 2) {
				Text(title)
					.font(.subheadline.weight(.medium))
					.foregroundStyle(.primary)
					.lineLimit(1)
				
				Group {
					if day.isCurrentlyActive {
						if count == 1 {
							Text("In your shop now · once")
						} else {
							Text("In your shop now · \(count) times")
						}
					} else {
						if count == 1 {
							Text("In last recorded shop · once")
						} else {
							Text("In last recorded shop · \(count) times")
						}
					}
				}
				.font(.caption)
				.foregroundStyle(.secondary)
			}
			
			Spacer(minLength: 8)
			
			Image(systemName: "heart.fill")
				.font(.subheadline)
				.foregroundStyle(Color.valorantRed)
			
			Image(systemName: "chevron.right")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.tertiary)
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 12)
		.contentShape(Rectangle())
	}
}
