import ReconBoltWidgetCore
import SwiftUI

struct WarmupRoutineCard: View {
	let sessions: [PlaySession]
	@ObservedObject var store: WarmupRoutineStore

	@Environment(\.colorScheme) private var colorScheme
	@State private var isEditingSteps = false
	@State private var isExpanded = false
	@State private var impact = WarmupImpactStats(
		warmedSessionCount: 0,
		unwarmedSessionCount: 0,
		warmedWinRate: nil,
		unwarmedWinRate: nil,
		warmedAvgACS: nil,
		unwarmedAvgACS: nil,
		warmedAvgKD: nil,
		unwarmedAvgKD: nil,
		warmedAvgHS: nil,
		unwarmedAvgHS: nil
	)

	private var impactKey: String {
		"\(sessions.count)-\(sessions.first?.id.timeIntervalSince1970 ?? 0)-\(store.logs.count)-\(store.logs.first?.id.uuidString ?? "")"
	}

	private var statusLabel: String {
		if store.activeStartDate != nil {
			return String(localized: "In Progress")
		}
		if store.todayLog != nil {
			return String(localized: "Warmed Up")
		}
		return String(localized: "\(store.totalTargetMinutes) min")
	}

	private var statusTint: Color {
		if store.activeStartDate != nil {
			return .orange
		}
		if store.todayLog != nil {
			return .valorantPositive
		}
		return .secondary
	}

