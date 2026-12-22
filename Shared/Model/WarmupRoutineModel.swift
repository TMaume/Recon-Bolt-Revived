import ReconBoltWidgetCore
import Foundation
import SwiftUI
import ValorantAPI

enum WarmupCategory: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
	case range
	case deathmatch
	case teamDeathmatch
	case custom

	var id: String { rawValue }

	var shortLabel: String {
		switch self {
		case .range: return String(localized: "RANGE")
		case .deathmatch: return String(localized: "DM")
		case .teamDeathmatch: return String(localized: "TDM")
		case .custom: return String(localized: "CUSTOM")
		}
	}

	var displayName: String {
		switch self {
		case .range: return String(localized: "The Range")
		case .deathmatch: return String(localized: "Deathmatch")
		case .teamDeathmatch: return String(localized: "Team DM")
		case .custom: return String(localized: "Custom")
		}
	}

	var tint: Color {
		switch self {
		case .range: return .orange
		case .deathmatch: return .valorantRed
		case .teamDeathmatch: return .cyan
		case .custom: return .secondary
		}
	}

	var iconName: String {
		switch self {
		case .range: return "target"
		case .deathmatch: return "scope"
		case .teamDeathmatch: return "person.2.fill"
		case .custom: return "checklist"
		}
	}
}

struct WarmupStep: Identifiable, Codable, Equatable, Hashable, Sendable {
	var id: String
	var title: String
	var category: WarmupCategory
	var targetMinutes: Int
	var note: String

	static let defaultSteps: [WarmupStep] = [
		WarmupStep(
			id: "range-bots",
			title: String(localized: "Easy / Medium Bots"),
			category: .range,
			targetMinutes: 3,
			note: String(localized: "Focus on clean one-taps before speeding up.")
		),
		WarmupStep(
			id: "range-strafe",
			title: String(localized: "Strafe & Tracking"),
			category: .range,
			targetMinutes: 3,
			note: String(localized: "Counter-strafe between bursts on moving bots.")
		),
		WarmupStep(
			id: "dm-crosshair",
			title: String(localized: "Crosshair Placement DM"),
			category: .deathmatch,
			targetMinutes: 8,
			note: String(localized: "Hold head-level angles; avoid crouching early.")
		),
		WarmupStep(
			id: "tdm-duels",
			title: String(localized: "Warmup Duels"),
			category: .teamDeathmatch,
			targetMinutes: 6,
			note: String(localized: "Play your main rifle and warm up utility timing.")
		),
	]
}

struct WarmupLog: Identifiable, Codable, Equatable, Sendable {
	var id: UUID
	var completedAt: Date
	var durationSeconds: Int
	var stepsCompleted: Int
	var totalSteps: Int
	var categories: [WarmupCategory]

	var durationMinutes: Int {
		max(1, Int((Double(durationSeconds) / Double(60)).rounded()))
	}
}

struct WarmupImpactStats: Equatable {
	var warmedSessionCount: Int
	var unwarmedSessionCount: Int
	var warmedWinRate: Double?
	var unwarmedWinRate: Double?
	var warmedAvgACS: Int?
	var unwarmedAvgACS: Int?
	var warmedAvgKD: Double?
	var unwarmedAvgKD: Double?
	var warmedAvgHS: Double?
	var unwarmedAvgHS: Double?

	var hasComparison: Bool {
		warmedSessionCount > 0 && unwarmedSessionCount > 0
	}

	var winRateDelta: Double? {
		guard let w = warmedWinRate, let u = unwarmedWinRate else { return nil }
		return w - u
	}

	var acsDelta: Int? {
		guard let w = warmedAvgACS, let u = unwarmedAvgACS else { return nil }
		return w - u
	}

	var kdDelta: Double? {
		guard let w = warmedAvgKD, let u = unwarmedAvgKD else { return nil }
		return w - u
	}

	var hsDelta: Double? {
		guard let w = warmedAvgHS, let u = unwarmedAvgHS else { return nil }
		return w - u
	}
}

@MainActor
final class WarmupRoutineStore: ObservableObject {
	static let shared = WarmupRoutineStore()

	private struct PersistedState: Codable {
		var steps: [WarmupStep]
		var logs: [WarmupLog]
		var completedStepIDs: [String]
		var activeStartDate: Date?
	}

	private let filename = "WarmupRoutineState.v1.json"
	private let maxStoredLogs = 120
	/// A warmup counts for a play session if finished up to 90 minutes before the session started,
	/// or up to 15 minutes after the first recorded game started (e.g. forgot to tap complete).
	static let correlationWindowBefore: TimeInterval = 90 * 60
	static let correlationWindowAfter: TimeInterval = 15 * 60

	@Published var steps: [WarmupStep] = WarmupStep.defaultSteps
	@Published var logs: [WarmupLog] = []
	@Published var completedStepIDs: Set<String> = []
	@Published var activeStartDate: Date?
	@Published private(set) var didLoad = false

	private init() {
		Task {
			await load()
		}
	}

	var totalTargetMinutes: Int {
		steps.reduce(0) { $0 + max(1, $1.targetMinutes) }
	}

	var completedCount: Int {
		steps.filter { completedStepIDs.contains($0.id) }.count
	}

	var allStepsCompleted: Bool {
		!steps.isEmpty && completedCount == steps.count
	}

	var latestLog: WarmupLog? {
		logs.max(by: { $0.completedAt < $1.completedAt })
	}

	var todayLog: WarmupLog? {
		let calendar = Calendar.current
		return logs
			.filter { calendar.isDateInToday($0.completedAt) }
			.max(by: { $0.completedAt < $1.completedAt })
	}

