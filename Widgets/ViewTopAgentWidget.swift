import SwiftUI
import WidgetKit
import Intents
import ValorantAPI
import ReconBoltWidgetCore

struct ViewTopAgentWidget: Widget {
	var body: some WidgetConfiguration {
		IntentConfiguration(
			kind: WidgetKind.viewTopAgent.rawValue,
			intent: ViewTopAgentIntent.self,
			provider: TopAgentEntryProvider()
		) { entry in
			TopAgentEntryView(entry: entry)
				.reloadingOnTap(.viewTopAgent)
		}
		.reconWidgetConfiguration()
		.supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
		.configurationDisplayName(Text("Top Agents", comment: "Top Agents Widget: title"))
		.description(Text("View your best agents by mastery level, win rate, K/D, or matches played.", comment: "Top Agents Widget: description"))
	}
}

struct TopAgentEntryView: TimelineEntryView {
	var entry: TopAgentEntryProvider.Entry
	
	@Environment(\.widgetFamily) private var widgetFamily
	@Environment(\.widgetRenderingMode) private var renderingMode
	
	private var isSmall: Bool { widgetFamily == .systemSmall }
	private var isAccessory: Bool { widgetFamily == .accessoryRectangular }
	private var isAccented: Bool { renderingMode == .accented }
	
	@ViewBuilder
	func contents(for info: TopAgentWidgetInfo) -> some View {
		if widgetFamily == .accessoryInline {
			accessoryInlineContent(info: info)
		} else if isAccessory {
			accessoryContent(info: info)
		} else if let primary = info.agents.first {
			VStack(spacing: isSmall ? 6 : 8) {
				WidgetHeaderBar(icon: "person.crop.square.filled.and.at.rectangle", title: isSmall ? "Top Agent" : "Top Agents") {
					sortButton(info: info)
				}
				
				if isSmall {
					smallContent(primary: primary, info: info)
				} else {
					mediumContent(primary: primary, runnersUp: Array(info.agents.dropFirst()), info: info)
				}
			}
			.padding(isSmall ? WidgetLayout.outerPaddingSmall : WidgetLayout.outerPadding)
		} else {
			WidgetEmptyStateView(
				icon: "person.crop.square.filled.and.at.rectangle",
				headerTitle: "Top Agents",
				title: "No Agent Data",
				subtitle: "Play matches to view mastery and agent stats."
			)
		}
	}
	
