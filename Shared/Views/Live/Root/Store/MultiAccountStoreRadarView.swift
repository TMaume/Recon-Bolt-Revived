import SwiftUI
import ValorantAPI

struct MultiAccountStoreRadarView: View {
	private enum RadarLayoutMode: String, CaseIterable, Identifiable {
		case byAccount = "By Account"
		case allOffers = "All Offers"
		var id: String { rawValue }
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
					label: { $0.rawValue }
				)
				
				if model.entries.isEmpty {
					emptyStateCard
				} else if layoutMode == .byAccount {
					ForEach(Array(model.entries.enumerated()), id: \.element.id) { idx, entry in
						accountStoreCard(entry: entry, tint: accountTint(for: idx))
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
		.onChange(of: accountManager.activeAccount?.id) { newActiveID in
			model.updateActiveAccount(newActiveID)
		}
		.onChange(of: wishlistManager.entries) { _ in
			model.recomputeWishlistHits(wishlistManager: wishlistManager, assets: assets)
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
	}
	
	private func accountStoreCard(entry: AccountStoreRadarEntry, tint: Color) -> some View {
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
						.foregroundStyle(Color.accentColor)
						.padding(.horizontal, 6)
						.padding(.vertical, 2)
						.background(Color.accentColor.opacity(Double(0.14)), in: Capsule())
				}
				
				Spacer()
				
				if !entry.isActive {
					Button("Switch") {
						try? accountManager.setActive(entry.accountID)
					}
					.font(.caption2.weight(.bold))
					.foregroundStyle(Color.accentColor)
					.padding(.horizontal, 9)
					.padding(.vertical, 4)
					.background(Color.accentColor.opacity(Double(0.14)), in: Capsule())
					.buttonStyle(.plain)
				}
			}
			
			switch entry.state {
			case .idle, .loading:
				LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
					ForEach(0..<4, id: \.self) { _ in
						VStack(alignment: .leading, spacing: 6) {
							RoundedRectangle(cornerRadius: 6, style: .continuous)
								.fill(Color.secondary.opacity(Double(0.16)))
								.frame(height: 44)
							Text("Weapon Skin")
								.font(.caption2.weight(.semibold))
								.lineLimit(1)
							Text("0,000 VP")
								.font(.caption2)
								.foregroundStyle(.secondary)
						}
						.padding(8)
						.frame(maxWidth: .infinity, alignment: .leading)
						.background(Color.secondary.opacity(Double(0.08)), in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
					}
				}
				.redacted(reason: .placeholder)
				.accessibilityLabel("Fetching daily storefront")
				
			case .failed(let message):
				HStack(spacing: 8) {
					Image(systemName: "exclamationmark.triangle.fill")
						.foregroundStyle(Color.valorantRed)
					Text(message)
						.font(.caption)
						.foregroundStyle(.secondary)
				}
				.padding(.vertical, 6)
				
			case .loaded(let storefront, let wallet, let fetchedAt):
				loadedStoreBody(
					entry: entry,
					storefront: storefront,
					wallet: wallet,
					fetchedAt: fetchedAt
				)
			}
		}
		.padding(14)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: entry.isActive ? .accentColor : nil)
	}
	
	@ViewBuilder
	private func loadedStoreBody(
		entry: AccountStoreRadarEntry,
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
		
		LazyVGrid(columns: Self.offerColumns, spacing: 10) {
			ForEach(storefront.dailySkinStore.offers) { offer in
				OfferCell(
					offer: offer,
					isWishlisted: wishlistManager.isOfferWishlisted(offer, assets: assets)
				)
			}
		}
		
		if let nightMarket = storefront.nightMarket {
			let isExpanded = expandedNightMarketIDs.contains(entry.accountID)
			Button {
				withAnimation(.easeInOut(duration: Double(0.18))) {
					if isExpanded {
						expandedNightMarketIDs.remove(entry.accountID)
					} else {
						expandedNightMarketIDs.insert(entry.accountID)
					}
				}
			} label: {
				HStack(spacing: 6) {
					Image(systemName: "moon.stars.fill")
						.foregroundStyle(Color.accentColor)
					Text("Night Market (\(nightMarket.offers.count) offers)")
						.font(.caption.weight(.bold))
					Spacer()
					Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
						.font(.caption2.weight(.semibold))
						.foregroundStyle(.secondary)
				}
				.padding(10)
				.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
			}
			.buttonStyle(.plain)
			
			if isExpanded {
				LazyVGrid(columns: Self.offerColumns, spacing: 10) {
					ForEach(nightMarket.offers) { nmOffer in
						OfferCell(
							offer: nmOffer.offer,
							isWishlisted: wishlistManager.isOfferWishlisted(nmOffer.offer, assets: assets),
							nightMarketDiscountPercent: nmOffer.discountPercent,
							nightMarketDiscountedCost: nmOffer.discountedCosts
						)
					}
				}
			}
		}
	}
	
	private var allOffersGrid: some View {
		let flattened: [FlattenedOffer] = {
			var items: [FlattenedOffer] = []
			for (idx, entry) in model.entries.enumerated() {
				guard case .loaded(let storefront, _, _) = entry.state else { continue }
				let tint = accountTint(for: idx)
				for offer in storefront.dailySkinStore.offers {
					items.append(FlattenedOffer(
						id: "\(entry.accountID.description):daily:\(offer.id)",
						accountShortName: entry.shortName,
						accountTint: tint,
						offer: offer,
						isWishlisted: wishlistManager.isOfferWishlisted(offer, assets: assets)
					))
				}
				if let nightMarket = storefront.nightMarket {
					for nmOffer in nightMarket.offers {
						items.append(FlattenedOffer(
							id: "\(entry.accountID.description):nm:\(nmOffer.id)",
							accountShortName: entry.shortName,
							accountTint: tint,
							offer: nmOffer.offer,
							isWishlisted: wishlistManager.isOfferWishlisted(nmOffer.offer, assets: assets),
							nightMarketDiscountPercent: nmOffer.discountPercent,
							nightMarketDiscountedCost: nmOffer.discountedCosts
						))
					}
				}
			}
			return items.sorted { lhs, rhs in
				if lhs.isWishlisted != rhs.isWishlisted { return lhs.isWishlisted }
				return false
			}
		}()
		
		return LazyVGrid(columns: Self.offerColumns, spacing: 12) {
			ForEach(flattened) { item in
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
							.foregroundStyle(Color.accentColor)
						}
					}
					.padding(.horizontal, 4)
					
					OfferCell(
						offer: item.offer,
						isWishlisted: item.isWishlisted,
						nightMarketDiscountPercent: item.nightMarketDiscountPercent,
						nightMarketDiscountedCost: item.nightMarketDiscountedCost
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
						.foregroundStyle(Color.accentColor)
				}
				
				VStack(spacing: 8) {
					ForEach(hits) { hit in
						NavigationLink {
							SkinDetailsView(skin: hit.skin)
						} label: {
							HStack(spacing: 10) {
								Image(systemName: hit.isNightMarket ? "moon.stars.fill" : "sparkles")
									.font(.subheadline.weight(.bold))
									.foregroundStyle(Color.accentColor)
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
											.foregroundStyle(Color.accentColor)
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
				Text("Scanned \(loadedCount) \(loadedCount == 1 ? "account" : "accounts") · No wishlist matches today")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
				Spacer()
			}
			.padding(12)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		}
	}
}