	func load() async {
		guard !didLoad else { return }
		if let loaded = await LocalJSONStore.loadAsync(PersistedState.self, from: filename) {
			if !loaded.steps.isEmpty {
				steps = loaded.steps
			}
			logs = loaded.logs.sorted { $0.completedAt > $1.completedAt }
			let validIDs = Set(steps.map(\.id))
			completedStepIDs = Set(loaded.completedStepIDs).intersection(validIDs)
			activeStartDate = loaded.activeStartDate
		}
		didLoad = true
	}

	func startTimerIfNeeded() {
		if activeStartDate == nil {
			activeStartDate = Date()
			persist()
		}
	}

	func toggleStep(_ step: WarmupStep) {
		if completedStepIDs.contains(step.id) {
			completedStepIDs.remove(step.id)
		} else {
			startTimerIfNeeded()
			completedStepIDs.insert(step.id)
		}
		persist()
	}

	func resetChecklist() {
		completedStepIDs.removeAll()
		activeStartDate = nil
		persist()
	}

	@discardableResult
	func completeWarmup() -> WarmupLog {
		let now = Date()
		let elapsed: Int
		if let start = activeStartDate {
			elapsed = max(60, Int(now.timeIntervalSince(start)))
		} else {
			elapsed = max(60, totalTargetMinutes * 60)
		}
		let finishedSteps = steps.filter { completedStepIDs.contains($0.id) }
		let usedSteps = finishedSteps.isEmpty ? steps : finishedSteps
		let categories = Array(Set(usedSteps.map(\.category))).sorted { $0.rawValue < $1.rawValue }
		let log = WarmupLog(
			id: UUID(),
			completedAt: now,
			durationSeconds: elapsed,
			stepsCompleted: finishedSteps.isEmpty ? steps.count : finishedSteps.count,
			totalSteps: max(1, steps.count),
			categories: categories
		)
		logs.insert(log, at: 0)
		if logs.count > maxStoredLogs {
			logs = Array(logs.prefix(maxStoredLogs))
		}
		completedStepIDs.removeAll()
		activeStartDate = nil
		persist()
		return log
	}

	func addStep(title: String, category: WarmupCategory, targetMinutes: Int, note: String) {
		let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !trimmed.isEmpty else { return }
		let step = WarmupStep(
			id: UUID().uuidString,
			title: trimmed,
			category: category,
			targetMinutes: max(1, min(60, targetMinutes)),
			note: note.trimmingCharacters(in: .whitespacesAndNewlines)
		)
		steps.append(step)
		persist()
	}

	func removeSteps(at offsets: IndexSet) {
		let removedIDs = offsets.map { steps[$0].id }
		steps.remove(atOffsets: offsets)
		completedStepIDs.subtract(removedIDs)
		persist()
	}

	func resetDefaultSteps() {
		steps = WarmupStep.defaultSteps
		let validIDs = Set(steps.map(\.id))
		completedStepIDs = completedStepIDs.intersection(validIDs)
		persist()
	}

	func warmupLog(for session: PlaySession) -> WarmupLog? {
		logs
			.filter { log in
				let delta = session.startTime.timeIntervalSince(log.completedAt)
				return delta >= -Self.correlationWindowAfter && delta <= Self.correlationWindowBefore
			}
			.min { abs(session.startTime.timeIntervalSince($0.completedAt)) < abs(session.startTime.timeIntervalSince($1.completedAt)) }
	}

	func impactStats(for sessions: [PlaySession]) -> WarmupImpactStats {
		var warmed: [PlaySession] = []
		var unwarmed: [PlaySession] = []

		for session in sessions {
			if warmupLog(for: session) != nil {
				warmed.append(session)
			} else {
				unwarmed.append(session)
			}
		}

		func averageWinRate(_ list: [PlaySession]) -> Double? {
			let wins = list.reduce(0) { $0 + $1.wins }
			let decided = list.reduce(0) { $0 + $1.wins + $1.losses }
			return decided > 0 ? Double(wins) * Double(100) / Double(decided) : nil
		}

		func averageACS(_ list: [PlaySession]) -> Int? {
			let score = list.reduce(0) { $0 + $1.totalScore }
			let rounds = list.reduce(0) { $0 + $1.totalRounds }
			return rounds > 0 ? score / rounds : nil
		}

		func averageKD(_ list: [PlaySession]) -> Double? {
			let kills = list.reduce(0) { $0 + $1.totalKills }
			let deaths = list.reduce(0) { $0 + $1.totalDeaths }
			guard kills > 0 || deaths > 0 else { return nil }
			return deaths > 0 ? Double(kills) / Double(deaths) : Double(kills)
		}

		func averageHS(_ list: [PlaySession]) -> Double? {
			let hs = list.reduce(0) { $0 + $1.headshots }
			let hits = list.reduce(0) { $0 + $1.totalHits }
			return hits > 0 ? Double(hs) * Double(100) / Double(hits) : nil
		}

		return WarmupImpactStats(
			warmedSessionCount: warmed.count,
			unwarmedSessionCount: unwarmed.count,
			warmedWinRate: averageWinRate(warmed),
			unwarmedWinRate: averageWinRate(unwarmed),
			warmedAvgACS: averageACS(warmed),
			unwarmedAvgACS: averageACS(unwarmed),
			warmedAvgKD: averageKD(warmed),
			unwarmedAvgKD: averageKD(unwarmed),
			warmedAvgHS: averageHS(warmed),
			unwarmedAvgHS: averageHS(unwarmed)
		)
	}

	private func persist() {
		let snapshot = PersistedState(
			steps: steps,
			logs: logs,
			completedStepIDs: Array(completedStepIDs),
			activeStartDate: activeStartDate
		)
		LocalJSONStore.save(snapshot, to: filename)
	}
}
