#if canImport(ActivityKit)
import ActivityKit
import SwiftUI
import WidgetKit
import ReconBoltWidgetCore

@available(iOS 16.1, *)
struct LiveMatchLiveActivity: Widget {
	var body: some WidgetConfiguration {
		ActivityConfiguration(for: LiveMatchActivityAttributes.self) { context in
			LiveMatchLockScreenBanner(attributes: context.attributes, state: context.state)
				.widgetURL(WidgetLink(destination: .live).makeURL())
				.activityBackgroundTint(Color(red: 0.07, green: 0.09, blue: 0.13))
				.activitySystemActionForegroundColor(.white)
		} dynamicIsland: { context in
			DynamicIsland {
				DynamicIslandExpandedRegion(.leading) {
					LiveActivityExpandedLeading(state: context.state)
				}
				DynamicIslandExpandedRegion(.trailing) {
					LiveActivityExpandedTrailing(state: context.state)
				}
				DynamicIslandExpandedRegion(.bottom) {
					LiveActivityExpandedBottom(state: context.state)
				}
			} compactLeading: {
				LiveActivityCompactLeading(state: context.state)
			} compactTrailing: {
				LiveActivityCompactTrailing(state: context.state)
			} minimal: {
				LiveActivityMinimalView(state: context.state)
			}
			.widgetURL(WidgetLink(destination: .live).makeURL())
			.keylineTint(phaseAccent(for: context.state.phase))
		}
	}
}

@available(iOS 16.1, *)
private func phaseAccent(for phase: LiveMatchActivityAttributes.ContentState.Phase) -> Color {
	switch phase {
	case .queue: return .valorantBlue
	case .agentSelect: return .valorantGold
	case .inGame: return .valorantPositive
	}
}

@available(iOS 16.1, *)
private func phaseIcon(for phase: LiveMatchActivityAttributes.ContentState.Phase) -> String {
	switch phase {
	case .queue: return "magnifyingglass"
	case .agentSelect: return "person.fill.viewfinder"
	case .inGame: return "bolt.fill"
	}
}

@available(iOS 16.1, *)
private func phaseTitle(for phase: LiveMatchActivityAttributes.ContentState.Phase) -> String {
	switch phase {
	case .queue: return "IN QUEUE"
	case .agentSelect: return "AGENT SELECT"
	case .inGame: return "LIVE MATCH"
	}
}

@available(iOS 16.1, *)
private struct LiveMatchLockScreenBanner: View {
	let attributes: LiveMatchActivityAttributes
	let state: LiveMatchActivityAttributes.ContentState
	
	var body: some View {
		let accent = phaseAccent(for: state.phase)
		HStack(spacing: 12) {
			RoundedRectangle(cornerRadius: 2, style: .continuous)
				.fill(accent)
				.frame(width: 4)
				.padding(.vertical, 4)
			
			VStack(alignment: .leading, spacing: 5) {
				HStack(spacing: 6) {
					Image(systemName: phaseIcon(for: state.phase))
						.font(.system(size: 10, weight: .bold))
						.foregroundStyle(accent)
					Text(phaseTitle(for: state.phase))
						.font(.system(size: 10, weight: .heavy))
						.tracking(0.8)
						.foregroundStyle(accent)
					Text("·")
						.foregroundStyle(.white.opacity(Double(0.45)))
					Text(state.queueName)
						.font(.system(size: 11, weight: .semibold))
						.foregroundStyle(.white.opacity(Double(0.75)))
						.lineLimit(1)
					Spacer(minLength: 4)
					if !attributes.accountName.isEmpty, attributes.accountName != "VALORANT" {
						Text(attributes.accountName)
							.font(.system(size: 10, weight: .medium))
							.foregroundStyle(.white.opacity(Double(0.55)))
							.lineLimit(1)
					}
				}
				
				HStack(alignment: .center, spacing: 8) {
					VStack(alignment: .leading, spacing: 2) {
						Text(state.mapName)
							.font(.headline.weight(.bold))
							.foregroundStyle(.white)
							.lineLimit(1)
						
						subtitleRow
					}
					
					Spacer(minLength: 8)
					
					trailingMetric(accent: accent)
				}
			}
		}
		.padding(.horizontal, 14)
		.padding(.vertical, 12)
	}
	
	@ViewBuilder
	private var subtitleRow: some View {
		switch state.phase {
		case .queue:
			if let size = state.partySize, let max = state.maxPartySize {
				Text("Party \(size)/\(max)")
					.font(.caption.weight(.medium))
					.foregroundStyle(.white.opacity(Double(0.75)))
			} else {
				Text("Matchmaking active")
					.font(.caption.weight(.medium))
					.foregroundStyle(.white.opacity(Double(0.75)))
			}
		case .agentSelect:
			HStack(spacing: 6) {
				if let agent = state.agentName {
					Label(agent, systemImage: state.isLockedIn ? "lock.fill" : "lock.open.fill")
						.font(.caption.weight(.semibold))
						.foregroundStyle(state.isLockedIn ? Color.valorantPositive : Color.valorantGold)
				} else {
					Text("Pick your agent")
						.font(.caption.weight(.medium))
						.foregroundStyle(.white.opacity(Double(0.75)))
				}
				if let side = state.teamSide {
					Text("· \(side)")
						.font(.caption2.weight(.semibold))
						.foregroundStyle(.white.opacity(Double(0.6)))
				}
			}
		case .inGame:
			HStack(spacing: 6) {
				if let agent = state.agentName {
					Text(agent)
						.font(.caption.weight(.semibold))
						.foregroundStyle(.white.opacity(Double(0.85)))
				}
				if let side = state.teamSide {
					Text("· \(side)")
						.font(.caption2.weight(.medium))
						.foregroundStyle(.white.opacity(Double(0.6)))
				}
			}
		}
	}
	
