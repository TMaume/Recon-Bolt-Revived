import ReconBoltWidgetCore
import SwiftUI
import Combine
import ValorantAPI

private struct StoreWishlistToolbarIcon: View {
	@EnvironmentObject private var wishlistManager: WishlistManager
	
	var body: some View {
		Image(systemName: wishlistManager.entries.isEmpty ? "heart" : "heart.fill")
	}
}

private struct StoreWishlistFooterRow: View {
	@EnvironmentObject private var wishlistManager: WishlistManager
	
	var body: some View {
		NavigationLink {
			WishlistView()
		} label: {
			StoreFeatureRow(
				icon: "heart",
				title: "Wishlist",
				trailingText: wishlistManager.entries.isEmpty ? nil : "\(wishlistManager.entries.count)"
			)
		}
		.buttonStyle(.tactileRow)
	}
}

struct StoreTabView: View {
	let userID: User.ID
	var isTabActive: Bool = true
	var isInitialTab: Bool = false
	
	private enum StoreLoadState: Equatable {
		case loading
		case loaded
		case failed
	}
	
	@State private var storefront: Storefront?
	@State private var wallet: StoreWallet?
	@State private var updateTime: Date = .now
	@State private var loadState: StoreLoadState
	@State private var lastRefreshDate: Date?
	@State private var isRefreshing = false
	@State private var shouldExpandNightMarket = false
	
