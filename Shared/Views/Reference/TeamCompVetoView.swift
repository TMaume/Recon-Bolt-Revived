import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct CandidateTeammate: Identifiable, Equatable {
	var id: User.ID
	var name: String
	var searchName: String
	var matches: Int
	var isPremade: Bool
}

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
	@State private var selectedTeammateIDSet: Set<User.ID> = []
	@State private var hasSeededInitialRoster = false
	@State private var selectedMapID: MapID?
	@State private var enemyBannedMaps: Set<MapID> = []
	@State private var manualOverrides: [MapID: [User.ID: Agent.ID]] = [:]
	@State private var teammateSearchText = ""
	@State private var debouncedSearch = ""
	@State private var allCandidates: [CandidateTeammate] = []
	@State private var filteredCandidates: [CandidateTeammate] = []
	@State private var cachedPlayableAgents: [AgentInfo] = []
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
				candidates: filteredCandidates,
				selectedIDsSet: selectedTeammateIDSet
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
						playableAgents: cachedPlayableAgents,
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
			rebuildCandidates()
			seedInitialRosterIfNeeded()
			applyCandidateFilter()
		}
		.onChange(of: report) { _ in
			rebuildCandidates()
			applyCandidateFilter()
		}
		.onChange(of: selectedTeammateIDs) { newValue in
			selectedTeammateIDSet = Set(newValue)
			applyCandidateFilter()
		}
		.task(id: teammateSearchText) {
			let trimmed = teammateSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
			if trimmed.isEmpty {
				debouncedSearch = ""
				applyCandidateFilter()
				return
			}
			try? await Task.sleep(nanoseconds: 100_000_000)
			guard !Task.isCancelled else { return }
			debouncedSearch = trimmed.lowercased()
			applyCandidateFilter()
		}
		.task(id: assets?.version) {
			cachedPlayableAgents = (assets?.agents.values.filter { $0.isPlayableCharacter && $0.id != .abilityDraftAgent } ?? [])
				.sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
		}
		.task(id: computeKey) {
			await recomputePlan()
		}
	}
	
	private func rebuildCandidates() {
		var byID: [User.ID: CandidateTeammate] = [:]
		for mate in report.allSelectableTeammates where mate.id != userID {
			let name = mate.gameName.isEmpty ? mate.displayName : mate.gameName
			byID[mate.id] = CandidateTeammate(
				id: mate.id,
				name: name,
				searchName: name.lowercased(),
				matches: mate.matches,
				isPremade: true
			)
		}
		for friend in report.friends where friend.id != userID && byID[friend.id] == nil {
			let name = friend.gameName.isEmpty ? friend.displayName : friend.gameName
			byID[friend.id] = CandidateTeammate(
				id: friend.id,
				name: name,
				searchName: name.lowercased(),
				matches: friend.teammateMatches,
				isPremade: friend.isPremade
			)
		}
		allCandidates = Array(byID.values)
	}
	
	private func applyCandidateFilter() {
		let query = debouncedSearch
		let selectedSet = selectedTeammateIDSet
		filteredCandidates = allCandidates
			.filter { query.isEmpty || $0.searchName.contains(query) }
			.sorted { lhs, rhs in
				let lSelected = selectedSet.contains(lhs.id)
				let rSelected = selectedSet.contains(rhs.id)
				if lSelected != rSelected { return lSelected }
				if lhs.matches != rhs.matches { return lhs.matches > rhs.matches }
				return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
			}
	}
	
	private func seedInitialRosterIfNeeded() {
		guard !hasSeededInitialRoster else { return }
		hasSeededInitialRoster = true
		let initial: [User.ID]
		if let preferredSquad = report.squads.max(by: { lhs, rhs in
			if lhs.memberIDs.count != rhs.memberIDs.count {
				return lhs.memberIDs.count < rhs.memberIDs.count
			}
			return lhs.stats.matches < rhs.stats.matches
		}) {
			initial = Array(preferredSquad.memberIDs.filter { $0 != userID }.prefix(4))
		} else {
			initial = Array(
				allCandidates
					.sorted { lhs, rhs in
						if lhs.matches != rhs.matches { return lhs.matches > rhs.matches }
						return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
					}
					.prefix(4)
					.map(\.id)
			)
		}
		selectedTeammateIDs = initial
		selectedTeammateIDSet = Set(initial)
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
