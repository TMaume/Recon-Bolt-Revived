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
	
	@Environment(\.valorantLoad) private var load
	@Environment(\.assets) private var assets
	@State private var expandedPlayerIDs: Set<Player.ID> = []
	@State private var inspectedPlayer: InspectedPlayerSelection?
	
	private var accountLevelsByPlayer: [Player.ID: Int] {
		Dictionary(uniqueKeysWithValues: gameInfo.players.map { ($0.id, $0.identity.accountLevel) })
	}
	
	var body: some View {
		ScrollView {
			VStack(spacing: 0) {
				hero
				
				playerList
			}
			.frame(minWidth: 0, maxWidth: .infinity)
		}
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
	
	@ViewBuilder
	private var hero: some View {
		ZStack {
			Color.clear
				.frame(height: 200)
				.frame(maxWidth: .infinity)
				.overlay {
					MapImage.splash(gameInfo.mapID)
						.aspectRatio(contentMode: .fill)
				}
				.clipped()
				.overlay(MapImage.Label(mapID: gameInfo.mapID).padding(6))
			
			VStack(spacing: 6) {
				gameInfo.queueLabel
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.primary)
				
				if xmppPresence?.status == .inGame,
				   let ally = xmppPresence?.allyScore,
				   let enemy = xmppPresence?.enemyScore {
					HStack(spacing: 6) {
						Text("\(ally)")
							.foregroundStyle(Color.valorantBlue)
						Text("–")
							.foregroundStyle(.secondary)
						Text("\(enemy)")
							.foregroundStyle(Color.valorantRed)
					}
					.font(.title2.weight(.heavy).monospacedDigit())
				}
			}
			.padding(.horizontal, 18)
			.padding(.vertical, 12)
			.background(.regularMaterial, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
			.overlay(
				RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous)
					.strokeBorder(.primary.opacity(Double(0.12)), lineWidth: 0.75)
			)
			.shadow(color: .black.opacity(Double(0.16)), radius: 10, y: 4)
		}
		.frame(minWidth: 0, maxWidth: .infinity)
	}
	
	@ViewBuilder
	private var playerList: some View {
		if let ownPlayer = gameInfo.players.firstElement(withID: userID) {
			let teams = Dictionary(grouping: gameInfo.players, by: \.teamID)
			let allyTeam = teams[ownPlayer.teamID] ?? []
			let enemyTeams = teams
				.filter { $0.key != ownPlayer.teamID }
				.sorted(on: \.key.description)
			let teamColors = Color.assignedTeamColors(
				for: [ownPlayer.teamID] + enemyTeams.map(\.key),
				ownTeamID: ownPlayer.teamID
			)
			
			VStack(spacing: 10) {
				let enemyIDs = enemyTeams.flatMap { $0.value.map(\.id) }
				let allyIDs = allyTeam.map(\.id)
				LobbyScoutHeaderCard(
					lobbyIntel: lobbyIntel,
					playerIDs: allyIDs + enemyIDs,
					enemyIDs: enemyIDs,
					allyIDs: allyIDs,
					accountLevels: accountLevelsByPlayer
				) { force in
					let ids = allyIDs + enemyIDs
					let levels = accountLevelsByPlayer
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
				
				ForEach(Array(allyTeam.enumerated()), id: \.element.id) { index, player in
					livePlayerRow(
						player: player,
						ownPlayer: ownPlayer,
						teamColor: teamColors[player.teamID] ?? .valorantBlue,
						isOVariant: index % 2 == 0
					)
				}
				
				ForEach(enemyTeams, id: \.key) { teamID, team in
					Divider()
						.padding(.vertical, 5)
					
					ForEach(Array(team.enumerated()), id: \.element.id) { index, player in
						livePlayerRow(
							player: player,
							ownPlayer: ownPlayer,
							teamColor: teamColors[player.teamID] ?? .valorantRed,
							isOVariant: index % 2 == 0
						)
					}
				}
			}
			.padding()
		}
	}
	
	private func livePlayerRow(
		player: LiveGameInfo.PlayerInfo,
		ownPlayer: LiveGameInfo.PlayerInfo,
		teamColor: Color,
		isOVariant: Bool
	) -> some View {
		PlayerView(
			player: player,
			ownPlayer: ownPlayer,
			teamColor: teamColor,
			isOVariant: isOVariant,
			partyGroup: lobbyIntel.partyGroup(for: player.id),
			overviewState: lobbyIntel.overviewState(for: player.id),
			tags: lobbyIntel.playerTags(for: player.id),
			threatLevel: lobbyIntel.playerThreat(for: player.id),
			isExpanded: expandedPlayerIDs.contains(player.id),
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
				let levels = accountLevelsByPlayer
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
	}
	
	struct PlayerView: View {
		let player: LiveGameInfo.PlayerInfo
		let ownPlayer: LiveGameInfo.PlayerInfo
		var teamColor: Color? = nil
		var isOVariant = true
		var partyGroup: LiveLobbyIntelligence.PartyGroup? = nil
		var overviewState: LiveLobbyIntelligence.OverviewLoadState = .idle
		var tags: [LobbyPlayerTag] = []
		var threatLevel: LobbyThreatLevel? = nil
		var isExpanded: Bool = false
		var onToggleExpand: () -> Void = {}
		var onLoadOverview: (_ force: Bool) -> Void = { _ in }
		var onInspectLoadout: () -> Void = {}
		
		@LocalData var playerUser: User?
		@LocalData var summary: CareerSummary?
		@Environment(\.assets) private var assets
		@Environment(\.shouldAnonymize) private var shouldAnonymize
		@Environment(\.colorScheme) private var colorScheme
		
		init(
			player: LiveGameInfo.PlayerInfo,
			ownPlayer: LiveGameInfo.PlayerInfo,
			teamColor: Color? = nil,
			isOVariant: Bool = true,
			partyGroup: LiveLobbyIntelligence.PartyGroup? = nil,
			overviewState: LiveLobbyIntelligence.OverviewLoadState = .idle,
			tags: [LobbyPlayerTag] = [],
			threatLevel: LobbyThreatLevel? = nil,
			isExpanded: Bool = false,
			onToggleExpand: @escaping () -> Void = {},
			onLoadOverview: @escaping (_ force: Bool) -> Void = { _ in },
			onInspectLoadout: @escaping () -> Void = {}
		) {
			self.player = player
			self.ownPlayer = ownPlayer
			self.teamColor = teamColor
			self.isOVariant = isOVariant
			self.partyGroup = partyGroup
			self.overviewState = overviewState
			self.tags = tags
			self.threatLevel = threatLevel
			self.isExpanded = isExpanded
			self.onToggleExpand = onToggleExpand
			self.onLoadOverview = onLoadOverview
			self.onInspectLoadout = onInspectLoadout
			self._playerUser = .init(id: player.id)
			self._summary = .init(id: player.id)
		}
		
		var body: some View {
			let isAlly = player.teamID == ownPlayer.teamID
			let isSelf = player.id == ownPlayer.id
			let resolvedTeamColor: Color = teamColor ?? (isAlly ? .valorantBlue : .valorantRed)
			let relativeColor = isSelf ? .valorantSelf : resolvedTeamColor
			let iconSize = 44.0
			
			HStack(spacing: 0) {
				if let partyGroup {
					Rectangle()
						.fill(LiveLobbyPartyPalette.color(for: partyGroup.colorIndex))
						.frame(width: 4)
				}
				
				VStack(alignment: .leading, spacing: 8) {
					HStack(spacing: 10) {
						if let agentID = player.agentID {
							AgentImage.icon(
								agentID,
								outlineRadius: 1.5,
								teamID: player.teamID,
								isOVariant: isOVariant
							)
							.frame(width: iconSize, height: iconSize)
							.mask(Circle())
							.background(Circle().fill(relativeColor).opacity(Double(0.5)).padding(2))
							.padding(2)
							.overlay(Circle().strokeBorder(relativeColor, lineWidth: 2))
						}
						
						VStack(alignment: .leading, spacing: 3) {
							playerIdentityLabel
							if let agentID = player.agentID {
								let agentName = assets?.agents[agentID]?.displayName
								Text(agentName ?? String(localized: "Unknown Agent!"))
									.font(.caption.weight(.semibold))
									.lineLimit(1)
							}
						}
						.frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
						.layoutPriority(1)
						
						RankInfoView(summary: summary, size: 40)
					}
					.contentShape(Rectangle())
					.onTapGesture {
						onToggleExpand()
					}
					
					playerFooterBar(isSelf: isSelf)
					
					if isExpanded {
						LiveLobbyPlayerDrawer(
							playerID: player.id,
							partyGroup: partyGroup,
							overviewState: overviewState,
							tags: tags,
							threatLevel: threatLevel,
							onRequestLoad: onLoadOverview
						)
					}
				}
				.padding(10)
			}
			.frame(minWidth: 0, maxWidth: .infinity)
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
			.clipShape(RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
			.cardStroke(AppRadius.compactCard, colorScheme: colorScheme)
			.accentColor(relativeColor)
			.withLocalData($playerUser, id: player.id)
			.withLocalData($summary, id: player.id, shouldAutoUpdate: true)
		}

		@ViewBuilder
		private var playerIdentityLabel: some View {
			if !shouldAnonymize(player.id), let playerUser {
				if AppSettings.isStreamerModeEnabled {
					HStack(spacing: 4) {
						Text(verbatim: "•••••")
							.font(.subheadline.weight(.semibold))
							.lineLimit(1)
						Text(verbatim: "#••••")
							.font(.caption)
							.foregroundStyle(.secondary)
							.lineLimit(1)
							.fixedSize(horizontal: true, vertical: false)
					}
				} else if playerUser.gameName.isEmpty && playerUser.tagLine.isEmpty {
					Text("Hidden Player")
						.font(.subheadline.weight(.medium))
						.foregroundStyle(.secondary)
						.lineLimit(1)
				} else {
					HStack(spacing: 4) {
						Text(playerUser.gameName)
							.font(.subheadline.weight(.semibold))
							.lineLimit(1)
							.truncationMode(.tail)
						if !playerUser.tagLine.isEmpty {
							Text("#\(playerUser.tagLine)")
								.font(.caption)
								.foregroundStyle(.secondary)
								.lineLimit(1)
								.fixedSize(horizontal: true, vertical: false)
						}
						if player.identity.isIncognito {
							Image(systemName: "eye.slash.fill")
								.font(.caption2)
								.foregroundStyle(.secondary)
								.accessibilityLabel("Hidden in-game")
						}
					}
				}
			}
		}

		private func playerFooterBar(isSelf: Bool) -> some View {
			HStack(spacing: 6) {
				ScrollView(.horizontal, showsIndicators: false) {
					HStack(spacing: 5) {
						if let partyGroup {
							LiveLobbyPartyBadge(group: partyGroup)
						}
						if !isExpanded {
							ForEach(tags.prefix(3)) { tag in
								LobbyPlayerTagBadge(tag: tag)
							}
						}
						if partyGroup == nil && (tags.isEmpty || isExpanded) {
							Text(isExpanded ? LocalizedStringKey("Hide stats") : LocalizedStringKey("Tap for stats"))
								.font(.caption2)
								.foregroundStyle(.tertiary)
								.contentShape(Rectangle())
								.onTapGesture {
									onToggleExpand()
								}
						}
					}
				}
				.frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)

				HStack(spacing: 4) {
					if !isSelf {
						TransparentNavigationLink {
							MatchListView(userID: player.id)
						} label: {
							Image(systemName: "person.crop.circle.fill")
								.font(.subheadline)
								.padding(4)
						}
					}

					Button {
						onInspectLoadout()
					} label: {
						Image(systemName: "square.grid.2x2")
							.font(.subheadline.weight(.medium))
							.foregroundStyle(.secondary)
							.padding(4)
							.contentShape(Rectangle())
					}
					.buttonStyle(.plain)

					LiveLobbyPlayerMenuButton(
						isDrawerExpanded: isExpanded,
						overviewState: overviewState,
						onToggleDrawer: onToggleExpand,
						onLoadOverview: onLoadOverview,
						onInspectLoadout: onInspectLoadout
					)
				}
			}
		}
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
