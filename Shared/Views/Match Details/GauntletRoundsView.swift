import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct GauntletRoundsView: View {
	private enum ScopeMode: String, CaseIterable, Identifiable {
		case focusedTeam = "Focused Team"
		case allArenas = "All Arenas"
		var id: String { rawValue }
		
		var localizedTitle: String {
			switch self {
			case .focusedTeam: return String(localized: "Focused Team")
			case .allArenas: return String(localized: "All Arenas")
			}
		}
	}
	
	let data: MatchViewData
	let analytics: MatchAnalytics
	let focusedPlayer: Player
	var resolvedUsers: [Player.ID: User] = [:]
	
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.shouldAnonymize) private var shouldAnonymize
	
	@State private var scopeMode: ScopeMode = .focusedTeam
	@State private var selectedRoundNumber: Int = 0
	@State private var didInitializeRound = false
	
	private var gauntlet: GauntletMatchAnalytics? {
		analytics.gauntlet
	}
	
	private var playersByID: [Player.ID: Player] {
		Dictionary(uniqueKeysWithValues: data.details.players.map { ($0.id, $0) })
	}
	
	private var playersByTeam: [Team.ID: [Player]] {
		Dictionary(grouping: data.details.players, by: \.teamID)
	}
	
	var body: some View {
		if let gauntlet, !gauntlet.rounds.isEmpty {
			let selectedRound = gauntlet.roundSummary(for: selectedRoundNumber) ?? gauntlet.rounds.first
			
			VStack(alignment: .leading, spacing: 14) {
				ReconSegmentedBar(
					options: ScopeMode.allCases,
					selection: $scopeMode,
					label: \.localizedTitle
				)
				
				teamStandingsTimelineCard(gauntlet: gauntlet)
				
				roundSelectorStrip(gauntlet: gauntlet)
				
				if let selectedRound {
					selectedRoundDetailSection(round: selectedRound, gauntlet: gauntlet)
				}
				
				allRoundsSummarySection(gauntlet: gauntlet)
			}
			.padding(.bottom, 72)
			.onAppear {
				initializeDefaultRound(gauntlet: gauntlet)
			}
			.onChange(of: focusedPlayer.id) { _ in
				didInitializeRound = false
				initializeDefaultRound(gauntlet: gauntlet)
			}
		} else {
			Text("No Gauntlet round data available for this match.")
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.frame(maxWidth: .infinity)
				.padding(24)
				.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		}
	}
	
	// MARK: - Standings & Elimination Strip
	
	private func teamStandingsTimelineCard(gauntlet: GauntletMatchAnalytics) -> some View {
		VStack(alignment: .leading, spacing: 10) {
			HStack {
				Text("TEAM ELIMINATION & FINAL HP")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
				Spacer()
				if gauntlet.rounds.count == 1 {
					Text("1 Round")
						.font(.caption2.weight(.semibold).monospacedDigit())
						.foregroundStyle(.secondary)
				} else {
					Text("\(gauntlet.rounds.count) Rounds")
						.font(.caption2.weight(.semibold).monospacedDigit())
						.foregroundStyle(.secondary)
				}
			}
			.padding(.horizontal, 4)
			
			ScrollView(.horizontal, showsIndicators: false) {
				HStack(spacing: 8) {
					ForEach(gauntlet.orderedTeamSummaries) { team in
						let teamColor = data.relativeColor(of: team.teamID) ?? .valorantRed
						let isFocused = team.teamID == focusedPlayer.teamID
						let endingHP = team.endingHealth ?? 0
						
						Button {
							if let last = team.lastActiveRoundNumber {
								withAnimation(.easeInOut(duration: Double(0.18))) {
									selectedRoundNumber = last
									scopeMode = .allArenas
								}
							}
						} label: {
							VStack(alignment: .leading, spacing: 6) {
								HStack(spacing: 6) {
									if let mascot = team.teamID.gauntletMascotAssetName {
										Image.bundledAsset(mascot)
											.resizable()
											.scaledToFit()
											.frame(width: 20, height: 20)
									}
									
									Text(PlacementFormatter.ordinal(team.placement))
										.font(.caption.weight(.bold))
										.foregroundStyle(team.placement == 1 ? teamColor : .primary)
										.fixedSize(horizontal: true, vertical: false)
									
									Spacer(minLength: 6)
									
									HStack(spacing: 3) {
										Image(systemName: endingHP > 0 ? "heart.fill" : "heart.slash")
											.scaledFont(size: 9, weight: .bold, relativeTo: .caption2, maxSize: 13)
										Text("\(endingHP)")
											.font(.caption2.weight(.bold).monospacedDigit())
											.lineLimit(1)
									}
									.fixedSize(horizontal: true, vertical: false)
									.foregroundStyle(endingHP > 0 ? Color(red: Double(0.22), green: Double(0.84), blue: Double(0.56)) : .secondary)
								}
								
								Text(team.teamID.gauntletDisplayName ?? team.teamID.rawID)
									.font(.caption2.weight(.semibold))
									.foregroundStyle(.primary)
									.lineLimit(1)
									.fixedSize(horizontal: true, vertical: false)
								
								HStack(spacing: 4) {
									Text("\(team.roundsWon)W")
										.scaledFont(size: 10, weight: .semibold, relativeTo: .caption2, maxSize: 14, monospacedDigit: true)
										.foregroundStyle(.secondary)
									if endingHP == 0, let last = team.lastActiveRoundNumber {
										Text("• Elim R\(last + 1)")
											.scaledFont(size: 10, weight: .medium, relativeTo: .caption2, maxSize: 14, monospacedDigit: true)
											.foregroundStyle(Color.valorantRed)
									} else if team.placement == 1 {
										Text("• Winner")
											.scaledFont(size: 10, weight: .bold, relativeTo: .caption2, maxSize: 14)
											.foregroundStyle(teamColor)
									}
								}
								.fixedSize(horizontal: true, vertical: false)
							}
							.padding(10)
							.frame(minWidth: 136, alignment: .leading)
							.background(
								isFocused ? Color.valorantSelf.opacity(Double(0.12)) : Color.secondaryGroupedBackground,
								in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous)
							)
							.overlay(
								RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous)
									.strokeBorder(
										isFocused ? Color.valorantSelf.opacity(Double(0.8)) : teamColor.opacity(Double(0.35)),
										lineWidth: isFocused ? 1.4 : 0.75
									)
							)
						}
						.buttonStyle(.plain)
					}
				}
			}
		}
	}
	
	// MARK: - Round Pill Selector
	
	private func roundSelectorStrip(gauntlet: GauntletMatchAnalytics) -> some View {
		ScrollViewReader { proxy in
			ScrollView(.horizontal, showsIndicators: false) {
				HStack(spacing: 6) {
					ForEach(gauntlet.rounds) { round in
						let isSelected = round.roundNumber == selectedRoundNumber
						let arena = round.arena(for: focusedPlayer.teamID)
						let pillColor: Color = {
							if scopeMode == .allArenas {
								return Color.accentColor
							}
							guard let arena else { return .secondary }
							if arena.winningTeamID == focusedPlayer.teamID { return .green }
							return Color.valorantRed
						}()
						let didPlay = (scopeMode == .allArenas) || (arena != nil)
						
						Button {
							withAnimation(.easeInOut(duration: Double(0.16))) {
								selectedRoundNumber = round.roundNumber
							}
						} label: {
							VStack(spacing: 2) {
								Text("R\(round.roundNumber + 1)")
									.font(.caption.weight(.bold).monospacedDigit())
								if scopeMode == .allArenas {
									Text("\(round.arenas.count)A")
										.scaledFont(size: 9, weight: .semibold, relativeTo: .caption2, maxSize: 13, monospacedDigit: true)
										.opacity(Double(0.75))
								} else if let arena {
									Text(arena.winningTeamID == focusedPlayer.teamID ? LocalizedStringKey("WIN") : LocalizedStringKey("LOSS"))
										.scaledFont(size: 8.5, weight: .bold, relativeTo: .caption2, maxSize: 11.5)
								} else {
									Text("—")
										.scaledFont(size: 9, weight: .medium, relativeTo: .caption2, maxSize: 13)
								}
							}
							.foregroundStyle(isSelected ? .white : (didPlay ? .primary : .secondary))
							.padding(.horizontal, 11)
							.padding(.vertical, 7)
							.background(
								isSelected
									? pillColor
									: (didPlay ? pillColor.opacity(Double(0.14)) : Color.tertiaryGroupedBackground.opacity(Double(0.55))),
								in: RoundedRectangle(cornerRadius: 10, style: .continuous)
							)
							.overlay(
								RoundedRectangle(cornerRadius: 10, style: .continuous)
									.strokeBorder(
										isSelected ? pillColor : Color.cardBorder(for: colorScheme),
										lineWidth: isSelected ? 1 : 0.5
									)
							)
							.opacity(didPlay || isSelected ? Double(1) : Double(0.6))
						}
						.buttonStyle(.plain)
						.id(round.roundNumber)
					}
				}
			}
			.onChange(of: selectedRoundNumber) { newValue in
				withAnimation {
					proxy.scrollTo(newValue, anchor: .center)
				}
			}
		}
	}
	
	// MARK: - Selected Round Breakdown
	
	@ViewBuilder
	private func selectedRoundDetailSection(
		round: GauntletRoundSummary,
		gauntlet: GauntletMatchAnalytics
	) -> some View {
		VStack(alignment: .leading, spacing: 10) {
			HStack(spacing: 8) {
				Text("ROUND \(round.roundNumber + 1)")
					.font(.caption.weight(.bold).monospacedDigit())
					.foregroundStyle(.secondary)
				
				if !round.ceremony.isEmpty,
				   !round.ceremony.localizedCaseInsensitiveContains("default") {
					Text(round.ceremony.replacingOccurrences(of: "Ceremony", with: ""))
						.font(.caption2.weight(.semibold))
						.foregroundStyle(Color.accentColor)
						.padding(.horizontal, 7)
						.padding(.vertical, 2)
						.background(Color.accentColor.opacity(Double(0.14)), in: Capsule())
				}
				
				if let fbID = round.firstBloodPlayer, let fbPlayer = playersByID[fbID] {
					HStack(spacing: 3) {
						Image(systemName: "bolt.fill")
							.scaledFont(size: 9, relativeTo: .caption2, maxSize: 13)
						Text("FB: \(playerDisplayName(fbPlayer))")
							.lineLimit(1)
					}
					.font(.caption2.weight(.semibold))
					.foregroundStyle(.orange)
					.padding(.horizontal, 7)
					.padding(.vertical, 2)
					.background(Color.orange.opacity(Double(0.15)), in: Capsule())
				}
				
				Spacer()
				
				if round.abilityKillCount > 0 {
					HStack(spacing: 3) {
						Image(systemName: "sparkles")
							.scaledFont(size: 9, relativeTo: .caption2, maxSize: 13)
						if round.abilityKillCount == 1 {
							Text("1 Ability Kill")
						} else {
							Text("\(round.abilityKillCount) Ability Kills")
						}
					}
					.font(.caption2.weight(.semibold))
					.foregroundStyle(Color.valorantBlue)
				}
			}
			.padding(.horizontal, 4)
			
			if scopeMode == .focusedTeam {
				if let focusedArena = round.arena(for: focusedPlayer.teamID) {
					arenaCard(arena: focusedArena, round: round, isFocusedHighlight: true)
				} else {
					VStack(spacing: 8) {
						Text("\(focusedPlayer.teamID.gauntletDisplayName ?? String(localized: "This team")) did not fight in Round \(round.roundNumber + 1)")
							.font(.subheadline.weight(.medium))
							.foregroundStyle(.secondary)
							.multilineTextAlignment(.center)
						Button {
							withAnimation {
								scopeMode = .allArenas
							}
						} label: {
							Text("Show All Arenas in R\(round.roundNumber + 1)")
								.font(.caption.weight(.semibold))
								.foregroundStyle(Color.accentColor)
								.padding(.horizontal, 12)
								.padding(.vertical, 7)
								.background(Color.accentColor.opacity(Double(0.14)), in: Capsule())
						}
						.buttonStyle(.plain)
					}
					.frame(maxWidth: .infinity)
					.padding(20)
					.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
				}
			} else {
				VStack(spacing: 18) {
					ForEach(Array(round.arenas.enumerated()), id: \.element.id) { index, arena in
						arenaCard(
							arena: arena,
							round: round,
							isFocusedHighlight: arena.teamIDs.contains(focusedPlayer.teamID),
							arenaIndex: index + 1
						)
					}
				}
				
				if !round.inactiveTeamIDs.isEmpty {
					HStack(spacing: 6) {
						Text("Inactive / Eliminated:")
							.font(.caption2.weight(.semibold))
							.foregroundStyle(.secondary)
						Text(
							round.inactiveTeamIDs
								.map { $0.gauntletDisplayName ?? $0.rawID }
								.joined(separator: ", ")
						)
						.font(.caption2)
						.foregroundStyle(.secondary)
					}
					.padding(.horizontal, 6)
				}
			}
		}
	}
	
	private func arenaCard(arena: GauntletArenaMatchup, round: GauntletRoundSummary, isFocusedHighlight: Bool, arenaIndex: Int? = nil) -> some View {
		let winnerColor = arena.winningTeamID.flatMap { data.relativeColor(of: $0) }
		return VStack(alignment: .leading, spacing: 12) {
			if let arenaIndex {
				HStack(spacing: 8) {
					Text("ARENA \(arenaIndex)")
						.scaledFont(size: 10.5, weight: .black, relativeTo: .caption2, maxSize: 14)
						.tracking(0.8)
						.foregroundStyle(.secondary)
					
					if isFocusedHighlight {
						Text("YOUR TEAM")
							.scaledFont(size: 9, weight: .black, relativeTo: .caption2, maxSize: 13)
							.foregroundStyle(Color.valorantSelf)
							.padding(.horizontal, 6)
							.padding(.vertical, 2)
							.background(Color.valorantSelf.opacity(Double(0.16)), in: Capsule())
					}
					
					Spacer()
					
					if let winID = arena.winningTeamID {
						HStack(spacing: 4) {
							Circle()
								.fill(winnerColor ?? .green)
								.frame(width: 6, height: 6)
							Text(winID.gauntletDisplayName ?? winID.rawID)
								.scaledFont(size: 10.5, weight: .bold, relativeTo: .caption2, maxSize: 14)
								.foregroundStyle(winnerColor ?? .primary)
								.fixedSize(horizontal: true, vertical: false)
						}
					}
				}
				.padding(.bottom, 2)
				
				Divider().opacity(Double(0.32))
			}
			
			// Matchup summary rows (full team names, kills & per-round HP transition)
			VStack(spacing: 6) {
				ForEach(Array(arena.teamIDs.enumerated()), id: \.element.rawID) { idx, teamID in
					arenaTeamMatchupRow(
						teamID: teamID,
						arena: arena,
						hpState: round.hpState(for: teamID)
					)
					if idx == 0 && arena.teamIDs.count == 2 {
						HStack(spacing: 8) {
							Rectangle()
								.fill(Color.primary.opacity(Double(0.08)))
								.frame(height: 1)
							Text("VS")
								.scaledFont(size: 9, weight: .black, relativeTo: .caption2, maxSize: 13)
								.foregroundStyle(.tertiary)
							Rectangle()
								.fill(Color.primary.opacity(Double(0.08)))
								.frame(height: 1)
						}
						.padding(.vertical, 1)
					}
				}
			}
			
			Divider().opacity(Double(0.25))
			
			// Player snapshots grouped by team in arena
			ForEach(arena.teamIDs, id: \.rawID) { teamID in
				let roster = (playersByTeam[teamID] ?? [])
					.sorted { (arena.playerStats[$0.id]?.combatScore ?? 0) > (arena.playerStats[$1.id]?.combatScore ?? 0) }
				let teamColor = data.relativeColor(of: teamID) ?? .valorantRed
				let hpState = round.hpState(for: teamID)
				
				VStack(alignment: .leading, spacing: 6) {
					HStack(spacing: 6) {
						Circle()
							.fill(teamColor)
							.frame(width: 7, height: 7)
						Text(teamID.gauntletDisplayName ?? teamID.rawID)
							.font(.caption.weight(.bold))
							.foregroundStyle(teamColor)
							.fixedSize(horizontal: true, vertical: false)
						if arena.winningTeamID == teamID {
							Text("WON")
								.scaledFont(size: 9, weight: .black, relativeTo: .caption2, maxSize: 13)
								.foregroundStyle(.green)
								.padding(.horizontal, 6)
								.padding(.vertical, 1.5)
								.background(Color.green.opacity(Double(0.16)), in: Capsule())
						} else if arena.eliminatedTeams.contains(teamID) {
							Text("ELIM")
								.scaledFont(size: 9, weight: .bold, relativeTo: .caption2, maxSize: 13)
								.foregroundStyle(Color.valorantRed)
								.padding(.horizontal, 6)
								.padding(.vertical, 1.5)
								.background(Color.valorantRed.opacity(Double(0.14)), in: Capsule())
						}
						Spacer()
						if let hpState {
							hpTransitionBadge(hpState)
						}
						Text("\(arena.damageByTeam[teamID] ?? 0) DMG")
							.font(.caption2.weight(.semibold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
					
					ForEach(roster) { player in
						if let snap = arena.playerStats[player.id] {
							playerArenaRow(player: player, snapshot: snap)
						}
					}
				}
			}
			
			if !arena.killEvents.isEmpty {
				Divider().opacity(Double(0.25))
				
				VStack(alignment: .leading, spacing: 6) {
					Text("ARENA KILLFEED")
						.scaledFont(size: 10, weight: .bold, relativeTo: .caption2, maxSize: 14)
						.foregroundStyle(.secondary)
					
					ForEach(arena.killEvents) { event in
						killfeedRow(event)
					}
				}
			}
		}
		.padding(14)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
		.overlay(
			RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
				.strokeBorder(
					isFocusedHighlight
						? Color.valorantSelf.opacity(Double(0.75))
						: (colorScheme == .dark ? Color.white.opacity(Double(0.14)) : Color.black.opacity(Double(0.10))),
					lineWidth: isFocusedHighlight ? 1.5 : 1.0
				)
		)
		.shadow(color: .black.opacity(Double(colorScheme == .dark ? 0.28 : 0.06)), radius: 8, y: 3)
	}
	
	private func arenaTeamMatchupRow(teamID: Team.ID, arena: GauntletArenaMatchup, hpState: GauntletRoundHPState?) -> some View {
		let teamColor = data.relativeColor(of: teamID) ?? .valorantRed
		let isWinner = arena.winningTeamID == teamID
		let kills = arena.killsByTeam[teamID] ?? 0
		
		return HStack(spacing: 8) {
			if let mascot = teamID.gauntletMascotAssetName {
				Image.bundledAsset(mascot)
					.resizable()
					.scaledToFit()
					.frame(width: 24, height: 24)
			}
			
			VStack(alignment: .leading, spacing: 1) {
				Text(teamID.gauntletDisplayName ?? teamID.rawID)
					.font(.subheadline.weight(.bold))
					.foregroundStyle(isWinner ? teamColor : .primary)
					.lineLimit(1)
					.fixedSize(horizontal: true, vertical: false)
				Text("\(arena.damageByTeam[teamID] ?? 0) dmg • \(arena.deathsByTeam[teamID] ?? 0) deaths")
					.scaledFont(size: 10, relativeTo: .caption2, maxSize: 14, monospacedDigit: true)
					.foregroundStyle(.secondary)
					.lineLimit(1)
					.fixedSize(horizontal: true, vertical: false)
			}
			
			Spacer(minLength: 6)
			
			if let hpState {
				hpTransitionBadge(hpState)
			}
			
			Text("\(kills)")
				.font(.title3.weight(.black).monospacedDigit())
				.foregroundStyle(isWinner ? teamColor : .secondary)
				.frame(minWidth: 22, alignment: .trailing)
		}
	}
	
	private func hpTransitionBadge(_ hp: GauntletRoundHPState) -> some View {
		let lost = hp.delta < 0
		let tint: Color = lost ? Color.valorantRed : Color(red: Double(0.22), green: Double(0.84), blue: Double(0.56))
		return HStack(spacing: 3) {
			Image(systemName: hp.after == 0 ? "heart.slash.fill" : "heart.fill")
				.scaledFont(size: 9, weight: .bold, relativeTo: .caption2, maxSize: 13)
			Text(hp.formattedTransition)
				.font(.caption2.weight(.bold).monospacedDigit())
				.lineLimit(1)
		}
		.fixedSize(horizontal: true, vertical: false)
		.foregroundStyle(tint)
		.padding(.horizontal, 7)
		.padding(.vertical, 3)
		.background(tint.opacity(Double(0.14)), in: Capsule())
	}
	
	private func playerArenaRow(player: Player, snapshot: GauntletRoundPlayerSnapshot) -> some View {
		let isFocused = player.id == focusedPlayer.id
		return HStack(spacing: 8) {
			if let agentID = player.agentID {
				AgentImage.icon(
					agentID,
					teamID: player.teamID,
					isOVariant: data.isGauntletOVariant(for: player)
				)
				.frame(width: 24, height: 24)
				.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
			}
			
			VStack(alignment: .leading, spacing: 1) {
				HStack(spacing: 4) {
					Text(playerDisplayName(player))
						.font(.caption.weight(isFocused ? .bold : .semibold))
						.foregroundStyle(isFocused ? Color.valorantSelf : .primary)
						.lineLimit(1)
					
					if snapshot.isFirstBlood {
						Text("FB")
							.scaledFont(size: 8.5, weight: .black, relativeTo: .caption2, maxSize: 11.5)
							.foregroundStyle(.white)
							.padding(.horizontal, 4)
							.padding(.vertical, 1)
							.background(Color.orange, in: Capsule())
					}
					
					if snapshot.abilityKills > 0 {
						HStack(spacing: 2) {
							Image(systemName: "sparkles")
							Text("\(snapshot.abilityKills)")
						}
						.scaledFont(size: 8.5, weight: .bold, relativeTo: .caption2, maxSize: 11.5)
						.foregroundStyle(Color.valorantBlue)
						.padding(.horizontal, 4)
						.padding(.vertical, 1)
						.background(Color.valorantBlue.opacity(Double(0.15)), in: Capsule())
					}
				}
				
				HStack(spacing: 6) {
					if let weaponID = snapshot.weaponID {
						WeaponImage.killStreamIcon(weaponID)
							.scaledToFit()
							.foregroundStyle(.secondary)
							.frame(height: 11)
					}
					if snapshot.loadoutValue > 0 {
						Text("\(snapshot.loadoutValue)")
							.scaledFont(size: 9.5, relativeTo: .caption2, maxSize: 13, monospacedDigit: true)
							.foregroundStyle(.secondary)
					}
				}
			}
			
			Spacer(minLength: 4)
			
			VStack(alignment: .trailing, spacing: 1) {
				Text("\(snapshot.kills)/\(snapshot.deaths)/\(snapshot.assists)")
					.font(.caption.weight(.bold).monospacedDigit())
				HStack(spacing: 4) {
					Text("\(snapshot.damageDealt) dmg")
					if let hs = snapshot.headshotPercentage {
						Text("• \(hs)% HS")
					}
				}
				.scaledFont(size: 9.5, relativeTo: .caption2, maxSize: 13, monospacedDigit: true)
				.foregroundStyle(.secondary)
			}
		}
		.padding(.horizontal, 8)
		.padding(.vertical, 6)
		.background(
			isFocused ? Color.valorantSelf.opacity(Double(0.1)) : Color.tertiaryGroupedBackground.opacity(Double(0.5)),
			in: RoundedRectangle(cornerRadius: 8, style: .continuous)
		)
	}
	
	private func killfeedRow(_ event: GauntletKillEvent) -> some View {
		let killer = playersByID[event.killer]
		let victim = playersByID[event.victim]
		let totalSecs = max(0, event.roundTimeMillis / 1000)
		let timeText = String(format: "%d:%02d", totalSecs / 60, totalSecs % 60)
		let killerTeamColor = data.relativeColor(of: event.killerTeamID) ?? .valorantBlue
		let victimTeamColor = data.relativeColor(of: event.victimTeamID) ?? .valorantRed
		
		return HStack(spacing: 6) {
			Text(timeText)
				.scaledFont(size: 10, weight: .semibold, relativeTo: .caption2, maxSize: 14, monospacedDigit: true)
				.foregroundStyle(.secondary)
				.frame(width: 30, alignment: .leading)
			
			if let killer, let agentID = killer.agentID {
				AgentImage.icon(agentID, teamID: killer.teamID, isOVariant: data.isGauntletOVariant(for: killer))
					.frame(width: 16, height: 16)
					.clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
			}
			Text(killer.map(playerDisplayName) ?? String(localized: "Unknown"))
				.font(.caption2.weight(.semibold))
				.foregroundStyle(killerTeamColor)
				.lineLimit(1)
			
			Spacer(minLength: 2)
			
			Group {
				if let weaponID = event.weaponID {
					WeaponImage.killStreamIcon(weaponID)
						.scaledToFit()
						.foregroundStyle(.secondary)
						.frame(height: 13)
						.frame(maxWidth: 42)
				} else if event.isAbilityKill {
					Image(systemName: "sparkles")
						.scaledFont(size: 10, weight: .bold, relativeTo: .caption2, maxSize: 14)
						.foregroundStyle(Color.valorantBlue)
				} else {
					Image(systemName: "arrow.right")
						.scaledFont(size: 9, relativeTo: .caption2, maxSize: 13)
						.foregroundStyle(.secondary)
				}
			}
			
			Spacer(minLength: 2)
			
			Text(victim.map(playerDisplayName) ?? String(localized: "Unknown"))
				.font(.caption2.weight(.semibold))
				.foregroundStyle(victimTeamColor)
				.lineLimit(1)
			if let victim, let agentID = victim.agentID {
				AgentImage.icon(agentID, teamID: victim.teamID, isOVariant: data.isGauntletOVariant(for: victim))
					.frame(width: 16, height: 16)
					.clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
			}
		}
		.padding(.horizontal, 8)
		.padding(.vertical, 5)
		.background(Color.tertiaryGroupedBackground.opacity(Double(0.45)), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
	}
	
	// MARK: - All Rounds Quick List
	
	private func allRoundsSummarySection(gauntlet: GauntletMatchAnalytics) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			Text("ROUND-BY-ROUND LOG")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.secondary)
				.padding(.horizontal, 4)
			
			VStack(spacing: 0) {
				ForEach(Array(gauntlet.rounds.enumerated()), id: \.element.id) { idx, round in
					let arena = round.arena(for: focusedPlayer.teamID)
					let isSelected = round.roundNumber == selectedRoundNumber
					
					Button {
						withAnimation(.easeInOut(duration: Double(0.16))) {
							selectedRoundNumber = round.roundNumber
						}
					} label: {
						HStack(spacing: 10) {
							Text("R\(round.roundNumber + 1)")
								.font(.caption.weight(.bold).monospacedDigit())
								.foregroundStyle(isSelected ? Color.accentColor : .primary)
								.frame(width: 28, alignment: .leading)
							
							if let arena {
								let oppID = arena.teamIDs.first { $0 != focusedPlayer.teamID }
								let hpState = round.hpState(for: focusedPlayer.teamID)
								if let oppID, let mascot = oppID.gauntletMascotAssetName {
									Image.bundledAsset(mascot)
										.resizable()
										.scaledToFit()
										.frame(width: 18, height: 18)
								}
								
								VStack(alignment: .leading, spacing: 1) {
									Text("vs \(oppID?.gauntletDisplayName ?? String(localized: "Arena"))")
										.font(.caption.weight(.semibold))
										.foregroundStyle(.primary)
										.lineLimit(1)
										.fixedSize(horizontal: true, vertical: false)
									if let snap = arena.playerStats[focusedPlayer.id] {
										Text("\(snap.kills)/\(snap.deaths)/\(snap.assists) • \(snap.damageDealt) dmg")
											.font(.caption2.monospacedDigit())
											.foregroundStyle(.secondary)
									}
								}
								
								Spacer(minLength: 6)
								
								if let hpState {
									hpTransitionBadge(hpState)
								}
								
								Text(arena.winningTeamID == focusedPlayer.teamID ? LocalizedStringKey("WIN") : LocalizedStringKey("LOSS"))
									.scaledFont(size: 9.5, weight: .bold, relativeTo: .caption2, maxSize: 13)
									.foregroundStyle(arena.winningTeamID == focusedPlayer.teamID ? .green : Color.valorantRed)
									.frame(width: 32, alignment: .trailing)
							} else {
								Text("\(round.arenas.count) arenas fought • \(round.totalKills) kills")
									.font(.caption)
									.foregroundStyle(.secondary)
								Spacer()
								Text("BYE / OUT")
									.scaledFont(size: 9, weight: .semibold, relativeTo: .caption2, maxSize: 13)
									.foregroundStyle(.tertiary)
							}
						}
						.padding(.horizontal, 12)
						.padding(.vertical, 10)
						.background(isSelected ? Color.accentColor.opacity(Double(0.08)) : Color.clear)
						.contentShape(Rectangle())
					}
					.buttonStyle(.plain)
					
					if idx < gauntlet.rounds.count - 1 {
						Divider().opacity(Double(0.22)).padding(.leading, 12)
					}
				}
			}
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		}
	}
	
	// MARK: - Helpers
	
	private func initializeDefaultRound(gauntlet: GauntletMatchAnalytics) {
		guard !didInitializeRound else { return }
		didInitializeRound = true
		if let teamRound = gauntlet.rounds.first(where: { $0.arena(for: focusedPlayer.teamID) != nil }) {
			selectedRoundNumber = teamRound.roundNumber
		} else if let first = gauntlet.rounds.first {
			selectedRoundNumber = first.roundNumber
		}
	}
	
	private func playerDisplayName(_ player: Player) -> String {
		if shouldAnonymize(player.id) { return String(localized: "Player") }
		return player.resolvedDisplayName(using: resolvedUsers)
	}
}
