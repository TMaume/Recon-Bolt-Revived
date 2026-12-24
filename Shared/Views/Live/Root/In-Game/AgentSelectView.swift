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
	
	@State var hasEnded = false
	@State private var expandedPlayerIDs: Set<Player.ID> = []
	@State private var inspectedPlayer: InspectedPlayerSelection?
	@State private var historyIndex = DraftAgentHistoryIndex.empty
	@State private var draftCompStatus: TeamCompStatus?
	@State private var draftRecommendations: [DraftRecommendation] = []
	
	@Environment(\.valorantLoad) private var load
	@Environment(\.assets) private var assets
	@Environment(\.dismiss) private var dismiss
	@Environment(\.scenePhase) private var scenePhase
	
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
		let ownPlayer = pregameInfo.team.players.firstElement(withID: userID)
		let draftKey = DraftComputeKey(
			mapID: pregameInfo.mapID,
			teammateAgents: teammateAgentIDs,
			takenAgents: takenAgentIDs,
			ownedCount: inventory.agents.count,
			historyCount: historyIndex.totalMatchesAnalyzed,
			assetsVersion: assets?.version
		)
		
		ScrollView {
			VStack(spacing: 0) {
				hero
				
				VStack {
					VStack(spacing: 10) {
						let allyIDs = pregameInfo.team.players.map(\.id)
						let enemyIDs = lobbyIntel.pregameEnemyIDs
						let allLobbyIDs = allyIDs + enemyIDs
						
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
						
						ForEach(pregameInfo.team.players) { player in
							PlayerView(
								player: player,
								userID: userID,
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
						
						if !enemyIDs.isEmpty {
							VStack(alignment: .leading, spacing: 8) {
								HStack(spacing: 6) {
									Text("Enemy Team")
										.font(.caption.weight(.semibold))
										.foregroundStyle(Color.valorantRed)
										.textCase(.uppercase)
									Spacer()
									Text("\(pregameInfo.enemyTeamLockCount)/\(pregameInfo.enemyTeamSize) Locked")
										.font(.caption2.weight(.medium))
										.foregroundStyle(.secondary)
										.monospacedDigit()
								}
								.padding(.horizontal, 4)
								.padding(.top, 6)
								
								ForEach(enemyIDs, id: \.self) { enemyID in
									EnemyPlayerView(
										playerID: enemyID,
										partyGroup: lobbyIntel.partyGroup(for: enemyID),
										overviewState: lobbyIntel.overviewState(for: enemyID),
										tags: lobbyIntel.playerTags(for: enemyID),
										threatLevel: lobbyIntel.playerThreat(for: enemyID),
										isExpanded: expandedPlayerIDs.contains(enemyID),
										onToggleExpand: {
											withAnimation(.easeInOut(duration: Double(0.2))) {
												if expandedPlayerIDs.contains(enemyID) {
													expandedPlayerIDs.remove(enemyID)
												} else {
													expandedPlayerIDs.insert(enemyID)
												}
											}
										},
										onLoadOverview: { force in
											withAnimation(.easeInOut(duration: Double(0.2))) {
												_ = expandedPlayerIDs.insert(enemyID)
											}
											let levels = accountLevelsByPlayer
											let assetsSnapshot = assets
											Task {
												await load { client in
													await lobbyIntel.loadOverview(for: enemyID, using: client, force: force)
													lobbyIntel.recomputeTagsBatch(
														for: [enemyID],
														accountLevels: levels,
														assets: assetsSnapshot
													)
												}
											}
										},
										onInspectLoadout: {
											inspectedPlayer = InspectedPlayerSelection(id: enemyID)
										}
									)
								}
							}
						}
					}
					.padding()
					
					if let draftCompStatus {
						DraftCoachCardView(
							mapID: pregameInfo.mapID,
							compStatus: draftCompStatus,
							recommendations: draftRecommendations,
							isLockedIn: ownPlayer?.isLockedIn == true,
							isAgentSelectActive: pregameInfo.state == .agentSelectActive
						) { agentID in
							Task {
								await load { client in
									pregameInfo = try await client.pickAgent(agentID, in: pregameInfo.id)
								}
							}
						}
						.padding(.horizontal)
						.padding(.bottom, 8)
					}
					
					Divider()
					
					HStack {
						lockInIndicators(
							count: pregameInfo.team.players.count,
							lockCount: pregameInfo.team.players.filter(\.isLockedIn).count,
							shouldReverse: false
						)
						.foregroundColor(.valorantBlue)
						
						Spacer()
						
						lockInIndicators(
							count: pregameInfo.enemyTeamSize,
							lockCount: pregameInfo.enemyTeamLockCount,
							shouldReverse: true
						)
						.foregroundColor(.valorantRed)
					}
					.padding()
					
					Divider()
					
					AgentPickerView(
						pregameInfo: $pregameInfo,
						userID: userID,
						inventory: inventory
					) {
						hasEnded = true
						if let onPregameEnded {
							onPregameEnded()
						} else {
							dismiss()
						}
					}
				}
			}
			.frame(minWidth: 0, maxWidth: .infinity)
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
		.onChange(of: "\(pregameActivityKey)|\(pregameInfo.nanosecondsRemainingInPhase)") { _ in
			onPregameUpdated?(pregameInfo)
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
	
	@ViewBuilder
	private func lockInIndicators(count: Int, lockCount: Int, shouldReverse: Bool) -> some View {
		HStack {
			let indices = Array(0..<count)
			ForEach(shouldReverse ? indices.reversed() : indices, id: \.self) { index in
				if index < lockCount {
					Image(systemName: "lock")
				} else {
					Image(systemName: "lock.open")
						.foregroundStyle(.secondary)
				}
			}
		}
		.symbolVariant(.fill)
	}
	
	private let heroHeight: CGFloat = 176
	
	@ViewBuilder
	private var hero: some View {
		ZStack {
			Color.clear
				.frame(height: heroHeight)
				.frame(maxWidth: .infinity)
				.overlay {
					MapImage.splash(pregameInfo.mapID)
						.aspectRatio(contentMode: .fill)
				}
				.clipped()
				.overlay {
					LinearGradient(
						colors: [Color.black.opacity(Double(0.28)), Color.black.opacity(Double(0.10))],
						startPoint: .bottom,
						endPoint: .top
					)
				}
				.overlay(MapImage.Label(mapID: pregameInfo.mapID).padding(6))
			
			infoBox
		}
		.frame(minWidth: 0, maxWidth: .infinity)
	}
	
	@ViewBuilder
	private var infoBox: some View {
		VStack(spacing: 8) {
			if let queueID = pregameInfo.queueID {
				QueueLabel(queue: queueID)
					.font(.subheadline.weight(.medium))
					.foregroundStyle(.secondary)
			}
			
			Group {
				if pregameInfo.state == .provisioned {
					Text("Game Started", comment: "Agent Select header: shown when timer reaches zero")
				} else {
					let remainingSeconds = Int(pregameInfo.timeRemainingInPhase.rounded())
					Label("\(remainingSeconds)", systemImage: "timer")
						.monospacedDigit()
				}
			}
			.font(.title2.weight(.bold))
			.foregroundStyle(.primary)
			
			pregameInfo.team.id.name
				.font(.subheadline.weight(.semibold))
				.foregroundStyle(pregameInfo.team.id.color ?? .primary)
		}
		.padding(.horizontal, 18)
		.padding(.vertical, 12)
		.background(.regularMaterial, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
		.overlay(
			RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous)
				.strokeBorder(.primary.opacity(Double(0.12)), lineWidth: 0.75)
		)
		.shadow(color: .black.opacity(Double(0.16)), radius: 10, y: 4)
		.padding()
		.frame(minHeight: heroHeight)
	}
	
	struct PlayerView: View {
		let player: LivePregameInfo.PlayerInfo
		let userID: User.ID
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
			player: LivePregameInfo.PlayerInfo,
			userID: User.ID,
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
			self.userID = userID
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
		
		private let iconSize = 44.0
		
		var body: some View {
			let relativeColor = player.id == userID ? Color.valorantSelf : .valorantBlue
			
			HStack(spacing: 0) {
				if let partyGroup {
					Rectangle()
						.fill(LiveLobbyPartyPalette.color(for: partyGroup.colorIndex))
						.frame(width: 4)
				}
				
				VStack(alignment: .leading, spacing: 8) {
					HStack(spacing: 10) {
						icon
						
						VStack(alignment: .leading, spacing: 3) {
							playerIdentityLabel
							agentStatusLabel
						}
						.frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
						.layoutPriority(1)
						
						RankInfoView(summary: summary, size: 40)
					}
					.contentShape(Rectangle())
					.onTapGesture {
						onToggleExpand()
					}
					
					playerFooterBar
					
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
							.fontWeight(.light)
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
								.fontWeight(.light)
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

		@ViewBuilder
		private var agentStatusLabel: some View {
			if player.isLockedIn, let agentID = player.agentID {
				let agentName = assets?.agents[agentID]?.displayName
				UnwrappingView(
					value: agentName,
					placeholder: Text("Unknown Agent", comment: "placeholder")
				)
				.font(.caption.weight(.semibold))
				.lineLimit(1)
			} else if let agentID = player.agentID, let agentName = assets?.agents[agentID]?.displayName {
				Text("\(agentName) (Hover)")
					.font(.caption)
					.foregroundStyle(.secondary)
					.lineLimit(1)
			} else {
				Text("Picking…", comment: "Agent View: label for player who hasn't picked an agent yet")
					.font(.caption)
					.foregroundStyle(.secondary)
					.lineLimit(1)
			}
		}

		private var playerFooterBar: some View {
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
					if player.id != userID {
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
		
		@ViewBuilder
		var icon: some View {
			let isLockedIn = player.isLockedIn
			
			agentImage
				.frame(width: iconSize, height: iconSize)
				.mask(Circle())
				.background {
					Circle()
						.fill(.tint)
						.opacity(isLockedIn ? Double(0.5) : Double(0.25))
						.padding(1)
				}
				.padding(3)
				.background {
					Circle()
						.strokeBorder(.tint, lineWidth: isLockedIn ? 2 : 1)
						.opacity(isLockedIn ? 1 : Double(0.75))
						.padding(isLockedIn ? 0 : 1)
				}
		}
		
		@ViewBuilder
		var agentImage: some View {
			if let agentID = player.agentID {
				AgentImage.icon(agentID, outlineRadius: 1.5)
			} else {
				Image(systemName: "questionmark")
					.font(.system(size: iconSize / 2, weight: .bold))
					.foregroundColor(.white)
					.opacity(Double(0.25))
					.blendMode(.plusLighter)
			}
		}
	}
	
	struct EnemyPlayerView: View {
		let playerID: Player.ID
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
		@Environment(\.shouldAnonymize) private var shouldAnonymize
		@Environment(\.colorScheme) private var colorScheme
		
		init(
			playerID: Player.ID,
			partyGroup: LiveLobbyIntelligence.PartyGroup? = nil,
			overviewState: LiveLobbyIntelligence.OverviewLoadState = .idle,
			tags: [LobbyPlayerTag] = [],
			threatLevel: LobbyThreatLevel? = nil,
			isExpanded: Bool = false,
			onToggleExpand: @escaping () -> Void = {},
			onLoadOverview: @escaping (_ force: Bool) -> Void = { _ in },
			onInspectLoadout: @escaping () -> Void = {}
		) {
			self.playerID = playerID
			self.partyGroup = partyGroup
			self.overviewState = overviewState
			self.tags = tags
			self.threatLevel = threatLevel
			self.isExpanded = isExpanded
			self.onToggleExpand = onToggleExpand
			self.onLoadOverview = onLoadOverview
			self.onInspectLoadout = onInspectLoadout
			self._playerUser = .init(id: playerID)
			self._summary = .init(id: playerID)
		}
		
		private let iconSize = 44.0
		
		var body: some View {
			HStack(spacing: 0) {
				if let partyGroup {
					Rectangle()
						.fill(LiveLobbyPartyPalette.color(for: partyGroup.colorIndex))
						.frame(width: 4)
				}
				
				VStack(alignment: .leading, spacing: 8) {
					HStack(spacing: 10) {
						Image(systemName: "questionmark")
							.font(.system(size: iconSize / 2, weight: .bold))
							.foregroundColor(.white)
							.opacity(Double(0.35))
							.frame(width: iconSize, height: iconSize)
							.background {
								Circle()
									.fill(Color.valorantRed.opacity(Double(0.25)))
									.padding(1)
							}
							.padding(3)
							.background {
								Circle()
									.strokeBorder(Color.valorantRed.opacity(Double(0.75)), lineWidth: 1)
									.padding(1)
							}
						
						VStack(alignment: .leading, spacing: 3) {
							if !shouldAnonymize(playerID), let playerUser {
								if AppSettings.isStreamerModeEnabled {
									HStack(spacing: 4) {
										Text(verbatim: "•••••")
											.font(.subheadline.weight(.semibold))
											.lineLimit(1)
										Text(verbatim: "#••••")
											.font(.caption)
											.fontWeight(.light)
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
												.fontWeight(.light)
												.foregroundStyle(.secondary)
												.lineLimit(1)
												.fixedSize(horizontal: true, vertical: false)
										}
									}
								}
							} else {
								Text("Loading…")
									.font(.subheadline.weight(.medium))
									.foregroundStyle(.secondary)
									.lineLimit(1)
							}
							
							Text("Selecting…")
								.font(.caption)
								.foregroundStyle(.secondary)
								.lineLimit(1)
						}
						.frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
						.layoutPriority(1)
						
						RankInfoView(summary: summary, size: 40)
					}
					.contentShape(Rectangle())
					.onTapGesture {
						onToggleExpand()
					}
					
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
							TransparentNavigationLink {
								MatchListView(userID: playerID)
							} label: {
								Image(systemName: "person.crop.circle.fill")
									.font(.subheadline)
									.padding(4)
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
					
					if isExpanded {
						LiveLobbyPlayerDrawer(
							playerID: playerID,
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
			.accentColor(.valorantRed)
			.withLocalData($playerUser, id: playerID)
			.withLocalData($summary, id: playerID, shouldAutoUpdate: true)
		}
	}
}

#if DEBUG
struct AgentSelectView_Previews: PreviewProvider {
	static var previews: some View {
		AgentSelectView(
			userID: PreviewData.userID,
			inventory: PreviewData.inventory,
			pregameInfo: PreviewData.pregameInfo,
			lobbyIntel: LiveLobbyIntelligence()
		)
		.navigationTitle("Agent Select")
		.withToolbar(allowLargeTitles: false)
	}
}
#endif
