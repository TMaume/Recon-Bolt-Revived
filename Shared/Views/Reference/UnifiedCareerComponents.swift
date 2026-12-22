import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct UnifiedCareerHeroCard: View {
	let report: UnifiedCareerReport
	
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			HStack(spacing: 12) {
				VStack(alignment: .leading, spacing: 3) {
					HStack(spacing: 6) {
						Text("MERGED PROFILE")
							.font(.system(size: 10, weight: .bold))
							.tracking(1.1)
							.foregroundStyle(.secondary)
						Text("\(report.breakdown.count) ACCOUNTS")
							.font(.system(size: 9, weight: .black))
							.foregroundStyle(Color.accentColor)
							.padding(.horizontal, 6)
							.padding(.vertical, 2)
							.background(Color.accentColor.opacity(Double(0.14)), in: Capsule())
					}
					
					HStack(alignment: .firstTextBaseline, spacing: 8) {
						Text("\(Int(report.winRate.rounded()))% WR")
							.font(.system(size: 26, weight: .black, design: .rounded).monospacedDigit())
							.foregroundStyle(report.winRate >= Double(50) ? Color.valorantPositive : .primary)
						Text("· \(formatPlaytime(report.totalPlaytime))")
							.font(.subheadline.weight(.bold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
					
					Text("\(report.totalMatches) matches · \(report.wins)W–\(report.losses)L · \(report.cachedDetailedMatches) detailed")
						.font(.caption.monospacedDigit())
						.foregroundStyle(.secondary)
				}
				
				Spacer()
				
				if let peakTier = report.highestPeakTier {
					rankPill(label: "BEST PEAK", tier: peakTier)
				} else if let currentTier = report.highestCurrentTier {
					rankPill(label: "TOP RANK", tier: currentTier)
				}
			}
			
			HStack(spacing: 0) {
				heroMetric("WIN %", String(format: "%.1f%%", report.winRate), tint: report.winRate >= Double(50) ? .valorantPositive : .primary)
				heroMetric("K/D", String(format: "%.2f", report.kdRatio), tint: report.kdRatio >= Double(1) ? .valorantBlue : .primary)
				heroMetric("ACS", "\(report.avgACS)", tint: .primary)
				heroMetric("HS%", String(format: "%.1f%%", report.hsPercent), tint: .primary)
			}
			.padding(.vertical, 10)
			.background(
				Color.tertiaryGroupedBackground.opacity(Double(0.7)),
				in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous)
			)

			if !report.breakdown.isEmpty {
				ScrollView(.horizontal, showsIndicators: false) {
					HStack(spacing: 8) {
						ForEach(report.breakdown) { row in
							HStack(spacing: 6) {
								CompetitiveTierImage(tier: row.currentTier ?? 0)
									.frame(width: 22, height: 22)
								Text(row.shortName)
									.font(.caption2.weight(.bold))
									.foregroundStyle(.primary)
									.lineLimit(1)
								if let rr = row.currentRR, (row.currentTier ?? 0) >= 3 {
									Text("\(rr) RR")
										.font(.caption2.monospacedDigit())
										.foregroundStyle(.secondary)
								}
							}
							.padding(.horizontal, 8)
							.padding(.vertical, 5)
							.background(Color.tertiaryGroupedBackground.opacity(Double(0.75)), in: Capsule())
						}
					}
				}
			}
		}
		.padding(16)
		.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme, accentTint: .accentColor)
	}
	
	private func rankPill(label: LocalizedStringKey, tier: Int) -> some View {
		VStack(spacing: 3) {
			CompetitiveTierImage(tier: tier)
				.frame(width: 30, height: 30)
			Text(label)
				.font(.system(size: 8.5, weight: .bold))
				.foregroundStyle(.secondary)
		}
		.padding(.horizontal, 8)
		.padding(.vertical, 6)
		.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
	}
	
	private func heroMetric(_ label: LocalizedStringKey, _ value: String, tint: Color) -> some View {
		VStack(spacing: 2) {
			Text(value)
				.font(.subheadline.weight(.bold).monospacedDigit())
				.foregroundStyle(tint)
			Text(label)
				.font(.system(size: 9, weight: .semibold))
				.foregroundStyle(.secondary)
		}
		.frame(maxWidth: .infinity)
	}
	
	private func formatPlaytime(_ interval: TimeInterval) -> String {
		let totalMins = Int((interval / Double(60)).rounded())
		let hours = totalMins / 60
		let mins = totalMins % 60
		return hours > 0 ? String(localized: "\(hours)h \(mins)m") : String(localized: "\(mins)m")
	}
}

