import SwiftUI
import ValorantAPI

struct AgentSelectView: View {
	let userID: User.ID
	let inventory: Inventory
	@State var pregameInfo: LivePregameInfo
	@ObservedObject var lobbyIntel: LiveLobbyIntelligence
	private struct InspectedPlayerSelection: Identifiable {
		let id: Player.ID
	}
	
	@State var hasEnded = false
	@State private var expandedPlayerIDs: Set<Player.ID> = []
	@State private var inspectedPlayer: InspectedPlayerSelection?
	
	@Environment(\.valorantLoad) private var load
	@Environment(\.dismiss) private var dismiss
	@Environment(\.scenePhase) private var scenePhase
	@Environment(\.assets) private var assets
	
	private var pregameActivityKey: String {
		let teamKey = pregameInfo.team.players
			.map { "\($0.agentID?.rawID.description ?? ""):\($0.isLockedIn)" }
			.joined(separator: ",")
		return "\(pregameInfo.id.rawID)|\(pregameInfo.state.rawValue)|\(pregameInfo.enemyTeamLockCount)|\(teamKey)"
	}
	
	var body: some View {
		ScrollView {
			VStack(spacing: 0) {
				hero
				
				VStack {
					VStack(spacing: 10) {
						if lobbyIntel.isDetectingParties {
							HStack(spacing: 6) {
								ProgressView()
									.controlSize(.mini)
								Text("Detecting queued parties...")
									.font(.caption2.weight(.medium))
									.foregroundStyle(.secondary)
								Spacer()
							}
							.padding(.horizontal, 4)
						}
						
						ForEach(pregameInfo.team.players) { player in
							PlayerView(
								player: player,
								userID: userID,
								partyGroup: lobbyIntel.partyGroup(for: player.id),
								overviewState: lobbyIntel.overviewState(for: player.id),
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
									Task {
										await load { client in
											await lobbyIntel.loadOverview(for: player.id, using: client, force: force)
										}
									}
								},
								onInspectLoadout: {
									inspectedPlayer = InspectedPlayerSelection(id: player.id)
								}
							)
						}
					}
					.padding()
					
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
						dismiss()
					}
				}
			}
		}
		.disabled(hasEnded)
		.navigationTitle("Agent Select")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			if pregameInfo.team.players.contains(where: { $0.id == userID }) {
				ToolbarItem(placement: .topBarTrailing) {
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
		.task(id: pregameActivityKey) {
			let accountName = LocalDataProvider.shared.userManager.loadedObject(for: userID)?.gameName
			LiveMatchActivityManager.shared.updateFromPregame(
				pregameInfo,
				userID: userID,
				assets: assets,
				accountName: accountName
			)
		}
		.task(id: scenePhase) {
			guard scenePhase == .active, !hasEnded, pregameInfo.state != .provisioned else { return }
			while !Task.isCancelled, !hasEnded, pregameInfo.state != .provisioned {
				let hadError = await refresh()
				guard !Task.isCancelled, !hasEnded, pregameInfo.state != .provisioned else { break }
				let interval: TimeInterval = hadError
					? 5.0
					: (pregameInfo.timeRemainingInPhase <= 15 ? 1.5 : 2.5)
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
			} catch
				APIError.badResponseCode(404, _, _),
				APIError.resourceNotFound
			{
				hasEnded = true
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
			MapImage.splash(pregameInfo.mapID)
				.aspectRatio(contentMode: .fill)
				.frame(maxWidth: .infinity)
				.frame(height: heroHeight)
				.clipped()
				.ignoresSafeArea(edges: .horizontal)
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
				.strokeBorder(.primary.opacity(0.12), lineWidth: 0.75)
		)
		.shadow(color: .black.opacity(0.16), radius: 10, y: 4)
		.padding()
		.frame(minHeight: heroHeight)
	}
	
	struct PlayerView: View {
		let player: LivePregameInfo.PlayerInfo
		let userID: User.ID
		var partyGroup: LiveLobbyIntelligence.PartyGroup? = nil
		var overviewState: LiveLobbyIntelligence.OverviewLoadState = .idle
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
			isExpanded: Bool = false,
			onToggleExpand: @escaping () -> Void = {},
			onLoadOverview: @escaping (_ force: Bool) -> Void = { _ in },
			onInspectLoadout: @escaping () -> Void = {}
		) {
			self.player = player
			self.userID = userID
			self.partyGroup = partyGroup
			self.overviewState = overviewState
			self.isExpanded = isExpanded
			self.onToggleExpand = onToggleExpand
			self.onLoadOverview = onLoadOverview
			self.onInspectLoadout = onInspectLoadout
			self._playerUser = .init(id: player.id)
			self._summary = .init(id: player.id)
		}
		
		private let iconSize = 48.0
		
		var body: some View {
			let relativeColor = player.id == userID ? Color.valorantSelf : .valorantBlue
			
			HStack(spacing: 0) {
				if let partyGroup {
					Rectangle()
						.fill(LiveLobbyPartyPalette.color(for: partyGroup.colorIndex))
						.frame(width: 4)
				}
				
				VStack(spacing: 10) {
					HStack {
						icon
						
						VStack(alignment: .leading, spacing: 4) {
							if !shouldAnonymize(player.id), let playerUser {
								HStack(spacing: 4) {
									Text(playerUser.gameName)
										.lineLimit(1)
									Text("#\(playerUser.tagLine)")
										.fontWeight(.light)
										.foregroundColor(.secondary)
										.lineLimit(1)
								}
							}
							
							if player.isLockedIn, let agentID = player.agentID {
								let agentName = assets?.agents[agentID]?.displayName
								UnwrappingView(
									value: agentName,
									placeholder: Text("Unknown Agent", comment: "placeholder")
								)
								.font(.body.weight(.semibold))
							} else {
								Text("Picking…", comment: "Agent View: label for player who hasn't picked an agent yet")
									.foregroundColor(.secondary)
							}
						}
						.frame(maxWidth: .infinity, alignment: .leading)
						
						if let partyGroup {
							LiveLobbyPartyBadge(group: partyGroup)
						}
						
						if player.id != userID {
							TransparentNavigationLink {
								MatchListView(userID: player.id)
							} label: {
								Image(systemName: "person.crop.circle.fill")
									.padding(.horizontal, 2)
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
						
						RankInfoView(summary: summary, size: iconSize)
					}
					.contentShape(Rectangle())
					.onTapGesture {
						onToggleExpand()
					}
					
					if isExpanded {
						LiveLobbyPlayerDrawer(
							playerID: player.id,
							partyGroup: partyGroup,
							overviewState: overviewState,
							onRequestLoad: onLoadOverview
						)
					}
				}
				.padding(10)
			}
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
			.clipShape(RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
			.cardStroke(AppRadius.compactCard, colorScheme: colorScheme)
			.accentColor(relativeColor)
			.withLocalData($playerUser, id: player.id)
			.withLocalData($summary, id: player.id, shouldAutoUpdate: true)
		}
		
		@ViewBuilder
		var icon: some View {
			let isLockedIn = player.isLockedIn
			
			agentImage
				.frame(width: iconSize, height: iconSize)
				.mask(Circle())
				.background {
					Circle()
						.fill(.accentColor)
						.opacity(isLockedIn ? 0.5 : 0.25)
						.padding(1)
				}
				.padding(3)
				.background {
					Circle()
						.strokeBorder(.accentColor, lineWidth: isLockedIn ? 2 : 1)
						.opacity(isLockedIn ? 1 : 0.75)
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
					.opacity(0.25)
					.blendMode(.plusLighter)
			}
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
