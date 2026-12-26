import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

enum MasteryTierStyle {
	static func color(for level: Int) -> Color {
		switch level {
		case ..<4:
			return Color(red: Double(0.45), green: Double(0.47), blue: Double(0.50))
		case 4..<7:
			return Color(red: Double(0.16), green: Double(0.62), blue: Double(0.72))
		case 7..<10:
			return Color(red: Double(0.80), green: Double(0.56), blue: Double(0.18))
		default:
			return Color(red: Double(0.64), green: Double(0.28), blue: Double(0.78))
		}
	}
}

struct MasteryCornerRibbonShape: Shape {
	func path(in rect: CGRect) -> Path {
		var path = Path()
		path.move(to: CGPoint(x: rect.width * 0.28, y: 0))
		path.addLine(to: CGPoint(x: rect.maxX, y: 0))
		path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
		path.addLine(to: CGPoint(x: 0, y: rect.maxY))
		path.closeSubpath()
		return path
	}
}

struct MasteryAgentIcon: View {
	let agentID: Agent.ID
	let actLevel: Int
	var size: CGFloat = 48
	var cornerRadius: CGFloat = 8
	
	var body: some View {
		let tierColor = MasteryTierStyle.color(for: actLevel)
		AgentImage.icon(agentID)
			.frame(width: size, height: size)
			.background(Color(red: Double(0.14), green: Double(0.17), blue: Double(0.20)))
			.overlay(alignment: .bottom) {
				if actLevel > 0 {
					Rectangle()
						.fill(tierColor)
						.frame(height: 1.5)
				}
			}
			.overlay(alignment: .bottomTrailing) {
				if actLevel > 0 {
					Text(String(format: "%02d", actLevel))
						.font(.system(size: max(9, size * 0.20), weight: .bold).monospacedDigit())
						.foregroundStyle(.white)
						.padding(.leading, max(6, size * 0.14))
						.padding(.trailing, max(4, size * 0.08))
						.padding(.vertical, 2)
						.background {
							MasteryCornerRibbonShape()
								.fill(tierColor)
						}
				}
			}
			.clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
			.overlay {
				RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
					.stroke(Color.white.opacity(Double(0.10)), lineWidth: 1)
			}
	}
}

struct AgentMasterySectionView: View {
	var summaries: [AgentMasterySummary]
	var actEndDate: Date?
	var isEmbedded: Bool = false
	
	@State private var displayedSummaries: [AgentMasterySummary] = []
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	var body: some View {
		VStack(alignment: .leading, spacing: 12) {
			VStack(alignment: .leading, spacing: 12) {
				HStack {
					ReconSectionHeader("Agent Mastery", systemImage: "person.crop.rectangle.stack", tint: appAccent)
					if let actEndDate, actEndDate > Date() {
						HStack(spacing: 4) {
							CountdownText(target: actEndDate)
							Image(systemName: "clock")
						}
						.font(.caption2.weight(.semibold).monospacedDigit())
						.foregroundStyle(.secondary)
						.padding(.horizontal, 8)
						.padding(.vertical, 3)
						.background(Color.tertiaryGroupedBackground, in: Capsule())
					}
				}
				
				if let top = displayedSummaries.first {
					NavigationLink {
						AgentMasteryDetailView(summary: top, actEndDate: actEndDate)
					} label: {
						AgentMasteryHeroCard(summary: top, isEmbedded: isEmbedded)
					}
					.buttonStyle(.reconCardPress)
				} else {
					Text("Play matches to track your Agent Mastery progress and lifetime laurels.")
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.frame(maxWidth: .infinity, alignment: .leading)
						.padding(16)
						.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				}
				
				let runnerUps = Array(displayedSummaries.dropFirst().prefix(2))
				if !runnerUps.isEmpty {
					VStack(spacing: 0) {
						ForEach(Array(runnerUps.enumerated()), id: \.element.id) { index, summary in
							if index > 0 {
								SettingsRowDivider(leadingInset: 72)
							}
							NavigationLink {
								AgentMasteryDetailView(summary: summary, actEndDate: actEndDate)
							} label: {
								AgentMasteryCompactRow(summary: summary)
									.padding(.horizontal, 14)
									.padding(.vertical, 12)
							}
							.buttonStyle(.reconCardPress)
						}
					}
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				}
			}
			
			if !summaries.isEmpty {
				NavigationLink {
					AgentMasteryListView(summaries: summaries, actEndDate: actEndDate)
				} label: {
					HStack {
						Text("View All Agents")
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(.primary)
						Spacer()
						Image(systemName: "chevron.right")
							.font(.caption.weight(.bold))
							.foregroundStyle(.tertiary)
					}
					.padding(.horizontal, 16)
					.padding(.vertical, 13)
					.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
				}
				.buttonStyle(.reconCardPress)
			}
		}
		.task(id: summaries) {
			let active = summaries.filter(\.hasMasteryActivity)
			displayedSummaries = active.isEmpty ? summaries : active
		}
	}
}

