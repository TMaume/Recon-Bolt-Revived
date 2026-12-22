import SwiftUI
import ValorantAPI
import ReconBoltWidgetCore

struct RankChangesEntryProvider: FetchingIntentTimelineProvider {
	typealias Value = RankChangesInfo
	typealias Intent = ViewRankChangesIntent
	
	func fetchValue(in context: inout FetchingContext) async throws -> Value {
		let target = try context.configuration.accountID()
		context.link.destination = .career(target)
		let userID = target ?? context.client.userID
		
		try await context.client.autoUpdateMatchList(for: userID)
		let list = await LocalDataProvider.shared.matchListManager.cachedObject(for: userID)
			?? MatchList(userID: userID, matches: [])
		
		return .init(matches: list)
	}
	
	func fallbackValue(in context: inout FetchingContext, error: Error) async -> RankChangesInfo? {
		let target = try? context.configuration.accountID()
		let userID = target ?? context.client.userID
		guard let list = await LocalDataProvider.shared.matchListManager.cachedObject(for: userID) else {
			return nil
		}
		return .init(matches: list)
	}
}

extension ViewRankChangesIntent: SelfFetchingIntent {}

struct RankChangesInfo: FetchedTimelineValue {
	let matches: MatchList
	
	var nextRefresh: Date {
		.init(timeIntervalSinceNow: 60 * 60)
	}
}
