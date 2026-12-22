import ReconBoltWidgetCore
import Combine
import Foundation
import ValorantAPI

struct RadarWishlistHit: Identifiable {
	var id: String
	var accountID: User.ID
	var accountName: String
	var skinName: String
	var skin: WeaponSkin
	var offer: StoreOffer
	var price: [Currency.ID: Int]
	var isNightMarket: Bool
	var discountPercent: Int?
}

struct AccountStoreRadarEntry: Identifiable {
	enum LoadState {
		case idle
		case loading
		case loaded(storefront: Storefront, wallet: StoreWallet?, fetchedAt: Date)
		case failed(String)
		
		var fetchedAt: Date? {
			if case .loaded(_, _, let date) = self { return date }
			return nil
		}
	}
	
	var id: User.ID { accountID }
	var accountID: User.ID
	var displayName: String
	var shortName: String
	var isActive: Bool
	var state: LoadState
}

@MainActor
final class MultiAccountStoreRadarModel: ObservableObject {
	static let shared = MultiAccountStoreRadarModel()
	
	@Published private(set) var entries: [AccountStoreRadarEntry] = []
	@Published private(set) var wishlistHits: [RadarWishlistHit] = []
	@Published private(set) var isRefreshingAll = false
	
	private var sessionCancellables: [AnyCancellable] = []
	private let cacheTTL: TimeInterval = Double(60)
	
	private init() {}
	
	func updateActiveAccount(_ activeID: User.ID?) {
		entries = entries.map { entry in
			var updated = entry
			updated.isActive = (entry.accountID == activeID)
			return updated
		}
	}
	
	func loadAllStores(
		accountManager: AccountManager,
		shopHistoryStore: ShopHistoryStore?,
		wishlistManager: WishlistManager?,
		assets: AssetCollection?,
		force: Bool = false
	) async {
		guard !isRefreshingAll else { return }
		let accountIDs = accountManager.allKnownAccountIDs
		let activeID = accountManager.activeAccount?.id
		
		guard !accountIDs.isEmpty else {
			entries = []
			wishlistHits = []
			return
		}
		
		let existingByID = Dictionary(entries.map { ($0.accountID, $0) }, uniquingKeysWith: { first, _ in first })
		var seededEntries: [AccountStoreRadarEntry] = []
		seededEntries.reserveCapacity(accountIDs.count)
		var accountsToFetch: [User.ID] = []
		
		for accountID in accountIDs {
			let user = await LocalDataProvider.shared.userManager.cachedObject(for: accountID)
			let shortName = (user?.gameName.isEmpty == false) ? user!.gameName : String(accountID.description.prefix(8))
			let displayName: String = {
				guard let user, !user.gameName.isEmpty else { return shortName }
				return user.tagLine.isEmpty ? user.gameName : "\(user.gameName)#\(user.tagLine)"
			}()
			
			let priorState = existingByID[accountID]?.state
			let isFresh: Bool = {
				guard !force, let fetchedAt = priorState?.fetchedAt else { return false }
				return Date.now.timeIntervalSince(fetchedAt) < cacheTTL
			}()
			
			let state: AccountStoreRadarEntry.LoadState = isFresh ? (priorState ?? .loading) : .loading
			if !isFresh {
				accountsToFetch.append(accountID)
			}
			seededEntries.append(AccountStoreRadarEntry(
				accountID: accountID,
				displayName: displayName,
				shortName: shortName,
				isActive: accountID == activeID,
				state: state
			))
		}
		
		entries = seededEntries
		recomputeWishlistHits(wishlistManager: wishlistManager, assets: assets)
		guard !accountsToFetch.isEmpty else { return }
		
		isRefreshingAll = true
		sessionCancellables.removeAll()
		defer { isRefreshingAll = false }
		
		for start in stride(from: 0, to: accountsToFetch.count, by: 2) {
			guard !Task.isCancelled else { return }
			let batch = Array(accountsToFetch[start..<min(start + 2, accountsToFetch.count)])
			var batchResults: [User.ID: AccountStoreRadarEntry.LoadState] = [:]
			
			for accountID in batch {
				guard !Task.isCancelled else { return }
				let resolvedState = await fetchSingleAccountStore(
					accountID: accountID,
					accountManager: accountManager,
					shopHistoryStore: shopHistoryStore,
					wishlistManager: wishlistManager,
					assets: assets
				)
				batchResults[accountID] = resolvedState
			}
			
			var updated = entries
			for idx in updated.indices {
				if let nextState = batchResults[updated[idx].accountID] {
					updated[idx].state = nextState
				}
			}
			entries = updated
			recomputeWishlistHits(wishlistManager: wishlistManager, assets: assets)
		}
	}
	