	@Environment(\.valorantLoad) private var load
	@Environment(\.assets) private var assets
	@Environment(\.assetManager) private var assetManager
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.progressTimelineStoreRef) private var progressTimelineStore
	@Environment(\.shopHistoryStoreRef) private var shopHistoryStore
	@Environment(\.wishlistManagerRef) private var wishlistManager
	
	private struct StorefrontCacheSnapshot: Codable {
		var userID: User.ID? = nil
		var storefront: Storefront
		var wallet: StoreWallet
		var updateTime: Date
		
		func isValid(for expectedUserID: User.ID, at now: Date = .now) -> Bool {
			if let userID, userID != expectedUserID {
				return false
			}
			let remaining = storefront.dailySkinStore.remainingDuration
			guard remaining > 0 else { return false }
			let dailyExpiry = updateTime.addingTimeInterval(remaining)
			return now < dailyExpiry
		}
	}
	
	init(userID: User.ID, isTabActive: Bool = true, isInitialTab: Bool = false) {
		self.userID = userID
		self.isTabActive = isTabActive
		self.isInitialTab = isInitialTab
		
		if isInitialTab,
		   let cached = LocalJSONStore.load(
			StorefrontCacheSnapshot.self,
			from: Self.storefrontCacheFilename(for: userID)
		   ),
		   cached.isValid(for: userID, at: .now) {
			self._storefront = State(initialValue: cached.storefront)
			self._wallet = State(initialValue: cached.wallet)
			self._updateTime = State(initialValue: cached.updateTime)
			self._loadState = State(initialValue: .loaded)
		} else {
			self._storefront = State(initialValue: nil)
			self._wallet = State(initialValue: nil)
			self._updateTime = State(initialValue: .now)
			self._loadState = State(initialValue: .loading)
		}
	}
	
	private static func storefrontCacheFilename(for userID: User.ID) -> String {
		"StorefrontCache.\(userID.rawID.description).v1.json"
	}
	
	private static let currencies: [Currency.ID] = [.valorantPoints, .radianitePoints, .kingdomCredits]
	private let refreshCooldown: TimeInterval = 60
	
	private struct LoadTrigger: Equatable {
		var userID: User.ID
		var isTabActive: Bool
	}
	
	var body: some View {
		ScrollView {
			VStack(spacing: 16) {
				if let storefront, let wallet {
					walletHeaderBar(wallet: wallet)
					
					StoreDetailsView(
						updateTime: updateTime,
						storefront: storefront,
						wallet: wallet,
						userID: userID,
						autoExpandNightMarket: $shouldExpandNightMarket,
						showWalletFooter: false
					)
				} else if loadState == .failed {
					emptyStoreCard
				} else {
					storeLoadingSkeleton
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Store")
		.toolbar {
			ToolbarItemGroup(placement: .navigationBarTrailing) {
				NavigationLink {
					MultiAccountStoreRadarView()
				} label: {
					Image(systemName: "square.stack.3d.up")
				}
				.accessibilityLabel("Multi-Account Store Radar")
				
				NavigationLink {
					WishlistView()
				} label: {
					StoreWishlistToolbarIcon()
				}
				
				NavigationLink {
					ShopHistoryView()
				} label: {
					Image(systemName: "clock.arrow.circlepath")
				}
				
				AsyncButton {
					await refreshStore(force: true)
				} label: {
					if isRefreshing {
						ProgressView()
							.controlSize(.small)
					} else {
						Image(systemName: "arrow.clockwise")
					}
				}
				.disabled(isRefreshing)
			}
		}
		.refreshable {
			await refreshStore(force: true)
		}
		.task(id: LoadTrigger(userID: userID, isTabActive: isTabActive)) {
			guard isTabActive else { return }
			await hydrateStoreSnapshotIfNeeded()
			await refreshStore(force: false)
		}
		.onSceneActivation {
			guard isTabActive else { return }
			await refreshStore(force: true)
		}
		.deepLinkHandler { link in
			switch link {
			case .inApp(.store(let expandNightMarket)):
				if expandNightMarket {
					shouldExpandNightMarket = true
				}
			default:
				break
			}
		}
		.id(userID)
	}
	
	private func walletHeaderBar(wallet: StoreWallet) -> some View {
		ScrollView(.horizontal, showsIndicators: false) {
			HStack(spacing: 8) {
				ForEach(Self.currencies, id: \.self) { currencyID in
					let info = assets?.currencies[currencyID]
					HStack(spacing: 6) {
						info?.displayIcon.view(renderingMode: .template, bucket: .icon)
							.frame(width: 16, height: 16)
							.foregroundStyle(.tint)
						
						Text(wallet[currencyID].formatted())
							.font(.subheadline.weight(.bold).monospacedDigit())
							.foregroundStyle(.primary)
					}
					.padding(.horizontal, 12)
					.padding(.vertical, 8)
					.reconSurface(radius: 999, colorScheme: colorScheme)
				}
			}
			.padding(.vertical, 2)
		}
	}
	
	@ViewBuilder
	private var emptyStoreCard: some View {
		if isRefreshing {
			storeLoadingSkeleton
		} else {
			VStack(spacing: 12) {
				Image(systemName: "bag")
					.font(.system(size: 30, weight: .semibold))
					.foregroundStyle(.tint)
					.frame(width: 56, height: 56)
					.background { RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous).fill(.tint).opacity(Double(0.14)) }
				
				Text("Store not loaded yet")
					.font(.headline)
				
				Text("Pull to refresh or tap below to inspect today's bundles, daily weapon offers, and accessories.")
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.multilineTextAlignment(.center)
				
				AsyncButton {
					await refreshStore(force: true)
				} label: {
					Label("Load Store", systemImage: "arrow.clockwise")
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.white)
						.padding(.horizontal, 20)
						.padding(.vertical, 10)
						.background(.tint, in: Capsule())
				}
				.buttonStyle(.plain)
			}
			.frame(maxWidth: .infinity)
			.padding(.vertical, 36)
			.padding(.horizontal, 20)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: .accentColor)
		}
	}
	
	private var storeLoadingSkeleton: some View {
		let offerColumns = [
			GridItem(.flexible(), spacing: 12),
			GridItem(.flexible(), spacing: 12),
		]
		let heroShape = RoundedRectangle(cornerRadius: AppRadius.hero, style: .continuous)
		
		return VStack(spacing: 16) {
			// Wallet Header Bar
			ScrollView(.horizontal, showsIndicators: false) {
				HStack(spacing: 8) {
					ForEach(0..<3, id: \.self) { _ in
						HStack(spacing: 6) {
							Circle()
								.fill(Color.secondary.opacity(Double(0.18)))
								.frame(width: 16, height: 16)
							
							Text("0,000")
								.font(.subheadline.weight(.bold).monospacedDigit())
						}
						.padding(.horizontal, 12)
						.padding(.vertical, 8)
						.reconSurface(radius: 999, colorScheme: colorScheme)
					}
				}
				.padding(.vertical, 2)
			}
			
			VStack(spacing: 18) {
				// Featured Bundle Card (16:9 hero)
				Color.secondary.opacity(Double(0.12))
					.aspectRatio(16.0 / 9.0, contentMode: .fit)
					.overlay(alignment: .topTrailing) {
						HStack(spacing: 4) {
							Text("00:00:00")
								.font(.caption.weight(.semibold).monospacedDigit())
							Image(systemName: "clock")
								.font(.caption)
						}
						.padding(.horizontal, 10)
						.padding(.vertical, 5)
						.background(Color.secondary.opacity(Double(0.16)), in: Capsule())
						.padding(12)
					}
					.overlay(alignment: .bottomLeading) {
						HStack(alignment: .bottom, spacing: 12) {
							VStack(alignment: .leading, spacing: 3) {
								Text("FEATURED BUNDLE")
									.font(.system(size: 10, weight: .bold))
									.tracking(1.3)
									.foregroundStyle(.secondary)
								
								Text("Featured Bundle Name")
									.font(.title2.bold())
									.lineLimit(1)
								
								Text("Weapon Collection")
									.font(.caption)
									.foregroundStyle(.secondary)
									.lineLimit(1)
							}
							
							Spacer(minLength: 8)
							
							Text("0,000 VP")
								.font(.subheadline.weight(.bold).monospacedDigit())
								.padding(.horizontal, 12)
								.padding(.vertical, 7)
								.background(Color.secondary.opacity(Double(0.2)), in: Capsule())
						}
						.padding(16)
					}
					.clipShape(heroShape)
					.cardStroke(AppRadius.hero, colorScheme: colorScheme)
					.background {
						heroShape
							.fill(Color.secondaryGroupedBackground)
					}
				
				// Accessory Store Card
				VStack(spacing: 12) {
					HStack(spacing: 10) {
						ForEach(0..<4, id: \.self) { _ in
							Color.clear
								.frame(width: 48, height: 48)
								.padding(6)
								.frame(maxWidth: .infinity)
								.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
						}
					}
					
					HStack(spacing: 8) {
						Text("Accessories")
							.font(.subheadline.weight(.semibold))
						
						Spacer()
						
						Text("00:00:00")
							.font(.caption.monospacedDigit())
							.foregroundStyle(.secondary)
					}
				}
				.padding(14)
				.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
				
				// Daily Offers Section
				VStack(alignment: .leading, spacing: 10) {
					ReconSectionHeader("Daily Offers", systemImage: "sparkles", tint: .accentColor) {
						Text("00:00:00")
							.font(.caption.weight(.semibold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
					
					LazyVGrid(columns: offerColumns, spacing: 12) {
						ForEach(0..<4, id: \.self) { _ in
							VStack(alignment: .leading, spacing: 10) {
								HStack(alignment: .center) {
									RoundedRectangle(cornerRadius: 4, style: .continuous)
										.fill(Color.secondary.opacity(Double(0.18)))
										.frame(width: 18, height: 18)
									Spacer()
								}
								
								RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
									.fill(Color.secondary.opacity(Double(0.14)))
									.frame(height: 68)
									.frame(maxWidth: .infinity)
									.padding(.horizontal, 4)
								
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
							.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
						}
					}
				}
			}
		}
		.redacted(reason: .placeholder)
		.accessibilityLabel("Loading Storefront")
	}
	
	private func hydrateStoreSnapshotIfNeeded() async {
		guard storefront == nil else { return }
		let filename = Self.storefrontCacheFilename(for: userID)
		guard let cached = await LocalJSONStore.loadAsync(
			StorefrontCacheSnapshot.self,
			from: filename,
			qos: .userInitiated
		), !Task.isCancelled, storefront == nil else {
			return
		}
		guard cached.isValid(for: userID, at: .now) else {
			return
		}
		storefront = cached.storefront
		wallet = cached.wallet
		updateTime = cached.updateTime
		loadState = .loaded
	}
	
	@Sendable
	private func refreshStore(force: Bool) async {
		guard !isRefreshing else { return }
		if !force, storefront != nil,
		   let lastRefreshDate, Date.now.timeIntervalSince(lastRefreshDate) < refreshCooldown {
			return
		}
		isRefreshing = true
		if storefront == nil {
			loadState = .loading
		}
		defer { isRefreshing = false }
		let signpostState = PerformanceSignpost.begin("StoreRefresh")
		defer { PerformanceSignpost.end("StoreRefresh", signpostState) }
		var didAttemptNetworkForUser = false
		await load { client in
			guard client.userID == userID, !Task.isCancelled else { return }
			didAttemptNetworkForUser = true
			async let fetchedStorefront = client.getStorefront()
			async let fetchedWallet = client.getStoreWallet()
			let resolvedStorefront = try await fetchedStorefront
			let resolvedWallet = try await fetchedWallet
			guard client.userID == userID, !Task.isCancelled else { return }
			let now = Date.now
			
			storefront = resolvedStorefront
			wallet = resolvedWallet
			updateTime = now
			lastRefreshDate = now
			loadState = .loaded
			
			LocalJSONStore.save(
				StorefrontCacheSnapshot(
					userID: userID,
					storefront: resolvedStorefront,
					wallet: resolvedWallet,
					updateTime: now
				),
				to: Self.storefrontCacheFilename(for: userID)
			)
			
			progressTimelineStore?.record(wallet: resolvedWallet, for: userID)
			shopHistoryStore?.record(storefront: resolvedStorefront, for: userID)
			let assetsSnapshot = assets
			let wishlistEntries = wishlistManager?.entries ?? []
			let accountID = userID
			if let assetsSnapshot {
				let storeSnapshot = WidgetSnapshotStore.buildStoreSnapshot(
					storefront: resolvedStorefront,
					accountID: accountID,
					assets: assetsSnapshot,
					wishlistEntries: wishlistEntries,
					fetchDate: now
				)
				WidgetSnapshotStore.saveStore(storeSnapshot, reloadWidget: true)
			}
			let walletSnapshot = WidgetSnapshotStore.buildWalletSnapshot(
				wallet: resolvedWallet,
				accountID: accountID,
				fetchDate: now
			)
			WidgetSnapshotStore.saveWallet(walletSnapshot, reloadWidget: true)
			Task(priority: .utility) {
				await StoreNotificationManager.shared.processObservedStorefront(
					resolvedStorefront,
					for: accountID,
					fetchDate: now,
					assets: assetsSnapshot,
					wishlistEntries: wishlistEntries,
					isBackground: false
				)
			}
		}
		if storefront != nil {
			loadState = .loaded
		} else if didAttemptNetworkForUser && !Task.isCancelled {
			loadState = .failed
		}
	}
}

struct StoreDetailsView: View {
	var updateTime: Date
	var storefront: Storefront
	var wallet: StoreWallet
	var userID: User.ID? = nil
	@Binding var autoExpandNightMarket: Bool
	var showWalletFooter: Bool = true
	
	@State var isNightMarketExpanded = false
	@State private var cachedWishlistMatches: [ResolvedLevel] = []
	@State private var cachedWishlistedOfferIDs: Set<StoreOffer.ID> = []
	@State private var cachedAppearanceLabels: [Weapon.Skin.ID: String] = [:]
	@State private var storeMetadataGeneration = 0
	
	@Environment(\.assets) private var assets
	@Environment(\.assetManager) private var assetManager
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.wishlistManagerRef) private var wishlistManager
	@Environment(\.shopHistoryStoreRef) private var shopHistoryStore
	
	init(
		updateTime: Date,
		storefront: Storefront,
		wallet: StoreWallet,
		userID: User.ID? = nil,
		autoExpandNightMarket: Binding<Bool> = .constant(false),
		showWalletFooter: Bool = true
	) {
		self.updateTime = updateTime
		self.storefront = storefront
		self.wallet = wallet
		self.userID = userID
		self._autoExpandNightMarket = autoExpandNightMarket
		self.showWalletFooter = showWalletFooter
	}
	
	private struct StorefrontCacheSnapshot: Codable {
		var storefront: Storefront
		var wallet: StoreWallet
		var updateTime: Date
	}
	
	private static func storefrontCacheFilename(for userID: User.ID) -> String {
		"StorefrontCache.\(userID.rawID.description).v1.json"
	}
	
	private static let currencies: [Currency.ID] = [.valorantPoints, .radianitePoints, .kingdomCredits]
	private let offerColumns = [
		GridItem(.flexible(), spacing: 12),
		GridItem(.flexible(), spacing: 12),
	]
	
	var body: some View {
		VStack(spacing: 18) {
			ForEach(storefront.featuredBundle.bundles) { bundle in
				NavigationLink {
					BundleDetailsView(bundle: bundle, wallet: wallet)
				} label: {
					bundleCell(for: bundle)
				}
				.buttonStyle(.reconCardPress)
				.task(id: bundle.assetID) {
					if assets?.bundles[bundle.assetID] == nil {
						await assetManager?.fetchMissingBundleIfNeeded(id: bundle.assetID)
					}
				}
			}
			
			if let offers = storefront.accessoryStore.offers {
				NavigationLink {
					AccessoryStoreView(
						accessoryStore: storefront.accessoryStore,
						wallet: wallet
					) {
						HStack {
							remainingTimeLabel(storefront.accessoryStore.remainingDuration)
								.foregroundColor(.primary)
							Spacer()
						}
					}
				} label: {
					accessoryStoreCell(offers: offers)
				}
				.buttonStyle(.reconCardPress)
			}
			
			if let nightMarket = storefront.nightMarket {
				VStack(spacing: 12) {
					Button {
						withAnimation(.easeInOut(duration: Double(0.22))) {
							isNightMarketExpanded.toggle()
						}
					} label: {
						HStack(spacing: 10) {
							Image(systemName: "moon.stars.fill")
								.font(.subheadline.weight(.semibold))
								.foregroundStyle(.tint)
							
							Text("Night Market", comment: "Store")
								.font(.headline)
								.foregroundStyle(.primary)
							
							Spacer()
							
							remainingTimeLabel(nightMarket.remainingDuration)
							
							Image(systemName: isNightMarketExpanded ? "chevron.up" : "chevron.down")
								.font(.caption.weight(.semibold))
								.foregroundStyle(.secondary)
						}
						.padding(14)
						.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: .accentColor)
					}
					.buttonStyle(.reconCardPress)
					
					if isNightMarketExpanded {
						LazyVGrid(columns: offerColumns, spacing: 12) {
							nightMarketView(for: nightMarket)
						}
					}
				}
			}
			
			VStack(alignment: .leading, spacing: 10) {
				ReconSectionHeader("Daily Offers", systemImage: "sparkles", tint: .accentColor) {
					remainingTimeLabel(storefront.dailySkinStore.remainingDuration)
				}
				
				if !cachedWishlistMatches.isEmpty {
					HStack(spacing: 10) {
						Image(systemName: "heart.fill")
							.foregroundStyle(.tint)
						VStack(alignment: .leading, spacing: 2) {
							Text("Wishlist Match in Today's Shop!")
								.font(.subheadline.weight(.semibold))
							Text(cachedWishlistMatches.map(\.skin.displayName).joined(separator: ", "))
								.font(.caption)
								.foregroundStyle(.secondary)
						}
						Spacer()
					}
					.padding(12)
					.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme, accentTint: .accentColor)
				}
				
				LazyVGrid(columns: offerColumns, spacing: 12) {
					ForEach(storefront.dailySkinStore.offers) { offer in
						let reward = offer.rewards.first
						let resolved = reward.flatMap { assets?.resolveSkin(.init(rawID: $0.itemID)) }
						let appearanceText = resolved.flatMap { cachedAppearanceLabels[$0.skin.id] }
						OfferCell(
							offer: offer,
							isWishlisted: cachedWishlistedOfferIDs.contains(offer.id),
							appearanceLabel: appearanceText,
							walletVP: wallet[.valorantPoints]
						)
					}
				}
			}
			
			if showWalletFooter {
				VStack(spacing: 8) {
					StoreWishlistFooterRow()
					
					StoreShopHistoryLink(userID: userID)
				}
				.padding(.top, 2)
			}
		}
		.onReceive(
			wishlistManager?.$entries.dropFirst().eraseToAnyPublisher()
				?? Empty(completeImmediately: false).eraseToAnyPublisher()
		) { _ in
			storeMetadataGeneration &+= 1
		}
		.onReceive(
			shopHistoryStore?.$revision.dropFirst().eraseToAnyPublisher()
				?? Empty(completeImmediately: false).eraseToAnyPublisher()
		) { _ in
			storeMetadataGeneration &+= 1
		}
		.task(id: metadataTaskKey) {
			recomputeStoreMetadata()
		}
		.onAppear {
			if autoExpandNightMarket {
				isNightMarketExpanded = true
				autoExpandNightMarket = false
			}
		}
		.onChange(of: autoExpandNightMarket) { expand in
			if expand {
				isNightMarketExpanded = true
				autoExpandNightMarket = false
			}
		}
		
		if showWalletFooter {
			Divider()
				.padding(.vertical, 8)
			
			HStack(spacing: 20) {
				Image(systemName: "briefcase")
					.foregroundStyle(.secondary)
				
				Spacer(minLength: 0)
				
				ForEach(Self.currencies, id: \.self) { currency in
					CurrencyLabel(amount: wallet[currency], currencyID: currency)
				}
			}
			.minimumScaleFactor(0.5)
			.lineLimit(1)
			.padding()
		}
	}
	
	@ViewBuilder
	func bundleCell(for bundle: StoreBundle) -> some View {
		let shape = RoundedRectangle(cornerRadius: AppRadius.hero, style: .continuous)
		if let info = assets?.bundles[bundle.assetID] {
			let totalCost = bundle.items.lazy.map(\.discountedPrice).reduce(0, +)
			Color.clear
				.aspectRatio(16.0 / 9.0, contentMode: .fit)
				.overlay {
					info.displayIcon.view(aspectRatio: 16.0 / 9.0, bucket: .medium)
						.scaledToFill()
				}
				.clipped()
				.overlay {
					LinearGradient(
						stops: [
							.init(color: .clear, location: 0.2),
							.init(color: .black.opacity(Double(0.42)), location: 0.55),
							.init(color: .black.opacity(Double(0.88)), location: 1.0),
						],
						startPoint: .top,
						endPoint: .bottom
					)
				}
				.overlay(alignment: .topTrailing) {
					HStack(spacing: 4) {
						CountdownText(target: updateTime + bundle.remainingDuration)
						Image(systemName: "clock")
					}
					.font(.caption.weight(.semibold).monospacedDigit())
					.foregroundStyle(.white)
					.padding(.horizontal, 10)
					.padding(.vertical, 5)
					.background(Color.black.opacity(Double(0.55)), in: Capsule())
					.overlay {
						Capsule()
							.strokeBorder(Color.white.opacity(Double(0.22)), lineWidth: 0.5)
					}
					.padding(12)
				}
				.overlay(alignment: .bottomLeading) {
					HStack(alignment: .bottom, spacing: 12) {
						VStack(alignment: .leading, spacing: 3) {
							Text("FEATURED BUNDLE")
								.font(.system(size: 10, weight: .bold))
								.tracking(1.3)
								.foregroundStyle(.white.opacity(Double(0.72)))
							
							Text(info.displayName)
								.font(.title2.bold())
								.foregroundStyle(.white)
								.lineLimit(2)
							
							if let extra = info.extraDescription, !extra.isEmpty {
								Text(extra)
									.font(.caption)
									.foregroundStyle(.white.opacity(Double(0.78)))
									.lineLimit(1)
							}
						}
						
						Spacer(minLength: 8)
						
						HStack(spacing: 6) {
							assets?.currencies[bundle.currencyID]?.displayIcon.view(renderingMode: .template, bucket: .icon)
								.frame(width: 15, height: 15)
							Text(totalCost.formatted())
								.font(.subheadline.weight(.bold).monospacedDigit())
							Image(systemName: "chevron.right")
								.font(.caption2.weight(.bold))
								.foregroundStyle(.white.opacity(Double(0.78)))
						}
						.foregroundStyle(.white)
						.padding(.horizontal, 12)
						.padding(.vertical, 7)
						.background(.tint, in: Capsule())
					}
					.padding(16)
				}
				.clipShape(shape)
				.cardStroke(AppRadius.hero, colorScheme: colorScheme)
				.background {
					shape
						.fill(Color.secondaryGroupedBackground)
						.shadow(
							color: colorScheme == .light ? .black.opacity(Double(0.10)) : .clear,
							radius: 14, x: 0, y: 6
						)
				}
		} else {
			let totalCost = bundle.items.lazy.map(\.discountedPrice).reduce(0, +)
			HStack(alignment: .center, spacing: 12) {
				VStack(alignment: .leading, spacing: 4) {
					HStack(spacing: 8) {
						Text("FEATURED BUNDLE")
							.font(.system(size: 10, weight: .bold))
							.tracking(1.3)
							.foregroundStyle(.secondary)
						remainingTimeLabel(bundle.remainingDuration)
					}
					
					Text("Unknown Bundle", comment: "placeholder")
						.font(.headline)
						.foregroundStyle(.primary)
					
					Text("\(bundle.items.count) items")
						.font(.caption)
						.foregroundStyle(.secondary)
				}
				
				Spacer(minLength: 8)
				
				HStack(spacing: 6) {
					assets?.currencies[bundle.currencyID]?.displayIcon.view(renderingMode: .template, bucket: .icon)
						.frame(width: 15, height: 15)
					Text(totalCost.formatted())
						.font(.subheadline.weight(.bold).monospacedDigit())
					Image(systemName: "chevron.right")
						.font(.caption2.weight(.bold))
						.foregroundStyle(.white.opacity(Double(0.78)))
				}
				.foregroundStyle(.white)
				.padding(.horizontal, 12)
				.padding(.vertical, 7)
				.background(.tint, in: Capsule())
			}
			.padding(16)
			.frame(maxWidth: .infinity, alignment: .leading)
			.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme)
		}
	}
	
	func nightMarketView(for market: Storefront.NightMarket) -> some View {
		ForEach(market.offers) { offer in
			OfferCell(
				offer: offer.offer,
				isWishlisted: cachedWishlistedOfferIDs.contains(offer.offer.id),
				nightMarketDiscountPercent: offer.discountPercent,
				nightMarketDiscountedCost: offer.discountedCosts,
				walletVP: wallet[.valorantPoints]
			)
		}
	}
	
	private var metadataTaskKey: Int {
		var hasher = Hasher()
		hasher.combine(updateTime)
		hasher.combine(userID)
		hasher.combine(assets?.version)
		hasher.combine(storeMetadataGeneration)
		return hasher.finalize()
	}
	
	private func recomputeStoreMetadata() {
		if let wishlistManager {
			cachedWishlistMatches = wishlistManager.matchingDailyOffers(in: storefront, assets: assets)
			var wishlisted: Set<StoreOffer.ID> = []
			for offer in storefront.dailySkinStore.offers {
				if wishlistManager.isOfferWishlisted(offer, assets: assets) {
					wishlisted.insert(offer.id)
				}
			}
			if let nmOffers = storefront.nightMarket?.offers {
				for nmOffer in nmOffers {
					if wishlistManager.isOfferWishlisted(nmOffer.offer, assets: assets) {
						wishlisted.insert(nmOffer.offer.id)
					}
				}
			}
			cachedWishlistedOfferIDs = wishlisted
		} else {
			cachedWishlistMatches = []
			cachedWishlistedOfferIDs = []
		}
		
		var labels: [Weapon.Skin.ID: String] = [:]
		if let shopHistoryStore {
			let calendar = Calendar.current
			let now = Date.now
			for offer in storefront.dailySkinStore.offers {
				guard let reward = offer.rewards.first,
				      let resolved = assets?.resolveSkin(.init(rawID: reward.itemID)) else { continue }
				let skinID = resolved.skin.id
				let stats = shopHistoryStore.appearanceStats(for: WishlistEntry(skinID: skinID), accountID: userID, assets: assets)
				if stats.count <= 1, stats.lastSeenDate == nil {
					labels[skinID] = String(localized: "First time")
				} else if let lastSeen = stats.lastSeenDate {
					let days = max(0, calendar.dateComponents([.day], from: lastSeen, to: now).day ?? 0)
					labels[skinID] = days == 0 ? String(localized: "Seen \(stats.count)×") : String(localized: "Seen \(stats.count)× · \(days)d ago")
				} else {
					labels[skinID] = String(localized: "Seen \(stats.count)×")
				}
			}
		}
		cachedAppearanceLabels = labels
	}
	
	func remainingTimeLabel(_ seconds: TimeInterval) -> some View {
		HStack(spacing: 4) {
			CountdownText(target: updateTime + seconds)
			Image(systemName: "clock")
		}
		.font(.caption.weight(.medium).monospacedDigit())
		.foregroundStyle(.secondary)
	}
	
	func accessoryStoreCell(offers: [Storefront.AccessoryStore.Offer]) -> some View {
		VStack(spacing: 12) {
			HStack(spacing: 10) {
				ForEach(offers, id: \.offer.id) { offer in
					icon(for: offer.offer.rewards.first!)
						.frame(width: 48, height: 48)
						.padding(6)
						.frame(maxWidth: .infinity)
						.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
				}
			}
			
			HStack(spacing: 8) {
				Text("Accessories", comment: "Store: accessory section")
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.primary)
				
				Spacer()
				
				remainingTimeLabel(storefront.accessoryStore.remainingDuration)
				
				Image(systemName: "chevron.right")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.tertiary)
			}
		}
		.padding(14)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
	}
	
	@ViewBuilder
	func icon(for reward: StoreOffer.Reward) -> some View {
		switch reward.itemTypeID {
		case .buddies:
			(assets?.resolveBuddy(.init(rawID: reward.itemID))?.displayIcon).view(bucket: .icon)
		case .sprays:
			(assets?.sprays[.init(rawID: reward.itemID)]?.bestIcon).view(bucket: .icon)
		case .totems:
			(assets?.flex[.init(rawID: reward.itemID)]?.displayIcon).view(bucket: .icon)
		case .cards:
			(assets?.playerCards[.init(rawID: reward.itemID)]?.smallArt).view(bucket: .icon)
				.clipShape(RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
		case .titles:
			Image.bundledAsset("Player Title", renderingMode: .template)
				.resizable()
				.foregroundStyle(.secondary)
		default:
			EmptyView()
		}
	}
}

