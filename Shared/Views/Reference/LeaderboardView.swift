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
	@State private var isLoading = false
	@State private var errorMessage: String?
	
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
			VStack(spacing: 14) {
				searchBar
				
				metadataHeader(act: currentAct)
				
				Group {
					if isLoading && leaderboard == nil {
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
						.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
						.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
						.accessibilityLabel("Loading leaderboard")
						.transition(.opacity)
					} else if let errorMessage {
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
						.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
						.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
						.transition(.opacity)
					} else if let leaderboard {
						if leaderboard.players.isEmpty {
							Text("No players found.")
								.font(.subheadline)
								.foregroundStyle(.secondary)
								.frame(maxWidth: .infinity)
								.padding(.vertical, 40)
								.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
								.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
								.transition(.opacity)
						} else {
							LazyVStack(spacing: 0) {
								ForEach(leaderboard.players.indexed(), id: \.element.id) { index, entry in
									let tierInfo = seasons?.tierInfo(number: entry.competitiveTier, in: currentAct)
									let titleText = entry.titleID.flatMap { assets?.playerTitles[$0]?.titleText }
									let row = LeaderboardEntryRow(
										entry: entry,
										titleText: titleText?.isEmpty == true ? nil : titleText,
										tierInfo: tierInfo,
										showChevron: entry.puuid != nil && !entry.isAnonymized,
										streamerMode: streamerMode
									)
									.equatable()
									
									if let puuid = entry.puuid, !entry.isAnonymized {
										NavigationLink {
											MatchListView(userID: puuid)
										} label: {
											row
										}
										.buttonStyle(.tactileRow)
									} else {
										row
									}
									
									if index < leaderboard.players.count - 1 {
										Divider()
											.padding(.leading, 88)
											.opacity(Double(0.45))
									}
								}
							}
							.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
							.clipShape(RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
							.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
							.transition(.opacity)
						}
						
						let loadedEnd = leaderboard.startIndex + leaderboard.players.count
						if loadedEnd < leaderboard.totalPlayers && submittedQuery.isEmpty {
							AsyncButton {
								await fetch(startIndex: loadedEnd, append: true)
							} label: {
								HStack(spacing: 8) {
									if isLoading {
										ProgressView()
											.controlSize(.small)
									}
									Text("Load Next 100")
										.font(.subheadline.weight(.semibold))
								}
								.frame(maxWidth: .infinity)
								.padding(.vertical, 12)
								.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
								.cardStroke(AppRadius.compactCard, colorScheme: colorScheme)
							}
							.buttonStyle(.tactileRow)
							.transition(.opacity)
						}
					}
				}
				.skeletonCrossfade(value: isLoading && leaderboard == nil)
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 10)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.refreshable {
			await fetch(startIndex: 0, append: false)
		}
		.navigationTitle("Leaderboard")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .navigationBarTrailing) {
				filterMenu
			}
		}
		.task(id: queryKey) {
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
			await fetch(startIndex: 0, append: false)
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
	
	private func metadataHeader(act: Act?) -> some View {
		HStack(spacing: 8) {
			if let leaderboard {
				Text("\(leaderboard.totalPlayers.formatted()) Players")
					.font(.subheadline.weight(.medium).monospacedDigit())
					.foregroundStyle(.secondary)
			} else if isLoading {
				Text("Loading...")
					.font(.subheadline.weight(.medium))
					.foregroundStyle(.secondary)
			}
			
			if let act {
				Text(act.nameWithEpisode)
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
					.lineLimit(1)
					.padding(.horizontal, 8)
					.padding(.vertical, 3)
					.background(Color.secondaryGroupedBackground, in: Capsule())
					.overlay {
						Capsule()
							.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.5)
					}
			}
			
			Spacer()
			
			Menu {
				Picker("Region", selection: $selectedRegion) {
					ForEach(regions, id: \.id) { region in
						Text(region.name).tag(region.id)
					}
				}
			} label: {
				HStack(spacing: 6) {
					Image(systemName: "globe")
					Text(currentRegionName)
				}
				.font(.subheadline.weight(.medium))
				.foregroundStyle(.secondary)
			}
		}
		.padding(.horizontal, 4)
	}
	
	private var filterMenu: some View {
		Menu {
			Picker("Region", selection: $selectedRegion) {
				ForEach(regions, id: \.id) { region in
					Text(region.name).tag(region.id)
				}
			}
			
			if let acts = assets?.seasons.actsInOrder.reversed(), !acts.isEmpty {
				Picker("Act", selection: $selectedSeasonID) {
					ForEach(Array(acts.prefix(15))) { act in
						Text(act.nameWithEpisode).tag(Optional(act.id))
					}
				}
			}
		} label: {
			Image(systemName: "line.3.horizontal.decrease")
				.foregroundStyle(.tint)
		}
	}
	
	private func fetch(startIndex: Int, append: Bool) async {
		guard let client = accountManager.activeAccount?.client else {
			errorMessage = String(localized: "Sign in to view competitive leaderboards.")
			return
		}
		guard let seasonID = selectedSeasonID ?? seasons?.currentAct()?.id ?? assets?.seasons.actsInOrder.last?.id else {
			return
		}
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
				startIndex: startIndex,
				size: 100,
				query: submittedQuery.isEmpty ? nil : submittedQuery
			)
			guard !Task.isCancelled, gen == fetchGeneration else { return }
			if append, var existing = leaderboard {
				existing.players.append(contentsOf: fetched.players)
				existing.totalPlayers = fetched.totalPlayers
				leaderboard = existing
			} else {
				leaderboard = fetched
			}
		} catch {
			guard !Task.isCancelled, gen == fetchGeneration else { return }
			if error is CancellationError || (error as? URLError)?.code == .cancelled {
				return
			}
			errorMessage = error.localizedDescription
		}
	}
}

private struct LeaderboardEntryRow: View, Equatable {
	let entry: Leaderboard.Entry
	let titleText: String?
	let tierInfo: CompetitiveTier?
	let showChevron: Bool
	let streamerMode: Bool
	
	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.entry.id == rhs.entry.id
			&& lhs.entry.leaderboardRank == rhs.entry.leaderboardRank
			&& lhs.entry.rankedRating == rhs.entry.rankedRating
			&& lhs.entry.numberOfWins == rhs.entry.numberOfWins
			&& lhs.entry.competitiveTier == rhs.entry.competitiveTier
			&& lhs.entry.playerCardID == rhs.entry.playerCardID
			&& lhs.entry.gameName == rhs.entry.gameName
			&& lhs.entry.tagLine == rhs.entry.tagLine
			&& lhs.entry.isAnonymized == rhs.entry.isAnonymized
			&& lhs.titleText == rhs.titleText
			&& lhs.tierInfo?.number == rhs.tierInfo?.number
			&& lhs.showChevron == rhs.showChevron
			&& lhs.streamerMode == rhs.streamerMode
	}
	
	var body: some View {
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
						
						if let titleText {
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
						CompetitiveTierImage(tierInfo: tierInfo)
							.frame(width: 18, height: 18)
						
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
				.opacity(showChevron ? Double(1) : Double(0))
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
		case 1: return .valorantGold
		case 2: return .gray
		case 3: return .orange
		default: return nil
		}
	}
}
