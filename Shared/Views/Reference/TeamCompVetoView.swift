import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct TeamCompVetoView: View {
	let userID: User.ID
	let entries: [CachedGroupMatchSummary]
	let report: GroupPerformanceReport
	let friendHints: [User.ID: GroupFriendHint]
	let resolvedNames: [User.ID: ResolvedPlayerName]
	let selectedActID: Season.ID?
	let queueScope: GroupPerformanceQueueScope
	
	@LocalData private var selfUser: User?
	@ObservedObject private var cacheStore = GroupPerformanceCacheStore.shared
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var selectedTeammateIDs: [User.ID] = []
	@State private var hasSeededInitialRoster = false
	@State private var selectedMapID: MapID?
	@State private var enemyBannedMaps: Set<MapID> = []
	@State private var manualOverrides: [MapID: [User.ID: Agent.ID]] = [:]
	@State private var teammateSearchText = ""
	@State private var plan: MapVetoPlan?
	
	init(
		userID: User.ID,
		entries: [CachedGroupMatchSummary],
		report: GroupPerformanceReport,
		friendHints: [User.ID: GroupFriendHint],
		resolvedNames: [User.ID: ResolvedPlayerName],
		selectedActID: Season.ID?,
		queueScope: GroupPerformanceQueueScope
	) {
		self.userID = userID
		self.entries = entries
		self.report = report
		self.friendHints = friendHints
		self.resolvedNames = resolvedNames
		self.selectedActID = selectedActID
		self.queueScope = queueScope
		self._selfUser = .init(id: userID)
	}
	
	private struct CandidateTeammate: Identifiable {
		var id: User.ID
		var name: String
		var matches: Int
		var isPremade: Bool
	}
	
	private struct ComputeKey: Equatable {
		var userID: User.ID
		var entriesCount: Int
		var cacheRevision: Int
		var selectedTeammates: [User.ID]
		var selectedActID: Season.ID?
		var queueScope: GroupPerformanceQueueScope
		var overridesSignature: Int
		var assetsVersion: AssetVersion?
	}
	
	private var candidateTeammates: [CandidateTeammate] {
		var byID: [User.ID: CandidateTeammate] = [:]
		for mate in report.allSelectableTeammates where mate.id != userID {
			byID[mate.id] = CandidateTeammate(
				id: mate.id,
				name: mate.gameName.isEmpty ? mate.displayName : mate.gameName,
				matches: mate.matches,
				isPremade: true
			)
		}
		for friend in report.friends where friend.id != userID && byID[friend.id] == nil {
			byID[friend.id] = CandidateTeammate(
				id: friend.id,
				name: friend.gameName.isEmpty ? friend.displayName : friend.gameName,
				matches: friend.teammateMatches,
				isPremade: friend.isPremade
			)
		}
		let trimmed = teammateSearchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
		return byID.values
			.filter { trimmed.isEmpty || $0.name.lowercased().contains(trimmed) }
			.sorted { lhs, rhs in
				let lSelected = selectedTeammateIDs.contains(lhs.id)
				let rSelected = selectedTeammateIDs.contains(rhs.id)
				if lSelected != rSelected { return lSelected }
				if lhs.matches != rhs.matches { return lhs.matches > rhs.matches }
				return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
			}
	}
	
	var body: some View {
		let overridesSignature = manualOverrides.reduce(into: Hasher()) { hasher, pair in
			hasher.combine(pair.key.rawValue)
			for (uid, aid) in pair.value.sorted(by: { $0.key.description < $1.key.description }) {
				hasher.combine(uid.description)
				hasher.combine(aid.description)
			}
		}.finalize()
		
		let computeKey = ComputeKey(
			userID: userID,
			entriesCount: entries.count,
			cacheRevision: cacheStore.revision,
			selectedTeammates: selectedTeammateIDs,
			selectedActID: selectedActID,
			queueScope: queueScope,
			overridesSignature: overridesSignature,
			assetsVersion: assets?.version
		)
		
		VStack(alignment: .leading, spacing: 16) {
			SquadRosterSelectorCard(
				selectedTeammateIDs: $selectedTeammateIDs,
				searchText: $teammateSearchText,
				squads: Array(report.squads.prefix(3)),
				candidates: candidateTeammates.map { ($0.id, $0.name, $0.matches) }
			)
			
			if let plan {
				MapVetoPlanCard(
					plan: plan,
					enemyBannedMaps: $enemyBannedMaps,
					selectedMapID: $selectedMapID
				)
				
				if let activeRec = plan.recommendation(for: selectedMapID) {
					MapCompDetailCard(
						plan: plan,
						recommendation: activeRec,
						selectedMapID: $selectedMapID,
						manualOverrides: $manualOverrides
					)
				}
			} else {
				HStack(spacing: 10) {
					ProgressView()
					Text("Optimizing 5-stack comps & map veto…")
						.font(.subheadline)
						.foregroundStyle(.secondary)
					Spacer()
				}
				.padding(16)
				.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
			}
		}
		.withLocalData($selfUser, id: userID)
		.onAppear {
			seedInitialRosterIfNeeded()
		}
		.task(id: computeKey) {
			await recomputePlan()
		}
	}
	
	private func seedInitialRosterIfNeeded() {
		guard !hasSeededInitialRoster else { return }
		hasSeededInitialRoster = true
		if let preferredSquad = report.squads.max(by: { lhs, rhs in
			if lhs.memberIDs.count != rhs.memberIDs.count {
				return lhs.memberIDs.count < rhs.memberIDs.count
			}
			return lhs.stats.matches < rhs.stats.matches
		}) {
			selectedTeammateIDs = Array(preferredSquad.memberIDs.filter { $0 != userID }.prefix(4))
		} else {
			selectedTeammateIDs = Array(candidateTeammates.prefix(4).map(\.id))
		}
	}
	
	private func recomputePlan() async {
		var extraByTeammate: [User.ID: [CachedGroupMatchSummary]] = [:]
		for mateID in selectedTeammateIDs {
			let snap = cacheStore.cachedEntriesSnapshot(for: mateID)
			if !snap.isEmpty {
				extraByTeammate[mateID] = snap
			}
		}
		
		let input = TeamCompVetoCalculator.Input(
			userID: userID,
			selfName: selfUser?.gameName ?? "",
			selectedTeammateIDs: selectedTeammateIDs,
			entries: entries,
			extraEntriesByTeammate: extraByTeammate,
			friendHints: friendHints,
			resolvedNames: resolvedNames,
			selectedActID: selectedActID,
			queueScope: queueScope,
			assets: assets,
			manualAgentOverrides: manualOverrides
		)
		
		let built = await Task.detached(priority: .userInitiated) {
			TeamCompVetoCalculator.compute(input: input)
		}.value
		
		guard !Task.isCancelled else { return }
		plan = built
		if selectedMapID == nil || !built.mapRecommendations.contains(where: { $0.mapID == selectedMapID }) {
			selectedMapID = built.mapRecommendations.first?.mapID
		}
	}
}
