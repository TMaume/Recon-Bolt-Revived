import SwiftUI
import WidgetKit
import Intents
import ValorantAPI
import ReconBoltWidgetCore

struct ViewSeasonGoalWidget: Widget {
	var body: some WidgetConfiguration {
		IntentConfiguration(
			kind: WidgetKind.viewSeasonGoal.rawValue,
			intent: ViewSeasonGoalIntent.self,
			provider: SeasonGoalEntryProvider()
		) { entry in
			SeasonGoalEntryView(entry: entry)
				.reloadingOnTap(.viewSeasonGoal)
		}
		.reconWidgetConfiguration()
		.supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
		.configurationDisplayName(Text("Season Goal", comment: "Season Goal Widget: title"))
		.description(Text("Track your rank target, RR progress, and act pace.", comment: "Season Goal Widget: description"))
	}
}

struct SeasonGoalEntryView: TimelineEntryView {
	var entry: SeasonGoalEntryProvider.Entry
	
	@Environment(\.widgetFamily) private var widgetFamily
	@Environment(\.widgetRenderingMode) private var renderingMode
	
	private var isSmall: Bool { widgetFamily == .systemSmall }
	private var showPaceDetails: Bool { configuration.showPaceDetails != 0 }
	
	@ViewBuilder
	func contents(for info: SeasonGoalWidgetInfo) -> some View {
		if let trajectory = info.trajectory {
			switch widgetFamily {
			case .accessoryCircular:
				accessoryCircularContent(trajectory: trajectory)
			case .accessoryRectangular:
				accessoryRectangularContent(trajectory: trajectory)
			case .accessoryInline:
				let pct = Int((trajectory.progress * Double(100)).rounded())
				Label("\(trajectory.targetTierName) · \(pct)%", systemImage: "target")
			default:
				let accent = statusColor(for: trajectory.status)
				VStack(spacing: isSmall ? 7 : 8) {
					WidgetHeaderBar(icon: "target", title: isSmall ? "Goal" : "Season Goal") {
						HStack(spacing: 4) {
							if !isSmall && trajectory.daysLeft > 0 {
								WidgetBadgePill(text: "\(trajectory.daysLeft)d", color: .secondary)
							}
							WidgetBadgePill(text: statusLabel(for: trajectory.status), color: accent)
						}
					}
					
					if isSmall {
						smallContent(info: info, trajectory: trajectory, accent: accent)
					} else {
						mediumContent(info: info, trajectory: trajectory, accent: accent)
					}
				}
				.padding(isSmall ? WidgetLayout.outerPaddingSmall : WidgetLayout.outerPadding)
			}
		} else {
			WidgetEmptyStateView(
				icon: "target",
				headerTitle: "Season Goal",
				title: "No Goal Set",
				subtitle: "Tap to pick a target rank in Hub → Season Goals."
			)
		}
	}
	
