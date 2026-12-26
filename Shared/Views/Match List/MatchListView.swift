import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI
import HandyOperators
import UserDefault

struct MatchListView: View {
	let userID: User.ID
	var isRootCareerTab: Bool = false
	var isInitialTab: Bool = false
	
	@LocalData var user: User?
	@LocalData var matchList: MatchList?
	@LocalData var summary: CareerSummary?
	@LocalData var identity: Player.Identity?
	
	init(
		userID: User.ID,
		isRootCareerTab: Bool = false,
		isInitialTab: Bool = false
	) {
		self.userID = userID
		self.isRootCareerTab = isRootCareerTab
		self.isInitialTab = isInitialTab
		let snapshot = StartupPreloadCache.shared.takeCareer(for: userID)
			?? (isInitialTab ? CareerStartupSnapshot.loadSync(for: userID) : nil)
		self._user = LocalData(id: userID, fallback: snapshot?.user)
		self._matchList = LocalData(id: userID, fallback: snapshot?.matchList)
		self._summary = LocalData(id: userID, fallback: snapshot?.summary)
		self._identity = LocalData(id: userID, fallback: snapshot?.identity)
	}
	
	#if DEBUG
	init(
		userID: User.ID,
		user: LocalData<User>,
		matchList: LocalData<MatchList>,
		summary: LocalData<CareerSummary>,
		identity: LocalData<Player.Identity>
	) {
		self.userID = userID
		self.isRootCareerTab = false
		self.isInitialTab = false
		self._user = user
		self._matchList = matchList
		self._summary = summary
		self._identity = identity
	}
	#endif
	@AppStorage(AppSettings.PrivacyKeys.streamerMode) private var streamerMode = false
	@State var isEditingFilter = false
	@State private var agentMastery: AgentMastery? = nil
	@State private var showingProfileShare = false
	@State private var masteryFetchTick = 0
	@State private var matchCacheTick = 0
	@State private var cachedDetailsSnapshot: [MatchDetails] = []
	@State private var computedMastery: [AgentMasterySummary] = []
	@State private var computedLatestSession: SessionRecapBuilder.LatestSessionPreview? = nil
	@State private var computedGoalTrajectory: SeasonGoalTrajectory? = nil
	@State private var computedMapRatings: [MapRatingReport] = []
	@State private var lastComputedKey: CareerComputeKey? = nil
	@State private var lastSyncedAccoladesKey: AccoladesSyncKey? = nil
	@State private var lastMasteryFetchDate: Date? = nil
	@State private var deepLinkedPlayerID: User.ID? = nil
	@State private var deepLinkedMatchID: Match.ID? = nil
	@State private var isShowingSessionRecapDeepLink = false
	@State private var showingHeadToHeadPicker = false
	@State private var comparingOpponentID: User.ID? = nil
	@ObservedObject private var filterStore = MatchListFilterStore.shared
	@State private var analyticsPrewarmTask: Task<Void, Never>?
	
	private struct AccoladesSyncKey: Equatable {
		var userID: User.ID
		var matchIDs: [Match.ID]
	}
	
	@AppStorage("MatchList.isCompact")
	private var isCompactListStyle = false
	@AppStorage("UserLabel.canCopy")
	private var canCopyName = true
	
	@Environment(\.valorantLoad) private var load
	@Environment(\.shouldAnonymize) private var shouldAnonymize
	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	@Environment(\.progressTimelineStoreRef) private var progressTimelineStore
	@Environment(\.accountManagerRef) private var accountManager
	@EnvironmentObject private var goalStore: SeasonGoalStore
	
	private var shownMatches: [CompetitiveUpdate] {
		matchList?.matches ?? []
	}
	
	private var currentSeasonProgressKey: String {
		guard let currentAct = seasons?.currentAct(),
			  let info = summary?.competitiveInfo?.inSeason(currentAct.id) else {
			return ""
		}
		return "\(info.competitiveTier)-\(info.adjustedRankedRating)-\(info.leaderboardRank)"
	}
	
	private struct CareerComputeKey: Equatable {
		var userID: User.ID
		var matchIDs: [Match.ID]
		var totalMatchCount: Int
		var cacheTick: Int
		var masteryTick: Int
		var currentActID: Act.ID?
		var summarySeasonCount: Int
		var summaryLatestID: Match.ID?
		var activeGoal: SeasonGoal?
		var assetsVersion: AssetVersion?
	}
	
