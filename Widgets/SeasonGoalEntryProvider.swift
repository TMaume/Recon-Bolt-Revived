import SwiftUI
import ValorantAPI
import ReconBoltWidgetCore

struct SeasonGoalEntryProvider: FetchingIntentTimelineProvider {
	typealias Value = SeasonGoalWidgetInfo
	typealias Intent = ViewSeasonGoalIntent
	
	func fetchValue(in context: inout FetchingContext) async throws -> Value {
		context.link.destination = .seasonGoal
		let target = try context.configuration.accountID()
		let userID = target ?? context.client.userID
		context.link.account = userID
		
		let currentAct = context.seasons.currentAct()
		let goals = await LocalJSONStore.loadAsync([SeasonGoal].self, from: SeasonGoalStore.storageFilename) ?? []
		guard let activeGoal = SeasonGoalStore.goal(for: userID, actID: currentAct?.id, in: goals) else {
			return SeasonGoalWidgetInfo(trajectory: nil, currentTierIcon: nil, targetTierIcon: nil, currentTierColor: nil, targetTierColor: nil)
		}
		
		var summary: CareerSummary?
		var matchList: MatchList?
		do {
			let client = context.client
			async let fetchedSummary = client.getCareerSummary(userID: userID)
			async let updateMatches: Void = client.autoUpdateMatchList(for: userID)
			let resolvedSummary = try await fetchedSummary
			try await updateMatches
			await LocalDataProvider.shared.careerSummaryManager.store(resolvedSummary, asOf: .now)
			summary = resolvedSummary
			matchList = await LocalDataProvider.shared.matchListManager.cachedObject(for: userID)
		} catch {
			summary = await LocalDataProvider.shared.careerSummaryManager.cachedObject(for: userID)
			matchList = await LocalDataProvider.shared.matchListManager.cachedObject(for: userID)
			if summary == nil && matchList == nil {
				throw error
			}
		}
		
		let trajectory = SeasonGoalStore.compute(
			goal: activeGoal,
			summary: summary,
			matchList: matchList,
			currentAct: currentAct,
			seasons: context.seasons
		)
		let currentTierInfo = context.seasons.currentTierInfo(number: trajectory.currentTier)
		let targetTierInfo = context.seasons.currentTierInfo(number: trajectory.targetTier)
		async let currentIcon = WidgetImagePreloader.loadImage(for: currentTierInfo?.icon, bucket: .icon)
		async let targetIcon = WidgetImagePreloader.loadImage(for: targetTierInfo?.icon, bucket: .icon)
		
		return await SeasonGoalWidgetInfo(
			trajectory: trajectory,
			currentTierIcon: currentIcon,
			targetTierIcon: targetIcon,
			currentTierColor: currentTierInfo?.backgroundColor?.opaque() ?? currentTierInfo?.color?.opaque(),
			targetTierColor: targetTierInfo?.backgroundColor?.opaque() ?? targetTierInfo?.color?.opaque()
		)
	}
	
	func fallbackValue(in context: inout FetchingContext, error: Error) async -> SeasonGoalWidgetInfo? {
		let target = try? context.configuration.accountID()
		let userID = target ?? context.client.userID
		let currentAct = context.seasons.currentAct()
		let goals = await LocalJSONStore.loadAsync([SeasonGoal].self, from: SeasonGoalStore.storageFilename) ?? []
		guard let activeGoal = SeasonGoalStore.goal(for: userID, actID: currentAct?.id, in: goals) else {
			return SeasonGoalWidgetInfo(trajectory: nil, currentTierIcon: nil, targetTierIcon: nil, currentTierColor: nil, targetTierColor: nil)
		}
		let summary = await LocalDataProvider.shared.careerSummaryManager.cachedObject(for: userID)
		let matchList = await LocalDataProvider.shared.matchListManager.cachedObject(for: userID)
		guard summary != nil || matchList != nil else { return nil }
		
		let trajectory = SeasonGoalStore.compute(
			goal: activeGoal,
			summary: summary,
			matchList: matchList,
			currentAct: currentAct,
			seasons: context.seasons
		)
		let currentTierInfo = context.seasons.currentTierInfo(number: trajectory.currentTier)
		let targetTierInfo = context.seasons.currentTierInfo(number: trajectory.targetTier)
		async let currentIcon = WidgetImagePreloader.loadImage(for: currentTierInfo?.icon, bucket: .icon)
		async let targetIcon = WidgetImagePreloader.loadImage(for: targetTierInfo?.icon, bucket: .icon)
		
		return await SeasonGoalWidgetInfo(
			trajectory: trajectory,
			currentTierIcon: currentIcon,
			targetTierIcon: targetIcon,
			currentTierColor: currentTierInfo?.backgroundColor?.opaque() ?? currentTierInfo?.color?.opaque(),
			targetTierColor: targetTierInfo?.backgroundColor?.opaque() ?? targetTierInfo?.color?.opaque()
		)
	}
}

extension ViewSeasonGoalIntent: SelfFetchingIntent {}

struct SeasonGoalWidgetInfo: FetchedTimelineValue {
	var trajectory: SeasonGoalTrajectory?
	var currentTierIcon: Image?
	var targetTierIcon: Image?
	var currentTierColor: Color?
	var targetTierColor: Color?
	
	var nextRefresh: Date {
		.init(timeIntervalSinceNow: 60 * 60)
	}
}
