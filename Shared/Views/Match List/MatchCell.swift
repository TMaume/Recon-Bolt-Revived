import ReconBoltWidgetCore
import SwiftUI
import SwiftUIMissingPieces
import HandyOperators
import ValorantAPI

struct MatchCellSkeletonView: View {
	var isCompact: Bool = false
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		let cardHeight: CGFloat = isCompact ? 76 : 110
		let cardRadius: CGFloat = isCompact ? AppRadius.nested : AppRadius.card
		let portraitSize: CGFloat = isCompact ? 40 : 52
		let portraitRadius: CGFloat = isCompact ? 10 : 12
		let cardShape = RoundedRectangle(cornerRadius: cardRadius, style: .continuous)
		
		HStack(spacing: isCompact ? 10 : 12) {
			RoundedRectangle(cornerRadius: portraitRadius, style: .continuous)
				.fill(Color.secondary.opacity(Double(0.18)))
				.frame(width: portraitSize, height: portraitSize)
			
			VStack(alignment: .leading, spacing: isCompact ? 2 : 3) {
				Text("Ascent")
					.font(isCompact ? .subheadline.weight(.bold) : .headline.weight(.bold))
				Text("Competitive · 2h ago")
					.font(.caption2.weight(.medium))
					.foregroundStyle(.secondary)
				if !isCompact {
					Text("18 / 12 / 6")
						.font(.caption.weight(.semibold).monospacedDigit())
						.foregroundStyle(.secondary)
				}
			}
			
			Spacer()
			
			VStack(alignment: .trailing, spacing: 4) {
				Text("13 – 9")
					.font(isCompact ? .subheadline.weight(.heavy).monospacedDigit() : .title3.weight(.heavy).monospacedDigit())
				Text("+21 RR")
					.font(.caption.weight(.bold).monospacedDigit())
					.padding(.horizontal, 8)
					.padding(.vertical, 3)
					.background(Color.secondary.opacity(Double(0.14)), in: Capsule())
			}
		}
		.padding(.horizontal, isCompact ? 12 : 14)
		.frame(maxWidth: .infinity, minHeight: cardHeight, maxHeight: cardHeight)
		.background(Color.secondaryGroupedBackground)
		.clipShape(cardShape)
		.cardStroke(cardRadius, colorScheme: colorScheme)
		.redacted(reason: .placeholder)
		.accessibilityLabel("Loading Match")
	}
}

struct MatchCell: View {
	let match: CompetitiveUpdate
	let userID: User.ID
	let filter: MatchListFilter
	var inList: Bool = true
	var isCompact: Bool = false
	
	@LocalData var matchDetails: MatchDetails?
	@AppStorage("MatchList.autoDownload") private var autoDownloadMatches = true
	
	@Environment(\.valorantLoad) private var load
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	private var cardRadius: CGFloat {
		isCompact ? AppRadius.nested : AppRadius.card
	}
	
	var body: some View {
		matchInfo
			.if(inList) { view in
				view
					.listRowInsets(EdgeInsets(top: isCompact ? 3 : 6, leading: 16, bottom: isCompact ? 3 : 6, trailing: 16))
					.listRowSeparator(.hidden)
					.listRowBackground(Color.clear)
					.swipeActions(edge: .leading) {
						if matchDetails == nil {
							AsyncButton {
								await load {
									try await $0.fetchMatchDetails(for: match.id)
								}
							} label: {
								Label(String(localized: "Fetch Details", comment: "Match List: accessibility label"), systemImage: "arrow.down")
									.labelStyle(.iconOnly)
							}
							.tint(.blue)
						}
					}
			}
			.if(!inList) { view in
				view.contextMenu {
					if matchDetails == nil {
						AsyncButton {
							await load {
								try await $0.fetchMatchDetails(for: match.id)
							}
						} label: {
							Label(String(localized: "Fetch Details", comment: "Match List: accessibility label"), systemImage: "arrow.down")
						}
					}
				}
			}
			.id(match.id)
			.withLocalData($matchDetails, id: match.id)
			.task(id: match.id) {
				guard autoDownloadMatches, AppSettings.shouldAutoDownloadMatches(), matchDetails == nil, match.mapID != nil else { return }
				guard await !LocalDataProvider.shared.matchDetailsManager.hasCachedFile(for: match.id) else { return }
				await load { client in
					_ = try? await client.fetchMatchDetails(for: match.id)
				}
			}
	}
	
