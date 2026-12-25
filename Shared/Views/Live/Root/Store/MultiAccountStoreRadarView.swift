import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct MultiAccountStoreRadarView: View {
	private enum RadarLayoutMode: String, CaseIterable, Identifiable {
		case byAccount = "By Account"
		case allOffers = "All Offers"
		var id: String { rawValue }
		
		var localizedTitle: String {
			switch self {
			case .byAccount: return String(localized: "By Account")
			case .allOffers: return String(localized: "All Offers")
			}
		}
	}
	
	private struct FlattenedOffer: Identifiable {
		var id: String
		var accountShortName: String
		var accountTint: Color
		var offer: StoreOffer
		var isWishlisted: Bool
		var nightMarketDiscountPercent: Int? = nil
		var nightMarketDiscountedCost: [Currency.ID: Int]? = nil
		var isNightMarket: Bool { nightMarketDiscountPercent != nil }
	}
	
	@ObservedObject private var model = MultiAccountStoreRadarModel.shared
	@EnvironmentObject private var accountManager: AccountManager
	@EnvironmentObject private var wishlistManager: WishlistManager
	@EnvironmentObject private var shopHistoryStore: ShopHistoryStore
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var layoutMode: RadarLayoutMode = .byAccount
	@State private var expandedNightMarketIDs: Set<User.ID> = []
	@State private var cachedFlattenedOffers: [FlattenedOffer] = []
	@State private var cachedWishlistedOfferIDs: Set<StoreOffer.ID> = []
	
	private static let offerColumns = [
		GridItem(.flexible(), spacing: 12),
		GridItem(.flexible(), spacing: 12),
	]
	
	private static let accountPalette: [Color] = [
		.accentColor, .valorantBlue, .purple, .orange, .valorantPositive, .valorantGold,
	]
	
	private func accountTint(for index: Int) -> Color {
		Self.accountPalette[abs(index) % Self.accountPalette.count]
	}
	
	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 16) {
				RadarWishlistBannerView(hits: model.wishlistHits, entries: model.entries)
				
				ReconSegmentedBar(
					options: RadarLayoutMode.allCases,
					selection: $layoutMode,
					isScrollable: false,
					label: \.localizedTitle
				)
				
				if model.entries.isEmpty {
					emptyStateCard
				} else if layoutMode == .byAccount {
					ForEach(Array(model.entries.enumerated()), id: \.element.id) { idx, entry in
						RadarAccountCardView(
							entry: entry,
							tint: accountTint(for: idx),
							isNightMarketExpanded: expandedNightMarketIDs.contains(entry.accountID),
							wishlistedOfferIDs: cachedWishlistedOfferIDs,
							onSwitchAccount: {
								try? accountManager.setActive(entry.accountID)
							},
							onToggleNightMarket: {
								if expandedNightMarketIDs.contains(entry.accountID) {
									expandedNightMarketIDs.remove(entry.accountID)
								} else {
									expandedNightMarketIDs.insert(entry.accountID)
								}
							}
						)
						.equatable()
					}
				} else {
					allOffersGrid
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Store Radar")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .navigationBarTrailing) {
				AsyncButton {
					await refreshStores(force: true)
				} label: {
					if model.isRefreshingAll {
						ProgressView().controlSize(.small)
					} else {
						Image(systemName: "arrow.clockwise")
					}
				}
				.disabled(model.isRefreshingAll)
			}
		}
		.refreshable {
			await refreshStores(force: true)
		}
		.task(id: accountManager.allKnownAccountIDs) {
			await refreshStores(force: false)
		}
		.onAppear {
			rebuildCaches()
		}
		.onChange(of: model.entries.count) { _ in
			rebuildCaches()
		}
		.onChange(of: model.isRefreshingAll) { _ in
			rebuildCaches()
		}
		.onChange(of: accountManager.activeAccount?.id) { newActiveID in
			model.updateActiveAccount(newActiveID)
		}
		.onChange(of: wishlistManager.entries) { _ in
			model.recomputeWishlistHits(wishlistManager: wishlistManager, assets: assets)
			rebuildCaches()
		}
	}
	
	private func refreshStores(force: Bool) async {
		await model.loadAllStores(
			accountManager: accountManager,
			shopHistoryStore: shopHistoryStore,
			wishlistManager: wishlistManager,
			assets: assets,
			force: force
		)
		rebuildCaches()
	}
	
	private func rebuildCaches() {
		var flattened: [FlattenedOffer] = []
		var wishlisted: Set<StoreOffer.ID> = []
		
		for (idx, entry) in model.entries.enumerated() {
			guard case .loaded(let storefront, _, _) = entry.state else { continue }
			let tint = accountTint(for: idx)
			
			for offer in storefront.dailySkinStore.offers {
				let isWished = wishlistManager.isOfferWishlisted(offer, assets: assets)
				if isWished {
					wishlisted.insert(offer.id)
				}
				flattened.append(FlattenedOffer(
					id: "\(entry.accountID.description):daily:\(offer.id)",
					accountShortName: entry.shortName,
					accountTint: tint,
					offer: offer,
					isWishlisted: isWished
				))
			}
			
			if let nightMarket = storefront.nightMarket {
				for nmOffer in nightMarket.offers {
					let isWished = wishlistManager.isOfferWishlisted(nmOffer.offer, assets: assets)
					if isWished {
						wishlisted.insert(nmOffer.offer.id)
					}
					flattened.append(FlattenedOffer(
						id: "\(entry.accountID.description):nm:\(nmOffer.id)",
						accountShortName: entry.shortName,
						accountTint: tint,
						offer: nmOffer.offer,
						isWishlisted: isWished,
						nightMarketDiscountPercent: nmOffer.discountPercent,
						nightMarketDiscountedCost: nmOffer.discountedCosts
					))
				}
			}
		}
		
		cachedWishlistedOfferIDs = wishlisted
		cachedFlattenedOffers = flattened.sorted { lhs, rhs in
			if lhs.isWishlisted != rhs.isWishlisted { return lhs.isWishlisted }
			return false
		}
	}
	
	private var allOffersGrid: some View {
		LazyVGrid(columns: Self.offerColumns, spacing: 12) {
			ForEach(cachedFlattenedOffers) { item in
				VStack(alignment: .leading, spacing: 6) {
					HStack(spacing: 5) {
						Circle()
							.fill(item.accountTint)
							.frame(width: 6, height: 6)
						Text(item.accountShortName)
							.font(.system(size: 10, weight: .bold))
							.foregroundStyle(item.accountTint)
							.lineLimit(1)
						Spacer()
						if item.isNightMarket {
							HStack(spacing: 3) {
								Image(systemName: "moon.stars.fill")
								Text("NM")
							}
							.font(.system(size: 9, weight: .bold))
							.foregroundStyle(.tint)
						}
					}
					.padding(.horizontal, 4)
					
					OfferCell(
						offer: item.offer,
						isWishlisted: item.isWishlisted,
						nightMarketDiscountPercent: item.nightMarketDiscountPercent,
						nightMarketDiscountedCost: item.nightMarketDiscountedCost,
						imageBucket: .widgetCard,
						usesFlatSurface: true
					)
				}
			}
		}
	}
	
	private var emptyStateCard: some View {
		VStack(spacing: 10) {
			Image(systemName: "bag.badge.questionmark")
				.font(.largeTitle)
				.foregroundStyle(.secondary)
			Text("No Linked Accounts")
				.font(.headline)
			Text("Sign in to your accounts in Settings to scan all daily stores side by side.")
				.font(.caption)
				.foregroundStyle(.secondary)
				.multilineTextAlignment(.center)
		}
		.frame(maxWidth: .infinity)
		.padding(24)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
	}
}

