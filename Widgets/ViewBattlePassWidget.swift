import SwiftUI
import WidgetKit
import Intents
import ValorantAPI
import ReconBoltWidgetCore

struct ViewBattlePassWidget: Widget {
	var body: some WidgetConfiguration {
		IntentConfiguration(
			kind: WidgetKind.viewBattlePass.rawValue,
			intent: ViewBattlePassIntent.self,
			provider: BattlePassEntryProvider()
		) { entry in
			BattlePassEntryView(entry: entry)
				.reloadingOnTap(.viewBattlePass)
		}
		.reconWidgetConfiguration()
		.supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
		.configurationDisplayName(Text("Battle Pass", comment: "Battle Pass Widget: title"))
		.description(Text("Track your current Battle Pass tier, next reward, and daily XP goal.", comment: "Battle Pass Widget: description"))
	}
}

struct BattlePassEntryView: TimelineEntryView {
	var entry: BattlePassEntryProvider.Entry
	
	@Environment(\.widgetFamily) private var widgetFamily
	@Environment(\.widgetRenderingMode) private var renderingMode
	
	private var isSmall: Bool { widgetFamily == .systemSmall }
	private var showDailyGoal: Bool { configuration.showDailyGoal != 0 }
	
	@ViewBuilder
	func contents(for info: BattlePassWidgetInfo) -> some View {
		if let snapshot = info.snapshot {
			let isComplete = snapshot.currentLevel >= snapshot.totalLevels
			switch widgetFamily {
			case .accessoryCircular:
				accessoryCircularContent(snapshot: snapshot, isComplete: isComplete)
			case .accessoryRectangular:
				accessoryRectangularContent(snapshot: snapshot, isComplete: isComplete)
			case .accessoryInline:
				Label("Pass T\(snapshot.currentLevel)/\(snapshot.totalLevels)", systemImage: "star.circle.fill")
			default:
				VStack(spacing: isSmall ? 7 : 8) {
					WidgetHeaderBar(icon: "star.circle.fill", title: isSmall ? "Pass" : LocalizedStringKey(snapshot.title)) {
						HStack(spacing: 4) {
							if snapshot.daysRemaining > 0 {
								WidgetBadgePill(
									text: isSmall ? "\(snapshot.daysRemaining)d" : "\(snapshot.daysRemaining)d left",
									icon: "clock",
									color: .secondary
								)
							}
							if !isSmall {
								WidgetRefreshButton(kind: .viewBattlePass)
							}
						}
					}
					
					if isSmall {
						smallContent(snapshot: snapshot, isComplete: isComplete)
					} else {
						mediumContent(snapshot: snapshot, icon: info.nextRewardIcon, isComplete: isComplete)
					}
				}
				.padding(isSmall ? WidgetLayout.outerPaddingSmall : WidgetLayout.outerPadding)
			}
		} else {
			WidgetEmptyStateView(
				icon: "star.circle.fill",
				headerTitle: "Battle Pass",
				title: "No Active Pass",
				subtitle: "Open Live → Contracts → Battle Pass to sync."
			)
		}
	}
	