	@ViewBuilder
	private var matchInfo: some View {
		let matchesFilter = filter.accepts(match, details: matchDetails)
		
		VStack(spacing: 0) {
			if !matchesFilter {
				HStack {
					match.startTime.relativeText()
					Spacer()
					if let matchDetails {
						matchDetails.matchInfo.queueLabel
					} else {
						Text("Unfetched", comment: "Shown when a match does not match the filter and its details have not been fetched.")
					}
				}
				.font(.caption)
				.padding(12)
				.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme)
			} else if let mapID = match.mapID {
				let cardHeight: CGFloat = isCompact ? 76 : 110
				let cardShape = RoundedRectangle(cornerRadius: cardRadius, style: .continuous)
				
				let card = broadcastCard(mapID: mapID, cardHeight: cardHeight)
					.clipShape(cardShape)
					.cardStroke(cardRadius, colorScheme: colorScheme)
					.background {
						cardShape
							.fill(Color.secondaryGroupedBackground)
							.shadow(
								color: colorScheme == .light ? .black.opacity(Double(0.06)) : .clear,
								radius: 6, x: 0, y: 2
							)
					}
				
				if inList {
					card
						.background {
							TransparentNavigationLink {
								MatchDetailsContainer(matchID: match.id, userID: userID)
							} label: {
								EmptyView()
							}
							.opacity(0)
						}
				} else {
					TransparentNavigationLink {
						MatchDetailsContainer(matchID: match.id, userID: userID)
					} label: {
						card
					}
					.buttonStyle(.reconCardPress)
				}
			} else {
				VStack(spacing: 6) {
					HStack {
						Text("Match Dodged", comment: "Match List: shown when a match didn't get past Agent Select (because someone dodged/left)")
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(.secondary)
						Spacer()
						if match.isRanked {
							changeInfo
						}
					}
					HStack {
						match.startTime.relativeText()
							.font(.caption)
						Spacer()
					}
				}
				.padding(12)
				.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme)
			}
		}
	}
	
	private func broadcastCard(mapID: MapID, cardHeight: CGFloat) -> some View {
		let metrics = matchDetails.map { MatchCellMetricsCache.metrics(for: $0, userID: userID) }
		let myself = metrics?.myself
		let isGauntlet = metrics?.isGauntlet ?? false
		let isTDM = metrics?.isTDM ?? false
		let isDM = metrics?.isDM ?? false
		let agentID = myself?.agentID
		let isOVariant = metrics?.isOVariant ?? true
		let outcomeColor = metrics?.outcomeColor ?? fallbackRankedOutcomeColor()
		let mvpBadge = metrics?.mvpBadge
		let portraitSize: CGFloat = isCompact ? 40 : 52
		let portraitRadius: CGFloat = isCompact ? 10 : 12
		
		return ZStack(alignment: .leading) {
			Color(red: 0.06, green: 0.08, blue: 0.12)
				.frame(maxWidth: .infinity, minHeight: cardHeight, maxHeight: cardHeight)
				.overlay {
					MapImage.wideImage(mapID)
						.scaledToFill()
				}
				.clipped()
				.overlay {
					LinearGradient(
						stops: [
							.init(color: Color(red: 0.05, green: 0.07, blue: 0.10).opacity(Double(0.92)), location: 0.0),
							.init(color: Color(red: 0.05, green: 0.07, blue: 0.10).opacity(Double(0.64)), location: 0.52),
							.init(color: Color(red: 0.05, green: 0.07, blue: 0.10).opacity(Double(0.90)), location: 1.0),
						],
						startPoint: .leading,
						endPoint: .trailing
					)
				}
			
			HStack(spacing: isCompact ? 10 : 12) {
				if let myself, let agentID {
					AgentImage.icon(agentID, teamID: myself.teamID, isOVariant: isOVariant)
						.scaledToFill()
						.frame(width: portraitSize, height: portraitSize)
						.clipShape(RoundedRectangle(cornerRadius: portraitRadius, style: .continuous))
						.overlay {
							RoundedRectangle(cornerRadius: portraitRadius, style: .continuous)
								.strokeBorder((outcomeColor ?? .white.opacity(Double(0.25))).opacity(Double(0.9)), lineWidth: 1.5)
						}
				} else {
					ZStack {
						RoundedRectangle(cornerRadius: portraitRadius, style: .continuous)
							.fill(Color.white.opacity(Double(0.10)))
						Image(systemName: match.isRanked ? "shield.lefthalf.filled" : "gamecontroller.fill")
							.font(.title3)
							.foregroundStyle(.white.opacity(Double(0.75)))
					}
					.frame(width: portraitSize, height: portraitSize)
				}
				
				VStack(alignment: .leading, spacing: isCompact ? 2 : 3) {
					HStack(spacing: 6) {
						Text(isGauntlet ? String(localized: "Gauntlet") : (assets?.maps[mapID]?.displayName ?? String(localized: "Map")))
							.font(isCompact ? .subheadline.weight(.bold) : .headline.weight(.bold))
							.foregroundStyle(.white)
							.lineLimit(1)
							.minimumScaleFactor(0.85)
						
						if let mvpBadge {
							Text(mvpBadge.title)
								.font(.system(size: 9.5, weight: .heavy))
								.foregroundStyle(mvpBadge == .matchMVP ? .black : .white)
								.padding(.horizontal, 6)
								.padding(.vertical, 2)
								.background(
									mvpBadge == .matchMVP ? Color.valorantGold : Color.white.opacity(Double(0.22)),
									in: Capsule()
								)
								.lineLimit(1)
								.fixedSize(horizontal: true, vertical: false)
						}
					}
					
					HStack(spacing: 4) {
						if let matchDetails {
							matchDetails.matchInfo.queueLabel
								.lineLimit(1)
						} else {
							Text(match.isRanked ? LocalizedStringKey("Competitive") : LocalizedStringKey("Match"))
						}
						Text("·")
						Text(Self.compactRelativeFormatter.string(from: match.startTime, to: .now) ?? "")
					}
					.font(.caption2.weight(.medium))
					.foregroundStyle(.white.opacity(Double(0.72)))
					.lineLimit(1)
					
					if !isCompact, let myself {
						HStack(spacing: 5) {
							KDASummaryView(player: myself)
								.font(.caption.weight(.semibold).monospacedDigit())
								.foregroundStyle(.white.opacity(Double(0.92)))
							
							if let stats = myself.stats, stats.roundsPlayed > 0 {
								if isTDM || isDM {
									Text("· \(stats.score) PTS")
										.font(.caption2.weight(.semibold).monospacedDigit())
										.foregroundStyle(.white.opacity(Double(0.72)))
										.lineLimit(1)
										.fixedSize(horizontal: true, vertical: false)
								} else {
									let acs = stats.score / stats.roundsPlayed
									Text("· \(acs) ACS")
										.font(.caption2.weight(.semibold).monospacedDigit())
										.foregroundStyle(.white.opacity(Double(0.72)))
										.lineLimit(1)
										.fixedSize(horizontal: true, vertical: false)
								}
							}
						}
						
						if isGauntlet, let build = metrics?.gauntletBuild {
							GauntletPowerUpTilesRow(build: build)
								.padding(.top, 1)
						}
					}
				}
				.layoutPriority(1)
				
				Spacer(minLength: 6)
				
				HStack(spacing: 8) {
					VStack(alignment: .trailing, spacing: 2) {
						if let matchDetails, let myself, let metrics {
							if isGauntlet {
								gauntletHeroSummary(metrics: metrics)
							} else {
								heroMatchScore(
									scorePair: metrics.scorePair,
									teams: matchDetails.teams,
									players: matchDetails.players,
									ownTeamID: myself.teamID
								)
									.font(.system(size: isCompact ? 17 : 20, weight: .heavy, design: .rounded))
									.monospacedDigit()
									.lineLimit(1)
									.fixedSize(horizontal: true, vertical: false)
							}
						} else if matchDetails == nil && !match.isRanked {
							Text(inList ? LocalizedStringKey("Swipe") : LocalizedStringKey("Open"))
								.font(.caption2.weight(.medium))
								.foregroundStyle(.white.opacity(Double(0.65)))
								.lineLimit(1)
						}
						
						if match.isRanked {
							let eloChange = match.ratingEarned
							HStack(spacing: 4) {
								Text(eloChange > 0 ? "+\(eloChange) RR" : eloChange < 0 ? "\(eloChange) RR" : "0 RR")
									.foregroundStyle(changeColorOnDark)
								
								if !isCompact {
									Text("· \(match.tierProgressAfterUpdate)")
										.foregroundStyle(.white.opacity(Double(0.65)))
								}
							}
							.font(.caption2.weight(.bold).monospacedDigit())
							.lineLimit(1)
							.fixedSize(horizontal: true, vertical: false)
						} else if isCompact, let myself {
							KDASummaryView(player: myself)
								.font(.caption2.weight(.medium).monospacedDigit())
								.foregroundStyle(.white.opacity(Double(0.78)))
						}
					}
					
					if match.isRanked {
						ChangeRing(match: match)
							.frame(width: isCompact ? 30 : 36, height: isCompact ? 30 : 36)
					}
					
					Image(systemName: "chevron.right")
						.font(.caption2.weight(.semibold))
						.foregroundStyle(.white.opacity(Double(0.48)))
				}
				.fixedSize(horizontal: true, vertical: false)
			}
			.padding(.leading, 14)
			.padding(.trailing, 12)
		}
		.overlay(alignment: .leading) {
			if let stripeColor = outcomeColor {
				Rectangle()
					.fill(stripeColor)
					.frame(width: 4)
			}
		}
		.frame(height: cardHeight)
	}
	
	private static let compactRelativeFormatter: DateComponentsFormatter = {
		let f = DateComponentsFormatter()
		f.unitsStyle = .abbreviated
		f.maximumUnitCount = 1
		f.allowedUnits = [.day, .hour, .minute]
		return f
	}()
	
	@ViewBuilder
	private func gauntletHeroSummary(metrics: MatchCellDerivedMetrics) -> some View {
		let placement = metrics.gauntletPlacement ?? 1
		let wonMatch = metrics.gauntletWon
		let teamColor: Color = wonMatch ? .valorantPositive : (placement <= 3 ? .valorantGold : .white)
		
		VStack(alignment: .trailing, spacing: 3) {
			HStack(spacing: 5) {
				if let mascot = metrics.myself?.teamID.gauntletMascotAssetName {
					Image.bundledAsset(mascot)
						.resizable()
						.scaledToFit()
						.frame(width: isCompact ? 16 : 20, height: isCompact ? 16 : 20)
				}
				Text(PlacementFormatter.ordinal(placement))
					.font(.system(size: isCompact ? 16 : 19, weight: .heavy, design: .rounded))
					.monospacedDigit()
					.foregroundStyle(teamColor)
					.lineLimit(1)
					.fixedSize(horizontal: true, vertical: false)
			}
			
			if wonMatch, let endHP = metrics.gauntletEndHP {
				HStack(spacing: 3) {
					Image(systemName: "heart.fill")
						.font(.system(size: 8.5, weight: .bold))
					Text("\(endHP) HP")
						.font(.system(size: 10.5, weight: .bold, design: .rounded))
						.monospacedDigit()
				}
				.foregroundStyle(Color(red: Double(0.24), green: Double(0.85), blue: Double(0.50)))
				.padding(.horizontal, 6)
				.padding(.vertical, 2)
				.background(Color(red: Double(0.24), green: Double(0.85), blue: Double(0.50)).opacity(Double(0.18)), in: Capsule())
				.fixedSize(horizontal: true, vertical: false)
			} else if let roundsWon = metrics.gauntletRoundsWon {
				Text("\(roundsWon)W")
					.font(.caption2.weight(.semibold).monospacedDigit())
					.foregroundStyle(.white.opacity(Double(0.68)))
					.fixedSize(horizontal: true, vertical: false)
			}
		}
	}
	
	@ViewBuilder
	private func heroMatchScore(
		scorePair: (ally: Int, enemy: Int)?,
		teams: [Team],
		players: [Player],
		ownTeamID: Team.ID
	) -> some View {
		if let scorePair {
			HStack(spacing: 3) {
				Text(verbatim: "\(scorePair.ally)")
					.foregroundStyle(Color.valorantBlue)
				Text("–")
					.foregroundStyle(.white.opacity(Double(0.42)))
				Text(verbatim: "\(scorePair.enemy)")
					.foregroundStyle(Color.valorantRed)
			}
			.lineLimit(1)
			.fixedSize(horizontal: true, vertical: false)
		} else {
			ScoreSummaryView(teams: teams, players: players, ownTeamID: ownTeamID)
		}
	}
	
	private var changeColorOnDark: Color {
		match.ratingEarned > 0 ? Color(red: 0.24, green: 0.85, blue: 0.50)
			: match.ratingEarned < 0 ? Color(red: 0.96, green: 0.36, blue: 0.42)
			: .white.opacity(Double(0.72))
	}
	
	private func fallbackRankedOutcomeColor() -> Color? {
		guard match.isRanked else { return nil }
		if match.ratingEarned > 0 { return .valorantPositive }
		if match.ratingEarned < 0 { return .valorantRed }
		return .secondary.opacity(Double(0.45))
	}
	
	private var changeInfo: some View {
		HStack(spacing: 8) {
			VStack(alignment: .trailing, spacing: 2) {
				HStack(spacing: 4) {
					let eloChange = match.ratingEarned
					Text(eloChange > 0 ? "+\(eloChange) RR" : eloChange < 0 ? "\(eloChange) RR" : "0 RR")
						.foregroundStyle(changeColor)
					if match.performanceBonus != 0 {
						Text("(+\(match.performanceBonus))")
							.foregroundStyle(Color.valorantGold)
					}
					if match.afkPenalty != 0 {
						Text("(\(match.afkPenalty))")
							.foregroundStyle(Color.valorantRed)
					}
				}
				Text("\(match.tierProgressAfterUpdate) RR")
					.font(.caption2.monospacedDigit())
					.foregroundStyle(.secondary)
			}
			.font(.caption.bold().monospacedDigit())
			
			ChangeRing(match: match)
				.frame(height: 38)
		}
	}
	
	private var changeColor: Color {
		match.ratingEarned > 0 ? .valorantPositive : match.ratingEarned < 0 ? .valorantRed : .secondary
	}
}

