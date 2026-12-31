import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct SquadRosterSelectorCard: View {
	@Binding var selectedTeammateIDs: [User.ID]
	@Binding var searchText: String
	let squads: [SquadPerformanceReport]
	let candidates: [CandidateTeammate]
	let selectedIDsSet: Set<User.ID>
	
	@Environment(\.colorScheme) private var colorScheme
	@State private var showAllCandidates = false
	
	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			ReconSectionHeader("Squad Roster", systemImage: "person.3.fill", tint: .accentColor) {
				Text("\(1 + selectedTeammateIDs.count) / 5 Players")
					.font(.caption2.weight(.bold).monospacedDigit())
					.foregroundStyle(selectedTeammateIDs.count == 4 ? Color.valorantPositive : Color.accentColor)
					.padding(.horizontal, 8)
					.padding(.vertical, 3)
					.background(
						(selectedTeammateIDs.count == 4 ? Color.valorantPositive : Color.accentColor).opacity(Double(0.14)),
						in: Capsule()
					)
			}
			
			VStack(alignment: .leading, spacing: 10) {
				if !squads.isEmpty {
					VStack(alignment: .leading, spacing: 6) {
						Text("Saved Stacks")
							.font(.caption2.weight(.semibold))
							.foregroundStyle(.secondary)
						LazyVGrid(columns: [GridItem(.adaptive(minimum: 105), spacing: 6)], alignment: .leading, spacing: 6) {
							ForEach(squads) { squad in
								let squadIDs = Array(squad.memberIDs.prefix(4))
								let isActive = Set(squadIDs) == Set(selectedTeammateIDs)
								Button {
									withAnimation(.easeInOut(duration: Double(0.18))) {
										selectedTeammateIDs = squadIDs
									}
								} label: {
									HStack(spacing: 4) {
										Image(systemName: "bolt.fill")
											.font(.system(size: 9.5, weight: .bold))
										Text("\(squad.stackLabel) · \(squad.stats.matches)G")
											.font(.caption2.weight(.bold).monospacedDigit())
											.lineLimit(1)
									}
									.frame(maxWidth: .infinity)
									.foregroundStyle(isActive ? .white : Color.accentColor)
									.padding(.horizontal, 8)
									.padding(.vertical, 6)
									.background(
										isActive ? Color.accentColor : Color.accentColor.opacity(Double(0.12)),
										in: Capsule()
									)
								}
								.buttonStyle(.plain)
							}
						}
					}
				}
				
				if candidates.count > 8 || !searchText.isEmpty {
					TextField("Filter teammates…", text: $searchText)
						.textFieldStyle(.roundedBorder)
						.font(.caption)
				}
				
				if candidates.isEmpty {
					Text("Play matches with friends or teammates to build your 5-stack roster here.")
						.font(.caption)
						.foregroundStyle(.secondary)
				} else {
					let isFiltering = !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
					let limit = (showAllCandidates || isFiltering) ? candidates.count : 16
					let visible = candidates.prefix(limit)
					
					LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
						ForEach(visible) { mate in
							let isSelected = selectedIDsSet.contains(mate.id)
							Button {
								toggleMate(mate.id)
							} label: {
								HStack(spacing: 5) {
									Image(systemName: isSelected ? "checkmark.circle.fill" : "plus.circle")
										.font(.caption2.weight(.bold))
									Text(mate.name)
										.font(.caption.weight(.semibold))
										.lineLimit(1)
										.truncationMode(.tail)
									Spacer(minLength: 2)
									if mate.matches > 0 {
										Text("\(mate.matches)G")
											.font(.caption2.monospacedDigit())
											.foregroundStyle(isSelected ? .white.opacity(Double(0.8)) : .secondary)
									}
								}
								.foregroundStyle(isSelected ? .white : .primary)
								.padding(.horizontal, 10)
								.padding(.vertical, 7)
								.background(
									isSelected ? Color.accentColor : Color.tertiaryGroupedBackground,
									in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
								)
							}
							.buttonStyle(.plain)
							.disabled(!isSelected && selectedIDsSet.count >= 4)
							.opacity(!isSelected && selectedIDsSet.count >= 4 ? Double(0.45) : Double(1))
						}
					}
					
					if !isFiltering && candidates.count > 16 {
						Button {
							showAllCandidates.toggle()
						} label: {
							Text(showAllCandidates ? LocalizedStringKey("Show Less") : LocalizedStringKey("Show All \(candidates.count)"))
								.font(.caption.weight(.semibold))
								.foregroundStyle(.tint)
								.frame(maxWidth: .infinity)
								.padding(.vertical, 6)
								.background(Color.tertiaryGroupedBackground, in: Capsule())
						}
						.buttonStyle(.plain)
					}
				}
			}
			.padding(12)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		}
	}
	
	private func toggleMate(_ id: User.ID) {
		withAnimation(.easeInOut(duration: Double(0.18))) {
			if let index = selectedTeammateIDs.firstIndex(of: id) {
				selectedTeammateIDs.remove(at: index)
			} else if selectedTeammateIDs.count < 4 {
				selectedTeammateIDs.append(id)
			}
		}
	}
}

