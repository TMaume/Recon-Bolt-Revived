import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct ActWrappedView: View {
	let userID: User.ID
	var initialMatches: [CompetitiveUpdate]? = nil
	var initialDetailsByID: [Match.ID: MatchDetails]? = nil

	@LocalData var user: User?
	@LocalData var identity: Player.Identity?
	@LocalData var summary: CareerSummary?
	@LocalData var matchList: MatchList?

	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons
	@Environment(\.valorantLoad) private var load
	@Environment(\.shopHistoryStoreRef) private var shopHistoryStore
	@Environment(\.wishlistManagerRef) private var wishlistManager
	@Environment(\.backupStores) private var backupStores
	@EnvironmentObject private var accountManager: AccountManager

	@State private var detailsByID: [Match.ID: MatchDetails] = [:]
	@State private var extraMatchesByUser: [User.ID: [CompetitiveUpdate]] = [:]
	@State private var extraSummariesByUser: [User.ID: CareerSummary] = [:]
	@State private var extraAccountNames: [User.ID: String] = [:]
	@State private var actOptions: [ActWrappedActOption] = []
	@State private var selectedActID: Act.ID?
	@State private var report: ActWrappedReport?
	@State private var isLoading = true
	@State private var isSyncingMissing = false
	@State private var currentSlide = 0
	@State private var tone: ActWrappedTone = .hype
	@State private var isMergedAccounts = false
	@State private var isShowingShareSheet = false
	@State private var shareKind: ActWrappedShareKind = .fullPoster
	@State private var rebuildTask: Task<Void, Never>?

	private let slideTitles = [
		String(localized: "Overview"),
		String(localized: "Rhythm"),
		String(localized: "Mechanics"),
		String(localized: "Agents"),
		String(localized: "Heatmap"),
		String(localized: "Clutch & Eco"),
		String(localized: "Season"),
		String(localized: "Social"),
		String(localized: "Legacy"),
	]

	init(
		userID: User.ID,
		initialMatches: [CompetitiveUpdate]? = nil,
		initialDetailsByID: [Match.ID: MatchDetails]? = nil
	) {
		self.userID = userID
		self.initialMatches = initialMatches
		self.initialDetailsByID = initialDetailsByID
		self._user = .init(id: userID)
		self._identity = .init(id: userID)
		self._summary = .init(id: userID)
		self._matchList = .init(id: userID)
		if let initialDetailsByID {
			self._detailsByID = State(initialValue: initialDetailsByID)
		}
	}

	private var activeMatches: [CompetitiveUpdate] {
		let liveMatches = matchList?.matches ?? []
		return liveMatches.isEmpty ? (initialMatches ?? []) : liveMatches
	}

	var body: some View {
		ZStack {
			ambientBackground
				.ignoresSafeArea()

			Group {
				if isLoading && report == nil {
					ActWrappedStageSkeletonView(slideCount: slideTitles.count)
						.transition(.opacity)
				} else if let report {
					storyStage(report: report)
						.transition(.opacity)
				} else {
					emptyStateView
						.transition(.opacity)
				}
			}
			.skeletonCrossfade(value: report != nil || !isLoading)
		}
		.environment(\.colorScheme, .dark)
		.toolbarColorScheme(.dark, for: .navigationBar)
		.navigationTitle("Act Wrapped")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItemGroup(placement: .navigationBarTrailing) {
				toneToggleButton

				if accountManager.storedAccounts.count > 1 {
					mergeToggleButton
				}

				if !actOptions.isEmpty {
					actSelectorMenu
				}

				if report != nil {
					Button {
						shareKind = .fullPoster
						isShowingShareSheet = true
					} label: {
						Image(systemName: "square.and.arrow.up")
							.foregroundStyle(.tint)
					}
				}
			}
		}
		.sheet(isPresented: $isShowingShareSheet) {
			if let report {
				ActWrappedShareSheet(
					report: report,
					user: user,
					cardID: identity?.cardID,
					initialKind: shareKind,
					tone: tone
				)
			}
		}
		.withLocalData($user, id: userID)
		.withLocalData($identity, id: userID)
		.withLocalData($summary, id: userID, shouldAutoUpdate: true)
		.withLocalData($matchList, id: userID, shouldAutoUpdate: true)
		.task(id: "\(userID)|\(activeMatches.count)|\(seasons?.currentAct()?.id.description ?? "")|\(isMergedAccounts)") {
			await loadDiskAndBuild()
		}
		.onChange(of: selectedActID) { _ in
			rebuildTask?.cancel()
			rebuildTask = Task {
				await rebuildCurrentAct()
			}
		}
		.onDisappear {
			rebuildTask?.cancel()
			rebuildTask = nil
		}
	}

	private var toneToggleButton: some View {
		Button {
			withAnimation(.easeInOut(duration: Double(0.2))) {
				tone = (tone == .hype) ? .roast : .hype
			}
		} label: {
			Label(tone.label, systemImage: tone.icon)
				.font(.caption.weight(.bold))
				.foregroundStyle(tone == .hype ? Color.valorantGold : Color.valorantRed)
				.padding(.horizontal, 8)
				.padding(.vertical, 5)
				.background(Color.white.opacity(Double(0.11)), in: Capsule())
		}
		.buttonStyle(.plain)
	}

	private var mergeToggleButton: some View {
		Button {
			isMergedAccounts.toggle()
		} label: {
			Image(systemName: isMergedAccounts ? "person.2.fill" : "person.2")
				.font(.caption.weight(.bold))
				.foregroundStyle(isMergedAccounts ? Color.valorantGold : .white.opacity(Double(0.75)))
				.padding(6)
				.background(Color.white.opacity(Double(isMergedAccounts ? 0.18 : 0.1)), in: Circle())
		}
		.buttonStyle(.plain)
		.accessibilityLabel("Merge all accounts")
	}

	private var actSelectorMenu: some View {
		Menu {
			ForEach(actOptions) { option in
				Button {
					selectedActID = option.id
				} label: {
					HStack {
						Text("\(option.act.shortDisplayLabel) (\(option.totalCount))")
						if selectedActID == option.id {
							Image(systemName: "checkmark")
						}
					}
				}
			}
		} label: {
			HStack(spacing: 4) {
				Text(report?.actTitle ?? String(localized: "Act"))
					.font(.caption.weight(.bold))
				Image(systemName: "chevron.down")
					.font(.caption2.weight(.bold))
			}
			.foregroundStyle(.white)
			.padding(.horizontal, 9)
			.padding(.vertical, 5)
			.background(Color.white.opacity(Double(0.12)), in: Capsule())
		}
	}

	@ViewBuilder
	private func storyStage(report: ActWrappedReport) -> some View {
		VStack(spacing: 10) {
			storyProgressBar

			if !report.uncachedMatchIDs.isEmpty {
				ActWrappedSyncBanner(
					uncachedCount: report.uncachedMatchIDs.count,
					isSyncing: isSyncingMissing,
					onSync: { Task { await syncUncachedBatch() } }
				)
			}

			ZStack {
				currentSlideView(report: report)
					.id(currentSlide)
					.transition(.opacity)
			}
			.frame(maxWidth: .infinity, maxHeight: .infinity)
			.contentShape(Rectangle())
			.simultaneousGesture(
				DragGesture(minimumDistance: 24)
					.onEnded { value in
						let dx = value.translation.width
						let dy = value.translation.height
						guard abs(dx) > 55, abs(dx) > abs(dy) * 1.4 else { return }
						if dx < 0, currentSlide < slideTitles.count - 1 {
							withAnimation(.easeInOut(duration: Double(0.22))) {
								currentSlide += 1
							}
						} else if dx > 0, currentSlide > 0 {
							withAnimation(.easeInOut(duration: Double(0.22))) {
								currentSlide -= 1
							}
						}
					}
			)

			ActWrappedFooterControls(
				currentSlide: $currentSlide,
				slideTitles: slideTitles,
				onShare: {
					shareKind = .fullPoster
					isShowingShareSheet = true
				}
			)
		}
		.padding(.top, 8)
		.padding(.bottom, 10)
	}

	@ViewBuilder
	private func currentSlideView(report: ActWrappedReport) -> some View {
		switch currentSlide {
		case 0:
			ActWrappedOverviewSlide(report: report, user: user, identity: identity, tone: tone)
		case 1:
			ActWrappedChronotypeSlide(report: report, tone: tone)
		case 2:
			ActWrappedMechanicsSlide(report: report, tone: tone)
		case 3:
			ActWrappedAgentSlide(report: report, tone: tone)
		case 4:
			ActWrappedSpatialSlide(report: report, tone: tone)
		case 5:
			ActWrappedEconomySlide(report: report, tone: tone)
		case 6:
			ActWrappedNarrativeSlide(report: report, tone: tone)
		case 7:
			ActWrappedSocialSlide(report: report, tone: tone)
		case 8:
			ActWrappedLegacySlide(report: report, tone: tone) { kind in
				shareKind = kind
				isShowingShareSheet = true
			}
		default:
			ActWrappedOverviewSlide(report: report, user: user, identity: identity, tone: tone)
		}
	}

	private var storyProgressBar: some View {
		HStack(spacing: 4) {
			ForEach(0..<slideTitles.count, id: \.self) { index in
				Button {
					withAnimation(.easeInOut(duration: Double(0.24))) {
						currentSlide = index
					}
				} label: {
					Capsule()
						.fill(index <= currentSlide ? Color.white : Color.white.opacity(Double(0.22)))
						.frame(height: 3.5)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 4)
						.contentShape(Rectangle())
				}
				.buttonStyle(.plain)
			}
		}
		.padding(.horizontal, 18)
	}

	static var defaultAmbientBackground: LinearGradient {
		LinearGradient(
			colors: [Color(red: 0.28, green: 0.08, blue: 0.14), Color(red: 0.04, green: 0.05, blue: 0.08)],
			startPoint: .topLeading,
			endPoint: .bottomTrailing
		)
	}

	private var ambientBackground: some View {
		let topTint: Color = {
			switch currentSlide {
			case 0: return Color(red: 0.28, green: 0.08, blue: 0.14)
			case 1: return Color(red: 0.12, green: 0.14, blue: 0.30)
			case 2: return Color(red: 0.30, green: 0.10, blue: 0.08)
			case 3: return Color(red: 0.10, green: 0.18, blue: 0.32)
			case 4: return Color(red: 0.07, green: 0.24, blue: 0.20)
			case 5: return Color(red: 0.28, green: 0.20, blue: 0.07)
			case 6: return Color(red: 0.16, green: 0.12, blue: 0.28)
			case 7: return Color(red: 0.10, green: 0.22, blue: 0.24)
			default: return Color(red: 0.24, green: 0.08, blue: 0.18)
			}
		}()

		return LinearGradient(
			colors: [topTint, Color(red: 0.04, green: 0.05, blue: 0.08)],
			startPoint: .topLeading,
			endPoint: .bottomTrailing
		)
		.animation(.easeInOut(duration: Double(0.35)), value: currentSlide)
	}

	private var emptyStateView: some View {
		VStack(spacing: 10) {
			Image(systemName: "sparkles")
				.font(.largeTitle)
				.foregroundStyle(.tint)
			Text("No Act Data Yet")
				.font(.headline.weight(.bold))
				.foregroundStyle(.white)
			Text("Play matches or refresh your match history to unlock your Act Wrapped story.")
				.font(.subheadline)
				.foregroundStyle(.white.opacity(Double(0.7)))
				.multilineTextAlignment(.center)
		}
		.padding(28)
	}

	@MainActor
	private func loadDiskAndBuild() async {
		let targetIDs: [User.ID] = isMergedAccounts && !accountManager.storedAccounts.isEmpty
			? accountManager.storedAccounts
			: [userID]

		var matchesByU: [User.ID: [CompetitiveUpdate]] = [userID: activeMatches]
		var summariesByU: [User.ID: CareerSummary] = [:]
		if let summary { summariesByU[userID] = summary }
		var namesByU: [User.ID: String] = [userID: user?.gameName ?? String(localized: "Main")]

		var allMatchIDs = Set(activeMatches.map(\.id))
		for entry in AccoladesCacheStore.shared.cachedEntriesSnapshot(for: userID) {
			allMatchIDs.insert(entry.id)
		}

		for uid in targetIDs where uid != userID {
			if let ml = await LocalDataProvider.shared.matchListManager.loadFromDiskOnly(for: [uid]).first {
				matchesByU[uid] = ml.matches
				allMatchIDs.formUnion(ml.matches.map(\.id))
			}
			for entry in AccoladesCacheStore.shared.cachedEntriesSnapshot(for: uid) {
				allMatchIDs.insert(entry.id)
			}
			if let sum = await LocalDataProvider.shared.careerSummaryManager.loadFromDiskOnly(for: [uid]).first {
				summariesByU[uid] = sum
			}
			if let loadedUser = await LocalDataProvider.shared.userManager.loadFromDiskOnly(for: [uid]).first {
				namesByU[uid] = loadedUser.gameName
			}
		}

		guard !Task.isCancelled else { return }
		extraMatchesByUser = matchesByU
		extraSummariesByUser = summariesByU
		extraAccountNames = namesByU

		var workingMap = detailsByID
		let missingIDs = allMatchIDs.filter { workingMap[$0] == nil }
		if !missingIDs.isEmpty {
			let loaded = await LocalDataProvider.shared.matchDetailsManager.loadFromDiskOnly(for: Array(missingIDs))
			for match in loaded {
				workingMap[match.id] = match
			}
		}
		guard !Task.isCancelled else { return }
		detailsByID = workingMap

		let mergedMatches = ActWrappedBuilder.deduplicatedMatches(from: matchesByU)
		let summariesSnapshot = Array(summariesByU.values)
		let seasonsSnapshot = seasons
		let computedOptions = await Task.detached(priority: .userInitiated) {
			ActWrappedBuilder.availableActs(
				matches: mergedMatches,
				detailsByID: workingMap,
				summaries: summariesSnapshot,
				seasons: seasonsSnapshot
			)
		}.value
		guard !Task.isCancelled else { return }
		actOptions = computedOptions

		if selectedActID == nil || !computedOptions.contains(where: { $0.id == selectedActID }) {
			let bestOption = computedOptions.first(where: { $0.cachedCount > 0 }) ?? computedOptions.first
			selectedActID = bestOption?.id
		}
		await rebuildCurrentAct()
		isLoading = false
	}

	@MainActor
	private func rebuildCurrentAct() async {
		let resolvedAct = selectedActID.flatMap { seasons?.act($0) } ?? seasons?.currentAct()
		let targetIDs: Set<User.ID> = Set(
			isMergedAccounts && !accountManager.storedAccounts.isEmpty
				? accountManager.storedAccounts
				: [userID]
		)

		let storeSummary = buildStoreSummary(targetIDs: targetIDs, act: resolvedAct)
		let goal = backupStores?.seasonGoalStore.goals.first { g in
			(g.accountID == nil || g.accountID == userID)
				&& (g.actID == nil || g.actID == resolvedAct?.id)
		}

		let assetsSnapshot = assets
		var calloutsByMap: [MapID: [ActWrappedMapCalloutRef]] = [:]
		var mapNames: [MapID: String] = [:]
		if let maps = assetsSnapshot?.maps {
			for (mID, info) in maps {
				mapNames[mID] = info.displayName
				if let callouts = info.callouts {
					calloutsByMap[mID] = callouts.map {
						ActWrappedMapCalloutRef(name: $0.fullName, normalizedPoint: info.convert($0.point))
					}
				}
			}
		}

		var vandalID: Weapon.ID?
		var phantomID: Weapon.ID?
		var sidearmIDs: Set<Weapon.ID> = []
		var weaponNames: [Weapon.ID: String] = [:]
		if let weapons = assetsSnapshot?.weapons {
			for (wID, wInfo) in weapons {
				weaponNames[wID] = wInfo.displayName
				if wInfo.displayName.caseInsensitiveCompare("Vandal") == .orderedSame {
					vandalID = wID
				} else if wInfo.displayName.caseInsensitiveCompare("Phantom") == .orderedSame {
					phantomID = wID
				}
				if wInfo.category == .sidearm {
					sidearmIDs.insert(wID)
				}
			}
		}

		var agentNames: [Agent.ID: String] = [:]
		if let agents = assetsSnapshot?.agents {
			for (aID, aInfo) in agents {
				agentNames[aID] = aInfo.displayName
			}
		}

		let mapsDict = assetsSnapshot?.maps ?? [:]
		let converter: @Sendable (MapID, Position) -> CGPoint? = { mapID, pos in
			mapsDict[mapID]?.convert(CGPoint(x: pos.x, y: pos.y))
		}

		let matchesSnapshot = extraMatchesByUser.isEmpty ? [userID: activeMatches] : extraMatchesByUser
		var summariesSnapshot = extraSummariesByUser
		if summariesSnapshot[userID] == nil, let summary {
			summariesSnapshot[userID] = summary
		}
		var namesSnapshot = extraAccountNames
		if namesSnapshot[userID] == nil {
			namesSnapshot[userID] = user?.gameName ?? String(localized: "Main")
		}

		let resolvedNames = await resolveParticipantNames()
		let reconStats = await buildReconStats(yourMatchCount: detailsByID.count)

		let input = ActWrappedBuildInput(
			primaryUserID: userID,
			targetUserIDs: targetIDs,
			accountNames: namesSnapshot,
			act: resolvedAct,
			matchesByUser: matchesSnapshot,
			detailsByID: detailsByID,
			summariesByUser: summariesSnapshot,
			seasons: seasons,
			storeSummary: storeSummary,
			reconStats: reconStats,
			seasonGoal: goal,
			resolvedPlayerNames: resolvedNames,
			mapCalloutsByMap: calloutsByMap,
			normalizedConverter: converter,
			vandalID: vandalID,
			phantomID: phantomID,
			sidearmIDs: sidearmIDs,
			weaponNames: weaponNames,
			agentNames: agentNames,
			mapNames: mapNames,
			isMergedAccounts: isMergedAccounts && targetIDs.count > 1
		)

		let built = await Task.detached(priority: .userInitiated) {
			ActWrappedBuilder.build(input)
		}.value
		guard !Task.isCancelled else { return }
		report = built
	}

	@MainActor
	private func resolveParticipantNames() async -> [User.ID: String] {
		var resolved: [User.ID: String] = extraAccountNames
		for (uid, records) in UsernameHistoryStore.shared.recordsByPlayer {
			if let latest = records.last, !latest.gameName.isEmpty {
				resolved[uid] = latest.gameName
			}
		}
		var unresolvedIDs: Set<User.ID> = []
		for match in detailsByID.values {
			for player in match.players {
				if !player.gameName.isEmpty {
					resolved[player.id] = player.gameName
				} else if resolved[player.id] == nil {
					unresolvedIDs.insert(player.id)
				}
			}
		}
		if !unresolvedIDs.isEmpty {
			let diskUsers = await LocalDataProvider.shared.userManager.loadFromDiskOnly(for: Array(unresolvedIDs))
			for diskUser in diskUsers where !diskUser.gameName.isEmpty {
				resolved[diskUser.id] = diskUser.gameName
			}
		}
		return resolved
	}

	@MainActor
	private func buildReconStats(yourMatchCount: Int) async -> ActWrappedReconStats {
		let totalShops = shopHistoryStore?.days.count ?? 0
		let totalNM = shopHistoryStore?.days.count { !($0.nightMarketLevelIDs ?? []).isEmpty } ?? 0
		let historyProfiles = UsernameHistoryStore.shared.recordsByPlayer.count
		let wishlistCount = wishlistManager?.entries.count ?? 0
		let accountsCount = max(1, accountManager.storedAccounts.count)

		let matchFolder = LocalDataProvider.shared.matchDetailsManager.folderURL
		let userFolder = LocalDataProvider.shared.userManager.folderURL
		let diskCounts = await Task.detached(priority: .utility) {
			let fm = FileManager.default
			let matchFiles = (try? fm.contentsOfDirectory(atPath: matchFolder.path).count) ?? 0
			let userFiles = (try? fm.contentsOfDirectory(atPath: userFolder.path).count) ?? 0
			return (matchFiles, userFiles)
		}.value

		return ActWrappedReconStats(
			totalShopsRecorded: totalShops,
			totalNightMarketsRecorded: totalNM,
			profilesVisitedCount: max(historyProfiles, diskCounts.1),
			yourCachedMatchesCount: yourMatchCount,
			globalCachedMatchesCount: max(yourMatchCount, diskCounts.0),
			wishlistItemsCount: wishlistCount,
			linkedAccountsCount: accountsCount
		)
	}

	@MainActor
	private func buildStoreSummary(targetIDs: Set<User.ID>, act: Act?) -> ActWrappedStoreSummary {
		guard let store = shopHistoryStore else {
			return ActWrappedStoreSummary(
				dailyShopsChecked: 0,
				nightMarketsChecked: 0,
				bundlesSeenCount: 0,
				wishlistHitsCount: 0,
				topWishlistedSeenName: nil,
				topWishlistedSeenCount: 0
			)
		}
		let days = store.days.filter { day in
			guard targetIDs.contains(day.accountID) else { return false }
			if let act { return act.timeSpan.contains(day.date) }
			return true
		}
		let nmCount = days.count { !($0.nightMarketLevelIDs ?? []).isEmpty }
		let bundleCount = days.reduce(0) { $0 + ($1.bundles?.count ?? 0) }

		var wishlistHits = 0
		var wishCounts: [String: Int] = [:]
		if let wishlist = wishlistManager, let assets {
			let wishSkinIDs = Set(wishlist.entries.filter { $0.kind == .skin }.map(\.skinID))
			if !wishSkinIDs.isEmpty {
				for day in days {
					for levelID in day.offerSkinLevelIDs {
						if let resolved = assets.resolveSkin(levelID), wishSkinIDs.contains(resolved.skin.id) {
							wishlistHits += 1
							wishCounts[resolved.skin.displayName, default: 0] += 1
						}
					}
				}
			}
		}
		let topWish = wishCounts.max { $0.value < $1.value }
		return ActWrappedStoreSummary(
			dailyShopsChecked: days.count,
			nightMarketsChecked: nmCount,
			bundlesSeenCount: bundleCount,
			wishlistHitsCount: wishlistHits,
			topWishlistedSeenName: topWish?.key,
			topWishlistedSeenCount: topWish?.value ?? 0
		)
	}

	@MainActor
	private func syncUncachedBatch() async {
		guard !isSyncingMissing, let uncached = report?.uncachedMatchIDs, !uncached.isEmpty else { return }
		isSyncingMissing = true
		defer { isSyncingMissing = false }
		let batch = Array(uncached.prefix(20))
		await load { client in
			try await client.fetchMatchDetails(for: batch)
		}
		await loadDiskAndBuild()
	}
}