struct UnifiedAccountBreakdownRowView: View {
	let row: AccountBreakdownRow
	let tint: Color
	let onSwitchActive: () -> Void
	
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		NavigationLink {
			MatchListView(userID: row.id)
		} label: {
			HStack(spacing: 10) {
				CompetitiveTierImage(tier: row.currentTier ?? 0)
					.frame(width: 34, height: 34)
				
				VStack(alignment: .leading, spacing: 2) {
					HStack(spacing: 6) {
						Circle()
							.fill(tint)
							.frame(width: 6, height: 6)
						Text(row.displayName)
							.font(.subheadline.weight(.bold))
							.foregroundStyle(.primary)
							.lineLimit(1)
						if row.isActive {
							Text("ACTIVE")
								.font(.system(size: 8.5, weight: .black))
								.foregroundStyle(Color.accentColor)
								.padding(.horizontal, 5)
								.padding(.vertical, 1)
								.background(Color.accentColor.opacity(Double(0.14)), in: Capsule())
						}
					}
					
					Text("\(row.wins)W–\(row.losses)L (\(Int(row.winRate.rounded()))%) · \(String(format: "%.2f", row.kd)) K/D")
						.font(.caption2.monospacedDigit())
						.foregroundStyle(.secondary)
				}
				
				Spacer()
				
				if !row.isActive {
					Button("Use") {
						onSwitchActive()
					}
					.font(.caption2.weight(.bold))
					.foregroundStyle(Color.accentColor)
					.padding(.horizontal, 8)
					.padding(.vertical, 4)
					.background(Color.accentColor.opacity(Double(0.14)), in: Capsule())
					.buttonStyle(.plain)
				}
				
				Image(systemName: "chevron.right")
					.font(.caption2.weight(.semibold))
					.foregroundStyle(.tertiary)
			}
			.padding(12)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		}
		.buttonStyle(.reconCardPress)
	}
}

struct UnifiedAgentRowView: View {
	let stat: UnifiedAgentStat
	
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		let agentName = assets?.agents[stat.agentID]?.displayName ?? String(localized: "Agent")
		let wrPct = Int((stat.winRate * Double(100)).rounded())
		
		HStack(spacing: 10) {
			AgentImage.icon(stat.agentID, outlineRadius: 1.5)
				.frame(width: 36, height: 36)
				.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
				.clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
			
			VStack(alignment: .leading, spacing: 2) {
				HStack(spacing: 6) {
					Text(agentName)
						.font(.subheadline.weight(.bold))
					if stat.accountCount > 1 {
						Text("\(stat.accountCount) accts")
							.font(.system(size: 9, weight: .bold))
							.foregroundStyle(Color.valorantBlue)
							.padding(.horizontal, 6)
							.padding(.vertical, 2)
							.background(Color.valorantBlue.opacity(Double(0.14)), in: Capsule())
					}
				}
				Text("\(stat.matches) matches · \(stat.avgACS) ACS")
					.font(.caption2.monospacedDigit())
					.foregroundStyle(.secondary)
			}
			
			Spacer()
			
			VStack(alignment: .trailing, spacing: 2) {
				Text("\(wrPct)% WR")
					.font(.caption.weight(.bold).monospacedDigit())
					.foregroundStyle(wrPct >= 50 ? Color.valorantPositive : Color.valorantRed)
				Text(String(format: "%.2f K/D", stat.kd))
					.font(.caption2.monospacedDigit())
					.foregroundStyle(.secondary)
			}
		}
		.padding(11)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
	}
}

struct UnifiedMapRowView: View {
	let stat: UnifiedMapStat
	
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		let mapName = assets?.maps[stat.mapID]?.displayName ?? stat.mapID.rawValue
		let wrPct = Int((stat.winRate * Double(100)).rounded())
		
