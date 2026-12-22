import ReconBoltWidgetCore
import SwiftUI

struct SessionTiltCoachCard: View {
	let report: TiltFatigueReport
	var warmupLog: WarmupLog? = nil
	
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("Fatigue & Tilt Check", systemImage: "waveform.path.ecg", tint: report.riskLevel.tint) {
				Label(report.riskLevel.label, systemImage: report.riskLevel.iconName)
					.font(.caption2.weight(.bold))
					.foregroundStyle(report.riskLevel.tint)
					.padding(.horizontal, 8)
					.padding(.vertical, 3)
					.background(report.riskLevel.tint.opacity(Double(0.14)), in: Capsule())
			}
			
			VStack(alignment: .leading, spacing: 12) {
				VStack(alignment: .leading, spacing: 4) {
					Text(report.headline)
						.font(.headline.weight(.bold))
						.foregroundStyle(.primary)
					
					Text(report.recommendation)
						.font(.caption)
						.foregroundStyle(.secondary)
						.fixedSize(horizontal: false, vertical: true)
				}
				
				if let earlyACS = report.earlyACS,
				   let lateACS = report.lateACS,
				   let earlyHS = report.earlyHS,
				   let lateHS = report.lateHS {
					earlyVsLateStrip(
						earlyACS: earlyACS,
						lateACS: lateACS,
						earlyHS: earlyHS,
						lateHS: lateHS
					)
				}
				
				if !report.signals.isEmpty {
					VStack(spacing: 8) {
						ForEach(report.signals) { signal in
							signalRow(signal)
						}
					}
				}
				
				if !report.positiveHighlights.isEmpty {
					VStack(spacing: 8) {
						ForEach(report.positiveHighlights) { highlight in
							signalRow(highlight)
						}
					}
				}
				
				warmupStatusStrip
			}
			.padding(14)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: report.riskLevel.tint)
		}
	}
	
	private var warmupStatusStrip: some View {
		HStack(spacing: 8) {
			Image(systemName: warmupLog != nil ? "flame.fill" : "snowflake")
				.font(.caption.weight(.bold))
				.foregroundStyle(warmupLog != nil ? Color.orange : Color.secondary)
			if let warmupLog {
				Text("Warmed up · \(warmupLog.durationMinutes) min (\(warmupLog.stepsCompleted)/\(warmupLog.totalSteps) steps)")
					.font(.caption2.weight(.semibold))
					.foregroundStyle(.primary)
			} else {
				Text("No warmup logged before this session")
					.font(.caption2)
					.foregroundStyle(.secondary)
			}
			Spacer(minLength: 0)
		}
		.padding(9)
		.background(
			(warmupLog != nil ? Color.orange : Color.tertiaryGroupedBackground).opacity(Double(warmupLog != nil ? 0.12 : 0.45)),
			in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
		)
	}
	
	private func earlyVsLateStrip(
		earlyACS: Int,
		lateACS: Int,
		earlyHS: Double,
		lateHS: Double
	) -> some View {
		HStack(spacing: 10) {
			comparisonCell(
				title: "ACS TREND",
				early: "\(earlyACS)",
				late: "\(lateACS)",
				isDeclining: lateACS < earlyACS - 18
			)
			comparisonCell(
				title: "HS% TREND",
				early: "\(Int(earlyHS.rounded()))%",
				late: "\(Int(lateHS.rounded()))%",
				isDeclining: lateHS < earlyHS - Double(4.0)
			)
		}
	}
	
	private func comparisonCell(title: LocalizedStringKey, early: String, late: String, isDeclining: Bool) -> some View {
		VStack(alignment: .leading, spacing: 3) {
			Text(title)
				.font(.system(size: 9.5, weight: .bold))
				.foregroundStyle(.secondary)
			HStack(spacing: 5) {
				Text(early)
					.foregroundStyle(.secondary)
				Image(systemName: "arrow.right")
					.font(.caption2.weight(.bold))
					.foregroundStyle(.tertiary)
				Text(late)
					.foregroundStyle(isDeclining ? Color.valorantRed : Color.valorantPositive)
			}
			.font(.subheadline.weight(.bold).monospacedDigit())
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(10)
		.background(
			Color.tertiaryGroupedBackground.opacity(Double(0.6)),
			in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
		)
	}
	
	private func signalRow(_ signal: TiltSignal) -> some View {
		HStack(alignment: .top, spacing: 10) {
			Image(systemName: signal.icon)
				.font(.system(size: 12, weight: .bold))
				.foregroundStyle(signal.tint)
				.frame(width: 26, height: 26)
				.background(signal.tint.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
			
			VStack(alignment: .leading, spacing: 2) {
				Text(signal.title)
					.font(.caption.weight(.bold))
					.foregroundStyle(.primary)
				Text(signal.detail)
					.font(.caption2)
					.foregroundStyle(.secondary)
					.fixedSize(horizontal: false, vertical: true)
			}
			Spacer(minLength: 0)
		}
		.padding(9)
		.background(
			Color.tertiaryGroupedBackground.opacity(Double(0.5)),
			in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
		)
	}
}