private struct ActWrappedSyncBanner: View {
	let uncachedCount: Int
	let isSyncing: Bool
	let onSync: () -> Void

	var body: some View {
		HStack(spacing: 8) {
			Image(systemName: "arrow.down.circle.fill")
				.font(.caption.weight(.bold))
				.foregroundStyle(.tint)
			Text("\(uncachedCount) matches uncached for full stats")
				.font(.caption2.weight(.semibold))
				.foregroundStyle(.white.opacity(Double(0.85)))
			Spacer()
			Button(action: onSync) {
				if isSyncing {
					ProgressView()
						.controlSize(.mini)
						.tint(.white)
				} else {
					Text("Sync \(min(uncachedCount, 20))")
						.font(.caption2.weight(.bold))
						.foregroundStyle(.white)
						.padding(.horizontal, 9)
						.padding(.vertical, 4)
						.background(.tint, in: Capsule())
				}
			}
			.buttonStyle(.plain)
			.disabled(isSyncing)
		}
		.padding(.horizontal, 12)
		.padding(.vertical, 7)
		.background(Color.white.opacity(Double(0.08)), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
		.padding(.horizontal, 18)
	}
}

private struct ActWrappedFooterControls: View {
	@Binding var currentSlide: Int
	let slideTitles: [String]
	let onShare: () -> Void

