import SwiftUI
import WidgetKit
import Intents
import ValorantAPI
import ReconBoltWidgetCore

struct ViewSquadSynergyWidget: Widget {
	var body: some WidgetConfiguration {
		IntentConfiguration(
			kind: WidgetKind.viewSquadSynergy.rawValue,
			intent: ViewSquadSynergyIntent.self,
			provider: SquadSynergyEntryProvider()
		) { entry in
			SquadSynergyEntryView(entry: entry)
				.reloadingOnTap(.viewSquadSynergy)
		}
		.reconWidgetConfiguration()
		.supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
		.configurationDisplayName(Text("Squad Synergy", comment: "Squad Synergy Widget: title"))
		.description(Text("Compare your win rate with your top duo and squad partners.", comment: "Squad Synergy Widget: description"))
	}
}

struct SquadSynergyEntryView: TimelineEntryView {
	var entry: SquadSynergyEntryProvider.Entry
	
	@Environment(\.widgetFamily) private var widgetFamily
	@Environment(\.widgetRenderingMode) private var renderingMode
	
	private var isSmall: Bool { widgetFamily == .systemSmall }
	private var isAccented: Bool { renderingMode == .accented }
	
	@ViewBuilder
	func contents(for info: SquadSynergyWidgetInfo) -> some View {
		if let snapshot = info.snapshot, let top = snapshot.partners.first {
			switch widgetFamily {
			case .accessoryRectangular:
				accessoryRectangularContent(top: top, snapshot: snapshot)
			case .accessoryInline:
				let wrPct = Int((top.winRate * Double(100)).rounded())
				Label("\(top.displayName) · \(wrPct)% WR", systemImage: "person.3.fill")
			default:
				VStack(spacing: isSmall ? 6 : 8) {
					WidgetHeaderBar(icon: "person.3.fill", title: isSmall ? "Squad" : "Squad Synergy") {
						if isSmall {
							WidgetBadgePill(text: deltaText(top.winRateDelta), color: deltaColor(top.winRateDelta))
						} else {
							WidgetBadgePill(text: "\(snapshot.analyzedMatches)G", color: .secondary)
						}
					}
					
					if isSmall {
						smallContent(top: top, snapshot: snapshot)
					} else {
						mediumContent(top: top, snapshot: snapshot)
					}
				}
				.padding(isSmall ? WidgetLayout.outerPaddingSmall : WidgetLayout.outerPadding)
			}
		} else {
			WidgetEmptyStateView(
				icon: "person.3.fill",
				headerTitle: "Squad Synergy",
				title: "No Squad Stats Yet",
				subtitle: "Open Hub → Group Stats to analyze match partners."
			)
		}
	}
	
