import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct LobbyScoutHeaderCard: View {
	@ObservedObject var lobbyIntel: LiveLobbyIntelligence
	let playerIDs: [Player.ID]
	let enemyIDs: [Player.ID]
	let allyIDs: [Player.ID]
	let accountLevels: [Player.ID: Int]
	let onScoutLobby: (_ force: Bool) -> Void
	
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.shouldAnonymize) private var shouldAnonymize
	
	@State private var summary = LobbyScoutSummary(
		scoutedCount: 0,
		totalPlayers: 0,
		topThreatName: nil,
		topThreatACS: nil,
		enemyStackLabels: [],
		tiltRiskCount: 0,
		smurfSignalCount: 0
	)
	
	private struct SummaryTrigger: Equatable {
		var overviewCount: Int
		var partyCount: Int
		var playerCount: Int
		var isScouting: Bool
	}
	
	private var hasScoutedAny: Bool {
		summary.scoutedCount > 0
	}
	
	var body: some View {
		let trigger = SummaryTrigger(
			overviewCount: lobbyIntel.cachedTagsByPlayer.count,
			partyCount: lobbyIntel.partyByPlayer.count,
			playerCount: playerIDs.count,
			isScouting: lobbyIntel.isScoutingLobby
		)
		
		VStack(alignment: .leading, spacing: 10) {
			HStack(spacing: 10) {
				Image(systemName: "binoculars.fill")
					.font(.system(size: 13, weight: .bold))
					.foregroundStyle(Color.accentColor)
					.frame(width: 28, height: 28)
					.background(Color.accentColor.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
				
				VStack(alignment: .leading, spacing: 1) {
					Text("Lobby Intelligence")
						.font(.subheadline.weight(.bold))
						.foregroundStyle(.primary)
						.lineLimit(1)
					Text(subtitleText)
						.font(.caption2.monospacedDigit())
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
				.frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
				
				Button {
					onScoutLobby(summary.scoutedCount >= playerIDs.count && !playerIDs.isEmpty)
				} label: {
					HStack(spacing: 5) {
						if lobbyIntel.isScoutingLobby {
							ProgressView()
								.controlSize(.mini)
							if let progress = lobbyIntel.scoutProgress {
								Text("\(progress.done)/\(progress.total)")
									.font(.caption.weight(.bold).monospacedDigit())
							} else {
								Text("Scouting…")
									.font(.caption.weight(.bold))
							}
						} else {
							Image(systemName: hasScoutedAny ? "arrow.clockwise" : "bolt.fill")
								.font(.caption2.weight(.bold))
							Text(hasScoutedAny ? LocalizedStringKey("Refresh Scout") : LocalizedStringKey("Scout Lobby"))
								.font(.caption.weight(.bold))
						}
					}
					.foregroundStyle(.white)
					.padding(.horizontal, 11)
					.padding(.vertical, 6)
					.background(Color.accentColor, in: Capsule())
				}
				.buttonStyle(.plain)
				.disabled(lobbyIntel.isScoutingLobby || playerIDs.isEmpty)
			}
			
			if hasScoutedAny || !summary.enemyStackLabels.isEmpty {
				ScrollView(.horizontal, showsIndicators: false) {
					HStack(spacing: 6) {
						if let topACS = summary.topThreatACS {
							let threatLabel = summary.topThreatName.map { String(localized: "\($0) · \(topACS) ACS") }
								?? String(localized: "Top Threat \(topACS) ACS")
							signalPill(icon: "crown.fill", text: threatLabel, tint: .valorantGold)
						}
						
						ForEach(summary.enemyStackLabels, id: \.self) { label in
							signalPill(icon: "person.2.fill", text: label, tint: .valorantBlue)
						}
						
						if summary.smurfSignalCount > 0 {
							signalPill(
								icon: "bolt.shield.fill",
								text: String(localized: "\(summary.smurfSignalCount) Smurf Signal"),
								tint: .valorantRed
							)
						}
						
						if summary.tiltRiskCount > 0 {
							signalPill(
								icon: "exclamationmark.triangle.fill",
								text: String(localized: "\(summary.tiltRiskCount) Tilt Risk"),
								tint: .orange
							)
						}
					}
				}
			}
		}
		.padding(12)
		.frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: .accentColor)
		.task(id: trigger) {
			refreshSummary()
		}
	}
	
	private var subtitleText: String {
		if lobbyIntel.isDetectingParties {
			return String(localized: "Detecting queued parties…")
		}
		if summary.scoutedCount > 0 {
			let total = max(playerIDs.count, summary.scoutedCount)
			return String(localized: "\(summary.scoutedCount)/\(total) players scouted")
		}
		return String(localized: "Analyze streaks, OTPs & threats in 1 tap")
	}
	
	private func signalPill(icon: String, text: String, tint: Color) -> some View {
		HStack(spacing: 4) {
			Image(systemName: icon)
				.font(.system(size: 9.5, weight: .bold))
			Text(text)
				.font(.caption2.weight(.bold).monospacedDigit())
				.lineLimit(1)
		}
		.foregroundStyle(tint)
		.padding(.horizontal, 8)
		.padding(.vertical, 4)
		.background(tint.opacity(Double(0.14)), in: Capsule())
	}
	
	private func refreshSummary() {
		let allIDs = enemyIDs + allyIDs
		var names: [Player.ID: String] = [:]
		for id in allIDs {
			guard !shouldAnonymize(id),
				  let user = LocalDataProvider.shared.userManager.loadedObject(for: id),
				  !user.gameName.isEmpty else {
				continue
			}
			names[id] = user.gameName
		}
		summary = lobbyIntel.lobbySummary(
			enemyIDs: enemyIDs,
			allyIDs: allyIDs,
			accountLevels: accountLevels,
			names: names,
			assets: assets
		)
	}
}

