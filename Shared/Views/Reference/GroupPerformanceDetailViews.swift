import ReconBoltWidgetCore
import SwiftUI
import Algorithms
import ValorantAPI

// MARK: - Player Synergy Detail View

struct PlayerSynergyDetailView: View {
	let userID: User.ID
	let player: PlayerSynergyReport
	let isOwnAccount: Bool
	
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	@State private var showAllMatches = false
	
	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 16) {
				heroCard
				
				statsGridCard(
					title: isOwnAccount
						? (player.teammateMatches > 0 ? LocalizedStringKey("YOUR PERFORMANCE TOGETHER") : LocalizedStringKey("YOUR PERFORMANCE IN ENCOUNTERS"))
						: (player.teammateMatches > 0 ? LocalizedStringKey("PERFORMANCE TOGETHER") : LocalizedStringKey("ENCOUNTER PERFORMANCE")),
					stats: player.stats
				)
				
				if player.teammateMatches > 0 {
					partnerPerformanceCard
				}
				
				if player.opponentMatches > 0 && player.teammateMatches > 0 {
					opponentComparisonCard
				}
				
				if !player.mapStats.isEmpty {
					mapsCard(player.mapStats)
				}
				
				sharedMatchesCard(player.recentMatches)
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle(AppSettings.isStreamerModeEnabled ? "•••••" : (player.hasResolvedName ? player.gameName : String(localized: "Player Stats")))
		.navigationBarTitleDisplayMode(.inline)
	}
	
	private var heroCard: some View {
		let stats = player.stats
		return VStack(alignment: .leading, spacing: 14) {
			HStack(spacing: 12) {
				GroupAvatarTile(cardID: player.cardID, size: 54)
				
				VStack(alignment: .leading, spacing: 4) {
					if player.hasResolvedName {
						(Text(AppSettings.isStreamerModeEnabled ? "•••••" : player.gameName)
							.font(.title3.weight(.bold))
							.foregroundColor(.primary)
						+ Text(AppSettings.isStreamerModeEnabled ? " #••••" : (player.tagLine.isEmpty ? "" : " #\(player.tagLine)"))
							.font(.subheadline)
							.foregroundColor(.secondary))
						.lineLimit(1)
						.minimumScaleFactor(0.85)
					} else {
						Text("Unknown Player")
							.font(.title3.weight(.bold))
							.foregroundStyle(.secondary)
							.lineLimit(1)
					}
					
					HStack(spacing: 6) {
						if isOwnAccount && player.isRiotFriend {
							tagChip("Riot Friend", color: .valorantBlue)
						}
						if player.isPremade {
							tagChip("\(player.partyMatches) Party", color: Color.accentColor)
						}
						if player.opponentMatches > 0 {
							tagChip("\(player.opponentMatches) Enemy", color: .secondary)
						}
					}
				}
				
				Spacer()
				
				if let tier = player.competitiveTier, tier >= 3 {
					CompetitiveTierImage(tier: tier, time: .now)
						.frame(width: 38, height: 38)
				}
			}
			
			if isOwnAccount, let note = player.friendNote, !note.isEmpty {
				HStack(spacing: 6) {
					Image(systemName: "text.quote")
						.font(.caption)
						.foregroundStyle(.tint)
					Text(note)
						.font(.caption)
						.foregroundStyle(.secondary)
				}
				.padding(10)
				.frame(maxWidth: .infinity, alignment: .leading)
				.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
			}
			
			HStack(alignment: .firstTextBaseline) {
				Text(GroupFormatters.percentText(stats.winRate))
					.font(.system(size: 34, weight: .bold).monospacedDigit())
					.foregroundStyle(GroupFormatters.winRateColor(stats.winRate, decided: stats.decidedMatches))
				
				Text(stats.recordText)
					.font(.headline.monospacedDigit())
					.foregroundStyle(.secondary)
				
				Spacer()
				
				let deltaRounded = Int(player.winRateDeltaVsOverall.rounded())
				if deltaRounded != 0 {
					let dColor = GroupFormatters.deltaColor(player.winRateDeltaVsOverall)
					Text("\(GroupFormatters.deltaPercentText(player.winRateDeltaVsOverall)) vs avg")
						.font(.caption.weight(.bold).monospacedDigit())
						.foregroundStyle(dColor)
						.padding(.horizontal, 9)
						.padding(.vertical, 5)
						.background(dColor.opacity(Double(0.14)), in: Capsule())
				}
			}
			
			NavigationLink {
				MatchListView(userID: player.id)
			} label: {
				HStack {
					Label("View Full Profile", systemImage: "person.crop.circle")
						.font(.subheadline.weight(.semibold))
					Spacer()
					Image(systemName: "chevron.right")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.secondary)
				}
				.foregroundStyle(.tint)
				.padding(12)
				.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
			}
			.buttonStyle(.plain)
		}
		.padding(16)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
	}
	
	private func tagChip(_ title: LocalizedStringKey, color: Color) -> some View {
		Text(title)
			.font(.caption2.weight(.semibold))
			.foregroundStyle(color)
			.padding(.horizontal, 7)
			.padding(.vertical, 2)
			.background(color.opacity(Double(0.14)), in: Capsule())
	}
	
	private func statsGridCard(title: LocalizedStringKey, stats: GroupCombatStats) -> some View {
		VStack(alignment: .leading, spacing: 12) {
			Text(title)
				.font(.caption.weight(.bold))
				.tracking(0.8)
				.foregroundStyle(.secondary)
			
			LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
				kpiTile("K/D", value: GroupFormatters.kdText(stats.kd))
				kpiTile("ACS", value: "\(Int(stats.avgACS.rounded()))")
				kpiTile("ADR", value: "\(Int(stats.avgADR.rounded()))")
				kpiTile("HS %", value: "\(Int(stats.hsPercent.rounded()))%")
				kpiTile("PLAYTIME", value: GroupFormatters.durationText(stats.totalPlaytime))
				kpiTile(
					"NET RR",
					value: stats.rankedMatches > 0 ? GroupFormatters.rrText(stats.netRR) : "—",
					color: stats.rankedMatches > 0 ? (stats.netRR >= 0 ? .valorantBlue : .valorantRed) : .secondary
				)
			}
		}
		.padding(16)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
		.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	private func kpiTile(_ label: LocalizedStringKey, value: String, color: Color = .primary) -> some View {
		VStack(alignment: .leading, spacing: 3) {
			Text(label)
				.font(.caption2.weight(.bold))
				.foregroundStyle(.secondary)
			Text(value)
				.font(.headline.weight(.bold).monospacedDigit())
				.foregroundStyle(color)
				.lineLimit(1)
				.minimumScaleFactor(0.75)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(10)
		.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
	}
	
	private var partnerPerformanceCard: some View {
		let pStats = player.partnerStats
		return VStack(alignment: .leading, spacing: 12) {
			Text(isOwnAccount ? LocalizedStringKey("THEIR PERFORMANCE WITH YOU") : LocalizedStringKey("TEAMMATE PERFORMANCE"))
				.font(.caption.weight(.bold))
				.tracking(0.8)
				.foregroundStyle(.secondary)
			
			HStack(spacing: 10) {
				kpiTile("K/D", value: GroupFormatters.kdText(pStats.kd))
				kpiTile("ACS", value: "\(Int(pStats.avgACS.rounded()))")
				kpiTile("HS %", value: "\(Int(pStats.hsPercent.rounded()))%")
			}
			
			if !player.topPartnerAgents.isEmpty {
				ScrollView(.horizontal, showsIndicators: false) {
					HStack(spacing: 8) {
						ForEach(player.topPartnerAgents.prefix(4)) { agentStat in
							HStack(spacing: 7) {
								AgentImage.icon(agentStat.id, teamID: nil)
									.frame(width: 26, height: 26)
									.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
								VStack(alignment: .leading, spacing: 1) {
									AgentLabel(agent: agentStat.id)
										.font(.caption.weight(.semibold))
									Text("\(agentStat.matches)G · \(GroupFormatters.kdText(agentStat.kd)) K/D")
										.font(.caption2.monospacedDigit())
										.foregroundStyle(.secondary)
								}
							}
							.padding(.horizontal, 10)
							.padding(.vertical, 7)
							.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
						}
					}
				}
			}
		}
		.padding(16)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
	}
	
	private var opponentComparisonCard: some View {
		let opp = player.opponentStats
		return VStack(alignment: .leading, spacing: 10) {
			Text("WHEN PLAYING AGAINST THEM")
				.font(.caption.weight(.bold))
				.tracking(0.8)
				.foregroundStyle(.secondary)
			
			HStack {
				VStack(alignment: .leading, spacing: 2) {
					(opp.matches == 1 ? Text("1 Match Against") : Text("\(opp.matches) Matches Against"))
						.font(.subheadline.weight(.bold))
					Text("\(opp.recordText) · K/D \(GroupFormatters.kdText(opp.kd)) · ACS \(Int(opp.avgACS.rounded()))")
						.font(.caption.monospacedDigit())
						.foregroundStyle(.secondary)
				}
				Spacer()
				Text(GroupFormatters.percentText(opp.winRate))
					.font(.title3.weight(.bold).monospacedDigit())
					.foregroundStyle(GroupFormatters.winRateColor(opp.winRate, decided: opp.decidedMatches))
			}
			.padding(12)
			.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
		}
		.padding(16)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
	}
	
	private func mapsCard(_ mapStats: [GroupMapStat]) -> some View {
		VStack(alignment: .leading, spacing: 10) {
			Text("MAPS TOGETHER")
				.font(.caption.weight(.bold))
				.tracking(0.8)
				.foregroundStyle(.secondary)
			
			VStack(spacing: 8) {
				ForEach(mapStats.prefix(8)) { mapStat in
					HStack(spacing: 10) {
						MapImage.splash(mapStat.id, bucket: .icon)
							.aspectRatio(contentMode: .fill)
							.frame(width: 48, height: 32)
							.clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
						
						VStack(alignment: .leading, spacing: 2) {
							Text(assets?.maps[mapStat.id]?.displayName ?? mapStat.id.rawValue)
								.font(.subheadline.weight(.semibold))
							Text("\(mapStat.matches)G · \(mapStat.wins)W–\(mapStat.losses)L · K/D \(GroupFormatters.kdText(mapStat.kd))")
								.font(.caption2.monospacedDigit())
								.foregroundStyle(.secondary)
						}
						
						Spacer()
						
						Text(GroupFormatters.percentText(mapStat.winRate))
							.font(.subheadline.weight(.bold).monospacedDigit())
							.foregroundStyle(GroupFormatters.winRateColor(mapStat.winRate, decided: mapStat.wins + mapStat.losses))
					}
					.padding(8)
					.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
				}
			}
		}
		.padding(16)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
	}
	
	private func sharedMatchesCard(_ matches: [GroupSharedMatchEntry]) -> some View {
		let limit = showAllMatches ? matches.count : 30
		let visible = matches.prefix(limit)
		return VStack(alignment: .leading, spacing: 10) {
			Text("SHARED MATCHES (\(matches.count))")
				.font(.caption.weight(.bold).monospacedDigit())
				.tracking(0.8)
				.foregroundStyle(.secondary)
				.padding(.horizontal, 4)
			
			LazyVStack(spacing: 0) {
				ForEach(visible.indexed(), id: \.element.id) { index, entry in
					NavigationLink {
						MatchDetailsContainer(matchID: entry.id, userID: userID)
					} label: {
						SharedMatchEntryRow(entry: entry, mapName: assets?.maps[entry.mapID]?.displayName ?? entry.mapID.rawValue, queueName: entry.queueID.flatMap { assets?.queues[$0]?.name })
					}
					.buttonStyle(.tactileRow)
					
					if index < visible.endIndex - 1 || matches.count > limit {
						Divider().opacity(Double(0.22)).padding(.leading, 62)
					}
				}
				
				if matches.count > limit {
					Button {
						withAnimation(.easeInOut(duration: Double(0.2))) {
							showAllMatches = true
						}
					} label: {
						HStack {
							Text("Show All \(matches.count) Matches")
								.font(.subheadline.weight(.semibold))
								.foregroundStyle(.tint)
							Spacer()
							Image(systemName: "chevron.down")
								.font(.caption.weight(.semibold))
								.foregroundStyle(.secondary)
						}
						.padding(14)
						.contentShape(Rectangle())
					}
					.buttonStyle(.plain)
				}
			}
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
		}
	}
}

