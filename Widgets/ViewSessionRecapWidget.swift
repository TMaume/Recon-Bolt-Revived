import SwiftUI
import WidgetKit
import Intents
import ValorantAPI
import ReconBoltWidgetCore

struct ViewSessionRecapWidget: Widget {
	var body: some WidgetConfiguration {
		IntentConfiguration(
			kind: WidgetKind.viewSessionRecap.rawValue,
			intent: ViewSessionRecapIntent.self,
			provider: SessionRecapEntryProvider()
		) { entry in
			SessionRecapEntryView(entry: entry)
				.reloadingOnTap(.viewSessionRecap)
		}
		.reconWidgetConfiguration()
		.supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
		.configurationDisplayName(Text("Session Recap", comment: "Session Recap Widget: title"))
		.description(Text("Track your current play session record, net RR, K/D, and top agent.", comment: "Session Recap Widget: description"))
	}
}

struct SessionRecapEntryView: TimelineEntryView {
	var entry: SessionRecapEntryProvider.Entry
	
	@Environment(\.widgetFamily) private var widgetFamily
	@Environment(\.widgetRenderingMode) private var renderingMode
	
	private var isSmall: Bool { widgetFamily == .systemSmall }
	private var isAccessory: Bool { widgetFamily == .accessoryRectangular }
	private var showHighlights: Bool { configuration.showHighlights != 0 }
	
	@ViewBuilder
	func contents(for info: SessionRecapWidgetInfo) -> some View {
		if widgetFamily == .accessoryInline {
			accessoryInlineContent(info: info)
		} else if isAccessory {
			accessoryContent(info: info)
		} else if let snapshot = info.snapshot {
			let tint = sessionTint(for: snapshot)
			VStack(spacing: isSmall ? 6 : 8) {
				WidgetHeaderBar(
					icon: "clock.badge.checkmark",
					title: isSmall ? "Session" : "Session Recap",
					iconColor: tint
				) {
					HStack(spacing: 4) {
						if !isSmall {
							WidgetBadgePill(text: "\(snapshot.matchCount)G", color: .secondary)
						}
						if snapshot.hasRankedMatches {
							WidgetBadgePill(
								text: rrText(snapshot.netRRDelta),
								color: snapshot.netRRDelta >= 0 ? .valorantPositive : .valorantRed
							)
						}
					}
				}
				
				if isSmall {
					smallContent(snapshot: snapshot, info: info, tint: tint)
				} else {
					mediumContent(snapshot: snapshot, info: info, tint: tint)
				}
			}
			.padding(isSmall ? WidgetLayout.outerPaddingSmall : WidgetLayout.outerPadding)
		} else {
			WidgetEmptyStateView(
				icon: "clock.badge.checkmark",
				headerTitle: "Session Recap",
				title: "No Active Session",
				subtitle: "Play matches to view your session record and RR."
			)
		}
	}
	
