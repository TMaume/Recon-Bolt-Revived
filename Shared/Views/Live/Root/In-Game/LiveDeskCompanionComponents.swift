import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct DeskStatusBar: View {
	let isPregame: Bool
	@Binding var keepScreenAwake: Bool
	let isScouting: Bool
	let scoutProgress: (done: Int, total: Int)?
	let onScoutLobby: () -> Void
	let onClose: () -> Void

	var body: some View {
		HStack(spacing: 8) {
			HStack(spacing: 6) {
				Circle()
					.fill(isPregame ? Color.valorantGold : Color.valorantPositive)
					.frame(width: 7, height: 7)
				Text(isPregame ? LocalizedStringKey("PICKING") : LocalizedStringKey("LIVE"))
					.font(.system(size: 10.5, weight: .black))
					.tracking(0.8)
					.foregroundStyle(.white)
					.lineLimit(1)
			}
			.fixedSize(horizontal: true, vertical: false)
			.padding(.horizontal, 9)
			.frame(height: 30)
			.background(Color.white.opacity(Double(0.08)), in: Capsule())

			Spacer(minLength: 4)

			Button {
				keepScreenAwake.toggle()
			} label: {
				HStack(spacing: 4) {
					Image(systemName: keepScreenAwake ? "sun.max.fill" : "moon.zzz.fill")
						.font(.system(size: 11, weight: .bold))
					Text(keepScreenAwake ? LocalizedStringKey("Awake") : LocalizedStringKey("Auto-Lock"))
						.font(.system(size: 11, weight: .semibold))
						.lineLimit(1)
				}
				.fixedSize(horizontal: true, vertical: false)
				.foregroundStyle(keepScreenAwake ? Color.valorantGold : .white.opacity(Double(0.65)))
				.padding(.horizontal, 10)
				.frame(height: 30)
				.background(Color.white.opacity(Double(0.09)), in: Capsule())
			}
			.buttonStyle(.plain)

			Button {
				onScoutLobby()
			} label: {
				HStack(spacing: 4) {
					if isScouting {
						ProgressView()
							.controlSize(.mini)
							.tint(.white)
					} else {
						Image(systemName: "binoculars.fill")
							.font(.system(size: 11, weight: .bold))
					}
					if let scoutProgress {
						Text("\(scoutProgress.done)/\(scoutProgress.total)")
							.font(.system(size: 11, weight: .bold).monospacedDigit())
							.lineLimit(1)
					} else {
						Text("Scout")
							.font(.system(size: 11, weight: .bold))
							.lineLimit(1)
					}
				}
				.fixedSize(horizontal: true, vertical: false)
				.foregroundStyle(.white)
				.padding(.horizontal, 10)
				.frame(height: 30)
				.background { Capsule().fill(.tint).opacity(Double(0.28)) }
			}
			.buttonStyle(.plain)
			.disabled(isScouting)

			Button(action: onClose) {
				Image(systemName: "xmark")
					.font(.system(size: 12, weight: .bold))
					.foregroundStyle(.white)
					.frame(width: 30, height: 30)
					.background(Color.white.opacity(Double(0.14)), in: Circle())
			}
			.buttonStyle(.plain)
		}
	}
}

struct DeskMatchScoreHero: View {
	let gameInfo: LiveGameInfo
	let ownAgentID: Agent.ID?
	let xmppPresence: XMPPPresenceUpdate?
	let isCompactHeight: Bool

	@Environment(\.assets) private var assets