	@ViewBuilder
	private func trailingMetric(accent: Color) -> some View {
		switch state.phase {
		case .queue:
			if let start = state.phaseEndDate {
				Text(start, style: .timer)
					.font(.system(size: 20, weight: .heavy, design: .rounded))
					.monospacedDigit()
					.foregroundStyle(accent)
			} else {
				Text("QUEUE")
					.font(.caption.weight(.heavy))
					.foregroundStyle(accent)
			}
		case .agentSelect:
			VStack(alignment: .trailing, spacing: 4) {
				if let endDate = state.phaseEndDate, endDate > Date() {
					Text(timerInterval: Date()...endDate, countsDown: true)
						.font(.system(size: 20, weight: .heavy, design: .rounded))
						.monospacedDigit()
						.foregroundStyle(accent)
				} else {
					Text("LOCK")
						.font(.system(size: 16, weight: .heavy, design: .rounded))
						.foregroundStyle(accent)
				}
				LockDotsRow(locked: state.allyLocks, total: state.allyTotal, color: .valorantBlue)
			}
		case .inGame:
			if let ally = state.allyScore, let enemy = state.enemyScore {
				HStack(spacing: 4) {
					Text("\(ally)")
						.foregroundStyle(Color.valorantBlue)
					Text("–")
						.foregroundStyle(.white.opacity(Double(0.45)))
					Text("\(enemy)")
						.foregroundStyle(Color.valorantRed)
				}
				.font(.system(size: 22, weight: .heavy, design: .rounded))
				.monospacedDigit()
			} else {
				Text("LIVE")
					.font(.caption.weight(.heavy))
					.foregroundStyle(accent)
					.padding(.horizontal, 8)
					.padding(.vertical, 4)
					.background(accent.opacity(Double(0.2)), in: Capsule())
			}
		}
	}
}

@available(iOS 16.1, *)
private struct LockDotsRow: View {
	let locked: Int
	let total: Int
	let color: Color
	
	var body: some View {
		HStack(spacing: 3) {
			ForEach(0..<min(5, max(1, total)), id: \.self) { idx in
				Circle()
					.fill(idx < locked ? color : Color.white.opacity(Double(0.25)))
					.frame(width: 6, height: 6)
			}
		}
	}
}

@available(iOS 16.1, *)
private struct LiveActivityCompactLeading: View {
	let state: LiveMatchActivityAttributes.ContentState
	
	var body: some View {
		if state.phase == .inGame, let ally = state.allyScore, state.enemyScore != nil {
			HStack(spacing: 4) {
				Circle()
					.fill(Color.valorantBlue)
					.frame(width: 5, height: 5)
				Text("\(ally)")
					.font(.system(size: 14, weight: .heavy, design: .rounded))
					.monospacedDigit()
					.foregroundStyle(Color.valorantBlue)
			}
			.padding(.leading, 2)
		} else {
			HStack(spacing: 4) {
				Image(systemName: phaseIcon(for: state.phase))
					.font(.caption2.weight(.bold))
					.foregroundStyle(phaseAccent(for: state.phase))
				if state.detailModeRaw != "compact" {
					Text(state.phase == .queue ? state.queueName : state.mapName)
						.font(.caption2.weight(.bold))
						.lineLimit(1)
				}
			}
		}
	}
}

@available(iOS 16.1, *)
private struct LiveActivityCompactTrailing: View {
	let state: LiveMatchActivityAttributes.ContentState
	
	var body: some View {
		switch state.phase {
		case .queue:
			if let start = state.phaseEndDate {
				Text(start, style: .timer)
					.font(.caption2.weight(.bold).monospacedDigit())
					.foregroundStyle(Color.valorantBlue)
					.frame(maxWidth: 44)
			} else {
				Text("Q")
					.font(.caption2.weight(.bold))
			}
		case .agentSelect:
			if let endDate = state.phaseEndDate, endDate > Date() {
				Text(timerInterval: Date()...endDate, countsDown: true)
					.font(.caption2.weight(.heavy).monospacedDigit())
					.foregroundStyle(Color.valorantGold)
					.frame(maxWidth: 44)
			} else {
				Text("\(state.allyLocks)/\(state.allyTotal)")
					.font(.caption2.weight(.bold).monospacedDigit())
					.foregroundStyle(Color.valorantGold)
			}
		case .inGame:
			if state.allyScore != nil, let enemy = state.enemyScore {
				HStack(spacing: 4) {
					Text("\(enemy)")
						.font(.system(size: 14, weight: .heavy, design: .rounded))
						.monospacedDigit()
						.foregroundStyle(Color.valorantRed)
					Circle()
						.fill(Color.valorantRed)
						.frame(width: 5, height: 5)
				}
				.padding(.trailing, 2)
			} else {
				Text("LIVE")
					.font(.caption2.weight(.heavy))
					.foregroundStyle(Color.valorantPositive)
			}
		}
	}
}

