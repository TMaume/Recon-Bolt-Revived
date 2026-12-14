import SwiftUI
import ValorantAPI

struct UnifiedCareerView: View {
	private enum BreakdownTab: String, CaseIterable, Identifiable {
		case matches = "Matches"
		case agents = "Agents"
		case maps = "Maps"
		var id: String { rawValue }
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
						label: { $0.title }
					)
					
					if let report {
						UnifiedCareerHeroCard(report: report)
						
						breakdownSection(report)
						
						storeRadarBanner(accountCount: accountIDs.count)
						
						accountsBreakdownSection(report)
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
	
	private func storeRadarBanner(accountCount: Int) -> some View {
		NavigationLink {
			MultiAccountStoreRadarView()
		} label: {
			HStack(spacing: 12) {
				Image(systemName: "square.stack.3d.up.fill")
					.font(.system(size: 15, weight: .bold))
					.foregroundStyle(Color.accentColor)
					.frame(width: 34, height: 34)
					.background(Color.accentColor.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
				
				VStack(alignment: .leading, spacing: 2) {
					Text("Multi-Account Store Radar")
						.font(.subheadline.weight(.bold))
						.foregroundStyle(.primary)
					Text("Compare daily offers & wishlist hits across \(accountCount) accounts")
						.font(.caption2)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
				
				Spacer()
				
				Image(systemName: "chevron.right")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.tertiary)
			}
			.padding(12)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: .accentColor)
		}
		.buttonStyle(.reconCardPress)
	}
	
	private func accountsBreakdownSection(_ report: UnifiedCareerReport) -> some View {
		VStack(alignment: .leading, spacing: 10) {
			ReconSectionHeader("Linked Accounts", systemImage: "person.2.fill", tint: .valorantBlue)
			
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
	
	private func breakdownSection(_ report: UnifiedCareerReport) -> some View {
		VStack(alignment: .leading, spacing: 12) {
			ReconSegmentedBar(
				options: BreakdownTab.allCases,
				selection: $breakdownTab,
				isScrollable: false,
				label: { $0.rawValue }
			)
			
			switch breakdownTab {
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
	
	private func emptySectionMessage(_ message: String) -> some View {
		Text(message)
			.font(.caption)
			.foregroundStyle(.secondary)
			.frame(maxWidth: .infinity, alignment: .leading)
			.padding(14)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
	}
}
