import SwiftUI
import ValorantAPI
import ReconBoltWidgetCore

struct BattlePassEntryProvider: FetchingIntentTimelineProvider {
	typealias Value = BattlePassWidgetInfo
	typealias Intent = ViewBattlePassIntent
	
	func fetchValue(in context: inout FetchingContext) async throws -> Value {
		context.link.destination = .battlePass
		let includeEpilogue = context.configuration.includeEpilogue != 0
		
		let progress = try await context.client.getContractsProgress()
		let resolved = ResolvedContracts(
			progress: progress,
			assets: context.assets,
			seasons: context.seasons
		)
		guard let snapshot = WidgetSnapshotStore.buildBattlePassSnapshot(
			contracts: resolved,
			accountID: context.client.userID,
			assets: context.assets,
			seasons: context.seasons,
			includeEpilogue: includeEpilogue,
			fetchDate: .now
		) else {
			return BattlePassWidgetInfo(snapshot: nil, nextRewardIcon: nil)
		}
		WidgetSnapshotStore.saveBattlePass(snapshot)
		let icon = await WidgetImagePreloader.loadImage(
			for: snapshot.nextRewardIconURL.map(AssetImage.init(url:)),
			bucket: .icon
		)
		return BattlePassWidgetInfo(snapshot: snapshot, nextRewardIcon: icon)
	}
	
	func fallbackValue(in context: inout FetchingContext, error: Error) async -> BattlePassWidgetInfo? {
		let includeEpilogue = context.configuration.includeEpilogue != 0
		guard let cached = await WidgetSnapshotStore.loadBattlePass(
			for: context.client.userID,
			includeEpilogue: includeEpilogue
		) else {
			return nil
		}
		let icon = await WidgetImagePreloader.loadImage(
			for: cached.nextRewardIconURL.map(AssetImage.init(url:)),
			bucket: .icon
		)
		return BattlePassWidgetInfo(snapshot: cached, nextRewardIcon: icon)
	}
}

extension ViewBattlePassIntent: SelfFetchingIntent {}

struct BattlePassWidgetInfo: FetchedTimelineValue {
	var snapshot: WidgetSnapshotStore.BattlePassSnapshot?
	var nextRewardIcon: Image?
	
	var nextRefresh: Date {
		.init(timeIntervalSinceNow: 60 * 60)
	}
}
