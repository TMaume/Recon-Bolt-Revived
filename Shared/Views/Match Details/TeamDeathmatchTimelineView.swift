import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct TeamDeathmatchTimelineView: View {
	private enum ScopeMode: String, CaseIterable, Identifiable {
		case focusedPlayer = "Focused Player"
		case allKills = "All Kills"
		var id: String { rawValue }
		
		var localizedTitle: String {
			switch self {
			case .focusedPlayer: return String(localized: "Focused Player")
			case .allKills: return String(localized: "All Kills")
			}
		}
	}
	
	private enum StageFilter: Hashable, Identifiable {
		case all
		case stage(Int)
		
		var id: String {
			switch self {
			case .all: return "all"
			case .stage(let s): return "s\(s)"
			}
		}
		
		var label: String {
			switch self {
			case .all: return String(localized: "All")
			case .stage(let s): return "S\(s)"
			}
		}
		
		var stageNumber: Int? {
			if case .stage(let s) = self { return s }
			return nil
		}
	}
	
	let data: MatchViewData
	let analytics: MatchAnalytics
	let focusedPlayer: Player
	var resolvedUsers: [Player.ID: User] = [:]
	
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.shouldAnonymize) private var shouldAnonymize
	
	@State private var scopeMode: ScopeMode = .focusedPlayer
	@State private var selectedStage: StageFilter = .all
	
	private var playersByID: [Player.ID: Player] {
		Dictionary(uniqueKeysWithValues: data.details.players.map { ($0.id, $0) })
	}
	
	var body: some View {
		if let tdm = analytics.tdm, let summary = tdm.summary(for: focusedPlayer.id) {
			let stages: [StageFilter] = [.all] + summary.stages.map { .stage($0.stageNumber) }
			let feed = tdm.killFeed(
				stageFilter: selectedStage.stageNumber,
				focusedPlayerID: scopeMode == .focusedPlayer ? focusedPlayer.id : nil
			)
			
			VStack(alignment: .leading, spacing: 14) {
				ReconSegmentedBar(
					options: ScopeMode.allCases,
					selection: $scopeMode,
					label: \.localizedTitle
				)
				
				scoreRaceCard(tdm: tdm)
				
				stageBreakdownCard(summary: summary)
				
				stageFilterStrip(stages: stages)
				
				killFeedCard(entries: feed)
			}
			.padding(.bottom, 72)
		} else {
			Text("Team Deathmatch timeline unavailable.")
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.frame(maxWidth: .infinity)
				.padding(24)
				.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
				.cardStroke(AppRadius.card, colorScheme: colorScheme)
		}
	}
	
	// MARK: - Score Race Chart
	
	private func scoreRaceCard(tdm: TeamDeathmatchAnalytics) -> some View {
		let points = tdm.scoreTimeline(for: focusedPlayer.teamID)
		let ownScore = tdm.finalScoresByTeam[focusedPlayer.teamID] ?? 0
		let enemyTeamID = data.details.teams.first(where: { $0.id != focusedPlayer.teamID })?.id
		let enemyScore = enemyTeamID.flatMap { tdm.finalScoresByTeam[$0] } ?? 0
		
		return VStack(alignment: .leading, spacing: 8) {
			HStack {
				Text("SCORE PROGRESSION")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
				Spacer()
				Text("\(ownScore) – \(enemyScore)")
					.font(.caption.weight(.bold).monospacedDigit())
					.foregroundStyle(.primary)
			}
			.padding(.horizontal, 4)
			
			VStack(spacing: 12) {
				TDMScoreRaceCanvas(
					points: points,
					durationMillis: tdm.durationMillis,
					targetPoints: tdm.targetPoints
				)
				.frame(height: 150)
				
				HStack(spacing: 16) {
					legendDot(color: .valorantBlue, label: "Your Team (\(ownScore))")
					legendDot(color: .valorantRed, label: "Enemy Team (\(enemyScore))")
					Spacer()
					Text(TeamDeathmatchAnalytics.formatMatchTime(tdm.durationMillis))
						.font(.caption2.monospacedDigit())
						.foregroundStyle(.secondary)
				}
			}
			.padding(14)
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
			.cardStroke(AppRadius.card, colorScheme: colorScheme)
		}
	}
	
	private func legendDot(color: Color, label: LocalizedStringKey) -> some View {
		HStack(spacing: 6) {
			Circle().fill(color).frame(width: 8, height: 8)
			Text(label)
				.font(.caption2.weight(.semibold))
				.foregroundStyle(.secondary)
		}
	}
	
	// MARK: - Stage Breakdown
	
	private func stageBreakdownCard(summary: TDMPlayerSummary) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			Text("WEAPON STAGES")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.secondary)
				.padding(.horizontal, 4)
			
			VStack(spacing: 0) {
				ForEach(Array(summary.stages.enumerated()), id: \.element.id) { index, stage in
					let isSelected = selectedStage == .stage(stage.stageNumber)
					
					Button {
						withAnimation(.easeInOut(duration: Double(0.16))) {
							selectedStage = isSelected ? .all : .stage(stage.stageNumber)
						}
					} label: {
						HStack(spacing: 10) {
							Text("S\(stage.stageNumber)")
								.font(.caption.weight(.black).monospacedDigit())
								.foregroundStyle(isSelected ? .white : Color.accentColor)
								.frame(width: 28, height: 28)
								.background(
									isSelected ? Color.accentColor : Color.accentColor.opacity(Double(0.14)),
									in: RoundedRectangle(cornerRadius: 7, style: .continuous)
								)
							
							VStack(alignment: .leading, spacing: 2) {
								Text("Stage \(stage.stageNumber) · \(stage.timeRangeLabel)")
									.font(.subheadline.weight(.semibold))
									.foregroundStyle(.primary)
								
								HStack(spacing: 4) {
									Text("Team +\(stage.ownTeamPointsDelta)")
										.foregroundStyle(Color.valorantBlue)
									Text("vs")
										.foregroundStyle(.tertiary)
									Text("+\(stage.enemyTeamPointsDelta)")
										.foregroundStyle(Color.valorantRed)
								}
								.font(.caption2.weight(.semibold).monospacedDigit())
							}
							
							Spacer()
							
							if let wid = stage.topWeaponID {
								WeaponImage.killStreamIcon(wid)
									.scaledToFit()
									.frame(maxWidth: 42, maxHeight: 16)
									.foregroundStyle(.secondary)
							}
							
							VStack(alignment: .trailing, spacing: 1) {
								Text("\(stage.kills)/\(stage.deaths)/\(stage.assists)")
									.font(.subheadline.weight(.bold).monospacedDigit())
									.foregroundStyle(.primary)
								Text("K/D/A")
									.font(.system(size: 9, weight: .semibold))
									.foregroundStyle(.secondary)
							}
							.frame(minWidth: 48, alignment: .trailing)
						}
						.padding(.horizontal, 14)
						.padding(.vertical, 11)
						.background(isSelected ? Color.accentColor.opacity(Double(0.08)) : Color.clear)
						.contentShape(Rectangle())
					}
					.buttonStyle(.plain)
					
					if index < summary.stages.count - 1 {
						Divider().opacity(Double(0.24)).padding(.leading, 14)
					}
				}
			}
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
			.cardStroke(AppRadius.card, colorScheme: colorScheme)
		}
	}
	
	// MARK: - Stage Filter Strip & Killfeed
	
	private func stageFilterStrip(stages: [StageFilter]) -> some View {
		ScrollView(.horizontal, showsIndicators: false) {
			HStack(spacing: 6) {
				ForEach(stages) { filter in
					let active = selectedStage == filter
					Button {
						withAnimation(.easeInOut(duration: Double(0.15))) {
							selectedStage = filter
						}
					} label: {
						Text(filter.label)
							.font(.caption.weight(.bold))
							.foregroundStyle(active ? .white : .secondary)
							.padding(.horizontal, 12)
							.padding(.vertical, 6)
							.background(
								active ? Color.accentColor : Color.secondaryGroupedBackground,
								in: Capsule()
							)
							.overlay {
								if !active {
									Capsule().strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.6)
								}
							}
					}
					.buttonStyle(.plain)
				}
			}
			.padding(.horizontal, 2)
		}
	}
	
	private func killFeedCard(entries: [TDMKillFeedEntry]) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			HStack {
				Text("KILLFEED")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
				Spacer()
				Text("\(entries.count) events")
					.font(.caption2.monospacedDigit())
					.foregroundStyle(.secondary)
			}
			.padding(.horizontal, 4)
			
			if entries.isEmpty {
				Text("No eliminations match this filter.")
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity)
					.padding(24)
					.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
					.cardStroke(AppRadius.card, colorScheme: colorScheme)
			} else {
				VStack(spacing: 0) {
					ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
						killFeedRow(entry)
						if index < entries.count - 1 {
							Divider().opacity(Double(0.22)).padding(.leading, 14)
						}
					}
				}
				.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
				.cardStroke(AppRadius.card, colorScheme: colorScheme)
			}
		}
	}
	
	private func killFeedRow(_ entry: TDMKillFeedEntry) -> some View {
		let killerPlayer = entry.killer.flatMap { playersByID[$0] }
		let victimPlayer = playersByID[entry.victim]
		let ownTeamID = focusedPlayer.teamID
		let enemyTeamID = data.details.teams.first(where: { $0.id != ownTeamID })?.id
		let ownRunning = entry.runningScoreByTeam[ownTeamID] ?? 0
		let enemyRunning = enemyTeamID.flatMap { entry.runningScoreByTeam[$0] } ?? 0
		let isFocusedKiller = entry.killer == focusedPlayer.id
		let isFocusedVictim = entry.victim == focusedPlayer.id
		
		return HStack(spacing: 8) {
			Text(TeamDeathmatchAnalytics.formatMatchTime(entry.timeMillis))
				.font(.caption2.weight(.bold).monospacedDigit())
				.foregroundStyle(.secondary)
				.frame(width: 34, alignment: .leading)
			
			if let killerPlayer {
				HStack(spacing: 4) {
					agentThumb(player: killerPlayer, size: 18)
					Text(playerName(killerPlayer))
						.font(.caption.weight(isFocusedKiller ? .bold : .semibold))
						.foregroundStyle(data.relativeColor(of: killerPlayer) ?? .primary)
						.lineLimit(1)
				}
			} else {
				Text(entry.damageFallback ?? String(localized: "Self"))
					.font(.caption.weight(.medium))
					.foregroundStyle(.secondary)
					.lineLimit(1)
			}
			
			if let weaponID = entry.weaponID {
				WeaponImage.killStreamIcon(weaponID)
					.scaledToFit()
					.frame(maxWidth: 30, maxHeight: 12)
					.foregroundStyle(.secondary)
			} else if entry.isAbilityKill {
				Image(systemName: "sparkles")
					.font(.system(size: 10, weight: .bold))
					.foregroundStyle(.orange)
			} else {
				Image(systemName: "arrow.right")
					.font(.system(size: 9, weight: .bold))
					.foregroundStyle(.tertiary)
			}
			
			if let victimPlayer {
				HStack(spacing: 4) {
					agentThumb(player: victimPlayer, size: 18)
					Text(playerName(victimPlayer))
						.font(.caption.weight(isFocusedVictim ? .bold : .medium))
						.foregroundStyle(data.relativeColor(of: victimPlayer) ?? .secondary)
						.lineLimit(1)
				}
			}
			
			Spacer(minLength: 4)
			
			if entry.killerStreak >= 3 {
				HStack(spacing: 2) {
					Image(systemName: "flame.fill")
						.font(.system(size: 8.5))
					Text("\(entry.killerStreak)x")
						.font(.system(size: 9.5, weight: .black).monospacedDigit())
				}
				.foregroundStyle(.orange)
				.padding(.horizontal, 5)
				.padding(.vertical, 2)
				.background(Color.orange.opacity(Double(0.15)), in: Capsule())
				.fixedSize(horizontal: true, vertical: false)
			}
			
			Text("\(ownRunning)–\(enemyRunning)")
				.font(.system(size: 10, weight: .semibold).monospacedDigit())
				.foregroundStyle(.secondary)
				.fixedSize(horizontal: true, vertical: false)
		}
		.padding(.horizontal, 12)
		.padding(.vertical, 9)
		.background(
			isFocusedKiller
				? Color.valorantBlue.opacity(Double(0.08))
				: (isFocusedVictim ? Color.valorantRed.opacity(Double(0.06)) : Color.clear)
		)
	}
	
	@ViewBuilder
	private func agentThumb(player: Player, size: CGFloat) -> some View {
		if let agentID = player.agentID {
			AgentImage.icon(agentID)
				.frame(width: size, height: size)
				.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
				.clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
		}
	}
	
	private func playerName(_ player: Player) -> String {
		if shouldAnonymize(player.id) { return String(localized: "Player") }
		return player.resolvedDisplayName(using: resolvedUsers)
	}
}

