import SwiftUI
import ValorantAPI
import ReconBoltWidgetCore

struct SessionRecapEntryProvider: FetchingIntentTimelineProvider {
	typealias Value = SessionRecapWidgetInfo
	typealias Intent = ViewSessionRecapIntent
	
	func fetchValue(in context: inout FetchingContext) async throws -> Value {
		let target = try context.configuration.accountID()
		let userID = target ?? context.client.userID
		context.link.account = userID
		context.link.destination = .sessionRecap(userID)
		
		let snapshot = try await WidgetSnapshotStore.fetchAndBuildSessionRecap(
			client: context.client,
			userID: userID,
			assets: context.assets
		)
		let icon = await WidgetImagePreloader.loadImage(
			for: snapshot?.topAgentIconURL.map(AssetImage.init(url:)),
			bucket: .icon
		)
		return SessionRecapWidgetInfo(snapshot: snapshot, topAgentIcon: icon)
	}
	
	func fallbackValue(in context: inout FetchingContext, error: Error) async -> SessionRecapWidgetInfo? {
		let target = try? context.configuration.accountID()
		let userID = target ?? context.client.userID
		guard let cached = await WidgetSnapshotStore.loadSessionRecap(for: userID) else {
			return nil
		}
		let icon = await WidgetImagePreloader.loadImage(
			for: cached.topAgentIconURL.map(AssetImage.init(url:)),
			bucket: .icon
		)
		return SessionRecapWidgetInfo(snapshot: cached, topAgentIcon: icon)
	}
}

extension ViewSessionRecapIntent: SelfFetchingIntent {}

struct SessionRecapWidgetInfo: FetchedTimelineValue {
	var snapshot: WidgetSnapshotStore.SessionRecapSnapshot?
	var topAgentIcon: Image?
	
	var nextRefresh: Date {
		.init(timeIntervalSinceNow: 30 * 60)
	}
}