@available(iOS 16.1, *)
private struct LiveActivityMinimalView: View {
	let state: LiveMatchActivityAttributes.ContentState
	
	var body: some View {
		if state.phase == .inGame, let ally = state.allyScore, let enemy = state.enemyScore {
			Text("\(ally)-\(enemy)")
				.font(.system(size: 10, weight: .heavy, design: .rounded))
				.monospacedDigit()
		} else {
			Image(systemName: phaseIcon(for: state.phase))
				.font(.caption2.weight(.bold))
				.foregroundStyle(phaseAccent(for: state.phase))
		}
	}
}

@available(iOS 16.1, *)
private struct LiveActivityExpandedLeading: View {
	let state: LiveMatchActivityAttributes.ContentState
	
	var body: some View {
		VStack(alignment: .leading, spacing: 2) {
			Text(state.mapName)
				.font(.subheadline.weight(.bold))
				.lineLimit(1)
			Text(state.queueName)
				.font(.caption2.weight(.semibold))
				.foregroundStyle(.secondary)
				.lineLimit(1)
		}
	}
}

@available(iOS 16.1, *)
private struct LiveActivityExpandedTrailing: View {
	let state: LiveMatchActivityAttributes.ContentState
	
	var body: some View {
		let accent = phaseAccent(for: state.phase)
		switch state.phase {
		case .queue:
			if let start = state.phaseEndDate {
				Text(start, style: .timer)
					.font(.headline.weight(.heavy).monospacedDigit())
					.foregroundStyle(accent)
			} else {
				Text("QUEUE")
					.font(.caption.weight(.heavy))
					.foregroundStyle(accent)
			}
		case .agentSelect:
			if let endDate = state.phaseEndDate, endDate > Date() {
				Text(timerInterval: Date()...endDate, countsDown: true)
					.font(.headline.weight(.heavy).monospacedDigit())
					.foregroundStyle(accent)
			} else {
				Text("LOCKING")
					.font(.caption.weight(.heavy))
					.foregroundStyle(accent)
			}
		case .inGame:
			if let ally = state.allyScore, let enemy = state.enemyScore {
				HStack(spacing: 3) {
					Text("\(ally)").foregroundStyle(Color.valorantBlue)
					Text("–").foregroundStyle(.secondary)
					Text("\(enemy)").foregroundStyle(Color.valorantRed)
				}
				.font(.headline.weight(.heavy).monospacedDigit())
			} else {
				Text("LIVE")
					.font(.caption.weight(.heavy))
					.foregroundStyle(accent)
			}
		}
	}
}

@available(iOS 16.1, *)
private struct LiveActivityExpandedBottom: View {
	let state: LiveMatchActivityAttributes.ContentState
	
	var body: some View {
		if state.detailModeRaw == "compact" {
			HStack {
				Text(phaseTitle(for: state.phase))
					.font(.caption2.weight(.semibold))
					.foregroundStyle(.secondary)
				Spacer()
				if let agent = state.agentName {
					Text(agent)
						.font(.caption2.weight(.bold))
						.foregroundStyle(.primary)
				}
			}
		} else {
			HStack {
				if let agent = state.agentName {
					Label(
						agent,
						systemImage: state.phase == .agentSelect
							? (state.isLockedIn ? "lock.fill" : "lock.open.fill")
							: "person.fill"
					)
					.font(.caption.weight(.semibold))
					.foregroundStyle(state.isLockedIn ? Color.valorantPositive : Color.valorantGold)
				} else if let size = state.partySize, let max = state.maxPartySize {
					Label("Party \(size)/\(max)", systemImage: "person.2.fill")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.secondary)
				} else {
					Text(phaseTitle(for: state.phase))
						.font(.caption.weight(.semibold))
						.foregroundStyle(.secondary)
				}
				
				Spacer()
				
				if state.phase == .agentSelect {
					Text("Ally \(state.allyLocks)/\(state.allyTotal) · Enemy \(state.enemyLocks)/\(state.enemyTotal)")
						.font(.caption2.weight(.semibold).monospacedDigit())
						.foregroundStyle(.secondary)
				} else if state.detailModeRaw == "scorePriority",
						  state.phase == .inGame,
						  let ally = state.allyScore,
						  let enemy = state.enemyScore {
					Text("Score \(ally)–\(enemy)")
						.font(.caption2.weight(.bold).monospacedDigit())
						.foregroundStyle(.primary)
				} else if let side = state.teamSide {
					Text(side)
						.font(.caption2.weight(.semibold))
						.foregroundStyle(.secondary)
				}
			}
		}
	}
}
#endif