	var body: some View {
		ZStack {
			MapImage.splash(gameInfo.mapID)
				.scaledToFill()
				.frame(maxWidth: .infinity, maxHeight: .infinity)
				.clipped()
				.overlay {
					LinearGradient(
						colors: [
							Color.black.opacity(Double(0.45)),
							Color.black.opacity(Double(0.76)),
						],
						startPoint: .top,
						endPoint: .bottom
					)
				}

			VStack(spacing: isCompactHeight ? 6 : 10) {
				HStack(spacing: 8) {
					Text(assets?.maps[gameInfo.mapID]?.displayName ?? String(localized: "Map"))
						.font(.subheadline.weight(.heavy))
						.foregroundStyle(.white)
					Text("·")
						.foregroundStyle(.white.opacity(Double(0.45)))
					gameInfo.queueLabel
						.font(.caption.weight(.semibold))
						.foregroundStyle(.white.opacity(Double(0.75)))
				}

				if xmppPresence?.status == .inGame,
				   let ally = xmppPresence?.allyScore,
				   let enemy = xmppPresence?.enemyScore {
					HStack(spacing: 12) {
						Text("\(ally)")
							.foregroundStyle(Color.valorantBlue)
						Text("–")
							.foregroundStyle(.white.opacity(Double(0.45)))
						Text("\(enemy)")
							.foregroundStyle(Color.valorantRed)
					}
					.font(.system(size: isCompactHeight ? 44 : 56, weight: .black, design: .rounded))
					.monospacedDigit()
				} else {
					Text("IN MATCH")
						.font(.system(size: isCompactHeight ? 24 : 30, weight: .black, design: .rounded))
						.tracking(1.2)
						.foregroundStyle(.white)
				}

				if let ownAgentID, let agentName = assets?.agents[ownAgentID]?.displayName {
					HStack(spacing: 6) {
						AgentImage.icon(ownAgentID)
							.frame(width: 22, height: 22)
							.clipShape(Circle())
						Text(agentName)
							.font(.caption.weight(.bold))
							.foregroundStyle(.white)
					}
					.padding(.horizontal, 10)
					.padding(.vertical, 4)
					.background(.black.opacity(Double(0.5)), in: Capsule())
					.overlay(Capsule().strokeBorder(.white.opacity(Double(0.16)), lineWidth: 0.75))
				}
			}
			.padding(14)
		}
		.frame(maxWidth: .infinity)
		.frame(height: isCompactHeight ? 132 : 168)
		.clipShape(RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
				.strokeBorder(.white.opacity(Double(0.14)), lineWidth: 0.75)
		}
	}
}

struct DeskPregameHero: View {
	let pregameInfo: LivePregameInfo
	let ownAgentID: Agent.ID?
	let isCompactHeight: Bool

	@Environment(\.assets) private var assets
	@State private var phaseAnchorDate = Date()
	@State private var phaseAnchorSeconds: TimeInterval = 0

	var body: some View {
		let allyLocks = pregameInfo.team.players.count(where: \.isLockedIn)
		let compStatus = DraftCoachCalculator.analyzeTeamComp(
			agentIDs: pregameInfo.team.players.compactMap(\.agentID),
			assets: assets
		)

		return ZStack {
			MapImage.splash(pregameInfo.mapID)
				.scaledToFill()
				.frame(maxWidth: .infinity, maxHeight: .infinity)
				.clipped()
				.overlay {
					LinearGradient(
						colors: [Color.black.opacity(Double(0.45)), Color.black.opacity(Double(0.80))],
						startPoint: .top,
						endPoint: .bottom
					)
				}

			VStack(spacing: isCompactHeight ? 5 : 8) {
				HStack(spacing: 6) {
					pregameInfo.team.id.name
						.font(.caption.weight(.black))
						.foregroundStyle(pregameInfo.team.id.color ?? .white)
					if let queueID = pregameInfo.queueID {
						Text("·")
							.foregroundStyle(.white.opacity(Double(0.45)))
						QueueLabel(queue: queueID)
							.font(.caption.weight(.semibold))
							.foregroundStyle(.white.opacity(Double(0.75)))
					}
				}

				if pregameInfo.state == .provisioned {
					Text("STARTING")
						.font(.system(size: isCompactHeight ? 24 : 30, weight: .black, design: .rounded))
						.foregroundStyle(Color.valorantPositive)
				} else {
					TimelineView(.periodic(from: .now, by: Double(1.0))) { context in
						let elapsed = context.date.timeIntervalSince(phaseAnchorDate)
						let remaining = max(0, Int((phaseAnchorSeconds - elapsed).rounded()))
						HStack(spacing: 6) {
							Image(systemName: "timer")
							Text("\(remaining)s")
								.monospacedDigit()
						}
						.font(.system(size: isCompactHeight ? 30 : 38, weight: .black, design: .rounded))
						.foregroundStyle(remaining <= 10 ? Color.valorantRed : .white)
					}
				}

				HStack(spacing: 10) {
					Label("\(allyLocks)/\(pregameInfo.team.players.count)", systemImage: "lock.fill")
						.font(.caption.weight(.bold).monospacedDigit())
						.foregroundStyle(Color.valorantBlue)

					Text(compStatus.readinessLabel)
						.font(.caption2.weight(.bold))
						.foregroundStyle(compStatus.isBalanced ? Color.valorantPositive : Color.valorantGold)
						.padding(.horizontal, 8)
						.padding(.vertical, 3)
						.background(.black.opacity(Double(0.45)), in: Capsule())

					Label("\(pregameInfo.enemyTeamLockCount)/\(pregameInfo.enemyTeamSize)", systemImage: "lock.fill")
						.font(.caption.weight(.bold).monospacedDigit())
						.foregroundStyle(Color.valorantRed)
				}

				if let ownAgentID, let agentName = assets?.agents[ownAgentID]?.displayName {
					HStack(spacing: 6) {
						AgentImage.icon(ownAgentID)
							.frame(width: 20, height: 20)
							.clipShape(Circle())
						Text(agentName)
							.font(.caption.weight(.bold))
							.foregroundStyle(.white)
					}
					.padding(.horizontal, 9)
					.padding(.vertical, 3)
					.background(.black.opacity(Double(0.5)), in: Capsule())
				}
			}
			.padding(10)
		}
		.frame(maxWidth: .infinity)
		.frame(height: isCompactHeight ? 128 : 168)
		.clipShape(RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
				.strokeBorder(.white.opacity(Double(0.14)), lineWidth: 0.75)
		}
		.onAppear {
			phaseAnchorDate = Date()
			phaseAnchorSeconds = pregameInfo.timeRemainingInPhase
		}
		.onChange(of: pregameInfo.nanosecondsRemainingInPhase) { newValue in
			phaseAnchorDate = Date()
			phaseAnchorSeconds = TimeInterval(newValue) / Double(1e9)
		}
	}
}

