import SwiftUI
import ValorantAPI
import ReconBoltWidgetCore

struct RankEntryProvider: FetchingIntentTimelineProvider {
	typealias Value = RankInfo
	typealias Intent = ViewRankIntent
	
	func fetchValue(in context: inout FetchingContext) async throws -> Value {
		let target = try context.configuration.accountID()
		context.link.destination = .career(target)
		let summary = try await context.client.getCareerSummary(userID: target)
		let userID = target ?? context.client.userID
		await LocalDataProvider.shared.careerSummaryManager.store(summary, asOf: .now)
		return buildInfo(summary: summary, userID: userID, seasons: context.seasons)
	}
	
	func fallbackValue(in context: inout FetchingContext, error: Error) async -> RankInfo? {
		let target = try? context.configuration.accountID()
		let userID = target ?? context.client.userID
		guard let cached = await LocalDataProvider.shared.careerSummaryManager.cachedObject(for: userID) else {
			return nil
		}
		return buildInfo(summary: cached, userID: userID, seasons: context.seasons)
	}
	
	func preloadImages(for value: RankInfo, in context: FetchingContext) async {
		var requests: [(AssetImage?, ImageBucket)] = [
			(value.tierInfo?.icon, .icon),
		]
		if let peak = value.summary.peakRank(seasons: context.seasons) {
			requests.append((context.seasons.tierInfo(peak)?.rankTriangleUpwards, .icon))
			requests.append((context.assets.seasons.acts[peak.season]?.borders.last?.fullImage, .icon))
		}
		await WidgetImagePreloader.preload(requests)
	}
	
	private func buildInfo(
		summary: CareerSummary,
		userID: User.ID,
		seasons: SeasonCollection.Accessor
	) -> RankInfo {
		let act = seasons.currentAct()
		let seasonInfo = summary.competitiveInfo?.inSeason(act?.id)
		let tier = seasonInfo?.competitiveTier
		let tierInfo = seasons.tierInfo(number: tier, in: act)
		return RankInfo(
			summary: summary,
			tierInfo: tierInfo,
			rankedRating: seasonInfo?.adjustedRankedRating ?? 0,
			winsInAct: seasonInfo?.winCount ?? 0
		)
	}
}

extension ViewRankIntent: SelfFetchingIntent {}

struct RankInfo: FetchedTimelineValue {
	let summary: CareerSummary
	let tierInfo: CompetitiveTier?
	let rankedRating: Int
	var winsInAct: Int = 0
	
	var nextRefresh: Date {
		.init(timeIntervalSinceNow: 60 * 60)
	}
}
