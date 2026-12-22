import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

@MainActor
struct LiveDeskCompanionView: View {
	let userID: User.ID
	let details: LiveGameContainer.Details?
	@ObservedObject var lobbyIntel: LiveLobbyIntelligence
	let xmppPresence: XMPPPresenceUpdate?
	var onPregameUpdated: ((LivePregameInfo) -> Void)? = nil
	let onDismiss: () -> Void

	private struct InspectedPlayerSelection: Identifiable {
		let id: Player.ID
	}

	private enum DeskRosterFilter: String, CaseIterable, Identifiable {
		case enemies = "Enemies"
		case allies = "Allies"
		case all = "All"
		var id: String { rawValue }
	}

	@State private var keepScreenAwake = true
	@State private var isShowingLineups = false
	@State private var inspectedPlayer: InspectedPlayerSelection?
	@State private var rosterFilter: DeskRosterFilter = .enemies

	@Environment(\.valorantLoad) private var load
	@Environment(\.assets) private var assets

	var body: some View {
		GeometryReader { proxy in
			let isLandscape = proxy.size.width > proxy.size.height

			ZStack {
				Color(red: 0.04, green: 0.05, blue: 0.08)
					.ignoresSafeArea()

				if isLandscape {
					landscapeLayout(width: proxy.size.width)
				} else {
					portraitLayout
				}
			}
			.statusBarHidden(isLandscape)
			.persistentSystemOverlays(isLandscape ? .hidden : .automatic)
		}
		.preferredColorScheme(.dark)
		.onAppear {
			setIdleTimerDisabled(keepScreenAwake)
		}
		.onChange(of: keepScreenAwake) { enabled in
			setIdleTimerDisabled(enabled)
		}
		.onDisappear {
			setIdleTimerDisabled(false)
		}
		.sheet(isPresented: $isShowingLineups) {
			DeskLineupsSheet(
				mapName: resolvedLineupsMapName,
				agentName: resolvedOwnAgentName,
				initialSide: resolvedInitialLineupSide
			)
		}
		.sheet(item: $inspectedPlayer) { selection in
			loadoutSheetContent(targetID: selection.id)
		}
	}

	private func landscapeLayout(width: CGFloat) -> some View {
		VStack(spacing: 10) {
			statusBarView

			HStack(alignment: .top, spacing: 12) {
				ScrollView(showsIndicators: false) {
					VStack(spacing: 10) {
						heroCard(isCompactHeight: true)
						if case .pregame(let pregame, let inventory) = details {
							DeskAgentPickerBar(
								pregameInfo: pregame,
								inventory: inventory,
								userID: userID,
								onPregameUpdated: { updated in
									onPregameUpdated?(updated)
								}
							)
						}
						deskIntelSummaryPill
						quickActionsCard
					}
					.padding(.bottom, 6)
				}
				.frame(width: max(255, min(width * 0.34, 320)))

				ScrollView {
					rostersContent(sideBySide: width >= 620)
						.padding(.bottom, 8)
				}
				.frame(maxWidth: .infinity, maxHeight: .infinity)
			}
		}
		.padding(.horizontal, 14)
		.padding(.vertical, 10)
	}

	private var portraitLayout: some View {
		VStack(spacing: 12) {
			statusBarView
			heroCard(isCompactHeight: false)
			if case .pregame(let pregame, let inventory) = details {
				DeskAgentPickerBar(
					pregameInfo: pregame,
					inventory: inventory,
					userID: userID,
					onPregameUpdated: { updated in
						onPregameUpdated?(updated)
					}
				)
			}
			deskIntelSummaryPill
			quickActionsCard

			ScrollView {
				rostersContent(sideBySide: false)
					.padding(.bottom, 16)
			}
			.frame(maxWidth: .infinity, maxHeight: .infinity)
		}
		.padding(.horizontal, 14)
		.padding(.top, 10)
	}