struct MapVetoPlanCard: View {
	let plan: MapVetoPlan
	@Binding var enemyBannedMaps: Set<MapID>
	@Binding var selectedMapID: MapID?
	
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		let steps = plan.vetoSequence(excludingEnemyBans: enemyBannedMaps)
		
		VStack(alignment: .leading, spacing: 10) {
			ReconSectionHeader("Premier Veto & Ban Simulator", systemImage: "map.fill", tint: .valorantBlue) {
				if !enemyBannedMaps.isEmpty {
					Button("Reset Bans") {
						withAnimation(.easeInOut(duration: Double(0.18))) {
							enemyBannedMaps.removeAll()
						}
					}
					.font(.caption2.weight(.bold))
					.foregroundStyle(.tint)
					.buttonStyle(.plain)
				}
			}
			
			VStack(alignment: .leading, spacing: 12) {
				if !steps.isEmpty {
					VStack(spacing: 7) {
						ForEach(steps) { step in
							vetoStepRow(step)
						}
					}
				}
				
				Divider().opacity(Double(0.28))
				
				VStack(alignment: .leading, spacing: 6) {
					Text("Tap maps the opponent banned to recalculate:")
						.font(.caption2.weight(.semibold))
						.foregroundStyle(.secondary)
					
					LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 6)], alignment: .leading, spacing: 6) {
						ForEach(plan.mapRecommendations) { rec in
							let isBanned = enemyBannedMaps.contains(rec.mapID)
							let mapName = assets?.maps[rec.mapID]?.displayName ?? rec.mapID.rawValue
							Button {
								withAnimation(.easeInOut(duration: Double(0.16))) {
									if isBanned {
										enemyBannedMaps.remove(rec.mapID)
									} else {
										enemyBannedMaps.insert(rec.mapID)
									}
								}
							} label: {
								HStack(spacing: 4) {
									Image(systemName: isBanned ? "xmark.circle.fill" : rec.vetoTier.iconName)
										.font(.system(size: 10, weight: .bold))
									Text(mapName)
										.font(.caption2.weight(.bold))
										.lineLimit(1)
										.strikethrough(isBanned)
								}
								.frame(maxWidth: .infinity)
								.foregroundStyle(isBanned ? Color.valorantRed : rec.vetoTier.tint)
								.padding(.horizontal, 8)
								.padding(.vertical, 6)
								.background(
									(isBanned ? Color.valorantRed : rec.vetoTier.tint).opacity(Double(0.13)),
									in: Capsule()
								)
							}
							.buttonStyle(.plain)
						}
					}
				}
			}
			.padding(12)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		}
	}
	
	private func vetoStepRow(_ step: VetoStep) -> some View {
		let mapName = assets?.maps[step.mapID]?.displayName ?? step.mapID.rawValue
		let tint: Color = step.isBan ? .valorantRed : .valorantPositive
		let isSelected = selectedMapID == step.mapID
		
		return Button {
			withAnimation(.easeInOut(duration: Double(0.18))) {
				selectedMapID = step.mapID
			}
		} label: {
			HStack(spacing: 10) {
				Text(step.stepLabel.uppercased())
					.font(.system(size: 9.5, weight: .black))
					.foregroundStyle(tint)
					.padding(.horizontal, 7)
					.padding(.vertical, 3)
					.background(tint.opacity(Double(0.15)), in: Capsule())
					.frame(width: 82, alignment: .leading)
				
				VStack(alignment: .leading, spacing: 1) {
					Text(mapName)
						.font(.subheadline.weight(.bold))
						.foregroundStyle(.primary)
					Text(step.reason)
						.font(.caption2)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
				
				Spacer(minLength: 4)
				
				if isSelected {
					Text("VIEWING")
						.font(.system(size: 9, weight: .bold))
						.foregroundStyle(.tint)
						.padding(.horizontal, 6)
						.padding(.vertical, 2)
						.background { Capsule().fill(.tint).opacity(Double(0.14)) }
				}
			}
			.padding(8)
			.background(
				(isSelected ? Color.accentColor.opacity(Double(0.10)) : Color.tertiaryGroupedBackground.opacity(Double(0.6))),
				in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
			)
			.overlay(
				RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
					.stroke(isSelected ? Color.accentColor.opacity(Double(0.5)) : .clear, lineWidth: 1)
			)
		}
		.buttonStyle(.plain)
	}
}