	private func smallContent(
		top: WidgetSnapshotStore.SquadSynergySnapshot.PartnerItem,
		snapshot: WidgetSnapshotStore.SquadSynergySnapshot
	) -> some View {
		let wrPct = Int((top.winRate * Double(100)).rounded())
		return WidgetInnerCard(radius: WidgetLayout.cardRadius, ambientTint: widgetAccent) {
			VStack(alignment: .leading, spacing: 5) {
				HStack(spacing: 4) {
					Image(systemName: top.isPremade ? "person.2.fill" : "person.fill")
						.font(.system(size: 10, weight: .bold))
						.foregroundStyle(widgetAccent)
					Text(top.displayName)
						.font(.subheadline.weight(.bold))
						.foregroundStyle(.primary)
						.lineLimit(1)
						.minimumScaleFactor(0.75)
				}
				
				Text("\(top.matches) games · \(top.wins)W–\(top.losses)L")
					.font(.system(size: 10, weight: .medium).monospacedDigit())
					.foregroundStyle(.secondary)
					.lineLimit(1)
				
				Spacer(minLength: 0)
				
				HStack(alignment: .firstTextBaseline, spacing: 6) {
					VStack(alignment: .leading, spacing: 1) {
						Text("Win Rate")
							.font(.system(size: 8.5, weight: .semibold))
							.foregroundStyle(.secondary)
						Text("\(wrPct)%")
							.font(.system(size: 18, weight: .heavy, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(isAccented ? Color.primary : (wrPct >= 50 ? Color.valorantPositive : Color.valorantRed))
							.reconAccentable(isAccented)
					}
					
					Spacer(minLength: 2)
					
					VStack(alignment: .trailing, spacing: 1) {
						Text("Your K/D")
							.font(.system(size: 8.5, weight: .semibold))
							.foregroundStyle(.secondary)
						Text(String(format: "%.2f", top.kd))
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
		top: WidgetSnapshotStore.SquadSynergySnapshot.PartnerItem,
		snapshot: WidgetSnapshotStore.SquadSynergySnapshot
	) -> some View {
		let topWR = Int((top.winRate * Double(100)).rounded())
		let runnersUp = Array(snapshot.partners.dropFirst().prefix(3))
		
		return HStack(spacing: 7) {
			WidgetInnerCard(radius: WidgetLayout.compactRadius, ambientTint: widgetAccent) {
				VStack(alignment: .leading, spacing: 5) {
					HStack(spacing: 4) {
						Text(top.displayName)
							.font(.subheadline.weight(.bold))
							.foregroundStyle(.primary)
							.lineLimit(1)
							.minimumScaleFactor(0.7)
						Spacer(minLength: 2)
						WidgetBadgePill(text: deltaText(top.winRateDelta), color: deltaColor(top.winRateDelta))
					}
					
					HStack(alignment: .firstTextBaseline, spacing: 4) {
						Text("\(topWR)% WR")
							.font(.system(size: 18, weight: .heavy, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(isAccented ? Color.primary : (topWR >= 50 ? Color.valorantPositive : Color.valorantRed))
							.reconAccentable(isAccented)
						Spacer(minLength: 2)
						Text("\(top.wins)W–\(top.losses)L")
							.font(.system(size: 10.5, weight: .bold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
					
					Spacer(minLength: 0)
					
					HStack(spacing: 8) {
						VStack(alignment: .leading, spacing: 1) {
							Text("Matches")
								.font(.system(size: 8.5, weight: .semibold))
								.foregroundStyle(.secondary)
							Text("\(top.matches)")
								.font(.system(size: 11, weight: .heavy, design: .rounded))
								.monospacedDigit()
						}
						
						VStack(alignment: .leading, spacing: 1) {
							Text("K/D")
								.font(.system(size: 8.5, weight: .semibold))
								.foregroundStyle(.secondary)
							Text(String(format: "%.2f", top.kd))
								.font(.system(size: 11, weight: .heavy, design: .rounded))
								.monospacedDigit()
						}
						
						if top.netRR != 0 {
							VStack(alignment: .leading, spacing: 1) {
								Text("Net RR")
									.font(.system(size: 8.5, weight: .semibold))
									.foregroundStyle(.secondary)
								Text(top.netRR > 0 ? "+\(top.netRR)" : "\(top.netRR)")
									.font(.system(size: 11, weight: .heavy, design: .rounded))
									.monospacedDigit()
									.foregroundStyle(isAccented ? Color.primary : (top.netRR > 0 ? Color.valorantPositive : Color.valorantRed))
									.reconAccentable(isAccented)
							}
						}
					}
				}
				.padding(9)
				.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
			}
			.frame(maxWidth: .infinity)
			
			WidgetInnerCard(radius: WidgetLayout.compactRadius) {
				VStack(alignment: .leading, spacing: 5) {
					if !runnersUp.isEmpty {
						ForEach(Array(runnersUp.enumerated()), id: \.element.id) { idx, partner in
							let pWR = Int((partner.winRate * Double(100)).rounded())
							HStack(spacing: 5) {
								Text(partner.displayName)
									.font(.system(size: 10.5, weight: .semibold))
									.foregroundStyle(.primary)
									.lineLimit(1)
									.minimumScaleFactor(0.75)
								Spacer(minLength: 2)
								Text("\(pWR)%")
									.font(.system(size: 10.5, weight: .bold, design: .rounded))
									.monospacedDigit()
									.foregroundStyle(isAccented ? Color.primary : (pWR >= 50 ? Color.valorantPositive : Color.valorantRed))
									.reconAccentable(isAccented)
								Text("· \(partner.matches)G")
									.font(.system(size: 9.5, weight: .medium).monospacedDigit())
									.foregroundStyle(.secondary)
							}
							.frame(maxHeight: .infinity)
							if idx < runnersUp.count - 1 {
								Divider()
							}
						}
					} else {
						soloVsGroupSummary(snapshot: snapshot)
					}
				}
				.padding(9)
				.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
			}
			.frame(width: 144)
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}
	
	private func soloVsGroupSummary(snapshot: WidgetSnapshotStore.SquadSynergySnapshot) -> some View {
		let soloWR = Int((snapshot.soloWinRate * Double(100)).rounded())
		let groupWR = Int((snapshot.groupedWinRate * Double(100)).rounded())
		return VStack(alignment: .leading, spacing: 8) {
			VStack(alignment: .leading, spacing: 2) {
				Text("Solo (\(snapshot.soloMatches)G)")
					.font(.system(size: 9.5, weight: .semibold))
					.foregroundStyle(.secondary)
				Text("\(soloWR)% WR")
					.font(.system(size: 13, weight: .heavy, design: .rounded))
					.monospacedDigit()
			}
			Divider()
			VStack(alignment: .leading, spacing: 2) {
				Text("Grouped (\(snapshot.groupedMatches)G)")
					.font(.system(size: 9.5, weight: .semibold))
					.foregroundStyle(.secondary)
				Text("\(groupWR)% WR")
					.font(.system(size: 13, weight: .heavy, design: .rounded))
					.monospacedDigit()
					.foregroundStyle(widgetAccent)
			}
		}
	}
	
	private func deltaText(_ delta: Double) -> String {
		let rounded = Int(delta.rounded())
		return rounded > 0 ? "+\(rounded)%" : "\(rounded)%"
	}
	
	private func deltaColor(_ delta: Double) -> Color {
		let rounded = Int(delta.rounded())
		if rounded > 0 { return .valorantPositive }
		if rounded < 0 { return .valorantRed }
		return .secondary
	}
	
	private func accessoryRectangularContent(
		top: WidgetSnapshotStore.SquadSynergySnapshot.PartnerItem,
		snapshot: WidgetSnapshotStore.SquadSynergySnapshot
	) -> some View {
		let wrPct = Int((top.winRate * Double(100)).rounded())
		return VStack(alignment: .leading, spacing: 2) {
			HStack(spacing: 4) {
				Image(systemName: "person.3.fill")
					.font(.caption2.weight(.bold))
				Text("SQUAD")
					.font(.caption2.weight(.heavy))
				Spacer(minLength: 2)
				Text(deltaText(top.winRateDelta))
					.font(.caption2.weight(.heavy).monospacedDigit())
					.fixedSize(horizontal: true, vertical: false)
			}
			Text(top.displayName)
				.font(.caption.weight(.bold))
				.lineLimit(1)
				.minimumScaleFactor(0.8)
			Text("\(wrPct)% WR · \(top.wins)W–\(top.losses)L · \(snapshot.analyzedMatches)G")
				.font(.caption2.monospacedDigit())
				.foregroundStyle(.secondary)
				.lineLimit(1)
				.minimumScaleFactor(0.75)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}