	private func smallContent(
		snapshot: WidgetSnapshotStore.SessionRecapSnapshot,
		info: SessionRecapWidgetInfo,
		tint: Color
	) -> some View {
		WidgetInnerCard(radius: WidgetLayout.cardRadius, ambientTint: tint) {
			VStack(alignment: .leading, spacing: 6) {
				HStack(alignment: .firstTextBaseline, spacing: 4) {
					Text(recordString(snapshot))
						.font(.system(size: 19, weight: .heavy, design: .rounded))
						.monospacedDigit()
						.foregroundStyle(.primary)
						.lineLimit(1)
						.minimumScaleFactor(0.75)
					
					Spacer(minLength: 2)
					
					if let icon = info.topAgentIcon {
						icon
							.resizable()
							.widgetFullColorInAccented()
							.aspectRatio(contentMode: .fill)
							.frame(width: 24, height: 24)
							.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
					}
				}
				
				outcomeStrip(snapshot.outcomes)
				
				Spacer(minLength: 0)
				
				HStack(spacing: 6) {
					VStack(alignment: .leading, spacing: 1) {
						Text("K/D")
							.font(.system(size: 8.5, weight: .semibold))
							.foregroundStyle(.secondary)
						Text(String(format: "%.2f", snapshot.kdRatio))
							.font(.system(size: 11.5, weight: .heavy, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(.primary)
					}
					
					Spacer(minLength: 4)
					
					VStack(alignment: .trailing, spacing: 1) {
						Text("ACS")
							.font(.system(size: 8.5, weight: .semibold))
							.foregroundStyle(.secondary)
						Text("\(snapshot.averageACS)")
							.font(.system(size: 11.5, weight: .heavy, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(widgetAccent)
					}
				}
			}
			.padding(9)
			.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
		}
	}
	
	private func mediumContent(
		snapshot: WidgetSnapshotStore.SessionRecapSnapshot,
		info: SessionRecapWidgetInfo,
		tint: Color
	) -> some View {
		let isAccented = renderingMode == .accented
		return VStack(spacing: 6) {
			WidgetInnerCard(radius: WidgetLayout.compactRadius, ambientTint: tint) {
				HStack(spacing: 10) {
					ZStack {
						RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
							.fill(isAccented ? Color.white.opacity(Double(0.12)) : tint.opacity(Double(0.16)))
						if let icon = info.topAgentIcon {
							icon
								.resizable()
								.widgetFullColorInAccented()
								.aspectRatio(contentMode: .fill)
						} else {
							Image(systemName: "flame.fill")
								.font(.system(size: 18, weight: .bold))
								.foregroundStyle(tint)
						}
					}
					.frame(width: 42, height: 42)
					.clipShape(RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
					
					VStack(alignment: .leading, spacing: 4) {
						HStack(spacing: 6) {
							Text(recordString(snapshot))
								.font(.system(size: 17, weight: .heavy, design: .rounded))
								.monospacedDigit()
								.foregroundStyle(.primary)
								.lineLimit(1)
							
							if let topAgent = snapshot.topAgentName {
								Text("· \(topAgent)")
									.font(.caption.weight(.semibold))
									.foregroundStyle(.secondary)
									.lineLimit(1)
							}
						}
						
						HStack(spacing: 6) {
							outcomeStrip(snapshot.outcomes)
							
							if showHighlights, let firstHighlight = snapshot.highlights.first {
								WidgetBadgePill(text: firstHighlight, color: .valorantGold)
							}
						}
					}
					
					Spacer(minLength: 2)
					
					VStack(alignment: .trailing, spacing: 2) {
						if let topMap = snapshot.topMapName {
							Text(topMap)
								.font(.system(size: 10, weight: .bold))
								.foregroundStyle(.primary)
								.lineLimit(1)
						}
						Text(snapshot.startTime, format: .dateTime.hour().minute())
							.font(.system(size: 9.5, weight: .medium).monospacedDigit())
							.foregroundStyle(.secondary)
					}
				}
				.padding(.horizontal, 10)
				.padding(.vertical, 8)
				.frame(maxWidth: .infinity, maxHeight: .infinity)
			}
			
			HStack(spacing: 6) {
				WidgetKPIBox(
					label: "K/D Ratio",
					value: String(format: "%.2f", snapshot.kdRatio),
					color: snapshot.kdRatio >= 1.0 ? .valorantPositive : .primary
				)
				WidgetKPIBox(
					label: "Avg ACS",
					value: "\(snapshot.averageACS)",
					color: widgetAccent
				)
				WidgetKPIBox(
					label: "HS%",
					value: "\(snapshot.hsPercent)%",
					color: .secondary
				)
			}
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}
	
	private func outcomeStrip(_ outcomes: [Int]) -> some View {
		let isAccented = renderingMode == .accented
		return HStack(spacing: 3.5) {
			ForEach(Array(outcomes.enumerated()), id: \.offset) { _, outcome in
				if isAccented {
					if outcome > 0 {
						Circle()
							.fill(Color.primary)
							.reconAccentable()
							.frame(width: 7, height: 7)
					} else if outcome < 0 {
						Circle()
							.strokeBorder(Color.primary.opacity(Double(0.65)), lineWidth: 1.3)
							.frame(width: 7, height: 7)
					} else {
						Circle()
							.fill(Color.primary.opacity(Double(0.45)))
							.frame(width: 7, height: 7)
					}
				} else {
					let color: Color = outcome > 0 ? .valorantPositive : (outcome < 0 ? .valorantRed : .valorantGold)
					Circle()
						.fill(color)
						.frame(width: 7, height: 7)
				}
			}
		}
	}
	
	@ViewBuilder
	private func accessoryInlineContent(info: SessionRecapWidgetInfo) -> some View {
		if let snapshot = info.snapshot {
			let kd = String(format: "%.2f", snapshot.kdRatio)
			let suffix = snapshot.hasRankedMatches ? " · \(rrText(snapshot.netRRDelta))" : ""
			Label("\(recordString(snapshot)) · \(kd) K/D\(suffix)", systemImage: "clock.badge.checkmark")
		} else {
			Label("No active session", systemImage: "clock.badge.checkmark")
		}
	}
	
	@ViewBuilder
	private func accessoryContent(info: SessionRecapWidgetInfo) -> some View {
		if let snapshot = info.snapshot {
			VStack(alignment: .leading, spacing: 2) {
				HStack(spacing: 4) {
					Text("SESSION \(recordString(snapshot))")
						.font(.caption2.weight(.heavy).monospacedDigit())
						.lineLimit(1)
						.minimumScaleFactor(0.8)
					Spacer(minLength: 2)
					if snapshot.hasRankedMatches {
						Text(rrText(snapshot.netRRDelta))
							.font(.caption2.weight(.heavy).monospacedDigit())
							.lineLimit(1)
							.minimumScaleFactor(0.85)
							.fixedSize(horizontal: true, vertical: false)
					}
				}
				Text("\(String(format: "%.2f", snapshot.kdRatio)) K/D · \(snapshot.averageACS) ACS · \(snapshot.hsPercent)% HS")
					.font(.caption2.monospacedDigit())
					.lineLimit(1)
					.minimumScaleFactor(0.7)
					.allowsTightening(true)
				if let agent = snapshot.topAgentName {
					Text("Top: \(agent)")
						.font(.caption2)
						.foregroundStyle(.secondary)
						.lineLimit(1)
						.minimumScaleFactor(0.85)
				} else {
					Text("\(snapshot.matchCount) matches")
						.font(.caption2)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
			}
			.frame(maxWidth: .infinity, alignment: .leading)
		} else {
			Text("No active session")
				.font(.caption2)
				.foregroundStyle(.secondary)
		}
	}
	
	private func recordString(_ snapshot: WidgetSnapshotStore.SessionRecapSnapshot) -> String {
		snapshot.draws > 0
			? "\(snapshot.wins)W–\(snapshot.losses)L–\(snapshot.draws)D"
			: "\(snapshot.wins)W–\(snapshot.losses)L"
	}
	
	private func sessionTint(for snapshot: WidgetSnapshotStore.SessionRecapSnapshot) -> Color {
		if snapshot.hasRankedMatches {
			return snapshot.netRRDelta >= 0 ? .valorantPositive : .valorantRed
		}
		return snapshot.wins >= snapshot.losses ? .valorantPositive : .valorantRed
	}
	
	private func rrText(_ delta: Int) -> String {
		delta > 0 ? "+\(delta) RR" : "\(delta) RR"
	}
}
