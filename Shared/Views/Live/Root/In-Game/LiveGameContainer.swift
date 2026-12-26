import ReconBoltWidgetCore
import SwiftUI
import Combine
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
	@State private var currentPresence: XMPPPresenceUpdate?
	@State private var isShowingDeskCompanion = false
	@StateObject private var lobbyIntel = LiveLobbyIntelligence()
	
	@AppStorage(AppSettings.InterfaceKeys.autoScoutLobby) private var autoScoutLobby = false
	@Environment(\.socialManagerRef) private var socialManager
	@Environment(\.valorantLoad) private var load
	@Environment(\.assets) private var assets
	@Environment(\.scenePhase) private var scenePhase
	@Environment(\.dismiss) private var dismiss
	
	var body: some View {
		content
			.fullScreenCover(isPresented: $isShowingDeskCompanion) {
				LiveDeskCompanionView(
					userID: userID,
					details: details,
					lobbyIntel: lobbyIntel,
					xmppPresence: currentPresence ?? socialManager?.myPresence,
					onPregameUpdated: { updated in
						if case .pregame(_, let inventory) = details {
							details = .pregame(updated, inventory)
						}
					},
					onDismiss: { isShowingDeskCompanion = false }
				)
			}
			.onSceneActivation(perform: refreshActiveMatch)
			.valorantLoadTask(id: pregameMatchID) { client in
				guard case .pregame(let info, _) = details else { return }
				await lobbyIntel.loadMatchLoadouts(
					matchID: info.id,
					players: info.team.players.map { ($0.id, $0.agentID) },
					inPregame: true,
					using: client
				)
			}
			.valorantLoadTask(id: currentPlayerIDs) { client in
				let ids = currentPlayerIDs
				guard !ids.isEmpty else { return }
				try await client.fetchUsers(for: ids)
				let cachedUsers = await LocalDataProvider.shared.userManager.cachedObjects(for: ids)
				let emptyIDs = cachedUsers.filter { $0.gameName.isEmpty && $0.tagLine.isEmpty }.map(\.id)
				if !emptyIDs.isEmpty {
					try? await client.fetchUsers(for: emptyIDs, forceFetch: true)
				}
			}
			.task(id: details?.matchID) {
				guard let matchID = details?.matchID else { return }
				lobbyIntel.hydrateSessionCacheIfNeeded(for: matchID)
			}
			.valorantLoadTask(id: autoScoutTaskKey) { client in
				guard autoScoutLobby, let details else { return }
				await lobbyIntel.autoScoutIfNeeded(
					matchID: details.matchID,
					playerIDs: currentPlayerIDs,
					accountLevels: currentAccountLevels,
					assets: assets,
					using: client
				)
			}
			.valorantLoadTask(id: currentPartyDetectionKey) { client in
				guard let details else { return }
				await lobbyIntel.detectParties(
					matchKey: currentPartyDetectionKey ?? details.partyDetectionKey,
					matchID: details.matchID,
					players: currentLobbyPlayers,
					localUserID: userID,
					socialFriends: socialManager?.friends ?? [],
					using: client
				)
			}
			.onReceive(socialManager?.$myPresence.eraseToAnyPublisher() ?? Empty(completeImmediately: false).eraseToAnyPublisher()) { presence in
				currentPresence = presence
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
					xmppPresence: currentPresence ?? socialManager?.myPresence,
					onOpenDeskMode: { isShowingDeskCompanion = true }
				)
			case nil:
				LiveGameLoadingSkeletonView(isPregame: activeMatch?.inPregame ?? false)
					.transition(.opacity)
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
		.skeletonCrossfade(value: details != nil)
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
						threshold = (currentPresence ?? socialManager?.myPresence)?.status == .online ? 2 : 8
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
	
	private var pregameMatchID: Match.ID? {
		if case .pregame(let info, _) = details {
			return info.id
		}
		return nil
	}
	
	private var activePregameEnemyIDs: [Player.ID] {
		if case .pregame = details {
			return lobbyIntel.pregameEnemyIDs
		}
		return []
	}
	
	private var currentPlayerIDs: [Player.ID] {
		guard let details else { return [] }
		let enemies = activePregameEnemyIDs
		guard !enemies.isEmpty else { return details.playerIDs }
		return details.playerIDs + enemies
	}
	
	private var currentLobbyPlayers: [(id: Player.ID, teamID: Team.ID?)] {
		guard let details else { return [] }
		switch details {
		case .pregame(let info, _):
			let allyTeam = info.team.id
			let enemyTeam: Team.ID = (allyTeam == .blue) ? .red : .blue
			let allies = info.team.players.map { (id: $0.id, teamID: Optional(allyTeam)) }
			let enemies = lobbyIntel.pregameEnemyIDs.map { (id: $0, teamID: Optional(enemyTeam)) }
			return allies + enemies
		case .liveGame(let info):
			return info.players.map { ($0.id, $0.teamID) }
		}
	}
	
	private var currentAccountLevels: [Player.ID: Int] {
		guard let details else { return [:] }
		switch details {
		case .pregame(let info, _):
			return Dictionary(uniqueKeysWithValues: info.team.players.map { ($0.id, $0.identity.accountLevel) })
		case .liveGame(let info):
			return Dictionary(uniqueKeysWithValues: info.players.map { ($0.id, $0.identity.accountLevel) })
		}
	}
	
	private var autoScoutTaskKey: String? {
		guard autoScoutLobby, let details else { return nil }
		let ids = currentPlayerIDs.map(\.description).sorted().joined(separator: ",")
		return "\(details.matchID.description)|\(ids)"
	}
	
	private var currentPartyDetectionKey: String? {
		guard let details else { return nil }
		return "\(details.matchID.description)-\(currentPlayerIDs.count)"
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