extension MatchCell {
	init(match: CompetitiveUpdate, userID: User.ID, filter: MatchListFilter, inList: Bool = true, isCompact: Bool = false) {
		self.init(
			match: match, userID: userID, filter: filter,
			inList: inList,
			isCompact: isCompact,
			matchDetails: .init(id: match.id)
		)
	}
}

private enum MatchMVPBadge {
	case matchMVP
	case teamMVP
	
	var title: LocalizedStringKey {
		switch self {
		case .matchMVP: return "Match MVP"
		case .teamMVP: return "Team MVP"
		}
	}
}

private struct MatchCellDerivedMetrics {
	let myself: Player?
	let isGauntlet: Bool
	let isTDM: Bool
	let isDM: Bool
	let isOVariant: Bool
	let outcomeColor: Color?
	let mvpBadge: MatchMVPBadge?
	let scorePair: (ally: Int, enemy: Int)?
	let gauntletPlacement: Int?
	let gauntletWon: Bool
	let gauntletEndHP: Int?
	let gauntletRoundsWon: Int?
	let gauntletBuild: GauntletPlayerBuild?
}

@MainActor
private enum MatchCellMetricsCache {
	private static let maxEntries = 250
	private static let evictBatchSize = 50
	private static var cache: [String: MatchCellDerivedMetrics] = [:]
	private static var insertionOrder: [String] = []
	