struct DeskAgentPickerBar: View {
	let pregameInfo: LivePregameInfo
	let inventory: Inventory
	let userID: User.ID
	let onPregameUpdated: (LivePregameInfo) -> Void

	@Environment(\.assets) private var assets
	@Environment(\.valorantLoad) private var load
	@State private var isSubmitting = false

	var body: some View {
		let ownPlayer = pregameInfo.team.players.firstElement(withID: userID)
		let selectedID = ownPlayer?.agentID
		let isLocked = ownPlayer?.isLockedIn == true
		let isVoting = assets?.gameModes[pregameInfo.modeID]?.gameRuleOverride(for: .majorityVoteAgents) == true
		let takenIDs: Set<Agent.ID> = isVoting ? [] : Set(
			pregameInfo.team.players
				.filter { $0.isLockedIn && $0.id != userID }
				.compactMap(\.agentID)
		)
		let agents: [AgentInfo] = assets?.agents.values
			.filter(\.isPlayableCharacter)
			.sorted(on: \.displayName)
			.movingToFront { inventory.owns($0.id) } ?? []

		return VStack(spacing: 8) {
			ScrollView(.horizontal, showsIndicators: false) {
				HStack(spacing: 7) {
					ForEach(agents) { agent in
						let owns = inventory.owns(agent.id)
						let isTaken = takenIDs.contains(agent.id)
						let isSelected = agent.id == selectedID
						Button {
							pickAgent(agent.id)
						} label: {
							AgentImage.icon(agent.id, outlineRadius: 1)
								.frame(width: 34, height: 34)
								.clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
								.opacity(owns ? (isTaken ? Double(0.35) : Double(1.0)) : Double(0.28))
								.overlay {
									RoundedRectangle(cornerRadius: 9, style: .continuous)
										.strokeBorder(
											isSelected ? Color.valorantSelf : Color.white.opacity(Double(0.14)),
											lineWidth: isSelected ? 2 : 0.75
										)
								}
						}
						.buttonStyle(.plain)
						.disabled(isLocked || !owns || isTaken || isSubmitting || pregameInfo.state != .agentSelectActive)
					}
				}
				.padding(.horizontal, 2)
			}

			Button {
				if let selectedID {
					lockAgent(selectedID)
				}
			} label: {
				let selectedName = selectedID.flatMap { assets?.agents[$0]?.displayName }
				HStack(spacing: 6) {
					Image(systemName: isLocked ? "lock.fill" : "checkmark.shield.fill")
						.font(.caption.weight(.bold))
					Group {
						if isLocked {
							Text("Locked: \(selectedName ?? String(localized: "Agent"))")
						} else if let selectedName {
							Text("Lock In \(selectedName)")
						} else {
							Text("Select an Agent")
						}
					}
					.font(.caption.weight(.heavy))
					.lineLimit(1)
				}
				.foregroundStyle(.white)
				.frame(maxWidth: .infinity)
				.padding(.vertical, 8)
				.background(
					(isLocked ? Color.valorantPositive : Color.valorantBlue)
						.opacity(selectedID == nil || takenIDs.contains(selectedID!) ? Double(0.35) : Double(1.0)),
					in: RoundedRectangle(cornerRadius: 10, style: .continuous)
				)
			}
			.buttonStyle(.reconCardPress)
			.disabled(isLocked || selectedID == nil || takenIDs.contains(selectedID!) || isSubmitting || pregameInfo.state != .agentSelectActive)
		}
		.padding(8)
		.background(Color.white.opacity(Double(0.06)), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
	}

	private func pickAgent(_ agentID: Agent.ID) {
		isSubmitting = true
		Task {
			defer { isSubmitting = false }
			await load { client in
				let updated = try await client.pickAgent(agentID, in: pregameInfo.id)
				onPregameUpdated(updated)
			}
		}
	}

	private func lockAgent(_ agentID: Agent.ID) {
		isSubmitting = true
		Task {
			defer { isSubmitting = false }
			await load { client in
				let updated = try await client.lockInAgent(agentID, in: pregameInfo.id)
				onPregameUpdated(updated)
			}
		}
	}
}

struct DeskQuickActionsBar: View {
	let mapLabel: String
	let agentLabel: String?
	let onOpenLineups: () -> Void
	let onOpenLoadouts: () -> Void