private struct RadarAccountCardView: View, Equatable {
	let entry: AccountStoreRadarEntry
	let tint: Color
	let isNightMarketExpanded: Bool
	let wishlistedOfferIDs: Set<StoreOffer.ID>
	let onSwitchAccount: () -> Void
	let onToggleNightMarket: () -> Void
	
	@Environment(\.colorScheme) private var colorScheme
	
	static func == (lhs: Self, rhs: Self) -> Bool {
		guard lhs.entry.accountID == rhs.entry.accountID,
			  lhs.entry.displayName == rhs.entry.displayName,
			  lhs.entry.isActive == rhs.entry.isActive,
			  lhs.isNightMarketExpanded == rhs.isNightMarketExpanded,
			  lhs.tint == rhs.tint,
			  lhs.wishlistedOfferIDs == rhs.wishlistedOfferIDs else {
			return false
		}
		switch (lhs.entry.state, rhs.entry.state) {
		case (.idle, .idle), (.loading, .loading):
			return true
		case (.failed(let a), .failed(let b)):
			return a == b
		case (.loaded(_, _, let aDate), .loaded(_, _, let bDate)):
			return aDate == bDate
		default:
			return false
		}
	}
	
	var body: some View {
		VStack(alignment: .leading, spacing: 12) {
			HStack(spacing: 8) {
				Circle()
					.fill(tint)
					.frame(width: 8, height: 8)
				
				Text(entry.displayName)
					.font(.headline.weight(.bold))
					.lineLimit(1)
				
				if entry.isActive {
					Text("ACTIVE")
						.font(.system(size: 8.5, weight: .black))
						.foregroundStyle(.tint)
						.padding(.horizontal, 6)
						.padding(.vertical, 2)
						.background { Capsule().fill(.tint).opacity(Double(0.14)) }
				}
				
				Spacer()
				
				if !entry.isActive {
					Button("Switch", action: onSwitchAccount)
						.font(.caption2.weight(.bold))
						.foregroundStyle(.tint)
						.padding(.horizontal, 9)
						.padding(.vertical, 4)
						.background { Capsule().fill(.tint).opacity(Double(0.14)) }
						.buttonStyle(.plain)
				}
			}
			
			let statePhase: Int = {
				switch entry.state {
				case .idle, .loading: return 0
				case .failed: return 1
				case .loaded: return 2
				}
			}()
			Group {
				switch entry.state {
				case .idle, .loading:
					VStack(spacing: 10) {
						HStack(spacing: 10) {
							Text("0,000 VP  000 RP")
								.font(.caption.weight(.bold))
								.foregroundStyle(.secondary)
							Spacer()
							Text("00:00:00")
								.font(.caption2.weight(.semibold).monospacedDigit())
								.foregroundStyle(.secondary)
						}
						
						VStack(spacing: 12) {
							ForEach(0..<2, id: \.self) { _ in
								HStack(spacing: 12) {
									skeletonCell
									skeletonCell
								}
							}
						}
					}
					.redacted(reason: .placeholder)
					.accessibilityLabel("Fetching daily storefront")
					.transition(.opacity)
					
				case .failed(let message):
					HStack(spacing: 8) {
						Image(systemName: "exclamationmark.triangle.fill")
							.foregroundStyle(Color.valorantRed)
						Text(message)
							.font(.caption)
							.foregroundStyle(.secondary)
					}
					.padding(.vertical, 6)
					.transition(.opacity)
					
				case .loaded(let storefront, let wallet, let fetchedAt):
					loadedStoreBody(
						storefront: storefront,
						wallet: wallet,
						fetchedAt: fetchedAt
					)
					.transition(.opacity)
				}
			}
			.skeletonCrossfade(value: statePhase)
		}
		.padding(14)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: entry.isActive ? .accentColor : nil)
	}
	
	private var skeletonCell: some View {
		VStack(alignment: .leading, spacing: 10) {
			RoundedRectangle(cornerRadius: 4, style: .continuous)
				.fill(Color.secondary.opacity(Double(0.18)))
				.frame(width: 18, height: 18)
			
			RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
				.fill(Color.secondary.opacity(Double(0.14)))
				.frame(height: 68)
				.frame(maxWidth: .infinity)
			
			Spacer(minLength: 0)
			
			VStack(alignment: .leading, spacing: 6) {
				Text("Weapon Skin Name")
					.font(.subheadline.weight(.semibold))
					.lineLimit(2)
				HStack {
					Spacer(minLength: 0)
					Text("0,000 VP")
						.font(.subheadline.weight(.semibold).monospacedDigit())
						.foregroundStyle(.secondary)
				}
			}
		}
		.padding(12)
		.frame(maxWidth: .infinity, minHeight: 172, alignment: .topLeading)
		.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
	}
	
	@ViewBuilder
	private func loadedStoreBody(
		storefront: Storefront,
		wallet: StoreWallet?,
		fetchedAt: Date
	) -> some View {
		HStack(spacing: 10) {
			if let wallet {
				HStack(spacing: 10) {
					CurrencyLabel(amount: wallet[.valorantPoints], currencyID: .valorantPoints)
					CurrencyLabel(amount: wallet[.radianitePoints], currencyID: .radianitePoints)
					CurrencyLabel(amount: wallet[.kingdomCredits], currencyID: .kingdomCredits)
				}
				.font(.caption.weight(.bold))
				.foregroundStyle(.secondary)
				.lineLimit(1)
				.minimumScaleFactor(0.75)
			}
			
			Spacer()
			
			HStack(spacing: 4) {
				CountdownText(target: fetchedAt.addingTimeInterval(storefront.dailySkinStore.remainingDuration))
				Image(systemName: "clock")
			}
			.font(.caption2.weight(.semibold).monospacedDigit())
			.foregroundStyle(.secondary)
		}
		
		twoColumnOfferRows(storefront.dailySkinStore.offers) { offer in
			OfferCell(
				offer: offer,
				isWishlisted: wishlistedOfferIDs.contains(offer.id),
				imageBucket: .widgetCard,
				usesFlatSurface: true
			)
		}
		
		if let nightMarket = storefront.nightMarket {
			Button(action: onToggleNightMarket) {
				HStack(spacing: 6) {
					Image(systemName: "moon.stars.fill")
						.foregroundStyle(.tint)
					Text("Night Market (\(nightMarket.offers.count) offers)")
						.font(.caption.weight(.bold))
					Spacer()
					Image(systemName: isNightMarketExpanded ? "chevron.up" : "chevron.down")
						.font(.caption2.weight(.semibold))
						.foregroundStyle(.secondary)
				}
				.padding(10)
				.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
			}
			.buttonStyle(.plain)
			
			if isNightMarketExpanded {
				twoColumnOfferRows(nightMarket.offers) { nmOffer in
					OfferCell(
						offer: nmOffer.offer,
						isWishlisted: wishlistedOfferIDs.contains(nmOffer.offer.id),
						nightMarketDiscountPercent: nmOffer.discountPercent,
						nightMarketDiscountedCost: nmOffer.discountedCosts,
						imageBucket: .widgetCard,
						usesFlatSurface: true
					)
				}
				.transition(.opacity)
			}
		}
	}
	
	private func twoColumnOfferRows<Item: Identifiable, Cell: View>(
		_ items: [Item],
		@ViewBuilder cell: @escaping (Item) -> Cell
	) -> some View {
		let rowCount = (items.count + 1) / 2
		return VStack(spacing: 10) {
			ForEach(0..<rowCount, id: \.self) { row in
				let leftIndex = row * 2
				let rightIndex = leftIndex + 1
				HStack(alignment: .top, spacing: 10) {
					cell(items[leftIndex])
					if rightIndex < items.count {
						cell(items[rightIndex])
					} else {
						Color.clear
							.frame(maxWidth: .infinity)
					}
				}
			}
		}
	}
}

