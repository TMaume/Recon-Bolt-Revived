import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

@MainActor
struct LiveLoadoutInspectorSheet: View {
	struct InspectorPlayer: Identifiable {
		let id: Player.ID
		let agentID: Agent.ID?
		let identity: Player.Identity?
		let isAlly: Bool
		let isSelf: Bool
	}
	
	let matchID: Match.ID
	let inPregame: Bool
	let players: [InspectorPlayer]
	@State var selectedPlayerID: Player.ID
	@ObservedObject var lobbyIntel: LiveLobbyIntelligence
	
	@Environment(\.valorantLoad) private var load
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.shouldAnonymize) private var shouldAnonymize
	@Environment(\.dismiss) private var dismiss
	@Environment(\.verticalSizeClass) private var verticalSizeClass
	
	@State private var inspectedBuddy: BuddySelection?
	@State private var inspectedCard: PlayerCardSelection?
	@State private var inspectedSpray: SpraySelection?
	
	private struct BuddySelection: Identifiable {
		let buddy: BuddyInfo
		let level: BuddyLevel
		var id: Weapon.Buddy.Level.ID { level.id }
	}
	
	private struct PlayerCardSelection: Identifiable {
		let card: PlayerCardInfo
		var id: PlayerCard.ID { card.id }
	}
	
	private struct SpraySelection: Identifiable {
		let spray: SprayInfo
		var id: Spray.ID { spray.id }
	}
	
	init(
		gameInfo: LiveGameInfo,
		ownPlayer: LiveGameInfo.PlayerInfo,
		selectedPlayerID: Player.ID,
		lobbyIntel: LiveLobbyIntelligence
	) {
		self.matchID = gameInfo.id
		self.inPregame = false
		let allies = gameInfo.players.filter { $0.teamID == ownPlayer.teamID }
		let enemies = gameInfo.players.filter { $0.teamID != ownPlayer.teamID }
		self.players = (allies + enemies).map {
			InspectorPlayer(
				id: $0.id,
				agentID: $0.agentID,
				identity: $0.identity,
				isAlly: $0.teamID == ownPlayer.teamID,
				isSelf: $0.id == ownPlayer.id
			)
		}
		self._selectedPlayerID = State(initialValue: selectedPlayerID)
		self.lobbyIntel = lobbyIntel
	}
	
	init(
		pregameInfo: LivePregameInfo,
		ownPlayerID: Player.ID,
		selectedPlayerID: Player.ID,
		lobbyIntel: LiveLobbyIntelligence
	) {
		self.matchID = pregameInfo.id
		self.inPregame = true
		let allies = pregameInfo.team.players.map {
			InspectorPlayer(
				id: $0.id,
				agentID: $0.agentID,
				identity: $0.identity,
				isAlly: true,
				isSelf: $0.id == ownPlayerID
			)
		}
		let enemies = lobbyIntel.pregameEnemyIDs.map {
			InspectorPlayer(
				id: $0,
				agentID: nil,
				identity: nil,
				isAlly: false,
				isSelf: false
			)
		}
		self.players = allies + enemies
		self._selectedPlayerID = State(initialValue: selectedPlayerID)
		self.lobbyIntel = lobbyIntel
	}
	
	private static let categorySpecs: [(id: String, title: LocalizedStringKey, categories: Set<WeaponInfo.Category>)] = [
		("rifles", "Rifles", [.rifle]),
		("sidearms", "Sidearms", [.sidearm]),
		("smgs", "SMGs", [.smg]),
		("snipers", "Sniper Rifles", [.sniper]),
		("shotguns", "Shotguns", [.shotgun]),
		("heavy", "Machine Guns", [.heavy]),
		("melee", "Melee", [.melee]),
	]
	
	private var selectedPlayer: InspectorPlayer? {
		players.first(where: { $0.id == selectedPlayerID }) ?? players.first
	}
	
	private var columns: [GridItem] {
		let count = verticalSizeClass == .compact ? 3 : 2
		return Array(repeating: GridItem(.flexible(), spacing: 10), count: count)
	}
	
	private var taskKey: String {
		"\(inPregame ? "pregame" : "live"):\(matchID)"
	}
	
	var body: some View {
		NavigationStack {
			VStack(spacing: 0) {
				playerSwitcherStrip
				
				Divider()
				
				content
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle("Loadout Inspector")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .topBarLeading) {
					Button {
						Task {
							await load { client in
								await lobbyIntel.loadMatchLoadouts(
									matchID: matchID,
									players: players.map { ($0.id, $0.agentID) },
									inPregame: inPregame,
									using: client,
									force: true
								)
							}
						}
					} label: {
						Image(systemName: "arrow.clockwise")
					}
					.disabled(isLoading)
				}
				
				ToolbarItem(placement: .topBarTrailing) {
					Button("Done") {
						dismiss()
					}
					.fontWeight(.semibold)
				}
			}
			.valorantLoadTask(id: taskKey) { client in
				await lobbyIntel.loadMatchLoadouts(
					matchID: matchID,
					players: players.map { ($0.id, $0.agentID) },
					inPregame: inPregame,
					using: client
				)
			}
			.sheet(item: $inspectedBuddy) { selection in
				BuddyInspectorSheet(buddy: selection.buddy, level: selection.level)
			}
			.sheet(item: $inspectedCard) { selection in
				PlayerCardFormatsPreviewSheet(card: selection.card)
			}
			.sheet(item: $inspectedSpray) { selection in
				SprayInspectorSheet(spray: selection.spray)
			}
		}
	}
	
	private var isLoading: Bool {
		if case .loading = lobbyIntel.loadoutsState { return true }
		return false
	}
	
	private var playerSwitcherStrip: some View {
		let isCompact = verticalSizeClass == .compact
		let iconSize: CGFloat = isCompact ? 32 : 40

		return ScrollView(.horizontal, showsIndicators: false) {
			HStack(spacing: isCompact ? 8 : 10) {
				ForEach(players) { player in
					let isSelected = player.id == selectedPlayerID
					let tint: Color = player.isSelf ? .valorantSelf : (player.isAlly ? .valorantBlue : .valorantRed)
					
					Button {
						withAnimation(.easeInOut(duration: Double(0.15))) {
							selectedPlayerID = player.id
						}
					} label: {
						VStack(spacing: isCompact ? 2 : 4) {
							ZStack {
								if let agentID = player.agentID {
									AgentImage.icon(agentID, outlineRadius: 1)
										.frame(width: iconSize, height: iconSize)
										.mask(Circle())
								} else {
									Circle()
										.fill(Color.tertiaryGroupedBackground)
										.frame(width: iconSize, height: iconSize)
										.overlay {
											Image(systemName: "questionmark")
												.font(.caption.weight(.bold))
												.foregroundStyle(.secondary)
										}
								}
							}
							.padding(2)
							.overlay(
								Circle()
									.strokeBorder(isSelected ? tint : tint.opacity(Double(0.35)), lineWidth: isSelected ? 2.5 : 1)
							)
							.scaleEffect(isSelected ? 1.06 : 1.0)
							
							Text(player.agentID.flatMap { assets?.agents[$0]?.displayName } ?? String(localized: "Picking"))
								.font(.caption2.weight(isSelected ? .bold : .medium))
								.foregroundStyle(isSelected ? .primary : .secondary)
								.lineLimit(1)
								.frame(maxWidth: 52)
						}
					}
					.buttonStyle(.plain)
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, isCompact ? 6 : 10)
		}
		.background(Color.secondaryGroupedBackground)
	}
	
	@ViewBuilder
	private var content: some View {
		switch lobbyIntel.loadoutsState {
		case .idle, .loading:
			VStack(spacing: 12) {
				ProgressView()
				Text("Loading match loadouts...")
					.font(.subheadline)
					.foregroundStyle(.secondary)
			}
			.frame(maxWidth: .infinity, maxHeight: .infinity)
			
		case .failed(let message):
			VStack(spacing: 12) {
				Image(systemName: "exclamationmark.triangle.fill")
					.font(.title2)
					.foregroundStyle(.orange)
				Text("Couldn't Load Loadouts")
					.font(.headline)
				Text(message)
					.font(.caption)
					.foregroundStyle(.secondary)
					.multilineTextAlignment(.center)
					.padding(.horizontal, 24)
				Button("Retry") {
					Task {
						await load { client in
							await lobbyIntel.loadMatchLoadouts(
								matchID: matchID,
								players: players.map { ($0.id, $0.agentID) },
								inPregame: inPregame,
								using: client,
								force: true
							)
						}
					}
				}
				.buttonStyle(.borderedProminent)
			}
			.frame(maxWidth: .infinity, maxHeight: .infinity)
			
		case .loaded:
			if let selectedPlayer, let playerLoadout = lobbyIntel.loadout(for: selectedPlayer.id) {
				ScrollView {
					LazyVStack(alignment: .leading, spacing: 18) {
						PlayerIdentityHeader(
							player: selectedPlayer,
							onInspectCard: { card in
								inspectedCard = PlayerCardSelection(card: card)
							}
						)
						
						let groups = weaponGroups(for: playerLoadout)
						if groups.isEmpty {
							Text("No weapon loadout data available for this player.")
								.font(.subheadline)
								.foregroundStyle(.secondary)
								.frame(maxWidth: .infinity, alignment: .center)
								.padding(.vertical, 32)
						} else {
							ForEach(groups) { group in
								VStack(alignment: .leading, spacing: 8) {
									ReconSectionHeader(group.title) {
										Text("\(group.guns.count)")
											.font(.caption.weight(.bold).monospacedDigit())
											.foregroundStyle(.secondary)
									}
									
									LazyVGrid(columns: columns, spacing: 10) {
										ForEach(group.guns, id: \.weaponID) { gun in
											InspectorGunCard(
												gun: gun,
												onInspectBuddy: { buddy, level in
													inspectedBuddy = BuddySelection(buddy: buddy, level: level)
												}
											)
										}
									}
								}
							}
						}
						
						if !playerLoadout.sprays.isEmpty {
							SpraysSection(
								sprayIDs: playerLoadout.sprays,
								onInspectSpray: { spray in
									inspectedSpray = SpraySelection(spray: spray)
								}
							)
						}
					}
					.padding(16)
				}
				.id(selectedPlayer.id)
			} else {
				VStack(spacing: 8) {
					Image(systemName: "tray")
						.font(.title2)
						.foregroundStyle(.secondary)
					Text("No Loadout Found")
						.font(.headline)
					Text(inPregame
						? LocalizedStringKey("Loadouts appear once players lock in or load into agent select.")
						: LocalizedStringKey("This player's loadout was not returned by the match server."))
						.font(.caption)
						.foregroundStyle(.secondary)
						.multilineTextAlignment(.center)
						.padding(.horizontal, 24)
				}
				.frame(maxWidth: .infinity, maxHeight: .infinity)
				.padding()
			}
		}
	}
	
	private struct WeaponGroup: Identifiable {
		let id: String
		let title: LocalizedStringKey
		let guns: [LivePlayerLoadout.EquippedGun]
	}
	
	private func weaponGroups(for loadout: LivePlayerLoadout) -> [WeaponGroup] {
		let orderedGuns = Weapon.ID.orderInCollection.compactMap { loadout.guns[$0] }
		guard let assets else {
			return orderedGuns.isEmpty ? [] : [WeaponGroup(id: "all", title: "Arsenal", guns: orderedGuns)]
		}
		
		var remaining = Set(orderedGuns.map(\.weaponID))
		var groups: [WeaponGroup] = []
		for spec in Self.categorySpecs {
			let matching = orderedGuns.filter { gun in
				guard let weapon = assets.weapons[gun.weaponID] else { return false }
				return spec.categories.contains(weapon.category)
			}
			if !matching.isEmpty {
				groups.append(WeaponGroup(id: spec.id, title: spec.title, guns: matching))
				remaining.subtract(matching.map(\.weaponID))
			}
		}
		
		let leftovers = orderedGuns.filter { remaining.contains($0.weaponID) }
		if !leftovers.isEmpty {
			groups.append(WeaponGroup(id: "other", title: "Other", guns: leftovers))
		}
		return groups
	}
	
	private struct PlayerIdentityHeader: View {
		let player: InspectorPlayer
		let onInspectCard: (PlayerCardInfo) -> Void
		
		@LocalData private var playerUser: User?
		@Environment(\.assets) private var assets
		@Environment(\.shouldAnonymize) private var shouldAnonymize
		@Environment(\.colorScheme) private var colorScheme
		@AppStorage(AppSettings.PrivacyKeys.streamerMode) private var streamerMode = false
		
		init(player: InspectorPlayer, onInspectCard: @escaping (PlayerCardInfo) -> Void) {
			self.player = player
			self.onInspectCard = onInspectCard
			self._playerUser = .init(id: player.id)
		}
		
		var body: some View {
			let tint: Color = player.isSelf ? .valorantSelf : (player.isAlly ? .valorantBlue : .valorantRed)
			let cardInfo = player.identity.flatMap { assets?.playerCards[$0.cardID] }
			let agentInfo = player.agentID.flatMap { assets?.agents[$0] }
			
			HStack(spacing: 12) {
				Button {
					if let cardInfo {
						onInspectCard(cardInfo)
					}
				} label: {
					Group {
						if let cardID = player.identity?.cardID {
							PlayerCardImage.small(cardID)
						} else {
							Image(systemName: "questionmark")
								.font(.title3.weight(.bold))
								.foregroundStyle(.secondary)
								.frame(maxWidth: .infinity, maxHeight: .infinity)
								.background(tint.opacity(Double(0.18)))
						}
					}
					.frame(width: 52, height: 52)
					.clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
					.overlay(
						RoundedRectangle(cornerRadius: 10, style: .continuous)
							.strokeBorder(tint.opacity(Double(0.6)), lineWidth: 1.5)
					)
				}
				.buttonStyle(.plain)
				.disabled(cardInfo == nil)
				
				VStack(alignment: .leading, spacing: 3) {
					if !shouldAnonymize(player.id), let playerUser {
						NavigationLink {
							MatchListView(userID: player.id)
						} label: {
							HStack(spacing: 4) {
								if streamerMode {
									Text(verbatim: "•••••")
										.font(.headline)
										.foregroundStyle(.primary)
										.lineLimit(1)
									Text(verbatim: "#••••")
										.font(.subheadline)
										.foregroundStyle(.secondary)
										.lineLimit(1)
								} else {
									Text(playerUser.gameName)
										.font(.headline)
										.foregroundStyle(.primary)
										.lineLimit(1)
									Text("#\(playerUser.tagLine)")
										.font(.subheadline)
										.foregroundStyle(.secondary)
										.lineLimit(1)
								}
								Image(systemName: "chevron.right")
									.font(.caption2.weight(.semibold))
									.foregroundStyle(.tertiary)
							}
						}
						.buttonStyle(.plain)
					} else if let agentInfo {
						Text(agentInfo.displayName)
							.font(.headline)
					}
					
					HStack(spacing: 6) {
						if let agentInfo {
							NavigationLink {
								AgentInfoView(agent: agentInfo)
							} label: {
								Text(agentInfo.displayName)
									.font(.caption.weight(.semibold))
									.foregroundStyle(tint)
							}
							.buttonStyle(.plain)
						}
						
						if let titleID = player.identity?.titleID,
						   let title = assets?.playerTitles[titleID]?.titleText {
							if agentInfo != nil {
								Text("·")
									.font(.caption)
									.foregroundStyle(.secondary)
							}
							Text(title)
								.font(.caption)
								.foregroundStyle(.secondary)
								.lineLimit(1)
						} else if agentInfo == nil && !player.isAlly {
							Text("Selecting…")
								.font(.caption)
								.foregroundStyle(.secondary)
						}
					}
				}
				
				Spacer()
			}
			.padding(12)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
			.withLocalData($playerUser, id: player.id)
		}
	}
	
	private struct InspectorGunCard: View {
		let gun: LivePlayerLoadout.EquippedGun
		let onInspectBuddy: (BuddyInfo, BuddyLevel) -> Void
		
		@Environment(\.assets) private var assets
		@Environment(\.colorScheme) private var colorScheme
		
		var body: some View {
			let weapon = assets?.weapons[gun.weaponID]
			let resolvedSkin = gun.skinLevelID.flatMap { assets?.resolveSkin($0) }
			let chroma = resolvedSkin?.chroma(gun.chromaID)
			let icon = chroma?.fullRender ?? chroma?.displayIcon ?? resolvedSkin?.displayIcon ?? weapon?.displayIcon
			let tier = resolvedSkin?.skin.contentTierID.flatMap { assets?.contentTiers[$0] }
			let tierColor = tier?.color?.opaque()
			let resolvedBuddy: (info: BuddyInfo, level: BuddyLevel)? = gun.buddyLevelID.flatMap { levelID -> (info: BuddyInfo, level: BuddyLevel)? in
				let info: BuddyInfo? = {
					if let buddyID = assets?.buddiesByLevelID[levelID],
					   let found = assets?.buddies[buddyID] {
						return found
					}
					return assets?.buddies[Weapon.Buddy.ID(rawID: levelID.rawID)]
				}()
				guard let info else { return nil }
				let rawLevel = info.levels.first(where: { $0.id == levelID }) ?? info.levels.first
				guard let rawLevel else { return nil }
				return (info: info, level: BuddyLevel(id: rawLevel.id, buddy: info))
			}
			
			ZStack(alignment: .bottomTrailing) {
				cardDestination(weapon: weapon, skin: resolvedSkin?.skin) {
					VStack(alignment: .leading, spacing: 8) {
						HStack(spacing: 6) {
							Text(weapon?.displayName ?? String(localized: "Weapon"))
								.font(.caption.weight(.semibold))
								.foregroundStyle(.secondary)
								.lineLimit(1)
							
							Spacer(minLength: 4)
							
							if let tier {
								tier.displayIcon.view(bucket: .icon)
									.frame(width: 14, height: 14)
							}
						}
						
						Group {
							if let icon {
								icon.view(bucket: .icon)
							} else {
								Color.clear
							}
						}
						.frame(height: 60)
						.frame(maxWidth: .infinity)
						
						Text(resolvedSkin?.skin.displayName ?? weapon?.displayName ?? String(localized: "Standard"))
							.font(.caption.weight(.semibold))
							.foregroundStyle(.primary)
							.lineLimit(1)
					}
					.padding(12)
					.frame(maxWidth: .infinity, alignment: .leading)
					.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: tierColor)
				}
				
				if let resolvedBuddy {
					Button {
						onInspectBuddy(resolvedBuddy.info, resolvedBuddy.level)
					} label: {
						resolvedBuddy.info.displayIcon.view(bucket: .icon)
							.frame(width: 24, height: 24)
							.padding(3)
							.background(
								Color.tertiaryGroupedBackground.opacity(Double(0.95)),
								in: RoundedRectangle(cornerRadius: 6, style: .continuous)
							)
							.overlay(
								RoundedRectangle(cornerRadius: 6, style: .continuous)
									.strokeBorder(Color.primary.opacity(Double(0.12)), lineWidth: 0.75)
							)
					}
					.buttonStyle(.plain)
					.padding(.trailing, 12)
					.padding(.bottom, 34)
				}
			}
		}
		
		@ViewBuilder
		private func cardDestination<Label: View>(
			weapon: WeaponInfo?,
			skin: WeaponSkin?,
			@ViewBuilder label: () -> Label
		) -> some View {
			if let skin {
				NavigationLink {
					SkinDetailsView(skin: skin)
				} label: {
					label()
				}
				.buttonStyle(.reconCardPress)
			} else if let weapon {
				NavigationLink {
					WeaponInfoView(weapon: weapon)
				} label: {
					label()
				}
				.buttonStyle(.reconCardPress)
			} else {
				label()
			}
		}
	}
	
	private struct SpraysSection: View {
		let sprayIDs: [Spray.ID]
		let onInspectSpray: (SprayInfo) -> Void
		
		@Environment(\.assets) private var assets
		@Environment(\.colorScheme) private var colorScheme
		
		private let sprayColumns = [
			GridItem(.flexible(), spacing: 10),
			GridItem(.flexible(), spacing: 10),
			GridItem(.flexible(), spacing: 10),
			GridItem(.flexible(), spacing: 10),
		]
		
		var body: some View {
			VStack(alignment: .leading, spacing: 8) {
				ReconSectionHeader("Sprays") {
					Text("\(sprayIDs.count)")
						.font(.caption.weight(.bold).monospacedDigit())
						.foregroundStyle(.secondary)
				}
				
				LazyVGrid(columns: sprayColumns, spacing: 10) {
					ForEach(Array(sprayIDs.enumerated()), id: \.offset) { _, sprayID in
						let spray = assets?.sprays[sprayID]
						let icon = spray?.bestIcon
						Button {
							if let spray {
								onInspectSpray(spray)
							}
						} label: {
							VStack(spacing: 4) {
								Group {
									if let icon {
										icon.view(bucket: .icon)
									} else {
										Color.clear
									}
								}
								.frame(height: 52)
								
								Text(spray?.displayName ?? String(localized: "Spray"))
									.font(.caption2)
									.foregroundStyle(.secondary)
									.lineLimit(1)
							}
							.padding(8)
							.frame(maxWidth: .infinity)
							.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme)
						}
						.buttonStyle(.reconCardPress)
						.disabled(spray == nil)
					}
				}
			}
		}
	}
	
	private struct SprayInspectorSheet: View {
		let spray: SprayInfo
		
		@Environment(\.dismiss) private var dismiss
		@Environment(\.colorScheme) private var colorScheme
		
		var body: some View {
			NavigationStack {
				VStack(spacing: 20) {
					Spacer()
					
					spray.bestIcon.view(bucket: .medium)
						.frame(maxWidth: 260, maxHeight: 260)
						.padding(20)
						.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
					
					VStack(spacing: 6) {
						Text(spray.displayName)
							.font(.title3.weight(.bold))
							.multilineTextAlignment(.center)
						
						if let category = spray.category {
							Group {
								if category == .contextual {
									Text("Contextual")
								} else {
									Text(LocalizedStringKey(category.rawValue))
								}
							}
							.font(.caption.weight(.semibold))
							.foregroundStyle(.secondary)
						}
					}
					
					Spacer()
				}
				.padding()
				.frame(maxWidth: .infinity, maxHeight: .infinity)
				.background(Color.groupedBackground.ignoresSafeArea())
				.navigationTitle("Spray")
				.navigationBarTitleDisplayMode(.inline)
				.toolbar {
					ToolbarItem(placement: .topBarTrailing) {
						Button("Done") {
							dismiss()
						}
						.fontWeight(.semibold)
					}
				}
			}
			.presentationDetents([.medium])
		}
	}
}
