import SwiftUI
import ValorantAPI
import ReconBoltWidgetCore

struct TopAgentEntryProvider: FetchingIntentTimelineProvider {
	typealias Value = TopAgentWidgetInfo
	typealias Intent = ViewTopAgentIntent
	
	func fetchValue(in context: inout FetchingContext) async throws -> Value {
		let target = try context.configuration.accountID()
		let userID = target ?? context.client.userID
		let scope = userID.rawID.description
		context.link.account = userID
		context.link.destination = .topAgents(userID)
		
		let snapshot: WidgetSnapshotStore.TopAgentSnapshot
		if WidgetInteractiveState.wasRecentlyInteracted(for: "topAgent.\(scope)"),
		   let cached = await WidgetSnapshotStore.loadTopAgents(for: userID),
		   !cached.agents.isEmpty,
		   abs(cached.fetchedAt.timeIntervalSinceNow) < 900 {
			snapshot = cached
		} else {
			snapshot = try await WidgetSnapshotStore.fetchAndBuildTopAgents(
				client: context.client,
				userID: userID,
				assets: context.assets,
				seasons: context.seasons
			)
		}
		
		return await resolveInfo(from: snapshot, scope: scope)
	}
	
	func fallbackValue(in context: inout FetchingContext, error: Error) async -> TopAgentWidgetInfo? {
		let target = try? context.configuration.accountID()
		let userID = target ?? context.client.userID
		guard let cached = await WidgetSnapshotStore.loadTopAgents(for: userID) else {
			return nil
		}
		return await resolveInfo(from: cached, scope: userID.rawID.description)
	}
	
	private func resolveInfo(
		from snapshot: WidgetSnapshotStore.TopAgentSnapshot,
		scope: String
	) async -> TopAgentWidgetInfo {
		let sort = WidgetInteractiveState.topAgentSort(for: scope)
		let sorted = snapshot.agents.sorted { lhs, rhs in
			switch sort {
			case .mastery:
				if lhs.currentActLevel != rhs.currentActLevel { return lhs.currentActLevel > rhs.currentActLevel }
				if lhs.matchesPlayed != rhs.matchesPlayed { return lhs.matchesPlayed > rhs.matchesPlayed }
				return lhs.lifetimeLevel > rhs.lifetimeLevel
			case .winRate:
				let lPool = lhs.matchesPlayed > 0
				let rPool = rhs.matchesPlayed > 0
				if lPool != rPool { return lPool }
				if lhs.winRate != rhs.winRate { return lhs.winRate > rhs.winRate }
				return lhs.matchesPlayed > rhs.matchesPlayed
			case .kd:
				let lPool = lhs.matchesPlayed > 0
				let rPool = rhs.matchesPlayed > 0
				if lPool != rPool { return lPool }
				if lhs.kdRatio != rhs.kdRatio { return lhs.kdRatio > rhs.kdRatio }
				return lhs.matchesPlayed > rhs.matchesPlayed
			case .matches:
				if lhs.matchesPlayed != rhs.matchesPlayed { return lhs.matchesPlayed > rhs.matchesPlayed }
				return lhs.currentActLevel > rhs.currentActLevel
			}
		}
		
		let topThree = Array(sorted.prefix(3))
		let icons = await topThree.concurrentMap { agent in
			await WidgetImagePreloader.loadImage(
				for: agent.iconURL.map(AssetImage.init(url:)),
				bucket: .icon
			)
		}
		
		let resolved = zip(topThree, icons).map { agent, icon in
			TopAgentWidgetInfo.AgentEntry(agent: agent, icon: icon)
		}
		return TopAgentWidgetInfo(
			sort: sort,
			accountScope: scope,
			isLiveRiotData: snapshot.isLiveRiotData,
			agents: resolved
		)
	}
}

extension ViewTopAgentIntent: SelfFetchingIntent {}

struct TopAgentWidgetInfo: FetchedTimelineValue {
	struct AgentEntry {
		var agent: WidgetSnapshotStore.TopAgentSnapshot.AgentItem
		var icon: Image?
	}
	
	var sort: TopAgentWidgetSort
	var accountScope: String
	var isLiveRiotData: Bool
	var agents: [AgentEntry]
	
	var nextRefresh: Date {
		.init(timeIntervalSinceNow: 60 * 60)
	}
}
