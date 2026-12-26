import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

enum LiveLobbyPartyPalette {
	private static let palette: [Color] = [
		.cyan,
		.orange,
		.purple,
		.mint,
		.pink,
		.yellow,
	]
	
	static func color(for index: Int) -> Color {
		palette[abs(index) % palette.count]
	}
}

struct LiveLobbyPartyBadge: View {
	let group: LiveLobbyIntelligence.PartyGroup
	
	private var tint: Color {
		LiveLobbyPartyPalette.color(for: group.colorIndex)
	}
	
	var body: some View {
		HStack(spacing: 4) {
			Image(systemName: "person.2.fill")
				.font(.system(size: 9, weight: .bold))
			Text("P\(group.id) · \(group.sizeLabel)")
				.font(.system(size: 10, weight: .bold))
		}
		.foregroundStyle(tint)
		.padding(.horizontal, 7)
		.padding(.vertical, 2.5)
		.background(tint.opacity(Double(0.16)), in: Capsule())
		.overlay(
			Capsule()
				.strokeBorder(tint.opacity(Double(0.38)), lineWidth: 0.75)
		)
		.lineLimit(1)
		.fixedSize(horizontal: true, vertical: false)
	}
}

struct LiveLobbyPlayerMenuButton: View {
	let isDrawerExpanded: Bool
	let overviewState: LiveLobbyIntelligence.OverviewLoadState
	let onToggleDrawer: () -> Void
	let onLoadOverview: (_ force: Bool) -> Void
	var onInspectLoadout: (() -> Void)? = nil
	
	private var isLoading: Bool {
		if case .loading = overviewState { return true }
		return false
	}
	
	private var hasLoaded: Bool {
		if case .loaded = overviewState { return true }
		return false
	}
	
	var body: some View {
		Menu {
			if let onInspectLoadout {
				Button {
					onInspectLoadout()
				} label: {
					Label("Inspect Loadout", systemImage: "square.grid.2x2")
				}
			}
			
			Button {
				onLoadOverview(hasLoaded)
			} label: {
				Label(
					hasLoaded ? String(localized: "Refresh Stats Overview") : String(localized: "Load Stats Overview"),
					systemImage: hasLoaded ? "arrow.clockwise" : "chart.bar.xaxis"
				)
			}
			.disabled(isLoading)
			
			Button {
				onToggleDrawer()
			} label: {
				Label(
					isDrawerExpanded ? String(localized: "Hide Quick Drawer") : String(localized: "Show Quick Drawer"),
					systemImage: isDrawerExpanded ? "chevron.up" : "chevron.down"
				)
			}
		} label: {
			Image(systemName: "ellipsis.circle")
				.font(.title3.weight(.medium))
				.foregroundStyle(.secondary)
				.padding(4)
				.contentShape(Rectangle())
		}
	}
}

struct LobbyPlayerTagBadge: View {
	let tag: LobbyPlayerTag
	
	var body: some View {
		HStack(spacing: 3) {
			Image(systemName: tag.icon)
				.font(.system(size: 8.5, weight: .bold))
			Text(tag.title)
				.font(.system(size: 9.5, weight: .bold))
				.lineLimit(1)
		}
		.foregroundStyle(tag.tint)
		.padding(.horizontal, 6)
		.padding(.vertical, 2)
		.background(tag.tint.opacity(Double(0.14)), in: Capsule())
		.fixedSize(horizontal: true, vertical: false)
	}
}

struct LobbyPlayerInlineTagsRow: View {
	let tags: [LobbyPlayerTag]
	
	var body: some View {
		if !tags.isEmpty {
			HStack(spacing: 4) {
				ForEach(tags.prefix(2)) { tag in
					LobbyPlayerTagBadge(tag: tag)
				}
			}
		}
	}
}

struct LiveLobbyPlayerDrawer: View {
	let playerID: Player.ID
	let partyGroup: LiveLobbyIntelligence.PartyGroup?
	let overviewState: LiveLobbyIntelligence.OverviewLoadState
	var tags: [LobbyPlayerTag] = []
	var threatLevel: LobbyThreatLevel? = nil
	let onRequestLoad: (_ force: Bool) -> Void
	
