import SwiftUI
import WidgetKit
import Intents
import ValorantAPI
import ReconBoltWidgetCore

struct ViewLastMatchWidget: Widget {
	var body: some WidgetConfiguration {
		IntentConfiguration(
			kind: WidgetKind.viewLastMatch.rawValue,
			intent: ViewLastMatchIntent.self,
			provider: LastMatchEntryProvider()
		) { entry in
			LastMatchEntryView(entry: entry)
				.reloadingOnTap(.viewLastMatch)
		}
		.reconWidgetConfiguration()
		.supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
		.configurationDisplayName(Text("Last Match", comment: "Last Match Widget: title"))
		.description(Text("View your latest match score, K/D/A, ACS, and RR gain.", comment: "Last Match Widget: description"))
	}
}

struct LastMatchEntryView: TimelineEntryView {
	var entry: LastMatchEntryProvider.Entry
	
	@Environment(\.widgetFamily) private var widgetFamily
	@Environment(\.widgetRenderingMode) private var renderingMode
	
	private var isSmall: Bool { widgetFamily == .systemSmall }
	private var isAccessory: Bool { widgetFamily == .accessoryRectangular }
	private var showMetrics: Bool { configuration.showMetrics != 0 }
	
	@ViewBuilder
	func contents(for info: LastMatchWidgetInfo) -> some View {
		if widgetFamily == .accessoryInline {
			accessoryInlineContent(info: info)
		} else if isAccessory {
			accessoryContent(info: info)
		} else if let match = info.match {
			VStack(spacing: isSmall ? 6 : 8) {
				headerBar(info: info, match: match)
				if isSmall {
					smallContent(info: info, match: match)
				} else {
					mediumContent(info: info, match: match)
				}
			}
			.padding(isSmall ? WidgetLayout.outerPaddingSmall : WidgetLayout.outerPadding)
		} else {
			WidgetEmptyStateView(
				icon: "flag.checkered",
				headerTitle: "Last Match",
				title: "No Matches Yet",
				subtitle: "Play a match or open Career to load history."
			)
		}
	}
	
	private func headerBar(
		info: LastMatchWidgetInfo,
		match: WidgetSnapshotStore.LastMatchSnapshot.MatchItem
	) -> some View {
		WidgetHeaderBar(
			icon: "flag.checkered",
			title: isSmall ? LocalizedStringKey(match.mapName) : "Last Match",
			iconColor: outcomeColor(for: match)
		) {
			HStack(spacing: 4) {
				if !isSmall {
					WidgetBadgePill(text: match.queueName, color: .secondary)
				}
				if info.totalCount > 1 {
					pagerControls(info: info)
				}
			}
		}
	}
	