	var body: some View {
		let safeIndex = min(max(0, currentSlide), max(0, slideTitles.count - 1))
		HStack {
			Button {
				withAnimation(.easeInOut(duration: Double(0.24))) {
					currentSlide = max(0, currentSlide - 1)
				}
			} label: {
				Label("Back", systemImage: "chevron.left")
					.font(.caption.weight(.bold))
					.foregroundStyle(currentSlide > 0 ? .white : .white.opacity(Double(0.25)))
					.padding(.horizontal, 12)
					.padding(.vertical, 7)
					.background(Color.white.opacity(Double(0.08)), in: Capsule())
			}
			.buttonStyle(.plain)
			.disabled(currentSlide == 0)

			Spacer()

			if !slideTitles.isEmpty {
				Text("\(slideTitles[safeIndex]) · \(safeIndex + 1)/\(slideTitles.count)")
					.font(.caption.weight(.bold).monospacedDigit())
					.foregroundStyle(.white.opacity(Double(0.65)))
			}

			Spacer()

			if currentSlide < slideTitles.count - 1 {
				Button {
					withAnimation(.easeInOut(duration: Double(0.24))) {
						currentSlide = min(slideTitles.count - 1, currentSlide + 1)
					}
				} label: {
					HStack(spacing: 4) {
						Text("Next")
						Image(systemName: "chevron.right")
					}
					.font(.caption.weight(.bold))
					.foregroundStyle(.white)
					.padding(.horizontal, 14)
					.padding(.vertical, 7)
					.background(.tint, in: Capsule())
				}
				.buttonStyle(.plain)
			} else {
				Button(action: onShare) {
					Label("Share", systemImage: "square.and.arrow.up")
						.font(.caption.weight(.bold))
						.foregroundStyle(.white)
						.padding(.horizontal, 14)
						.padding(.vertical, 7)
						.background(.tint, in: Capsule())
				}
				.buttonStyle(.plain)
			}
		}
		.padding(.horizontal, 18)
	}
}

private struct ActWrappedStageSkeletonView: View {
	var slideCount: Int = 9
	
