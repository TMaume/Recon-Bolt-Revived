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

	@State private var detailsByID: [Match.ID: MatchDetails] = [:]
	@State private var actOptions: [ActWrappedActOption] = []
	@State private var selectedActID: Act.ID?
	@State private var report: ActWrappedReport?
	@State private var isLoading = true
	@State private var isSyncingMissing = false
	@State private var currentSlide = 0
	@State private var isShowingShareSheet = false

	private let slideTitles = [
		"Overview",
		"Combat",
		"Agents",
		"Maps",
		"Highlights",
		"Legacy",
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

			if isLoading && report == nil {
				VStack(spacing: 12) {
					ProgressView()
						.tint(.white)
					Text("Building Act Wrapped...")
						.font(.subheadline)
						.foregroundStyle(.white.opacity(Double(0.75)))
				}
			} else if let report {
				storyStage(report: report)
			} else {
				emptyStateView
			}
		}
		.preferredColorScheme(.dark)
		.navigationTitle("Act Wrapped")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItemGroup(placement: .topBarTrailing) {
				if !actOptions.isEmpty {
					actSelectorMenu
				}

				if report != nil {
					Button {
						isShowingShareSheet = true
					} label: {
						Image(systemName: "square.and.arrow.up")
							.foregroundStyle(Color.accentColor)
					}
				}
			}
		}
		.sheet(isPresented: $isShowingShareSheet) {
			if let report {
				ActWrappedShareSheet(report: report, user: user, cardID: identity?.cardID)
			}
		}
		.withLocalData($user, id: userID)
		.withLocalData($identity, id: userID)
		.withLocalData($summary, id: userID, shouldAutoUpdate: true)
		.withLocalData($matchList, id: userID, shouldAutoUpdate: true)
		.task(id: "\(userID)|\(activeMatches.count)|\(seasons?.currentAct()?.id.description ?? "")") {
			await loadDiskAndBuild()
		}
		.onChange(of: selectedActID) { _ in
			Task {
				await rebuildCurrentAct()
			}
		}
	}

	private var actSelectorMenu: some View {
		Menu {
			Picker("Select Act", selection: $selectedActID) {
				ForEach(actOptions) { option in
					Text("\(option.act.shortDisplayLabel) (\(option.totalCount))")
						.tag(Optional(option.id))
				}
			}
		} label: {
			HStack(spacing: 4) {
				Text(report?.actTitle ?? "Act")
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

			TabView(selection: $currentSlide) {
				ActWrappedOverviewSlide(report: report, user: user, identity: identity).tag(0)
				ActWrappedCombatSlide(report: report).tag(1)
				ActWrappedAgentSlide(report: report).tag(2)
				ActWrappedMapsSlide(report: report).tag(3)
				ActWrappedHighlightsSlide(report: report).tag(4)
				ActWrappedSummarySlide(report: report) {
					isShowingShareSheet = true
				}
				.tag(5)
			}
			.tabViewStyle(.page(indexDisplayMode: .never))

			ActWrappedFooterControls(
				currentSlide: $currentSlide,
				slideTitles: slideTitles,
				onShare: { isShowingShareSheet = true }
			)
		}
		.padding(.top, 8)
		.padding(.bottom, 10)
	}

	private var storyProgressBar: some View {
		HStack(spacing: 5) {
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

	private var ambientBackground: some View {
		let topTint: Color = {
			switch currentSlide {
			case 0: return Color(red: 0.28, green: 0.08, blue: 0.14)
			case 1: return Color(red: 0.30, green: 0.10, blue: 0.08)
			case 2: return Color(red: 0.10, green: 0.16, blue: 0.32)
			case 3: return Color(red: 0.07, green: 0.24, blue: 0.20)
			case 4: return Color(red: 0.28, green: 0.20, blue: 0.07)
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
				.foregroundStyle(Color.accentColor)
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
		let ids = activeMatches.map(\.id)
		var workingMap = detailsByID
		if !ids.isEmpty {
			let missingIDs = ids.filter { workingMap[$0] == nil }
			if !missingIDs.isEmpty {
				let loaded = await LocalDataProvider.shared.matchDetailsManager.loadFromDiskOnly(for: missingIDs)
				for match in loaded {
					workingMap[match.id] = match
				}
			}
		}
		guard !Task.isCancelled else { return }
		detailsByID = workingMap

		let matchesSnapshot = activeMatches
		let summarySnapshot = summary
		let seasonsSnapshot = seasons
		let computedOptions = await Task.detached(priority: .userInitiated) {
			ActWrappedBuilder.availableActs(
				matches: matchesSnapshot,
				detailsByID: workingMap,
				summary: summarySnapshot,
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
		let uid = userID
		let shopDays: Int = {
			guard let store = shopHistoryStore else { return 0 }
			return store.days.count { day in
				guard day.accountID == uid else { return false }
				if let resolvedAct {
					return resolvedAct.timeSpan.contains(day.date)
				}
				return true
			}
		}()

		let input = ActWrappedBuildInput(
			userID: uid,
			act: resolvedAct,
			matches: activeMatches,
			detailsByID: detailsByID,
			summary: summary,
			seasons: seasons,
			shopDaysInAct: shopDays
		)
		let built = await Task.detached(priority: .userInitiated) {
			ActWrappedBuilder.build(input)
		}.value
		guard !Task.isCancelled else { return }
		report = built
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
				.foregroundStyle(Color.accentColor)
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
						.background(Color.accentColor, in: Capsule())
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

			Text("\(slideTitles[currentSlide]) · \(currentSlide + 1)/\(slideTitles.count)")
				.font(.caption.weight(.bold).monospacedDigit())
				.foregroundStyle(.white.opacity(Double(0.65)))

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
					.background(Color.accentColor, in: Capsule())
				}
				.buttonStyle(.plain)
			} else {
				Button(action: onShare) {
					Label("Share", systemImage: "square.and.arrow.up")
						.font(.caption.weight(.bold))
						.foregroundStyle(.white)
						.padding(.horizontal, 14)
						.padding(.vertical, 7)
						.background(Color.accentColor, in: Capsule())
				}
				.buttonStyle(.plain)
			}
		}
		.padding(.horizontal, 18)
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
			} else {
				ProgressView("Loading Act Wrapped…")
					.frame(maxWidth: .infinity, maxHeight: .infinity)
					.background(Color.groupedBackground.ignoresSafeArea())
					.navigationTitle("Act Wrapped")
					.navigationBarTitleDisplayMode(.inline)
			}
		}
		.withLocalData($matchList, id: userID, shouldAutoUpdate: true)
	}
}