	private func smallContent(
		snapshot: WidgetSnapshotStore.BattlePassSnapshot,
		isComplete: Bool
	) -> some View {
		let levelFraction = Double(snapshot.levelXP) / Double(max(1, snapshot.levelTotalXP))
		let remainingInTier = max(0, snapshot.levelTotalXP - snapshot.levelXP)
		
		return WidgetInnerCard(radius: WidgetLayout.cardRadius, ambientTint: widgetAccent) {
			VStack(alignment: .leading, spacing: 5) {
				HStack(alignment: .firstTextBaseline, spacing: 3) {
					Text("Tier \(snapshot.currentLevel)")
						.font(.system(size: 19, weight: .heavy, design: .rounded))
						.monospacedDigit()
						.foregroundStyle(isComplete ? Color.valorantPositive : Color.primary)
						.lineLimit(1)
						.minimumScaleFactor(0.75)
					Text("/ \(snapshot.totalLevels)")
						.font(.caption.weight(.bold).monospacedDigit())
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
				
				if let reward = snapshot.nextRewardName, !isComplete {
					Text(reward)
						.font(.system(size: 11, weight: .semibold))
						.foregroundStyle(.secondary)
						.lineLimit(2)
						.minimumScaleFactor(0.7)
						.allowsTightening(true)
				} else if isComplete {
					Text("Completed")
						.font(.system(size: 11, weight: .bold))
						.foregroundStyle(Color.valorantPositive)
						.lineLimit(1)
				}
				
				Spacer(minLength: 0)
				
				VStack(alignment: .leading, spacing: 4) {
					HStack {
						Text("\(Int((levelFraction * Double(100)).rounded()))%")
							.font(.system(size: 10.5, weight: .bold, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(isComplete ? Color.valorantPositive : widgetAccent)
							.fixedSize(horizontal: true, vertical: false)
						Spacer(minLength: 4)
						Text(isComplete ? "Maxed" : "\(remainingInTier.formatted()) XP")
							.font(.system(size: 10, weight: .semibold).monospacedDigit())
							.foregroundStyle(.secondary)
							.lineLimit(1)
							.minimumScaleFactor(0.75)
					}
					
					Capsule()
						.fill(Color.primary.opacity(Double(0.10)))
						.frame(height: 6)
						.overlay(alignment: .leading) {
							HorizontalFillCapsuleShape(fraction: levelFraction, minWidth: 6)
								.fill(isComplete ? Color.valorantPositive : widgetAccent)
								.reconAccentable()
						}
				}
			}
			.padding(9)
			.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
		}
	}
	
	private func mediumContent(
		snapshot: WidgetSnapshotStore.BattlePassSnapshot,
		icon: Image?,
		isComplete: Bool
	) -> some View {
		let levelFraction = Double(snapshot.levelXP) / Double(max(1, snapshot.levelTotalXP))
		let pct = Int((levelFraction * Double(100)).rounded())
		let remainingTierXP = max(0, snapshot.levelTotalXP - snapshot.levelXP)
		let totalRemainingXP = max(0, snapshot.totalXP - snapshot.earnedXP)
		
		return VStack(spacing: 6) {
			WidgetInnerCard(radius: WidgetLayout.compactRadius, ambientTint: widgetAccent) {
				HStack(spacing: 10) {
					ZStack {
						RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
							.fill(renderingMode == .accented ? Color.white.opacity(Double(0.12)) : Color.tertiaryGroupedBackground)
						if let icon {
							icon
								.resizable()
								.widgetFullColorInAccented()
								.aspectRatio(contentMode: .fit)
								.padding(4)
						} else {
							Image(systemName: isComplete ? "checkmark.seal.fill" : "gift.fill")
								.font(.system(size: 18, weight: .bold))
								.foregroundStyle(isComplete ? Color.valorantPositive : widgetAccent)
								.reconAccentable()
						}
					}
					.frame(width: 42, height: 42)
					
					VStack(alignment: .leading, spacing: 5) {
						HStack(spacing: 6) {
							Text(isComplete ? "Battle Pass Completed" : (snapshot.nextRewardName ?? "Next Reward"))
								.font(.caption.weight(.bold))
								.foregroundStyle(isComplete ? Color.valorantPositive : Color.primary)
								.lineLimit(1)
								.minimumScaleFactor(0.7)
								.allowsTightening(true)
							
							Spacer(minLength: 2)
							
							Text("Tier \(snapshot.currentLevel)/\(snapshot.totalLevels)")
								.font(.system(size: 11, weight: .heavy, design: .rounded))
								.monospacedDigit()
								.foregroundStyle(widgetAccent)
								.fixedSize(horizontal: true, vertical: false)
						}
						
						Capsule()
							.fill(Color.primary.opacity(Double(0.10)))
							.frame(height: 6)
							.overlay(alignment: .leading) {
								HorizontalFillCapsuleShape(fraction: levelFraction, minWidth: 6)
									.fill(isComplete ? Color.valorantPositive : widgetAccent)
							}
						
						HStack(spacing: 6) {
							Text("\(pct)% — \(snapshot.levelXP.formatted()) / \(snapshot.levelTotalXP.formatted()) XP")
								.font(.system(size: 9.5, weight: .semibold).monospacedDigit())
								.foregroundStyle(.secondary)
								.lineLimit(1)
								.minimumScaleFactor(0.7)
								.allowsTightening(true)
							Spacer(minLength: 2)
							if !isComplete {
								Text("\(remainingTierXP.formatted()) XP left")
									.font(.system(size: 9.5, weight: .semibold).monospacedDigit())
									.foregroundStyle(.secondary)
									.lineLimit(1)
									.fixedSize(horizontal: true, vertical: false)
							}
						}
					}
				}
				.padding(.horizontal, 10)
				.padding(.vertical, 8)
				.frame(maxWidth: .infinity, maxHeight: .infinity)
			}
			
			if showDailyGoal {
				HStack(spacing: 6) {
					WidgetKPIBox(
						label: "Total Remaining",
						value: totalRemainingXP == 0 ? "Done" : "\(totalRemainingXP.formatted()) XP",
						color: totalRemainingXP == 0 ? .valorantPositive : .primary
					)
					WidgetKPIBox(
						label: "Daily Goal",
						value: "\(snapshot.dailyXPRequired.formatted()) XP/d",
						color: widgetAccent
					)
				}
			}
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}
	
	private func accessoryCircularContent(
		snapshot: WidgetSnapshotStore.BattlePassSnapshot,
		isComplete: Bool
	) -> some View {
		let levelFraction = isComplete ? Double(1) : Double(snapshot.levelXP) / Double(max(1, snapshot.levelTotalXP))
		return Gauge(value: levelFraction, in: Double(0)...Double(1)) {
			Text("PASS")
		} currentValueLabel: {
			Text("T\(snapshot.currentLevel)")
				.font(.system(size: 12, weight: .bold, design: .rounded))
				.monospacedDigit()
				.minimumScaleFactor(0.75)
		}
		.gaugeStyle(.accessoryCircular)
	}
	
	private func accessoryRectangularContent(
		snapshot: WidgetSnapshotStore.BattlePassSnapshot,
		isComplete: Bool
	) -> some View {
		let levelFraction = isComplete ? Double(1) : Double(snapshot.levelXP) / Double(max(1, snapshot.levelTotalXP))
		let remainingInTier = max(0, snapshot.levelTotalXP - snapshot.levelXP)
		
		return VStack(alignment: .leading, spacing: 3) {
			HStack(spacing: 4) {
				Image(systemName: "star.circle.fill")
					.font(.caption2.weight(.bold))
				Text("PASS · \(snapshot.currentLevel)/\(snapshot.totalLevels)")
					.font(.caption2.weight(.heavy).monospacedDigit())
					.lineLimit(1)
					.minimumScaleFactor(0.7)
					.layoutPriority(1)
				Spacer(minLength: 4)
				if snapshot.daysRemaining > 0 {
					Text("\(snapshot.daysRemaining)d")
						.font(.caption2.monospacedDigit())
						.foregroundStyle(.secondary)
						.fixedSize(horizontal: true, vertical: false)
				}
			}
			
			ProgressView(value: levelFraction, total: Double(1))
			
			if isComplete {
				Text("Completed")
					.font(.caption2)
					.foregroundStyle(.secondary)
			} else if let reward = snapshot.nextRewardName {
				Text("\(remainingInTier.formatted()) XP · \(reward)")
					.font(.caption2.monospacedDigit())
					.foregroundStyle(.secondary)
					.lineLimit(1)
					.minimumScaleFactor(0.75)
			} else {
				Text("\(remainingInTier.formatted()) XP to next tier")
					.font(.caption2.monospacedDigit())
					.foregroundStyle(.secondary)
					.lineLimit(1)
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}

#if DEBUG
struct ViewBattlePassWidget_Previews: PreviewProvider {
	static var previews: some View {
		let snapshot = WidgetSnapshotStore.BattlePassSnapshot(
			accountID: nil,
			fetchedAt: .now,
			title: "Episode 9 Act 3",
			currentLevel: 34,
			totalLevels: 55,
			levelXP: 14_200,
			levelTotalXP: 24_000,
			earnedXP: 612_000,
			totalXP: 980_000,
			daysRemaining: 19,
			dailyXPRequired: 19_368,
			nextRewardName: "Comet Vandal",
			nextRewardIconURL: nil,
			actEndDate: .init(timeIntervalSinceNow: 19 * 86400),
			includeEpilogue: true
		)
		let view = BattlePassEntryView(entry: .mocked(value: .init(snapshot: snapshot, nextRewardIcon: nil)))
		Group {
			view.previewContext(WidgetPreviewContext(family: .systemSmall))
				.previewDisplayName("Small")
			view.previewContext(WidgetPreviewContext(family: .systemMedium))
				.previewDisplayName("Medium")
		}
	}
}
#endif
