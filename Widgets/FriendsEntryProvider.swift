import SwiftUI
import ValorantAPI
import ReconBoltWidgetCore

struct FriendsEntryProvider: FetchingIntentTimelineProvider {
	typealias Value = FriendsWidgetInfo
	typealias Intent = ViewFriendsIntent
	
	func fetchValue(in context: inout FetchingContext) async throws -> Value {
		let target = try context.configuration.accountID()
		let userID = target ?? context.client.userID
		context.link.account = userID
		context.link.destination = .friends
		
		let snapshot = await WidgetSnapshotStore.loadFriends(for: userID)
		return FriendsWidgetInfo(
			snapshot: snapshot.map { enrich($0, assets: context.assets) },
			accountScope: userID.rawID.description
		)
	}
	
	func fallbackValue(in context: inout FetchingContext, error: Error) async -> FriendsWidgetInfo? {
		let target = try? context.configuration.accountID()
		let userID = target ?? context.client.userID
		guard let snapshot = await WidgetSnapshotStore.loadFriends(for: userID) else {
			return nil
		}
		return FriendsWidgetInfo(
			snapshot: enrich(snapshot, assets: context.assets),
			accountScope: userID.rawID.description
		)
	}
	
	private func enrich(
		_ snapshot: WidgetSnapshotStore.FriendsSnapshot,
		assets: AssetCollection
	) -> WidgetSnapshotStore.FriendsSnapshot {
		var copy = snapshot
		copy.friends = snapshot.friends.map { item in
			var updated = item
			let resolvedMap: String? = item.mapPath.flatMap { path in
				guard !path.isEmpty else { return nil }
				return assets.mapInfo(for: path)?.displayName ?? item.mapName
			} ?? item.mapName
			let resolvedQueue: String? = item.queueID.flatMap { raw in
				guard !raw.isEmpty else { return nil }
				return assets.queues[QueueID(raw)]?.name ?? item.queueName
			} ?? item.queueName
			updated.mapName = resolvedMap
			updated.queueName = resolvedQueue
			
			let partyText: String? = {
				guard let size = item.partySize, size > 1 else { return nil }
				return "\(size)/\(max(size, item.maxPartySize ?? 5))"
			}()
			switch item.statusRaw {
			case "inGame":
				let parts = [resolvedMap, item.scoreText, resolvedQueue].compactMap { $0 }
				if !parts.isEmpty {
					updated.statusDetail = parts.joined(separator: " · ")
				}
			case "pregame":
				let parts = ["Agent Select", resolvedMap, resolvedQueue].compactMap { $0 }
				updated.statusDetail = parts.joined(separator: " · ")
			case "online":
				let parts = [resolvedQueue ?? "In Lobby", partyText].compactMap { $0 }
				updated.statusDetail = parts.joined(separator: " · ")
			default:
				break
			}
			return updated
		}
		return copy
	}
}

extension ViewFriendsIntent: SelfFetchingIntent {}

struct FriendsWidgetInfo: FetchedTimelineValue {
	var snapshot: WidgetSnapshotStore.FriendsSnapshot?
	var accountScope: String
	
	var nextRefresh: Date {
		.init(timeIntervalSinceNow: 15 * 60)
	}
}