struct AgentMasteryCompactRow: View, Equatable {
	var summary: AgentMasterySummary
	@Environment(\.appAccent) private var appAccent
	
	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.summary == rhs.summary
	}
	
	var body: some View {
		HStack(spacing: 12) {
			MasteryAgentIcon(
				agentID: summary.agentID,
				actLevel: summary.currentActLevel,
				size: 46,
				cornerRadius: AppRadius.thumb
			)
			
			VStack(alignment: .leading, spacing: 5) {
				HStack {
					Text(summary.displayName)
						.font(.subheadline.weight(.bold))
						.foregroundStyle(.primary)
					Spacer()
					if summary.currentActLevel > 0 {
						Text("Act Lv. \(summary.currentActLevel)")
							.font(.caption.weight(.semibold).monospacedDigit())
							.foregroundStyle(.secondary)
					} else if summary.lifetimeLevel > 0 {
						LaurelBadge(level: summary.lifetimeLevel, tint: .secondary, fontSize: 12)
					}
				}
				
				MasterySegmentedBar(
					actLevel: summary.currentActLevel,
					inLevelProgress: summary.levelProgress,
					fillColor: appAccent,
					compact: true
				)
				
				if summary.currentActMP > 0 || summary.currentActLevel > 0 {
					let nextLv = summary.currentActLevel + 1
					Text("\(summary.xpInCurrentLevel.formatted()) / \(summary.nextLevelMPNeeded.formatted()) MP to Lv. \(nextLv)")
						.font(.caption2.monospacedDigit())
						.foregroundStyle(.secondary)
				} else if summary.lastActLevel > 0 {
					Text("Last Act: Act Level \(summary.lastActLevel)")
						.font(.caption2)
						.foregroundStyle(.secondary)
				} else {
					Text("Not played this Act")
						.font(.caption2)
						.foregroundStyle(.secondary)
				}
			}
		}
	}
}

struct AgentMasteryHeroCard: View {
	var summary: AgentMasterySummary
	var showProgressBar: Bool = true
	var isEmbedded: Bool = false
	
