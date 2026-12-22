import SwiftUI
import ValorantAPI
import ReconBoltWidgetCore

struct WalletEntryProvider: FetchingIntentTimelineProvider {
	typealias Value = WalletWidgetInfo
	typealias Intent = ViewWalletIntent
	
	func fetchValue(in context: inout FetchingContext) async throws -> Value {
		context.link.destination = .store
		let wallet = try await context.client.getStoreWallet()
		let snapshot = WidgetSnapshotStore.buildWalletSnapshot(
			wallet: wallet,
			accountID: context.client.userID,
			fetchDate: .now
		)
		WidgetSnapshotStore.saveWallet(snapshot)
		return await resolveInfo(from: snapshot, assets: context.assets)
	}
	
	func fallbackValue(in context: inout FetchingContext, error: Error) async -> WalletWidgetInfo? {
		guard let cached = await WidgetSnapshotStore.loadWallet(for: context.client.userID) else {
			return nil
		}
		return await resolveInfo(from: cached, assets: context.assets)
	}
	
	private func resolveInfo(
		from snapshot: WidgetSnapshotStore.WalletSnapshot,
		assets: AssetCollection
	) async -> WalletWidgetInfo {
		async let vpIcon = WidgetImagePreloader.loadImage(
			for: assets.currencies[.valorantPoints]?.displayIcon,
			bucket: .icon
		)
		async let rpIcon = WidgetImagePreloader.loadImage(
			for: assets.currencies[.radianitePoints]?.displayIcon,
			bucket: .icon
		)
		async let kcIcon = WidgetImagePreloader.loadImage(
			for: assets.currencies[.kingdomCredits]?.displayIcon,
			bucket: .icon
		)
		
		return await WalletWidgetInfo(
			snapshot: snapshot,
			vpIcon: vpIcon,
			rpIcon: rpIcon,
			kcIcon: kcIcon
		)
	}
}

extension ViewWalletIntent: SelfFetchingIntent {}

struct WalletWidgetInfo: FetchedTimelineValue {
	var snapshot: WidgetSnapshotStore.WalletSnapshot
	var vpIcon: Image?
	var rpIcon: Image?
	var kcIcon: Image?
	
	var nextRefresh: Date {
		.init(timeIntervalSinceNow: 60 * 60)
	}
}