struct MapCompDetailCard: View {
	let plan: MapVetoPlan
	let recommendation: MapCompRecommendation
	let playableAgents: [AgentInfo]
	@Binding var selectedMapID: MapID?
	@Binding var manualOverrides: [MapID: [User.ID: Agent.ID]]
	
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		let mapName = assets?.maps[recommendation.mapID]?.displayName ?? recommendation.mapID.rawValue
		
		VStack(alignment: .leading, spacing: 10) {
			ReconSectionHeader("Optimal Comp by Map", systemImage: "shield.checkered", tint: .accentColor) {
				Text("Comp \(recommendation.compScore)/100")
					.font(.caption2.weight(.bold).monospacedDigit())
					.foregroundStyle(.tint)
			}
			
			LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 6)], alignment: .leading, spacing: 6) {
				ForEach(plan.mapRecommendations) { rec in
					let isSelected = rec.mapID == recommendation.mapID
					let title = assets?.maps[rec.mapID]?.displayName ?? rec.mapID.rawValue
					Button {
						withAnimation(.easeInOut(duration: Double(0.18))) {
							selectedMapID = rec.mapID
						}
					} label: {
						HStack(spacing: 4) {
							Circle()
								.fill(rec.vetoTier.tint)
								.frame(width: 6, height: 6)
							Text(title)
								.font(.caption.weight(isSelected ? .bold : .medium))
								.lineLimit(1)
							Spacer(minLength: 2)
							if let wr = rec.combinedMapWinRate {
								Text("\(Int((wr * Double(100)).rounded()))%")
									.font(.caption2.monospacedDigit())
									.foregroundStyle(isSelected ? .white.opacity(Double(0.85)) : .secondary)
							}
						}
						.foregroundStyle(isSelected ? .white : .primary)
						.padding(.horizontal, 9)
						.padding(.vertical, 6)
						.background(
							isSelected ? Color.accentColor : Color.secondaryGroupedBackground,
							in: Capsule()
						)
					}
					.buttonStyle(.plain)
				}
			}
			
			VStack(alignment: .leading, spacing: 12) {
				mapBannerHeader(mapName: mapName)
				
				roleCoverageStrip
				
				VStack(spacing: 8) {
					ForEach(recommendation.assignments) { slot in
						assignmentRow(slot: slot, playableAgents: playableAgents)
					}
				}
			}
			.padding(12)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		}
	}
	
	private func mapBannerHeader(mapName: String) -> some View {
		Color.tertiaryGroupedBackground
			.frame(height: 82)
			.frame(maxWidth: .infinity)
			.overlay {
				MapImage.splash(recommendation.mapID, bucket: .medium)
					.scaledToFill()
			}
			.clipped()
			.overlay {
				LinearGradient(
					colors: [.black.opacity(Double(0.25)), .black.opacity(Double(0.78))],
					startPoint: .top,
					endPoint: .bottom
				)
			}
			.overlay(alignment: .bottomLeading) {
				HStack(alignment: .bottom) {
					VStack(alignment: .leading, spacing: 2) {
						Text(mapName)
							.font(.headline.weight(.bold))
							.foregroundStyle(.white)
						Text(recommendation.vetoReason)
							.font(.caption2.weight(.medium))
							.foregroundStyle(.white.opacity(Double(0.84)))
							.lineLimit(1)
					}
					
					Spacer()
					
					Text(recommendation.vetoTier.localizedTitle)
						.font(.caption2.weight(.bold))
						.foregroundStyle(.white)
						.padding(.horizontal, 8)
						.padding(.vertical, 4)
						.background(recommendation.vetoTier.tint, in: Capsule())
				}
				.padding(10)
			}
			.clipShape(RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
	}
	
	private var roleCoverageStrip: some View {
		HStack(spacing: 6) {
			ForEach(ValorantRoleKind.allCases) { role in
				let count = recommendation.compStatus.roleCounts[role, default: 0]
				let isCovered = count > 0
				HStack(spacing: 4) {
					Image(systemName: role.iconName)
						.font(.system(size: 10, weight: .bold))
					Text(role.shortName)
						.font(.system(size: 10, weight: .bold))
					if count > 0 {
						Text("×\(count)")
							.font(.system(size: 10, weight: .heavy).monospacedDigit())
					}
				}
				.foregroundStyle(isCovered ? role.accentColor : .secondary)
				.frame(maxWidth: .infinity)
				.padding(.vertical, 5)
				.background(
					isCovered ? role.accentColor.opacity(Double(0.14)) : Color.tertiaryGroupedBackground,
					in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
				)
			}
		}
	}
	
	private func assignmentRow(
		slot: CompSlotAssignment,
		playableAgents: [AgentInfo]
	) -> some View {
		let agentName = assets?.agents[slot.agentID]?.displayName ?? String(localized: "Agent")
		
		return HStack(spacing: 10) {
			AgentImage.icon(slot.agentID, outlineRadius: 1.5)
				.frame(width: 36, height: 36)
				.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
				.clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
			
			VStack(alignment: .leading, spacing: 2) {
				HStack(spacing: 5) {
					Text(slot.playerName)
						.font(.subheadline.weight(.bold))
						.foregroundStyle(.primary)
						.lineLimit(1)
					if slot.isSelf {
						Text("YOU")
							.font(.system(size: 8.5, weight: .black))
							.foregroundStyle(.tint)
							.padding(.horizontal, 5)
							.padding(.vertical, 1)
							.background { Capsule().fill(.tint).opacity(Double(0.14)) }
					}
					if slot.isMapProven {
						Image(systemName: "star.fill")
							.font(.system(size: 9))
							.foregroundStyle(Color.valorantGold)
					}
				}
				
				HStack(spacing: 5) {
					Text(agentName)
						.font(.caption.weight(.semibold))
						.foregroundStyle(slot.role?.accentColor ?? .primary)
					if slot.comfortMatches > 0 {
						let wr = Int((slot.winRate * Double(100)).rounded())
						Text("· \(slot.comfortMatches)G · \(wr)% WR")
							.font(.caption2.monospacedDigit())
							.foregroundStyle(.secondary)
					} else {
						Text("· Role Fill")
							.font(.caption2)
							.foregroundStyle(.secondary)
					}
				}
			}
			
			Spacer(minLength: 4)
			
			Menu {
				if slot.isManualOverride {
					Button("Reset to Auto") {
						manualOverrides[recommendation.mapID]?.removeValue(forKey: slot.playerID)
					}
					Divider()
				}
				ForEach(playableAgents) { agent in
					Button {
						manualOverrides[recommendation.mapID, default: [:]][slot.playerID] = agent.id
					} label: {
						HStack {
							Text(agent.displayName)
							if agent.id == slot.agentID {
								Image(systemName: "checkmark")
							}
						}
					}
				}
			} label: {
				HStack(spacing: 3) {
					Text(slot.isManualOverride ? LocalizedStringKey("Custom") : LocalizedStringKey("Swap"))
						.font(.caption2.weight(.bold))
					Image(systemName: "chevron.up.chevron.down")
						.font(.system(size: 9, weight: .bold))
				}
				.foregroundStyle(slot.isManualOverride ? Color.accentColor : .secondary)
				.padding(.horizontal, 8)
				.padding(.vertical, 5)
				.background(Color.secondaryGroupedBackground, in: Capsule())
			}
		}
		.padding(8)
		.background(
			Color.tertiaryGroupedBackground.opacity(Double(0.55)),
			in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
		)
	}
}
