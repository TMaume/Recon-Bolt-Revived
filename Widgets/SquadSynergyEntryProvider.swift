import SwiftUI
import ValorantAPI
import ReconBoltWidgetCore

struct SquadSynergyEntryProvider: FetchingIntentTimelineProvider {
	typealias Value = SquadSynergyWidgetInfo
	typealias Intent = ViewSquadSynergyIntent
	
	func fetchValue(in context: inout FetchingContext) async throws -> Value {
		let target = try context.configuration.accountID()
		let userID = target ?? context.client.userID
		context.link.account = userID
		context.link.destination = .groupStats(userID)
		
		let snapshot = await WidgetSnapshotStore.buildSquadSynergy(for: userID)
		return SquadSynergyWidgetInfo(snapshot: snapshot)
	}
	
	func fallbackValue(in context: inout FetchingContext, error: Error) async -> SquadSynergyWidgetInfo? {
		let target = try? context.configuration.accountID()
		let userID = target ?? context.client.userID
		guard let cached = await WidgetSnapshotStore.loadSquadSynergy(for: userID) else {
			return nil
		}
		return SquadSynergyWidgetInfo(snapshot: cached)
	}
}

extension ViewSquadSynergyIntent: SelfFetchingIntent {}

struct SquadSynergyWidgetInfo: FetchedTimelineValue {
	var snapshot: WidgetSnapshotStore.SquadSynergySnapshot?
	
	var nextRefresh: Date {
		.init(timeIntervalSinceNow: 60 * 60)
	}
}
