import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct AgentSelectView: View {
	let userID: User.ID
	let inventory: Inventory
	@State var pregameInfo: LivePregameInfo
	@ObservedObject var lobbyIntel: LiveLobbyIntelligence
	var onOpenDeskMode: (() -> Void)? = nil
	var onPregameUpdated: ((LivePregameInfo) -> Void)? = nil
	var onPregameEnded: (() -> Void)? = nil
	
	private enum AgentSelectTab: String, CaseIterable, Identifiable {
		case pick = "Pick Agent"
		case lobby = "Lobby Intel"
		var id: String { rawValue }
		var localizedTitle: String {
			switch self {
			case .pick: return String(localized: "Pick Agent")
			case .lobby: return String(localized: "Lobby Intel")
			}
		}
		var symbol: String {
			switch self {
			case .pick: return "square.grid.2x2.fill"
			case .lobby: return "person.2.fill"
			}
		}
	}
	
	private struct InspectedPlayerSelection: Identifiable {
		let id: Player.ID
	}
	
	private struct DraftComputeKey: Equatable {
		var mapID: MapID
		var teammateAgents: [Agent.ID]
		var takenAgents: Set<Agent.ID>
		var ownedCount: Int
		var historyCount: Int
		var assetsVersion: AssetVersion?
	}
	
	private struct AgentCacheKey: Equatable {
		var assetsVersion: AssetVersion?
		var ownedCount: Int
	}
	
	@State private var activeTab: AgentSelectTab = .pick
	@State private var selectedRole: ValorantRoleKind?
	@State private var hasEnded = false
	@State private var isConfirmingDodge = false
	@State private var isDodging = false
	@State private var isLocking = false
	@State private var expandedPlayerIDs: Set<Player.ID> = []
	@State private var inspectedPlayer: InspectedPlayerSelection?
	@State private var historyIndex = DraftAgentHistoryIndex.empty
	@State private var draftCompStatus: TeamCompStatus?
	@State private var draftRecommendations: [DraftRecommendation] = []
	@State private var cachedAllAgents: [AgentInfo] = []
	@State private var cachedAgentsByRole: [ValorantRoleKind: [AgentInfo]] = [:]
	@State private var lastReportedActivityKey = ""
	
	@Environment(\.valorantLoad) private var load
	@Environment(\.assets) private var assets
	@Environment(\.dismiss) private var dismiss
	@Environment(\.scenePhase) private var scenePhase
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	private var ownPlayer: LivePregameInfo.PlayerInfo? {
		pregameInfo.team.players.firstElement(withID: userID)
	}
	
	private var pregameActivityKey: String {
		let teamKey = pregameInfo.team.players
			.map { "\($0.agentID?.rawID.description ?? ""):\($0.isLockedIn)" }
			.joined(separator: ",")
		return "\(pregameInfo.id.rawID)|\(pregameInfo.state.rawValue)|\(pregameInfo.enemyTeamLockCount)|\(teamKey)"
	}
	
	private var teammateAgentIDs: [Agent.ID] {
		pregameInfo.team.players
			.filter { $0.id != userID }
			.compactMap(\.agentID)
	}
	
	private var takenAgentIDs: Set<Agent.ID> {
		let isVotingBased = assets?.gameModes[pregameInfo.modeID]?.gameRuleOverride(for: .majorityVoteAgents) == true
		guard !isVotingBased else { return [] }
		return Set(
			pregameInfo.team.players
				.filter { $0.isLockedIn && $0.id != userID }
				.compactMap(\.agentID)
		)
	}
	
	private var accountLevelsByPlayer: [Player.ID: Int] {
		Dictionary(uniqueKeysWithValues: pregameInfo.team.players.map { ($0.id, $0.identity.accountLevel) })
	}
	
	var body: some View {
		let draftKey = DraftComputeKey(
			mapID: pregameInfo.mapID,
			teammateAgents: teammateAgentIDs,
			takenAgents: takenAgentIDs,
			ownedCount: inventory.agents.count,
			historyCount: historyIndex.totalMatchesAnalyzed,
			assetsVersion: assets?.version
		)
		let pickerState = AgentPickerState(
			selectedAgentID: ownPlayer?.agentID,
			isLockedIn: ownPlayer?.isLockedIn == true,
			takenAgentIDs: takenAgentIDs,
			isAgentSelectActive: pregameInfo.state == .agentSelectActive,
			ownedAgentIDs: inventory.agents,
			selectedRole: selectedRole
		)
		
		ScrollView {
			VStack(spacing: 14) {
				compactHero
				
				ReconSegmentedBar(
					options: AgentSelectTab.allCases,
					selection: $activeTab,
					label: \.localizedTitle,
					icon: \.symbol,
					badgeDotColor: { tab in
						if tab == .lobby && !lobbyIntel.pregameEnemyIDs.isEmpty {
							return .valorantRed
						}
						return nil
					}
				)
				
				switch activeTab {
				case .pick:
					pickAgentTab(pickerState: pickerState)
				case .lobby:
					lobbyIntelTab
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.safeAreaInset(edge: .bottom) {
			if activeTab == .pick {
				actionDock
			}
		}
		.disabled(hasEnded)
		.navigationTitle("Agent Select")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItemGroup(placement: .topBarTrailing) {
				if let onOpenDeskMode {
					Button(action: onOpenDeskMode) {
						Label("Desk Mode", systemImage: "display")
					}
				}
				if pregameInfo.team.players.contains(where: { $0.id == userID }) {
					Button {
						inspectedPlayer = InspectedPlayerSelection(id: userID)
					} label: {
						Label("Loadouts", systemImage: "square.grid.2x2")
					}
				}
			}
		}
		.sheet(item: $inspectedPlayer) { selection in
			LiveLoadoutInspectorSheet(
				pregameInfo: pregameInfo,
				ownPlayerID: userID,
				selectedPlayerID: selection.id,
				lobbyIntel: lobbyIntel
			)
		}
		.confirmationDialog("Dodge Match?", isPresented: $isConfirmingDodge, titleVisibility: .visible) {
			Button("Dodge Match", role: .destructive) {
				dodgeMatch()
			}
		} message: {
			Text("Quitting during agent select may result in a queue penalty or RR loss.")
		}
		.task(id: AgentCacheKey(assetsVersion: assets?.version, ownedCount: inventory.agents.count)) {
			buildAgentCache()
		}
		.task(id: userID) {
			guard let matchList = await LocalDataProvider.shared.matchListManager.cachedObject(for: userID) else { return }
			let recentIDs = Array(matchList.matches.prefix(60).map(\.id))
			let cachedMatches = await LocalDataProvider.shared.matchDetailsManager.loadFromDiskOnly(for: recentIDs)
			let uid = userID
			let built = await Task.detached(priority: .userInitiated) {
				DraftAgentHistoryIndex.build(userID: uid, matches: cachedMatches)
			}.value
			guard !Task.isCancelled else { return }
			historyIndex = built
		}
		.task(id: draftKey) {
			let input = DraftCoachCalculator.Input(
				mapID: draftKey.mapID,
				teammateAgentIDs: draftKey.teammateAgents,
				takenAgentIDs: draftKey.takenAgents,
				ownedAgentIDs: inventory.agents,
				history: historyIndex,
				assets: assets
			)
			let computed = await Task.detached(priority: .userInitiated) {
				(
					DraftCoachCalculator.analyzeTeamComp(agentIDs: input.teammateAgentIDs, assets: input.assets),
					DraftCoachCalculator.recommendPicks(input: input)
				)
			}.value
			guard !Task.isCancelled else { return }
			draftCompStatus = computed.0
			draftRecommendations = computed.1
		}
		.task(id: pregameActivityKey) {
			if lastReportedActivityKey != pregameActivityKey {
				lastReportedActivityKey = pregameActivityKey
				onPregameUpdated?(pregameInfo)
			}
			let accountName = LocalDataProvider.shared.userManager.loadedObject(for: userID)?.gameName
			LiveMatchActivityManager.shared.updateFromPregame(
				pregameInfo,
				userID: userID,
				assets: assets,
				accountName: accountName
			)
		}
		.onChange(of: pregameInfo.state) { newState in
			if newState == .provisioned {
				onPregameEnded?()
			}
		}
		.task(id: scenePhase) {
			if pregameInfo.state == .provisioned {
				onPregameEnded?()
				return
			}
			guard scenePhase == .active, !hasEnded else { return }
			while !Task.isCancelled, !hasEnded, pregameInfo.state != .provisioned {
				let hadError = await refresh()
				if pregameInfo.state == .provisioned {
					onPregameEnded?()
					break
				}
				guard !Task.isCancelled, !hasEnded else { break }
				let interval: TimeInterval = hadError
					? Double(5.0)
					: (pregameInfo.timeRemainingInPhase <= Double(15) ? Double(1.5) : Double(2.5))
				do {
					try await Task.sleep(for: .seconds(interval), tolerance: .milliseconds(250))
				} catch {
					break
				}
			}
		}
	}
	
	// MARK: - Subviews
	
	private var compactHero: some View {
		let mapName = assets?.maps[pregameInfo.mapID]?.displayName ?? String(localized: "Map")
		let allyLocked = pregameInfo.team.players.filter(\.isLockedIn).count
		return Color.clear
			.frame(height: 116)
			.frame(maxWidth: .infinity)
			.background {
				MapImage.splash(pregameInfo.mapID, bucket: .medium)
					.scaledToFill()
			}
			.overlay {
				LinearGradient(
					colors: [.black.opacity(Double(0.55)), .black.opacity(Double(0.32)), .black.opacity(Double(0.84))],
					startPoint: .top,
					endPoint: .bottom
				)
			}
			.overlay {
				VStack(spacing: 0) {
					HStack(alignment: .top) {
						VStack(alignment: .leading, spacing: 2) {
							Text(mapName)
								.font(.title3.weight(.heavy))
								.foregroundStyle(.white)
							HStack(spacing: 6) {
								if let queueID = pregameInfo.queueID {
									QueueLabel(queue: queueID)
								}
								Text("·")
								pregameInfo.team.id.name
							}
							.font(.caption.weight(.semibold))
							.foregroundStyle(.white.opacity(Double(0.82)))
						}
						Spacer()
						PregameCountdownBadge(
							nanosecondsRemainingInPhase: pregameInfo.nanosecondsRemainingInPhase,
							isProvisioned: pregameInfo.state == .provisioned
						)
					}
					
					Spacer()
					
					HStack {
						lockDots(count: pregameInfo.team.players.count, locked: allyLocked, tint: .valorantBlue, reverse: false)
						Spacer()
						lockDots(count: pregameInfo.enemyTeamSize, locked: pregameInfo.enemyTeamLockCount, tint: .valorantRed, reverse: true)
					}
				}
				.padding(14)
			}
			.clipShape(RoundedRectangle(cornerRadius: AppRadius.hero, style: .continuous))
			.cardStroke(AppRadius.hero, colorScheme: colorScheme)
	}
	
	private func lockDots(count: Int, locked: Int, tint: Color, reverse: Bool) -> some View {
		let indices = reverse ? Array((0..<count).reversed()) : Array(0..<count)
		return HStack(spacing: 5) {
			ForEach(indices, id: \.self) { index in
				Circle()
					.fill(index < locked ? tint : Color.white.opacity(Double(0.28)))
					.frame(width: 8, height: 8)
					.overlay {
						Circle().strokeBorder(.white.opacity(Double(0.35)), lineWidth: 0.5)
					}
			}
		}
	}
	
	private func pickAgentTab(pickerState: AgentPickerState) -> some View {
		VStack(spacing: 14) {
			AgentPickerView(
				state: pickerState,
				agentsByRole: cachedAgentsByRole,
				allOrderedAgents: cachedAllAgents,
				onSelectRole: { selectedRole = $0 },
				onPickAgent: { pickAgent($0) },
				onPickRandom: { pickRandomAgent() }
			)
			.equatable()
			
			if let draftCompStatus {
				DraftCoachCardView(
					mapID: pregameInfo.mapID,
					compStatus: draftCompStatus,
					recommendations: draftRecommendations,
					isLockedIn: ownPlayer?.isLockedIn == true,
					isAgentSelectActive: pregameInfo.state == .agentSelectActive
				) { agentID in
					pickAgent(agentID)
				}
			}
		}
	}
	
	private var lobbyIntelTab: some View {
		let allyIDs = pregameInfo.team.players.map(\.id)
		let enemyIDs = lobbyIntel.pregameEnemyIDs
		let allLobbyIDs = allyIDs + enemyIDs
		return VStack(alignment: .leading, spacing: 12) {
			LobbyScoutHeaderCard(
				lobbyIntel: lobbyIntel,
				playerIDs: allLobbyIDs,
				enemyIDs: enemyIDs,
				allyIDs: allyIDs,
				accountLevels: accountLevelsByPlayer
			) { force in
				let ids = allLobbyIDs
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
			
			ReconSectionHeader("Your Team", systemImage: "shield.fill", tint: .valorantBlue)
			
			ForEach(pregameInfo.team.players) { player in
				let model = LiveLobbyPlayerRowModel(
					id: player.id,
					teamColor: .valorantBlue,
					isSelf: player.id == userID,
					isAlly: true,
					isUnknownEnemy: false,
					agentID: player.agentID,
					isOVariant: true,
					isLockedIn: player.isLockedIn,
					isPregame: true,
					isIncognito: player.identity.isIncognito,
					accountLevel: player.identity.accountLevel,
					cardID: player.identity.cardID,
					partyGroup: lobbyIntel.partyGroup(for: player.id),
					overviewState: lobbyIntel.overviewState(for: player.id),
					tags: lobbyIntel.playerTags(for: player.id),
					threatLevel: lobbyIntel.playerThreat(for: player.id),
					isExpanded: expandedPlayerIDs.contains(player.id)
				)
				LiveLobbyPlayerRowCard(
					model: model,
					onToggleExpand: { toggleExpanded(player.id) },
					onLoadOverview: { force in loadOverview(for: player.id, force: force) },
					onInspectLoadout: { inspectedPlayer = InspectedPlayerSelection(id: player.id) }
				)
				.equatable()
			}
			
			if !enemyIDs.isEmpty {
				ReconSectionHeader("Enemy Team", systemImage: "flame.fill", tint: .valorantRed) {
					Text("\(pregameInfo.enemyTeamLockCount)/\(pregameInfo.enemyTeamSize) Locked")
						.font(.caption2.weight(.semibold).monospacedDigit())
						.foregroundStyle(.secondary)
				}
				.padding(.top, 4)
				
				ForEach(enemyIDs, id: \.self) { enemyID in
					let model = LiveLobbyPlayerRowModel(
						id: enemyID,
						teamColor: .valorantRed,
						isSelf: false,
						isAlly: false,
						isUnknownEnemy: true,
						agentID: nil,
						isOVariant: false,
						isLockedIn: false,
						isPregame: true,
						isIncognito: false,
						accountLevel: 0,
						cardID: nil,
						partyGroup: lobbyIntel.partyGroup(for: enemyID),
						overviewState: lobbyIntel.overviewState(for: enemyID),
						tags: lobbyIntel.playerTags(for: enemyID),
						threatLevel: lobbyIntel.playerThreat(for: enemyID),
						isExpanded: expandedPlayerIDs.contains(enemyID)
					)
					LiveLobbyPlayerRowCard(
						model: model,
						onToggleExpand: { toggleExpanded(enemyID) },
						onLoadOverview: { force in loadOverview(for: enemyID, force: force) },
						onInspectLoadout: { inspectedPlayer = InspectedPlayerSelection(id: enemyID) }
					)
					.equatable()
				}
			}
		}
	}
	
	private var actionDock: some View {
		let selectedID = ownPlayer?.agentID
		let isLocked = ownPlayer?.isLockedIn == true
		let isTaken = selectedID.map { takenAgentIDs.contains($0) } ?? false
		let canLock = selectedID != nil && !isTaken && !isLocked && pregameInfo.state == .agentSelectActive && !isLocking
		let selectedName = selectedID.flatMap { assets?.agents[$0]?.displayName }
		
		return HStack(spacing: 10) {
			Button(role: .destructive) {
				isConfirmingDodge = true
			} label: {
				Group {
					if isDodging {
						ProgressView().controlSize(.small)
					} else {
						Image(systemName: "rectangle.portrait.and.arrow.right")
							.font(.subheadline.weight(.bold))
					}
				}
				.foregroundStyle(Color.valorantRed)
				.frame(width: 44, height: 44)
				.background(Color.valorantRed.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
			}
			.buttonStyle(.reconCardPress)
			.disabled(isDodging)
			.accessibilityLabel("Dodge match")
			
			Button {
				guard let selectedID else { return }
				lockAgent(selectedID)
			} label: {
				HStack(spacing: 8) {
					if isLocking {
						ProgressView().tint(.white).controlSize(.small)
					} else if let selectedID {
						AgentImage.icon(selectedID, outlineRadius: 0)
							.frame(width: 26, height: 26)
							.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
					}
					Text(
						isLocked
							? String(localized: "Locked In")
							: (selectedName.map { String(localized: "Lock In \($0)") } ?? String(localized: "Select an Agent"))
					)
					.font(.subheadline.weight(.bold))
					.lineLimit(1)
				}
				.foregroundStyle(.white)
				.frame(maxWidth: .infinity)
				.frame(height: 44)
				.background(
					isLocked ? Color.valorantPositive : (canLock ? appAccent : Color.secondary.opacity(Double(0.35))),
					in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
				)
			}
			.buttonStyle(.reconCardPress)
			.disabled(!canLock)
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 10)
		.background(.ultraThinMaterial)
		.overlay(alignment: .top) {
			Divider().opacity(Double(0.28))
		}
	}
	
	// MARK: - Actions
	
	private func buildAgentCache() {
		guard let values = assets?.agents.values else {
			cachedAllAgents = []
			cachedAgentsByRole = [:]
			return
		}
		let owned = inventory.agents
		let sorted = values
			.filter(\.isPlayableCharacter)
			.sorted(on: \.displayName)
			.movingToFront { owned.contains($0.id) }
		var byRole: [ValorantRoleKind: [AgentInfo]] = [:]
		for agent in sorted {
			if let kind = ValorantRoleKind.from(role: agent.role) {
				byRole[kind, default: []].append(agent)
			}
		}
		cachedAllAgents = sorted
		cachedAgentsByRole = byRole
	}
	
	private func toggleExpanded(_ playerID: Player.ID) {
		withAnimation(.easeInOut(duration: Double(0.2))) {
			if expandedPlayerIDs.contains(playerID) {
				expandedPlayerIDs.remove(playerID)
			} else {
				expandedPlayerIDs.insert(playerID)
			}
		}
	}
	
	private func loadOverview(for playerID: Player.ID, force: Bool) {
		withAnimation(.easeInOut(duration: Double(0.2))) {
			_ = expandedPlayerIDs.insert(playerID)
		}
		let levels = accountLevelsByPlayer
		let assetsSnapshot = assets
		Task {
			await load { client in
				await lobbyIntel.loadOverview(for: playerID, using: client, force: force)
				lobbyIntel.recomputeTagsBatch(
					for: [playerID],
					accountLevels: levels,
					assets: assetsSnapshot
				)
			}
		}
	}
	
	private func pickAgent(_ agentID: Agent.ID) {
		Task {
			await load { client in
				pregameInfo = try await client.pickAgent(agentID, in: pregameInfo.id)
			}
		}
	}
	
	private func pickRandomAgent() {
		guard let agentID = inventory.agents.subtracting(takenAgentIDs).randomElement() else { return }
		pickAgent(agentID)
	}
	
	private func lockAgent(_ agentID: Agent.ID) {
		isLocking = true
		Task {
			defer { isLocking = false }
			await load { client in
				pregameInfo = try await client.lockInAgent(agentID, in: pregameInfo.id)
			}
			ReviewManager.registerUsage(points: 10)
			ReviewManager.requestReviewIfAppropriate()
		}
	}
	
	private func dodgeMatch() {
		isDodging = true
		Task {
			defer { isDodging = false }
			await load { client in
				try await client.quitPregameMatch(pregameInfo.id)
				hasEnded = true
				if let onPregameEnded {
					onPregameEnded()
				} else {
					dismiss()
				}
			}
		}
	}
	
	func refresh() async -> Bool {
		var hadError = false
		await load {
			do {
				pregameInfo = try await $0.getLivePregameInfo(pregameInfo.id)
				if pregameInfo.state == .provisioned {
					onPregameEnded?()
				}
			} catch APIError.badResponseCode(404, _, _), APIError.resourceNotFound {
				hasEnded = true
				onPregameEnded?()
			} catch {
				hadError = true
				throw error
			}
		}
		return hadError
	}
}
