import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct UnifiedCareerView: View {
	private enum BreakdownTab: String, CaseIterable, Identifiable {
		case matches = "Matches"
		case agents = "Agents"
		case maps = "Maps"
		case accounts = "Accounts"
		var id: String { rawValue }
		
		var localizedTitle: String {
			switch self {
			case .matches: return String(localized: "Matches")
			case .agents: return String(localized: "Agents")
			case .maps: return String(localized: "Maps")
			case .accounts: return String(localized: "Accounts")
			}
		}
	}
	
	private struct FilterComputeKey: Equatable {
		var snapshotCount: Int
		var selectedAccountIDs: Set<User.ID>
		var queueFilter: UnifiedQueueFilter
		var currentActID: Act.ID?
	}
	
	@EnvironmentObject private var accountManager: AccountManager
	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons
	@Environment(\.colorScheme) private var colorScheme
	@ObservedObject private var accoladesCache = AccoladesCacheStore.shared
	
	@State private var snapshots: [AccountCareerSnapshot] = []
	@State private var detailsByID: [Match.ID: MatchDetails] = [:]
	@State private var selectedAccountIDs: Set<User.ID> = []
	@State private var hasSeededSelection = false
	@State private var queueFilter: UnifiedQueueFilter = .all
	@State private var breakdownTab: BreakdownTab = .matches
	@State private var visibleMatchLimit = 50
	@State private var report: UnifiedCareerReport?
	@State private var isLoadingDisk = true
	
	private static let accountPalette: [Color] = [
		.accentColor, .valorantBlue, .purple, .orange, .valorantPositive, .valorantGold,
	]
	
	private func accountTint(for index: Int) -> Color {
		Self.accountPalette[abs(index) % Self.accountPalette.count]
	}
	
	var body: some View {
		let accountIDs = accountManager.allKnownAccountIDs
		let currentActID = seasons?.currentAct()?.id
		let filterKey = FilterComputeKey(
			snapshotCount: snapshots.count,
			selectedAccountIDs: selectedAccountIDs,
			queueFilter: queueFilter,
			currentActID: currentActID
		)
		
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 16) {
				if accountIDs.isEmpty {
					emptyNoAccountsCard
				} else {
					accountFilterBar
					
					ReconSegmentedBar(
						options: UnifiedQueueFilter.allCases,
						selection: $queueFilter,
						isScrollable: true,
						label: \.title
					)
					
					if let report {
						UnifiedCareerHeroCard(report: report)
						
						UnifiedMergedToolsGrid(
							accountCount: accountIDs.count,
							context: buildMergedHubContext(),
							detailsByID: detailsByID
						)
						
						breakdownSection(report)
					} else if isLoadingDisk {
						loadingCard
					}
					
					if accountIDs.count == 1 {
						singleAccountHintCard
					}
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Merged Career")
		.navigationBarTitleDisplayMode(.inline)
		.onAppear {
			seedFromCacheIfAvailable(accountIDs: accountIDs)
		}
		.task(id: accountIDs) {
			await loadSnapshots(accountIDs: accountIDs)
		}
		.task(id: filterKey) {
			await recomputeReport(currentActID: currentActID)
		}
	}
	
	struct MergedHubContext {
		var primaryUser: User
		var orderedIDs: [User.ID]
		var activeIDSet: Set<User.ID>
		var mergedUpdates: [CompetitiveUpdate]
		var mergedDetails: [MatchDetails]
		var mergedMatchList: MatchList
		var knownByUser: [User.ID: [Match.ID]]
		var accoladesReport: AccoladesReport
	}

	private func buildMergedHubContext() -> MergedHubContext {
		let activeSnapshots = snapshots.filter {
			selectedAccountIDs.isEmpty || selectedAccountIDs.contains($0.id)
		}
		let orderedIDs = activeSnapshots.map(\.id)
		let primarySnap = activeSnapshots.first(where: \.isActive) ?? activeSnapshots.first
		let primaryUser = primarySnap?.user ?? User(
			id: primarySnap?.id ?? accountManager.activeAccount?.id ?? User.ID(),
			gameName: "Merged",
			tagLine: "Career"
		)
		var seenUpdateIDs: Set<Match.ID> = []
		var mergedUpdates: [CompetitiveUpdate] = []
		for snap in activeSnapshots {
			for match in snap.matchList?.matches ?? [] where seenUpdateIDs.insert(match.id).inserted {
				mergedUpdates.append(match)
			}
		}
		mergedUpdates.sort { $0.startTime > $1.startTime }
		return MergedHubContext(
			primaryUser: primaryUser,
			orderedIDs: orderedIDs,
			activeIDSet: Set(orderedIDs),
			mergedUpdates: mergedUpdates,
			mergedDetails: mergedUpdates.compactMap { detailsByID[$0.id] },
			mergedMatchList: MatchList(userID: primaryUser.id, matches: mergedUpdates),
			knownByUser: Dictionary(
				uniqueKeysWithValues: activeSnapshots.map { ($0.id, ($0.matchList?.matches ?? []).map(\.id)) }
			),
			accoladesReport: accoladesCache.mergedReport(
				for: orderedIDs,
				act: seasons?.currentAct(),
				seasons: seasons
			)
		)
	}
	
	private func seedFromCacheIfAvailable(accountIDs: [User.ID]) {
		if !hasSeededSelection, !accountIDs.isEmpty {
			selectedAccountIDs = Set(accountIDs)
			hasSeededSelection = true
		}
		if snapshots.isEmpty,
		   let cached = UnifiedCareerSessionCache.shared.cachedIfFresh(accountIDs: accountIDs) {
			snapshots = cached.snapshots
			detailsByID = cached.detailsByID
			isLoadingDisk = false
		}
	}
	
	private func loadSnapshots(accountIDs: [User.ID]) async {
		if !hasSeededSelection || selectedAccountIDs.isEmpty {
			selectedAccountIDs = Set(accountIDs)
			hasSeededSelection = true
		}
		if let cached = UnifiedCareerSessionCache.shared.cachedIfFresh(accountIDs: accountIDs) {
			snapshots = cached.snapshots
			detailsByID = cached.detailsByID
			isLoadingDisk = false
			for snap in cached.snapshots {
				await accoladesCache.syncMissingMatches(for: snap.id, matchIDs: (snap.matchList?.matches ?? []).map(\.id))
			}
			return
		}
		isLoadingDisk = snapshots.isEmpty
		let activeID = accountManager.activeAccount?.id
		let loaded = await UnifiedCareerAggregator.loadSnapshots(accountIDs: accountIDs, activeID: activeID)
		guard !Task.isCancelled else { return }
		snapshots = loaded.snapshots
		detailsByID = loaded.detailsByID
		isLoadingDisk = false
		UnifiedCareerSessionCache.shared.store(
			accountIDs: accountIDs,
			snapshots: loaded.snapshots,
			detailsByID: loaded.detailsByID
		)
		for snap in loaded.snapshots {
			await accoladesCache.syncMissingMatches(for: snap.id, matchIDs: (snap.matchList?.matches ?? []).map(\.id))
		}
	}
	
	private func recomputeReport(currentActID: Act.ID?) async {
		guard !snapshots.isEmpty else { return }
		let input = UnifiedCareerAggregator.BuildInput(
			snapshots: snapshots,
			detailsByID: detailsByID,
			selectedAccountIDs: selectedAccountIDs.isEmpty ? Set(snapshots.map(\.id)) : selectedAccountIDs,
			queueFilter: queueFilter,
			currentActID: currentActID,
			seasons: seasons
		)
		
		let built = await Task.detached(priority: .userInitiated) {
			UnifiedCareerAggregator.buildReport(input: input)
		}.value
		guard !Task.isCancelled else { return }
		report = built
	}
	
	private var accountFilterBar: some View {
		ScrollView(.horizontal, showsIndicators: false) {
			HStack(spacing: 8) {
				let allSelected = selectedAccountIDs.count == snapshots.count && !snapshots.isEmpty
				Button {
					withAnimation(.easeInOut(duration: Double(0.18))) {
						selectedAccountIDs = Set(snapshots.map(\.id))
					}
				} label: {
					Text("All (\(snapshots.count))")
						.font(.caption.weight(.bold).monospacedDigit())
						.foregroundStyle(allSelected ? .white : .primary)
						.padding(.horizontal, 12)
						.padding(.vertical, 7)
						.background(
							allSelected ? Color.accentColor : Color.secondaryGroupedBackground,
							in: Capsule()
						)
				}
				.buttonStyle(.plain)
				
				ForEach(Array(snapshots.enumerated()), id: \.element.id) { idx, snap in
					let isSelected = selectedAccountIDs.contains(snap.id)
					let tint = accountTint(for: idx)
					Button {
						withAnimation(.easeInOut(duration: Double(0.18))) {
							toggleAccount(snap.id)
						}
					} label: {
						HStack(spacing: 6) {
							Circle()
								.fill(tint)
								.frame(width: 7, height: 7)
							Text(snap.shortName)
								.font(.caption.weight(.semibold))
								.lineLimit(1)
							if snap.isActive {
								Text("ACTIVE")
									.font(.system(size: 8, weight: .black))
									.foregroundStyle(isSelected ? .white.opacity(Double(0.85)) : tint)
							}
						}
						.foregroundStyle(isSelected ? .white : .primary)
						.padding(.horizontal, 11)
						.padding(.vertical, 7)
						.background(
							isSelected ? tint : Color.secondaryGroupedBackground,
							in: Capsule()
						)
					}
					.buttonStyle(.plain)
				}
			}
		}
	}
	
	private func toggleAccount(_ id: User.ID) {
		if selectedAccountIDs.contains(id) {
			if selectedAccountIDs.count > 1 {
				selectedAccountIDs.remove(id)
			}
		} else {
			selectedAccountIDs.insert(id)
		}
	}
}

private struct UnifiedMergedToolsGrid: View {
	let accountCount: Int
	let context: UnifiedCareerView.MergedHubContext
	let detailsByID: [Match.ID: MatchDetails]

	var body: some View {
		LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
			UnifiedMergedStatsTile(context: context)
			UnifiedMergedAccoladesTile(context: context)
			UnifiedMergedRecapsTile(context: context, detailsByID: detailsByID)
			UnifiedMergedStoreTile(accountCount: accountCount)
		}
	}
}