	@ViewBuilder
	private func sortButton(info: TopAgentWidgetInfo) -> some View {
		if #available(iOS 17.0, *) {
			Button(intent: CycleTopAgentSortIntent(accountScope: info.accountScope)) {
				WidgetBadgePill(
					text: isSmall ? info.sort.shortLabel : info.sort.label,
					icon: "arrow.up.arrow.down",
					color: widgetAccent
				)
			}
			.buttonStyle(.plain)
		} else {
			WidgetBadgePill(text: isSmall ? info.sort.shortLabel : info.sort.label, color: .secondary)
		}
	}
	
	private func smallContent(primary: TopAgentWidgetInfo.AgentEntry, info: TopAgentWidgetInfo) -> some View {
		let agent = primary.agent
		let wrPct = Int((agent.winRate * Double(100)).rounded())
		return WidgetInnerCard(radius: WidgetLayout.cardRadius, ambientTint: widgetAccent) {
			VStack(alignment: .leading, spacing: 6) {
				HStack(spacing: 8) {
					agentIconBox(primary.icon, size: 36)
					
					VStack(alignment: .leading, spacing: 1.5) {
						Text(agent.displayName)
							.font(.system(size: 14, weight: .bold))
							.foregroundStyle(.primary)
							.lineLimit(1)
							.minimumScaleFactor(0.7)
						
						Text("Lv \(agent.currentActLevel) · \(agent.matchesPlayed)G")
							.font(.system(size: 10, weight: .semibold).monospacedDigit())
							.foregroundStyle(.secondary)
							.lineLimit(1)
					}
					
					Spacer(minLength: 0)
				}
				
				Capsule()
					.fill(Color.primary.opacity(Double(0.10)))
					.frame(height: 5)
					.overlay(alignment: .leading) {
						HorizontalFillCapsuleShape(fraction: agent.levelProgress, minWidth: 5)
							.fill(widgetAccent)
							.reconAccentable()
					}
				
				Spacer(minLength: 0)
				
				HStack(spacing: 6) {
					VStack(alignment: .leading, spacing: 1) {
						Text("Win Rate")
							.font(.system(size: 8.5, weight: .semibold))
							.foregroundStyle(.secondary)
						Text(agent.matchesPlayed > 0 ? "\(wrPct)%" : "—")
							.font(.system(size: 12, weight: .heavy, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(isAccented ? Color.primary : (wrPct >= 50 ? Color.valorantPositive : .primary))
							.reconAccentable(isAccented && wrPct >= 50)
					}
					
					Spacer(minLength: 4)
					
					VStack(alignment: .trailing, spacing: 1) {
						Text("K/D")
							.font(.system(size: 8.5, weight: .semibold))
							.foregroundStyle(.secondary)
						Text(agent.matchesPlayed > 0 ? String(format: "%.2f", agent.kdRatio) : "—")
							.font(.system(size: 12, weight: .heavy, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(.primary)
					}
				}
			}
			.padding(9)
			.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
		}
	}
	
	private func mediumContent(
		primary: TopAgentWidgetInfo.AgentEntry,
		runnersUp: [TopAgentWidgetInfo.AgentEntry],
		info: TopAgentWidgetInfo
	) -> some View {
		let agent = primary.agent
		let wrPct = Int((agent.winRate * Double(100)).rounded())
		return HStack(spacing: 7) {
			WidgetInnerCard(radius: WidgetLayout.compactRadius, ambientTint: widgetAccent) {
				VStack(alignment: .leading, spacing: 6) {
					HStack(spacing: 8) {
						agentIconBox(primary.icon, size: 38)
						
						VStack(alignment: .leading, spacing: 1.5) {
							Text(agent.displayName)
								.font(.subheadline.weight(.bold))
								.foregroundStyle(.primary)
								.lineLimit(1)
								.minimumScaleFactor(0.7)
							
							HStack(spacing: 4) {
								WidgetBadgePill(text: "Lv \(agent.currentActLevel)", color: widgetAccent)
								if let role = agent.roleName {
									Text(role)
										.font(.system(size: 9.5, weight: .medium))
										.foregroundStyle(.secondary)
										.lineLimit(1)
								}
							}
						}
					}
					
					Capsule()
						.fill(Color.primary.opacity(Double(0.10)))
						.frame(height: 5)
						.overlay(alignment: .leading) {
							HorizontalFillCapsuleShape(fraction: agent.levelProgress, minWidth: 5)
								.fill(widgetAccent)
								.reconAccentable()
						}
					
					Spacer(minLength: 0)
					
					HStack(spacing: 8) {
						statChip(label: "WR", value: agent.matchesPlayed > 0 ? "\(wrPct)%" : "—")
						statChip(label: "K/D", value: agent.matchesPlayed > 0 ? String(format: "%.2f", agent.kdRatio) : "—")
						statChip(label: "ACS", value: agent.averageACS > 0 ? "\(agent.averageACS)" : "—")
					}
				}
				.padding(9)
				.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
			}
			.frame(maxWidth: .infinity)
			
			if !runnersUp.isEmpty {
				WidgetInnerCard(radius: WidgetLayout.compactRadius) {
					VStack(spacing: 6) {
						ForEach(Array(runnersUp.prefix(2).enumerated()), id: \.offset) { idx, item in
							let sub = item.agent
							let subWR = Int((sub.winRate * Double(100)).rounded())
							HStack(spacing: 7) {
								agentIconBox(item.icon, size: 26)
								
								VStack(alignment: .leading, spacing: 1) {
									Text(sub.displayName)
										.font(.system(size: 11, weight: .bold))
										.foregroundStyle(.primary)
										.lineLimit(1)
									Text(sub.matchesPlayed > 0 ? "\(sub.matchesPlayed)G · \(subWR)% WR" : "Mastery Lv \(sub.currentActLevel)")
										.font(.system(size: 9.5, weight: .semibold).monospacedDigit())
										.foregroundStyle(.secondary)
										.lineLimit(1)
								}
								
								Spacer(minLength: 2)
								
								Text(sub.matchesPlayed > 0 ? String(format: "%.2f", sub.kdRatio) : "Lv \(sub.currentActLevel)")
									.font(.system(size: 10.5, weight: .heavy, design: .rounded))
									.monospacedDigit()
									.foregroundStyle(isAccented ? Color.primary : widgetAccent)
									.reconAccentable(isAccented)
							}
							.frame(maxHeight: .infinity)
							
							if idx == 0 && runnersUp.count > 1 {
								Divider()
							}
						}
					}
					.padding(9)
					.frame(maxWidth: .infinity, maxHeight: .infinity)
				}
				.frame(width: 142)
			}
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}
	
	private func statChip(label: String, value: String) -> some View {
		VStack(alignment: .leading, spacing: 1) {
			Text(label)
				.font(.system(size: 8.5, weight: .semibold))
				.foregroundStyle(.secondary)
			Text(value)
				.font(.system(size: 11, weight: .heavy, design: .rounded))
				.monospacedDigit()
				.foregroundStyle(.primary)
				.lineLimit(1)
		}
	}
	
	private func agentIconBox(_ image: Image?, size: CGFloat) -> some View {
		let isAccented = renderingMode == .accented
		return ZStack {
			RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
				.fill(isAccented ? Color.white.opacity(Double(0.12)) : widgetAccent.opacity(Double(0.15)))
			if let image {
				image
					.resizable()
					.widgetFullColorInAccented()
					.aspectRatio(contentMode: .fill)
			} else {
				Image(systemName: "person.fill")
					.font(.system(size: size * 0.44, weight: .bold))
					.foregroundStyle(widgetAccent)
			}
		}
		.frame(width: size, height: size)
		.clipShape(RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
	}
	
	@ViewBuilder
	private func accessoryInlineContent(info: TopAgentWidgetInfo) -> some View {
		if let primary = info.agents.first {
			let a = primary.agent
			let wrPct = Int((a.winRate * Double(100)).rounded())
			if a.matchesPlayed > 0 {
				Label("\(a.displayName) · \(wrPct)% WR · \(String(format: "%.2f", a.kdRatio)) K/D", systemImage: "person.fill")
			} else {
				Label("\(a.displayName) · Lv \(a.currentActLevel)", systemImage: "person.fill")
			}
		} else {
			Label("No agent data", systemImage: "person.fill")
		}
	}
	
	@ViewBuilder
	private func accessoryContent(info: TopAgentWidgetInfo) -> some View {
		if let primary = info.agents.first {
			let a = primary.agent
			let wrPct = Int((a.winRate * Double(100)).rounded())
			VStack(alignment: .leading, spacing: 2) {
				HStack(spacing: 4) {
					Text(a.displayName)
						.font(.caption.weight(.bold))
						.lineLimit(1)
						.minimumScaleFactor(0.8)
					Spacer(minLength: 4)
					Text("Lv \(a.currentActLevel)")
						.font(.caption2.weight(.heavy).monospacedDigit())
						.lineLimit(1)
						.fixedSize(horizontal: true, vertical: false)
				}
				if a.matchesPlayed > 0 {
					Text("\(wrPct)% WR · \(String(format: "%.2f", a.kdRatio)) K/D · \(a.averageACS) ACS")
						.font(.caption2.monospacedDigit())
						.lineLimit(1)
						.minimumScaleFactor(0.7)
						.allowsTightening(true)
				}
				Text("\(a.matchesPlayed) matches played")
					.font(.caption2)
					.foregroundStyle(.secondary)
					.lineLimit(1)
					.minimumScaleFactor(0.85)
			}
			.frame(maxWidth: .infinity, alignment: .leading)
		} else {
			Text("No agent data")
				.font(.caption2)
				.foregroundStyle(.secondary)
		}
	}
}