	@ViewBuilder
	private var deskIntelSummaryPill: some View {
		let scoutSummary = currentLobbyScoutSummary
		if let scoutSummary, scoutSummary.scoutedCount > 0 {
			HStack(spacing: 6) {
				Label("\(scoutSummary.scoutedCount)/\(scoutSummary.totalPlayers)", systemImage: "binoculars.fill")
					.foregroundStyle(.white.opacity(Double(0.88)))
				if let topACS = scoutSummary.topThreatACS {
					Text("· Peak \(topACS)")
						.foregroundStyle(Color.valorantGold)
				}
				if scoutSummary.smurfSignalCount > 0 {
					Text("· \(scoutSummary.smurfSignalCount) Smurf")
						.foregroundStyle(Color.valorantRed)
				} else if scoutSummary.tiltRiskCount > 0 {
					Text("· \(scoutSummary.tiltRiskCount) Tilt")
						.foregroundStyle(.orange)
				}
				Spacer(minLength: 0)
			}
			.font(.caption2.weight(.bold).monospacedDigit())
			.lineLimit(1)
			.minimumScaleFactor(0.8)
			.padding(.horizontal, 10)
			.padding(.vertical, 6)
			.background(Color.white.opacity(Double(0.06)), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
		}
	}

	private var currentLobbyScoutSummary: LobbyScoutSummary? {
		switch details {
		case .pregame(let pregame, _):
			let ids = pregame.team.players.map(\.id)
			let levels = Dictionary(uniqueKeysWithValues: pregame.team.players.map { ($0.id, $0.identity.accountLevel) })
			return lobbyIntel.lobbySummary(enemyIDs: [], allyIDs: ids, accountLevels: levels, names: [:], assets: assets)
		case .liveGame(let game):
			let ownTeam = game.players.firstElement(withID: userID)?.teamID
			let allies = game.players.filter { $0.teamID == ownTeam }.map(\.id)
			let enemies = game.players.filter { $0.teamID != ownTeam }.map(\.id)
			let levels = Dictionary(uniqueKeysWithValues: game.players.map { ($0.id, $0.identity.accountLevel) })
			return lobbyIntel.lobbySummary(enemyIDs: enemies, allyIDs: allies, accountLevels: levels, names: [:], assets: assets)
		case nil:
			return nil
		}
	}

	@ViewBuilder
	private var statusBarView: some View {
		switch details {
		case .pregame:
			DeskStatusBar(
				isPregame: true,
				keepScreenAwake: $keepScreenAwake,
				isScouting: lobbyIntel.isScoutingLobby,
				scoutProgress: lobbyIntel.scoutProgress,
				onScoutLobby: triggerScout,
				onClose: onDismiss
			)
		case .liveGame:
			DeskStatusBar(
				isPregame: false,
				keepScreenAwake: $keepScreenAwake,
				isScouting: lobbyIntel.isScoutingLobby,
				scoutProgress: lobbyIntel.scoutProgress,
				onScoutLobby: triggerScout,
				onClose: onDismiss
			)
		case nil:
			HStack {
				ProgressView()
					.tint(.white)
				Spacer()
				Button(action: onDismiss) {
					Image(systemName: "xmark")
						.font(.caption.weight(.bold))
						.foregroundStyle(.white)
						.frame(width: 28, height: 28)
						.background(Color.white.opacity(Double(0.14)), in: Circle())
				}
				.buttonStyle(.plain)
			}
		}
	}

	@ViewBuilder
	private func heroCard(isCompactHeight: Bool) -> some View {
		switch details {
		case .pregame(let pregame, _):
			DeskPregameHero(
				pregameInfo: pregame,
				ownAgentID: ownAgentID,
				isCompactHeight: isCompactHeight
			)
		case .liveGame(let game):
			DeskMatchScoreHero(
				gameInfo: game,
				ownAgentID: ownAgentID,
				xmppPresence: xmppPresence,
				isCompactHeight: isCompactHeight
			)
		case nil:
			RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
				.fill(Color.white.opacity(Double(0.06)))
				.frame(height: 140)
				.overlay { ProgressView().tint(.white) }
		}
	}

	private var quickActionsCard: some View {
		DeskQuickActionsBar(
			mapLabel: resolvedLineupsMapName ?? String(localized: "Maps"),
			agentLabel: resolvedOwnAgentName,
			onOpenLineups: { isShowingLineups = true },
			onOpenLoadouts: { inspectedPlayer = InspectedPlayerSelection(id: userID) }
		)
	}

	@ViewBuilder
	private func rostersContent(sideBySide: Bool) -> some View {
		switch details {
		case .pregame(let pregame, _):
			VStack(alignment: .leading, spacing: 8) {
				teamHeader(title: "Allies", count: pregame.team.players.count, tint: .valorantBlue)
				ForEach(pregame.team.players) { player in
					DeskCompactPlayerRow(
						playerID: player.id,
						agentID: player.agentID,
						isSelf: player.id == userID,
						isLockedIn: player.isLockedIn,
						teamColor: .valorantBlue,
						partyGroup: lobbyIntel.partyGroup(for: player.id),
						overviewState: lobbyIntel.overviewState(for: player.id),
						tags: lobbyIntel.playerTags(for: player.id),
						onInspectLoadout: { inspectedPlayer = InspectedPlayerSelection(id: player.id) }
					)
				}
			}
		case .liveGame(let game):
			liveGameRosters(game: game, sideBySide: sideBySide)
		case nil:
			EmptyView()
		}
	}

	@ViewBuilder
	private func liveGameRosters(game: LiveGameInfo, sideBySide: Bool) -> some View {
		if let ownPlayer = game.players.firstElement(withID: userID) {
			let teams = Dictionary(grouping: game.players, by: \.teamID)
			let allies = teams[ownPlayer.teamID] ?? []
			let enemies = teams
				.filter { $0.key != ownPlayer.teamID }
				.sorted(on: \.key.description)
				.flatMap(\.value)
			let teamColors = Color.assignedTeamColors(
				for: [ownPlayer.teamID] + teams.keys.filter { $0 != ownPlayer.teamID },
				ownTeamID: ownPlayer.teamID
			)

			if sideBySide && !enemies.isEmpty {
				VStack(alignment: .leading, spacing: 8) {
					ReconSegmentedBar(
						options: DeskRosterFilter.allCases,
						selection: $rosterFilter,
						label: { filter in
							switch filter {
							case .enemies: return String(localized: "Enemies (\(enemies.count))")
							case .allies: return String(localized: "Allies (\(allies.count))")
							case .all: return String(localized: "All (\(allies.count + enemies.count))")
							}
						},
						badgeDotColor: { filter in
							switch filter {
							case .enemies: return .valorantRed
							case .allies: return .valorantBlue
							case .all: return nil
							}
						}
					)

					switch rosterFilter {
					case .enemies:
						teamListColumn(title: "Enemies", players: enemies, tint: .valorantRed, teamColors: teamColors, isCompact: false, showHeader: false)
					case .allies:
						teamListColumn(title: "Allies", players: allies, tint: .valorantBlue, teamColors: teamColors, isCompact: false, showHeader: false)
					case .all:
						VStack(alignment: .leading, spacing: 10) {
							teamListColumn(title: "Enemies", players: enemies, tint: .valorantRed, teamColors: teamColors, isCompact: false)
							teamListColumn(title: "Allies", players: allies, tint: .valorantBlue, teamColors: teamColors, isCompact: false)
						}
					}
				}
			} else {
				VStack(alignment: .leading, spacing: 10) {
					teamListColumn(title: "Allies", players: allies, tint: .valorantBlue, teamColors: teamColors, isCompact: false)
					if !enemies.isEmpty {
						teamListColumn(title: "Enemies", players: enemies, tint: .valorantRed, teamColors: teamColors, isCompact: false)
					}
				}
			}
		}
	}

	private func teamListColumn(
		title: LocalizedStringKey,
		players: [LiveGameInfo.PlayerInfo],
		tint: Color,
		teamColors: [Team.ID: Color],
		isCompact: Bool,
		showHeader: Bool = true
	) -> some View {
		VStack(alignment: .leading, spacing: 6) {
			if showHeader {
				teamHeader(title: title, count: players.count, tint: tint)
			}
			ForEach(Array(players.enumerated()), id: \.element.id) { index, player in
				DeskCompactPlayerRow(
					playerID: player.id,
					agentID: player.agentID,
					isSelf: player.id == userID,
					teamColor: teamColors[player.teamID] ?? tint,
					isOVariant: index % 2 == 0,
					teamID: player.teamID,
					partyGroup: lobbyIntel.partyGroup(for: player.id),
					overviewState: lobbyIntel.overviewState(for: player.id),
					tags: lobbyIntel.playerTags(for: player.id),
					isCompact: isCompact,
					onInspectLoadout: { inspectedPlayer = InspectedPlayerSelection(id: player.id) }
				)
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}

	private func teamHeader(title: LocalizedStringKey, count: Int, tint: Color) -> some View {
		HStack(spacing: 6) {
			Circle()
				.fill(tint)
				.frame(width: 7, height: 7)
			Text(title)
				.font(.system(size: 11, weight: .black))
				.textCase(.uppercase)
				.tracking(0.8)
				.foregroundStyle(tint)
			Text("\(count)")
				.font(.caption2.weight(.bold).monospacedDigit())
				.foregroundStyle(.white.opacity(Double(0.5)))
			Spacer()
		}
		.padding(.horizontal, 2)
	}

	@ViewBuilder
	private func loadoutSheetContent(targetID: Player.ID) -> some View {
		switch details {
		case .liveGame(let game):
			if let ownPlayer = game.players.firstElement(withID: userID) {
				LiveLoadoutInspectorSheet(
					gameInfo: game,
					ownPlayer: ownPlayer,
					selectedPlayerID: targetID,
					lobbyIntel: lobbyIntel
				)
			}
		case .pregame(let pregame, _):
			LiveLoadoutInspectorSheet(
				pregameInfo: pregame,
				ownPlayerID: userID,
				selectedPlayerID: targetID,
				lobbyIntel: lobbyIntel
			)
		case nil:
			EmptyView()
		}
	}

	private var ownAgentID: Agent.ID? {
		switch details {
		case .pregame(let pregame, _):
			return pregame.team.players.firstElement(withID: userID)?.agentID
		case .liveGame(let game):
			return game.players.firstElement(withID: userID)?.agentID
		case nil:
			return nil
		}
	}

	private var resolvedOwnAgentName: String? {
		guard let ownAgentID else { return nil }
		return assets?.agents[ownAgentID]?.displayName
	}

	private var resolvedLineupsMapName: String? {
		let mapID: MapID?
		switch details {
		case .pregame(let pregame, _):
			mapID = pregame.mapID
		case .liveGame(let game):
			mapID = game.mapID
		case nil:
			mapID = nil
		}
		guard let mapID else { return nil }
		let raw = assets?.maps[mapID]?.displayName
		return LineupsManager.canonicalTricksMapName(for: raw) ?? raw
	}

	private var resolvedInitialLineupSide: LineupSide {
		guard case .pregame(let pregame, _) = details else { return .all }
		switch pregame.team.id.rawID.lowercased() {
		case "red": return .attack
		case "blue": return .defense
		default: return .all
		}
	}

	private func triggerScout() {
		let ids: [Player.ID]
		let levels: [Player.ID: Int]
		switch details {
		case .pregame(let pregame, _):
			ids = pregame.team.players.map(\.id)
			levels = Dictionary(uniqueKeysWithValues: pregame.team.players.map { ($0.id, $0.identity.accountLevel) })
		case .liveGame(let game):
			ids = game.players.map(\.id)
			levels = Dictionary(uniqueKeysWithValues: game.players.map { ($0.id, $0.identity.accountLevel) })
		case nil:
			return
		}
		let assetsSnapshot = assets
		Task {
			await load { client in
				await lobbyIntel.scoutLobby(
					playerIDs: ids,
					accountLevels: levels,
					assets: assetsSnapshot,
					using: client,
					force: true
				)
			}
		}
	}

	private func setIdleTimerDisabled(_ disabled: Bool) {
		#if os(iOS)
		if !RuntimeEnvironment.isWidgetExtension {
			UIApplication.shared.isIdleTimerDisabled = disabled
		}
		#endif
	}
}

private struct DeskLineupsSheet: View {
	let mapName: String?
	let agentName: String?
	let initialSide: LineupSide

	@Environment(\.dismiss) private var dismiss

	var body: some View {
		NavigationStack {
			LineupsView(
				initialMapName: mapName,
				initialAgentName: agentName,
				initialSide: initialSide,
				initialViewMode: .map
			)
			.toolbar {
				ToolbarItem(placement: .topBarLeading) {
					Button("Done") { dismiss() }
						.fontWeight(.semibold)
				}
			}
		}
		.preferredColorScheme(.dark)
	}
}