private struct StoreShopHistoryLink: View {
	var userID: User.ID?
	@EnvironmentObject private var shopHistoryStore: ShopHistoryStore
	@EnvironmentObject private var accountManager: AccountManager
	
	var body: some View {
		let resolvedID = userID ?? accountManager.activeAccount?.id
		let count = shopHistoryStore.dayCount(for: resolvedID)
		NavigationLink {
			ShopHistoryView()
		} label: {
			StoreFeatureRow(
				icon: "clock.arrow.circlepath",
				title: "Shop History",
				trailingText: count > 0 ? "\(count)" : nil
			)
		}
		.buttonStyle(.plain)
	}
}

private struct StoreFeatureRow: View {
	var icon: String
	var title: LocalizedStringKey
	var trailingText: String?
	
	var body: some View {
		HStack(spacing: 12) {
			Image(systemName: icon)
				.foregroundStyle(.tint)
				.frame(width: 22)
			Text(title)
				.font(.body.weight(.medium))
			Spacer()
			if let trailingText {
				Text(trailingText)
					.font(.subheadline)
					.foregroundStyle(.secondary)
			}
			Image(systemName: "chevron.right")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.secondary)
		}
		.padding(12)
		.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 12))
	}
}

struct OfferCell: View {
	var offer: StoreOffer
	var isWishlisted: Bool = false
	var nightMarketDiscountPercent: Int? = nil
	var nightMarketDiscountedCost: [Currency.ID: Int]? = nil
	var appearanceLabel: String? = nil
	var walletVP: Int? = nil
	var imageBucket: ImageBucket = .banner
	var usesFlatSurface: Bool = false
	
