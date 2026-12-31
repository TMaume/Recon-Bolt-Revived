import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

enum RoundOutcomeStyle {
	static func iconName(for outcome: RoundResult.Outcome) -> String {
		switch outcome {
		case .bombDetonated: return "flame.fill"
		case .bombDefused: return "wrench.and.screwdriver.fill"
		case .timerExpired: return "clock.fill"
		case .surrendered: return "flag.fill"
		default: return "scope"
		}
	}
	
	static func label(for outcome: RoundResult.Outcome, plantSite: String? = nil) -> String {
		switch outcome {
		case .bombDetonated:
			if let site = plantSite, !site.isEmpty {
				return String(localized: "Spike Detonated · \(site)")
			}
			return String(localized: "Spike Detonated")
		case .bombDefused:
			if let site = plantSite, !site.isEmpty {
				return String(localized: "Spike Defused · \(site)")
			}
			return String(localized: "Spike Defused")
		case .timerExpired:
			return String(localized: "Time Expired")
		case .surrendered:
			return String(localized: "Surrendered")
		case .eliminated:
			return String(localized: "Eliminated")
		default:
			return outcome.rawValue.isEmpty ? String(localized: "Eliminated") : outcome.rawValue
		}
	}
	
	static func shortLabel(for outcome: RoundResult.Outcome) -> String {
		switch outcome {
		case .bombDetonated: return String(localized: "Detonated")
		case .bombDefused: return String(localized: "Defused")
		case .timerExpired: return String(localized: "Time")
		case .surrendered: return String(localized: "Surrender")
		default: return String(localized: "Elim")
		}
	}
}

struct RoundTimelineItem: Identifiable, Equatable {
	var id: Int { roundIndex }
	let roundIndex: Int
	let allyScore: Int
	let enemyScore: Int
	let allyWon: Bool
	let isSurrendered: Bool
	let isAttacking: Bool
	let outcome: RoundResult.Outcome
	let plantSite: String?
	let allyKillerAgents: [Agent.ID]
	let enemyKillerAgents: [Agent.ID]
	let focusedPlayerKills: Int
	let isMultiKill: Bool
	let isFirstBlood: Bool
	let isClutch: Bool
	let badgeText: String?
	
	var isKeyRound: Bool {
		isMultiKill || isFirstBlood || isClutch
	}
}

struct RoundTimelinePhase: Identifiable, Equatable {
	let id: String
	let title: String
	let sideLabel: String?
	let allyWins: Int
	let enemyWins: Int
	let rounds: [RoundTimelineItem]
}

struct RoundTimelineRowView: View, Equatable {
	let item: RoundTimelineItem
	let position: ReconGroupedRowPosition
	let colorScheme: ColorScheme
	
	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.item == rhs.item
			&& lhs.position == rhs.position
			&& lhs.colorScheme == rhs.colorScheme
	}
	
	private var outcomeColor: Color {
		if item.isSurrendered { return .secondary }
		return item.allyWon ? .valorantBlue : .valorantRed
	}
	
	var body: some View {
		HStack(spacing: 10) {
			Capsule()
				.fill(outcomeColor)
				.frame(width: 3, height: 34)
			
			VStack(alignment: .leading, spacing: 2) {
				HStack(spacing: 6) {
					Text("R\(item.roundIndex + 1)")
						.font(.subheadline.weight(.heavy).monospacedDigit())
						.foregroundStyle(outcomeColor)
					
					Text("\(item.allyScore)–\(item.enemyScore)")
						.font(.caption.weight(.bold).monospacedDigit())
						.foregroundStyle(.primary)
						.padding(.horizontal, 6)
						.padding(.vertical, 2)
						.background(Color.tertiaryGroupedBackground, in: Capsule())
					
					Text(item.isAttacking ? LocalizedStringKey("ATK") : LocalizedStringKey("DEF"))
						.scaledFont(size: 9.5, weight: .bold, relativeTo: .caption2, maxSize: 12)
						.tracking(0.5)
						.foregroundStyle(.secondary)
						.padding(.horizontal, 5)
						.padding(.vertical, 2)
						.background(Color.primary.opacity(Double(0.06)), in: Capsule())
				}
				
				HStack(spacing: 4) {
					Image(systemName: RoundOutcomeStyle.iconName(for: item.outcome))
						.font(.system(size: 10, weight: .semibold))
						.foregroundStyle(outcomeColor)
					
					Text(RoundOutcomeStyle.label(for: item.outcome, plantSite: item.plantSite))
						.font(.caption)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
			}
			
			Spacer(minLength: 4)
			
			trailingKillSummary
			
			Image(systemName: "chevron.right")
				.font(.caption2.weight(.semibold))
				.foregroundStyle(.tertiary)
		}
		.padding(.horizontal, 12)
		.padding(.vertical, 10)
		.contentShape(Rectangle())
		.opacity(item.isSurrendered ? Double(0.6) : 1)
		.reconGroupedRow(
			position: position,
			radius: AppRadius.largeCard,
			colorScheme: colorScheme,
			dividerLeadingInset: 26
		)
	}
	
	private var trailingKillSummary: some View {
		VStack(alignment: .trailing, spacing: 4) {
			if let badge = item.badgeText {
				Text(badge)
					.scaledFont(size: 9.5, weight: .heavy, relativeTo: .caption2, maxSize: 12)
					.foregroundStyle(Color.valorantGold)
					.padding(.horizontal, 6)
					.padding(.vertical, 2)
					.background(Color.valorantGold.opacity(Double(0.16)), in: Capsule())
			}
			
			HStack(spacing: -5) {
				agentBadgeCluster(item.allyKillerAgents, maxBeforeOverflow: 4, tint: .valorantBlue)
				if !item.allyKillerAgents.isEmpty && !item.enemyKillerAgents.isEmpty {
					Color.clear.frame(width: 10, height: 1)
				}
				agentBadgeCluster(item.enemyKillerAgents, maxBeforeOverflow: 3, tint: .valorantRed)
			}
		}
	}
	
	@ViewBuilder
	private func agentBadgeCluster(_ agents: [Agent.ID], maxBeforeOverflow: Int, tint: Color) -> some View {
		let showsOverflow = agents.count > maxBeforeOverflow + 1
		let visibleCount = showsOverflow ? maxBeforeOverflow : agents.count
		ForEach(Array(agents.prefix(visibleCount).enumerated()), id: \.offset) { _, agentID in
			miniAgentBadge(agentID: agentID, tint: tint)
		}
		if showsOverflow {
			overflowCountBadge(agents.count - maxBeforeOverflow)
		}
	}
	
	private func miniAgentBadge(agentID: Agent.ID, tint: Color) -> some View {
		AgentImage.icon(agentID, outlineRadius: 0)
			.frame(width: 19, height: 19)
			.background(tint.opacity(Double(0.28)), in: Circle())
			.clipShape(Circle())
			.overlay(Circle().strokeBorder(tint, lineWidth: 1))
	}
	
	private func overflowCountBadge(_ extra: Int) -> some View {
		Text("+\(extra)")
			.font(.system(size: 8.5, weight: .bold).monospacedDigit())
			.foregroundStyle(.primary)
			.frame(width: 19, height: 19)
			.background(Color.tertiaryGroupedBackground, in: Circle())
			.overlay(Circle().strokeBorder(Color.secondary.opacity(Double(0.35)), lineWidth: 1))
	}
}