	@Environment(\.shouldAnonymize) private var shouldAnonymize
	
	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			if let partyGroup {
				partySection(group: partyGroup)
			}
			
			if !tags.isEmpty || threatLevel == .high || threatLevel == .moderate {
				ScrollView(.horizontal, showsIndicators: false) {
					HStack(spacing: 5) {
						if let threatLevel, threatLevel != .low {
							Text(threatLevel.label)
								.font(.system(size: 9.5, weight: .heavy))
								.foregroundStyle(threatLevel.tint)
								.padding(.horizontal, 7)
								.padding(.vertical, 2)
								.background(threatLevel.tint.opacity(Double(0.16)), in: Capsule())
						}
						ForEach(tags) { tag in
							LobbyPlayerTagBadge(tag: tag)
						}
					}
				}
			}
			
			overviewSection
			
			TransparentNavigationLink {
				MatchListView(userID: playerID)
			} label: {
				HStack(spacing: 6) {
					Image(systemName: "clock.arrow.circlepath")
						.font(.caption.weight(.semibold))
					Text("Open Full Match History")
						.font(.caption.weight(.semibold))
					Spacer()
					Image(systemName: "chevron.right")
						.font(.caption2.weight(.semibold))
						.foregroundStyle(.tertiary)
				}
				.foregroundStyle(.primary)
				.padding(.horizontal, 10)
				.padding(.vertical, 8)
				.background(Color.tertiaryGroupedBackground.opacity(Double(0.7)), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
			}
			.buttonStyle(.plain)
		}
		.padding(10)
		.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
	}
	
	private func partySection(group: LiveLobbyIntelligence.PartyGroup) -> some View {
		let tint = LiveLobbyPartyPalette.color(for: group.colorIndex)
		let teammates = group.memberIDs.filter { $0 != playerID }
		
		return VStack(alignment: .leading, spacing: 5) {
			HStack(spacing: 6) {
				Circle()
					.fill(tint)
					.frame(width: 7, height: 7)
				Text("Party \(group.id) (\(group.sizeLabel))")
					.font(.caption.weight(.bold))
					.foregroundStyle(tint)
				Text("• \(group.source.label)")
					.font(.caption2)
					.foregroundStyle(.secondary)
				Spacer()
			}
			
			if !teammates.isEmpty {
				HStack(spacing: 5) {
					Text("With:")
						.font(.caption2.weight(.semibold))
						.foregroundStyle(.secondary)
					
					ScrollView(.horizontal, showsIndicators: false) {
						HStack(spacing: 5) {
							ForEach(teammates, id: \.self) { mateID in
								LiveLobbyTeammateChip(
									userID: mateID,
									anonymized: shouldAnonymize(mateID)
								)
							}
						}
					}
				}
			}
		}
	}
	
	@ViewBuilder
	private var overviewSection: some View {
		switch overviewState {
		case .idle:
			Button {
				onRequestLoad(false)
			} label: {
				HStack(spacing: 8) {
					Image(systemName: "chart.bar.xaxis")
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.tint)
					
					VStack(alignment: .leading, spacing: 1) {
						Text("Load Stats Overview")
							.font(.caption.weight(.bold))
							.foregroundStyle(.primary)
						Text("Loads last 8 matches on demand")
							.font(.caption2)
							.foregroundStyle(.secondary)
					}
					
					Spacer()
					
					Image(systemName: "arrow.down.circle.fill")
						.font(.subheadline)
						.foregroundStyle(.tint)
				}
				.padding(.horizontal, 10)
				.padding(.vertical, 8)
				.background { RoundedRectangle(cornerRadius: 8, style: .continuous).fill(.tint).opacity(Double(0.12)) }
			}
			.buttonStyle(.plain)
			
		case .loading:
			HStack(spacing: 8) {
				ProgressView()
					.controlSize(.small)
				Text("Loading recent match stats...")
					.font(.caption.weight(.medium))
					.foregroundStyle(.secondary)
				Spacer()
			}
			.padding(.vertical, 6)
			
		case .failed(let message):
			HStack(spacing: 8) {
				Image(systemName: "exclamationmark.triangle.fill")
					.font(.caption)
					.foregroundStyle(Color.valorantRed)
				Text(message)
					.font(.caption2)
					.foregroundStyle(.secondary)
					.lineLimit(2)
				Spacer()
				Button {
					onRequestLoad(true)
				} label: {
					Text("Retry")
						.font(.caption.weight(.bold))
						.foregroundStyle(.tint)
				}
				.buttonStyle(.plain)
			}
			
		case .loaded(let stats):
			loadedStatsView(stats)
		}
	}
	
	private func loadedStatsView(_ stats: LiveLobbyIntelligence.PlayerOverviewStats) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			HStack(spacing: 6) {
				// Recent form W/L dots
				HStack(spacing: 4) {
					ForEach(Array(stats.recentResults.enumerated()), id: \.offset) { _, result in
						Circle()
							.fill(resultColor(result))
							.frame(width: 7, height: 7)
					}
				}
				
				Text("\(stats.wins)W-\(stats.losses)L")
					.font(.caption2.weight(.bold).monospacedDigit())
					.foregroundStyle(.secondary)
				
				Spacer()
				
				Text("Last \(stats.matchesAnalyzed)")
					.font(.system(size: 10, weight: .medium))
					.foregroundStyle(.secondary)
				
				Button {
					onRequestLoad(true)
				} label: {
					Image(systemName: "arrow.clockwise")
						.font(.caption2.weight(.semibold))
						.foregroundStyle(.tint)
				}
				.buttonStyle(.plain)
			}
			
			if stats.matchesAnalyzed > 0 {
				HStack(spacing: 0) {
					statTile("WIN %", "\(Int(stats.winRate.rounded()))%")
					statTile("K/D", String(format: "%.2f", stats.avgKD))
					statTile("ACS", "\(Int(stats.avgACS.rounded()))")
					statTile("ADR", "\(Int(stats.avgADR.rounded()))")
					statTile("HS%", "\(Int(stats.avgHSPercent.rounded()))%")
				}
				
				if !stats.topAgents.isEmpty {
					HStack(spacing: 6) {
						Text("Agents:")
							.font(.caption2.weight(.semibold))
							.foregroundStyle(.secondary)
						
						ForEach(stats.topAgents) { item in
							HStack(spacing: 3) {
								AgentImage.icon(item.agentID)
									.frame(width: 18, height: 18)
									.clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
								Text("×\(item.count)")
									.font(.system(size: 10, weight: .bold).monospacedDigit())
									.foregroundStyle(.secondary)
							}
						}
						
						Spacer()
					}
				}
			} else {
				Text("No recent matches found for this player.")
					.font(.caption2)
					.foregroundStyle(.secondary)
			}
		}
	}
	
	private func resultColor(_ result: Bool?) -> Color {
		switch result {
		case true?: return .valorantPositive
		case false?: return Color.valorantRed
		case nil: return .secondary
		}
	}
	
	private func statTile(_ title: LocalizedStringKey, _ value: String) -> some View {
		VStack(spacing: 1) {
			Text(value)
				.font(.caption.weight(.bold).monospacedDigit())
			Text(title)
				.font(.system(size: 8.5, weight: .semibold))
				.foregroundStyle(.secondary)
		}
		.frame(maxWidth: .infinity)
	}
}

private struct LiveLobbyTeammateChip: View {
	let userID: Player.ID
	let anonymized: Bool
	
	@LocalData var user: User?
	
	init(userID: Player.ID, anonymized: Bool) {
		self.userID = userID
		self.anonymized = anonymized
		self._user = .init(id: userID)
	}
	
	var body: some View {
		Text(displayText)
			.font(.caption2.weight(.semibold))
			.foregroundStyle(.primary)
			.padding(.horizontal, 6)
			.padding(.vertical, 2)
			.background(Color.secondaryGroupedBackground, in: Capsule())
			.withLocalData($user, id: userID)
	}
	
	private var displayText: String {
		if anonymized { return String(localized: "Player") }
		if AppSettings.isStreamerModeEnabled { return "•••••#••••" }
		if let user, !user.gameName.isEmpty {
			return user.tagLine.isEmpty ? user.gameName : "\(user.gameName)#\(user.tagLine)"
		}
		return String(userID.description.prefix(8))
	}
}
