import ReconBoltWidgetCore
import SwiftUI

struct PassPlannerCard: View {
	var planner: PassPlanner
	var includeEpilogue: Binding<Bool>?
	
	@State private var isExpanded = false
	
	var body: some View {
		VStack(spacing: 0) {
			Button {
				withAnimation(.easeInOut(duration: Double(0.2))) {
					isExpanded.toggle()
				}
			} label: {
				HStack(spacing: 10) {
					Image(systemName: "calendar.badge.clock")
						.foregroundStyle(Color.accentColor)
					Text("Pass Planner")
						.font(.subheadline.weight(.semibold))
					Spacer()
					Text("\(planner.dailyXPRequired.formatted()) XP/day")
						.font(.caption.monospacedDigit())
						.foregroundStyle(.secondary)
					Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.secondary)
				}
				.padding(12)
			}
			.buttonStyle(.plain)
			
			if isExpanded {
				Divider()
					.padding(.horizontal, 12)
				
				VStack(alignment: .leading, spacing: 12) {
					if let includeEpilogue {
						Toggle("Include Epilogue (Levels 51–55)", isOn: includeEpilogue)
							.font(.caption)
							.tint(Color.accentColor)
					}
					
					Text("Know whether you'll finish your battle pass in time: a clear verdict from your match pace and the mission XP still ahead, with the exact pace you'd need.")
						.font(.caption)
						.foregroundStyle(.secondary)
					
					progressSection
					
					if let missions = planner.missionXPBreakdown {
						missionsSection(missions)
					}
					
					let projection = planner.paceProjection
					paceGrid(projection)
					
					verdictCard(projection)
					
					if projection.sampleCount > 0 {
						Group {
							if projection.sampleCount == 1 {
								Text("Based on your last 1 match. The projection uses your raw match XP — dailies, first wins, and weeklies (as they unlock) are estimated on top.")
							} else {
								Text("Based on your last \(projection.sampleCount) matches. The projection uses your raw match XP — dailies, first wins, and weeklies (as they unlock) are estimated on top.")
							}
						}
						.font(.caption2)
						.foregroundStyle(.secondary)
					}
					
					Divider()
					
					Text("Estimated Matches Needed (Total / Per Day)")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.secondary)
					
					ForEach(planner.breakdowns) { mode in
						HStack {
							Text(mode.name)
								.font(.caption)
							Spacer()
							Text("\(mode.totalGamesNeeded) total • \(String(format: "%.1f", mode.gamesPerDay))/day")
								.font(.caption.monospacedDigit())
								.foregroundStyle(.secondary)
						}
					}
				}
				.padding(12)
			}
		}
		.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 12))
	}
	
	private var progressSection: some View {
		let pct = Int((planner.progressFraction * Double(100)).rounded())
		return VStack(alignment: .leading, spacing: 6) {
			HStack {
				Text("\(pct)%")
					.font(.caption.weight(.bold).monospacedDigit())
					.foregroundStyle(Color.accentColor)
				Spacer()
				Text("\(planner.remainingXP.formatted()) XP to go")
					.font(.caption.weight(.semibold).monospacedDigit())
			}
			
			ZStack(alignment: .leading) {
				Capsule()
					.fill(Color.secondary.opacity(Double(0.22)))
				if planner.progressFraction > Double(0) {
					HorizontalFillCapsuleShape(fraction: planner.progressFraction, minWidth: 6)
						.fill(Color.accentColor)
				}
			}
			.frame(height: 5)
		}
	}
	
	private func missionsSection(_ missions: PassPlanner.MissionXPBreakdown) -> some View {
		VStack(alignment: .leading, spacing: 6) {
			HStack {
				Text("Banked in Missions")
					.font(.caption.weight(.semibold))
				Spacer()
				Text("\(missions.totalBankedXP.formatted()) XP")
					.font(.caption.weight(.bold).monospacedDigit())
			}
			
			missionRow(icon: "slider.horizontal.3", title: "Weekly missions", value: "\(missions.weeklyXP.formatted()) XP")
			missionRow(icon: "clock.arrow.circlepath", title: "Queued-up weeklies", value: "\(missions.queuedWeeklyXP.formatted()) XP")
			missionRow(icon: "calendar.badge.plus", title: "Upcoming weeklies", value: "\(missions.upcomingWeeklyXP.formatted()) XP")
			missionRow(icon: "sun.max", title: "Today's checkpoints", value: "\(missions.todayCheckpointsXP.formatted()) XP")
			missionRow(
				icon: "sunrise",
				title: "Future daily checkpoints",
				value: String(localized: "up to \(missions.futureDailyCheckpointsXP.formatted()) XP"),
				isSecondaryValue: true
			)
		}
	}
	
	private func missionRow(icon: String, title: LocalizedStringKey, value: String, isSecondaryValue: Bool = false) -> some View {
		HStack(spacing: 8) {
			Image(systemName: icon)
				.font(.caption2)
				.foregroundStyle(.secondary)
				.frame(width: 14)
			Text(title)
				.font(.caption)
				.foregroundStyle(.secondary)
			Spacer()
			Text(value)
				.font(.caption.monospacedDigit())
				.foregroundStyle(isSecondaryValue ? .secondary : .primary)
		}
	}
	
	private func paceGrid(_ projection: PassPlanner.PaceProjection) -> some View {
		let avgXPText = projection.avgXPPerMatch.map { $0.formatted() } ?? "—"
		let paceText = projection.matchesPerDay.map { String(localized: "\(String(format: "%.1f", $0)) / day") } ?? "—"
		let leftText = projection.matchesLeft.map { "≈ \($0)" } ?? "—"
		let reqText = projection.requiredPacePerDay.map { String(localized: "\(String(format: "%.1f", $0)) / day") } ?? "—"
		let isOnPace: Bool = {
			guard let pace = projection.matchesPerDay, let req = projection.requiredPacePerDay else { return false }
			return pace >= req
		}()
		
		return LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
			metricTile(icon: "chart.line.uptrend.xyaxis", title: "Avg XP / Match", value: avgXPText)
			metricTile(icon: "figure.run", title: "Your Pace", value: paceText)
			metricTile(icon: "flag.checkered", title: "Matches Left", value: leftText)
			metricTile(icon: "clock", title: "Required Pace", value: reqText, trailingCheckmark: isOnPace)
		}
	}
	
	private func metricTile(icon: String, title: LocalizedStringKey, value: String, trailingCheckmark: Bool = false) -> some View {
		VStack(alignment: .leading, spacing: 4) {
			HStack(spacing: 4) {
				Image(systemName: icon)
					.font(.caption2)
					.foregroundStyle(.secondary)
				Text(title)
					.font(.caption2)
					.foregroundStyle(.secondary)
					.lineLimit(1)
			}
			HStack {
				Text(value)
					.font(.subheadline.bold().monospacedDigit())
					.lineLimit(1)
					.minimumScaleFactor(0.8)
				Spacer()
				if trailingCheckmark {
					Image(systemName: "checkmark")
						.font(.caption2.weight(.bold))
						.foregroundStyle(Color.valorantPositive)
				}
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(10)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 10))
	}
	
	private func verdictCard(_ projection: PassPlanner.PaceProjection) -> some View {
		let info: (icon: String, color: Color, title: String, subtitle: String) = {
			switch projection.verdict {
			case .completed:
				return (
					"checkmark.seal.fill",
					.valorantPositive,
					String(localized: "Completed"),
					String(localized: "You've already finished this pass!")
				)
			case .coveredByMissions:
				return (
					"checkmark.seal.fill",
					.valorantPositive,
					String(localized: "Covered by Missions"),
					String(localized: "Your banked mission XP is enough to finish the pass.")
				)
			case .onTrack(let date):
				let d = date.formatted(.dateTime.day().month(.abbreviated))
				return (
					"calendar.badge.checkmark",
					.accentColor,
					String(localized: "On Track"),
					String(localized: "At this pace you'd finish around \(d) — before the pass ends.")
				)
			case .behindPace(let date):
				let sub = date.map {
					String(localized: "At this pace you'd finish around \($0.formatted(.dateTime.day().month(.abbreviated))) — after the pass ends.")
				} ?? String(localized: "Pick up your pace slightly to finish before the pass ends.")
				return ("exclamationmark.triangle.fill", .orange, String(localized: "Behind Pace"), sub)
			case .needsMoreData:
				return (
					"chart.line.uptrend.xyaxis",
					.secondary,
					String(localized: "Needs More Matches"),
					String(localized: "Play a couple more matches to project your finish date.")
				)
			}
		}()
		
		return HStack(alignment: .top, spacing: 10) {
			Image(systemName: info.icon)
				.font(.body.weight(.semibold))
				.foregroundStyle(info.color)
				.padding(.top, 1)
			
			VStack(alignment: .leading, spacing: 2) {
				Text(info.title)
					.font(.subheadline.weight(.bold))
					.foregroundStyle(info.color)
				Text(info.subtitle)
					.font(.caption)
					.foregroundStyle(.secondary)
			}
			Spacer()
		}
		.padding(10)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 10))
	}
}