private struct UnifiedMergedStatsTile: View {
	let context: UnifiedCareerView.MergedHubContext

	var body: some View {
		NavigationLink {
			StatisticsView(
				user: context.primaryUser,
				matchList: context.mergedMatchList,
				mergedUserIDs: context.activeIDSet,
				initialMatches: context.mergedDetails
			)
		} label: {
			UnifiedToolTile(
				title: "Merged Stats",
				subtitle: context.mergedDetails.count == 1
					? String(localized: "1 detailed game")
					: String(localized: "\(context.mergedDetails.count) detailed games"),
				icon: "chart.bar.xaxis",
				tint: .valorantBlue
			)
		}
		.buttonStyle(.reconCardPress)
	}
}

private struct UnifiedMergedAccoladesTile: View {
	let context: UnifiedCareerView.MergedHubContext

	var body: some View {
		NavigationLink {
			AccoladesView(
				userID: context.primaryUser.id,
				knownMatchIDs: context.mergedUpdates.map(\.id),
				mergedUserIDs: context.orderedIDs,
				knownMatchIDsByUser: context.knownByUser
			)
		} label: {
			UnifiedToolTile(
				title: "Accolades",
				subtitle: String(localized: "\(context.accoladesReport.totalEarned) earned · \(context.accoladesReport.earnedTypesCount) types"),
				icon: "trophy.fill",
				tint: .valorantGold
			)
		}
		.buttonStyle(.reconCardPress)
	}
}

