import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct CareerEditorialHeroView: View {
	let user: User?
	let identity: Player.Identity?
	let summary: CareerSummary?
	let currentAct: Act?
	let canCopyName: Bool
	let isAnonymized: Bool

	@Environment(\.colorScheme) private var colorScheme

	var body: some View {
		let heroShape = RoundedRectangle(cornerRadius: AppRadius.hero, style: .continuous)

		VStack(spacing: 0) {
			CareerHeroBannerView(
				user: user,
				identity: identity,
				canCopyName: canCopyName,
				isAnonymized: isAnonymized
			)

			CareerHeroRankRowView(summary: summary, currentAct: currentAct)
		}
		.clipShape(heroShape)
		.cardStroke(AppRadius.hero, colorScheme: colorScheme)
		.background {
			heroShape
				.fill(Color.secondaryGroupedBackground)
				.shadow(
					color: colorScheme == .light ? Color.black.opacity(Double(0.08)) : .clear,
					radius: 12, x: 0, y: 6
				)
		}
	}
}

private struct CareerHeroBannerView: View {
	let user: User?
	let identity: Player.Identity?
	let canCopyName: Bool
	let isAnonymized: Bool

	@Environment(\.assets) private var assets
	@AppStorage(AppSettings.PrivacyKeys.streamerMode) private var streamerMode = false
	@State private var didCopyName = false
	@State private var copyResetTask: Task<Void, Never>?

