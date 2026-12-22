import Foundation
import ValorantAPI
import ReconBoltWidgetCore

extension WidgetSnapshotStore {
	static func buildFriendsSnapshot(
		friends: [XMPPFriend],
		accountID: User.ID?,
		assets: AssetCollection?,
		syncedAt: Date = .now
	) -> FriendsSnapshot {
		let confirmedOnline = friends.filter {
			!$0.isIncomingRequest && !$0.isOutgoingRequest && $0.subscription != "remove" && $0.status != .offline
		}
		let inGameCount = confirmedOnline.count { $0.status == .inGame }
		let pregameCount = confirmedOnline.count { $0.status == .pregame }
		let lobbyCount = confirmedOnline.count { $0.status == .online }
		
		let items: [FriendsSnapshot.FriendItem] = confirmedOnline.prefix(8).map { friend in
			let mapName: String? = friend.mapPath.flatMap { path in
				guard !path.isEmpty else { return nil }
				if let resolved = assets?.mapInfo(for: path)?.displayName {
					return resolved
				}
				return path.split(separator: "/").last.map { String($0).capitalized }
			}
			let queueName: String? = {
				if friend.provisioningFlow == "CustomGame" { return "Custom" }
				guard let q = friend.queueID, !q.isEmpty else { return nil }
				return assets?.queues[QueueID(q)]?.name
					?? q.replacingOccurrences(of: "_", with: " ").capitalized
			}()
			let scoreText: String? = {
				guard friend.status == .inGame, let ally = friend.allyScore, let enemy = friend.enemyScore else {
					return nil
				}
				return "\(ally)–\(enemy)"
			}()
			let partyText: String? = {
				guard let size = friend.partySize, size > 1 else { return nil }
				return "\(size)/\(max(size, friend.maxPartySize ?? 5))"
			}()
			let detail: String = {
				switch friend.status {
				case .inGame:
					let parts = [mapName, scoreText, queueName].compactMap { $0 }
					return parts.isEmpty ? "In Game" : parts.joined(separator: " · ")
				case .pregame:
					let parts = ["Agent Select", mapName, queueName].compactMap { $0 }
					return parts.joined(separator: " · ")
				case .online:
					let parts = [queueName ?? "In Lobby", partyText].compactMap { $0 }
					return parts.joined(separator: " · ")
				case .away:
					return "Away"
				case .offline:
					return "Offline"
				}
			}()
			
			let name = friend.gameName.isEmpty ? friend.jid : friend.gameName
			return FriendsSnapshot.FriendItem(
				jid: friend.jid,
				displayName: name,
				statusRaw: friend.status.rawValue,
				mapPath: friend.mapPath,
				mapName: mapName,
				scoreText: scoreText,
				queueID: friend.queueID,
				queueName: queueName,
				partySize: friend.partySize,
				maxPartySize: friend.maxPartySize,
				statusDetail: detail
			)
		}
		
		return FriendsSnapshot(
			accountID: accountID,
			syncedAt: syncedAt,
			onlineCount: confirmedOnline.count,
			inGameCount: inGameCount,
			pregameCount: pregameCount,
			lobbyCount: lobbyCount,
			friends: items
		)
	}
}