	var body: some View {
		VStack(spacing: 10) {
			HStack(spacing: 4) {
				ForEach(0..<slideCount, id: \.self) { index in
					Capsule()
						.fill(index == 0 ? Color.white : Color.white.opacity(Double(0.22)))
						.frame(height: 3.5)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 4)
				}
			}
			.padding(.horizontal, 18)
			
			ScrollView(showsIndicators: false) {
				VStack(alignment: .leading, spacing: 16) {
					ZStack(alignment: .bottomLeading) {
						Color.white.opacity(Double(0.06))
							.frame(height: 120)
							.overlay {
								LinearGradient(
									colors: [.black.opacity(Double(0.15)), .black.opacity(Double(0.88))],
									startPoint: .top,
									endPoint: .bottom
								)
							}
						
						VStack(alignment: .leading, spacing: 3) {
							Text("V25 — ACT I")
								.font(.system(size: 11, weight: .black))
								.tracking(1.3)
								.foregroundStyle(.tint)
							Text("PlayerName#TAG")
								.font(.title3.weight(.black))
								.foregroundStyle(.white)
							Text("V25")
								.font(.caption.weight(.semibold))
								.foregroundStyle(.white.opacity(Double(0.68)))
						}
						.padding(14)
					}
					.clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
					.overlay {
						RoundedRectangle(cornerRadius: 18, style: .continuous)
							.strokeBorder(.white.opacity(Double(0.14)), lineWidth: 1)
					}
					
					VStack(alignment: .leading, spacing: 4) {
						wrappedSectionLabel("Time in Action")
						
						HStack(alignment: .firstTextBaseline, spacing: 8) {
							Text("0.0")
								.font(.system(size: 56, weight: .black, design: .rounded))
								.monospacedDigit()
								.foregroundStyle(.white)
							Text("HOURS")
								.font(.title3.weight(.black))
								.foregroundStyle(.white.opacity(Double(0.6)))
						}
						
						Text("Across 0 matches and 0 rounds played.")
							.font(.subheadline)
							.foregroundStyle(.white.opacity(Double(0.74)))
					}
					
					HStack(spacing: 10) {
						wrappedStatChip(title: "RECORD", value: "0W–0L", tint: .white)
						wrappedStatChip(title: "WIN RATE", value: "0.0%", tint: Color.valorantRed)
						wrappedStatChip(title: "K/D", value: "0.00", tint: .white)
					}
					
					wrappedCard {
						HStack(spacing: 12) {
							Image(systemName: "shield.lefthalf.filled")
								.font(.title2.weight(.bold))
								.foregroundStyle(.tint)
								.frame(width: 46, height: 46)
								.background(Color.accentColor.opacity(Double(0.18)), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
							
							VStack(alignment: .leading, spacing: 3) {
								Text("YOUR ACT PERSONA")
									.font(.system(size: 10, weight: .black))
									.tracking(1.1)
									.foregroundStyle(.tint)
								Text("Tactical Grinder")
									.font(.headline.weight(.bold))
									.foregroundStyle(.white)
								Text("0 rounds battled across the Act.")
									.font(.caption)
									.foregroundStyle(.white.opacity(Double(0.76)))
									.fixedSize(horizontal: false, vertical: true)
							}
						}
					}
				}
				.padding(.horizontal, 20)
				.padding(.vertical, 12)
				.redacted(reason: .placeholder)
			}
			
			HStack {
				Label("Back", systemImage: "chevron.left")
					.font(.caption.weight(.bold))
					.foregroundStyle(.white.opacity(Double(0.25)))
					.padding(.horizontal, 12)
					.padding(.vertical, 7)
					.background(Color.white.opacity(Double(0.08)), in: Capsule())
				
				Spacer()
				
				Text("Overview · 1/\(slideCount)")
					.font(.caption.weight(.bold).monospacedDigit())
					.foregroundStyle(.white.opacity(Double(0.65)))
				
				Spacer()
				
				HStack(spacing: 4) {
					Text("Next")
					Image(systemName: "chevron.right")
				}
				.font(.caption.weight(.bold))
				.foregroundStyle(.white)
				.padding(.horizontal, 14)
				.padding(.vertical, 7)
				.background(.tint, in: Capsule())
			}
			.padding(.horizontal, 18)
			.redacted(reason: .placeholder)
		}
		.padding(.top, 8)
		.padding(.bottom, 10)
		.accessibilityLabel("Loading Act Wrapped")
	}
}

struct HubActWrappedLoaderView: View {
	let userID: User.ID

	@LocalData var matchList: MatchList?

	init(userID: User.ID) {
		self.userID = userID
		self._matchList = .init(id: userID)
	}

	var body: some View {
		Group {
			if let matchList {
				ActWrappedView(userID: userID, initialMatches: matchList.matches)
					.transition(.opacity)
			} else {
				ZStack {
					ActWrappedView.defaultAmbientBackground.ignoresSafeArea()
					ActWrappedStageSkeletonView()
				}
				.environment(\.colorScheme, .dark)
				.toolbarColorScheme(.dark, for: .navigationBar)
				.navigationTitle("Act Wrapped")
				.navigationBarTitleDisplayMode(.inline)
				.transition(.opacity)
			}
		}
		.skeletonCrossfade(value: matchList != nil)
		.withLocalData($matchList, id: userID, shouldAutoUpdate: true)
	}
}