struct DraftCoachCardView: View {
	let mapID: MapID
	let compStatus: TeamCompStatus
	let recommendations: [DraftRecommendation]
	let isLockedIn: Bool
	let isAgentSelectActive: Bool
	let onHoverAgent: (Agent.ID) -> Void
	
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			ReconSectionHeader("Draft Coach", systemImage: "wand.and.stars", tint: .accentColor) {
				Text(compStatus.readinessLabel)
					.font(.caption2.weight(.bold))
					.lineLimit(1)
					.minimumScaleFactor(Double(0.8))
					.foregroundStyle(compStatus.isBalanced ? Color.valorantPositive : Color.valorantGold)
					.padding(.horizontal, 8)
					.padding(.vertical, 3)
					.background(
						(compStatus.isBalanced ? Color.valorantPositive : Color.valorantGold).opacity(Double(0.14)),
						in: Capsule()
					)
			}
			
			VStack(alignment: .leading, spacing: 12) {
				roleCoverageStrip
				
				if recommendations.isEmpty {
					Text("Recommendations appear as your owned agents load.")
						.font(.caption)
						.foregroundStyle(.secondary)
				} else {
					VStack(spacing: 8) {
						ForEach(recommendations) { rec in
							recommendationRow(rec)
						}
					}
				}
			}
			.padding(12)
			.frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		}
		.frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
	}
	
	private var roleCoverageStrip: some View {
		HStack(spacing: 6) {
			ForEach(ValorantRoleKind.allCases) { role in
				let count = compStatus.roleCounts[role, default: 0]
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
				.padding(.vertical, 6)
				.background(
					isCovered ? role.accentColor.opacity(Double(0.14)) : Color.tertiaryGroupedBackground,
					in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
				)
				.overlay {
					RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
						.strokeBorder(
							isCovered ? role.accentColor.opacity(Double(0.35)) : Color.cardBorder(for: colorScheme),
							lineWidth: 0.75
						)
				}
			}
		}
	}
	
	private func recommendationRow(_ rec: DraftRecommendation) -> some View {
		let agentName = assets?.agents[rec.agentID]?.displayName ?? String(localized: "Agent")
		let role = rec.role
		
		return HStack(spacing: 10) {
			AgentImage.icon(rec.agentID, outlineRadius: 1.5)
				.frame(width: 38, height: 38)
				.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
				.clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
			
			VStack(alignment: .leading, spacing: 2) {
				HStack(spacing: 6) {
					Text(agentName)
						.font(.subheadline.weight(.bold))
						.foregroundStyle(.primary)
						.lineLimit(1)
					
					if let role {
						Text(role.shortName)
							.font(.system(size: 9, weight: .bold))
							.foregroundStyle(role.accentColor)
							.padding(.horizontal, 6)
							.padding(.vertical, 2)
							.background(role.accentColor.opacity(Double(0.14)), in: Capsule())
					}
				}
				
				Text(rec.reasonText)
					.font(.caption2)
					.foregroundStyle(.secondary)
					.lineLimit(1)
			}
			
			Spacer(minLength: 6)
			
			Button {
				onHoverAgent(rec.agentID)
			} label: {
				Text("Hover")
					.font(.caption.weight(.bold))
					.foregroundStyle(isLockedIn || !isAgentSelectActive ? .secondary : Color.accentColor)
					.padding(.horizontal, 10)
					.padding(.vertical, 6)
					.background(
						(isLockedIn || !isAgentSelectActive ? Color.tertiaryGroupedBackground : Color.accentColor.opacity(Double(0.14))),
						in: Capsule()
					)
			}
			.buttonStyle(.plain)
			.disabled(isLockedIn || !isAgentSelectActive)
		}
		.padding(8)
		.background(
			Color.tertiaryGroupedBackground.opacity(Double(0.6)),
			in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
		)
	}
}