	func recomputeWishlistHits(wishlistManager: WishlistManager?, assets: AssetCollection?) {
		guard let wishlistManager, let assets else {
			wishlistHits = []
			return
		}
		var hits: [RadarWishlistHit] = []
		for entry in entries {
			guard case .loaded(let storefront, _, _) = entry.state else { continue }
			for offer in storefront.dailySkinStore.offers {
				guard let level = offer.rewards.first?.skinLevel,
					  let resolved = assets.resolveSkin(level),
					  wishlistManager.contains(resolved.skin.id) else {
					continue
				}
				hits.append(RadarWishlistHit(
					id: "daily_\(entry.accountID.description)_\(offer.id)",
					accountID: entry.accountID,
					accountName: entry.shortName,
					skinName: resolved.skin.displayName,
					skin: resolved.skin,
					offer: offer,
					price: offer.cost,
					isNightMarket: false,
					discountPercent: nil
				))
			}
			if let nightMarket = storefront.nightMarket {
				for nmOffer in nightMarket.offers {
					guard let level = nmOffer.offer.rewards.first?.skinLevel,
						  let resolved = assets.resolveSkin(level),
						  wishlistManager.contains(resolved.skin.id) else {
						continue
					}
					hits.append(RadarWishlistHit(
						id: "nm_\(entry.accountID.description)_\(nmOffer.id.description)",
						accountID: entry.accountID,
						accountName: entry.shortName,
						skinName: resolved.skin.displayName,
						skin: resolved.skin,
						offer: nmOffer.offer,
						price: nmOffer.discountedCosts,
						isNightMarket: true,
						discountPercent: nmOffer.discountPercent
					))
				}
			}
		}
		wishlistHits = hits
	}
	
	private func fetchSingleAccountStore(
		accountID: User.ID,
		accountManager: AccountManager,
		shopHistoryStore: ShopHistoryStore?,
		wishlistManager: WishlistManager?,
		assets: AssetCollection?
	) async -> AccountStoreRadarEntry.LoadState {
		guard let client = accountManager.makeSessionUpdatingClient(for: accountID, cancellables: &sessionCancellables) else {
			return .failed(String(localized: "Missing session — switch to this account to sign in."))
		}
		
		do {
			async let fetchedStore = client.getStorefront()
			async let fetchedWallet: StoreWallet? = try? await client.getStoreWallet()
			let storefront = try await fetchedStore
			let wallet = await fetchedWallet
			let now = Date.now
			
			shopHistoryStore?.record(storefront: storefront, for: accountID)
			let wishlistEntries = wishlistManager?.entries ?? []
			Task(priority: .utility) {
				await StoreNotificationManager.shared.processObservedStorefront(
					storefront,
					for: accountID,
					fetchDate: now,
					assets: assets,
					wishlistEntries: wishlistEntries,
					isBackground: false
				)
			}
			return .loaded(storefront: storefront, wallet: wallet, fetchedAt: now)
		} catch {
			if Task.isCancelled || error is CancellationError {
				return .idle
			}
			if let apiError = error as? APIError, apiError.recommendsReauthentication {
				return .failed(String(localized: "Session expired — switch to this account to sign in."))
			}
			if error is URLError {
				return .failed(String(localized: "Offline — could not reach Riot servers."))
			}
			return .failed(error.localizedDescription)
		}
	}
}