	var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("Warmup Routine", systemImage: "flame.fill", tint: .orange) {
				HStack(spacing: 6) {
					Text(statusLabel)
						.font(.caption2.weight(.bold).monospacedDigit())
						.foregroundStyle(statusTint)
						.padding(.horizontal, 8)
						.padding(.vertical, 3)
						.background(statusTint.opacity(Double(0.14)), in: Capsule())

					Button {
						isEditingSteps = true
					} label: {
						Image(systemName: "slider.horizontal.3")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.secondary)
					}
					.buttonStyle(.plain)
					.accessibilityLabel("Customize warmup steps")
				}
			}

			VStack(alignment: .leading, spacing: 12) {
				headerSummaryRow

				if isExpanded || store.activeStartDate != nil {
					stepsChecklist
					actionRow
				}

				impactSection
			}
			.padding(14)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: store.activeStartDate != nil ? .orange : (store.todayLog != nil ? .valorantPositive : nil))
		}
		.sheet(isPresented: $isEditingSteps) {
			NavigationStack {
				WarmupStepsEditorView(store: store)
			}
		}
		.onAppear {
			impact = store.impactStats(for: sessions)
		}
		.onChange(of: impactKey) { _ in
			impact = store.impactStats(for: sessions)
		}
	}

	private var headerSummaryRow: some View {
		HStack(spacing: 12) {
			VStack(alignment: .leading, spacing: 3) {
				if let startDate = store.activeStartDate {
					TimelineView(.periodic(from: .now, by: 1)) { context in
						let elapsed = max(0, Int(context.date.timeIntervalSince(startDate)))
						Text("Timer · \(Self.formatElapsed(elapsed))")
							.font(.headline.weight(.bold).monospacedDigit())
							.foregroundStyle(.orange)
					}
					Text("\(store.completedCount)/\(store.steps.count) steps checked")
						.font(.caption)
						.foregroundStyle(.secondary)
				} else if let today = store.todayLog {
					Text("Completed today")
						.font(.headline.weight(.bold))
						.foregroundStyle(.primary)
					Text("\(today.durationMinutes) min · \(today.stepsCompleted)/\(today.totalSteps) steps")
						.font(.caption)
						.foregroundStyle(.secondary)
				} else {
					Text("Ready to warm up?")
						.font(.headline.weight(.bold))
						.foregroundStyle(.primary)
					Text("\(store.steps.count) steps · ~\(store.totalTargetMinutes) min before ranked")
						.font(.caption)
						.foregroundStyle(.secondary)
				}
			}

			Spacer(minLength: 8)

			Button {
				withAnimation(.easeInOut(duration: Double(0.2))) {
					if store.activeStartDate == nil && !isExpanded {
						isExpanded = true
					} else {
						isExpanded.toggle()
					}
				}
			} label: {
				Image(systemName: (isExpanded || store.activeStartDate != nil) ? "chevron.up" : "chevron.down")
					.font(.caption.weight(.bold))
					.foregroundStyle(.secondary)
					.frame(width: 28, height: 28)
					.background(Color.tertiaryGroupedBackground, in: Circle())
			}
			.buttonStyle(.plain)
		}
		.contentShape(Rectangle())
		.onTapGesture {
			withAnimation(.easeInOut(duration: Double(0.2))) {
				isExpanded.toggle()
			}
		}
	}

	private var stepsChecklist: some View {
		VStack(spacing: 8) {
			ForEach(store.steps) { step in
				let isDone = store.completedStepIDs.contains(step.id)
				Button {
					withAnimation(.easeInOut(duration: Double(0.18))) {
						store.toggleStep(step)
					}
				} label: {
					HStack(alignment: .top, spacing: 10) {
						Image(systemName: isDone ? "checkmark.circle.fill" : "circle")
							.font(.system(size: 18, weight: .semibold))
							.foregroundStyle(isDone ? Color.valorantPositive : Color.secondary)
							.padding(.top, 1)

						VStack(alignment: .leading, spacing: 2) {
							HStack(spacing: 6) {
								Text(step.category.shortLabel)
									.font(.system(size: 9, weight: .bold))
									.foregroundStyle(step.category.tint)
									.padding(.horizontal, 6)
									.padding(.vertical, 2)
									.background(step.category.tint.opacity(Double(0.14)), in: Capsule())

								Text(step.title)
									.font(.subheadline.weight(.semibold))
									.foregroundStyle(isDone ? .secondary : .primary)
									.strikethrough(isDone, color: .secondary)

								Spacer(minLength: 4)

								Text("\(step.targetMinutes)m")
									.font(.caption2.weight(.bold).monospacedDigit())
									.foregroundStyle(.secondary)
							}

							if !step.note.isEmpty {
								Text(step.note)
									.font(.caption2)
									.foregroundStyle(.secondary)
									.fixedSize(horizontal: false, vertical: true)
							}
						}
					}
					.padding(10)
					.background(
						Color.tertiaryGroupedBackground.opacity(Double(isDone ? 0.35 : 0.6)),
						in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
					)
				}
				.buttonStyle(.plain)
			}
		}
	}

	private var actionRow: some View {
		HStack(spacing: 10) {
			if store.activeStartDate == nil {
				Button {
					withAnimation(.easeInOut(duration: Double(0.2))) {
						store.startTimerIfNeeded()
					}
				} label: {
					Label("Start Timer", systemImage: "play.fill")
						.font(.caption.weight(.bold))
						.foregroundStyle(.white)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 9)
						.background(Color.orange, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
				}
				.buttonStyle(.plain)
			} else {
				Button {
					withAnimation(.easeInOut(duration: Double(0.2))) {
						_ = store.completeWarmup()
					}
				} label: {
					Label("Finish & Log Warmup", systemImage: "checkmark.circle.fill")
						.font(.caption.weight(.bold))
						.foregroundStyle(.white)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 9)
						.background(Color.valorantPositive, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
				}
				.buttonStyle(.plain)

				Button {
					withAnimation(.easeInOut(duration: Double(0.2))) {
						store.resetChecklist()
					}
				} label: {
					Text("Reset")
						.font(.caption.weight(.bold))
						.foregroundStyle(.secondary)
						.padding(.horizontal, 14)
						.padding(.vertical, 9)
						.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
				}
				.buttonStyle(.plain)
			}
		}
	}

	@ViewBuilder
	private var impactSection: some View {
		if impact.hasComparison {
			VStack(alignment: .leading, spacing: 6) {
				Text("RANKED IMPACT · WARMED (\(impact.warmedSessionCount)) VS COLD (\(impact.unwarmedSessionCount))")
					.font(.system(size: 9.5, weight: .bold))
					.foregroundStyle(.secondary)

				HStack(spacing: 8) {
					impactCell(
						title: "WIN RATE",
						value: impact.warmedWinRate.map { "\(Int($0.rounded()))%" } ?? "—",
						delta: impact.winRateDelta.map { String(format: "%+.0f%%", $0) },
						isPositive: (impact.winRateDelta ?? Double(0)) >= Double(0)
					)
					impactCell(
						title: "AVG ACS",
						value: impact.warmedAvgACS.map { "\($0)" } ?? "—",
						delta: impact.acsDelta.map { String(format: "%+d", $0) },
						isPositive: (impact.acsDelta ?? 0) >= 0
					)
					impactCell(
						title: "HS%",
						value: impact.warmedAvgHS.map { "\(Int($0.rounded()))%" } ?? "—",
						delta: impact.hsDelta.map { String(format: "%+.0f%%", $0) },
						isPositive: (impact.hsDelta ?? Double(0)) >= Double(0)
					)
				}
			}
		} else {
			HStack(spacing: 8) {
				Image(systemName: "chart.line.uptrend.xyaxis")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.orange)
				Group {
					if impact.warmedSessionCount == 0 {
						Text("Log a warmup before queuing to measure its impact on your Win Rate, ACS, and HS%.")
					} else if impact.warmedSessionCount == 1 {
						Text("Warmup tracked for 1 session. Play another session to compare warmed vs cold stats.")
					} else {
						Text("Warmup tracked for \(impact.warmedSessionCount) sessions. Play another session to compare warmed vs cold stats.")
					}
				}
				.font(.caption2)
				.foregroundStyle(.secondary)
				.fixedSize(horizontal: false, vertical: true)
			}
			.padding(9)
			.frame(maxWidth: .infinity, alignment: .leading)
			.background(
				Color.tertiaryGroupedBackground.opacity(Double(0.5)),
				in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
			)
		}
	}

	private func impactCell(title: LocalizedStringKey, value: String, delta: String?, isPositive: Bool) -> some View {
		VStack(alignment: .leading, spacing: 2) {
			Text(title)
				.font(.system(size: 9, weight: .bold))
				.foregroundStyle(.secondary)
			HStack(alignment: .firstTextBaseline, spacing: 4) {
				Text(value)
					.font(.subheadline.weight(.bold).monospacedDigit())
					.foregroundStyle(.primary)
				if let delta {
					Text(delta)
						.font(.system(size: 10, weight: .bold).monospacedDigit())
						.foregroundStyle(isPositive ? Color.valorantPositive : Color.valorantRed)
				}
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(9)
		.background(
			Color.tertiaryGroupedBackground.opacity(Double(0.6)),
			in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
		)
	}

	private static func formatElapsed(_ seconds: Int) -> String {
		let mins = seconds / 60
		let secs = seconds % 60
		return String(format: "%02d:%02d", mins, secs)
	}
}

private struct WarmupStepsEditorView: View {
	@ObservedObject var store: WarmupRoutineStore
	@Environment(\.dismiss) private var dismiss

	@State private var newTitle = ""
	@State private var newCategory: WarmupCategory = .range
	@State private var newMinutes = 5
	@State private var newNote = ""

	var body: some View {
		Form {
			Section("Current Routine") {
				ForEach(store.steps) { step in
					HStack {
						VStack(alignment: .leading, spacing: 2) {
							Text(step.title)
								.font(.subheadline.weight(.semibold))
							HStack(spacing: 6) {
								Text(step.category.displayName)
									.foregroundStyle(step.category.tint)
								Text("· \(step.targetMinutes) min")
									.foregroundStyle(.secondary)
							}
							.font(.caption)
						}
						Spacer()
					}
				}
				.onDelete(perform: store.removeSteps)

				Button("Reset Default Steps") {
					store.resetDefaultSteps()
				}
				.foregroundStyle(.orange)
			}

			Section("Add Step") {
				TextField("Step title (e.g. Sheriffs Only DM)", text: $newTitle)
				Picker("Mode", selection: $newCategory) {
					ForEach(WarmupCategory.allCases) { category in
						Text(category.displayName).tag(category)
					}
				}
				Stepper("Target: \(newMinutes) min", value: $newMinutes, in: 1...30)
				TextField("Short cue / focus (optional)", text: $newNote)

				Button("Add Step") {
					store.addStep(
						title: newTitle,
						category: newCategory,
						targetMinutes: newMinutes,
						note: newNote
					)
					newTitle = ""
					newNote = ""
				}
				.disabled(newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
			}
		}
		.navigationTitle("Warmup Routine")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .navigationBarTrailing) {
				Button("Done") { dismiss() }
			}
		}
	}
}