	static func metrics(for details: MatchDetails, userID: User.ID) -> MatchCellDerivedMetrics {
		let key = "\(details.id.rawID)|\(userID.rawID)"
		if let cached = cache[key] {
			return cached
		}
		if cache.count >= maxEntries {
			let dropCount = min(evictBatchSize, insertionOrder.count)
			for evictedKey in insertionOrder.prefix(dropCount) {
				cache.removeValue(forKey: evictedKey)
			}
			insertionOrder.removeFirst(dropCount)
		}
		let computed = buildMetrics(for: details, userID: userID)
		cache[key] = computed
		insertionOrder.append(key)
		return computed
	}
	
	private static func buildMetrics(for details: MatchDetails, userID: User.ID) -> MatchCellDerivedMetrics {
		let myself = details.players.firstElement(withID: userID)
		let isGauntlet = GauntletMatchAnalytics.isGauntletMatch(details)
		let isTDM = TeamDeathmatchAnalytics.isTeamDeathmatchMatch(details)
		let isDM = DeathmatchAnalytics.isDeathmatchMatch(details)
		let isOVariant = myself.map {
			Team.ID.isGauntletOVariant(for: $0.id, teamID: $0.teamID, in: details.players)
		} ?? true
		
		let outcomeColor: Color? = myself.map { player in
			guard let winner = details.teams.first(where: \.won) else {
				return .secondary.opacity(Double(0.45))
			}
			return winner.id == player.teamID ? .valorantPositive : .valorantRed
		}
		
		let mvpBadge = computeMVPBadge(details: details, myself: myself, isDM: isDM)
		
		let scorePair: (ally: Int, enemy: Int)? = {
			guard !isGauntlet, let myself, details.teams.count <= 2 else { return nil }
			let sorted = details.teams.sorted(on: \.pointCount)
				.reversed()
				.movingToFront { $0.id == myself.teamID }
			guard sorted.count >= 2 else { return nil }
			return (ally: sorted[0].pointCount, enemy: sorted[1].pointCount)
		}()
		
		var gauntletPlacement: Int?
		var gauntletWon = false
		var gauntletEndHP: Int?
		var gauntletRoundsWon: Int?
		var gauntletBuild: GauntletPlayerBuild?
		
		if isGauntlet, let myself {
			let ranked = details.rankedTeams()
			let placement = (ranked.firstIndex(where: { $0.id == myself.teamID }) ?? 0) + 1
			let ownTeam = ranked.first(where: { $0.id == myself.teamID })
			gauntletPlacement = placement
			gauntletWon = (ownTeam?.won == true) || placement == 1
			gauntletEndHP = ownTeam?.health?.ending
			gauntletRoundsWon = ownTeam?.roundsWon
			gauntletBuild = GauntletMatchAnalytics.buildPlayerBuild(for: myself)
		}
		
		return MatchCellDerivedMetrics(
			myself: myself,
			isGauntlet: isGauntlet,
			isTDM: isTDM,
			isDM: isDM,
			isOVariant: isOVariant,
			outcomeColor: outcomeColor,
			mvpBadge: mvpBadge,
			scorePair: scorePair,
			gauntletPlacement: gauntletPlacement,
			gauntletWon: gauntletWon,
			gauntletEndHP: gauntletEndHP,
			gauntletRoundsWon: gauntletRoundsWon,
			gauntletBuild: gauntletBuild
		)
	}
	