	@Environment(\.assets) private var assets
	@Environment(\.assetManager) private var assetManager
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		let reward = offer.rewards.first!
		let resolved = assets?.resolveSkin(.init(rawID: reward.itemID))
		let tier = resolved?.skin.contentTierID.flatMap { assets?.contentTiers[$0] }
		let tierColor = tier?.color?.opaque()
		let offerVP = (nightMarketDiscountedCost?[.valorantPoints]) ?? offer.cost[.valorantPoints]
		
		NavigationLink {
			if let resolved {
				SkinDetailsView(skin: resolved.skin, offerPriceVP: offerVP, walletVP: walletVP)
			}
		} label: {
			VStack(alignment: .leading, spacing: 10) {
				HStack(alignment: .center) {
					if let tier {
						tier.displayIcon.view(bucket: .icon)
							.frame(width: 18, height: 18)
					} else {
						Color.clear.frame(width: 18, height: 18)
					}
					
					Spacer()
					
					if isWishlisted {
						Image(systemName: "heart.fill")
							.font(.caption.bold())
							.foregroundStyle(.tint)
					}
					if resolved != nil {
						Image(systemName: "chevron.forward")
							.font(.caption2.weight(.semibold))
							.foregroundStyle(.secondary)
					}
				}
				
				let chroma = resolved?.skin.chromas.first
				(chroma?.fullRender ?? chroma?.displayIcon ?? resolved?.displayIcon)?
					.view(bucket: imageBucket)
					.frame(height: 68)
					.frame(maxWidth: .infinity)
					.padding(.horizontal, 4)
				
				Spacer(minLength: 0)
				
				VStack(alignment: .leading, spacing: 6) {
					(resolved?.skin).label()
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.primary)
						.multilineTextAlignment(.leading)
						.lineLimit(2)
						.fixedSize(horizontal: false, vertical: true)
					
					if let discountPercent = nightMarketDiscountPercent,
					   let discountedCost = nightMarketDiscountedCost {
						HStack(spacing: 6) {
							Text("-\(discountPercent)%", comment: "Store: night market discount")
								.font(.caption2.bold().monospacedDigit())
								.foregroundStyle(.white)
								.padding(.horizontal, 6)
								.padding(.vertical, 2)
								.background(.tint, in: Capsule())
							
							Spacer(minLength: 2)
							
							CurrencyLabel.multiple(for: discountedCost)
								.font(.caption.weight(.bold))
								.foregroundColor(tierColor, adjustedFor: colorScheme)
						}
					} else {
						HStack(alignment: .center, spacing: 6) {
							if let appearanceLabel {
								Text(appearanceLabel)
									.font(.caption2)
									.foregroundStyle(.tertiary)
									.lineLimit(1)
									.minimumScaleFactor(0.85)
							}
							Spacer(minLength: 0)
							CurrencyLabel.multiple(for: offer.cost)
								.font(.subheadline.weight(.semibold))
								.foregroundColor(tierColor, adjustedFor: colorScheme)
						}
					}
				}
			}
			.padding(12)
			.frame(maxWidth: .infinity, minHeight: 172, alignment: .topLeading)
			.modifier(OfferCellSurfaceModifier(
				radius: AppRadius.card,
				colorScheme: colorScheme,
				tierColor: tierColor,
				isFlat: usesFlatSurface
			))
		}
		.buttonStyle(.reconCardPress)
		.disabled(resolved == nil)
	}
}

