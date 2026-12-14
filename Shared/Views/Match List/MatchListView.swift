import SwiftUI
import ValorantAPI
import HandyOperators
import UserDefault

struct MatchListView: View {
	let userID: User.ID
	var isRootCareerTab: Bool = false
	
	@LocalData var user: User?
	@LocalData var matchList: MatchList?
	@LocalData var summary: CareerSummary?
	@LocalData var identity: Player.Identity?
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
	@State private var didCopyName = false
	@State private var copyResetTask: Task<Void, Never>?
	@ObservedObject private var filterStore = MatchListFilterStore.shared
	@ObservedObject private var accoladesCache = AccoladesCacheStore.shared
	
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
	@Environment(\.progressTimelineStoreRef) private var progressTimelineStore
	@EnvironmentObject private var goalStore: SeasonGoalStore
	@EnvironmentObject private var accountManager: AccountManager
	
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
	
	var body: some View {
		let currentAct = seasons?.currentAct()
		let prevAct = assets?.seasons.actBefore(currentAct)
		let activeGoal: SeasonGoal? = {
			guard userID == accountManager.activeAccount?.id else { return nil }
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
			LazyVStack(spacing: isCompactListStyle ? 6 : 12) {
				VStack(spacing: 14) {
					careerEditorialHero(currentAct: currentAct)
					
					if let activeGoal, let trajectory = computedGoalTrajectory {
						SeasonGoalProgressModule(goal: activeGoal, trajectory: trajectory, currentAct: currentAct)
					}
					
					bentoInsightRail(currentAct: currentAct)
				}
				.padding(.bottom, 4)
				
				HStack(spacing: 8) {
					ReconSectionHeader("Match History") {
						HStack(spacing: 8) {
							if filterStore.filter.isActive {
								Button {
									isEditingFilter = true
								} label: {
									Label(
										String(localized: "Filtered", comment: "Match List: active filter pill"),
										systemImage: "line.3.horizontal.decrease"
									)
									.font(.caption.weight(.semibold))
									.foregroundStyle(Color.accentColor)
									.padding(.horizontal, 8)
									.padding(.vertical, 3)
									.background(Color.accentColor.opacity(0.12), in: Capsule())
								}
								.buttonStyle(.plain)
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
				
				if matchList != nil, shownMatches.isEmpty {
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
				}
				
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
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.background {
			if isRootCareerTab {
				NavigationLink(
					"",
					isActive: Binding(
						get: { deepLinkedPlayerID != nil },
						set: { if !$0 { deepLinkedPlayerID = nil } }
					)
				) {
					if let deepLinkedPlayerID {
						MatchListView(userID: deepLinkedPlayerID)
					}
				}
				.hidden()
				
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
				.hidden()
				
				TransparentNavigationLink(isActive: $isShowingSessionRecapDeepLink) {
					HubSessionRecapLoaderView(userID: userID)
				} label: {
					EmptyView()
				}
				.hidden()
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
				
				Button {
					isEditingFilter = true
				} label: {
					Label(
						String(localized: "Edit Filter", comment: "Match List: accessibility label"),
						systemImage: "line.horizontal.3.decrease.circle"
					)
					.symbolVariant(filterStore.filter.isActive ? .fill : .none)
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
				isOwnAccount: userID == accountManager.activeAccount?.id
			)
		}
		.withLocalData($user, id: userID, shouldAutoUpdate: true)
		.withLocalData($matchList, id: userID, shouldAutoUpdate: true)
		.withLocalData($summary, id: userID, shouldAutoUpdate: true)
		.withLocalData($identity, id: userID, shouldAutoUpdate: true)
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
			var detailsByID: [Match.ID: MatchDetails] = Dictionary(minimumCapacity: topIDs.count)
			var missingDiskIDs: [Match.ID] = []
			for id in topIDs {
				if let loaded = manager.loadedObject(for: id) {
					detailsByID[id] = loaded
				} else {
					missingDiskIDs.append(id)
				}
			}
			if !missingDiskIDs.isEmpty {
				let diskLoaded = await manager.loadFromDiskOnly(for: missingDiskIDs)
				for item in diskLoaded {
					detailsByID[item.id] = item
				}
			}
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
		}
		.task(id: AccoladesSyncKey(userID: userID, matchIDs: shownMatches.map(\.id))) {
			let syncKey = AccoladesSyncKey(userID: userID, matchIDs: shownMatches.map(\.id))
			guard lastSyncedAccoladesKey != syncKey else { return }
			await AccoladesCacheStore.shared.syncMissingMatches(for: userID, matchIDs: syncKey.matchIDs)
			if !Task.isCancelled {
				lastSyncedAccoladesKey = syncKey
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
		.onDisappear {
			copyResetTask?.cancel()
		}
		.anonymizing(additionally: shouldAnonymize(userID) ? .all : .none)
		.navigationTitle(title)
	}
	
	// MARK: - Editorial Hero & Bento Insight Rail
	
	private func careerEditorialHero(currentAct: Act?) -> some View {
		let info = summary?.competitiveInfo?.inSeason(currentAct?.id)
		let tierInfo = seasons?.tierInfo(number: info?.competitiveTier, in: currentAct)
		let peakRank = summary?.peakRank(seasons: seasons)
		let peakInfo = peakRank.flatMap { seasons?.tierInfo($0) }
		let heroShape = RoundedRectangle(cornerRadius: AppRadius.hero, style: .continuous)
		
		return VStack(spacing: 0) {
			Color.tertiaryGroupedBackground
				.frame(height: 152)
				.frame(maxWidth: .infinity)
				.overlay {
					PlayerCardImage.wide(identity?.cardID)
						.scaledToFill()
				}
				.clipped()
				.overlay {
					LinearGradient(
						stops: [
							.init(color: .clear, location: 0.18),
							.init(color: Color.black.opacity(0.45), location: 0.56),
							.init(color: Color.black.opacity(0.88), location: 1.0),
						],
						startPoint: .top,
						endPoint: .bottom
					)
				}
				.overlay(alignment: .topTrailing) {
					if let identity {
						Text("LVL \(identity.accountLevel)")
							.font(.caption.weight(.bold).monospacedDigit())
							.foregroundStyle(.white)
							.padding(.horizontal, 10)
							.padding(.vertical, 4)
							.background(Color.black.opacity(0.55), in: Capsule())
							.overlay {
								Capsule()
									.strokeBorder(Color.white.opacity(0.22), lineWidth: 0.5)
							}
							.padding(12)
					}
				}
				.overlay(alignment: .bottomLeading) {
					VStack(alignment: .leading, spacing: 3) {
						HStack(spacing: 6) {
							if let user, !shouldAnonymize(user.id) {
								HStack(alignment: .firstTextBaseline, spacing: 4) {
									Text(user.gameName)
										.font(.title2.weight(.bold))
										.foregroundStyle(.white)
										.lineLimit(1)
									Text("#\(user.tagLine)")
										.font(.subheadline.weight(.semibold))
										.foregroundStyle(.white.opacity(0.74))
										.lineLimit(1)
								}
							} else {
								Text("Player")
									.font(.title2.weight(.bold))
									.foregroundStyle(.white)
									.placeholder(if: user == nil)
							}
							
							if didCopyName {
								Label("Copied", systemImage: "checkmark.circle.fill")
									.font(.caption.weight(.semibold))
									.foregroundStyle(Color.valorantPositive)
									.padding(.horizontal, 8)
									.padding(.vertical, 2)
									.background(Color.black.opacity(0.65), in: Capsule())
							}
							
							Spacer(minLength: 0)
						}
						
						if let identity, let titleText = assets?.playerTitles[identity.titleID]?.titleText, !titleText.isEmpty {
							Text(titleText)
								.font(.caption.weight(.medium))
								.foregroundStyle(.white.opacity(0.82))
								.lineLimit(1)
						}
					}
					.padding(.horizontal, 16)
					.padding(.vertical, 12)
					.contentShape(Rectangle())
					.onTapGesture {
						guard canCopyName, let user, !shouldAnonymize(user.id) else { return }
						UIPasteboard.general.string = "\(user.gameName)#\(user.tagLine)"
						UIImpactFeedbackGenerator(style: .light).impactOccurred()
						withAnimation(.easeInOut(duration: Double(0.15))) {
							didCopyName = true
						}
						copyResetTask?.cancel()
						copyResetTask = Task {
							try? await Task.sleep(for: .seconds(1.4))
							guard !Task.isCancelled else { return }
							withAnimation(.easeInOut(duration: Double(0.2))) {
								didCopyName = false
							}
						}
					}
				}
			
			NavigationLink {
				if let summary {
					CareerSummaryView(summary: summary)
				}
			} label: {
				HStack(spacing: 12) {
					HStack(spacing: 10) {
						RankInfoView(summary: summary, size: 60, lineWidth: 4, shouldFallBackOnPrevious: false)
						
						VStack(alignment: .leading, spacing: 3) {
							Text("CURRENT RANK")
								.font(.system(size: 9.5, weight: .bold))
								.tracking(1.1)
								.foregroundStyle(.secondary)
							
							Text(tierInfo?.name ?? String(localized: "Unknown Rank", comment: "Match List: should never appear unless assets are missing/outdated"))
								.font(.headline.weight(.bold))
								.foregroundStyle(.primary)
								.lineLimit(1)
								.minimumScaleFactor(0.8)
								.placeholder(if: summary == nil)
							
							HStack(spacing: 6) {
								Text("\(info?.adjustedRankedRating ?? 0) RR")
									.font(.caption.weight(.semibold).monospacedDigit())
									.foregroundStyle(.secondary)
									.placeholder(if: summary == nil)
								
								if let info, info.leaderboardRank > 0 {
									LeaderboardRankView(rank: info.leaderboardRank, tierInfo: tierInfo)
								}
							}
						}
					}
					.frame(maxWidth: .infinity, alignment: .leading)
					
					if let peakRank, let peakInfo {
						Divider()
							.frame(height: 48)
						
						HStack(spacing: 8) {
							PeakRankIcon(
								peakRank: peakRank,
								tierInfo: peakInfo,
								size: 48,
								borderOpacity: colorScheme == .dark ? 0.45 : 1
							)
							
							VStack(alignment: .leading, spacing: 2) {
								Text("LIFETIME PEAK")
									.font(.system(size: 9.5, weight: .bold))
									.tracking(1.1)
									.foregroundStyle(.secondary)
								
								Text(peakInfo.name)
									.font(.subheadline.weight(.bold))
									.foregroundStyle(.primary)
									.lineLimit(1)
									.minimumScaleFactor(0.8)
								
								SeasonLabel(season: peakRank.season)
									.font(.caption2)
							}
						}
						.frame(maxWidth: .infinity, alignment: .leading)
					}
					
					Image(systemName: "chevron.right")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.tertiary)
				}
				.padding(.horizontal, 14)
				.padding(.vertical, 12)
				.background {
					ReconAmbientWash(
						color: tierInfo?.color ?? .accentColor,
						opacity: colorScheme == .dark ? Double(0.22) : Double(0.11),
						center: .topLeading,
						radius: 190
					)
				}
				.contentShape(Rectangle())
			}
			.buttonStyle(.tactileRow)
			.disabled(summary == nil)
		}
		.clipShape(heroShape)
		.cardStroke(AppRadius.hero, colorScheme: colorScheme)
		.background {
			heroShape
				.fill(Color.secondaryGroupedBackground)
				.shadow(
					color: colorScheme == .light ? .black.opacity(0.08) : .clear,
					radius: 12, x: 0, y: 6
				)
		}
	}
	
	private func bentoInsightRail(currentAct: Act?) -> some View {
		let bySeason = summary?.competitiveInfo?.bySeason ?? [:]
		let playedActsCount = bySeason.values.count(where: { $0.gameCount > 0 || $0.competitiveTier > 0 })
		let thisActInfo = currentAct.flatMap { bySeason[$0.id] }
		let thisActWins = thisActInfo?.winCountIncludingPlacements ?? 0
		let thisActGames = thisActInfo?.gameCount ?? 0
		let thisActLosses = max(0, thisActGames - thisActWins)
		let accoladesReport = accoladesCache.report(for: userID, act: currentAct, seasons: seasons)
		let playedMapReports = computedMapRatings.filter(\.hasPlayed)
		
		return ScrollView(.horizontal, showsIndicators: false) {
			HStack(spacing: 10) {
				// 1. This Act / Career Summary
				NavigationLink {
					if let summary {
						CareerSummaryView(summary: summary)
					}
				} label: {
					insightTile(
						icon: "medal.fill",
						tint: .valorantBlue,
						title: "This Act"
					) {
						if thisActGames > 0 {
							let wr = Double(thisActWins) * Double(100) / Double(thisActGames)
							Text(String(format: "%.1f%% WR", wr))
								.font(.title3.weight(.heavy).monospacedDigit())
								.foregroundStyle(wr >= Double(50) ? Color.valorantBlue : .primary)
							Text("\(thisActWins)W · \(thisActLosses)L (\(playedActsCount) Acts)")
								.font(.caption2.monospacedDigit())
								.foregroundStyle(.secondary)
						} else {
							Text("\(playedActsCount) Acts")
								.font(.title3.weight(.heavy).monospacedDigit())
								.foregroundStyle(.primary)
							Text("Career Summary")
								.font(.caption2)
								.foregroundStyle(.secondary)
						}
					}
				}
				.buttonStyle(.reconCardPress)
				.disabled(summary == nil)
				
				// 2. Session Recap
				NavigationLink {
					SessionRecapView(
						userID: userID,
						matches: shownMatches,
						detailsByID: Dictionary(cachedDetailsSnapshot.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
					)
				} label: {
					let tint: Color = {
						guard let latest = computedLatestSession, latest.netRRDelta != 0 else { return .valorantBlue }
						return latest.netRRDelta > 0 ? .valorantPositive : .valorantRed
					}()
					insightTile(
						icon: "clock.badge.checkmark",
						tint: tint,
						title: "Session Recap"
					) {
						if let latest = computedLatestSession {
							if latest.netRRDelta != 0 {
								Text(latest.netRRDelta > 0 ? "+\(latest.netRRDelta) RR" : "\(latest.netRRDelta) RR")
									.font(.title3.weight(.heavy).monospacedDigit())
									.foregroundStyle(latest.netRRDelta > 0 ? Color.valorantPositive : Color.valorantRed)
							} else {
								Text("\(latest.matchCount) Matches")
									.font(.title3.weight(.heavy).monospacedDigit())
									.foregroundStyle(.primary)
							}
							Text("\(latest.matchCount) games · \(latest.startTime.formatted(.dateTime.day().month(.abbreviated)))")
								.font(.caption2.monospacedDigit())
								.foregroundStyle(.secondary)
						} else {
							Text("Recap")
								.font(.title3.weight(.heavy))
								.foregroundStyle(.primary)
							Text("Open matches")
								.font(.caption2)
								.foregroundStyle(.secondary)
						}
					}
				}
				.buttonStyle(.reconCardPress)
				
				// 3. Statistics
				NavigationLink {
					if let user, let matchList {
						StatisticsContainer(user: user, matchList: matchList)
					}
				} label: {
					insightTile(
						icon: "chart.line.uptrend.xyaxis",
						tint: .accentColor,
						title: "Statistics"
					) {
						Text("Analytics")
							.font(.title3.weight(.heavy))
							.foregroundStyle(.primary)
						Text("RR, K/D & Economy")
							.font(.caption2)
							.foregroundStyle(.secondary)
					}
				}
				.buttonStyle(.reconCardPress)
				.disabled(user == nil || matchList == nil)
				
				// 4. Group Synergy
				NavigationLink {
					GroupPerformanceView(
						userID: userID,
						isOwnAccount: userID == accountManager.activeAccount?.id,
						subjectDisplayName: user?.gameName,
						initialMatches: shownMatches
					)
				} label: {
					insightTile(
						icon: "person.3.fill",
						tint: .valorantBlue,
						title: "Group Stats"
					) {
						Text("Synergy")
							.font(.title3.weight(.heavy))
							.foregroundStyle(.primary)
						Text("Duo & stack win rates")
							.font(.caption2)
							.foregroundStyle(.secondary)
					}
				}
				.buttonStyle(.reconCardPress)
				
				// 5. Agent Mastery
				NavigationLink {
					AgentMasteryListView(summaries: computedMastery, actEndDate: currentAct?.timeSpan.end)
				} label: {
					insightTile(
						icon: "person.crop.circle.badge.checkmark",
						tint: .valorantGold,
						title: "Top Agents"
					) {
						if let top = computedMastery.first {
							HStack(spacing: -6) {
								ForEach(Array(computedMastery.prefix(3))) { item in
									SquareAgentIcon(agentID: item.agentID, cornerRadius: 7)
										.frame(width: 28, height: 28)
								}
							}
							Text("\(top.displayName) · Lv.\(top.lifetimeLevel)")
								.font(.caption2.weight(.semibold).monospacedDigit())
								.foregroundStyle(.secondary)
						} else {
							Text("Agents")
								.font(.title3.weight(.heavy))
								.foregroundStyle(.primary)
							Text("Mastery & Win Rate")
								.font(.caption2)
								.foregroundStyle(.secondary)
						}
					}
				}
				.buttonStyle(.reconCardPress)
				
				// 6. Map Ranks
				NavigationLink {
					MapRatingsView(
						userID: userID,
						initialMatches: shownMatches,
						initialDetails: cachedDetailsSnapshot
					)
				} label: {
					insightTile(
						icon: "map.fill",
						tint: .teal,
						title: "Map Ranks"
					) {
						if let best = playedMapReports.first {
							let mapName = assets?.maps[best.mapID]?.displayName ?? best.mapID.rawValue
							Text(mapName)
								.font(.title3.weight(.heavy))
								.foregroundStyle(.primary)
							Text("\(best.score) pts · \(Int((best.overallWinRate * Double(100)).rounded()))% WR")
								.font(.caption2.monospacedDigit())
								.foregroundStyle(.secondary)
						} else {
							Text("Map Pool")
								.font(.title3.weight(.heavy))
								.foregroundStyle(.primary)
							Text("0–500 Map Rating")
								.font(.caption2)
								.foregroundStyle(.secondary)
						}
					}
				}
				.buttonStyle(.reconCardPress)
				
				// 7. Accolades
				NavigationLink {
					AccoladesView(userID: userID, knownMatchIDs: shownMatches.map(\.id))
				} label: {
					insightTile(
						icon: "rosette",
						tint: .purple,
						title: "Accolades"
					) {
						Text("\(accoladesReport.earnedTypesCount)/\(accoladesReport.totalTypesCount)")
							.font(.title3.weight(.heavy).monospacedDigit())
							.foregroundStyle(.primary)
						Text(accoladesReport.totalEarned > 0 ? "\(accoladesReport.totalEarned) earned this Act" : "Medals & Feats")
							.font(.caption2.monospacedDigit())
							.foregroundStyle(.secondary)
					}
				}
				.buttonStyle(.reconCardPress)
				
				if isRootCareerTab, accountManager.allKnownAccountIDs.count > 1 {
					let count = accountManager.allKnownAccountIDs.count
					NavigationLink {
						UnifiedCareerView()
					} label: {
						insightTile(
							icon: "person.2.crop.square.stack.fill",
							tint: .orange,
							title: "All Accounts"
						) {
							Text("\(count) Accounts")
								.font(.title3.weight(.heavy).monospacedDigit())
								.foregroundStyle(.primary)
							Text("Unified career stats")
								.font(.caption2)
								.foregroundStyle(.secondary)
						}
					}
					.buttonStyle(.reconCardPress)
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 2)
		}
		.padding(.horizontal, -16)
	}
	
	private func insightTile<Content: View>(
		icon: String,
		tint: Color,
		title: LocalizedStringKey,
		@ViewBuilder content: () -> Content
	) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			HStack(spacing: 6) {
				Image(systemName: icon)
					.font(.system(size: 11, weight: .bold))
					.foregroundStyle(tint)
					.frame(width: 24, height: 24)
					.background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
				
				Text(title)
					.font(.system(size: 10.5, weight: .bold))
					.tracking(0.4)
					.textCase(.uppercase)
					.foregroundStyle(.secondary)
					.lineLimit(1)
					.minimumScaleFactor(0.75)
				
				Spacer(minLength: 2)
				
				Image(systemName: "chevron.right")
					.font(.system(size: 9, weight: .bold))
					.foregroundStyle(.tertiary)
			}
			
			Spacer(minLength: 0)
			
			VStack(alignment: .leading, spacing: 2) {
				content()
					.lineLimit(1)
					.minimumScaleFactor(0.85)
			}
		}
		.padding(12)
		.frame(width: 162, height: 108, alignment: .topLeading)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: tint)
	}
	
	private func recordProgressIfOwnAccount() {
		guard accountManager.storedAccounts.contains(userID) else { return }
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
		if !shouldAnonymize(userID), let user {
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

extension MatchListView {
	init(userID: User.ID, isRootCareerTab: Bool = false) {
		self.init(
			userID: userID,
			isRootCareerTab: isRootCareerTab,
			user: .init(id: userID),
			matchList: .init(id: userID),
			summary: .init(id: userID),
			identity: .init(id: userID)
		)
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
