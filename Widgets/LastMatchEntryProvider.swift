import SwiftUI
import ValorantAPI
import ReconBoltWidgetCore

struct LastMatchEntryProvider: FetchingIntentTimelineProvider {
	typealias Value = LastMatchWidgetInfo
	typealias Intent = ViewLastMatchIntent
	
	func fetchValue(in context: inout FetchingContext) async throws -> Value {
		let target = try context.configuration.accountID()
		let userID = target ?? context.client.userID
		let scope = userID.rawID.description
		
		let snapshot: WidgetSnapshotStore.LastMatchSnapshot
		if WidgetInteractiveState.wasRecentlyInteracted(for: "lastMatch.\(scope)"),
		   let cached = await WidgetSnapshotStore.loadLastMatches(for: userID),
		   !cached.matches.isEmpty,
		   abs(cached.fetchedAt.timeIntervalSinceNow) < 900 {
			snapshot = cached
		} else {
			snapshot = try await WidgetSnapshotStore.fetchAndBuildLastMatches(
				client: context.client,
				userID: userID,
				assets: context.assets
			)
		}
		
		return await resolveInfo(from: snapshot, userID: userID, context: &context)
	}
	
	func fallbackValue(in context: inout FetchingContext, error: Error) async -> LastMatchWidgetInfo? {
		let target = try? context.configuration.accountID()
		let userID = target ?? context.client.userID
		guard let cached = await WidgetSnapshotStore.loadLastMatches(for: userID) else {
			return nil
		}
		return await resolveInfo(from: cached, userID: userID, context: &context)
	}
	
	private func resolveInfo(
		from snapshot: WidgetSnapshotStore.LastMatchSnapshot,
		userID: User.ID,
		context: inout FetchingContext
	) async -> LastMatchWidgetInfo {
		let scope = userID.rawID.description
		let count = snapshot.matches.count
		let rawIndex = WidgetInteractiveState.lastMatchIndex(for: scope)
		let selectedIndex = count > 0 ? min(max(0, rawIndex), count - 1) : 0
		let selected = count > 0 ? snapshot.matches[selectedIndex] : nil
		
		context.link.account = userID
		context.link.destination = .lastMatch(selected?.matchID, userID)
		
		async let agentIcon = WidgetImagePreloader.loadImage(
			for: selected?.agentIconURL.map(AssetImage.init(url:)),
			bucket: .icon
		)
		async let mapIcon = WidgetImagePreloader.loadImage(
			for: selected?.mapIconURL.map(AssetImage.init(url:)),
			bucket: .widgetCard
		)
		
		return await LastMatchWidgetInfo(
			match: selected,
			selectedIndex: selectedIndex,
			totalCount: count,
			accountScope: scope,
			agentIcon: agentIcon,
			mapIcon: mapIcon
		)
	}
}

extension ViewLastMatchIntent: SelfFetchingIntent {}

struct LastMatchWidgetInfo: FetchedTimelineValue {
	var match: WidgetSnapshotStore.LastMatchSnapshot.MatchItem?
	var selectedIndex: Int
	var totalCount: Int
	var accountScope: String
	var agentIcon: Image?
	var mapIcon: Image?
	
	var nextRefresh: Date {
		.init(timeIntervalSinceNow: 30 * 60)
	}
}
