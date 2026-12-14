import SwiftUI
import ValorantAPI
import HandyOperators

struct LiveGameContainer: View {
	var userID: User.ID
	@State var activeMatch: ActiveMatch?
	@State var details: Details?
	
	@State private var hasEnded = false
	@StateObject private var lobbyIntel = LiveLobbyIntelligence()
	
	@EnvironmentObject private var socialManager: SocialManager
	@Environment(\.valorantLoad) private var load
	@Environment(\.scenePhase) private var scenePhase
	@Environment(\.dismiss) private var dismiss
	
	var body: some View {
		content
			.onSceneActivation(perform: refreshActiveMatch)
			.valorantLoadTask(id: details?.playerIDs) {
				guard let playerIDs = details?.playerIDs else { return }
				try await $0.fetchUsers(for: playerIDs)
			}
			.valorantLoadTask(id: details?.partyDetectionKey) { client in
				guard let details else { return }
				await lobbyIntel.detectParties(
					matchKey: details.partyDetectionKey,
					matchID: details.matchID,
					players: details.lobbyPlayers,
					localUserID: userID,
					socialFriends: socialManager.friends,
					using: client
				)
			}
			.task(id: scenePhase) {
				guard scenePhase == .active else { return }
				while !Task.isCancelled {
					await refreshActiveMatch()
					guard !Task.isCancelled else { return }
					await Task.sleep(seconds: 5, tolerance: 1)
				}
			}
			.task(id: activeMatch) {
				await fetchDetails()
			}
			.task(id: hasEnded) {
				if hasEnded {
					LiveMatchActivityManager.shared.endAllActivities()
					dismiss()
				}
			}
	}
	
	@ViewBuilder
	var content: some View {
		switch details {
		case .pregame(let pregameInfo, let inventory)?:
			AgentSelectView(
				userID: userID,
				inventory: inventory,
				pregameInfo: pregameInfo,
				lobbyIntel: lobbyIntel
			)
			.id(pregameInfo.id)
		case .liveGame(let liveGameInfo)?:
			LiveMatchView(
				gameInfo: liveGameInfo,
				userID: userID,
				lobbyIntel: lobbyIntel,
				xmppPresence: socialManager.myPresence
			)
		case nil:
			ProgressView()
		}
	}
	
	func fetchDetails() async {
		await load {
			guard let activeMatch else { return }
			if activeMatch.inPregame {
				async let inventory = $0.getInventory()
				details = .pregame(
					try await $0.getLivePregameInfo(activeMatch.id)
					<- LocalDataProvider.dataFetched,
					try await inventory
				)
			} else {
				details = .liveGame(
					try await $0.getLiveGameInfo(activeMatch.id)
					<- LocalDataProvider.dataFetched
				)
			}
		}
	}
	
	func refreshActiveMatch() async {
		await load {
			if let newMatch = try await $0.getActiveMatch() {
				hasEnded = false
				activeMatch = newMatch
			} else {
				hasEnded = true
				activeMatch = nil
			}
		}
	}
	
	enum Details {
		case pregame(LivePregameInfo, Inventory)
		case liveGame(LiveGameInfo)
		
		var matchID: Match.ID {
			switch self {
			case .pregame(let info, _):
				return info.id
			case .liveGame(let info):
				return info.id
			}
		}
		
		var playerIDs: [Player.ID] {
			switch self {
			case .pregame(let livePregameInfo, _):
				return livePregameInfo.team.players.map(\.id)
			case .liveGame(let liveGameInfo):
				return liveGameInfo.players.map(\.id)
			}
		}
		
		var lobbyPlayers: [(id: Player.ID, teamID: Team.ID?)] {
			switch self {
			case .pregame(let livePregameInfo, _):
				return livePregameInfo.team.players.map { ($0.id, nil) }
			case .liveGame(let liveGameInfo):
				return liveGameInfo.players.map { ($0.id, $0.teamID) }
			}
		}
		
		var partyDetectionKey: String {
			"\(matchID.description)-\(playerIDs.count)"
		}
	}
}

#if DEBUG
struct LiveGameContainer_Previews: PreviewProvider {
	static var previews: some View {
		LiveGameContainer(
			userID: PreviewData.userID,
			activeMatch: .init(id: PreviewData.liveGameInfo.id, inPregame: false),
			details: .liveGame(PreviewData.liveGameInfo)
		)
		.environmentObject(SocialManager())
		.withToolbar()
	}
}
#endif
