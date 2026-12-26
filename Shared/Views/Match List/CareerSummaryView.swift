import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct CareerSummaryView: View {
	let summary: CareerSummary
	
	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var selectedQueue: QueueID = .competitive
	@State private var hasInitializedQueue = false
	@State private var expandedPreviousActs: Set<Act.ID> = []
	@State private var isCurrentTriangleExpanded = false
	@State private var cachedQueues: [QueueID] = []
	@State private var cachedEarnedRanks: [EarnedRankEntry] = []
	@State private var cachedPreviousActs: [(act: Act, info: CareerSummary.SeasonInfo)] = []
	@State private var cachedAllTime: (wins: Int, games: Int, acts: Int)? = nil
	
	private struct CacheKey: Equatable {
		let selectedQueue: QueueID
		let assetsVersion: AssetVersion?
		let currentActID: Act.ID?
		let seasonCount: Int
	}
	
	private static let queueOrder: [QueueID] = [
		.competitive,
		.swiftplay,
		.unrated,
		.premier,
		.teamDeathmatch,
		.spikeRush,
		.deathmatch,
		.escalation,
		.gauntlet,
		.knockout,
		.allRandomOneSite,
		.skirmish2v2,
		.replication,
		.retake,
		.snowballFight,
	]
	private static let orderedQueues = Set(queueOrder)
	
	private struct QueueTabOption: Hashable, Identifiable {
		let queue: QueueID
		var id: QueueID { queue }
	}
	
	private struct EarnedRankEntry: Identifiable {
		let id: String
		let baseTier: CompetitiveTier
		let count: Int
	}
	
	private var availableQueues: [QueueID] {
		let nonEmpty = summary.infoByQueue.compactMap { queue, info -> QueueID? in
			guard let bySeason = info.bySeason, !bySeason.isEmpty else { return nil }
			return queue
		}
		
		let filtered = nonEmpty.filter { queue in
			queue != .custom && queue.rawValue != "seeding"
		}
		let source = filtered.isEmpty ? nonEmpty : filtered
		
		var ordered: [QueueID] = []
		for q in Self.queueOrder where source.contains(q) {
			ordered.append(q)
		}
		
		let extras = source.filter { q in
			!Self.orderedQueues.contains(q) && !isOtherModesQueue(q)
		}
		.sorted {
			queueDisplayName($0).localizedCaseInsensitiveCompare(queueDisplayName($1)) == .orderedAscending
		}
		ordered.append(contentsOf: extras)
		
		let otherQueues = source.filter { isOtherModesQueue($0) }
			.sorted { $0.rawValue < $1.rawValue }
		ordered.append(contentsOf: otherQueues)
		
		return ordered
	}
	
	var body: some View {
		let queues = cachedQueues.isEmpty ? availableQueues : cachedQueues
		let activeQueue = queues.contains(selectedQueue) ? selectedQueue : (queues.first ?? .competitive)
		let queueInfo = summary.infoByQueue[activeQueue]
		let currentAct = seasons?.currentAct()
		let cacheKey = CacheKey(
			selectedQueue: activeQueue,
			assetsVersion: assets?.version,
			currentActID: currentAct?.id,
			seasonCount: summary.infoByQueue.count
		)
		let earnedRanks = cachedEarnedRanks
		let allTime = cachedAllTime ?? allTimeTotals(for: queueInfo)
		let prevActs = cachedPreviousActs
		
		VStack(spacing: 0) {
			if !queues.isEmpty {
				let options = queues.map(QueueTabOption.init)
				let binding = Binding<QueueTabOption>(
					get: { QueueTabOption(queue: activeQueue) },
					set: { selectedQueue = $0.queue }
				)
				ReconSegmentedBar(
					options: options,
					selection: binding,
					isScrollable: true,
					label: { queueDisplayName($0.queue) }
				)
				.padding(.horizontal, 16)
				.padding(.vertical, 8)
				.background(Color.groupedBackground)
				
				Divider()
					.opacity(Double(0.25))
			}
			
			ScrollView {
				VStack(spacing: 14) {
					currentActSection(
						activeQueue: activeQueue,
						queueInfo: queueInfo,
						currentAct: currentAct,
						earnedRanks: earnedRanks
					)
					
					if let allTime, allTime.games > 0 {
						allTimeStatsCard(
							wins: allTime.wins,
							games: allTime.games,
							actCount: allTime.acts
						)
					}
					
					if !prevActs.isEmpty {
						previousActsCard(
							activeQueue: activeQueue,
							items: prevActs
						)
					}
					
					if isOtherModesQueue(activeQueue) {
						Text("Riot counts these modes together: All Random One Site · Deathmatch · Escalation · Knockout · Replication · Retake · Skirmish: 2v2 · Snowball Fight · Spike Rush · Team Deathmatch.")
							.font(.footnote)
							.foregroundStyle(.secondary)
							.frame(maxWidth: .infinity, alignment: .leading)
							.padding(.horizontal, 4)
							.padding(.top, 2)
					}
				}
				.padding(.horizontal, 16)
				.padding(.top, 8)
				.padding(.bottom, 20)
			}
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Career Summary")
		.navigationBarTitleDisplayMode(.inline)
		.onAppear {
			guard !hasInitializedQueue else { return }
			hasInitializedQueue = true
			if queues.contains(.competitive) {
				selectedQueue = .competitive
			} else if let first = queues.first {
				selectedQueue = first
			}
		}
		.task(id: cacheKey) {
			let resolvedQueues = availableQueues
			cachedQueues = resolvedQueues
			let resolvedActive = resolvedQueues.contains(selectedQueue) ? selectedQueue : (resolvedQueues.first ?? .competitive)
			let resolvedInfo = summary.infoByQueue[resolvedActive]
			cachedEarnedRanks = (resolvedActive == .competitive) ? computeTotalRanksEarned() : []
			cachedAllTime = allTimeTotals(for: resolvedInfo)
			cachedPreviousActs = previousActsList(for: resolvedInfo, excluding: currentAct?.id)
		}
	}
	
	// MARK: - Current Act
	
	@ViewBuilder
	private func currentActSection(
		activeQueue: QueueID,
		queueInfo: CareerSummary.QueueInfo?,
		currentAct: Act?,
		earnedRanks: [EarnedRankEntry]
	) -> some View {
		let currentInfo = currentAct.flatMap { queueInfo?.inSeason($0.id) }
		let isCompetitive = (activeQueue == .competitive)
		let hasCurrentActivity = (currentInfo?.gameCount ?? 0) > 0
			|| (isCompetitive && (currentInfo?.competitiveTier ?? 0) > 0)
		let currentTierInfo = (isCompetitive ? currentAct : nil).flatMap { act in
			currentInfo.flatMap { info in
				assets?.seasons.tierInfo(number: info.competitiveTier, in: act.id)
					?? seasons?.tierInfo(number: info.competitiveTier, in: act)
			}
		}
		let currentTierTint: Color? = isCompetitive
			? currentTierInfo?.color?.opaque()
			: .accentColor
		
		VStack(alignment: .leading, spacing: 14) {
			if let currentAct {
				HStack(spacing: 8) {
					Text(formatActTitle(currentAct))
						.font(.subheadline.weight(.bold))
						.foregroundStyle(.primary)
					Spacer()
					Text("Current")
						.font(.caption2.weight(.bold))
						.foregroundStyle(.tint)
						.padding(.horizontal, 8)
						.padding(.vertical, 3)
						.background {
							Capsule()
								.fill(.tint)
								.opacity(Double(0.14))
						}
				}
				
				Divider()
					.opacity(Double(0.25))
			}
			
			if let currentInfo, hasCurrentActivity, let currentAct {
				if isCompetitive {
					competitiveRankBlock(for: currentInfo, in: currentAct, isCurrentAct: true)
					
					if !earnedRanks.isEmpty {
						totalRanksEarnedBlock(earnedRanks)
					}
				}
				
				VStack(alignment: .leading, spacing: 8) {
					ReconSectionHeader("Performance", systemImage: "chart.bar.fill")
					
					statsTwoColumnCard(
						wins: currentInfo.winCountIncludingPlacements,
						games: currentInfo.gameCount
					)
				}
			} else {
				let actTitle = currentAct.map(formatActTitle) ?? String(localized: "this act")
				VStack(spacing: 10) {
					Image(systemName: "gamecontroller.fill")
						.font(.system(size: 36))
						.foregroundStyle(.secondary)
						.padding(.bottom, 2)
					
					Text("No Games Played")
						.font(.headline.weight(.bold))
					
					Text("This player hasn't played any matches in this queue during \(actTitle).")
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.multilineTextAlignment(.center)
				}
				.frame(maxWidth: .infinity)
				.padding(.vertical, 12)
				.padding(.horizontal, 8)
			}
		}
		.padding(16)
		.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme, accentTint: currentTierTint)
	}
	
	private func competitiveRankBlock(
		for info: CareerSummary.SeasonInfo,
		in act: Act,
		isCurrentAct: Bool
	) -> some View {
		let tierInfo = assets?.seasons.tierInfo(number: info.competitiveTier, in: act.id)
			?? seasons?.tierInfo(number: info.competitiveTier, in: act)
		
		return VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("Rank", systemImage: "shield.lefthalf.filled")
			
			HStack(spacing: 0) {
				VStack(spacing: 8) {
					RankInfoView(summary: nil, dataOverride: info, size: 78, lineWidth: 4.5)
					
					Text((tierInfo?.name ?? String(localized: "Unranked")).uppercased())
						.font(.subheadline.weight(.bold))
						.lineLimit(1)
						.minimumScaleFactor(0.8)
					
					if info.competitiveTier >= 3 {
						HStack(spacing: 4) {
							Text("\(info.adjustedRankedRating)")
								.fontWeight(.semibold)
							Text("RR")
								.foregroundStyle(.secondary)
						}
						.font(.subheadline.monospacedDigit())
					}
					
					if info.leaderboardRank > 0 {
						LeaderboardRankView(rank: info.leaderboardRank, tierInfo: tierInfo)
					}
				}
				.frame(maxWidth: .infinity)
				.padding(.vertical, 16)
				.padding(.horizontal, 8)
				
				Rectangle()
					.fill(Color.secondary.opacity(Double(0.22)))
					.frame(width: 1)
					.padding(.vertical, 18)
				
				VStack(spacing: 8) {
					if isCurrentAct {
						Button {
							withAnimation(.easeInOut(duration: Double(0.2))) {
								isCurrentTriangleExpanded.toggle()
							}
						} label: {
							VStack(spacing: 8) {
								ActRankView(
									seasonInfo: info,
									isIcon: false,
									isShowingAllWins: isCurrentTriangleExpanded
								)
								.frame(height: 112)
								
								Text(isCurrentTriangleExpanded ? LocalizedStringKey("Tap to collapse") : LocalizedStringKey("Tap to expand"))
									.font(.caption)
									.foregroundStyle(.secondary)
							}
							.contentShape(Rectangle())
						}
						.buttonStyle(.plain)
					} else {
						ExpandableActRankView(seasonInfo: info)
					}
				}
				.frame(maxWidth: .infinity)
				.padding(.vertical, 16)
				.padding(.horizontal, 8)
			}
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, isElevated: true)
		}
	}
	
	// MARK: - Total Ranks Earned (Rank Legacy)
	
	private func totalRanksEarnedBlock(_ entries: [EarnedRankEntry]) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("Total Ranks Earned", systemImage: "rosette") {
				Text("1 per 3 Acts")
					.font(.caption2)
					.foregroundStyle(.secondary.opacity(Double(0.75)))
			}
			
			Group {
				if entries.count <= 4 {
					HStack(spacing: 22) {
						ForEach(entries) { entry in
							earnedRankBadge(entry)
						}
					}
					.frame(maxWidth: .infinity)
				} else {
					ScrollView(.horizontal, showsIndicators: false) {
						HStack(spacing: 20) {
							ForEach(entries) { entry in
								earnedRankBadge(entry)
							}
						}
						.padding(.horizontal, 12)
					}
				}
			}
			.padding(.vertical, 14)
			.padding(.horizontal, 10)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, isElevated: true)
		}
	}
	
	private func earnedRankBadge(_ entry: EarnedRankEntry) -> some View {
		VStack(spacing: 6) {
			ZStack(alignment: .bottomTrailing) {
				CompetitiveTierImage(tierInfo: entry.baseTier)
					.frame(width: 44, height: 44)
				
				Text("\(entry.count)")
					.font(.caption2.bold().monospacedDigit())
					.foregroundStyle(Color.primary)
					.padding(.horizontal, 5)
					.padding(.vertical, 1)
					.background(Color.elevatedSegmentThumb, in: Capsule())
					.overlay {
						Capsule()
							.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.5)
					}
					.offset(x: 4, y: 2)
			}
			
			Text(entry.baseTier.division.uppercased())
				.font(.caption2.weight(.semibold))
				.foregroundStyle(.secondary)
				.lineLimit(1)
		}
	}
	
	private func computeTotalRanksEarned() -> [EarnedRankEntry] {
		guard let assets, let bySeason = summary.competitiveInfo?.bySeason else { return [] }
		let acts = assets.seasons.actsInOrder
		
		// Partition acts chronologically into 3-act windows per Episode/Season (Acts I–III, IV–VI, etc.).
		struct WindowKey: Hashable {
			let episodeID: Season.ID
			let windowIndex: Int
		}
		var actsPerEpisodeCount: [Season.ID: Int] = [:]
		var windowActs: [WindowKey: [Act]] = [:]
		var orderedWindows: [WindowKey] = []
		
		for act in acts {
			guard let episodeID = act.episode?.id else { continue }
			let idxInEpisode = actsPerEpisodeCount[episodeID, default: 0]
			actsPerEpisodeCount[episodeID] = idxInEpisode + 1
			let key = WindowKey(episodeID: episodeID, windowIndex: idxInEpisode / 3)
			if windowActs[key] == nil {
				orderedWindows.append(key)
			}
			windowActs[key, default: []].append(act)
		}
		
		var countByDivision: [CompetitiveTier.DivisionID: Int] = [:]
		for key in orderedWindows {
			guard let block = windowActs[key] else { continue }
			var bestInWindow: RankSnapshot?
			for act in block {
				guard let info = bySeason[act.id] else { continue }
				let highestWinTier = info.winsByTier?
					.filter { $0.value > 0 }
					.keys
					.max() ?? 0
				let actPeak = max(info.competitiveTier, info.actRank, highestWinTier)
				guard actPeak >= 3 else { continue }
				let snapshot = RankSnapshot(season: act.id, rank: actPeak)
				if let currentBest = bestInWindow {
					if snapshot > currentBest {
						bestInWindow = snapshot
					}
				} else {
					bestInWindow = snapshot
				}
			}
			
			if let bestInWindow,
			   let tierInfo = assets.seasons.tierInfo(bestInWindow) {
				countByDivision[tierInfo.divisionID, default: 0] += 1
			}
		}
		
		guard !countByDivision.isEmpty else { return [] }
		
		let referenceCollection = seasons?.currentTiers()
			?? assets.seasons.competitiveTiers.values.max(by: { $0.tiers.count < $1.tiers.count })
		guard let tiers = referenceCollection?.tiers.values else { return [] }
		
		var baseTierByDivision: [CompetitiveTier.DivisionID: CompetitiveTier] = [:]
		for tier in tiers where tier.number >= 3 {
			if let existing = baseTierByDivision[tier.divisionID] {
				if tier.number < existing.number {
					baseTierByDivision[tier.divisionID] = tier
				}
			} else {
				baseTierByDivision[tier.divisionID] = tier
			}
		}
		
		return countByDivision.compactMap { divisionID, count -> EarnedRankEntry? in
			guard count > 0, let baseTier = baseTierByDivision[divisionID] else { return nil }
			return EarnedRankEntry(
				id: divisionID.rawValue,
				baseTier: baseTier,
				count: count
			)
		}
		.sorted { $0.baseTier.number < $1.baseTier.number }
	}
	
	// MARK: - All-Time Stats
	
	private func allTimeStatsCard(wins: Int, games: Int, actCount: Int) -> some View {
		VStack(alignment: .leading, spacing: 10) {
			ReconSectionHeader("All-Time Stats", systemImage: "chart.xyaxis.line") {
				Group {
					if actCount == 1 {
						Text("1 Act")
					} else {
						Text("\(actCount) Acts")
					}
				}
				.font(.caption.weight(.semibold).monospacedDigit())
				.foregroundStyle(.secondary)
			}
			
			statsTwoColumnCard(wins: wins, games: games)
		}
		.padding(16)
		.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme)
	}
	
	// MARK: - Previous Acts
	
	private func previousActsCard(
		activeQueue: QueueID,
		items: [(act: Act, info: CareerSummary.SeasonInfo)]
	) -> some View {
		VStack(alignment: .leading, spacing: 12) {
			ReconSectionHeader("Previous Acts", systemImage: "clock.arrow.circlepath") {
				Text("\(items.count)")
					.font(.caption.weight(.semibold).monospacedDigit())
					.foregroundStyle(.secondary)
			}
			
			LazyVStack(spacing: 10) {
				ForEach(items, id: \.act.id) { item in
					let isExpanded = expandedPreviousActs.contains(item.act.id)
					let pct = winPercentage(wins: item.info.winCountIncludingPlacements, games: item.info.gameCount)
					let formattedPct = pct.formatted(.number.precision(.fractionLength(1)))
					let collapsedTierInfo = (activeQueue == .competitive && item.info.competitiveTier > 0)
						? (assets?.seasons.tierInfo(number: item.info.competitiveTier, in: item.act.id)
							?? seasons?.tierInfo(number: item.info.competitiveTier, in: item.act))
						: nil
					
					VStack(alignment: .leading, spacing: 12) {
						Button {
							withAnimation(.easeInOut(duration: Double(0.2))) {
								if isExpanded {
									expandedPreviousActs.remove(item.act.id)
								} else {
									expandedPreviousActs.insert(item.act.id)
								}
							}
						} label: {
							HStack(spacing: 10) {
								Text(formatActTitle(item.act))
									.font(.subheadline.weight(.bold))
									.foregroundStyle(.primary)
								
								Spacer()
								
								Text("\(formattedPct)%")
									.font(.subheadline.weight(.semibold).monospacedDigit())
									.foregroundStyle(pct >= Double(50) ? Color.valorantBlue : .primary)
								
								Image(systemName: "chevron.down")
									.font(.caption.weight(.semibold))
									.foregroundStyle(.secondary)
									.rotationEffect(.degrees(Double(isExpanded ? 180 : 0)))
							}
							.contentShape(Rectangle())
						}
						.buttonStyle(.plain)
						
						if isExpanded {
							if activeQueue == .competitive && item.info.competitiveTier > 0 {
								competitiveRankBlock(for: item.info, in: item.act, isCurrentAct: false)
							}
							
							statsTwoColumnCard(
								wins: item.info.winCountIncludingPlacements,
								games: item.info.gameCount,
								cardBackground: Color.tertiaryGroupedBackground
							)
						} else if activeQueue == .competitive && item.info.competitiveTier > 0 {
							HStack(spacing: 12) {
								RankInfoView(
									summary: nil,
									dataOverride: item.info,
									size: 46,
									lineWidth: 3
								)
								
								Divider()
									.frame(height: 32)
								
								VStack(spacing: 2) {
									if let tierName = collapsedTierInfo?.name, !tierName.isEmpty {
										Text(tierName)
											.font(.caption.weight(.bold))
											.foregroundStyle(.primary)
											.lineLimit(1)
									}
									Text("\(item.info.winCountIncludingPlacements)W / \(item.info.gameCount)G")
										.font(.subheadline.weight(.semibold).monospacedDigit())
									Text("Wins / Games")
										.font(.caption2)
										.foregroundStyle(.secondary)
								}
								.frame(maxWidth: .infinity)
								
								Divider()
									.frame(height: 32)
								
								ActRankView(
									seasonInfo: item.info,
									isIcon: true,
									isShowingAllWins: false
								)
								.frame(width: 48, height: 48)
							}
							.padding(.top, 2)
						}
					}
					.padding(14)
					.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
				}
			}
		}
	}
	
	// MARK: - Shared 2-Column Stats Card
	
	private func statsTwoColumnCard(
		wins: Int,
		games: Int,
		cardBackground: Color = Color.tertiaryGroupedBackground
	) -> some View {
		let pct = winPercentage(wins: wins, games: games)
		let formattedPct = pct.formatted(.number.precision(.fractionLength(1)))
		
		return HStack(spacing: 0) {
			VStack(spacing: 4) {
				Text("\(formattedPct)%")
					.font(.title3.weight(.bold).monospacedDigit())
					.foregroundStyle(pct >= Double(50) ? Color.valorantBlue : .primary)
				
				Text("Win Rate")
					.font(.caption)
					.foregroundStyle(.secondary)
			}
			.frame(maxWidth: .infinity)
			
			Rectangle()
				.fill(Color.secondary.opacity(Double(0.22)))
				.frame(width: 1, height: 34)
			
			VStack(spacing: 4) {
				HStack(spacing: 0) {
					Text("\(wins)")
						.foregroundStyle(Color.valorantBlue)
					Text(" / \(games)")
						.foregroundStyle(.primary)
				}
				.font(.title3.weight(.bold).monospacedDigit())
				
				Text("Wins / Games")
					.font(.caption)
					.foregroundStyle(.secondary)
			}
			.frame(maxWidth: .infinity)
		}
		.padding(.vertical, 14)
		.background(cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
	}
	
	// MARK: - Helpers
	
	private func isOtherModesQueue(_ queue: QueueID) -> Bool {
		queue.rawValue.isEmpty || queue.rawValue == "other"
	}
	
	private func queueDisplayName(_ queue: QueueID) -> String {
		if isOtherModesQueue(queue) {
			return String(localized: "Other Modes")
		}
		if let name = assets?.queues[queue]?.name, !name.isEmpty {
			return name
		}
		return queue.rawValue
			.replacingOccurrences(of: "_", with: " ")
			.capitalized
	}
	
	private func formatActTitle(_ act: Act) -> String {
		let actPart = act.name.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
		guard let episode = act.episode else { return actPart }
		let episodeShort = episode.name
			.replacingOccurrences(of: "Season 20", with: "V", options: .caseInsensitive)
			.replacingOccurrences(of: "Season ", with: "V", options: .caseInsensitive)
			.trimmingCharacters(in: .whitespacesAndNewlines)
			.uppercased()
		return "\(episodeShort) – \(actPart)"
	}
	
	private func winPercentage(wins: Int, games: Int) -> Double {
		guard games > 0 else { return Double(0) }
		return Double(wins) * Double(100) / Double(games)
	}
	
	private func allTimeTotals(for queueInfo: CareerSummary.QueueInfo?) -> (wins: Int, games: Int, acts: Int)? {
		guard let bySeason = queueInfo?.bySeason else { return nil }
		var wins = 0
		var games = 0
		var acts = 0
		for info in bySeason.values where info.gameCount > 0 || info.competitiveTier > 0 {
			wins += info.winCountIncludingPlacements
			games += info.gameCount
			acts += 1
		}
		return (wins, games, acts)
	}
	
	private func previousActsList(
		for queueInfo: CareerSummary.QueueInfo?,
		excluding currentActID: Act.ID?
	) -> [(act: Act, info: CareerSummary.SeasonInfo)] {
		let acts = assets?.seasons.actsInOrder.reversed() ?? []
		return acts.compactMap { act in
			if let currentActID, act.id == currentActID {
				return nil
			}
			guard let info = queueInfo?.bySeason?[act.id],
				  info.gameCount > 0 || info.competitiveTier > 0 else {
				return nil
			}
			return (act: act, info: info)
		}
	}
}

struct ExpandableActRankView: View {
	let seasonInfo: CareerSummary.SeasonInfo
	
	@State var isExpanded = false
	
	var body: some View {
		Button {
			withAnimation(.easeInOut(duration: Double(0.2))) {
				isExpanded.toggle()
			}
		} label: {
			VStack(spacing: 8) {
				ActRankView(seasonInfo: seasonInfo, isIcon: false, isShowingAllWins: isExpanded)
					.frame(height: 112)
				
				Text(isExpanded ? LocalizedStringKey("Tap to collapse") : LocalizedStringKey("Tap to expand"))
					.font(.caption)
					.foregroundStyle(.secondary)
			}
			.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
	}
}

#if DEBUG
struct CareerSummaryView_Previews: PreviewProvider {
	static var previews: some View {
		NavigationStack {
			CareerSummaryView(summary: PreviewData.strangeSummary)
		}
		.withToolbar()
		
		NavigationStack {
			CareerSummaryView(summary: PreviewData.summary)
		}
		.withToolbar()
	}
}
#endif
