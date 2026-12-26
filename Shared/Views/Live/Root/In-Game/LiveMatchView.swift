import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

@MainActor
struct LiveMatchView: View {
	let gameInfo: LiveGameInfo
	let userID: User.ID
	@ObservedObject var lobbyIntel: LiveLobbyIntelligence
	var xmppPresence: XMPPPresenceUpdate? = nil
	var onOpenDeskMode: (() -> Void)? = nil
	
	private struct InspectedPlayerSelection: Identifiable {
		let id: Player.ID
	}
	
	private struct TeamPartition {
		var allyTeam: [LiveGameInfo.PlayerInfo] = []
		var enemyTeams: [(teamID: Team.ID, players: [LiveGameInfo.PlayerInfo])] = []
		var teamColors: [Team.ID: Color] = [:]
		var accountLevels: [Player.ID: Int] = [:]
		var allIDs: [Player.ID] = []
		var allyIDs: [Player.ID] = []
		var enemyIDs: [Player.ID] = []
	}
	
	@Environment(\.valorantLoad) private var load
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	@State private var expandedPlayerIDs: Set<Player.ID> = []
	@State private var inspectedPlayer: InspectedPlayerSelection?
	@State private var partition = TeamPartition()
	@State private var partitionMatchID: Match.ID?
	
	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 12) {
				hero
				
				LobbyScoutHeaderCard(
					lobbyIntel: lobbyIntel,
					playerIDs: partition.allIDs,
					enemyIDs: partition.enemyIDs,
					allyIDs: partition.allyIDs,
					accountLevels: partition.accountLevels
				) { force in
					let ids = partition.allIDs
					let levels = partition.accountLevels
					let assetsSnapshot = assets
					Task {
						await load { client in
							await lobbyIntel.scoutLobby(
								playerIDs: ids,
								accountLevels: levels,
								assets: assetsSnapshot,
								using: client,
								force: force
							)
						}
					}
				}
				
				if !partition.allyTeam.isEmpty {
					ReconSectionHeader("Your Team", systemImage: "shield.fill", tint: .valorantBlue)
					ForEach(Array(partition.allyTeam.enumerated()), id: \.element.id) { index, player in
						playerRowCard(
							player: player,
							teamColor: partition.teamColors[player.teamID] ?? .valorantBlue,
							isAlly: true,
							isOVariant: index.isMultiple(of: 2)
						)
					}
				}
				
				ForEach(partition.enemyTeams, id: \.teamID) { group in
					ReconSectionHeader("Enemy Team", systemImage: "flame.fill", tint: .valorantRed)
						.padding(.top, 4)
					
					ForEach(Array(group.players.enumerated()), id: \.element.id) { index, player in
						playerRowCard(
							player: player,
							teamColor: partition.teamColors[player.teamID] ?? .valorantRed,
							isAlly: false,
							isOVariant: index.isMultiple(of: 2)
						)
					}
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Live Match")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItemGroup(placement: .topBarTrailing) {
				if let onOpenDeskMode {
					Button(action: onOpenDeskMode) {
						Label("Desk Mode", systemImage: "display")
					}
				}
				if gameInfo.players.contains(where: { $0.id == userID }) {
					Button {
						inspectedPlayer = InspectedPlayerSelection(id: userID)
					} label: {
						Label("Loadouts", systemImage: "square.grid.2x2")
					}
				}
			}
		}
		.sheet(item: $inspectedPlayer) { selection in
			if let ownPlayer = gameInfo.players.firstElement(withID: userID) {
				LiveLoadoutInspectorSheet(
					gameInfo: gameInfo,
					ownPlayer: ownPlayer,
					selectedPlayerID: selection.id,
					lobbyIntel: lobbyIntel
				)
			}
		}
		.onAppear {
			rebuildPartitionIfNeeded()
		}
		.onChange(of: gameInfo.id) { _ in
			rebuildPartitionIfNeeded()
		}
		.task(id: "\(gameInfo.id.rawID)|\(xmppPresence?.allyScore ?? -1)-\(xmppPresence?.enemyScore ?? -1)") {
			let accountName = LocalDataProvider.shared.userManager.loadedObject(for: userID)?.gameName
			LiveMatchActivityManager.shared.updateFromLiveGame(
				gameInfo,
				userID: userID,
				assets: assets,
				presence: xmppPresence,
				accountName: accountName
			)
		}
	}
	
	private var hero: some View {
		let mapName = assets?.maps[gameInfo.mapID]?.displayName ?? String(localized: "Map")
		return Color.clear
			.frame(height: 136)
			.frame(maxWidth: .infinity)
			.background {
				MapImage.splash(gameInfo.mapID, bucket: .medium)
					.scaledToFill()
			}
			.overlay {
				LinearGradient(
					colors: [.black.opacity(Double(0.55)), .black.opacity(Double(0.28)), .black.opacity(Double(0.84))],
					startPoint: .top,
					endPoint: .bottom
				)
			}
			.overlay {
				VStack(spacing: 0) {
					HStack(alignment: .top) {
						VStack(alignment: .leading, spacing: 2) {
							Text(mapName)
								.font(.title2.weight(.heavy))
								.foregroundStyle(.white)
							gameInfo.queueLabel
								.font(.caption.weight(.semibold))
								.foregroundStyle(.white.opacity(Double(0.82)))
						}
						Spacer()
						LiveMatchScoreBadge(
							allyScore: xmppPresence?.allyScore,
							enemyScore: xmppPresence?.enemyScore,
							isInGame: xmppPresence?.status == .inGame
						)
						.equatable()
					}
					Spacer()
					HStack(spacing: 6) {
						Circle()
							.fill(Color.valorantPositive)
							.frame(width: 7, height: 7)
						Text("LIVE MATCH")
							.scaledFont(size: 10, weight: .black, relativeTo: .caption2, maxSize: 12)
							.tracking(1.0)
							.foregroundStyle(.white.opacity(Double(0.9)))
						Spacer()
					}
				}
				.padding(14)
			}
			.clipShape(RoundedRectangle(cornerRadius: AppRadius.hero, style: .continuous))
			.cardStroke(AppRadius.hero, colorScheme: colorScheme)
	}
	
	private func playerRowCard(
		player: LiveGameInfo.PlayerInfo,
		teamColor: Color,
		isAlly: Bool,
		isOVariant: Bool
	) -> some View {
		let model = LiveLobbyPlayerRowModel(
			id: player.id,
			teamColor: teamColor,
			isSelf: player.id == userID,
			isAlly: isAlly,
			isUnknownEnemy: false,
			agentID: player.agentID,
			isOVariant: isOVariant,
			isLockedIn: false,
			isPregame: false,
			isIncognito: player.identity.isIncognito,
			accountLevel: player.identity.accountLevel,
			cardID: player.identity.cardID,
			partyGroup: lobbyIntel.partyGroup(for: player.id),
			overviewState: lobbyIntel.overviewState(for: player.id),
			tags: lobbyIntel.playerTags(for: player.id),
			threatLevel: lobbyIntel.playerThreat(for: player.id),
			isExpanded: expandedPlayerIDs.contains(player.id)
		)
		return LiveLobbyPlayerRowCard(
			model: model,
			onToggleExpand: {
				withAnimation(.easeInOut(duration: Double(0.2))) {
					if expandedPlayerIDs.contains(player.id) {
						expandedPlayerIDs.remove(player.id)
					} else {
						expandedPlayerIDs.insert(player.id)
					}
				}
			},
			onLoadOverview: { force in
				withAnimation(.easeInOut(duration: Double(0.2))) {
					_ = expandedPlayerIDs.insert(player.id)
				}
				let levels = partition.accountLevels
				let assetsSnapshot = assets
				Task {
					await load { client in
						await lobbyIntel.loadOverview(for: player.id, using: client, force: force)
						lobbyIntel.recomputeTagsBatch(
							for: [player.id],
							accountLevels: levels,
							assets: assetsSnapshot
						)
					}
				}
			},
			onInspectLoadout: {
				inspectedPlayer = InspectedPlayerSelection(id: player.id)
			}
		)
		.equatable()
	}
	
	private func rebuildPartitionIfNeeded() {
		guard partitionMatchID != gameInfo.id || partition.allIDs.count != gameInfo.players.count else { return }
		partitionMatchID = gameInfo.id
		let ownTeamID = gameInfo.players.firstElement(withID: userID)?.teamID ?? gameInfo.players.first?.teamID
		let grouped = Dictionary(grouping: gameInfo.players, by: \.teamID)
		let allyTeam = ownTeamID.flatMap { grouped[$0] } ?? []
		let enemyTeams = grouped
			.filter { $0.key != ownTeamID }
			.sorted { $0.key.description < $1.key.description }
			.map { (teamID: $0.key, players: $0.value) }
		let orderedTeamIDs = (ownTeamID.map { [$0] } ?? []) + enemyTeams.map(\.teamID)
		let teamColors = Color.assignedTeamColors(for: orderedTeamIDs, ownTeamID: ownTeamID)
		let accountLevels = Dictionary(uniqueKeysWithValues: gameInfo.players.map { ($0.id, $0.identity.accountLevel) })
		let allyIDs = allyTeam.map(\.id)
		let enemyIDs = enemyTeams.flatMap { $0.players.map(\.id) }
		partition = TeamPartition(
			allyTeam: allyTeam,
			enemyTeams: enemyTeams,
			teamColors: teamColors,
			accountLevels: accountLevels,
			allIDs: allyIDs + enemyIDs,
			allyIDs: allyIDs,
			enemyIDs: enemyIDs
		)
	}
}

