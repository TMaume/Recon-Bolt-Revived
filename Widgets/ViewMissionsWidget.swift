import SwiftUI
import WidgetKit
import Intents
import ValorantAPI
import ReconBoltWidgetCore

struct ViewMissionsWidget: Widget {
	var body: some WidgetConfiguration {
		IntentConfiguration(
			kind: WidgetKind.viewMissions.rawValue,
			intent: ViewMissionsIntent.self,
			provider: ContractsEntryProvider()
		) { entry in
			MissionListView(entry: entry)
				.reloadingOnTap(.viewMissions)
		}
		.reconWidgetConfiguration()
		.supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
		.configurationDisplayName(Text("Missions", comment: "Missions Widget: title"))
		.description(Text("Check your progress on daily & weekly missions.", comment: "Missions Widget: description"))
	}
}

struct MissionListView: TimelineEntryView {
	var entry: ContractsEntryProvider.Entry
	
	@Environment(\.widgetFamily) private var widgetFamily
	
	private var isSmall: Bool { widgetFamily == .systemSmall }
	
	@ViewBuilder
	func contents(for value: ContractDetailsInfo) -> some View {
		let snapshot = value.snapshot
		let dailyCompleted = snapshot.dailyMilestones.count(where: \.isComplete)
		let weeklyCompleted = snapshot.weeklies.count(where: \.isComplete)
		
		switch widgetFamily {
		case .accessoryCircular:
			accessoryCircularContent(snapshot: snapshot, dailyCompleted: dailyCompleted)
		case .accessoryRectangular:
			accessoryRectangularContent(snapshot: snapshot, dailyCompleted: dailyCompleted, weeklyCompleted: weeklyCompleted)
		case .accessoryInline:
			let dailyTotal = snapshot.dailyMilestones.count
			let weeklyPart = snapshot.weeklies.isEmpty ? "Weekly Done" : "Weekly \(weeklyCompleted)/\(snapshot.weeklies.count)"
			Label("Daily \(dailyCompleted)/\(dailyTotal) · \(weeklyPart)", systemImage: "checklist")
		default:
			VStack(spacing: 7) {
				WidgetHeaderBar(icon: "checklist", title: "Missions") {
					HStack(spacing: 4) {
						if let refresh = snapshot.dailyRefresh ?? snapshot.weeklyRefresh {
							HourlyCountdownBadge(target: refresh)
						}
						if !isSmall {
							WidgetRefreshButton(kind: .viewMissions)
						}
					}
				}
				
				if isSmall {
					smallBody(
						snapshot: snapshot,
						dailyCompleted: dailyCompleted,
						weeklyCompleted: weeklyCompleted
					)
				} else {
					mediumBody(
						snapshot: snapshot,
						dailyCompleted: dailyCompleted,
						weeklyCompleted: weeklyCompleted
					)
				}
			}
			.padding(isSmall ? WidgetLayout.outerPaddingSmall : WidgetLayout.outerPadding)
		}
	}
	