	@ViewBuilder
	private func pagerControls(info: LastMatchWidgetInfo) -> some View {
		if #available(iOS 17.0, *) {
			HStack(spacing: 2) {
				Button(intent: StepLastMatchIntent(delta: 1, matchCount: info.totalCount, accountScope: info.accountScope)) {
					Image(systemName: "chevron.left")
						.font(.system(size: 8.5, weight: .bold))
						.frame(width: 16, height: 16)
						.background(Color.primary.opacity(Double(0.08)), in: Circle())
				}
				.buttonStyle(.plain)
				
				if !isSmall {
					Text("\(info.selectedIndex + 1)/\(info.totalCount)")
						.font(.system(size: 9, weight: .bold, design: .rounded))
						.monospacedDigit()
						.foregroundStyle(.secondary)
						.padding(.horizontal, 2)
				}
				
				Button(intent: StepLastMatchIntent(delta: -1, matchCount: info.totalCount, accountScope: info.accountScope)) {
					Image(systemName: "chevron.right")
						.font(.system(size: 8.5, weight: .bold))
						.frame(width: 16, height: 16)
						.background(Color.primary.opacity(Double(0.08)), in: Circle())
				}
				.buttonStyle(.plain)
			}
			.foregroundStyle(.secondary)
		}
	}
	
	private func smallContent(
		info: LastMatchWidgetInfo,
		match: WidgetSnapshotStore.LastMatchSnapshot.MatchItem
	) -> some View {
		let accent = outcomeColor(for: match)
		let isAccented = renderingMode == .accented
		
		return WidgetInnerCard(
			radius: WidgetLayout.cardRadius,
			ambientTint: accent,
			borderTint: accent.opacity(Double(0.35))
		) {
			VStack(alignment: .leading, spacing: 6) {
				HStack(spacing: 7) {
					agentThumbnail(info.agentIcon, accent: accent, size: 34)
					
					VStack(alignment: .leading, spacing: 2) {
						WidgetBadgePill(text: outcomeLabel(for: match), color: accent)
						
						Text("\(match.roundsWon) – \(match.roundsLost)")
							.font(.system(size: 16, weight: .heavy, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(.primary)
							.lineLimit(1)
							.minimumScaleFactor(0.75)
					}
					
					Spacer(minLength: 0)
				}
				
				Spacer(minLength: 0)
				
				HStack(alignment: .bottom, spacing: 4) {
					VStack(alignment: .leading, spacing: 1) {
						Text("\(match.kills)/\(match.deaths)/\(match.assists)")
							.font(.system(size: 12.5, weight: .bold, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(.primary)
							.lineLimit(1)
						Text("\(match.acs) ACS")
							.font(.system(size: 9.5, weight: .semibold, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(.secondary)
							.lineLimit(1)
					}
					
					Spacer(minLength: 2)
					
					if let rr = match.rrDelta {
						WidgetBadgePill(text: rrText(rr), color: rr >= 0 ? .valorantPositive : .valorantRed)
					} else if match.isMatchMVP {
						WidgetBadgePill(text: "MVP", color: .valorantGold)
					} else if match.isTeamMVP {
						WidgetBadgePill(text: "TMVP", color: isAccented ? .primary : .valorantBlue)
					}
				}
			}
			.padding(9)
			.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
		}
	}
	
	private func mediumContent(
		info: LastMatchWidgetInfo,
		match: WidgetSnapshotStore.LastMatchSnapshot.MatchItem
	) -> some View {
		let accent = outcomeColor(for: match)
		let isAccented = renderingMode == .accented
		
		return VStack(spacing: 6) {
			WidgetInnerCard(
				radius: WidgetLayout.compactRadius,
				ambientTint: accent,
				borderTint: accent.opacity(Double(0.32))
			) {
				HStack(spacing: 10) {
					agentThumbnail(info.agentIcon, accent: accent, size: 44)
					
					VStack(alignment: .leading, spacing: 3) {
						HStack(spacing: 5) {
							Text(match.mapName)
								.font(.subheadline.weight(.bold))
								.foregroundStyle(.primary)
								.lineLimit(1)
							
							Text("· \(match.agentName)")
								.font(.caption.weight(.semibold))
								.foregroundStyle(.secondary)
								.lineLimit(1)
						}
						
						HStack(spacing: 5) {
							WidgetBadgePill(text: outcomeLabel(for: match), color: accent)
							
							if let rr = match.rrDelta {
								WidgetBadgePill(text: rrText(rr), color: rr >= 0 ? .valorantPositive : .valorantRed)
							}
							
							if match.isMatchMVP {
								WidgetBadgePill(text: "MATCH MVP", icon: "crown.fill", color: .valorantGold)
							} else if match.isTeamMVP {
								WidgetBadgePill(text: "TEAM MVP", color: isAccented ? .primary : .valorantBlue)
							} else if let highlight = match.topHighlight {
								WidgetBadgePill(text: highlight, color: .valorantGold)
							}
						}
					}
					
					Spacer(minLength: 4)
					
					VStack(alignment: .trailing, spacing: 1) {
						Text("\(match.roundsWon)–\(match.roundsLost)")
							.font(.system(size: 19, weight: .heavy, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(isAccented ? .primary : accent)
							.reconAccentable(isAccented)
							.lineLimit(1)
						
						Text(match.gameStart, style: .relative)
							.font(.system(size: 9, weight: .medium))
							.foregroundStyle(.secondary)
							.lineLimit(1)
					}
				}
				.padding(.horizontal, 10)
				.padding(.vertical, 8)
				.frame(maxWidth: .infinity, maxHeight: .infinity)
			}
			
			if showMetrics {
				HStack(spacing: 6) {
					WidgetKPIBox(
						label: "K / D / A",
						value: "\(match.kills)/\(match.deaths)/\(match.assists)",
						color: .primary
					)
					WidgetKPIBox(
						label: "ACS",
						value: "\(match.acs)",
						color: widgetAccent
					)
					WidgetKPIBox(
						label: match.hsPercent > 0 ? "HS%" : "ADR",
						value: match.hsPercent > 0 ? "\(match.hsPercent)%" : "\(match.adr)",
						color: .secondary
					)
				}
			}
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}
	
	@ViewBuilder
	private func accessoryInlineContent(info: LastMatchWidgetInfo) -> some View {
		if let match = info.match {
			let rrSuffix = match.rrDelta.map { " · \(rrText($0))" } ?? ""
			Label("\(outcomeShort(for: match)) \(match.roundsWon)–\(match.roundsLost) \(match.mapName)\(rrSuffix)", systemImage: "gamecontroller.fill")
		} else {
			Label("No recent matches", systemImage: "gamecontroller.fill")
		}
	}
	
	@ViewBuilder
	private func accessoryContent(info: LastMatchWidgetInfo) -> some View {
		if let match = info.match {
			VStack(alignment: .leading, spacing: 2) {
				HStack(spacing: 4) {
					Text(outcomeShort(for: match))
						.font(.caption2.weight(.heavy))
					Text("\(match.roundsWon)–\(match.roundsLost)")
						.font(.caption.weight(.bold).monospacedDigit())
						.fixedSize(horizontal: true, vertical: false)
					Text("· \(match.mapName)")
						.font(.caption2.weight(.semibold))
						.lineLimit(1)
						.minimumScaleFactor(0.75)
						.allowsTightening(true)
					Spacer(minLength: 2)
					if let rr = match.rrDelta {
						Text(rrText(rr))
							.font(.caption2.weight(.heavy).monospacedDigit())
							.lineLimit(1)
							.fixedSize(horizontal: true, vertical: false)
					}
				}
				Text("\(match.agentName) · \(match.kills)/\(match.deaths)/\(match.assists)")
					.font(.caption2.weight(.medium).monospacedDigit())
					.lineLimit(1)
					.minimumScaleFactor(0.75)
					.allowsTightening(true)
				Text("\(match.acs) ACS · \(match.hsPercent)% HS")
					.font(.caption2.monospacedDigit())
					.foregroundStyle(.secondary)
					.lineLimit(1)
					.minimumScaleFactor(0.8)
			}
			.frame(maxWidth: .infinity, alignment: .leading)
		} else {
			Text("No recent matches")
				.font(.caption2)
				.foregroundStyle(.secondary)
		}
	}
	
	private func agentThumbnail(_ image: Image?, accent: Color, size: CGFloat) -> some View {
		let isAccented = renderingMode == .accented
		return ZStack {
			RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
				.fill(isAccented ? Color.white.opacity(Double(0.12)) : accent.opacity(Double(0.15)))
			if let image {
				image
					.resizable()
					.widgetFullColorInAccented()
					.aspectRatio(contentMode: .fill)
			} else {
				Image(systemName: "person.fill")
					.font(.system(size: size * 0.42, weight: .bold))
					.foregroundStyle(accent)
			}
		}
		.frame(width: size, height: size)
		.clipShape(RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
	}
	
	private func outcomeColor(for match: WidgetSnapshotStore.LastMatchSnapshot.MatchItem) -> Color {
		if match.tied { return .valorantGold }
		return match.won ? .valorantPositive : .valorantRed
	}
	
	private func outcomeLabel(for match: WidgetSnapshotStore.LastMatchSnapshot.MatchItem) -> String {
		if match.tied { return "DRAW" }
		return match.won ? "WIN" : "LOSS"
	}
	
	private func outcomeShort(for match: WidgetSnapshotStore.LastMatchSnapshot.MatchItem) -> String {
		if match.tied { return "D" }
		return match.won ? "W" : "L"
	}
	
	private func rrText(_ delta: Int) -> String {
		delta > 0 ? "+\(delta) RR" : "\(delta) RR"
	}
}