	private struct SnapshotSaveKey: Equatable {
		var userID: User.ID
		var gameName: String?
		var tagLine: String?
		var cardID: PlayerCard.ID?
		var titleID: PlayerTitle.ID?
		var accountLevel: Int?
		var summaryLatestID: Match.ID?
		var summarySeasonCount: Int
		var firstMatchID: Match.ID?
		var matchCount: Int
	}
	
	private var snapshotSaveKey: SnapshotSaveKey {
		SnapshotSaveKey(
			userID: userID,
			gameName: user?.gameName,
			tagLine: user?.tagLine,
			cardID: identity?.cardID,
			titleID: identity?.titleID,
			accountLevel: identity?.accountLevel,
			summaryLatestID: summary?.latestUpdate?.id,
			summarySeasonCount: summary?.competitiveInfo?.bySeason?.count ?? 0,
			firstMatchID: matchList?.matches.first?.id,
			matchCount: matchList?.matches.count ?? 0
		)
	}
	
	var body: some View {
		let currentAct = seasons?.currentAct()
		let prevAct = assets?.seasons.actBefore(currentAct)
		let activeGoal: SeasonGoal? = {
			guard userID == accountManager?.activeAccount?.id else { return nil }
			let goal = goalStore.goal(for: userID, actID: currentAct?.id)
			return (goal?.showsOnProfile == true) ? goal : nil
		}()
		let computeKey = CareerComputeKey(
			userID: userID,
			matchIDs: shownMatches.prefix(40).map(\.id),
			totalMatchCount: shownMatches.count,
			cacheTick: matchCacheTick,
			masteryTick: masteryFetchTick,
			currentActID: currentAct?.id,
			summarySeasonCount: summary?.competitiveInfo?.bySeason?.count ?? 0,
			summaryLatestID: summary?.latestUpdate?.id,
			activeGoal: activeGoal,
			assetsVersion: assets?.version
		)
		
		ScrollView {
			VStack(spacing: 12) {
				VStack(spacing: 14) {
					if user == nil && summary == nil && identity == nil {
						CareerHeroSkeletonView()
							.transition(.opacity)
					} else {
						CareerEditorialHeroView(
							user: user,
							identity: identity,
							summary: summary,
							currentAct: currentAct,
							canCopyName: canCopyName,
							isAnonymized: shouldAnonymize(userID)
						)
						.transition(.opacity)
					}
					
					if let activeGoal, let trajectory = computedGoalTrajectory {
						SeasonGoalProgressModule(goal: activeGoal, trajectory: trajectory, currentAct: currentAct)
					}
					
					if user == nil && summary == nil && matchList == nil {
						CareerBentoRailSkeletonView()
							.transition(.opacity)
					} else {
						CareerBentoInsightRailView(
							userID: userID,
							user: user,
							matchList: matchList,
							summary: summary,
							currentAct: currentAct,
							isRootCareerTab: isRootCareerTab,
							isOwnAccount: userID == accountManager?.activeAccount?.id,
							accountCount: accountManager?.allKnownAccountIDs.count ?? 0,
							shownMatches: shownMatches,
							cachedDetailsSnapshot: cachedDetailsSnapshot,
							computedMastery: computedMastery,
							computedLatestSession: computedLatestSession,
							computedMapRatings: computedMapRatings
						)
						.transition(.opacity)
					}
				}
				.padding(.bottom, 4)
				.skeletonCrossfade(
					value: ((user != nil || summary != nil || identity != nil) ? 1 : 0)
						| ((user != nil || summary != nil || matchList != nil) ? 2 : 0)
				)
				
				HStack(spacing: 8) {
					ReconSectionHeader("Match History") {
						HStack(spacing: 6) {
							if filterStore.filter.isActive {
								Button {
									isEditingFilter = true
								} label: {
									Label(
										String(localized: "Filtered", comment: "Match List: active filter pill"),
										systemImage: "line.3.horizontal.decrease"
									)
									.font(.caption.weight(.semibold))
									.foregroundStyle(.tint)
									.padding(.horizontal, 8)
									.padding(.vertical, 3)
									.background { Capsule().fill(.tint).opacity(Double(0.12)) }
								}
								.buttonStyle(.plain)
								.accessibilityLabel(String(localized: "Edit Filter", comment: "Match List: accessibility label"))
							} else {
								Button {
									isEditingFilter = true
								} label: {
									Image(systemName: "line.3.horizontal.decrease.circle")
										.font(.subheadline.weight(.semibold))
										.foregroundStyle(.secondary)
										.frame(width: 28, height: 28)
										.contentShape(Rectangle())
								}
								.buttonStyle(.plain)
								.accessibilityLabel(String(localized: "Edit Filter", comment: "Match List: accessibility label"))
							}
							
							Button {
								withAnimation(.easeInOut(duration: Double(0.2))) {
									isCompactListStyle.toggle()
								}
							} label: {
								Image(systemName: isCompactListStyle ? "rectangle.grid.1x2" : "list.bullet")
									.font(.subheadline.weight(.semibold))
									.foregroundStyle(.secondary)
									.frame(width: 28, height: 28)
									.contentShape(Rectangle())
							}
							.buttonStyle(.plain)
							.accessibilityLabel(
								isCompactListStyle
									? String(localized: "Use Detailed Match Cards", comment: "Match List: compact mode toggle")
									: String(localized: "Use Compact Match Cards", comment: "Match List: compact mode toggle")
							)
						}
					}
				}
				.padding(.top, 2)
				
				LazyVStack(spacing: isCompactListStyle ? 6 : 12) {
					Group {
					if matchList != nil {
						if shownMatches.isEmpty {
							VStack(spacing: 8) {
								Image(systemName: "sportscourt")
									.font(.title2)
									.foregroundStyle(.secondary)
								Text("No Matches Recorded", comment: "Match List: empty matches title")
									.font(.subheadline.weight(.semibold))
								Text("Play a match or pull down to refresh.", comment: "Match List: empty matches subtitle")
									.font(.caption)
									.foregroundStyle(.secondary)
							}
							.frame(maxWidth: .infinity)
							.padding(.vertical, 24)
							.padding(.horizontal, 16)
							.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
							.cardStroke(AppRadius.card, colorScheme: colorScheme)
							.transition(.opacity)
						} else {
							ForEach(shownMatches) { match in
								MatchCell(
									match: match,
									userID: userID,
									filter: filterStore.filter,
									inList: false,
									isCompact: isCompactListStyle
								)
							}
							.transition(.opacity)
						}
					} else {
						ForEach(0..<4, id: \.self) { _ in
							MatchCellSkeletonView(isCompact: isCompactListStyle)
						}
						.transition(.opacity)
					}
				}
				.animation(reduceMotion ? nil : .easeOut(duration: Double(0.18)), value: matchList != nil)
				
				if matchList?.canLoadOlderMatches == true {
					AsyncButton {
						await updateMatchList(update: ValorantClient.loadOlderMatches)
					} label: {
						Label(
							String(localized: "Load Older Matches", comment: "Match List"),
							systemImage: "ellipsis"
						)
						.font(.subheadline.weight(.medium))
						.frame(maxWidth: .infinity)
						.padding(.vertical, 12)
						.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
						.cardStroke(AppRadius.card, colorScheme: colorScheme)
					}
					.buttonStyle(.tactileRow)
				}
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.background {
			if isRootCareerTab {
				Color.clear
					.navigationDestination(
						isPresented: Binding(
							get: { deepLinkedPlayerID != nil },
							set: { if !$0 { deepLinkedPlayerID = nil } }
						)
					) {
						if let deepLinkedPlayerID {
							MatchListView(userID: deepLinkedPlayerID)
						}
					}
				
				TransparentNavigationLink(
					isActive: Binding(
						get: { deepLinkedMatchID != nil },
						set: { if !$0 { deepLinkedMatchID = nil } }
					)
				) {
					if let deepLinkedMatchID {
						MatchDetailsContainer(matchID: deepLinkedMatchID, userID: userID)
					}
				} label: {
					EmptyView()
				}
				
				TransparentNavigationLink(isActive: $isShowingSessionRecapDeepLink) {
					HubSessionRecapLoaderView(userID: userID)
				} label: {
					EmptyView()
				}
			}
		}
		.deepLinkHandler { link in
			guard isRootCareerTab, case .widget(let widgetLink) = link else { return }
			switch widgetLink.destination {
			case .career(let targetID):
				guard targetID != userID else { return }
				deepLinkedPlayerID = targetID
			case .lastMatch(let matchID, _):
				if let resolved = matchID
					?? matchList?.matches.first(where: { !$0.isDodge })?.id
					?? matchList?.matches.first?.id {
					deepLinkedMatchID = resolved
				}
			case .sessionRecap:
				isShowingSessionRecapDeepLink = true
			default:
				break
			}
		}
		.toolbar {
			if isRootCareerTab {
				ToolbarItem(placement: .navigationBarLeading) {
					NavigationLink {
						BookmarkListView(userID: userID)
					} label: {
						Label(
							String(localized: "Players", comment: "Career Tab: open player directory & bookmarks"),
							systemImage: "person.2.fill"
						)
					}
				}
			}
			
			ToolbarItemGroup(placement: .navigationBarTrailing) {
				if !shouldAnonymize(userID) {
					BookmarkToolbarButton(userID: userID)
				}
				
				if let myID = accountManager?.activeAccount?.id {
					Button {
						if userID == myID {
							showingHeadToHeadPicker = true
						} else {
							comparingOpponentID = userID
						}
					} label: {
						Label(
							String(localized: "Compare Head-to-Head", comment: "Career: compare stats with another player"),
							systemImage: "arrow.left.arrow.right"
						)
					}
				}
				
				Button {
					showingProfileShare = true
				} label: {
					Label(
						String(localized: "Share Profile", comment: "Match List: accessibility label"),
						systemImage: "square.and.arrow.up"
					)
				}
			}
		}
		.sheet(isPresented: $showingHeadToHeadPicker) {
			if let myID = accountManager?.activeAccount?.id {
				HeadToHeadPickerSheet(myUserID: myID) { opponentID in
					comparingOpponentID = opponentID
				}
			}
		}
		.navigationDestination(
			isPresented: Binding(
				get: { comparingOpponentID != nil },
				set: { if !$0 { comparingOpponentID = nil } }
			)
		) {
			if let myID = accountManager?.activeAccount?.id, let opponentID = comparingOpponentID {
				HeadToHeadView(myUserID: myID, opponentUserID: opponentID)
			}
		}
		.refreshable { await refresh() }
		.sheet(isPresented: $isEditingFilter) {
			MatchListFilterEditor(filter: $filterStore.filter)
		}
		.sheet(isPresented: $showingProfileShare) {
			ShareProfileCardSheet(
				user: user,
				cardID: identity?.cardID,
				titleID: identity?.titleID,
				accountLevel: identity?.accountLevel ?? 0,
				summary: summary,
				isOwnAccount: userID == accountManager?.activeAccount?.id
			)
		}
		.withLocalData($user, id: userID, shouldAutoUpdate: true)
		.withLocalData($matchList, id: userID, shouldAutoUpdate: true)
		.withLocalData($summary, id: userID, shouldAutoUpdate: true)
		.withLocalData($identity, id: userID, shouldAutoUpdate: true)
		.task(id: userID) {
			guard !isInitialTab,
				  user == nil && summary == nil && identity == nil && matchList == nil else {
				return
			}
			guard let snapshot = await CareerStartupSnapshot.loadAsync(for: userID),
				  !Task.isCancelled else {
				return
			}
			_user.seedIfNil(snapshot.user)
			_identity.seedIfNil(snapshot.identity)
			_summary.seedIfNil(snapshot.summary)
			_matchList.seedIfNil(snapshot.matchList)
		}
		.task(id: snapshotSaveKey) {
			guard isRootCareerTab,
				  userID == accountManager?.activeAccount?.id,
				  user != nil || identity != nil || summary != nil || matchList != nil else {
				return
			}
			try? await Task.sleep(nanoseconds: 300_000_000)
			guard !Task.isCancelled,
				  userID == accountManager?.activeAccount?.id else {
				return
			}
			CareerStartupSnapshot.save(
				CareerStartupSnapshot(
					userID: userID,
					user: user,
					identity: identity,
					summary: summary,
					matchList: matchList
				)
			)
		}
		.valorantLoadTask(id: userID) { client in
			if let lastMasteryFetchDate, Date.now.timeIntervalSince(lastMasteryFetchDate) < 300 {
				return
			}
			await refreshAgentMastery(using: client)
		}
		.onReceive(
			LocalDataProvider.shared.matchDetailsManager.changePublisher
				.debounce(for: .milliseconds(250), scheduler: RunLoop.main)
		) { _ in
			let topIDs = shownMatches.prefix(40).map(\.id)
			let existingIDs = Set(cachedDetailsSnapshot.map(\.id))
			let manager = LocalDataProvider.shared.matchDetailsManager
			let hasNewRelevantDetails = topIDs.contains { id in
				!existingIDs.contains(id) && manager.loadedObject(for: id) != nil
			}
			guard hasNewRelevantDetails else { return }
			matchCacheTick += 1
			AccoladesCacheStore.shared.ingestLoadedMatches(for: userID, matchIDs: topIDs)
		}
		.task(id: computeKey) {
			guard lastComputedKey != computeKey else { return }
			let topIDs = shownMatches.prefix(40).map(\.id)
			let manager = LocalDataProvider.shared.matchDetailsManager
			let warmIDs = Array(topIDs.prefix(15))
			let coldIDs = Array(topIDs.dropFirst(15))
			
			var detailsByID: [Match.ID: MatchDetails] = Dictionary(minimumCapacity: topIDs.count)
			if !warmIDs.isEmpty {
				let warmed = await manager.prewarmCache(for: warmIDs)
				for item in warmed {
					detailsByID[item.id] = item
				}
			}
			if !coldIDs.isEmpty {
				let diskLoaded = await manager.loadFromDiskOnly(for: coldIDs)
				for item in diskLoaded {
					detailsByID[item.id] = item
				}
			}
			guard !Task.isCancelled else { return }
			let details = topIDs.compactMap { detailsByID[$0] }
			let uid = userID
			let allUpdates = shownMatches
			let masterySnapshot = agentMastery
			let assetsSnapshot = assets
			let seasonsSnapshot = seasons
			let currentActSnapshot = currentAct
			let prevActSnapshot = prevAct
			let goalSnapshot = activeGoal
			let summarySnapshot = summary
			let matchListSnapshot = matchList
			
			let computed = await Task.detached(priority: .userInitiated) {
				PerfMonitor.measure("CareerModules.compute", warnOverMs: 2.0) {
					let detailsMap = Dictionary(details.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
					let mastery = AgentMasteryCalculator.buildFromRiot(
						masterySnapshot,
						userID: uid,
						matches: details,
						assets: assetsSnapshot,
						contractsDetails: nil,
						currentAct: currentActSnapshot,
						previousAct: prevActSnapshot
					)
					let latestSession = SessionRecapBuilder.latestSessionPreview(
						matches: allUpdates,
						detailsByID: detailsMap
					)
					let trajectory = goalSnapshot.map { goal in
						SeasonGoalStore.compute(
							goal: goal,
							summary: summarySnapshot,
							matchList: matchListSnapshot,
							currentAct: currentActSnapshot,
							seasons: seasonsSnapshot
						)
					}
					let mapRatings = MapRatingCalculator.compute(
						userID: uid,
						matches: details,
						selectedActID: nil,
						seasons: seasonsSnapshot?.collection,
						assets: assetsSnapshot
					)
					return (mastery, latestSession, trajectory, mapRatings)
				}
			}.value
			
			guard !Task.isCancelled else { return }
			lastComputedKey = computeKey
			cachedDetailsSnapshot = details
			computedMastery = computed.0
			computedLatestSession = computed.1
			computedGoalTrajectory = computed.2
			computedMapRatings = computed.3
			
			let recentTwo = Array(details.prefix(2))
			analyticsPrewarmTask?.cancel()
			if !recentTwo.isEmpty {
				analyticsPrewarmTask = Task {
					try? await Task.sleep(nanoseconds: 500_000_000)
					guard !Task.isCancelled else { return }
					await MatchDetailsView.prewarmAnalyticsIfNeeded(for: recentTwo)
				}
			}
		}
		.task(id: AccoladesSyncKey(userID: userID, matchIDs: shownMatches.map(\.id))) {
			let syncKey = AccoladesSyncKey(userID: userID, matchIDs: shownMatches.map(\.id))
			guard lastSyncedAccoladesKey != syncKey else { return }
			await AccoladesCacheStore.shared.syncMissingMatches(for: userID, matchIDs: syncKey.matchIDs)
			if !Task.isCancelled {
				lastSyncedAccoladesKey = syncKey
				if #available(iOS 16.0, *), let matchList {
					StatisticsPreloadCache.shared.preloadIfNeeded(
						userID: userID,
						matchList: matchList,
						summary: summary,
						seasons: seasons,
						excludedQueues: StatisticsView.defaultExcludedQueues
					)
				}
			}
		}
		.onAppear {
			cacheLoadedIdentityToSocial()
			recordProgressIfOwnAccount()
		}
		.onChange(of: identity?.cardID) { _ in
			cacheLoadedIdentityToSocial()
		}
		.onChange(of: identity?.accountLevel) { _ in
			recordProgressIfOwnAccount()
		}
		.onChange(of: cachedDetailsSnapshot.count) { _ in
			cacheLoadedIdentityToSocial()
		}
		.onChange(of: summary?.competitiveInfo?.bySeason?.count ?? 0) { _ in
			cacheLoadedIdentityToSocial()
			recordProgressIfOwnAccount()
		}
		.onChange(of: currentSeasonProgressKey) { _ in
			recordProgressIfOwnAccount()
		}
		.anonymizing(additionally: shouldAnonymize(userID) ? .all : .none)
		.navigationTitle(title)
		.id(userID)
	}
	
	private func recordProgressIfOwnAccount() {
		guard accountManager?.storedAccounts.contains(userID) == true else { return }
		if let summary {
			progressTimelineStore?.record(summary: summary, seasons: seasons, for: userID)
		}
		if let identity {
			progressTimelineStore?.record(identity: identity, for: userID)
		}
	}
	
	private func cacheLoadedIdentityToSocial() {
		let fallbackMatch = cachedDetailsSnapshot.lazy.compactMap { match -> (Player.Identity, Date)? in
			guard let pIdentity = match.players.first(where: { $0.id == userID })?.identity else { return nil }
			return (pIdentity, match.matchInfo.gameStart)
		}.first
		guard let resolvedIdentity = identity ?? fallbackMatch?.0 else { return }
		let updateTime = identity != nil ? Date() : (fallbackMatch?.1 ?? .distantPast)
		let currentActID = seasons?.currentAct()?.id
		let tier = summary?.competitiveInfo?.inSeason(currentActID)?.competitiveTier
			?? summary?.competitiveInfo?.bySeason?.values.first(where: { $0.competitiveTier >= 3 })?.competitiveTier
		LocalDataProvider.onIdentityAndTierResolved?(resolvedIdentity, tier, updateTime)
	}
	
	var title: Text {
		if streamerMode {
			return Text(verbatim: "•••••")
		} else if !shouldAnonymize(userID), let user {
			return Text(user.gameName)
		} else {
			return Text("Matches", comment: "Match List: title if name unknown/hidden")
		}
	}
	
	func refresh() async {
		async let userUpdate: Void = load {
			try await $0.fetchUsers(for: [userID], forceFetch: true)
		}
		async let matchListUpdate: Void = updateMatchList(update: ValorantClient.loadMatches)
		async let summaryUpdate: Void = load {
			try await $0.fetchCareerSummary(for: userID, forceFetch: true)
		}
		async let identityUpdate: Void = load {
			try await $0.fetchIdentity(for: userID, forceFetch: true)
		}
		async let masteryUpdate: Void = load {
			await refreshAgentMastery(using: $0)
		}
		_ = await (userUpdate, matchListUpdate, summaryUpdate, identityUpdate, masteryUpdate)
	}
	
	private func refreshAgentMastery(using client: ValorantClient) async {
		if let fetched = try? await client.getAgentMastery(userID: userID) {
			lastMasteryFetchDate = .now
			if fetched != agentMastery {
				agentMastery = fetched
				masteryFetchTick += 1
			}
		}
	}
	
	func updateMatchList(update: @escaping (ValorantClient) -> (inout MatchList) async throws -> Void) async {
		await load { try await $0.updateMatchList(for: userID, update: update($0)) }
	}
}

extension MatchListFilter: DefaultsValueConvertible {}

private struct BookmarkToolbarButton: View {
	let userID: User.ID
	
	@Environment(\.location) private var location
	@EnvironmentObject private var bookmarkList: BookmarkList
	
	var body: some View {
		Button {
			guard let location else { return }
			bookmarkList.toggleBookmark(for: userID, location: location)
		} label: {
			if bookmarkList.hasBookmark(for: userID) {
				Label(
					String(localized: "Remove Bookmark", comment: "Match List: accessibility label"),
					systemImage: "bookmark.fill"
				)
			} else {
				Label(
					String(localized: "Add Bookmark", comment: "Match List: accessibility label"),
					systemImage: "bookmark"
				)
			}
		}
	}
}

#if DEBUG
struct MatchListView_Previews: PreviewProvider {
	static var previews: some View {
		MatchListView(
			userID: PreviewData.userID,
			user: .init(preview: PreviewData.user),
			matchList: .init(preview: PreviewData.matchList),
			summary: .init(preview: PreviewData.summary),
			identity: .init(preview: PreviewData.userIdentity)
		)
		.withToolbar()
		.environmentObject(BookmarkList())
		.environmentObject(SeasonGoalStore())
		.environmentObject(ProgressTimelineStore())
		.environmentObject(AccountManager.mocked)
		.environmentObject(AppSettings())
	}
}
#endif
