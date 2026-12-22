import Foundation
import ValorantAPI
import ReconBoltWidgetCore

struct ContractsEntryProvider: FetchingIntentTimelineProvider {
	typealias Value = ContractDetailsInfo
	typealias Intent = ViewMissionsIntent
	
	func fetchValue(in context: inout FetchingContext) async throws -> Value {
		context.link.destination = .missions
		
		let progress = try await context.client.getContractsProgress()
		let resolved = ResolvedContracts(
			progress: progress,
			assets: context.assets,
			seasons: context.seasons
		)
		let snapshot = WidgetSnapshotStore.buildMissionsSnapshot(
			contracts: resolved,
			accountID: context.client.userID,
			assets: context.assets,
			fetchDate: .now
		)
		WidgetSnapshotStore.saveMissions(snapshot)
		return ContractDetailsInfo(snapshot: snapshot)
	}
	
	func fallbackValue(in context: inout FetchingContext, error: Error) async -> ContractDetailsInfo? {
		guard let cached = await WidgetSnapshotStore.loadMissions(for: context.client.userID) else {
			return nil
		}
		return ContractDetailsInfo(snapshot: cached)
	}
}

extension ViewMissionsIntent: SelfFetchingIntent {}

struct ContractDetailsInfo: FetchedTimelineValue {
	var snapshot: WidgetSnapshotStore.MissionsSnapshot
	
	var nextRefresh: Date {
		// refresh each hour on the dot to keep countdown times accurate to the hour
		let nextHour = Calendar.current.nextDate(
			after: .now,
			matching: DateComponents(minute: 0, second: 0),
			matchingPolicy: .nextTime
		) ?? Date(timeIntervalSinceNow: 60 * 60)
		return min(
			snapshot.dailyRefresh ?? .distantFuture,
			nextHour
		)
	}
}