private struct UnifiedMergedRecapsTile: View {
	let context: UnifiedCareerView.MergedHubContext
	let detailsByID: [Match.ID: MatchDetails]

	var body: some View {
		NavigationLink {
			SessionRecapView(
				userID: context.primaryUser.id,
				mergedUserIDs: context.activeIDSet,
				matches: context.mergedUpdates,
				detailsByID: detailsByID
			)
		} label: {
			UnifiedToolTile(
				title: "Session Recaps",
				subtitle: String(localized: "Coach & fatigue check"),
				icon: "bolt.heart.fill",
				tint: .valorantPositive
			)
		}
		.buttonStyle(.reconCardPress)
	}
}

private struct UnifiedMergedStoreTile: View {
	let accountCount: Int

	var body: some View {
		NavigationLink {
			MultiAccountStoreRadarView()
		} label: {
			UnifiedToolTile(
				title: "Store Radar",
				subtitle: accountCount == 1
					? String(localized: "1 daily shop")
					: String(localized: "\(accountCount) daily shops"),
				icon: "square.stack.3d.up.fill",
				tint: .accentColor
			)
		}
		.buttonStyle(.reconCardPress)
	}
}

private struct UnifiedToolTile: View {
	let title: LocalizedStringKey
	let subtitle: String
	let icon: String
	let tint: Color