	var body: some View {
		let badgeLevel = showProgressBar ? summary.currentActLevel : max(summary.currentActLevel, summary.lastActLevel)
		let tierColor = badgeLevel > 0 ? MasteryTierStyle.color(for: badgeLevel) : Color.white.opacity(Double(0.18))
		
		VStack(alignment: .leading, spacing: 0) {
			Color.clear
				.frame(height: 132)
				.frame(maxWidth: .infinity)
				.background {
					LinearGradient(
						colors: [
							Color(red: Double(0.08), green: Double(0.11), blue: Double(0.15)),
							Color(red: Double(0.13), green: Double(0.19), blue: Double(0.25)),
						],
						startPoint: .topLeading,
						endPoint: .bottomTrailing
					)
				}
				.overlay(alignment: .trailing) {
					AgentImage.fullPortrait(summary.agentID, bucket: .medium)
						.scaledToFill()
						.frame(width: 152, height: 156, alignment: .top)
						.offset(x: 6, y: 8)
				}
				.clipped()
				.overlay(alignment: .leading) {
					VStack(alignment: .leading, spacing: 6) {
						if summary.lifetimeLevel > 0 {
							LaurelBadge(level: summary.lifetimeLevel, tint: .white.opacity(Double(0.92)), fontSize: 13)
						}
						Text(summary.displayName.uppercased())
							.scaledFont(size: 28, weight: .black, relativeTo: .title, maxSize: 34)
							.foregroundStyle(.white)
							.lineLimit(1)
							.minimumScaleFactor(0.7)
						Text("ACT LEVEL \(summary.currentActLevel)")
							.scaledFont(size: 13, weight: .bold, relativeTo: .footnote, maxSize: 17)
							.tracking(0.3)
							.foregroundStyle(.white.opacity(Double(0.92)))
						if !showProgressBar, let role = summary.roleName, !role.isEmpty {
							Text(role)
								.font(.caption)
								.foregroundStyle(.white.opacity(Double(0.7)))
						}
					}
					.padding(14)
				}
				.overlay(alignment: .bottomTrailing) {
					if badgeLevel > 0 {
						Text(String(format: "%02d", badgeLevel))
							.scaledFont(size: 14, weight: .bold, relativeTo: .subheadline, maxSize: 18, monospacedDigit: true)
							.foregroundStyle(.white)
							.padding(.leading, 8)
							.frame(width: 44, height: 24)
							.background {
								MasteryCornerRibbonShape()
									.fill(tierColor)
							}
					}
				}
			
			if showProgressBar || badgeLevel > 0 {
				Rectangle()
					.fill(tierColor)
					.frame(height: 2.5)
			}
			
			if showProgressBar {
				VStack(alignment: .leading, spacing: 10) {
					Group {
						if summary.currentActLevel > 0 || summary.currentActMP > 0 {
							let nextLv = summary.currentActLevel + 1
							Text("\(summary.xpInCurrentLevel.formatted()) / \(summary.nextLevelMPNeeded.formatted()) MP to Act Level \(nextLv)")
						} else if summary.lastActLevel > 0 {
							Text("Last Act: Act Level \(summary.lastActLevel)")
						} else {
							Text("Not played this Act")
						}
					}
					.font(.caption.weight(.medium).monospacedDigit())
					.foregroundStyle(.white.opacity(Double(0.92)))
					
					MasterySegmentedBar(
						actLevel: summary.currentActLevel,
						inLevelProgress: summary.levelProgress,
						fillColor: .white,
						compact: false
					)
				}
				.padding(12)
				.background(Color(red: Double(0.06), green: Double(0.07), blue: Double(0.09)))
			}
		}
		.clipShape(RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
				.stroke(Color.white.opacity(Double(0.14)), lineWidth: 1)
		}
		.environment(\.colorScheme, .dark)
	}
}

struct LaurelBadge: View {
	var level: Int
	var tint: Color = .secondary
	var fontSize: CGFloat = 13
	
	var body: some View {
		HStack(spacing: 3) {
			Image(systemName: "laurel.leading")
			Text("\(level)")
				.fontWeight(.bold)
				.monospacedDigit()
			Image(systemName: "laurel.trailing")
		}
		.font(.system(size: fontSize))
		.foregroundStyle(tint)
	}
}

struct MasterySegmentedBar: View {
	var actLevel: Int
	var inLevelProgress: Double
	var fillColor: Color = .accentColor
	var compact: Bool = false
	
	private static let milestoneByColumn: [Int: Int] = [
		0: 1,
		3: 4,
		6: 7,
		9: 10,
	]
	
	var body: some View {
		VStack(spacing: compact ? 0 : 6) {
			HStack(spacing: 4) {
				ForEach(0..<10, id: \.self) { step in
					let fill: Double = step < actLevel ? 1 : (step == actLevel ? inLevelProgress : 0)
					ZStack(alignment: .leading) {
						Capsule()
							.fill(fillColor == .white ? Color.white.opacity(Double(0.14)) : Color.primary.opacity(Double(0.12)))
						if fill > Double(0) {
							HorizontalFillCapsuleShape(fraction: fill, minWidth: 3)
								.fill(fillColor)
						}
					}
					.frame(height: compact ? 4 : 5)
				}
			}
			
			if !compact {
				HStack(spacing: 4) {
					ForEach(0..<10, id: \.self) { column in
						if let milestone = Self.milestoneByColumn[column] {
							let reached = actLevel >= milestone
							Image(systemName: reached ? "diamond.fill" : "diamond")
								.scaledFont(size: 8, weight: .semibold, relativeTo: .caption2, maxSize: 11)
								.foregroundStyle(reached ? fillColor : .secondary)
								.frame(maxWidth: .infinity)
						} else {
							Color.clear
								.frame(maxWidth: .infinity, maxHeight: 8)
						}
					}
				}
			}
		}
	}
}
