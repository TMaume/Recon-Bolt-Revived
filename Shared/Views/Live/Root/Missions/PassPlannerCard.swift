import ReconBoltWidgetCore
import SwiftUI

struct PassPlannerCard: View {
	var planner: PassPlanner
	var precomputedSummary: PassPlanner.Summary? = nil
	var includeEpilogue: Binding<Bool>?
	
	@State private var isExpanded = false
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	private struct VerdictPresentation {
		let icon: String
		let color: Color
		let title: String
		let subtitle: String
	}
	
	var body: some View {
		let summary = precomputedSummary ?? planner.computeSummary()
		let projection = summary.paceProjection
		let verdict = verdictPresentation(for: projection)
		
		VStack(spacing: 0) {
			headerButton(summary: summary, verdict: verdict)
			
			if isExpanded {
				SettingsRowDivider(leadingInset: 14)
				expandedBody(summary: summary, projection: projection, verdict: verdict)
					.padding(14)
			}
		}
		.reconSurface(
			radius: AppRadius.largeCard,
			colorScheme: colorScheme,
			accentTint: verdict.color
		)
	}
	
	private func headerButton(summary: PassPlanner.Summary, verdict: VerdictPresentation) -> some View {
		Button {
			withAnimation(.spring(response: Double(0.28), dampingFraction: Double(0.84))) {
				isExpanded.toggle()
			}
		} label: {
			HStack(spacing: 10) {
				Image(systemName: "calendar.badge.clock")
					.scaledFont(size: 13, weight: .bold, relativeTo: .caption)
					.foregroundStyle(verdict.color)
					.frame(width: 28, height: 28)
					.background(
						verdict.color.opacity(Double(0.14)),
						in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
					)
				
				VStack(alignment: .leading, spacing: 2) {
					Text("Pass Planner")
						.font(.subheadline.weight(.bold))
						.foregroundStyle(.primary)
					Text("\(summary.dailyXPRequired.formatted()) XP/day")
						.font(.caption2.monospacedDigit())
						.foregroundStyle(.secondary)
				}
				
				Spacer(minLength: 6)
				
				HStack(spacing: 4) {
					Image(systemName: verdict.icon)
						.font(.system(size: 9.5, weight: .bold))
					Text(verdict.title)
						.scaledFont(size: 10, weight: .bold, relativeTo: .caption2, maxSize: 12)
						.lineLimit(1)
				}
				.foregroundStyle(verdict.color)
				.padding(.horizontal, 8)
				.padding(.vertical, 4)
				.background(verdict.color.opacity(Double(0.14)), in: Capsule())
				
				Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
					.font(.caption.weight(.bold))
					.foregroundStyle(.secondary)
			}
			.padding(14)
			.contentShape(Rectangle())
		}
		.buttonStyle(.reconCardPress)
	}
	
	private func expandedBody(
		summary: PassPlanner.Summary,
		projection: PassPlanner.PaceProjection,
		verdict: VerdictPresentation
	) -> some View {
		VStack(alignment: .leading, spacing: 14) {
			if let includeEpilogue {
				Toggle("Include Epilogue (Levels 51–55)", isOn: includeEpilogue)
					.font(.subheadline.weight(.medium))
					.tint(appAccent)
			}
			
			progressSection(summary: summary)
			
			verdictCallout(verdict)
			
			paceGrid(projection)
			
			if let missions = summary.missionXPBreakdown {
				missionsSection(missions)
			}
			
			modesSection(summary.breakdowns)
			
			if projection.sampleCount > 0 {
				let sampleLabel = projection.sampleCount == 1
					? String(localized: "Based on your last 1 match + estimated mission XP.")
					: String(localized: "Based on your last \(projection.sampleCount) matches + estimated mission XP.")
				Text(sampleLabel)
					.font(.caption2)
					.foregroundStyle(.secondary)
			}
		}
	}
	
	private func progressSection(summary: PassPlanner.Summary) -> some View {
		let pct = Int((summary.progressFraction * Double(100)).rounded())
		return VStack(alignment: .leading, spacing: 6) {
			HStack {
				Text("\(pct)% complete")
					.font(.caption.weight(.bold).monospacedDigit())
					.foregroundStyle(appAccent)
				Spacer()
				Text("\(summary.remainingXP.formatted()) XP to go")
					.font(.caption.weight(.semibold).monospacedDigit())
					.foregroundStyle(.primary)
			}
			
			Capsule()
				.fill(Color.primary.opacity(Double(0.12)))
				.overlay(alignment: .leading) {
					if summary.progressFraction > Double(0) {
						HorizontalFillCapsuleShape(fraction: summary.progressFraction, minWidth: 6)
							.fill(appAccent)
					}
				}
				.clipShape(Capsule())
				.frame(height: 6)
		}
	}
	