	private static func computeMVPBadge(details: MatchDetails, myself: Player?, isDM: Bool) -> MatchMVPBadge? {
		guard let myself, let myStats = myself.stats, myStats.roundsPlayed > 0 else { return nil }
		if isDM {
			return DeathmatchAnalytics.rankedPlayers(in: details).first?.id == myself.id ? .matchMVP : nil
		}
		let myACS = Double(myStats.score) / Double(myStats.roundsPlayed)
		var maxAll = Double(0)
		var teamMax = Double(0)
		var teammateCount = 0
		for player in details.players {
			guard let stats = player.stats, stats.roundsPlayed > 0 else { continue }
			let acs = Double(stats.score) / Double(stats.roundsPlayed)
			if acs > maxAll { maxAll = acs }
			if player.teamID == myself.teamID && player.teamID != .neutral {
				teammateCount += 1
				if acs > teamMax { teamMax = acs }
			}
		}
		if myACS >= maxAll - Double(0.01) { return .matchMVP }
		if teammateCount > 1, myACS >= teamMax - Double(0.01) { return .teamMVP }
		return nil
	}
}

private struct ChangeRing: View {
	let match: CompetitiveUpdate
	
	private var changeColor: Color {
		match.ratingEarned > 0 ? .valorantPositive : match.ratingEarned < 0 ? .valorantRed : .secondary
	}
	
