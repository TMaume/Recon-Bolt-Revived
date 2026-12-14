import SwiftUI
import ValorantAPI

struct LiveDebugSimulatorView: View {
	@ObservedObject private var sim = LiveDebugSimulator.shared
	@EnvironmentObject private var socialManager: SocialManager
	@Environment(\.valorantLoad) private var load
	@Environment(\.assets) private var assets

	@State private var friendPickerTarget: SimRole?

	var body: some View {
		List {
			masterToggleSection
			if sim.isEnabled {
				phaseControlSection
				lobbyConfigSection
				rosterSection(title: "Party Members (\(sim.partyMembers.count)/4)", players: sim.partyMembers, role: .party)
				rosterSection(title: "Ally Team Fill (\(sim.allyFillPlayers.count))", players: sim.allyFillPlayers, role: .ally)
				rosterSection(title: "Enemy Team (\(sim.enemyPlayers.count)/5)", players: sim.enemyPlayers, role: .enemy)
				toolsSection
			}
		}
		.navigationTitle("Live Game Simulator")
		.sheet(item: $friendPickerTarget) { role in
			SimFriendPickerSheet(
				friends: socialManager.friends,
				onSelect: { friend in
					sim.addFriend(friend, to: role)
				}
			)
		}
	}

	private var masterToggleSection: some View {
		Section {
			Toggle(isOn: $sim.isEnabled) {
				Label {
					VStack(alignment: .leading, spacing: 2) {
						Text("Enable Debug Simulator")
							.fontWeight(.semibold)
						Text("Simulate Valorant running in Party, Queue, Agent Select, or In-Game.")
							.font(.caption)
							.foregroundColor(.secondary)
					}
				} icon: {
					Image(systemName: "ladybug.fill")
						.foregroundColor(sim.isEnabled ? .green : .secondary)
				}
			}
		} footer: {
			Text(
				"When enabled, all Live tab features (Party, Matchmaking, Custom Game, Practice Range, "
				+ "Agent Select, Live Match, Scouting, Draft Coach, Loadout Inspector, Dynamic Island) "
				+ "use the simulated game state."
			)
		}
	}

	private var phaseControlSection: some View {
		Section("Game State & Quick Launch") {
			Picker("Current Phase", selection: $sim.phase) {
				ForEach(SimPhase.allCases) { phase in
					Label(phase.label, systemImage: phase.iconName).tag(phase)
				}
			}

			HStack(spacing: 10) {
				Button {
					sim.launchMatchmaking()
				} label: {
					Label("Fake Queue", systemImage: "play.fill")
						.frame(maxWidth: .infinity)
				}
				.buttonStyle(.borderedProminent)
				.tint(.orange)

				Button {
					sim.startPregame()
				} label: {
					Label("Agent Select", systemImage: "person.crop.square")
						.frame(maxWidth: .infinity)
				}
				.buttonStyle(.borderedProminent)
				.tint(.purple)
			}

			HStack(spacing: 10) {
				Button {
					sim.startLiveGame()
				} label: {
					Label("Start Match", systemImage: "gamecontroller.fill")
						.frame(maxWidth: .infinity)
				}
				.buttonStyle(.borderedProminent)
				.tint(.green)

				Button {
					sim.endMatchToParty()
				} label: {
					Label("End Match", systemImage: "stop.fill")
						.frame(maxWidth: .infinity)
				}
				.buttonStyle(.bordered)
			}

			Toggle("Auto-Pop Queue -> Agent Select (3s)", isOn: $sim.autoPopMatchmaking)
		}
	}

	private var lobbyConfigSection: some View {
		Section("Match & Party Settings") {
			Picker("Queue", selection: $sim.queueID) {
				let queues: [QueueID] = [.competitive, .unrated, .swiftplay, .spikeRush, .deathmatch, .teamDeathmatch, .premier, .custom]
				ForEach(queues, id: \.self) { queue in
					Text(queue.rawValue.capitalized).tag(queue)
				}
			}
			Picker("Map", selection: $sim.mapID) {
				ForEach(MapID.knownMaps, id: \.self) { mapID in
					Text(assets?.maps[mapID]?.displayName ?? mapID.rawValue).tag(mapID)
				}
			}
			Toggle("Custom Game Mode", isOn: $sim.isCustomGame)
			Toggle("Party Open", isOn: Binding(
				get: { sim.accessibility == .open },
				set: { sim.accessibility = $0 ? .open : .closed }
			))
			Toggle("Local Player Ready", isOn: $sim.localReady)
			Toggle("Local Agent Locked", isOn: $sim.localAgentLocked)
		}
	}