	var body: some View {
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
						.init(color: Color.black.opacity(Double(0.45)), location: 0.56),
						.init(color: Color.black.opacity(Double(0.88)), location: 1.0),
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
						.background(Color.black.opacity(Double(0.55)), in: Capsule())
						.overlay {
							Capsule()
								.strokeBorder(Color.white.opacity(Double(0.22)), lineWidth: 0.5)
						}
						.padding(12)
				}
			}
			.overlay(alignment: .bottomLeading) {
				identityFooter
			}
			.onDisappear {
				copyResetTask?.cancel()
			}
	}

	private var identityFooter: some View {
		VStack(alignment: .leading, spacing: 3) {
			HStack(spacing: 6) {
				if let user, !isAnonymized {
					HStack(alignment: .firstTextBaseline, spacing: 4) {
						if streamerMode {
							Text(verbatim: "•••••")
								.font(.title2.weight(.bold))
								.foregroundStyle(.white)
								.lineLimit(1)
							Text(verbatim: "#••••")
								.font(.subheadline.weight(.semibold))
								.foregroundStyle(Color.white.opacity(Double(0.74)))
								.lineLimit(1)
						} else {
							Text(user.gameName)
								.font(.title2.weight(.bold))
								.foregroundStyle(.white)
								.lineLimit(1)
							Text("#\(user.tagLine)")
								.font(.subheadline.weight(.semibold))
								.foregroundStyle(Color.white.opacity(Double(0.74)))
								.lineLimit(1)
						}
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
						.background(Color.black.opacity(Double(0.65)), in: Capsule())
				}

				Spacer(minLength: 0)
			}

			if let identity, let titleText = assets?.playerTitles[identity.titleID]?.titleText, !titleText.isEmpty {
				Text(titleText)
					.font(.caption.weight(.medium))
					.foregroundStyle(Color.white.opacity(Double(0.82)))
					.lineLimit(1)
			}
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 12)
		.contentShape(Rectangle())
		.onTapGesture {
			guard canCopyName, !streamerMode, let user, !isAnonymized else { return }
			UIPasteboard.general.string = "\(user.gameName)#\(user.tagLine)"
			AppHaptics.impact(.light)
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
}

private struct CareerHeroRankRowView: View {
	let summary: CareerSummary?
	let currentAct: Act?

	@Environment(\.seasons) private var seasons
	@Environment(\.colorScheme) private var colorScheme

	var body: some View {
		let info = summary?.competitiveInfo?.inSeason(currentAct?.id)
		let tierInfo = seasons?.tierInfo(number: info?.competitiveTier, in: currentAct)
		let peakRank = summary?.peakRank(seasons: seasons)
		let peakInfo = peakRank.flatMap { seasons?.tierInfo($0) }

		NavigationLink {
			if let summary {
				CareerSummaryView(summary: summary)
			}
		} label: {
			HStack(spacing: 12) {
				currentRankBlock(info: info, tierInfo: tierInfo)

				if let peakRank, let peakInfo {
					Divider()
						.frame(height: 48)

					peakRankBlock(peakRank: peakRank, peakInfo: peakInfo)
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

	private func currentRankBlock(info: CareerSummary.SeasonInfo?, tierInfo: CompetitiveTier?) -> some View {
		HStack(spacing: 10) {
			RankInfoView(summary: summary, size: 60, lineWidth: 4, shouldFallBackOnPrevious: false)

			VStack(alignment: .leading, spacing: 3) {
				Text("CURRENT RANK")
					.font(.system(size: 9.5, weight: .bold))
					.tracking(1.1)
					.foregroundStyle(.secondary)

				Text(tierInfo?.name ?? String(
					localized: "Unknown Rank",
					comment: "Match List: should never appear unless assets are missing/outdated"
				))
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
	}

	private func peakRankBlock(peakRank: RankSnapshot, peakInfo: CompetitiveTier) -> some View {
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
}

struct CareerBentoInsightRailView: View {
	let userID: User.ID
	let user: User?
	let matchList: MatchList?
	let summary: CareerSummary?
	let currentAct: Act?
	let isRootCareerTab: Bool
	let isOwnAccount: Bool
	let accountCount: Int
	let shownMatches: [CompetitiveUpdate]
	let cachedDetailsSnapshot: [MatchDetails]
	let computedMastery: [AgentMasterySummary]
	let computedLatestSession: SessionRecapBuilder.LatestSessionPreview?
	let computedMapRatings: [MapRatingReport]

	var body: some View {
		ScrollView(.horizontal, showsIndicators: false) {
			HStack(spacing: 10) {
				CareerThisActTile(summary: summary, currentAct: currentAct)

				CareerSessionRecapTile(
					userID: userID,
					shownMatches: shownMatches,
					cachedDetailsSnapshot: cachedDetailsSnapshot,
					computedLatestSession: computedLatestSession
				)

				CareerStatsLinkTile(user: user, matchList: matchList)

				CareerGroupStatsLinkTile(
					userID: userID,
					isOwnAccount: isOwnAccount,
					subjectDisplayName: user?.gameName,
					shownMatches: shownMatches
				)

				CareerTopAgentsTile(computedMastery: computedMastery, currentAct: currentAct)

				CareerMapRatingsTile(
					userID: userID,
					shownMatches: shownMatches,
					cachedDetailsSnapshot: cachedDetailsSnapshot,
					computedMapRatings: computedMapRatings
				)

				CareerAccoladesLinkTileContainer(
					userID: userID,
					currentAct: currentAct,
					shownMatches: shownMatches
				)

				if isRootCareerTab, accountCount > 1 {
					CareerUnifiedAccountsTile(accountCount: accountCount)
				}

				if isOwnAccount {
					CareerActWrappedTile(
						userID: userID,
						currentAct: currentAct,
						shownMatches: shownMatches,
						cachedDetailsSnapshot: cachedDetailsSnapshot
					)
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 2)
		}
		.padding(.horizontal, -16)
	}
}

private struct CareerThisActTile: View {
	let summary: CareerSummary?
	let currentAct: Act?

	var body: some View {
		let bySeason = summary?.competitiveInfo?.bySeason ?? [:]
		let playedActsCount = bySeason.values.count(where: { $0.gameCount > 0 || $0.competitiveTier > 0 })
		let thisActInfo = currentAct.flatMap { bySeason[$0.id] }
		let thisActWins = thisActInfo?.winCountIncludingPlacements ?? 0
		let thisActGames = thisActInfo?.gameCount ?? 0
		let thisActLosses = max(0, thisActGames - thisActWins)

		return NavigationLink {
			if let summary {
				CareerSummaryView(summary: summary)
			}
		} label: {
			CareerInsightTile(icon: "medal.fill", tint: .valorantBlue, title: "This Act") {
				if thisActGames > 0 {
					let winRate = Double(thisActWins) * Double(100) / Double(thisActGames)
					Text("\(String(format: "%.1f", winRate))% WR")
						.font(.title3.weight(.heavy).monospacedDigit())
						.foregroundStyle(winRate >= Double(50) ? Color.valorantBlue : .primary)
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
	}
}

private struct CareerActWrappedTile: View {
	let userID: User.ID
	let currentAct: Act?
	let shownMatches: [CompetitiveUpdate]
	let cachedDetailsSnapshot: [MatchDetails]

	var body: some View {
		NavigationLink {
			ActWrappedView(
				userID: userID,
				initialMatches: shownMatches,
				initialDetailsByID: Dictionary(cachedDetailsSnapshot.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
			)
		} label: {
			CareerInsightTile(icon: "sparkles", tint: .accentColor, title: "Act Wrapped") {
				Text("Your Act")
					.font(.title3.weight(.heavy))
					.foregroundStyle(.primary)
				Text(currentAct?.shortDisplayLabel ?? String(localized: "6 Chapters"))
					.font(.caption2)
					.foregroundStyle(.secondary)
			}
		}
		.buttonStyle(.reconCardPress)
	}
}

private struct CareerSessionRecapTile: View {
	let userID: User.ID
	let shownMatches: [CompetitiveUpdate]
	let cachedDetailsSnapshot: [MatchDetails]
	let computedLatestSession: SessionRecapBuilder.LatestSessionPreview?

	var body: some View {
		let tint: Color = {
			guard let latest = computedLatestSession, latest.netRRDelta != 0 else { return .valorantBlue }
			return latest.netRRDelta > 0 ? .valorantPositive : .valorantRed
		}()

		return NavigationLink {
			SessionRecapView(
				userID: userID,
				matches: shownMatches,
				detailsByID: Dictionary(cachedDetailsSnapshot.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
			)
		} label: {
			CareerInsightTile(icon: "clock.badge.checkmark", tint: tint, title: "Session Recap") {
				if let latest = computedLatestSession {
					if latest.netRRDelta != 0 {
						Text(latest.netRRDelta > 0 ? String(localized: "+\(latest.netRRDelta) RR") : String(localized: "\(latest.netRRDelta) RR"))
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
	}
}

private struct CareerStatsLinkTile: View {
	let user: User?
	let matchList: MatchList?

	var body: some View {
		NavigationLink {
			if let user, let matchList {
				StatisticsContainer(user: user, matchList: matchList)
			}
		} label: {
			CareerInsightTile(icon: "chart.line.uptrend.xyaxis", tint: .accentColor, title: "Statistics") {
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
	}
}

private struct CareerGroupStatsLinkTile: View {
	let userID: User.ID
	let isOwnAccount: Bool
	let subjectDisplayName: String?
	let shownMatches: [CompetitiveUpdate]

	var body: some View {
		NavigationLink {
			GroupPerformanceView(
				userID: userID,
				isOwnAccount: isOwnAccount,
				subjectDisplayName: subjectDisplayName,
				initialMatches: shownMatches
			)
		} label: {
			CareerInsightTile(icon: "person.3.fill", tint: .valorantBlue, title: "Group Stats") {
				Text("Synergy")
					.font(.title3.weight(.heavy))
					.foregroundStyle(.primary)
				Text("Duo & stack win rates")
					.font(.caption2)
					.foregroundStyle(.secondary)
			}
		}
		.buttonStyle(.reconCardPress)
	}
}

private struct CareerTopAgentsTile: View {
	let computedMastery: [AgentMasterySummary]
	let currentAct: Act?

	var body: some View {
		NavigationLink {
			AgentMasteryListView(summaries: computedMastery, actEndDate: currentAct?.timeSpan.end)
		} label: {
			CareerInsightTile(icon: "person.crop.circle.badge.checkmark", tint: .valorantGold, title: "Top Agents") {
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
	}
}

private struct CareerMapRatingsTile: View {
	let userID: User.ID
	let shownMatches: [CompetitiveUpdate]
	let cachedDetailsSnapshot: [MatchDetails]
	let computedMapRatings: [MapRatingReport]

	@Environment(\.assets) private var assets

	var body: some View {
		let playedMapReports = computedMapRatings.filter(\.hasPlayed)

		return NavigationLink {
			MapRatingsView(
				userID: userID,
				initialMatches: shownMatches,
				initialDetails: cachedDetailsSnapshot
			)
		} label: {
			CareerInsightTile(icon: "map.fill", tint: .teal, title: "Map Ranks") {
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
	}
}

private struct CareerAccoladesLinkTileContainer: View {
	let userID: User.ID
	let currentAct: Act?
	let shownMatches: [CompetitiveUpdate]
	
	@ObservedObject private var accoladesCache = AccoladesCacheStore.shared
	@Environment(\.seasons) private var seasons
	
	var body: some View {
		CareerAccoladesLinkTile(
			userID: userID,
			shownMatches: shownMatches,
			accoladesReport: accoladesCache.report(for: userID, act: currentAct, seasons: seasons)
		)
	}
}

private struct CareerAccoladesLinkTile: View {
	let userID: User.ID
	let shownMatches: [CompetitiveUpdate]
	let accoladesReport: AccoladesReport

	var body: some View {
		NavigationLink {
			AccoladesView(userID: userID, knownMatchIDs: shownMatches.map(\.id))
		} label: {
			CareerInsightTile(icon: "rosette", tint: .purple, title: "Accolades") {
				Text("\(accoladesReport.earnedTypesCount)/\(accoladesReport.totalTypesCount)")
					.font(.title3.weight(.heavy).monospacedDigit())
					.foregroundStyle(.primary)
				Group {
					if accoladesReport.totalEarned > 0 {
						Text("\(accoladesReport.totalEarned) earned this Act")
					} else {
						Text("Medals & Feats")
					}
				}
				.font(.caption2.monospacedDigit())
				.foregroundStyle(.secondary)
			}
		}
		.buttonStyle(.reconCardPress)
	}
}

private struct CareerUnifiedAccountsTile: View {
	let accountCount: Int

	var body: some View {
		NavigationLink {
			UnifiedCareerView()
		} label: {
			CareerInsightTile(
				icon: "person.2.crop.square.stack.fill",
				tint: .orange,
				title: "All Accounts"
			) {
				Text("\(accountCount) Accounts")
					.font(.title3.weight(.heavy).monospacedDigit())
					.foregroundStyle(.primary)
				Text("Merged career stats")
					.font(.caption2)
					.foregroundStyle(.secondary)
			}
		}
		.buttonStyle(.reconCardPress)
	}
}

private struct CareerInsightTile<Content: View>: View {
	let icon: String
	let tint: Color
	let title: LocalizedStringKey
	@ViewBuilder let content: () -> Content

	@Environment(\.colorScheme) private var colorScheme

	var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			HStack(spacing: 6) {
				Image(systemName: icon)
					.font(.system(size: 11, weight: .bold))
					.foregroundStyle(tint)
					.frame(width: 24, height: 24)
					.background(tint.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: 7, style: .continuous))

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
}

struct CareerHeroSkeletonView: View {
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		let heroShape = RoundedRectangle(cornerRadius: AppRadius.hero, style: .continuous)
		
		VStack(spacing: 0) {
			Color.tertiaryGroupedBackground
				.frame(height: 152)
				.frame(maxWidth: .infinity)
				.overlay(alignment: .topTrailing) {
					Text("LVL 000")
						.font(.caption.weight(.bold).monospacedDigit())
						.padding(.horizontal, 10)
						.padding(.vertical, 4)
						.background(Color.secondary.opacity(Double(0.2)), in: Capsule())
						.padding(12)
				}
				.overlay(alignment: .bottomLeading) {
					VStack(alignment: .leading, spacing: 3) {
						HStack(alignment: .firstTextBaseline, spacing: 4) {
							Text("PlayerName")
								.font(.title2.weight(.bold))
							Text("#TAG1")
								.font(.subheadline.weight(.semibold))
								.foregroundStyle(.secondary)
						}
						Text("Player Title")
							.font(.caption.weight(.medium))
							.foregroundStyle(.secondary)
					}
					.padding(.horizontal, 16)
					.padding(.vertical, 12)
				}
			
			HStack(spacing: 12) {
				HStack(spacing: 10) {
					Circle()
						.fill(Color.secondary.opacity(Double(0.18)))
						.frame(width: 60, height: 60)
					VStack(alignment: .leading, spacing: 3) {
						Text("CURRENT RANK")
							.font(.system(size: 9.5, weight: .bold))
							.tracking(1.1)
							.foregroundStyle(.secondary)
						Text("Immortal 1")
							.font(.headline.weight(.bold))
						Text("50 RR")
							.font(.caption.weight(.semibold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
				}
				.frame(maxWidth: .infinity, alignment: .leading)
				
				Divider()
					.frame(height: 48)
				
				HStack(spacing: 8) {
					Circle()
						.fill(Color.secondary.opacity(Double(0.16)))
						.frame(width: 48, height: 48)
					VStack(alignment: .leading, spacing: 2) {
						Text("LIFETIME PEAK")
							.font(.system(size: 9.5, weight: .bold))
							.tracking(1.1)
							.foregroundStyle(.secondary)
						Text("Immortal 2")
							.font(.subheadline.weight(.bold))
						Text("EP 9 · A1")
							.font(.caption2)
							.foregroundStyle(.secondary)
					}
				}
				.frame(maxWidth: .infinity, alignment: .leading)
			}
			.padding(.horizontal, 14)
			.padding(.vertical, 12)
		}
		.clipShape(heroShape)
		.cardStroke(AppRadius.hero, colorScheme: colorScheme)
		.background {
			heroShape
				.fill(Color.secondaryGroupedBackground)
				.shadow(
					color: colorScheme == .light ? Color.black.opacity(Double(0.08)) : .clear,
					radius: 12, x: 0, y: 6
				)
		}
		.redacted(reason: .placeholder)
		.accessibilityLabel("Loading Career Profile")
	}
}

struct CareerBentoRailSkeletonView: View {
	@Environment(\.colorScheme) private var colorScheme
	
	private let titles: [(String, String, String)] = [
		("This Act", "52.4% WR", "11W · 10L"),
		("Session Recap", "+24 RR", "3 games · Today"),
		("Statistics", "Analytics", "RR, K/D & Economy"),
		("Group Stats", "Synergy", "Duo & stack rates"),
	]
	
	var body: some View {
		ScrollView(.horizontal, showsIndicators: false) {
			HStack(spacing: 10) {
				ForEach(titles.indices, id: \.self) { index in
					let item = titles[index]
					VStack(alignment: .leading, spacing: 8) {
						HStack(spacing: 6) {
							RoundedRectangle(cornerRadius: 7, style: .continuous)
								.fill(Color.secondary.opacity(Double(0.16)))
								.frame(width: 24, height: 24)
							Text(item.0)
								.font(.system(size: 10.5, weight: .bold))
								.tracking(0.4)
								.textCase(.uppercase)
								.foregroundStyle(.secondary)
								.lineLimit(1)
							Spacer(minLength: 2)
						}
						Spacer(minLength: 0)
						VStack(alignment: .leading, spacing: 2) {
							Text(item.1)
								.font(.title3.weight(.heavy).monospacedDigit())
							Text(item.2)
								.font(.caption2)
								.foregroundStyle(.secondary)
						}
					}
					.padding(12)
					.frame(width: 162, height: 108, alignment: .topLeading)
					.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 2)
		}
		.padding(.horizontal, -16)
		.redacted(reason: .placeholder)
		.accessibilityLabel("Loading Career Insights")
	}
}
