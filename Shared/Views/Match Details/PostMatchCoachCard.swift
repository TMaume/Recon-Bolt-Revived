import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct PostMatchCoachCard: View {
	let debrief: PostMatchDebrief
	
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("Tactical Coach", systemImage: "brain.head.profile", tint: .accentColor) {
				Text(debrief.summaryHeadline)
					.font(.caption2.weight(.bold))
					.foregroundStyle(Color.accentColor)
					.padding(.horizontal, 8)
					.padding(.vertical, 3)
					.background(Color.accentColor.opacity(Double(0.14)), in: Capsule())
			}
			
			VStack(alignment: .leading, spacing: 10) {
				ForEach(debrief.takeaways) { takeaway in
					takeawayRow(takeaway)
				}
				
				Divider().opacity(Double(0.28))
				
				metricsStrip
			}
			.padding(14)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		}
	}
	
	private func takeawayRow(_ takeaway: CoachTakeaway) -> some View {
		HStack(alignment: .top, spacing: 10) {
			Image(systemName: takeaway.severity.iconName)
				.font(.system(size: 13, weight: .bold))
				.foregroundStyle(takeaway.severity.tint)
				.frame(width: 28, height: 28)
				.background(
					takeaway.severity.tint.opacity(Double(0.14)),
					in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
				)
			
			VStack(alignment: .leading, spacing: 3) {
				HStack(spacing: 6) {
					Text(takeaway.title)
						.font(.subheadline.weight(.bold))
						.foregroundStyle(.primary)
						.lineLimit(1)
					
					Spacer(minLength: 4)
					
					Text(takeaway.metricBadge)
						.font(.system(size: 9.5, weight: .heavy).monospacedDigit())
						.foregroundStyle(takeaway.severity.tint)
						.padding(.horizontal, 6)
						.padding(.vertical, 2)
						.background(takeaway.severity.tint.opacity(Double(0.14)), in: Capsule())
						.fixedSize(horizontal: true, vertical: false)
				}
				
				Text(takeaway.detail)
					.font(.caption)
					.foregroundStyle(.secondary)
					.fixedSize(horizontal: false, vertical: true)
			}
		}
		.padding(10)
		.background(
			Color.tertiaryGroupedBackground.opacity(Double(0.55)),
			in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
		)
	}
	
	private var metricsStrip: some View {
		let untradedPct = Int((debrief.untradedRate * Double(100)).rounded())
		let fbText = debrief.firstBloodDiff > 0 ? "+\(debrief.firstBloodDiff)" : "\(debrief.firstBloodDiff)"
		let fbTint: Color = debrief.firstBloodDiff > 0
			? .valorantPositive
			: (debrief.firstBloodDiff < 0 ? .valorantRed : .secondary)
		
		return HStack(spacing: 0) {
			stripTile(
				label: "UNTRADED",
				value: "\(debrief.untradedDeaths)/\(debrief.totalDeaths) (\(untradedPct)%)",
				tint: debrief.untradedRate >= Double(0.62) ? .valorantRed : .primary
			)
			stripTile(
				label: "OPENING DIFF",
				value: fbText,
				tint: fbTint
			)
			stripTile(
				label: "ECON LEAKS",
				value: "\(debrief.forceBuyLeakCount)",
				tint: debrief.forceBuyLeakCount > 0 ? .valorantRed : .valorantPositive
			)
		}
	}
	
	private func stripTile(label: LocalizedStringKey, value: String, tint: Color) -> some View {
		VStack(spacing: 2) {
			Text(value)
				.font(.caption.weight(.bold).monospacedDigit())
				.foregroundStyle(tint)
				.lineLimit(1)
				.minimumScaleFactor(0.75)
			Text(label)
				.font(.system(size: 9, weight: .semibold))
				.foregroundStyle(.secondary)
		}
		.frame(maxWidth: .infinity)
	}
}
