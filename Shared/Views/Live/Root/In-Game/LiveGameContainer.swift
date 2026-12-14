import SwiftUI
import ValorantAPI
import HandyOperators

struct LiveGameContainer: View {
	var userID: User.ID
	@State var activeMatch: ActiveMatch?
	@State var details: Details?
	var onActiveMatchChanged: ((ActiveMatch?) -> Void)? = nil
	
	@State private var hasEnded = false
	@State private var isTransitioningFromPregame = false
	@State private var consecutiveNilPolls = 0
	@State private var isRefreshingMatch = false
	@State private var needsFollowUpRefresh = false
	@State private var lastObservedPresence: XMPPFriendStatus?
	@State private var isShowingDeskCompanion = false
	@StateObject private var lobbyIntel = LiveLobbyIntelligence()
	
	@EnvironmentObject private var socialManager: SocialManager
	@Environment(\.valorantLoad) private var load
	@Environment(\.scenePhase) private var scenePhase
	@Environment(\.dismiss) private var dismiss
	
	var body: some View {
		content
			.fullScreenCover(isPresented: $isShowingDeskCompanion) {
				LiveDeskCompanionView(
					userID: userID,
					details: details,
					lobbyIntel: lobbyIntel,
					xmppPresence: socialManager.myPresence,
					onPregameUpdated: { updated in
						if case .pregame(_, let inventory) = details {
							details = .pregame(updated, inventory)
						}
					},
					onDismiss: { isShowingDeskCompanion = false }
				)
			}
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
			.onReceive(socialManager.$myPresence) { presence in
				let status = presence?.status
				guard status != lastObservedPresence else { return }
				lastObservedPresence = status
				if status == .inGame || status == .online {
					if status == .inGame, activeMatch?.inPregame == true {
						isTransitioningFromPregame = true
					}
					Task { await refreshActiveMatch() }
				}
			}
			.task(id: scenePhase) {
				guard scenePhase == .active else { return }
				while !Task.isCancelled, !hasEnded {
					await refreshActiveMatch()
					guard !Task.isCancelled, !hasEnded else { break }
					let interval: TimeInterval
					let tolerance: TimeInterval
					if isTransitioningFromPregame {
						interval = Double(1.0)
						tolerance = Double(0.2)
					} else if activeMatch?.inPregame == true {
						interval = Double(2.0)
						tolerance = Double(0.3)
					} else {
						interval = Double(4.0)
						tolerance = Double(0.5)
					}
					await Task.sleep(seconds: interval, tolerance: tolerance)
				}
			}
			.task(id: activeMatch) {
				await fetchDetails()
			}
			.task(id: hasEnded) {
				if hasEnded {
					isShowingDeskCompanion = false
					LiveMatchActivityManager.shared.endAllActivities()
					dismiss()
				}
			}
	}
	
	@ViewBuilder
	var content: some View {
		ZStack(alignment: .top) {
			switch details {
			case .pregame(let pregameInfo, let inventory)?:
				AgentSelectView(
					userID: userID,
					inventory: inventory,
					pregameInfo: pregameInfo,
					lobbyIntel: lobbyIntel,
					onOpenDeskMode: { isShowingDeskCompanion = true },
					onPregameUpdated: { updated in
						details = .pregame(updated, inventory)
					},
					onPregameEnded: {
						isTransitioningFromPregame = true
						Task { await refreshActiveMatch() }
					}
				)
				.id(pregameInfo.id)
			case .liveGame(let liveGameInfo)?:
				LiveMatchView(
					gameInfo: liveGameInfo,
					userID: userID,
					lobbyIntel: lobbyIntel,
					xmppPresence: socialManager.myPresence,
					onOpenDeskMode: { isShowingDeskCompanion = true }
				)
			case nil:
				ProgressView()
					.frame(maxWidth: .infinity, maxHeight: .infinity)
			}
			
			if isTransitioningFromPregame, case .pregame = details {
				HStack(spacing: 8) {
					ProgressView()
						.controlSize(.small)
					Text("Loading Live Match...")
						.font(.caption.weight(.semibold))
				}
				.padding(.horizontal, 14)
				.padding(.vertical, 8)
				.background(.ultraThinMaterial, in: Capsule())
				.overlay(Capsule().strokeBorder(.primary.opacity(Double(0.12)), lineWidth: 0.75))
				.padding(.top, 10)
				.shadow(color: .black.opacity(Double(0.15)), radius: 8, y: 3)
			}
		}
	}
	
	func fetchDetails(for targetMatch: ActiveMatch? = nil) async {
		guard let match = targetMatch ?? activeMatch else { return }
		await load { client in
			do {
				if match.inPregame {
					async let inventory = client.getInventory()
					let fetchedPregame = try await client.getLivePregameInfo(match.id)
						<- LocalDataProvider.dataFetched
					let loadedInventory = try await inventory
					guard activeMatch?.id == match.id, activeMatch?.inPregame == true else { return }
					details = .pregame(fetchedPregame, loadedInventory)
				} else {
					let fetchedGame = try await client.getLiveGameInfo(match.id)
						<- LocalDataProvider.dataFetched
					guard activeMatch?.id == match.id, activeMatch?.inPregame == false else { return }
					details = .liveGame(fetchedGame)
				}
			} catch APIError.resourceNotFound, APIError.badResponseCode(404, _, _) {
				// Transient 404 while Riot switches between pregame and coregame or ends a match.
			}
		}
	}
	
	func refreshActiveMatch() async {
		if isRefreshingMatch {
			needsFollowUpRefresh = true
			return
		}
		isRefreshingMatch = true
		defer {
			isRefreshingMatch = false
			needsFollowUpRefresh = false
		}
		
		repeat {
			needsFollowUpRefresh = false
			var pendingDetailsMatch: ActiveMatch?
			await load { client in
				if let newMatch = try await client.getActiveMatch() {
					consecutiveNilPolls = 0
					hasEnded = false
					if !newMatch.inPregame {
						isTransitioningFromPregame = false
					}
					if activeMatch != newMatch {
						activeMatch = newMatch
					}
					onActiveMatchChanged?(newMatch)
					if !detailsMatches(newMatch) || (isShowingDeskCompanion && newMatch.inPregame) {
						pendingDetailsMatch = newMatch
					}
				} else {
					consecutiveNilPolls += 1
					let threshold: Int
					if activeMatch?.inPregame == true || isTransitioningFromPregame {
						isTransitioningFromPregame = true
						threshold = socialManager.myPresence?.status == .online ? 2 : 8
					} else {
						threshold = 2
					}
					if consecutiveNilPolls >= threshold {
						isTransitioningFromPregame = false
						hasEnded = true
						activeMatch = nil
						onActiveMatchChanged?(nil)
					}
				}
			}
			if let pendingDetailsMatch, !Task.isCancelled, !hasEnded {
				await fetchDetails(for: pendingDetailsMatch)
			}
		} while needsFollowUpRefresh && !Task.isCancelled && !hasEnded
	}
	
	private func detailsMatches(_ match: ActiveMatch) -> Bool {
		switch (details, match.inPregame) {
		case (.pregame(let info, _)?, true):
			return info.id == match.id
		case (.liveGame(let info)?, false):
			return info.id == match.id
		default:
			return false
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