	var body: some View {
		ZStack {
			// this is technically wrong for immortal+, but it's not a problem
			let before = CGFloat(match.eloBeforeUpdate) / 100
			let after = CGFloat(match.eloAfterUpdate) / 100
			let bonus = CGFloat(max(0, match.performanceBonus)) / 100
			let lower = min(before, after)
			let zeroPoint = lower.rounded(.down)
			
			CircularProgressView {
				CircularProgressLayer(
					end: after - zeroPoint,
					color: .gray
				)
				if after > before {
					if bonus > 0 {
						let bonusStart = max(before, after - bonus)
						if bonusStart > before {
							CircularProgressLayer(
								start: before - zeroPoint,
								end: bonusStart - zeroPoint,
								shouldKnockOutSurroundings: true,
								color: .valorantPositive
							)
						}
						CircularProgressLayer(
							start: bonusStart - zeroPoint,
							end: after - zeroPoint,
							shouldKnockOutSurroundings: true,
							color: .valorantGold
						)
					} else {
						CircularProgressLayer(
							start: before - zeroPoint,
							end: after - zeroPoint,
							shouldKnockOutSurroundings: true,
							color: .valorantPositive
						)
					}
				} else if after < before {
					CircularProgressLayer(
						start: after - zeroPoint,
						end: before - zeroPoint,
						shouldKnockOutSurroundings: true,
						color: .valorantRed
					)
					if bonus > 0 {
						let savedStart = max(zeroPoint, after - bonus)
						if after > savedStart {
							CircularProgressLayer(
								start: savedStart - zeroPoint,
								end: after - zeroPoint,
								shouldKnockOutSurroundings: true,
								color: .valorantGold
							)
						}
					}
				} else if bonus > 0 {
					let bonusStart = max(zeroPoint, after - bonus)
					if after > bonusStart {
						CircularProgressLayer(
							start: bonusStart - zeroPoint,
							end: after - zeroPoint,
							shouldKnockOutSurroundings: true,
							color: .valorantGold
						)
					}
				} else {
					CircularProgressLayer(
						start: lower - zeroPoint,
						end: after - zeroPoint,
						shouldKnockOutSurroundings: true,
						color: changeColor
					)
				}
			} base: { Color.gray.opacity(Double(0.2)) }
			
			CompetitiveTierImage(tier: match.tierAfterUpdate, time: match.startTime)
				.padding(8)
			
			movementIndicator
				.background(Circle().fill(Color.secondaryGroupedBackground))
				.alignmentGuide(.top) { $0[VerticalAlignment.center] }
				.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
		}
		.padding(2)
		.aspectRatio(contentMode: .fit)
	}
	