	@Environment(\.colorScheme) private var colorScheme

	var body: some View {
		HStack(spacing: 10) {
			Image(systemName: icon)
				.font(.system(size: 14, weight: .bold))
				.foregroundStyle(tint)
				.frame(width: 32, height: 32)
				.background(tint.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
			
			VStack(alignment: .leading, spacing: 2) {
				Text(title)
					.font(.caption.weight(.bold))
					.foregroundStyle(.primary)
					.lineLimit(1)
				Text(subtitle)
					.font(.caption2.monospacedDigit())
					.foregroundStyle(.secondary)
					.lineLimit(1)
			}
			
			Spacer(minLength: 2)
		}
		.padding(10)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: tint)
	}
}

extension UnifiedCareerView {
	private func breakdownSection(_ report: UnifiedCareerReport) -> some View {
		VStack(alignment: .leading, spacing: 12) {
			ReconSegmentedBar(
				options: BreakdownTab.allCases,
				selection: $breakdownTab,
				isScrollable: false,
				label: \.localizedTitle
			)
			
			switch breakdownTab {
			case .matches:
				if report.recentMatches.isEmpty {
					emptySectionMessage("No matches match the current filters.")
				} else {
					let shown = Array(report.recentMatches.prefix(visibleMatchLimit))
					LazyVStack(spacing: 8) {
						ForEach(shown) { item in
							UnifiedMatchRowView(
								item: item,
								tint: accountTint(for: item.colorIndex)
							)
						}
						
						if report.recentMatches.count > visibleMatchLimit {
							Button {
								visibleMatchLimit += 50
							} label: {
								Text("Show More (\(report.recentMatches.count - visibleMatchLimit) remaining)")
									.font(.caption.weight(.bold))
									.foregroundStyle(Color.accentColor)
									.frame(maxWidth: .infinity)
									.padding(.vertical, 10)
									.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
							}
							.buttonStyle(.plain)
						}
					}
				}
				
			case .agents:
				if report.topAgents.isEmpty {
					emptySectionMessage("Open match details on your accounts to unlock combined agent stats.")
				} else {
					LazyVStack(spacing: 8) {
						ForEach(report.topAgents.prefix(15)) { stat in
							UnifiedAgentRowView(stat: stat)
						}
					}
				}
				
			case .maps:
				if report.topMaps.isEmpty {
					emptySectionMessage("Open match details on your accounts to unlock combined map stats.")
				} else {
					LazyVStack(spacing: 8) {
						ForEach(report.topMaps) { stat in
							UnifiedMapRowView(stat: stat)
						}
					}
				}
				
			case .accounts:
				VStack(spacing: 8) {
					ForEach(Array(report.breakdown.enumerated()), id: \.element.id) { idx, row in
						UnifiedAccountBreakdownRowView(
							row: row,
							tint: accountTint(for: idx),
							onSwitchActive: {
								try? accountManager.setActive(row.id)
							}
						)
					}
				}
			}
		}
	}
	
	private var loadingCard: some View {
		HStack(spacing: 10) {
			ProgressView()
			Text("Merging career data across accounts…")
				.font(.subheadline)
				.foregroundStyle(.secondary)
			Spacer()
		}
		.padding(18)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
	}
	
	private var emptyNoAccountsCard: some View {
		VStack(spacing: 10) {
			Image(systemName: "person.2.slash")
				.font(.largeTitle)
				.foregroundStyle(.secondary)
			Text("No Stored Accounts")
				.font(.headline)
			Text("Sign in to at least one account in Settings to view unified career stats.")
				.font(.caption)
				.foregroundStyle(.secondary)
				.multilineTextAlignment(.center)
		}
		.frame(maxWidth: .infinity)
		.padding(24)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
	}
	
	private var singleAccountHintCard: some View {
		HStack(spacing: 10) {
			Image(systemName: "info.circle.fill")
				.foregroundStyle(Color.valorantBlue)
			Text("Add an alt or second account in Settings → Accounts to merge careers here.")
				.font(.caption)
				.foregroundStyle(.secondary)
		}
		.padding(12)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
	}
	
	private func emptySectionMessage(_ message: LocalizedStringKey) -> some View {
		Text(message)
			.font(.caption)
			.foregroundStyle(.secondary)
			.frame(maxWidth: .infinity, alignment: .leading)
			.padding(14)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
	}
}
