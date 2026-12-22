import SwiftUI
import ValorantAPI
import HandyOperators
import ReconBoltWidgetCore

struct StoreEntryProvider: FetchingIntentTimelineProvider {
	typealias Value = StorefrontInfo
	typealias Intent = ViewStoreIntent
	
	func fetchValue(in context: inout FetchingContext) async throws -> StorefrontInfo {
		context.link.destination = .store
		let accountID = context.client.userID
		let scope = accountID.rawID.description
		
		if WidgetInteractiveState.wasRecentlyInteracted(for: "store.\(scope)"),
		   let cached = await WidgetSnapshotStore.loadStore(for: accountID),
		   cached.nextRefresh > .now {
			return await resolveInfo(from: cached, assets: context.assets, isCachedFallback: false)
		}
		
		let storefront = try await context.client.getStorefront()
		let wishlistEntries = await LocalJSONStore.loadAsync([WishlistEntry].self, from: WishlistManager.storageFilename) ?? []
		let snapshot = WidgetSnapshotStore.buildStoreSnapshot(
			storefront: storefront,
			accountID: accountID,
			assets: context.assets,
			wishlistEntries: wishlistEntries,
			fetchDate: .now
		)
		WidgetSnapshotStore.saveStore(snapshot)
		return await resolveInfo(from: snapshot, assets: context.assets, isCachedFallback: false)
	}
	
	func fallbackValue(in context: inout FetchingContext, error: Error) async -> StorefrontInfo? {
		guard let snapshot = await WidgetSnapshotStore.loadStore(for: context.client.userID) else {
			return nil
		}
		// Refresh wishlist matching against current local wishlist even if storefront API failed
		let wishlistEntries = await LocalJSONStore.loadAsync([WishlistEntry].self, from: WishlistManager.storageFilename) ?? []
		let wishlistedSkinIDs = Set(wishlistEntries.filter { $0.kind == .skin }.map(\.skinID))
		var updated = snapshot
		if !wishlistEntries.isEmpty || snapshot.skins.contains(where: \.isWishlisted) {
			updated.skins = snapshot.skins.map { skin in
				var copy = skin
				if let skinID = skin.skinID {
					copy.isWishlisted = wishlistedSkinIDs.contains(skinID)
				}
				return copy
			}
		}
		return await resolveInfo(from: updated, assets: context.assets, isCachedFallback: true)
	}
	
	private func resolveInfo(
		from snapshot: WidgetSnapshotStore.StoreSnapshot,
		assets: AssetCollection,
		isCachedFallback: Bool
	) async -> StorefrontInfo {
		let skins = await snapshot.skins.concurrentMap { offer in
			let tier = offer.tierID.flatMap { assets.contentTiers[$0] }
			let iconAsset = offer.iconURL.map(AssetImage.init(url:))
			let tierAsset = offer.tierIconURL.map(AssetImage.init(url:)) ?? tier?.displayIcon
			async let icon = WidgetImagePreloader.loadImage(for: iconAsset, bucket: .widgetCard)
			async let tierIcon = WidgetImagePreloader.loadImage(for: tierAsset, bucket: .icon)
			return await StorefrontInfo.Skin(
				skinID: offer.skinID,
				name: offer.name,
				priceVP: offer.priceVP,
				icon: icon,
				tierColor: tier?.color,
				tierIcon: tierIcon,
				isWishlisted: offer.isWishlisted
			)
		}
		let effectiveRefresh: Date = {
			if isCachedFallback && snapshot.nextRefresh <= .now {
				return Date(timeIntervalSinceNow: 300)
			}
			return snapshot.nextRefresh
		}()
		return StorefrontInfo(
			accountID: snapshot.accountID,
			nextRefresh: effectiveRefresh,
			skins: skins,
			nightMarketWishlistCount: snapshot.nightMarketWishlistCount,
			accessoryWishlistCount: snapshot.accessoryWishlistCount,
			isStale: isCachedFallback && snapshot.nextRefresh <= .now
		)
	}
}

extension ViewStoreIntent: SelfFetchingIntent {}

struct StorefrontInfo: FetchedTimelineValue {
	var accountID: User.ID? = nil
	var nextRefresh: Date
	var skins: [Skin]
	var nightMarketWishlistCount: Int = 0
	var accessoryWishlistCount: Int = 0
	var isStale: Bool = false
	
	var dailyWishlistCount: Int {
		skins.count(where: \.isWishlisted)
	}
	
	var totalWishlistHits: Int {
		dailyWishlistCount + nightMarketWishlistCount + accessoryWishlistCount
	}
	
	struct Skin {
		var skinID: WeaponSkin.ID? = nil
		var name: String
		var priceVP: Int? = nil
		var icon: Image?
		var tierColor: Color?
		var tierIcon: Image? = nil
		var isWishlisted: Bool = false
	}
}
