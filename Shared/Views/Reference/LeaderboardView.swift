import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct LeaderboardView: View {
	@EnvironmentObject private var accountManager: AccountManager
	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons
	@Environment(\.valorantLoad) private var load
	@Environment(\.colorScheme) private var colorScheme
	@AppStorage(AppSettings.PrivacyKeys.streamerMode) private var streamerMode = false
	
	private let regions: [(id: String, name: String)] = [
		("eu", String(localized: "Europe")),
		("na", String(localized: "North America")),
		("ap", String(localized: "Asia Pacific")),
		("kr", String(localized: "Korea")),
		("br", String(localized: "Brazil")),
		("latam", String(localized: "Latin America")),
	]
	
	@State private var selectedRegion = "eu"
	@State private var selectedSeasonID: Season.ID?
	@State private var query = ""
	@State private var submittedQuery = ""
	@State private var hasInitializedFilters = false
	@State private var reloadToken = 0
	@State private var fetchGeneration = 0
	@State private var leaderboard: Leaderboard?
	@State private var topThreeRows: [PreparedLeaderboardRow] = []
	@State private var listRows: [PreparedLeaderboardRow] = []
	@State private var seenEntryIDs: Set<String> = []
	@State private var isLoading = false
	@State private var isLoadingMore = false
	@State private var hasReachedEnd = false
	@State private var paginationError: String?
	@State private var paginationTask: Task<Void, Never>?
	@State private var errorMessage: String?
	@State private var selectedPlayerID: User.ID?
	
	private struct QueryKey: Equatable {
		let region: String
		let seasonID: Season.ID?
		let query: String
		let reloadToken: Int
	}
	
	private var queryKey: QueryKey {
		QueryKey(
			region: selectedRegion,
			seasonID: selectedSeasonID,
			query: submittedQuery,
			reloadToken: reloadToken
		)
	}
	
	private var activeAct: Act? {
		selectedSeasonID.flatMap { assets?.seasons.acts[$0] } ?? seasons?.currentAct()
	}
	
	var body: some View {
		let currentAct = activeAct
		
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 0) {
				searchBar
					.padding(.bottom, 14)
				
				metadataHeader(act: currentAct)
					.padding(.bottom, 14)
				
				if isLoading && leaderboard == nil {
					loadingSkeletonCard
						.transition(.opacity)
				} else if let errorMessage, leaderboard == nil {
					VStack(spacing: 8) {
						Text(errorMessage)
							.font(.subheadline)
							.foregroundStyle(Color.valorantRed)
							.multilineTextAlignment(.center)
						Button("Retry") {
							reloadToken &+= 1
						}
						.buttonStyle(.bordered)
					}
					.frame(maxWidth: .infinity)
					.padding(20)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
					.transition(.opacity)
				} else if let leaderboard {
					if leaderboard.players.isEmpty {
						Text("No players found.")
							.font(.subheadline)
							.foregroundStyle(.secondary)
							.frame(maxWidth: .infinity)
							.padding(.vertical, 40)
							.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
							.transition(.opacity)
					} else {
						if !topThreeRows.isEmpty {
							podiumSection(topThree: topThreeRows)
								.padding(.bottom, 14)
						}
						
						if !listRows.isEmpty {
							if !topThreeRows.isEmpty {
								ReconSectionHeader("Rankings", systemImage: "list.number")
									.padding(.bottom, 8)
							}
							
							let totalCount = listRows.count
							let prefetchThreshold = max(0, totalCount - 15)
							ForEach(listRows) { rowModel in
								let rowContent = LeaderboardEntryRow(
									model: rowModel,
									streamerMode: streamerMode
								)
								.equatable()
								
								Group {
									if rowModel.isNavigable, let puuid = rowModel.entry.puuid {
										Button {
											selectedPlayerID = puuid
										} label: {
											rowContent
										}
										.buttonStyle(.tactileRow)
									} else {
										rowContent
									}
								}
								.reconGroupedRow(
									position: .forIndex(rowModel.listIndex, count: totalCount),
									radius: AppRadius.largeCard,
									colorScheme: colorScheme,
									dividerLeadingInset: 88
								)
								.onAppear {
									if rowModel.listIndex >= prefetchThreshold {
										loadNextPageIfNeeded()
									}
								}
							}
						}
					}
					
					if canShowPaginationFooter(for: leaderboard) {
						paginationFooter
							.padding(.top, 14)
					}
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 10)
			.skeletonCrossfade(value: isLoading && leaderboard == nil)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationDestination(
			isPresented: Binding(
				get: { selectedPlayerID != nil },
				set: { if !$0 { selectedPlayerID = nil } }
			)
		) {
			if let selectedPlayerID {
				MatchListView(userID: selectedPlayerID)
			}
		}
		.refreshable {
			await fetchInitialPage()
		}
		.navigationTitle("Leaderboard")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .navigationBarTrailing) {
				AsyncButton {
					await fetchInitialPage()
				} label: {
					if isLoading {
						ProgressView()
							.controlSize(.small)
					} else {
						Image(systemName: "arrow.clockwise")
					}
				}
				.disabled(isLoading)
				.accessibilityLabel("Refresh Leaderboard")
			}
		}
		.task(id: queryKey) {
			paginationTask?.cancel()
			paginationTask = nil
			if !hasInitializedFilters {
				hasInitializedFilters = true
				let defaultRegion = accountManager.activeAccount?.location.region
				let defaultSeason = seasons?.currentAct()?.id ?? assets?.seasons.actsInOrder.last?.id
				var didAdjustDefaults = false
				if let defaultRegion, defaultRegion != selectedRegion {
					selectedRegion = defaultRegion
					didAdjustDefaults = true
				}
				if selectedSeasonID == nil, let defaultSeason {
					selectedSeasonID = defaultSeason
					didAdjustDefaults = true
				}
				if didAdjustDefaults {
					return
				}
			}
			await fetchInitialPage()
		}
		.onChange(of: assets?.version) { _ in
			rebuildPreparedRowsFromCurrentLeaderboard()
		}
		.onDisappear {
			paginationTask?.cancel()
			paginationTask = nil
		}
	}
	
	private var loadingSkeletonCard: some View {
		VStack(spacing: 0) {
			ForEach(0..<8, id: \.self) { index in
				if index > 0 {
					Divider().padding(.leading, 88)
				}
				HStack(spacing: 8) {
					RoundedRectangle(cornerRadius: 6, style: .continuous)
						.fill(Color.secondary.opacity(Double(0.16)))
						.frame(width: 34, height: 22)
					
					RoundedRectangle(cornerRadius: 8, style: .continuous)
						.fill(Color.secondary.opacity(Double(0.16)))
						.frame(width: 36, height: 36)
					
					VStack(alignment: .leading, spacing: 3) {
						HStack(alignment: .firstTextBaseline, spacing: 6) {
							Text("PlayerNameWithLong")
								.font(.subheadline.weight(.bold))
								.lineLimit(1)
							Spacer(minLength: 6)
							Text("000 RR")
								.font(.subheadline.weight(.semibold).monospacedDigit())
						}
						HStack(alignment: .center, spacing: 6) {
							Text("#TAG")
								.font(.caption)
								.foregroundStyle(.secondary)
							Spacer(minLength: 6)
							Text("00 W")
								.font(.caption.monospacedDigit())
								.foregroundStyle(.secondary)
						}
					}
				}
				.padding(.horizontal, 10)
				.padding(.vertical, 10)
			}
		}
		.redacted(reason: .placeholder)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		.accessibilityLabel("Loading leaderboard")
	}
	
	private func canShowPaginationFooter(for leaderboard: Leaderboard) -> Bool {
		let loadedEnd = leaderboard.startIndex + leaderboard.players.count
		return submittedQuery.isEmpty && !hasReachedEnd && loadedEnd < leaderboard.totalPlayers
	}
	
	@ViewBuilder
	private var paginationFooter: some View {
		if isLoadingMore {
			HStack(spacing: 8) {
				ProgressView()
					.controlSize(.small)
				Text("Loading more...")
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.secondary)
			}
			.frame(maxWidth: .infinity)
			.padding(.vertical, 12)
			.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme)
		} else if let paginationError {
			VStack(spacing: 8) {
				Text(paginationError)
					.font(.caption)
					.foregroundStyle(Color.valorantRed)
					.multilineTextAlignment(.center)
				Button {
					loadNextPageIfNeeded(force: true)
				} label: {
					Text("Load Next 100")
						.font(.subheadline.weight(.semibold))
						.frame(maxWidth: .infinity)
						.padding(.vertical, 10)
						.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme)
				}
				.buttonStyle(.tactileRow)
			}
		} else {
			Button {
				loadNextPageIfNeeded(force: true)
			} label: {
				Text("Load Next 100")
					.font(.subheadline.weight(.semibold))
					.frame(maxWidth: .infinity)
					.padding(.vertical, 12)
					.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme)
			}
			.buttonStyle(.tactileRow)
			.onAppear {
				loadNextPageIfNeeded()
			}
		}
	}
	
	private var currentRegionName: String {
		regions.first(where: { $0.id == selectedRegion })?.name ?? selectedRegion.uppercased()
	}
	
	private var searchBar: some View {
		HStack(spacing: 8) {
			Image(systemName: "magnifyingglass")
				.foregroundStyle(.secondary)
			TextField("Search players...", text: $query)
				.textInputAutocapitalization(.never)
				.autocorrectionDisabled()
				.submitLabel(.search)
				.onSubmit {
					submittedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
					reloadToken &+= 1
				}
			if !query.isEmpty {
				Button {
					query = ""
					submittedQuery = ""
					reloadToken &+= 1
				} label: {
					Image(systemName: "xmark.circle.fill")
						.foregroundStyle(.secondary)
				}
				.buttonStyle(.plain)
			}
		}
		.padding(.horizontal, 14)
		.padding(.vertical, 10)
		.background(Color.secondaryGroupedBackground, in: Capsule())
		.overlay {
			Capsule()
				.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.5)
		}
	}
	
	private func podiumSection(topThree: [PreparedLeaderboardRow]) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("Top 3 Radiant", systemImage: "crown.fill", tint: .valorantGold)
			
			HStack(alignment: .bottom, spacing: 8) {
				if topThree.count >= 2 {
					podiumCard(model: topThree[1], rank: 2, isCenter: false)
				}
				if let first = topThree.first {
					podiumCard(model: first, rank: 1, isCenter: true)
				}
				if topThree.count >= 3 {
					podiumCard(model: topThree[2], rank: 3, isCenter: false)
				}
			}
		}
	}
	
	@ViewBuilder
	private func podiumCard(model: PreparedLeaderboardRow, rank: Int, isCenter: Bool) -> some View {
		let entry = model.entry
		let accent = LeaderboardColors.podiumAccent(for: rank)
		let cardBody = VStack(spacing: 6) {
			if isCenter {
				Image(systemName: "crown.fill")
					.font(.caption.weight(.bold))
					.foregroundStyle(accent)
			}
			
			ZStack(alignment: .bottomTrailing) {
				PlayerCardImage.small(entry.playerCardID)
					.frame(width: isCenter ? 54 : 44, height: isCenter ? 54 : 44)
					.clipShape(RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
					.overlay {
						RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous)
							.strokeBorder(accent.opacity(Double(0.7)), lineWidth: 1.5)
					}
				
				Text("#\(rank)")
					.font(.system(size: 9, weight: .black).monospacedDigit())
					.foregroundStyle(.white)
					.padding(.horizontal, 5)
					.padding(.vertical, 2)
					.background(accent, in: Capsule())
					.offset(x: 4, y: 4)
			}
			.padding(.bottom, 2)
			
			Group {
				if let gameName = entry.gameName, !gameName.isEmpty, !entry.isAnonymized {
					Text(streamerMode ? "•••••" : gameName)
				} else {
					Text("Secret Agent")
				}
			}
			.font(.caption.weight(.bold))
			.foregroundStyle(.primary)
			.lineLimit(1)
			.minimumScaleFactor(0.78)
			
			Text("\(entry.rankedRating.formatted()) RR")
				.font(.caption2.weight(.heavy).monospacedDigit())
				.foregroundStyle(accent)
				.lineLimit(1)
			
			Text("\(entry.numberOfWins) W")
				.font(.caption2.monospacedDigit())
				.foregroundStyle(.secondary)
				.lineLimit(1)
		}
		.frame(maxWidth: .infinity)
		.padding(.horizontal, 8)
		.padding(.vertical, isCenter ? 14 : 10)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: accent)
		
		if model.isNavigable, let puuid = entry.puuid {
			Button {
				selectedPlayerID = puuid
			} label: {
				cardBody
			}
			.buttonStyle(.reconCardPress)
		} else {
			cardBody
		}
	}
	
	private func metadataHeader(act: Act?) -> some View {
		ScrollView(.horizontal, showsIndicators: false) {
			HStack(spacing: 8) {
				Menu {
					Picker("Region", selection: $selectedRegion) {
						ForEach(regions, id: \.id) { region in
							Text(region.name).tag(region.id)
						}
					}
				} label: {
					HStack(spacing: 5) {
						Image(systemName: "globe")
							.foregroundStyle(.tint)
						Text(currentRegionName)
							.foregroundStyle(.primary)
						Image(systemName: "chevron.up.chevron.down")
							.font(.caption2.weight(.semibold))
							.foregroundStyle(.secondary)
					}
					.font(.caption.weight(.semibold))
					.padding(.horizontal, 11)
					.padding(.vertical, 7)
					.background(Color.secondaryGroupedBackground, in: Capsule())
					.overlay {
						Capsule()
							.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.75)
					}
				}
				
				if let acts = assets?.seasons.actsInOrder.reversed(), !acts.isEmpty {
					Menu {
						Picker("Act", selection: $selectedSeasonID) {
							ForEach(Array(acts.prefix(15))) { act in
								Text(act.nameWithEpisode).tag(Optional(act.id))
							}
						}
					} label: {
						HStack(spacing: 5) {
							Image(systemName: "calendar")
								.foregroundStyle(.tint)
							Text(act?.nameWithEpisode ?? String(localized: "Current Act"))
								.foregroundStyle(.primary)
								.lineLimit(1)
							Image(systemName: "chevron.up.chevron.down")
								.font(.caption2.weight(.semibold))
								.foregroundStyle(.secondary)
						}
						.font(.caption.weight(.semibold))
						.padding(.horizontal, 11)
						.padding(.vertical, 7)
						.background(Color.secondaryGroupedBackground, in: Capsule())
						.overlay {
							Capsule()
								.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.75)
						}
					}
				}
				
				if let leaderboard {
					Text("\(leaderboard.totalPlayers.formatted()) Players")
						.font(.caption.weight(.medium).monospacedDigit())
						.foregroundStyle(.secondary)
						.padding(.leading, 4)
				} else if isLoading {
					Text("Loading...")
						.font(.caption.weight(.medium))
						.foregroundStyle(.secondary)
						.padding(.leading, 4)
				}
			}
			.padding(.horizontal, 2)
		}
	}
	
	private func fetchInitialPage() async {
		guard let client = accountManager.activeAccount?.client else {
			errorMessage = String(localized: "Sign in to view competitive leaderboards.")
			return
		}
		guard let seasonID = selectedSeasonID ?? seasons?.currentAct()?.id ?? assets?.seasons.actsInOrder.last?.id else {
			return
		}
		paginationTask?.cancel()
		paginationTask = nil
		isLoadingMore = false
		hasReachedEnd = false
		paginationError = nil
		
		fetchGeneration += 1
		let gen = fetchGeneration
		isLoading = true
		errorMessage = nil
		defer {
			if gen == fetchGeneration {
				isLoading = false
			}
		}
		
		do {
			let fetched = try await client.getLeaderboard(
				region: selectedRegion,
				queueID: .competitive,
				seasonID: seasonID,
				startIndex: 0,
				size: 100,
				query: submittedQuery.isEmpty ? nil : submittedQuery
			)
			guard !Task.isCancelled, gen == fetchGeneration else { return }
			leaderboard = fetched
			hasReachedEnd = fetched.players.isEmpty || (fetched.startIndex + fetched.players.count) >= fetched.totalPlayers
			rebuildPreparedRowsFromCurrentLeaderboard()
		} catch {
			guard !Task.isCancelled, gen == fetchGeneration else { return }
			if error is CancellationError || (error as? URLError)?.code == .cancelled {
				return
			}
			errorMessage = error.localizedDescription
		}
	}
	
	private func loadNextPageIfNeeded(force: Bool = false) {
		guard !isLoading,
			  !isLoadingMore,
			  !hasReachedEnd,
			  submittedQuery.isEmpty,
			  let leaderboard else { return }
		if !force && paginationError != nil {
			return
		}
		let nextStart = leaderboard.startIndex + leaderboard.players.count
		guard nextStart < leaderboard.totalPlayers else {
			hasReachedEnd = true
			return
		}
		paginationTask?.cancel()
		paginationTask = Task {
			await fetchNextPage(startIndex: nextStart)
		}
	}
	
	private func fetchNextPage(startIndex: Int) async {
		guard let client = accountManager.activeAccount?.client else { return }
		guard let seasonID = selectedSeasonID ?? seasons?.currentAct()?.id ?? assets?.seasons.actsInOrder.last?.id else {
			return
		}
		let gen = fetchGeneration
		isLoadingMore = true
		paginationError = nil
		defer {
			if gen == fetchGeneration {
				isLoadingMore = false
				paginationTask = nil
			}
		}
		
		do {
			let fetched = try await client.getLeaderboard(
				region: selectedRegion,
				queueID: .competitive,
				seasonID: seasonID,
				startIndex: startIndex,
				size: 100,
				query: nil
			)
			guard !Task.isCancelled, gen == fetchGeneration, var existing = leaderboard else { return }
			let nextTotal = fetched.totalPlayers
			existing.totalPlayers = nextTotal
			
			if fetched.players.isEmpty {
				leaderboard = existing
				hasReachedEnd = true
				return
			}
			
			var updatedSeen = seenEntryIDs
			var newEntries: [Leaderboard.Entry] = []
			newEntries.reserveCapacity(fetched.players.count)
			for entry in fetched.players where updatedSeen.insert(entry.id).inserted {
				newEntries.append(entry)
			}
			
			existing.players.append(contentsOf: fetched.players)
			leaderboard = existing
			seenEntryIDs = updatedSeen
			
			let act = activeAct
			let prepared = prepareRows(from: newEntries, startListIndex: listRows.count, act: act)
			listRows.append(contentsOf: prepared)
			
			if (existing.startIndex + existing.players.count) >= nextTotal {
				hasReachedEnd = true
			}
		} catch {
			guard !Task.isCancelled, gen == fetchGeneration else { return }
			if error is CancellationError || (error as? URLError)?.code == .cancelled {
				return
			}
			paginationError = error.localizedDescription
		}
	}
	
	private func rebuildPreparedRowsFromCurrentLeaderboard() {
		guard let leaderboard else {
			topThreeRows = []
			listRows = []
			seenEntryIDs = []
			return
		}
		let act = activeAct
		var unique: [Leaderboard.Entry] = []
		unique.reserveCapacity(leaderboard.players.count)
		var seen: Set<String> = []
		for entry in leaderboard.players where seen.insert(entry.id).inserted {
			unique.append(entry)
		}
		seenEntryIDs = seen
		
		let showPodium = submittedQuery.isEmpty && leaderboard.startIndex == 0 && unique.count >= 3
		if showPodium {
			topThreeRows = prepareRows(from: Array(unique.prefix(3)), startListIndex: 0, act: act)
			listRows = prepareRows(from: Array(unique.dropFirst(3)), startListIndex: 0, act: act)
		} else {
			topThreeRows = []
			listRows = prepareRows(from: unique, startListIndex: 0, act: act)
		}
	}
	
	private func prepareRows(
		from entries: [Leaderboard.Entry],
		startListIndex: Int,
		act: Act?
	) -> [PreparedLeaderboardRow] {
		let titles = assets?.playerTitles
		var tierIconCache: [Int: AssetImage?] = [:]
		return entries.enumerated().map { offset, entry in
			let resolvedTitle = entry.titleID.flatMap { titles?[$0]?.titleText }
			let cleanTitle = (resolvedTitle?.isEmpty == false) ? resolvedTitle : nil
			let tierIcon: AssetImage?
			if let cached = tierIconCache[entry.competitiveTier] {
				tierIcon = cached
			} else {
				let icon = seasons?.tierInfo(number: entry.competitiveTier, in: act)?.icon
				tierIconCache[entry.competitiveTier] = icon
				tierIcon = icon
			}
			return PreparedLeaderboardRow(
				id: entry.id,
				listIndex: startListIndex + offset,
				entry: entry,
				titleText: cleanTitle,
				tierIcon: tierIcon,
				isNavigable: entry.puuid != nil && !entry.isAnonymized
			)
		}
	}
}