	@ViewBuilder
	private var movementIndicator: some View {
		Group {
			if match.tierAfterUpdate > match.tierBeforeUpdate {
				// promotion
				Image(systemName: "chevron.up.circle.fill")
					.foregroundColor(.valorantPositive)
			} else if match.tierAfterUpdate < match.tierBeforeUpdate {
				// demotion
				Image(systemName: "chevron.down.circle.fill")
					.foregroundColor(.valorantRed)
			}
		}
		.font(.system(size: 12))
	}
}

extension Date {
	private static let startDateFormatter = DateFormatter() <- {
		$0.dateStyle = .short
	}
	private static let startTimeFormatter = DateFormatter() <- {
		$0.timeStyle = .short
	}
	private static let relativeStartTimeFormatter = DateComponentsFormatter() <- {
		// DateComponentsFormatter gives us more control than RelativeDateTimeFormatter
		$0.unitsStyle = .abbreviated
		$0.maximumUnitCount = 2
		$0.allowedUnits = [.day, .hour, .minute]
	}
	
	/// uses relative formatting for times less than a day ago
	func relativeText() -> some View {
		HStack {
			let relativeCutoff = Calendar.current.date(byAdding: .day, value: -1, to: .now)!
			if self > relativeCutoff {
				let formatter = Self.relativeStartTimeFormatter
				Text("\(formatter.string(from: self, to: .now)!) ago", comment: "Used for matches less than a day ago. %@ is replaced by the number of hours/minutes, e.g. '3h ago'.")
					.foregroundStyle(.secondary)
			} else {
				Text(self, formatter: Self.startDateFormatter)
				Text(self, formatter: Self.startTimeFormatter)
					.foregroundStyle(.secondary)
			}
		}
	}
}