private struct OfferCellSurfaceModifier: ViewModifier {
	let radius: CGFloat
	let colorScheme: ColorScheme
	let tierColor: Color?
	let isFlat: Bool
	
	func body(content: Content) -> some View {
		let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
		if isFlat {
			content
				.background(Color.tertiaryGroupedBackground.opacity(colorScheme == .dark ? Double(0.75) : Double(0.85)), in: shape)
				.overlay {
					shape.strokeBorder(
						(tierColor ?? Color.cardBorder(for: colorScheme)).opacity(tierColor != nil ? (colorScheme == .dark ? Double(0.32) : Double(0.24)) : Double(1)),
						lineWidth: 0.75
					)
				}
		} else {
			content
				.reconSurface(radius: radius, colorScheme: colorScheme, accentTint: tierColor)
				.overlay {
					if let tierColor {
						shape
							.strokeBorder(tierColor.opacity(colorScheme == .dark ? Double(0.35) : Double(0.28)), lineWidth: 0.75)
					}
				}
		}
	}
}

struct AccessoryStoreView<Footer: View>: View {
	var accessoryStore: Storefront.AccessoryStore
	var wallet: StoreWallet? = nil
	@ViewBuilder var footer: Footer
	@State var fullscreenImages: AssetImageCollection?
	