private struct PreparedLeaderboardRow: Identifiable, Equatable {
	let id: String
	let listIndex: Int
	let entry: Leaderboard.Entry
	let titleText: String?
	let tierIcon: AssetImage?
	let isNavigable: Bool
	
	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.id == rhs.id
			&& lhs.listIndex == rhs.listIndex
			&& lhs.entry.leaderboardRank == rhs.entry.leaderboardRank
			&& lhs.entry.rankedRating == rhs.entry.rankedRating
			&& lhs.entry.numberOfWins == rhs.entry.numberOfWins
			&& lhs.entry.competitiveTier == rhs.entry.competitiveTier
			&& lhs.entry.playerCardID == rhs.entry.playerCardID
			&& lhs.entry.gameName == rhs.entry.gameName
			&& lhs.entry.tagLine == rhs.entry.tagLine
			&& lhs.entry.isAnonymized == rhs.entry.isAnonymized
			&& lhs.titleText == rhs.titleText
			&& lhs.tierIcon == rhs.tierIcon
			&& lhs.isNavigable == rhs.isNavigable
	}
}

private struct LeaderboardEntryRow: View, Equatable {
	let model: PreparedLeaderboardRow
	let streamerMode: Bool
	
	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.model == rhs.model && lhs.streamerMode == rhs.streamerMode
	}
	
	var body: some View {
		let entry = model.entry
		HStack(spacing: 8) {
			rankBadge(for: entry.leaderboardRank)
				.frame(width: 34, alignment: .center)
			
			PlayerCardImage.small(entry.playerCardID)
				.frame(width: 36, height: 36)
				.clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
			
			VStack(alignment: .leading, spacing: 3) {
				HStack(alignment: .firstTextBaseline, spacing: 6) {
					if let gameName = entry.gameName, !gameName.isEmpty, !entry.isAnonymized {
						Text(streamerMode ? "•••••" : gameName)
							.font(.subheadline.weight(.bold))
							.foregroundStyle(.primary)
							.lineLimit(1)
							.minimumScaleFactor(0.85)
							.layoutPriority(1)
					} else {
						Text("Secret Agent")
							.font(.subheadline.weight(.bold))
							.foregroundStyle(.primary)
							.lineLimit(1)
							.layoutPriority(1)
					}
					
					Spacer(minLength: 6)
					
					Text("\(entry.rankedRating.formatted()) RR")
						.font(.subheadline.weight(.semibold).monospacedDigit())
						.foregroundStyle(.primary)
						.lineLimit(1)
						.layoutPriority(2)
				}
				
				HStack(alignment: .center, spacing: 6) {
					HStack(spacing: 4) {
						if !entry.isAnonymized, let tagLine = entry.tagLine, !tagLine.isEmpty {
							Text(streamerMode ? "#••••" : "#\(tagLine)")
								.font(.caption)
								.foregroundStyle(.secondary)
								.lineLimit(1)
								.layoutPriority(1)
						}
						
						if let titleText = model.titleText {
							if !entry.isAnonymized, let tagLine = entry.tagLine, !tagLine.isEmpty {
								Text("·")
									.font(.caption)
									.foregroundStyle(.tertiary)
							}
							Text(titleText)
								.font(.caption)
								.foregroundStyle(.tertiary)
								.lineLimit(1)
						}
					}
					
					Spacer(minLength: 6)
					
					HStack(spacing: 4) {
						if let tierIcon = model.tierIcon {
							tierIcon.view(shouldLoadImmediately: true, bucket: .icon)
								.scaledToFit()
								.frame(width: 18, height: 18)
						} else {
							Circle()
								.opacity(Double(0.1))
								.frame(width: 18, height: 18)
						}
						
						Text("\(entry.numberOfWins) W")
							.font(.caption.monospacedDigit())
							.foregroundStyle(.secondary)
							.lineLimit(1)
					}
					.layoutPriority(2)
				}
			}
			
			Image(systemName: "chevron.right")
				.font(.caption2.weight(.semibold))
				.foregroundStyle(.tertiary)
				.opacity(model.isNavigable ? Double(1) : Double(0))
		}
		.padding(.horizontal, 10)
		.padding(.vertical, 10)
		.contentShape(Rectangle())
	}
	
	@ViewBuilder
	private func rankBadge(for rank: Int) -> some View {
		let accent = rankAccentColor(rank)
		if let accent {
			Text("#\(rank)")
				.font(.caption.weight(.heavy).monospacedDigit())
				.foregroundStyle(accent)
				.lineLimit(1)
				.minimumScaleFactor(0.7)
				.padding(.horizontal, 5)
				.padding(.vertical, 3)
				.background(accent.opacity(Double(0.15)), in: Capsule())
		} else {
			Text("\(rank)")
				.font(.subheadline.weight(.bold).monospacedDigit())
				.foregroundStyle(.secondary)
				.lineLimit(1)
				.minimumScaleFactor(0.65)
		}
	}
	
	private func rankAccentColor(_ rank: Int) -> Color? {
		switch rank {
		case 1, 2, 3: return LeaderboardColors.podiumAccent(for: rank)
		default: return nil
		}
	}
}

private enum LeaderboardColors {
	static let silver = Color(red: Double(0.68), green: Double(0.74), blue: Double(0.82))
	
	static func podiumAccent(for rank: Int) -> Color {
		switch rank {
		case 1: return .valorantGold
		case 2: return silver
		default: return .orange
		}
	}
}