private struct TDMScoreRaceCanvas: View {
	let points: [TDMScorePoint]
	let durationMillis: Int
	let targetPoints: Int
	
	var body: some View {
		Canvas { context, size in
			let w = size.width
			let h = size.height
			let topPad: CGFloat = 14
			let botPad: CGFloat = 20
			let plotH = max(20, h - topPad - botPad)
			let maxScore = CGFloat(max(10, targetPoints))
			let maxTime = CGFloat(max(1, durationMillis))
			
			func pt(timeMs: Int, score: Int) -> CGPoint {
				let x = w * min(1, max(0, CGFloat(timeMs) / maxTime))
				let y = topPad + plotH * (1 - min(1, max(0, CGFloat(score) / maxScore)))
				return CGPoint(x: x, y: y)
			}
			
			// Horizontal guide lines (50 & 100)
			for mark in [50, targetPoints] where mark > 0 && mark <= targetPoints {
				let y = topPad + plotH * (1 - CGFloat(mark) / maxScore)
				var path = Path()
				path.move(to: CGPoint(x: 0, y: y))
				path.addLine(to: CGPoint(x: w, y: y))
				context.stroke(
					path,
					with: .color(Color.secondary.opacity(Double(0.22))),
					style: StrokeStyle(lineWidth: 0.75, dash: [3, 3])
				)
				let txt = context.resolve(
					Text("\(mark)")
						.font(.system(size: 8.5, weight: .medium).monospacedDigit())
						.foregroundColor(.secondary)
				)
				context.draw(txt, at: CGPoint(x: 12, y: max(8, y - 6)))
			}
			
			// Stage boundary vertical dashed markers (1:30, 3:30, 5:30)
			let stageStarts = [(90_000, "S2"), (210_000, "S3"), (330_000, "S4")]
			for (ms, label) in stageStarts where ms < durationMillis {
				let x = w * (CGFloat(ms) / maxTime)
				var path = Path()
				path.move(to: CGPoint(x: x, y: topPad))
				path.addLine(to: CGPoint(x: x, y: topPad + plotH))
				context.stroke(
					path,
					with: .color(Color.secondary.opacity(Double(0.28))),
					style: StrokeStyle(lineWidth: 0.8, dash: [3, 4])
				)
				let txt = context.resolve(
					Text(label)
						.font(.system(size: 8.5, weight: .bold))
						.foregroundColor(.secondary)
				)
				context.draw(txt, at: CGPoint(x: x, y: h - 7))
			}
			
			guard !points.isEmpty else { return }
			
			let enemyPath = Path { p in
				for (i, sample) in points.enumerated() {
					let c = pt(timeMs: sample.timeMillis, score: sample.enemyScore)
					if i == 0 { p.move(to: c) } else { p.addLine(to: c) }
				}
			}
			context.stroke(enemyPath, with: .color(.valorantRed), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
			
			let ownPath = Path { p in
				for (i, sample) in points.enumerated() {
					let c = pt(timeMs: sample.timeMillis, score: sample.ownScore)
					if i == 0 { p.move(to: c) } else { p.addLine(to: c) }
				}
			}
			context.stroke(ownPath, with: .color(.valorantBlue), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
			
			if let last = points.last {
				let ownEnd = pt(timeMs: last.timeMillis, score: last.ownScore)
				let enemyEnd = pt(timeMs: last.timeMillis, score: last.enemyScore)
				context.fill(Path(ellipseIn: CGRect(x: ownEnd.x - 3.5, y: ownEnd.y - 3.5, width: 7, height: 7)), with: .color(.valorantBlue))
				context.fill(Path(ellipseIn: CGRect(x: enemyEnd.x - 3.5, y: enemyEnd.y - 3.5, width: 7, height: 7)), with: .color(.valorantRed))
			}
		}
	}
}