	private func paceGrid(_ projection: PassPlanner.PaceProjection) -> some View {
		let avgXPText = projection.avgXPPerMatch.map { $0.formatted() } ?? "—"
		let paceText = projection.matchesPerDay.map { String(localized: "\(String(format: "%.1f", $0))/day") } ?? "—"
		let leftText = projection.matchesLeft.map { "≈ \($0)" } ?? "—"
		let reqText = projection.requiredPacePerDay.map { String(localized: "\(String(format: "%.1f", $0))/day") } ?? "—"
		let isOnPace: Bool = {
			guard let pace = projection.matchesPerDay, let req = projection.requiredPacePerDay else { return false }
			return pace >= req
		}()
		
		return LazyVGrid(
			columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)],
			spacing: 8
		) {
			ReconMetricTile(
				icon: "chart.line.uptrend.xyaxis",
				title: "Avg XP / Match",
				value: avgXPText,
				iconColor: appAccent
			)
			ReconMetricTile(
				icon: "figure.run",
				title: "Your Pace",
				value: paceText,
				iconColor: isOnPace ? .valorantPositive : .valorantBlue
			)
			ReconMetricTile(
				icon: "flag.checkered",
				title: "Matches Left",
				value: leftText,
				iconColor: .valorantBlue
			)
			ReconMetricTile(
				icon: "clock",
				title: "Required Pace",
				value: reqText,
				iconColor: isOnPace ? .valorantPositive : .orange,
				deltaText: isOnPace ? String(localized: "OK") : nil,
				deltaColor: .valorantPositive
			)
		}
	}
	
	private func missionsSection(_ missions: PassPlanner.MissionXPBreakdown) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("Banked in Missions", systemImage: "checklist", tint: appAccent) {
				Text("\(missions.totalBankedXP.formatted()) XP")
					.font(.caption.weight(.bold).monospacedDigit())
					.foregroundStyle(.primary)
			}
			
			VStack(spacing: 6) {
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
			.padding(12)
			.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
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
	
	private func modesSection(_ breakdowns: [PassPlanner.ModeBreakdown]) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("Estimated Matches Needed", systemImage: "gamecontroller.fill", tint: appAccent)
			
			VStack(spacing: 6) {
				ForEach(breakdowns) { mode in
					HStack {
						Text(mode.name)
							.font(.caption.weight(.medium))
						Spacer()
						Text("\(mode.totalGamesNeeded) total · \(String(format: "%.1f", mode.gamesPerDay))/day")
							.font(.caption.monospacedDigit())
							.foregroundStyle(.secondary)
					}
				}
			}
			.padding(12)
			.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
		}
	}
	
	private func verdictCallout(_ verdict: VerdictPresentation) -> some View {
		HStack(alignment: .top, spacing: 10) {
			Image(systemName: verdict.icon)
				.font(.subheadline.weight(.bold))
				.foregroundStyle(verdict.color)
				.padding(.top, 1)
			
			VStack(alignment: .leading, spacing: 2) {
				Text(verdict.title)
					.font(.subheadline.weight(.bold))
					.foregroundStyle(verdict.color)
				Text(verdict.subtitle)
					.font(.caption)
					.foregroundStyle(.secondary)
			}
			Spacer()
		}
		.padding(12)
		.background(
			verdict.color.opacity(Double(0.10)),
			in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous)
		)
	}
	
	private func verdictPresentation(for projection: PassPlanner.PaceProjection) -> VerdictPresentation {
		switch projection.verdict {
		case .completed:
			return VerdictPresentation(
				icon: "checkmark.seal.fill",
				color: .valorantPositive,
				title: String(localized: "Completed"),
				subtitle: String(localized: "You've already finished this pass!")
			)
		case .coveredByMissions:
			return VerdictPresentation(
				icon: "checkmark.seal.fill",
				color: .valorantPositive,
				title: String(localized: "Covered"),
				subtitle: String(localized: "Your banked mission XP is enough to finish the pass.")
			)
		case .onTrack(let projectedDate):
			let dateText = projectedDate.formatted(.dateTime.day().month(.abbreviated))
			return VerdictPresentation(
				icon: "calendar.badge.checkmark",
				color: appAccent,
				title: String(localized: "On Track"),
				subtitle: String(localized: "At this pace you'd finish around \(dateText) — before the pass ends.")
			)
		case .behindPace(let projectedDate):
			let sub = projectedDate.map {
				String(localized: "At this pace you'd finish around \($0.formatted(.dateTime.day().month(.abbreviated))) — after the pass ends.")
			} ?? String(localized: "Pick up your pace slightly to finish before the pass ends.")
			return VerdictPresentation(
				icon: "exclamationmark.triangle.fill",
				color: .orange,
				title: String(localized: "Behind Pace"),
				subtitle: sub
			)
		case .needsMoreData:
			return VerdictPresentation(
				icon: "chart.line.uptrend.xyaxis",
				color: .secondary,
				title: String(localized: "Needs Data"),
				subtitle: String(localized: "Play a couple more matches to project your finish date.")
			)
		}
	}
}