private struct RadarWishlistBannerView: View {
	let hits: [RadarWishlistHit]
	let entries: [AccountStoreRadarEntry]
	
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		let loadedCount = entries.count {
			if case .loaded = $0.state { return true }
			return false
		}
		
		if !hits.isEmpty {
			VStack(alignment: .leading, spacing: 10) {
				ReconSectionHeader("Wishlist Radar Hits", systemImage: "heart.fill", tint: .accentColor) {
					Text("\(hits.count) FOUND")
						.font(.caption2.weight(.bold).monospacedDigit())
						.foregroundStyle(.tint)
				}
				
				VStack(spacing: 8) {
					ForEach(hits) { hit in
						NavigationLink {
							SkinDetailsView(skin: hit.skin)
						} label: {
							HStack(spacing: 10) {
								Image(systemName: hit.isNightMarket ? "moon.stars.fill" : "sparkles")
									.font(.subheadline.weight(.bold))
									.foregroundStyle(.tint)
									.frame(width: 28, height: 28)
									.background(
										Color.accentColor.opacity(Double(0.14)),
										in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
									)
								
								VStack(alignment: .leading, spacing: 2) {
									Text(hit.skinName)
										.font(.subheadline.weight(.bold))
										.foregroundStyle(.primary)
										.lineLimit(1)
									HStack(spacing: 5) {
										Text(hit.accountName)
											.font(.caption2.weight(.semibold))
											.foregroundStyle(.tint)
										if let discount = hit.discountPercent {
											Text("Night Market -\(discount)%")
												.font(.caption2.weight(.bold))
												.foregroundStyle(Color.valorantPositive)
										} else {
											Text("Daily Offer")
												.font(.caption2)
												.foregroundStyle(.secondary)
										}
									}
								}
								
								Spacer()
								
								CurrencyLabel.multiple(for: hit.price)
									.font(.caption.weight(.bold))
									.foregroundStyle(.primary)
							}
							.padding(10)
							.background(
								Color.tertiaryGroupedBackground.opacity(Double(0.65)),
								in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
							)
						}
						.buttonStyle(.reconCardPress)
					}
				}
				.padding(12)
				.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: .accentColor)
			}
		} else if loadedCount > 0 {
			HStack(spacing: 8) {
				Image(systemName: "checkmark.circle.fill")
					.foregroundStyle(Color.valorantPositive)
				Group {
					if loadedCount == 1 {
						Text("Scanned 1 account · No wishlist matches today")
					} else {
						Text("Scanned \(loadedCount) accounts · No wishlist matches today")
					}
				}
				.font(.caption.weight(.semibold))
				.foregroundStyle(.secondary)
				Spacer()
			}
			.padding(12)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		}
	}
}