	private func rosterSection(title: String, players: [SimPlayer], role: SimRole) -> some View {
		Section(title) {
			ForEach(players) { player in
				HStack {
					VStack(alignment: .leading, spacing: 2) {
						HStack(spacing: 6) {
							Text(player.displayName)
								.font(.subheadline.weight(.semibold))
							if !player.isSynthetic {
								Text("FRIEND")
									.font(.system(size: 9, weight: .bold))
									.padding(.horizontal, 5)
									.padding(.vertical, 2)
									.background(Color.blue.opacity(0.15))
									.foregroundColor(.blue)
									.cornerRadius(4)
							}
						}
						HStack(spacing: 8) {
							Text(player.archetype.label)
							Text("Tier \(player.rankTier)")
							Text("Lv.\(player.accountLevel)")
							if let agentID = player.agentID,
							   let resolvedAgentID = Agent.ID(agentID.uuidString.lowercased()),
							   let agent = assets?.agents[resolvedAgentID] {
								Text(agent.displayName)
							}
						}
						.font(.caption2)
						.foregroundColor(.secondary)
					}
					Spacer()
					Button(role: .destructive) {
						sim.removePlayer(id: player.id, from: role)
					} label: {
						Image(systemName: "minus.circle.fill")
							.foregroundColor(.red)
					}
					.buttonStyle(.plain)
				}
			}

			Menu {
				Button {
					friendPickerTarget = role
				} label: {
					Label("Pick Riot Friend...", systemImage: "person.badge.plus")
				}
				Divider()
				ForEach(SimPlayerArchetype.allCases) { arch in
					Button {
						sim.addRandomPlayer(to: role, archetype: arch)
					} label: {
						Label("Random \(arch.label)", systemImage: "dice")
					}
				}
			} label: {
				Label("Add Player", systemImage: "plus.circle.fill")
			}
		}
	}

	private var toolsSection: some View {
		Section("Utilities") {
			Button {
				sim.ensureFiveVFivePopulated()
			} label: {
				Label("Fill Remaining 5v5 Slots", systemImage: "person.3.fill")
			}

			Button {
				sim.simulateIncomingInvite()
			} label: {
				Label("Simulate Incoming Party Invite", systemImage: "envelope.badge.fill")
			}

			Button(role: .destructive) {
				sim.resetAll()
			} label: {
				Label("Reset Simulator Lobby", systemImage: "arrow.counterclockwise")
			}
		}
	}
}

extension SimRole: Identifiable {
	var id: String { rawValue }
}

private struct SimFriendPickerSheet: View {
	let friends: [XMPPFriend]
	let onSelect: (XMPPFriend) -> Void

	@Environment(\.dismiss) private var dismiss
	@State private var query = ""

	private var filtered: [XMPPFriend] {
		let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
		let base = friends.sorted {
			($0.status != .offline ? 0 : 1, $0.gameName.lowercased())
				< ($1.status != .offline ? 0 : 1, $1.gameName.lowercased())
		}
		guard !trimmed.isEmpty else { return base }
		return base.filter {
			$0.gameName.localizedCaseInsensitiveContains(trimmed)
				|| $0.tagLine.localizedCaseInsensitiveContains(trimmed)
		}
	}

	var body: some View {
		NavigationView {
			List {
				if filtered.isEmpty {
					Text("No friends loaded. Open Friends tab once or add a random player.")
						.font(.caption)
						.foregroundColor(.secondary)
				} else {
					ForEach(filtered) { friend in
						Button {
							onSelect(friend)
							dismiss()
						} label: {
							HStack {
								VStack(alignment: .leading, spacing: 2) {
									Text("\(friend.gameName) #\(friend.tagLine)")
										.font(.subheadline.weight(.medium))
										.foregroundColor(.primary)
									Text(friend.puuid == nil ? "Offline / Synthetic ID" : "Real Riot ID (Live Stats)")
										.font(.caption2)
										.foregroundColor(.secondary)
								}
								Spacer()
								Circle()
									.fill(friend.status == .offline ? Color.gray.opacity(0.4) : Color.green)
									.frame(width: 8, height: 8)
							}
						}
					}
				}
			}
			.searchable(text: $query, prompt: "Search friend name or tag")
			.navigationTitle("Add Friend to Lobby")
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button("Close") { dismiss() }
				}
			}
		}
	}
}