	var body: some View {
		HStack(spacing: 10) {
			Button(action: onOpenLineups) {
				HStack(spacing: 8) {
					Image(systemName: "map.fill")
						.font(.subheadline.weight(.bold))
					VStack(alignment: .leading, spacing: 1) {
						Text("Line-Ups Map")
							.font(.caption.weight(.heavy))
						Text(agentLabel.map { "\(mapLabel) · \($0)" } ?? mapLabel)
							.font(.caption2.weight(.semibold))
							.opacity(Double(0.85))
							.lineLimit(1)
					}
					Spacer(minLength: 0)
					Image(systemName: "chevron.right")
						.font(.caption2.weight(.bold))
				}
				.foregroundStyle(.white)
				.padding(.horizontal, 12)
				.padding(.vertical, 10)
				.frame(maxWidth: .infinity, alignment: .leading)
				.background(.tint, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
			}
			.buttonStyle(.reconCardPress)

			Button(action: onOpenLoadouts) {
				VStack(spacing: 3) {
					Image(systemName: "square.grid.2x2")
						.font(.subheadline.weight(.bold))
					Text("Loadouts")
						.font(.caption2.weight(.bold))
				}
				.foregroundStyle(.white)
				.padding(.horizontal, 14)
				.padding(.vertical, 10)
				.background(Color.white.opacity(Double(0.1)), in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
				.overlay {
					RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
						.strokeBorder(.white.opacity(Double(0.14)), lineWidth: 0.75)
				}
			}
			.buttonStyle(.reconCardPress)
		}
	}
}

struct DeskCompactPlayerRow: View {
	let playerID: Player.ID
	let agentID: Agent.ID?
	let isSelf: Bool
	let isLockedIn: Bool
	let teamColor: Color
	let isOVariant: Bool
	let teamID: Team.ID?
	let partyGroup: LiveLobbyIntelligence.PartyGroup?
	let overviewState: LiveLobbyIntelligence.OverviewLoadState
	let tags: [LobbyPlayerTag]
	var isCompact: Bool = false
	let onInspectLoadout: () -> Void

	@LocalData var playerUser: User?
	@LocalData var summary: CareerSummary?
	@Environment(\.assets) private var assets

	init(
		playerID: Player.ID,
		agentID: Agent.ID?,
		isSelf: Bool,
		isLockedIn: Bool = true,
		teamColor: Color,
		isOVariant: Bool = true,
		teamID: Team.ID? = nil,
		partyGroup: LiveLobbyIntelligence.PartyGroup?,
		overviewState: LiveLobbyIntelligence.OverviewLoadState,
		tags: [LobbyPlayerTag],
		isCompact: Bool = false,
		onInspectLoadout: @escaping () -> Void
	) {
		self.playerID = playerID
		self.agentID = agentID
		self.isSelf = isSelf
		self.isLockedIn = isLockedIn
		self.teamColor = teamColor
		self.isOVariant = isOVariant
		self.teamID = teamID
		self.partyGroup = partyGroup
		self.overviewState = overviewState
		self.tags = tags
		self.isCompact = isCompact
		self.onInspectLoadout = onInspectLoadout
		self._playerUser = .init(id: playerID)
		self._summary = .init(id: playerID)
	}

	var body: some View {
		let borderColor = isSelf ? Color.valorantSelf : teamColor
		let avatarSize: CGFloat = isCompact ? 30 : 34
		let rankSize: CGFloat = isCompact ? 30 : 34

		Button(action: onInspectLoadout) {
			HStack(spacing: 0) {
				if let partyGroup {
					Rectangle()
						.fill(LiveLobbyPartyPalette.color(for: partyGroup.colorIndex))
						.frame(width: 4)
				}

				HStack(spacing: isCompact ? 7 : 9) {
					agentAvatar(borderColor: borderColor, size: avatarSize)

					VStack(alignment: .leading, spacing: 2) {
						Text(playerName)
							.font(.system(size: isCompact ? 13 : 14.5, weight: .bold))
							.foregroundStyle(.white)
							.lineLimit(1)
							.minimumScaleFactor(0.82)

						HStack(spacing: 5) {
							Text(agentLabel)
								.font(.caption2.weight(.semibold))
								.foregroundStyle(.white.opacity(Double(0.65)))
								.lineLimit(1)

							if let partyGroup {
								Text("P\(partyGroup.id)")
									.font(.system(size: 9, weight: .black))
									.foregroundStyle(LiveLobbyPartyPalette.color(for: partyGroup.colorIndex))
									.padding(.horizontal, 4)
									.padding(.vertical, 1)
									.background(
										LiveLobbyPartyPalette.color(for: partyGroup.colorIndex).opacity(Double(0.18)),
										in: Capsule()
									)
									.fixedSize(horizontal: true, vertical: false)
							}

							if let topTag = tags.first {
								Text(topTag.title)
									.font(.system(size: 9.5, weight: .bold))
									.foregroundStyle(topTag.tint)
									.lineLimit(1)
									.padding(.horizontal, 6)
									.padding(.vertical, 1.5)
									.background(topTag.tint.opacity(Double(0.14)), in: Capsule())
									.fixedSize(horizontal: true, vertical: false)
							}
						}
					}

					Spacer(minLength: 6)

					if case .loaded(let stats) = overviewState {
						HStack(spacing: 8) {
							VStack(alignment: .trailing, spacing: 1) {
								Text("\(String(format: "%.2f", stats.avgKD)) KD")
									.font(.system(size: 11.5, weight: .bold, design: .rounded).monospacedDigit())
									.foregroundStyle(kdTint(stats.avgKD))
								Text("\(Int(stats.winRate.rounded()))% WR · \(Int(stats.avgACS.rounded())) ACS")
									.font(.system(size: 10, weight: .semibold).monospacedDigit())
									.foregroundStyle(.white.opacity(Double(0.68)))
							}
						}
						.fixedSize(horizontal: true, vertical: false)
					}

					RankInfoView(summary: summary, size: rankSize, lineWidth: isCompact ? 2.5 : 3)
				}
				.padding(.horizontal, isCompact ? 8 : 10)
				.padding(.vertical, isCompact ? 7 : 8)
				.frame(minHeight: isCompact ? 48 : 54)
			}
			.background(Color.white.opacity(Double(0.06)), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
			.clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
			.overlay {
				RoundedRectangle(cornerRadius: 12, style: .continuous)
					.strokeBorder(
						isSelf ? Color.valorantSelf.opacity(Double(0.45)) : Color.white.opacity(Double(0.1)),
						lineWidth: 0.75
					)
			}
		}
		.buttonStyle(.plain)
		.withLocalData($playerUser, id: playerID)
		.withLocalData($summary, id: playerID, shouldAutoUpdate: true)
	}

	private func kdTint(_ kd: Double) -> Color {
		if kd >= Double(1.15) { return .valorantPositive }
		if kd < Double(0.85) { return .valorantRed }
		return .white
	}

	private var playerName: String {
		if AppSettings.isStreamerModeEnabled { return "•••••" }
		guard let playerUser else { return String(localized: "Player") }
		return playerUser.gameName.isEmpty ? String(localized: "Hidden Player") : playerUser.gameName
	}

	private var agentLabel: String {
		guard let agentID, let name = assets?.agents[agentID]?.displayName else {
			return isLockedIn ? String(localized: "Unknown") : String(localized: "Picking…")
		}
		return isLockedIn ? name : String(localized: "\(name) (Hover)")
	}

	@ViewBuilder
	private func agentAvatar(borderColor: Color, size: CGFloat) -> some View {
		if let agentID {
			AgentImage.icon(agentID, outlineRadius: 1.5, teamID: teamID, isOVariant: isOVariant)
				.frame(width: size, height: size)
				.clipShape(Circle())
				.overlay(Circle().strokeBorder(borderColor, lineWidth: isLockedIn ? 1.8 : 1))
				.opacity(isLockedIn ? Double(1.0) : Double(0.7))
		} else {
			Circle()
				.fill(Color.white.opacity(Double(0.08)))
				.frame(width: size, height: size)
				.overlay {
					Image(systemName: "questionmark")
						.font(.caption.weight(.bold))
						.foregroundStyle(.white.opacity(Double(0.4)))
				}
		}
	}
}