	private func smallBody(
		snapshot: WidgetSnapshotStore.MissionsSnapshot,
		dailyCompleted: Int,
		weeklyCompleted: Int
	) -> some View {
		VStack(spacing: 6) {
			WidgetInnerCard(radius: WidgetLayout.compactRadius, ambientTint: widgetAccent) {
				VStack(alignment: .leading, spacing: 5) {
					HStack {
						Text("Daily")
							.font(.system(size: 10.5, weight: .bold))
							.foregroundStyle(.primary)
						Spacer()
						Text("\(dailyCompleted)/\(snapshot.dailyMilestones.count)")
							.font(.system(size: 10.5, weight: .bold, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(dailyCompleted == snapshot.dailyMilestones.count ? Color.valorantPositive : widgetAccent)
					}
					
					HStack(spacing: 5) {
						ForEach(Array(snapshot.dailyMilestones.enumerated()), id: \.offset) { _, milestone in
							let fraction = min(Double(1), max(Double(0), Double(milestone.progress) / Double(4)))
							Capsule()
								.fill(Color.primary.opacity(Double(0.10)))
								.frame(height: 6)
								.overlay(alignment: .leading) {
									if fraction > 0 {
										HorizontalFillCapsuleShape(fraction: fraction, minWidth: 5)
											.fill(milestone.isComplete ? Color.valorantPositive : widgetAccent)
											.reconAccentable()
									}
								}
						}
					}
				}
				.padding(.horizontal, 9)
				.padding(.vertical, 8)
				.frame(maxWidth: .infinity, maxHeight: .infinity)
			}
			
			WidgetInnerCard(radius: WidgetLayout.compactRadius) {
				VStack(alignment: .leading, spacing: 5) {
					HStack {
						Text("Weekly")
							.font(.system(size: 10.5, weight: .bold))
							.foregroundStyle(.primary)
						Spacer()
						if snapshot.weeklies.isEmpty {
							Text("Done")
								.font(.system(size: 10, weight: .bold))
								.foregroundStyle(Color.valorantPositive)
						} else {
							Text("\(weeklyCompleted)/\(snapshot.weeklies.count)")
								.font(.system(size: 10.5, weight: .bold, design: .rounded))
								.monospacedDigit()
								.foregroundStyle(widgetAccent)
						}
					}
					
					if snapshot.weeklies.isEmpty {
						HStack(spacing: 4) {
							Image(systemName: "checkmark.circle.fill")
								.font(.system(size: 10, weight: .bold))
								.foregroundStyle(Color.valorantPositive)
							Text(snapshot.queuedWeeklyCount > 0 ? "+\(snapshot.queuedWeeklyCount) queued" : "All completed")
								.font(.system(size: 10, weight: .medium))
								.foregroundStyle(.secondary)
						}
					} else {
						HStack(spacing: 5) {
							ForEach(Array(snapshot.weeklies.prefix(3).enumerated()), id: \.offset) { _, mission in
								let fraction: Double = mission.isComplete
									? Double(1)
									: Double(mission.progress ?? 0) / Double(max(1, mission.toComplete))
								Capsule()
									.fill(Color.primary.opacity(Double(0.10)))
									.frame(height: 6)
									.overlay(alignment: .leading) {
										if fraction > 0 {
											HorizontalFillCapsuleShape(fraction: fraction, minWidth: 5)
												.fill(mission.isComplete ? Color.valorantPositive : widgetAccent)
										}
									}
							}
						}
					}
				}
				.padding(.horizontal, 9)
				.padding(.vertical, 8)
				.frame(maxWidth: .infinity, maxHeight: .infinity)
			}
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}
	
	private func mediumBody(
		snapshot: WidgetSnapshotStore.MissionsSnapshot,
		dailyCompleted: Int,
		weeklyCompleted: Int
	) -> some View {
		HStack(spacing: 7) {
			WidgetInnerCard(radius: WidgetLayout.compactRadius, ambientTint: widgetAccent) {
				VStack(alignment: .leading, spacing: 6) {
					HStack(spacing: 4) {
						Text("Daily")
							.font(.caption.weight(.bold))
							.lineLimit(1)
						Spacer(minLength: 2)
						if let dailyRefresh = snapshot.dailyRefresh {
							HourlyCountdownText(target: dailyRefresh)
								.font(.system(size: 9, weight: .semibold).monospacedDigit())
								.foregroundStyle(.secondary)
								.lineLimit(1)
								.fixedSize(horizontal: true, vertical: false)
						}
					}
					
					Spacer(minLength: 0)
					
					DailyTicketView(milestones: snapshot.dailyMilestones, markerSize: 22)
					
					Spacer(minLength: 0)
					
					Text("\(dailyCompleted)/\(snapshot.dailyMilestones.count) checkpoints")
						.font(.system(size: 9.5, weight: .semibold).monospacedDigit())
						.foregroundStyle(.secondary)
						.lineLimit(1)
						.minimumScaleFactor(0.75)
						.allowsTightening(true)
				}
				.padding(9)
				.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
			}
			.frame(width: 136)
			
			WidgetInnerCard(radius: WidgetLayout.compactRadius) {
				VStack(alignment: .leading, spacing: 5) {
					HStack {
						Text("Weekly")
							.font(.caption.weight(.bold))
							.lineLimit(1)
						Spacer()
						if snapshot.queuedWeeklyCount > 0 {
							WidgetBadgePill(text: "+\(snapshot.queuedWeeklyCount)", color: widgetAccent)
						} else if let weeklyRefresh = snapshot.weeklyRefresh {
							HourlyCountdownText(target: weeklyRefresh)
								.font(.system(size: 9.5, weight: .semibold).monospacedDigit())
								.foregroundStyle(.secondary)
								.lineLimit(1)
								.fixedSize(horizontal: true, vertical: false)
						}
					}
					
					Spacer(minLength: 0)
					
					if snapshot.weeklies.isEmpty {
						HStack(spacing: 8) {
							ForEach(0..<3, id: \.self) { _ in
								MissionProgressRing(isComplete: true, progress: nil)
							}
						}
						.frame(maxWidth: .infinity)
						
						Spacer(minLength: 0)
						
						Text("All weeklies complete")
							.font(.system(size: 10, weight: .semibold))
							.foregroundStyle(Color.valorantPositive)
							.lineLimit(1)
							.minimumScaleFactor(0.75)
					} else {
						VStack(spacing: 5) {
							ForEach(Array(snapshot.weeklies.prefix(3).enumerated()), id: \.offset) { _, mission in
								let fraction: Double = mission.isComplete
									? Double(1)
									: Double(mission.progress ?? 0) / Double(max(1, mission.toComplete))
								VStack(alignment: .leading, spacing: 2.5) {
									HStack(spacing: 4) {
										Text(mission.name)
											.font(.system(size: 9.5, weight: .semibold))
											.foregroundStyle(.primary)
											.lineLimit(1)
											.minimumScaleFactor(0.6)
											.allowsTightening(true)
										Spacer(minLength: 4)
										Text(mission.isComplete ? "Done" : "\(mission.progress ?? 0)/\(mission.toComplete)")
											.font(.system(size: 9, weight: .bold, design: .rounded))
											.monospacedDigit()
											.foregroundStyle(mission.isComplete ? Color.valorantPositive : .secondary)
											.lineLimit(1)
											.fixedSize(horizontal: true, vertical: false)
									}
									Capsule()
										.fill(Color.primary.opacity(Double(0.10)))
										.frame(height: 4.5)
										.overlay(alignment: .leading) {
											if fraction > 0 {
												HorizontalFillCapsuleShape(fraction: fraction, minWidth: 4.5)
													.fill(mission.isComplete ? Color.valorantPositive : widgetAccent)
											}
										}
								}
							}
						}
					}
				}
				.padding(9)
				.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
			}
			.frame(maxWidth: .infinity)
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}
	
	private func accessoryCircularContent(
		snapshot: WidgetSnapshotStore.MissionsSnapshot,
		dailyCompleted: Int
	) -> some View {
		let total = max(1, snapshot.dailyMilestones.count)
		return Gauge(value: Double(dailyCompleted), in: Double(0)...Double(total)) {
			Text("DAILY")
		} currentValueLabel: {
			Text("\(dailyCompleted)/\(snapshot.dailyMilestones.count)")
				.font(.system(size: 12, weight: .bold, design: .rounded))
				.monospacedDigit()
				.minimumScaleFactor(0.75)
		}
		.gaugeStyle(.accessoryCircular)
	}
	
	private func accessoryRectangularContent(
		snapshot: WidgetSnapshotStore.MissionsSnapshot,
		dailyCompleted: Int,
		weeklyCompleted: Int
	) -> some View {
		let dailyTotal = snapshot.dailyMilestones.count
		let weeklyText: String = {
			if snapshot.weeklies.isEmpty {
				return snapshot.queuedWeeklyCount > 0 ? "+\(snapshot.queuedWeeklyCount) queued" : "All completed"
			}
			return "\(weeklyCompleted)/\(snapshot.weeklies.count) done"
		}()
		
		return VStack(alignment: .leading, spacing: 2) {
			HStack(spacing: 4) {
				Image(systemName: "checklist")
					.font(.caption2.weight(.bold))
				Text("MISSIONS")
					.font(.caption2.weight(.heavy))
					.lineLimit(1)
					.fixedSize(horizontal: true, vertical: false)
				Spacer(minLength: 4)
				if let refresh = snapshot.dailyRefresh ?? snapshot.weeklyRefresh {
					Text(compactCountdown(to: refresh))
						.font(.caption2.monospacedDigit())
						.foregroundStyle(.secondary)
						.lineLimit(1)
						.fixedSize(horizontal: true, vertical: false)
				}
			}
			Text("Daily: \(dailyCompleted)/\(dailyTotal) checkpoints")
				.font(.caption2.monospacedDigit())
				.lineLimit(1)
				.minimumScaleFactor(0.8)
			Text("Weekly: \(weeklyText)")
				.font(.caption2.monospacedDigit())
				.foregroundStyle(.secondary)
				.lineLimit(1)
				.minimumScaleFactor(0.8)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
	
	private func compactCountdown(to target: Date) -> String {
		let remaining = max(0, Int(target.timeIntervalSinceNow))
		let days = remaining / 86_400
		let hours = (remaining % 86_400) / 3_600
		let minutes = (remaining % 3_600) / 60
		if days > 0 { return "\(days)d \(hours)h" }
		if hours > 0 { return "\(hours)h \(minutes)m" }
		return "\(max(1, minutes))m"
	}
}

private struct MissionProgressRing: View {
	var isComplete: Bool
	var progress: (Int, Int)?
	
	@Environment(\.widgetAccentColor) private var widgetAccent
	
	var body: some View {
		ZStack {
			if isComplete {
				Circle()
					.fill(Color.valorantPositive)
				Image(systemName: "checkmark")
					.font(.system(size: 11, weight: .bold))
					.foregroundStyle(.white)
			} else if let (progress, toComplete) = progress {
				let fraction = CGFloat(progress) / CGFloat(max(1, toComplete))
				CircularProgressView(lineWidth: 3) {
					CircularProgressLayer(end: fraction, color: widgetAccent)
				} base: {
					Rectangle()
						.foregroundStyle(Color.primary.opacity(Double(0.12)))
				}
			} else {
				Circle()
					.stroke(widgetAccent, lineWidth: 2)
			}
		}
		.frame(width: 26, height: 26)
	}
}

private struct HourlyCountdownBadge: View {
	var target: Date
	
	@Environment(\.widgetRenderingMode) private var renderingMode
	
	var body: some View {
		HStack(spacing: 3) {
			Image(systemName: "clock")
				.font(.system(size: 8.5, weight: .bold))
			HourlyCountdownText(target: target)
				.font(.system(size: 9.5, weight: .bold, design: .rounded))
				.monospacedDigit()
				.lineLimit(1)
		}
		.foregroundStyle(.secondary)
		.padding(.horizontal, 6)
		.padding(.vertical, 2.5)
		.background(renderingMode == .accented ? Color.white.opacity(Double(0.12)) : Color.tertiaryGroupedBackground, in: Capsule())
		.fixedSize(horizontal: true, vertical: false)
	}
}

private struct HourlyCountdownText: View {
	var target: Date
	
	var body: some View {
		let now = Date.now
		if target < now {
			Text("old", comment: "Missions Widget: countdown label when the target is in the past.")
		} else {
			let delta = now.addingTimeInterval(-3599)..<target
			Text(
				"< \(delta, format: .components(style: .condensedAbbreviated, fields: [.day, .hour]))",
				comment: "Missions Widget: countdown label when the target is in the future."
			)
		}
	}
}

#if DEBUG
struct ViewMissionsWidget_Previews: PreviewProvider {
	static var previews: some View {
		let snapshot = WidgetSnapshotStore.MissionsSnapshot(
			accountID: nil,
			fetchedAt: .now,
			dailyMilestones: [
				DailyTicketProgress.Milestone.zero,
				DailyTicketProgress.Milestone.zero,
				DailyTicketProgress.Milestone.zero,
				DailyTicketProgress.Milestone.zero,
			],
			dailyRefresh: .init(timeIntervalSinceNow: 12345),
			weeklyRefresh: .init(timeIntervalSinceNow: 123456),
			weeklies: [
				.init(name: "Deal Damage", progress: 12000, toComplete: 18000, isComplete: false),
				.init(name: "Play Games", progress: 5, toComplete: 10, isComplete: false),
				.init(name: "Get Headshots", progress: 30, toComplete: 30, isComplete: true),
			],
			queuedWeeklyCount: 3
		)
		let view = MissionListView(entry: .mocked(value: .init(snapshot: snapshot)))
		Group {
			view.previewContext(WidgetPreviewContext(family: .systemSmall))
				.previewDisplayName("Small")
			view.previewContext(WidgetPreviewContext(family: .systemMedium))
				.previewDisplayName("Medium")
		}
	}
}
#endif