	private func smallContent(
		info: SeasonGoalWidgetInfo,
		trajectory: SeasonGoalTrajectory,
		accent: Color
	) -> some View {
		let pct = Int((trajectory.progress * Double(100)).rounded())
		return WidgetInnerCard(radius: WidgetLayout.cardRadius, ambientTint: widgetAccent) {
			VStack(alignment: .leading, spacing: 6) {
				HStack(spacing: 7) {
					tierBadge(image: info.targetTierIcon, fallbackTint: info.targetTierColor ?? accent, size: 30)
					
					VStack(alignment: .leading, spacing: 1) {
						Text(trajectory.targetTierName)
							.font(.system(size: 13, weight: .bold))
							.foregroundStyle(.primary)
							.lineLimit(1)
							.minimumScaleFactor(0.6)
							.allowsTightening(true)
						
						Text("From \(trajectory.currentTierName)")
							.font(.system(size: 10, weight: .medium))
							.foregroundStyle(.secondary)
							.lineLimit(1)
							.minimumScaleFactor(0.6)
							.allowsTightening(true)
					}
					
					Spacer(minLength: 0)
				}
				
				Spacer(minLength: 0)
				
				VStack(alignment: .leading, spacing: 4) {
					HStack(alignment: .firstTextBaseline, spacing: 4) {
						Text(trajectory.rrToGo == 0 ? "Reached!" : "\(trajectory.rrToGo) RR to go")
							.font(.system(size: 12, weight: .heavy, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(trajectory.rrToGo == 0 ? Color.valorantPositive : Color.primary)
							.lineLimit(1)
							.minimumScaleFactor(0.75)
						Spacer(minLength: 2)
						Text("\(pct)%")
							.font(.system(size: 10.5, weight: .bold, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(accent)
							.fixedSize(horizontal: true, vertical: false)
					}
					
					Capsule()
						.fill(Color.primary.opacity(Double(0.10)))
						.frame(height: 6)
						.overlay(alignment: .leading) {
							HorizontalFillCapsuleShape(fraction: trajectory.progress, minWidth: 6)
								.fill(trajectory.status == .reached ? Color.valorantPositive : widgetAccent)
								.reconAccentable()
						}
				}
			}
			.padding(9)
			.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
		}
	}
	
	private func mediumContent(
		info: SeasonGoalWidgetInfo,
		trajectory: SeasonGoalTrajectory,
		accent: Color
	) -> some View {
		let pct = Int((trajectory.progress * Double(100)).rounded())
		let avgText = String(format: "%+.1f RR", trajectory.avgRRPerMatch)
		let wrText = "\(Int((trajectory.winRate * Double(100)).rounded()))%"
		
		return VStack(spacing: 6) {
			WidgetInnerCard(radius: WidgetLayout.compactRadius, ambientTint: widgetAccent) {
				HStack(spacing: 10) {
					tierBadge(image: info.currentTierIcon, fallbackTint: info.currentTierColor ?? .secondary, size: 34)
					
					VStack(alignment: .leading, spacing: 5) {
						HStack {
							Text("\(trajectory.currentTierName) → \(trajectory.targetTierName)")
								.font(.caption.weight(.bold))
								.foregroundStyle(.primary)
								.lineLimit(1)
								.minimumScaleFactor(0.65)
								.allowsTightening(true)
							Spacer(minLength: 4)
							Text("\(pct)%")
								.font(.system(size: 11, weight: .heavy, design: .rounded))
								.monospacedDigit()
								.foregroundStyle(accent)
								.fixedSize(horizontal: true, vertical: false)
						}
						
						Capsule()
							.fill(Color.primary.opacity(Double(0.10)))
							.frame(height: 6.5)
							.overlay(alignment: .leading) {
								HorizontalFillCapsuleShape(fraction: trajectory.progress, minWidth: 6.5)
									.fill(trajectory.status == .reached ? Color.valorantPositive : widgetAccent)
							}
						
						HStack(spacing: 6) {
							Text(trajectory.rrToGo == 0 ? "Target reached" : "\(trajectory.rrToGo) RR remaining")
								.font(.system(size: 10, weight: .semibold).monospacedDigit())
								.foregroundStyle(.secondary)
								.lineLimit(1)
								.minimumScaleFactor(0.75)
							Spacer(minLength: 2)
							if let next = trajectory.nextDivision, trajectory.rrToGo > 0 {
								Text("Next: \(next.name) (\(next.rrToGo) RR)")
									.font(.system(size: 9.5, weight: .semibold).monospacedDigit())
									.foregroundStyle(.secondary)
									.lineLimit(1)
									.minimumScaleFactor(0.7)
									.allowsTightening(true)
							}
						}
					}
					
					tierBadge(image: info.targetTierIcon, fallbackTint: info.targetTierColor ?? accent, size: 34)
				}
				.padding(.horizontal, 10)
				.padding(.vertical, 8)
				.frame(maxWidth: .infinity, maxHeight: .infinity)
			}
			
			if showPaceDetails {
				HStack(spacing: 6) {
					WidgetKPIBox(label: "Avg / Match", value: avgText, color: trajectory.avgRRPerMatch >= Double(0) ? .valorantPositive : .valorantRed)
					WidgetKPIBox(label: "Win Rate", value: wrText, color: .primary)
					WidgetKPIBox(label: "Played", value: "\(trajectory.matchesPlayed)", color: .secondary)
				}
			}
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}
	
	private func tierBadge(image: Image?, fallbackTint: Color, size: CGFloat) -> some View {
		ZStack {
			Circle()
				.fill(renderingMode == .accented ? Color.white.opacity(Double(0.12)) : fallbackTint.opacity(Double(0.18)))
			if let image {
				image
					.resizable()
					.widgetFullColorInAccented()
					.aspectRatio(contentMode: .fit)
					.padding(4)
			} else {
				Image(systemName: "shield.fill")
					.font(.system(size: size * 0.42, weight: .bold))
					.foregroundStyle(fallbackTint)
					.reconAccentable()
			}
		}
		.frame(width: size, height: size)
	}
	
	private func kpiPill(label: LocalizedStringKey, value: String, color: Color) -> some View {
		WidgetInnerCard(radius: AppRadius.thumb) {
			HStack(spacing: 4) {
				Text(label)
					.font(.system(size: 9.5, weight: .semibold))
					.foregroundStyle(.secondary)
					.lineLimit(1)
				Spacer(minLength: 2)
				Text(value)
					.font(.system(size: 10.5, weight: .bold, design: .rounded))
					.monospacedDigit()
					.foregroundStyle(color)
					.lineLimit(1)
			}
			.padding(.horizontal, 8)
			.padding(.vertical, 6)
			.frame(maxWidth: .infinity)
		}
	}
	
	private func statusColor(for status: SeasonGoalStatus) -> Color {
		switch status {
		case .reached, .onTrack:
			return .valorantPositive
		case .behindPace, .needsMoreData:
			return .valorantGold
		case .negativePace:
			return .valorantRed
		}
	}
	
	private func statusLabel(for status: SeasonGoalStatus) -> String {
		switch status {
		case .reached: return "Reached"
		case .onTrack: return "On Track"
		case .behindPace: return "Behind"
		case .negativePace: return "Negative"
		case .needsMoreData: return "Calibrating"
		}
	}
	
	private func accessoryCircularContent(trajectory: SeasonGoalTrajectory) -> some View {
		let clamped = min(Double(1), max(Double(0), trajectory.progress))
		let pct = Int((clamped * Double(100)).rounded())
		return Gauge(value: clamped, in: Double(0)...Double(1)) {
			Text("GOAL")
		} currentValueLabel: {
			Text("\(pct)%")
				.font(.system(size: 12, weight: .bold, design: .rounded))
				.monospacedDigit()
				.minimumScaleFactor(0.75)
		}
		.gaugeStyle(.accessoryCircular)
	}
	
	private func accessoryRectangularContent(trajectory: SeasonGoalTrajectory) -> some View {
		let clamped = min(Double(1), max(Double(0), trajectory.progress))
		let pct = Int((clamped * Double(100)).rounded())
		let status = statusLabel(for: trajectory.status)
		let daysSuffix = trajectory.daysLeft > 0 ? " · \(trajectory.daysLeft)d left" : ""
		
		return VStack(alignment: .leading, spacing: 3) {
			HStack(spacing: 4) {
				Image(systemName: "target")
					.font(.caption2.weight(.bold))
				Text(trajectory.targetTierName)
					.font(.caption.weight(.bold))
					.lineLimit(1)
					.minimumScaleFactor(0.75)
				Spacer(minLength: 4)
				Text("\(pct)%")
					.font(.caption2.weight(.heavy).monospacedDigit())
					.fixedSize(horizontal: true, vertical: false)
			}
			
			ProgressView(value: clamped, total: Double(1))
			
			Text("\(status)\(daysSuffix)")
				.font(.caption2)
				.foregroundStyle(.secondary)
				.lineLimit(1)
				.minimumScaleFactor(0.8)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}

#if DEBUG
struct ViewSeasonGoalWidget_Previews: PreviewProvider {
	static var previews: some View {
		let trajectory = SeasonGoalTrajectory(
			currentTier: 18,
			currentRR: 64,
			currentTierName: "Diamond 1",
			targetTier: 21,
			targetTierName: "Ascendant 1",
			gamesNeededForRating: 0,
			currentElo: 1564,
			targetElo: 1800,
			rrToGo: 236,
			rrSinceSet: 142,
			progress: Double(0.62),
			daysLeft: 18,
			actEndDate: .init(timeIntervalSinceNow: 18 * 86400),
			isPreviousAct: false,
			matchesPlayed: 34,
			wins: 20,
			losses: 14,
			winRate: Double(0.588),
			avgRRPerMatch: Double(4.2),
			avgGain: Double(21),
			avgLoss: Double(17),
			netRRThisAct: 142,
			matchesPerDay: Double(2.4),
			matchesLeft: 56,
			requiredMatchesPerDay: Double(3.1),
			requiredWinRate: Double(0.55),
			requiredAvgRRPerMatch: Double(3.8),
			momentumDelta: Double(2.1),
			momentumAvgRR: Double(6.3),
			currentStreak: 3,
			bestWinStreak: 5,
			recentChanges: [21, 18, -15, 24],
			actRankedMatches: [],
			status: .onTrack(projectedDate: .init(timeIntervalSinceNow: 12 * 86400)),
			divisions: [],
			startDivisionTier: 18,
			nextDivision: (19, "Diamond 2", 36)
		)
		let info = SeasonGoalWidgetInfo(
			trajectory: trajectory,
			currentTierIcon: nil,
			targetTierIcon: nil,
			currentTierColor: Color.valorantBlue,
			targetTierColor: Color.valorantPositive
		)
		let view = SeasonGoalEntryView(entry: .mocked(value: info))
		Group {
			view.previewContext(WidgetPreviewContext(family: .systemSmall))
				.previewDisplayName("Small")
			view.previewContext(WidgetPreviewContext(family: .systemMedium))
				.previewDisplayName("Medium")
		}
	}
}
#endif