// MARK: - Squad Detail View

struct SquadDetailView: View {
	let userID: User.ID
	let squad: SquadPerformanceReport
	let isOwnAccount: Bool
	
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	@State private var showAllMatches = false
	
	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 16) {
				heroCard
				
				kpisCard
				
				rosterCard
				
				if !squad.mapStats.isEmpty {
					mapsCard
				}
				
				matchesCard
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("\(squad.stackLabel) Stats")
		.navigationBarTitleDisplayMode(.inline)
	}
	
	private var heroCard: some View {
		let stats = squad.stats
		return VStack(alignment: .leading, spacing: 14) {
			HStack(spacing: 12) {
				OverlappingSquadAvatars(members: squad.members, size: 42)
				
				VStack(alignment: .leading, spacing: 3) {
					HStack(spacing: 6) {
						Text(squad.stackLabel.uppercased())
							.font(.caption2.weight(.heavy))
							.foregroundStyle(.tint)
							.padding(.horizontal, 7)
							.padding(.vertical, 2)
							.background { Capsule().fill(.tint).opacity(Double(0.14)) }
						
						if squad.isCustomSuperset {
							Text("INCLUDES SELECTED")
								.font(.caption2.weight(.bold))
								.foregroundStyle(.secondary)
								.padding(.horizontal, 6)
								.padding(.vertical, 2)
								.background(Color.tertiaryGroupedBackground, in: Capsule())
						}
					}
					
					Text(squad.namesSummary)
						.font(.headline.weight(.bold))
						.lineLimit(2)
				}
			}
			
			HStack(alignment: .firstTextBaseline) {
				Text(GroupFormatters.percentText(stats.winRate))
					.font(.system(size: 36, weight: .bold).monospacedDigit())
					.foregroundStyle(GroupFormatters.winRateColor(stats.winRate, decided: stats.decidedMatches))
				
				Text("\(stats.recordText) · \(stats.matches)G")
					.font(.headline.monospacedDigit())
					.foregroundStyle(.secondary)
				
				Spacer()
				
				let deltaRounded = Int(squad.winRateDeltaVsOverall.rounded())
				if deltaRounded != 0 {
					let dColor = GroupFormatters.deltaColor(squad.winRateDeltaVsOverall)
					Text("\(GroupFormatters.deltaPercentText(squad.winRateDeltaVsOverall)) vs avg")
						.font(.caption.weight(.bold).monospacedDigit())
						.foregroundStyle(dColor)
						.padding(.horizontal, 9)
						.padding(.vertical, 5)
						.background(dColor.opacity(Double(0.14)), in: Capsule())
				}
			}
		}
		.padding(16)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
		.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	private var kpisCard: some View {
		let stats = squad.stats
		return VStack(alignment: .leading, spacing: 12) {
			Text(isOwnAccount ? LocalizedStringKey("YOUR STATS IN THIS GROUP") : LocalizedStringKey("PLAYER STATS IN THIS GROUP"))
				.font(.caption.weight(.bold))
				.tracking(0.8)
				.foregroundStyle(.secondary)
			
			LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
				metricBox("K/D", value: GroupFormatters.kdText(stats.kd))
				metricBox("ACS", value: "\(Int(stats.avgACS.rounded()))")
				metricBox("ADR", value: "\(Int(stats.avgADR.rounded()))")
				metricBox("HS %", value: "\(Int(stats.hsPercent.rounded()))%")
				metricBox("PLAYTIME", value: GroupFormatters.durationText(stats.totalPlaytime))
				metricBox(
					"NET RR",
					value: stats.rankedMatches > 0 ? GroupFormatters.rrText(stats.netRR) : "—",
					color: stats.rankedMatches > 0 ? (stats.netRR >= 0 ? .valorantBlue : .valorantRed) : .secondary
				)
			}
		}
		.padding(16)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
		.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	private func metricBox(_ label: LocalizedStringKey, value: String, color: Color = .primary) -> some View {
		VStack(alignment: .leading, spacing: 3) {
			Text(label)
				.font(.caption2.weight(.bold))
				.foregroundStyle(.secondary)
			Text(value)
				.font(.headline.weight(.bold).monospacedDigit())
				.foregroundStyle(color)
				.lineLimit(1)
				.minimumScaleFactor(0.75)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(10)
		.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
	}
	
	private var rosterCard: some View {
		VStack(alignment: .leading, spacing: 10) {
			Text("GROUP ROSTER")
				.font(.caption.weight(.bold))
				.tracking(0.8)
				.foregroundStyle(.secondary)
			
			VStack(spacing: 8) {
				ForEach(squad.members) { member in
					NavigationLink {
						MatchListView(userID: member.id)
					} label: {
						HStack(spacing: 10) {
							GroupAvatarTile(cardID: member.cardID, size: 40)
							
							VStack(alignment: .leading, spacing: 2) {
								if member.hasResolvedName {
									(Text(AppSettings.isStreamerModeEnabled ? "•••••" : member.gameName)
										.font(.subheadline.weight(.semibold))
										.foregroundColor(.primary)
									+ Text(AppSettings.isStreamerModeEnabled ? " #••••" : (member.tagLine.isEmpty ? "" : " #\(member.tagLine)"))
										.font(.caption)
										.foregroundColor(.secondary))
									.lineLimit(1)
									.minimumScaleFactor(0.88)
								} else {
									Text("Unknown Player")
										.font(.subheadline.weight(.semibold))
										.foregroundStyle(.secondary)
										.lineLimit(1)
								}
								
								Text("K/D \(GroupFormatters.kdText(member.kd)) · ACS \(Int(member.avgACS.rounded())) · HS \(Int(member.hsPercent.rounded()))%")
									.font(.caption2.monospacedDigit())
									.foregroundStyle(.secondary)
							}
							
							Spacer()
							
							if let agentID = member.topAgentID {
								AgentImage.icon(agentID, teamID: nil)
									.frame(width: 26, height: 26)
									.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
							}
							
							Image(systemName: "chevron.right")
								.font(.caption2.weight(.semibold))
								.foregroundStyle(.tertiary)
						}
						.padding(10)
						.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
					}
					.buttonStyle(.plain)
				}
			}
		}
		.padding(16)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
	}
	
	private var mapsCard: some View {
		VStack(alignment: .leading, spacing: 10) {
			Text("MAPS WITH THIS GROUP")
				.font(.caption.weight(.bold))
				.tracking(0.8)
				.foregroundStyle(.secondary)
			
			VStack(spacing: 8) {
				ForEach(squad.mapStats.prefix(8)) { mapStat in
					HStack(spacing: 10) {
						MapImage.splash(mapStat.id, bucket: .icon)
							.aspectRatio(contentMode: .fill)
							.frame(width: 48, height: 32)
							.clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
						
						VStack(alignment: .leading, spacing: 2) {
							Text(assets?.maps[mapStat.id]?.displayName ?? mapStat.id.rawValue)
								.font(.subheadline.weight(.semibold))
							Text("\(mapStat.matches)G · \(mapStat.wins)W–\(mapStat.losses)L · K/D \(GroupFormatters.kdText(mapStat.kd))")
								.font(.caption2.monospacedDigit())
								.foregroundStyle(.secondary)
						}
						
						Spacer()
						
						Text(GroupFormatters.percentText(mapStat.winRate))
							.font(.subheadline.weight(.bold).monospacedDigit())
							.foregroundStyle(GroupFormatters.winRateColor(mapStat.winRate, decided: mapStat.wins + mapStat.losses))
					}
					.padding(8)
					.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
				}
			}
		}
		.padding(16)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
	}
	
	private var matchesCard: some View {
		let limit = showAllMatches ? squad.recentMatches.count : 30
		let visible = squad.recentMatches.prefix(limit)
		return VStack(alignment: .leading, spacing: 10) {
			Text("MATCHES (\(squad.recentMatches.count))")
				.font(.caption.weight(.bold).monospacedDigit())
				.tracking(0.8)
				.foregroundStyle(.secondary)
				.padding(.horizontal, 4)
			
			LazyVStack(spacing: 0) {
				ForEach(visible.indexed(), id: \.element.id) { index, entry in
					NavigationLink {
						MatchDetailsContainer(matchID: entry.id, userID: userID)
					} label: {
						SharedMatchEntryRow(
							entry: entry,
							mapName: assets?.maps[entry.mapID]?.displayName ?? entry.mapID.rawValue,
							queueName: entry.queueID.flatMap { assets?.queues[$0]?.name }
						)
					}
					.buttonStyle(.tactileRow)
					
					if index < visible.endIndex - 1 || squad.recentMatches.count > limit {
						Divider().opacity(Double(0.22)).padding(.leading, 62)
					}
				}
				
				if squad.recentMatches.count > limit {
					Button {
						withAnimation(.easeInOut(duration: Double(0.2))) {
							showAllMatches = true
						}
					} label: {
						HStack {
							Text("Show All \(squad.recentMatches.count) Matches")
								.font(.subheadline.weight(.semibold))
								.foregroundStyle(.tint)
							Spacer()
							Image(systemName: "chevron.down")
								.font(.caption.weight(.semibold))
								.foregroundStyle(.secondary)
						}
						.padding(14)
						.contentShape(Rectangle())
					}
					.buttonStyle(.plain)
				}
			}
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
		}
	}
}

// MARK: - Custom Group Builder Sheet

struct CustomGroupBuilderSheet: View {
	let userID: User.ID
	let entries: [CachedGroupMatchSummary]
	let rrDeltaByMatchID: [Match.ID: Int]
	let friendHints: [User.ID: GroupFriendHint]
	let resolvedNames: [User.ID: ResolvedPlayerName]
	let isOwnAccount: Bool
	let selectableTeammates: [SquadMemberStat]
	let selectedActID: Season.ID?
	let queueScope: GroupPerformanceQueueScope
	let overallWinRate: Double
	
	@Environment(\.dismiss) private var dismiss
	
	@State private var search = ""
	@State private var selectedIDs: Set<User.ID> = []
	@State private var exactPartyOnly = false
	@State private var computedSquad: SquadPerformanceReport?
	@State private var showingDetail = false
	
	private struct PreviewKey: Equatable {
		var selectedIDs: Set<User.ID>
		var exactPartyOnly: Bool
	}
	
	private var filteredTeammates: [SquadMemberStat] {
		let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !query.isEmpty else { return selectableTeammates }
		return selectableTeammates.filter {
			$0.displayName.localizedCaseInsensitiveContains(query)
		}
	}
	
	private var stackHeadline: String {
		let totalSize = selectedIDs.count + 1
		if selectedIDs.isEmpty {
			return String(localized: "Select 1–4 teammates")
		}
		return GroupPerformanceCalculator.stackLabel(for: totalSize)
	}
	
	var body: some View {
		NavigationStack {
			VStack(spacing: 0) {
				ScrollView {
					LazyVStack(alignment: .leading, spacing: 14) {
						VStack(alignment: .leading, spacing: 10) {
							Picker("Match Criteria", selection: $exactPartyOnly) {
								Text("Includes Selected").tag(false)
								Text("Exact Stack Only").tag(true)
							}
							.pickerStyle(.segmented)
							
							Text(exactPartyOnly
								 ? (isOwnAccount
									? LocalizedStringKey("Matches where your party consisted of ONLY you and the selected players.")
									: LocalizedStringKey("Matches where their party consisted of ONLY them and the selected players."))
								 : (isOwnAccount
									? LocalizedStringKey("Matches where all selected players were in your party (including larger stacks).")
									: LocalizedStringKey("Matches where all selected players were in their party (including larger stacks).")))
								.font(.caption)
								.foregroundStyle(.secondary)
						}
						.padding(14)
						.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
						
						HStack(spacing: 8) {
							Image(systemName: "magnifyingglass")
								.font(.subheadline)
								.foregroundStyle(.secondary)
							TextField("Search party teammates", text: $search)
								.textInputAutocapitalization(.never)
								.autocorrectionDisabled()
							if !search.isEmpty {
								Button {
									search = ""
								} label: {
									Image(systemName: "xmark.circle.fill")
										.foregroundStyle(.secondary)
								}
								.buttonStyle(.plain)
							}
						}
						.padding(.horizontal, 12)
						.padding(.vertical, 10)
						.background(Color.secondaryGroupedBackground, in: Capsule())
						
						if filteredTeammates.isEmpty {
							VStack(spacing: 8) {
								Image(systemName: "person.3")
									.font(.title2)
									.foregroundStyle(.secondary)
								Text("No Party Teammates Available")
									.font(.subheadline.weight(.semibold))
								Text("Sync or play matches with friends in a party to build a custom duo, trio, or full stack.")
									.font(.caption)
									.foregroundStyle(.secondary)
									.multilineTextAlignment(.center)
							}
							.frame(maxWidth: .infinity)
							.padding(24)
							.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
						} else {
							LazyVStack(spacing: 0) {
								ForEach(Array(filteredTeammates.enumerated()), id: \.element.id) { index, mate in
									let isSelected = selectedIDs.contains(mate.id)
									let canSelectMore = selectedIDs.count < 4 || isSelected
									Button {
										withAnimation(.easeInOut(duration: Double(0.14))) {
											if isSelected {
												selectedIDs.remove(mate.id)
											} else if selectedIDs.count < 4 {
												selectedIDs.insert(mate.id)
											}
										}
									} label: {
										HStack(spacing: 12) {
											GroupAvatarTile(cardID: mate.cardID, size: 40)
											
											VStack(alignment: .leading, spacing: 2) {
												if mate.hasResolvedName {
													(Text(AppSettings.isStreamerModeEnabled ? "•••••" : mate.gameName)
														.font(.subheadline.weight(.semibold))
														.foregroundColor(.primary)
													+ Text(AppSettings.isStreamerModeEnabled ? " #••••" : (mate.tagLine.isEmpty ? "" : " #\(mate.tagLine)"))
														.font(.caption)
														.foregroundColor(.secondary))
													.lineLimit(1)
													.minimumScaleFactor(0.88)
												} else {
													Text("Unknown Player")
														.font(.subheadline.weight(.semibold))
														.foregroundStyle(.secondary)
														.lineLimit(1)
												}
												(mate.matches == 1 ? Text("1 party match") : Text("\(mate.matches) party matches"))
													.font(.caption)
													.foregroundStyle(.secondary)
											}
											
											Spacer()
											
											Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
												.font(.title3)
												.foregroundStyle(isSelected ? Color.accentColor : Color.secondary.opacity(Double(0.5)))
										}
										.padding(.horizontal, 14)
										.padding(.vertical, 10)
										.opacity(canSelectMore ? 1 : Double(0.45))
										.contentShape(Rectangle())
									}
									.buttonStyle(.plain)
									.disabled(!canSelectMore)
									
									if index < filteredTeammates.count - 1 {
										Divider().opacity(Double(0.22)).padding(.leading, 66)
									}
								}
							}
							.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
						}
					}
					.padding(16)
				}
				
				bottomPreviewBar
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationDestination(isPresented: $showingDetail) {
				if let computedSquad {
					SquadDetailView(userID: userID, squad: computedSquad, isOwnAccount: isOwnAccount)
				}
			}
			.navigationTitle("Custom Group")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button("Close") { dismiss() }
				}
				
				if !selectedIDs.isEmpty {
					ToolbarItem(placement: .navigationBarTrailing) {
						Button("Clear") {
							selectedIDs.removeAll()
						}
					}
				}
			}
			.task(id: PreviewKey(selectedIDs: selectedIDs, exactPartyOnly: exactPartyOnly)) {
				await recomputePreview()
			}
		}
	}
	
	private var bottomPreviewBar: some View {
		VStack(spacing: 10) {
			Divider().opacity(Double(0.25))
			
			HStack {
				VStack(alignment: .leading, spacing: 2) {
					Text(stackHeadline)
						.font(.subheadline.weight(.bold))
					if let computedSquad {
						let stats = computedSquad.stats
						Text("\(stats.matches)G · \(stats.recordText) · \(GroupFormatters.percentText(stats.winRate)) WR")
							.font(.caption.monospacedDigit())
							.foregroundStyle(.secondary)
					} else if !selectedIDs.isEmpty {
						Text("No matching games found with this combination.")
							.font(.caption)
							.foregroundStyle(.secondary)
					} else {
						Text(isOwnAccount
							? LocalizedStringKey("Choose friends to inspect your combined stats")
							: LocalizedStringKey("Choose teammates to inspect combined stats"))
							.font(.caption)
							.foregroundStyle(.secondary)
					}
				}
				
				Spacer()
				
				Button {
					if computedSquad != nil {
						showingDetail = true
					}
				} label: {
					Text("View Stats")
						.font(.subheadline.weight(.bold))
						.foregroundStyle(.white)
						.padding(.horizontal, 16)
						.padding(.vertical, 10)
						.background(
							computedSquad != nil ? Color.accentColor : Color.secondary.opacity(Double(0.35)),
							in: Capsule()
						)
				}
				.buttonStyle(.plain)
				.disabled(computedSquad == nil)
			}
			.padding(.horizontal, 16)
			.padding(.bottom, 12)
		}
		.background(.ultraThinMaterial)
	}
	
	private func recomputePreview() async {
		let ids = selectedIDs
		guard !ids.isEmpty else {
			computedSquad = nil
			return
		}
		let exact = exactPartyOnly
		let allEntries = entries
		let rrMap = rrDeltaByMatchID
		let hints = friendHints
		let names = resolvedNames
		let ownAccount = isOwnAccount
		let actID = selectedActID
		let scope = queueScope
		let baseWR = overallWinRate
		
		let result = await Task.detached(priority: .userInitiated) {
			GroupPerformanceCalculator.computeCustomSquad(
				entries: allEntries,
				rrDeltaByMatchID: rrMap,
				friendHints: hints,
				resolvedNames: names,
				isOwnAccount: ownAccount,
				selectedMemberIDs: ids,
				exactPartyOnly: exact,
				selectedActID: actID,
				queueScope: scope,
				overallWinRate: baseWR
			)
		}.value
		
		guard !Task.isCancelled else { return }
		computedSquad = result
	}
}
