import ReconBoltWidgetCore
import Foundation
import UIKit
import ValorantAPI

@available(iOS 16.0, *)
@MainActor
final class StatisticsPreloadCache {
	static let shared = StatisticsPreloadCache()

	struct Entry {
		let matchCount: Int
		let fetchedMatches: [MatchDetails]
		let statistics: Statistics?
		let rankedPreview: RankedAnalysis?
	}

	private var entriesByUser: [User.ID: Entry] = [:]
	private var activePreloadTasks: [User.ID: Task<Void, Never>] = [:]
	private var memoryWarningObserver: NSObjectProtocol?

	private init() {
		memoryWarningObserver = NotificationCenter.default.addObserver(
			forName: UIApplication.didReceiveMemoryWarningNotification,
			object: nil,
			queue: .main
		) { [weak self] _ in
			Task { @MainActor [weak self] in
				self?.entriesByUser.removeAll()
			}
		}
	}

	func cachedEntry(for userID: User.ID, matchCount: Int) -> Entry? {
		guard let entry = entriesByUser[userID], entry.matchCount == matchCount else { return nil }
		return entry
	}

	func store(
		userID: User.ID,
		matchCount: Int,
		fetchedMatches: [MatchDetails],
		statistics: Statistics?,
		rankedPreview: RankedAnalysis?
	) {
		entriesByUser[userID] = Entry(
			matchCount: matchCount,
			fetchedMatches: fetchedMatches,
			statistics: statistics,
			rankedPreview: rankedPreview
		)
	}

	func preloadIfNeeded(
		userID: User.ID,
		matchList: MatchList,
		summary: CareerSummary?,
		seasons: SeasonCollection.Accessor?,
		excludedQueues: Set<QueueID>
	) {
		let count = matchList.matches.count
		if cachedEntry(for: userID, matchCount: count) != nil || activePreloadTasks[userID] != nil {
			return
		}
		activePreloadTasks[userID] = Task { [weak self] in
			defer { self?.activePreloadTasks[userID] = nil }
			let ids = matchList.matches.map(\.id)
			let loaded = await LocalDataProvider.shared.matchDetailsManager.loadFromDiskOnly(for: ids)
			guard !loaded.isEmpty, !Task.isCancelled else { return }

			let updates = matchList.matches
			let (stats, preview) = await Task.detached(priority: .utility) {
				let filtered = loaded.filter { match in
					if let queueID = match.matchInfo.queueID, excludedQueues.contains(queueID) {
						return false
					}
					return true
				}
				guard !Task.isCancelled else { return (nil as Statistics?, nil as RankedAnalysis?) }
				let detailsMap = Dictionary(loaded.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
				let rankedUpdates = updates.filter { $0.isRanked && !$0.isDodge }
				let builtStats: Statistics? = filtered.isEmpty
					? nil
					: Statistics(userIDs: [userID], primaryUserID: userID, matches: filtered, competitiveUpdates: updates)
				guard !Task.isCancelled else { return (nil as Statistics?, nil as RankedAnalysis?) }
				let builtPreview: RankedAnalysis? = rankedUpdates.isEmpty
					? nil
					: RankedAnalysis(
						userID: userID,
						updates: updates,
						detailsByID: detailsMap,
						summary: summary,
						seasons: seasons,
						window: .last5
					)
				return (builtStats, builtPreview)
			}.value

			guard !Task.isCancelled else { return }
			self?.store(
				userID: userID,
				matchCount: count,
				fetchedMatches: loaded,
				statistics: stats,
				rankedPreview: preview
			)
		}
	}
}