#if DEBUG
struct MatchCell_Previews: PreviewProvider {
	static let demotion = CompetitiveUpdate.example(tierChange: (6, 5), tierProgressChange: (10, 80), index: 0)
		<- { $0.afkPenalty = -7 }
	static let decrease = CompetitiveUpdate.example(tierChange: (8, 8), tierProgressChange: (60, 40), index: 1)
	static let unchanged = CompetitiveUpdate.example(tierChange: (12, 12), tierProgressChange: (50, 50), index: 2)
	static let increase = CompetitiveUpdate.example(tierChange: (8, 8), tierProgressChange: (40, 60), index: 3)
	static let promotion = CompetitiveUpdate.example(tierChange: (20, 21), tierProgressChange: (80, 10), index: 4) <- {
		$0.afkPenalty = -3
		$0.performanceBonus = 9
	}
	
	static let unranked = CompetitiveUpdate.example(tierChange: (0, 0), tierProgressChange: (0, 0), index: 5)
	
	static let jump = CompetitiveUpdate.example(tierChange: (11, 13), tierProgressChange: (90, 30), index: 6)
		<- { $0.performanceBonus = 14 }
	
	static let withinImmortal = CompetitiveUpdate.example(tierChange: (21, 21), tierProgressChange: (290, 310))
	static let promotionToRadiant = CompetitiveUpdate.example(tierChange: (21, 24), tierProgressChange: (379, 400), ratingEarned: 21)
	
	static let dodge = CompetitiveUpdate(
		id: .init(),
		mapID: nil,
		startTime: .init(timeIntervalSinceNow: -234567),
		tierBeforeUpdate: 15,
		tierAfterUpdate: 15,
		tierProgressBeforeUpdate: 44,
		tierProgressAfterUpdate: 41,
		ratingEarned: -3
	)
	
	static let allExamples = [
		demotion, decrease, unchanged, increase, promotion,
		dodge, unranked, jump, withinImmortal, promotionToRadiant,
	]
	
	static var previews: some View {
		List {
			MatchCell(
				match: allExamples.first! <- { $0.id = PreviewData.singleMatch.id },
				userID: PreviewData.userID,
				filter: .init(),
				matchDetails: .init(preview: PreviewData.singleMatch)
			)
			
			ForEach(allExamples.dropFirst()) {
				MatchCell(match: $0, userID: PreviewData.userID, filter: .init())
			}
		}
		.withToolbar(allowLargeTitles: false) // otherwise NavigationLink grays out accent colors
	}
}
#endif