extension EnvironmentValues {
	var anonymization: AnonymizationMode {
		get { self[AnonymizationModeKey.self] }
		set { self[AnonymizationModeKey.self] = newValue }
	}
	
	var shouldAnonymize: (Player.ID) -> Bool {
		anonymization.shouldAnonymize(_:)
	}
	
	private enum AnonymizationModeKey: EnvironmentKey {
		static let defaultValue = AnonymizationMode.none
	}
}

extension View {
	func anonymizing(additionally mode: AnonymizationMode) -> some View {
		transformEnvironment(\.anonymization) { $0 = $0.merging(mode) }
	}
}

enum AnonymizationMode {
	case all
	case some(Set<Player.ID>)
	case none
	
	func merging(_ other: Self) -> Self {
		switch (self, other) {
		case (.all, _), (_, .all):
			return .all
		case (.none, let other), (let other, .none):
			return other
		case (.some(let p1), .some(let p2)):
			return .some(p1.union(p2))
		}
	}
	
	func shouldAnonymize(_ player: Player.ID) -> Bool {
		false
	}
}

#if DEBUG
struct LiveMatchView_Previews: PreviewProvider {
	static var previews: some View {
		LiveMatchView(
			gameInfo: PreviewData.liveGameInfo,
			userID: PreviewData.userID,
			lobbyIntel: LiveLobbyIntelligence()
		)
		.withToolbar()
	}
}
#endif
