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
				Text(isPregame ? "PICKING" : "LIVE")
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
					Text(keepScreenAwake ? "Awake" : "Auto-Lock")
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
				.background(Color.accentColor.opacity(Double(0.28)), in: Capsule())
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
					Text(assets?.maps[gameInfo.mapID]?.displayName ?? "Map")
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

			VStack(spacing: isCompactHeight ? 6 : 9) {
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
					let seconds = max(0, Int(pregameInfo.timeRemainingInPhase.rounded()))
					HStack(spacing: 6) {
						Image(systemName: "timer")
						Text("\(seconds)s")
							.monospacedDigit()
					}
					.font(.system(size: isCompactHeight ? 32 : 40, weight: .black, design: .rounded))
					.foregroundStyle(.white)
				}

				HStack(spacing: 12) {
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
			.padding(12)
		}
		.frame(maxWidth: .infinity)
		.frame(height: isCompactHeight ? 138 : 172)
		.clipShape(RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
				.strokeBorder(.white.opacity(Double(0.14)), lineWidth: 0.75)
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
				.background(Color.accentColor, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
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
								LobbyPlayerTagBadge(tag: topTag)
							}
						}
					}

					Spacer(minLength: 4)

					if case .loaded(let stats) = overviewState {
						VStack(alignment: .trailing, spacing: 1) {
							Text("\(String(format: "%.2f", stats.avgKD)) KD")
								.font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
								.foregroundStyle(kdTint(stats.avgKD))
							Text("\(Int(stats.winRate.rounded()))% WR")
								.font(.system(size: 10, weight: .semibold).monospacedDigit())
								.foregroundStyle(.white.opacity(Double(0.68)))
						}
						.fixedSize(horizontal: true, vertical: false)
					}

					RankInfoView(summary: summary, size: rankSize, lineWidth: isCompact ? 2.5 : 3)
				}
				.padding(.horizontal, isCompact ? 8 : 10)
				.padding(.vertical, isCompact ? 7 : 8)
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
		guard let playerUser else { return "Player" }
		return playerUser.gameName.isEmpty ? "Hidden Player" : playerUser.gameName
	}

	private var agentLabel: String {
		guard let agentID, let name = assets?.agents[agentID]?.displayName else {
			return isLockedIn ? "Unknown" : "Picking…"
		}
		return isLockedIn ? name : "\(name) (Hover)"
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