		HStack(spacing: 10) {
			MapImage.splash(stat.mapID, bucket: .icon)
				.scaledToFill()
				.frame(width: 48, height: 34)
				.clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
			
			VStack(alignment: .leading, spacing: 2) {
				Text(mapName)
					.font(.subheadline.weight(.bold))
				Text("\(stat.wins)W–\(stat.losses)L · \(stat.avgACS) ACS")
					.font(.caption2.monospacedDigit())
					.foregroundStyle(.secondary)
			}
			
			Spacer()
			
			VStack(alignment: .trailing, spacing: 2) {
				Text("\(wrPct)% WR")
					.font(.caption.weight(.bold).monospacedDigit())
					.foregroundStyle(wrPct >= 50 ? Color.valorantPositive : Color.valorantRed)
				Text(String(format: "%.2f K/D", stat.kd))
					.font(.caption2.monospacedDigit())
					.foregroundStyle(.secondary)
			}
		}
		.padding(11)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
	}
}

struct UnifiedMatchRowView: View {
	let item: UnifiedMatchItem
	let tint: Color
	
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		let mapID = item.details?.matchInfo.mapID ?? item.update.mapID
		let mapName = mapID.flatMap { assets?.maps[$0]?.displayName } ?? String(localized: "Match")
		let player = item.details?.players.firstElement(withID: item.accountID)
		let won = item.details?.teams.first(where: \.won)?.id == player?.teamID
		let hasWinner = item.details?.teams.contains(where: \.won) ?? false
		
		NavigationLink {
			MatchDetailsContainer(matchID: item.update.id, userID: item.accountID)
		} label: {
			HStack(spacing: 10) {
				RoundedRectangle(cornerRadius: 2, style: .continuous)
					.fill(!hasWinner ? Color.secondary.opacity(Double(0.4)) : (won ? Color.valorantPositive : Color.valorantRed))
					.frame(width: 3.5, height: 36)
				
				if let agentID = player?.agentID {
					AgentImage.icon(agentID, outlineRadius: 1.5)
						.frame(width: 36, height: 36)
						.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
						.clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
				} else {
					Image(systemName: "shield.lefthalf.filled")
						.foregroundStyle(.secondary)
						.frame(width: 36, height: 36)
						.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
				}
				
				VStack(alignment: .leading, spacing: 2) {
					HStack(spacing: 6) {
						Text(mapName)
							.font(.subheadline.weight(.bold))
							.foregroundStyle(.primary)
						if let myTeam = item.details?.teams.first(where: { $0.id == player?.teamID }),
						   let enemyTeam = item.details?.teams.first(where: { $0.id != player?.teamID }) {
							Text("\(myTeam.roundsWon)–\(enemyTeam.roundsWon)")
								.font(.caption.weight(.bold).monospacedDigit())
								.foregroundStyle(!hasWinner ? .secondary : (won ? Color.valorantPositive : Color.valorantRed))
						}
						Text(item.accountShortName)
							.font(.system(size: 9.5, weight: .bold))
							.foregroundStyle(tint)
							.padding(.horizontal, 6)
							.padding(.vertical, 1.5)
							.background(tint.opacity(Double(0.14)), in: Capsule())
							.lineLimit(1)
					}
					
					if let stats = player?.stats {
						let acs = stats.roundsPlayed > 0
							? Int((Double(stats.score) / Double(stats.roundsPlayed)).rounded())
							: 0
						Text("\(stats.kills)/\(stats.deaths)/\(stats.assists) · \(acs) ACS · \(item.update.startTime.formatted(.dateTime.day().month(.abbreviated)))")
							.font(.caption2.monospacedDigit())
							.foregroundStyle(.secondary)
					} else {
						Text(item.update.startTime.formatted(.dateTime.day().month(.abbreviated).hour().minute()))
							.font(.caption2.monospacedDigit())
							.foregroundStyle(.secondary)
					}
				}
				
				Spacer()
				
				if item.update.isRanked {
					let rr = item.update.ratingEarned
					Text(rr > 0 ? String(localized: "+\(rr) RR") : String(localized: "\(rr) RR"))
						.font(.caption.weight(.bold).monospacedDigit())
						.foregroundStyle(rr > 0 ? Color.valorantPositive : (rr < 0 ? Color.valorantRed : .secondary))
				} else if item.details != nil {
					Text(!hasWinner ? LocalizedStringKey("DRAW") : (won ? LocalizedStringKey("WIN") : LocalizedStringKey("LOSS")))
						.font(.caption2.weight(.heavy))
						.foregroundStyle(!hasWinner ? .secondary : (won ? Color.valorantPositive : Color.valorantRed))
				}
				
				Image(systemName: "chevron.right")
					.font(.caption2.weight(.semibold))
					.foregroundStyle(.tertiary)
			}
			.padding(11)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		}
		.buttonStyle(.reconCardPress)
	}
}