	@Environment(\.assets) private var assets
	@Environment(\.assetManager) private var assetManager
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 14) {
				ReconSectionHeader("Accessories", systemImage: "bag.fill") {
					if let count = accessoryStore.offers?.count, count > 0 {
						Text("\(count)")
							.font(.caption.weight(.bold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
				}
				
				if let wallet {
					HStack(spacing: 8) {
						Image(systemName: "wallet.pass")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.secondary)
						Text("Kingdom Credits Balance")
							.font(.caption.weight(.medium))
							.foregroundStyle(.secondary)
						Spacer()
						CurrencyLabel(amount: wallet[.kingdomCredits], currencyID: .kingdomCredits)
							.font(.subheadline.weight(.bold))
							.foregroundStyle(.primary)
					}
					.padding(.horizontal, 12)
					.padding(.vertical, 9)
					.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme)
				}
				
				LazyVStack(spacing: 10) {
					ForEach(accessoryStore.offers ?? [], id: \.offer.id, content: row(for:))
				}
				
				footer
					.font(.footnote)
					.foregroundStyle(.secondary)
					.padding(.horizontal, 6)
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle(Text("Accessory Store", comment: "Store: Accessory List: title"))
		.navigationBarTitleDisplayMode(.inline)
		.lightbox(for: $fullscreenImages)
	}
	
	@ViewBuilder
	func row(for accessoryOffer: Storefront.AccessoryStore.Offer) -> some View {
		let offer = accessoryOffer.offer
		StoreItemView(item: offer.rewards.first!, fullscreenImages: $fullscreenImages) {
			let (currency, amount) = offer.cost.first!
			VStack(alignment: .trailing, spacing: 3) {
				CurrencyLabel(amount: amount, currencyID: currency)
					.font(.subheadline.weight(.bold))
					.foregroundStyle(.primary)
				if let balance = wallet?[currency] {
					let missing = max(0, amount - balance)
					let unit = accessoryCurrencyUnit(for: currency)
					if missing == 0 {
						HStack(spacing: 3) {
							Image(systemName: "checkmark.circle.fill")
							Text("Covered")
						}
						.font(.caption2.weight(.semibold))
						.foregroundStyle(Color.valorantPositive)
					} else {
						Text("\(missing.formatted()) \(unit) needed")
							.font(.caption2.weight(.semibold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
				}
			}
			.fixedSize(horizontal: true, vertical: false)
		}
	}
	
	private func accessoryCurrencyUnit(for currencyID: Currency.ID) -> String {
		switch currencyID {
		case .kingdomCredits: return "KC"
		case .valorantPoints: return "VP"
		case .radianitePoints: return "RP"
		default: return ""
		}
	}
}

extension WeaponSkin? {
	func label() -> some View {
		UnwrappingView(
			value: self?.displayName,
			placeholder: Text("Unknown Skin", comment: "placeholder")
		)
	}
}

struct CurrencyLabel: View {
	var amount: Int
	var currencyID: Currency.ID
	
	@Environment(\.assets) private var assets
	@Environment(\.assetManager) private var assetManager
	@ScaledMetric(relativeTo: .body) private var iconSize = 20.0
	
	var body: some View {
		HStack(spacing: 4) {
			Text(amount.formatted())
				.monospacedDigit()
			let currency = assets?.currencies[currencyID]
			currency?.displayIcon.view(renderingMode: .template, bucket: .icon)
				.frame(width: iconSize, height: iconSize)
		}
	}
	
	static func multiple(for costs: [Currency.ID: Int]) -> some View {
		ForEach(costs.sorted(on: \.key.description), id: \.key) { currencyID, amount in
			CurrencyLabel(amount: amount, currencyID: currencyID)
				.layoutPriority(1)
		}
	}
}

#if DEBUG
struct StoreDetailsView_Previews: PreviewProvider {
	static var previews: some View {
		ScrollView {
			RefreshableBox(title: "Store", isExpanded: .constant(true)) {
				StoreDetailsView(
					updateTime: .now,
					storefront: PreviewData.storefront,
					wallet: PreviewData.storeWallet
				)
			} refresh: { _ in }
				.forPreviews()
		}
		.environmentObject(WishlistManager())
		.environmentObject(FavoritesManager())
		.environmentObject(ShopHistoryStore())
		.environmentObject(AccountManager.mocked)
		.environmentObject(StoreNotificationManager.shared)
		.withToolbar()
	}
}
#endif
