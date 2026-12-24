import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

enum MatchScoreboardSort: String, CaseIterable, Identifiable {
	case score = "Performance Score"
	case kast = "KAST"
	case adr = "ADR"
	case deaths = "Deaths"
	case kills = "Kills"
	case acs = "ACS"
	
	var id: String { rawValue }
	
	static func availableOptions(isTeamDeathmatch: Bool, isDeathmatch: Bool = false) -> [MatchScoreboardSort] {
		if isDeathmatch {
			return [.kills, .acs, .score, .deaths]
		}
		if isTeamDeathmatch {
			return [.acs, .score, .kills, .deaths, .adr]
		}
		return allCases
	}
	
	func displayTitle(isTeamDeathmatch: Bool, isDeathmatch: Bool = false) -> String {
		if isDeathmatch {
			switch self {
			case .acs: return String(localized: "Match Score")
			case .score: return String(localized: "Performance Score")
			case .kast: return String(localized: "KAST")
			case .adr: return String(localized: "ADR")
			case .deaths: return String(localized: "Deaths")
			case .kills: return String(localized: "Kills")
			}
		}
		if isTeamDeathmatch {
			switch self {
			case .acs: return String(localized: "Match Score")
			case .adr: return String(localized: "Total Damage")
			case .score: return String(localized: "Performance Score")
			case .kast: return String(localized: "KAST")
			case .deaths: return String(localized: "Deaths")
			case .kills: return String(localized: "Kills")
			}
		}
		switch self {
		case .score: return String(localized: "Performance Score")
		case .kast: return String(localized: "KAST")
		case .adr: return String(localized: "ADR")
		case .deaths: return String(localized: "Deaths")
		case .kills: return String(localized: "Kills")
		case .acs: return String(localized: "ACS")
		}
	}
	
	func compactTitle(isTeamDeathmatch: Bool, isDeathmatch: Bool = false) -> String {
		if isDeathmatch {
			switch self {
			case .acs: return String(localized: "Match Score")
			case .score: return String(localized: "Perf Score")
			case .kast: return String(localized: "KAST")
			case .adr: return String(localized: "ADR")
			case .deaths: return String(localized: "Deaths")
			case .kills: return String(localized: "Kills")
			}
		}
		if isTeamDeathmatch {
			switch self {
			case .acs: return String(localized: "Match Score")
			case .adr: return String(localized: "Damage")
			case .score: return String(localized: "Perf Score")
			case .kast: return String(localized: "KAST")
			case .deaths: return String(localized: "Deaths")
			case .kills: return String(localized: "Kills")
			}
		}
		switch self {
		case .score: return String(localized: "Score")
		case .kast: return String(localized: "KAST")
		case .adr: return String(localized: "ADR")
		case .deaths: return String(localized: "Deaths")
		case .kills: return String(localized: "Kills")
		case .acs: return String(localized: "ACS")
		}
	}
}

struct ScoreboardView: View {
	let data: MatchViewData
	let analytics: MatchAnalytics
	let focusedPlayerID: Player.ID
	var groupedByTeam: Bool = true
	var isCompact: Bool = false
	var sort: MatchScoreboardSort = .acs
	var resolvedUsers: [Player.ID: User] = [:]
	@Binding var highlight: PlayerHighlightInfo
	var onSelectFocus: ((Player.ID) -> Void)? = nil
	
	@Environment(\.valorantLoad) private var load
	@AppStorage(AppSettings.PrivacyKeys.streamerMode) private var streamerMode = false
	@State private var expandedPlayers: Set<Player.ID> = []
	@State private var cachedLayoutKey: LayoutKey?
	@State private var cachedOrderedTeams: [Team] = []
	@State private var cachedTeamPlayers: [Team.ID: [Player]] = [:]
	@State private var cachedCombinedPlayers: [Player] = []
	@State private var cachedHasGroupedTeams = false
	
	private struct LayoutKey: Equatable {
		var matchID: Match.ID
		var sort: MatchScoreboardSort
		var groupedByTeam: Bool
		var focusedTeamID: Team.ID?
	}
	
	private var currentLayoutKey: LayoutKey {
		LayoutKey(
			matchID: data.details.id,
			sort: sort,
			groupedByTeam: groupedByTeam,
			focusedTeamID: focusedTeamID
		)
	}
	
	var body: some View {
		LazyVStack(alignment: .leading, spacing: 14) {
			if data.isGauntlet, groupedByTeam, let gauntlet = analytics.gauntlet {
				gauntletTeamSections(gauntlet: gauntlet)
			} else if data.isMultiTeam {
				multiTeamSections
			} else if groupedByTeam {
				teamSections
			} else {
				combinedSection
			}
		}
		.onAppear {
			recomputeLayoutIfNeeded()
		}
		.onChange(of: currentLayoutKey) { _ in
			recomputeLayoutIfNeeded()
		}
	}
	
	private func recomputeLayoutIfNeeded() {
		let key = currentLayoutKey
		guard cachedLayoutKey != key else { return }
		cachedLayoutKey = key
		let focusTeamID = key.focusedTeamID
		cachedOrderedTeams = data.details.teams.sorted { lhs, rhs in
			if lhs.id == focusTeamID { return true }
			if rhs.id == focusTeamID { return false }
			return lhs.won && !rhs.won
		}
		let grouped = Dictionary(grouping: data.details.players, by: \.teamID)
		cachedHasGroupedTeams = grouped.values.contains { $0.count > 1 }
		var sortedByTeam: [Team.ID: [Player]] = Dictionary(minimumCapacity: grouped.count)
		for (teamID, players) in grouped {
			sortedByTeam[teamID] = sortedPlayers(players)
		}
		cachedTeamPlayers = sortedByTeam
		cachedCombinedPlayers = sortedPlayers(data.details.players.filter { $0.teamID != .neutral })
	}
	
	@ViewBuilder
	private var teamSections: some View {
		let focusTeamID = focusedTeamID
		let orderedTeams = cachedLayoutKey == currentLayoutKey ? cachedOrderedTeams : data.details.teams
		
		ForEach(orderedTeams) { team in
			let teamPlayers = cachedTeamPlayers[team.id] ?? sortedPlayers(data.details.players.filter { $0.teamID == team.id })
			let isOwnTeam = team.id == focusTeamID
			let headerTitle: LocalizedStringKey = isOwnTeam ? "YOUR TEAM" : "ENEMY TEAM"
			
			LazyVStack(alignment: .leading, spacing: 8) {
				HStack {
					Text(headerTitle)
						.font(.caption.weight(.semibold))
						.foregroundStyle(.secondary)
					if data.isTeamDeathmatch {
						Spacer()
						Text("\(team.pointCount) PTS")
							.font(.caption.weight(.bold).monospacedDigit())
							.foregroundStyle(isOwnTeam ? Color.valorantBlue : Color.valorantRed)
					}
				}
				.padding(.horizontal, 4)
				
				ForEach(teamPlayers) { player in
					ScoreboardRowView(
						player: player,
						data: data,
						analytics: analytics,
						isFocused: player.id == focusedPlayerID,
						isCompact: isCompact,
						isExpanded: expandedPlayers.contains(player.id),
						streamerMode: streamerMode,
						resolvedUsers: resolvedUsers,
						highlight: $highlight,
						onToggleExpand: { toggleExpand(player.id) },
						onFocus: { onSelectFocus?(player.id) }
					)
				}
			}
		}
	}
	
	@ViewBuilder
	private var combinedSection: some View {
		let allSorted = cachedLayoutKey == currentLayoutKey
			? cachedCombinedPlayers
			: sortedPlayers(data.details.players.filter { $0.teamID != .neutral })
		LazyVStack(spacing: 8) {
			ForEach(allSorted) { player in
				ScoreboardRowView(
					player: player,
					data: data,
					analytics: analytics,
					isFocused: player.id == focusedPlayerID,
					isCompact: isCompact,
					isExpanded: expandedPlayers.contains(player.id),
					streamerMode: streamerMode,
					resolvedUsers: resolvedUsers,
					highlight: $highlight,
					onToggleExpand: { toggleExpand(player.id) },
					onFocus: { onSelectFocus?(player.id) }
				)
			}
		}
	}
	
	@ViewBuilder
	private var multiTeamSections: some View {
		let hasGroupedTeams = cachedLayoutKey == currentLayoutKey
			? cachedHasGroupedTeams
			: Dictionary(grouping: data.details.players, by: \.teamID).values.contains { $0.count > 1 }
		
		if data.isDeathmatch || !hasGroupedTeams || !groupedByTeam {
			let sorted = cachedLayoutKey == currentLayoutKey
				? cachedCombinedPlayers
				: sortedPlayers(data.details.players.filter { $0.teamID != .neutral })
			ForEach(sorted) { player in
				let rank = analytics.deathmatch?.summary(for: player.id)?.placement
					?? data.placement(of: player.teamID)
				let placement = rank.map(PlacementFormatter.ordinal)
				ScoreboardRowView(
					player: player,
					data: data,
					analytics: analytics,
					placement: placement,
					isFocused: player.id == focusedPlayerID,
					isCompact: isCompact,
					isExpanded: expandedPlayers.contains(player.id),
					streamerMode: streamerMode,
					resolvedUsers: resolvedUsers,
					highlight: $highlight,
					onToggleExpand: { toggleExpand(player.id) },
					onFocus: { onSelectFocus?(player.id) }
				)
			}
		} else {
			ForEach(Array(data.rankedTeams.enumerated()), id: \.element.id) { index, team in
				let teamPlayers = cachedTeamPlayers[team.id] ?? sortedPlayers(data.details.players.filter { $0.teamID == team.id })
				let placementRank = team.placement ?? (index + 1)
				let placement = PlacementFormatter.ordinal(placementRank)
				let teamColor = data.relativeColor(of: team.id) ?? .valorantRed
				
				LazyVStack(alignment: .leading, spacing: 8) {
					HStack(spacing: 8) {
						Text(placement.uppercased())
							.font(.caption.weight(.bold))
							.foregroundStyle(teamColor)
						
						if let mascotAsset = team.id.gauntletMascotAssetName {
							Image.bundledAsset(mascotAsset)
								.resizable()
								.scaledToFit()
								.frame(width: 18, height: 18)
						}
						
						if let teamName = team.id.gauntletDisplayName {
							Text(teamName)
								.font(.caption.weight(.semibold))
								.foregroundStyle(teamColor)
								.lineLimit(1)
								.fixedSize(horizontal: true, vertical: false)
						}
						
						if team.id == focusedTeamID {
							Text("YOUR TEAM")
								.font(.caption2.weight(.bold))
								.foregroundStyle(Color.valorantSelf)
						}
						
						Spacer()
						
						if let health = team.health, health.starting > 0 {
							Text("\(health.ending)/\(health.starting) HP")
								.font(.caption.monospacedDigit())
								.foregroundStyle(.secondary)
						} else if team.pointCount > 0 {
							Text("\(team.pointCount) pts")
								.font(.caption.monospacedDigit())
								.foregroundStyle(.secondary)
						}
					}
					.padding(.horizontal, 4)
					.padding(.top, index == 0 ? 0 : 4)
					
					ForEach(teamPlayers) { player in
						ScoreboardRowView(
							player: player,
							data: data,
							analytics: analytics,
							isFocused: player.id == focusedPlayerID,
							isCompact: isCompact,
							isExpanded: expandedPlayers.contains(player.id),
							streamerMode: streamerMode,
							resolvedUsers: resolvedUsers,
							highlight: $highlight,
							onToggleExpand: { toggleExpand(player.id) },
							onFocus: { onSelectFocus?(player.id) }
						)
					}
				}
			}
		}
	}
	
	@ViewBuilder
	private func gauntletTeamSections(gauntlet: GauntletMatchAnalytics) -> some View {
		ForEach(gauntlet.orderedTeamSummaries) { teamSummary in
			let teamPlayers = cachedTeamPlayers[teamSummary.teamID]
				?? sortedPlayers(data.details.players.filter { $0.teamID == teamSummary.teamID })
			GauntletTeamCardView(
				teamSummary: teamSummary,
				players: teamPlayers,
				data: data,
				analytics: analytics,
				gauntlet: gauntlet,
				focusedPlayerID: focusedPlayerID,
				isFocusedTeam: teamSummary.teamID == focusedTeamID,
				expandedPlayers: expandedPlayers,
				resolvedUsers: resolvedUsers,
				highlight: $highlight,
				onToggleExpand: toggleExpand,
				onSelectFocus: { id in onSelectFocus?(id) }
			)
		}
	}
	
	private var focusedTeamID: Team.ID? {
		data.players[focusedPlayerID]?.teamID ?? data.myself?.teamID
	}
	
	private func toggleExpand(_ id: Player.ID) {
		withAnimation(.easeInOut(duration: Double(0.2))) {
			if expandedPlayers.contains(id) {
				expandedPlayers.remove(id)
			} else {
				expandedPlayers.insert(id)
			}
		}
	}
	
	private func sortedPlayers(_ players: [Player]) -> [Player] {
		players.sorted { lhs, rhs in
			let l = analytics.byPlayer[lhs.id]
			let r = analytics.byPlayer[rhs.id]
			switch sort {
			case .score:
				let lv = l?.performanceScore ?? 0
				let rv = r?.performanceScore ?? 0
				if lv != rv { return lv > rv }
			case .kast:
				let lv = l?.kastPercent ?? 0
				let rv = r?.kastPercent ?? 0
				if abs(lv - rv) > 0.01 { return lv > rv }
			case .adr:
				let lv = l?.adr ?? 0
				let rv = r?.adr ?? 0
				if abs(lv - rv) > 0.01 { return lv > rv }
			case .deaths:
				let lv = l?.deaths ?? 0
				let rv = r?.deaths ?? 0
				if lv != rv { return lv < rv }
			case .kills:
				let lv = l?.kills ?? 0
				let rv = r?.kills ?? 0
				if lv != rv { return lv > rv }
				if let lRank = analytics.deathmatch?.summary(for: lhs.id)?.placement,
				   let rRank = analytics.deathmatch?.summary(for: rhs.id)?.placement,
				   lRank != rRank {
					return lRank < rRank
				}
			case .acs:
				if data.isDeathmatch || data.isTeamDeathmatch {
					if lhs.score != rhs.score { return lhs.score > rhs.score }
				} else {
					let lv = l?.acs ?? Double(lhs.score)
					let rv = r?.acs ?? Double(rhs.score)
					if abs(lv - rv) > 0.01 { return lv > rv }
				}
			}
			if let lRank = analytics.deathmatch?.summary(for: lhs.id)?.placement,
			   let rRank = analytics.deathmatch?.summary(for: rhs.id)?.placement,
			   lRank != rRank {
				return lRank < rRank
			}
			return lhs.score > rhs.score
		}
	}
}

struct ScoreboardRowView: View {
	let player: Player
	let data: MatchViewData
	let analytics: MatchAnalytics
	var placement: String? = nil
	var isFocused: Bool = false
	var isCompact: Bool = false
	var isExpanded: Bool = false
	var streamerMode: Bool = false
	var resolvedUsers: [Player.ID: User] = [:]
	@Binding var highlight: PlayerHighlightInfo
	var onToggleExpand: () -> Void = {}
	var onFocus: () -> Void = {}
	
	@LocalData var playerUser: User?
	@LocalData var summary: CareerSummary?
	
	@Environment(\.shouldAnonymize) private var shouldAnonymize
	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons
	@Environment(\.valorantLoad) private var load
	@Environment(\.colorScheme) private var colorScheme
	@State private var agentMasteryLevel: Int?
	@State private var didAttemptMasteryLoad = false
	
	private static let partyPalette: [Color] = [
		Color.orange,
		Color.purple,
		Color.cyan,
		Color.pink,
		Color.mint,
	]
	
	init(
		player: Player,
		data: MatchViewData,
		analytics: MatchAnalytics,
		placement: String? = nil,
		isFocused: Bool = false,
		isCompact: Bool = false,
		isExpanded: Bool = false,
		streamerMode: Bool = false,
		resolvedUsers: [Player.ID: User] = [:],
		highlight: Binding<PlayerHighlightInfo>,
		onToggleExpand: @escaping () -> Void = {},
		onFocus: @escaping () -> Void = {}
	) {
		self.player = player
		self.data = data
		self.analytics = analytics
		self.placement = placement
		self.isFocused = isFocused
		self.isCompact = isCompact
		self.isExpanded = isExpanded
		self.streamerMode = streamerMode
		self.resolvedUsers = resolvedUsers
		self._highlight = highlight
		self.onToggleExpand = onToggleExpand
		self.onFocus = onFocus
		self._playerUser = .init(id: player.id)
		self._summary = .init(id: player.id)
	}
	
	var body: some View {
		let pStats = analytics.byPlayer[player.id]
		let leadColor = leadingAccentColor
		let trailColor = trailingPartyColor
		
		HStack(spacing: 0) {
			Rectangle()
				.fill(leadColor)
				.frame(width: 4)
			
			VStack(spacing: 10) {
				if isCompact {
					compactHeader(stats: pStats)
				} else {
					standardHeader
					metricsStrip(stats: pStats)
				}
				
				if isExpanded, let pStats {
					Divider().opacity(Double(0.28))
					expandedDetails(stats: pStats)
				}
			}
			.padding(.horizontal, 12)
			.padding(.vertical, 10)
			.contentShape(Rectangle())
			.onTapGesture {
				onToggleExpand()
			}
			
			Rectangle()
				.fill(trailColor)
				.frame(width: 4)
		}
		.clipShape(RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
		.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme)
		.overlay {
			if isFocused {
				RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous)
					.strokeBorder(Color.valorantSelf.opacity(Double(0.7)), lineWidth: 1.5)
			}
		}
		.withLocalData($playerUser, id: player.id)
		.withLocalData($summary, id: player.id)
		.task(id: isExpanded) {
			guard isExpanded, !didAttemptMasteryLoad, let agentID = player.agentID else { return }
			didAttemptMasteryLoad = true
			await load { client in
				if let mastery = try? await client.getAgentMastery(userID: player.id),
				   let entry = mastery.entry(for: agentID) {
					let lifetime = max(
						entry.flourish?.longLevel ?? 0,
						entry.trackProgressList.first?.trackLevel ?? 0,
						entry.flourish?.shortLevel ?? 0
					)
					if lifetime > 0 {
						agentMasteryLevel = lifetime
					}
				}
			}
		}
	}
	
	private var leadingAccentColor: Color {
		if isFocused { return .valorantSelf }
		return data.relativeColor(of: player.teamID) ?? .valorantBlue
	}
	
	private var trailingPartyColor: Color {
		if let partyIdx = data.parties.firstIndex(of: player.partyID) {
			return Self.partyPalette[partyIdx % Self.partyPalette.count]
		}
		return leadingAccentColor.opacity(Double(0.6))
	}
	
	private var resolvedName: String {
		if shouldAnonymize(player.id) { return String(localized: "Player") }
		if streamerMode { return player.streamerDisplayName(in: data, assets: assets) }
		if !player.gameName.isEmpty { return player.gameName }
		if let u = resolvedUsers[player.id], !u.gameName.isEmpty { return u.gameName }
		if let u = playerUser, !u.gameName.isEmpty { return u.gameName }
		return player.resolvedDisplayName(using: resolvedUsers)
	}
	
	private var resolvedTag: String {
		if shouldAnonymize(player.id) { return "" }
		if streamerMode { return "" }
		if !player.tagLine.isEmpty { return player.tagLine }
		if let u = resolvedUsers[player.id], !u.tagLine.isEmpty { return u.tagLine }
		if let u = playerUser, !u.tagLine.isEmpty { return u.tagLine }
		return player.resolvedTagLine(using: resolvedUsers)
	}
	
	private var resolvedTier: Int {
		if player.competitiveTier >= 3 { return player.competitiveTier }
		if let currentAct = seasons?.currentAct()?.id,
		   let tier = summary?.competitiveInfo?.bySeason?[currentAct]?.competitiveTier,
		   tier >= 3 {
			return tier
		}
		if let latest = summary?.latestUpdate?.tierAfterUpdate, latest >= 3 {
			return latest
		}
		return player.competitiveTier
	}
	
	private var standardHeader: some View {
		HStack(spacing: 10) {
			if let placement {
				Text(placement)
					.font(.caption2.bold())
					.foregroundStyle(.secondary)
					.frame(minWidth: 24)
			}
			
			agentAvatar(size: 38)
			
			VStack(alignment: .leading, spacing: 2) {
				HStack(spacing: 4) {
					if analytics.matchMVPID == player.id {
						Image(systemName: "crown.fill")
							.font(.caption.bold())
							.foregroundStyle(Color.valorantGold)
					} else if analytics.teamMVPByTeam[player.teamID] == player.id {
						Image(systemName: "crown.fill")
							.font(.caption2.bold())
							.foregroundStyle(.secondary)
					}
					
					Text(resolvedName)
						.font(.subheadline.weight(.bold))
						.lineLimit(1)
					
					if !resolvedTag.isEmpty {
						Text("#\(resolvedTag)")
							.font(.caption)
							.foregroundStyle(.secondary)
							.lineLimit(1)
					}
				}
				
				rankLine
			}
			
			Spacer(minLength: 4)
			
			profileLinkBadge
			
			Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
				.font(.caption2.weight(.semibold))
				.foregroundStyle(.secondary)
		}
	}
	
	private func compactHeader(stats: MatchAnalytics.PlayerMatchAnalytics?) -> some View {
		HStack(spacing: 6) {
			if let placement, data.isDeathmatch {
				Text(placement)
					.font(.caption2.bold().monospacedDigit())
					.foregroundStyle(.secondary)
					.frame(minWidth: 22, alignment: .leading)
			}
			agentAvatar(size: 36)
			
			VStack(alignment: .leading, spacing: 2) {
				HStack(spacing: 3) {
					if analytics.matchMVPID == player.id {
						Image(systemName: "crown.fill")
							.font(.caption2.bold())
							.foregroundStyle(Color.valorantGold)
					} else if analytics.teamMVPByTeam[player.teamID] == player.id {
						Image(systemName: "crown.fill")
							.font(.caption2.bold())
							.foregroundStyle(.secondary)
					}
					HStack(spacing: 0) {
						Text(resolvedName)
							.font(.subheadline.weight(.bold))
							.lineLimit(1)
							.layoutPriority(1)
						if !resolvedTag.isEmpty {
							Text("#\(resolvedTag)")
								.font(.caption)
								.foregroundStyle(.secondary)
								.lineLimit(1)
								.layoutPriority(-1)
						}
					}
				}
				if resolvedTier >= 3 {
					rankLine
				}
			}
			.frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
			
			if let stats {
				VStack(spacing: 1) {
					Text("\(stats.kills)/\(stats.deaths)/\(stats.assists)")
						.font(.caption.weight(.bold).monospacedDigit())
						.lineLimit(1)
						.minimumScaleFactor(0.8)
					Text("K/D/A")
						.scaledFont(size: 9, weight: .semibold, relativeTo: .caption2, maxSize: 13)
						.foregroundStyle(.secondary)
				}
				.frame(minWidth: 50)
				
				if data.isTeamDeathmatch || data.isDeathmatch {
					VStack(spacing: 1) {
						Text(String(format: "%.2f", stats.kd))
							.font(.caption.weight(.bold).monospacedDigit())
							.lineLimit(1)
							.minimumScaleFactor(0.8)
						Text("K/D")
							.scaledFont(size: 9, weight: .semibold, relativeTo: .caption2, maxSize: 13)
							.foregroundStyle(.secondary)
					}
					.frame(minWidth: 36)
					
					VStack(spacing: 1) {
						Text("\(stats.score)")
							.font(.caption.weight(.bold).monospacedDigit())
							.lineLimit(1)
							.minimumScaleFactor(0.8)
						Text("PTS")
							.scaledFont(size: 9, weight: .semibold, relativeTo: .caption2, maxSize: 13)
							.foregroundStyle(.secondary)
					}
					.frame(minWidth: 38)
				} else {
					VStack(spacing: 1) {
						Text(stats.performanceScore > 0 ? "\(stats.performanceScore)" : "—")
							.font(.caption.weight(.bold).monospacedDigit())
							.lineLimit(1)
							.minimumScaleFactor(0.8)
						Text("SCORE")
							.scaledFont(size: 9, weight: .semibold, relativeTo: .caption2, maxSize: 13)
							.foregroundStyle(.secondary)
					}
					.frame(minWidth: 36)
					
					VStack(spacing: 1) {
						Text("\(Int(stats.acs.rounded()))")
							.font(.caption.weight(.bold).monospacedDigit())
							.lineLimit(1)
							.minimumScaleFactor(0.8)
						Text("ACS")
							.scaledFont(size: 9, weight: .semibold, relativeTo: .caption2, maxSize: 13)
							.foregroundStyle(.secondary)
					}
					.frame(minWidth: 30)
				}
			}
			
			Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
				.font(.caption2.weight(.semibold))
				.foregroundStyle(.secondary)
		}
	}
	
	@ViewBuilder
	private var rankLine: some View {
		let curTier = resolvedTier
		let curInfo = seasons?.currentTierInfo(number: curTier)
		let curName = curInfo?.name ?? (curTier == 0 ? String(localized: "UNRANKED") : String(localized: "TIER \(curTier)"))
		let peakInfo = summary?.peakRankInfo(seasons: seasons)
		
		HStack(spacing: 4) {
			if let peakInfo, peakInfo.number > curTier, curTier >= 3 {
				if let tri = peakInfo.rankTriangleUpwards {
					tri.view(shouldLoadImmediately: true)
						.frame(width: 11, height: 11)
				}
				Image(systemName: "arrow.right")
					.scaledFont(size: 8, weight: .bold, relativeTo: .caption2, maxSize: 11.5)
					.foregroundStyle(.secondary)
			}
			
			CompetitiveTierImage(tier: curTier, time: data.details.matchInfo.gameStart)
				.frame(width: 14, height: 14)
			
			Text(curName.uppercased())
				.scaledFont(size: 10, weight: .semibold, relativeTo: .caption2, maxSize: 14)
				.foregroundStyle(.secondary)
				.lineLimit(1)
		}
	}
	
	@ViewBuilder
	private func agentAvatar(size: CGFloat) -> some View {
		Group {
			if let agentID = player.agentID {
				AgentImage.icon(
					agentID,
					teamID: player.teamID,
					isOVariant: data.isGauntletOVariant(for: player)
				)
			} else {
				Image(systemName: "eye.fill")
					.foregroundStyle(.secondary)
			}
		}
		.frame(width: size, height: size)
		.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
		.clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
	}
	
	private var profileLinkBadge: some View {
		TransparentNavigationLink {
			MatchListView(userID: player.id)
		} label: {
			ZStack {
				Circle()
					.fill(.tint)
					.frame(width: 24, height: 24)
				Image(systemName: "person.fill")
					.scaledFont(size: 12, weight: .bold, relativeTo: .caption2, maxSize: 16)
					.foregroundStyle(.white)
			}
		}
		.buttonStyle(.plain)
	}
	
	@ViewBuilder
	private func metricsStrip(stats: MatchAnalytics.PlayerMatchAnalytics?) -> some View {
		if let stats {
			let kdColor: Color = stats.kd >= 1.5 ? Color.valorantBlue : stats.kd < 0.9 ? Color.valorantRed : .primary
			HStack(spacing: 0) {
				metricColumn(
					value: String(format: "%.2f", stats.kd),
					label: "K/D",
					valueColor: kdColor
				)
				metricColumn(
					value: "\(stats.kills) / \(stats.deaths) / \(stats.assists)",
					label: "K/D/A",
					valueColor: .primary
				)
				if data.isDeathmatch, let dmSummary = analytics.deathmatch?.summary(for: player.id) {
					metricColumn(
						value: "\(dmSummary.bestKillStreak)",
						label: "STREAK",
						valueColor: .primary
					)
					metricColumn(
						value: "\(stats.score)",
						label: "PTS",
						valueColor: .primary
					)
				} else if data.isTeamDeathmatch {
					metricColumn(
						value: "\(stats.totalDamage)",
						label: "DMG",
						valueColor: .primary
					)
					metricColumn(
						value: "\(stats.score)",
						label: "PTS",
						valueColor: .primary
					)
				} else {
					metricColumn(
						value: stats.performanceScore > 0 ? "\(stats.performanceScore)" : "—",
						label: "SCORE",
						valueColor: .primary
					)
					metricColumn(
						value: "\(Int(stats.acs.rounded()))",
						label: "ACS",
						valueColor: .primary
					)
				}
			}
		}
	}
	
	private func metricColumn(value: String, label: LocalizedStringKey, valueColor: Color) -> some View {
		VStack(spacing: 2) {
			Text(value)
				.font(.subheadline.weight(.bold).monospacedDigit())
				.foregroundStyle(valueColor)
				.lineLimit(1)
				.minimumScaleFactor(0.8)
			Text(label)
				.scaledFont(size: 10, weight: .semibold, relativeTo: .caption2, maxSize: 14)
				.foregroundStyle(.secondary)
		}
		.frame(maxWidth: .infinity)
	}
	
	private func expandedDetails(stats: MatchAnalytics.PlayerMatchAnalytics) -> some View {
		VStack(spacing: 10) {
			TransparentNavigationLink {
				MatchListView(userID: player.id)
			} label: {
				HStack(spacing: 8) {
					Image(systemName: "person.circle")
						.font(.subheadline.weight(.medium))
						.foregroundStyle(.secondary)
					Text("Open profile")
						.font(.subheadline.weight(.medium))
						.foregroundStyle(.primary)
					Spacer()
					Image(systemName: "chevron.right")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.secondary)
				}
				.padding(.horizontal, 12)
				.padding(.vertical, 10)
				.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
			}
			.buttonStyle(.plain)
			
			if data.isDeathmatch, let dmSummary = analytics.deathmatch?.summary(for: player.id) {
				VStack(spacing: 8) {
					expandedStatRow("Placement", value: "\(PlacementFormatter.ordinal(dmSummary.placement)) of \(dmSummary.totalPlayers)")
					expandedStatRow("Kills / Min", value: String(format: "%.2f", dmSummary.killsPerMinute))
					expandedStatRow("Best Kill Streak", value: "\(dmSummary.bestKillStreak)")
					if let pace = dmSummary.avgSecondsBetweenKills {
						expandedStatRow("Avg Kill Pace", value: String(format: "%.1fs", pace))
					}
					if let avgRange = dmSummary.avgKillRangeMeters {
						expandedStatRow("Avg Kill Range", value: String(format: "%.1fm", avgRange))
					}
					if let longest = dmSummary.longestKillRangeMeters {
						expandedStatRow("Longest Kill", value: String(format: "%.0fm", longest))
					}
					if let topWeaponID = dmSummary.topWeaponID {
						let wName = assets?.weapons[topWeaponID]?.displayName ?? (topWeaponID == .melee ? String(localized: "Melee") : String(localized: "Weapon"))
						expandedStatRow("Top Weapon", value: wName)
					}
				}
			} else if data.isTeamDeathmatch, let tdmSummary = analytics.tdm?.summary(for: player.id) {
				VStack(spacing: 8) {
					expandedStatRow("Total Damage", value: "\(tdmSummary.totalDamage)")
					expandedStatRow("Damage / Min", value: "\(Int(tdmSummary.damagePerMinute.rounded()))")
					expandedStatRow("Kills / Min", value: String(format: "%.2f", tdmSummary.killsPerMinute))
					expandedStatRow("Best Kill Streak", value: "\(tdmSummary.bestKillStreak)")
					expandedStatRow("Headshot Rate", value: "\(Int(stats.hsPercent.rounded())) %")
					expandedStatRow("Ability Casts", value: "\(stats.abilityCasts)")
				}
			} else {
				VStack(spacing: 8) {
					expandedStatRow("ADR", value: "\(Int(stats.adr.rounded()))")
					expandedStatRow("Headshot Rate", value: "\(Int(stats.hsPercent.rounded())) %")
					expandedStatRow("KAST", value: "\(Int(stats.kastPercent.rounded())) %")
					expandedStatRow("First Bloods", value: "\(stats.firstBloods)")
					expandedStatRow("First Deaths", value: "\(stats.firstDeaths)")
				}
			}
			
			Divider().opacity(Double(0.28))
			
			VStack(spacing: 8) {
				HStack {
					Text("Performance Score")
						.font(.subheadline)
						.foregroundStyle(.secondary)
					Spacer()
					Text("\(stats.performanceScore)")
						.font(.subheadline.weight(.bold).monospacedDigit())
				}
				
				subScoreStatRow("Fights", value: stats.fightsScore)
				subScoreStatRow("Support", value: stats.supportScore)
			}
			
			Divider().opacity(Double(0.28))
			
			let accountLevel = player.accountLevel ?? 0
			HStack {
				Text(agentMasteryLevel != nil || accountLevel <= 0 ? LocalizedStringKey("Agent Mastery Level") : LocalizedStringKey("Account Level"))
					.font(.subheadline)
					.foregroundStyle(.secondary)
				Spacer()
				if let mastery = agentMasteryLevel {
					Text("\(mastery)")
						.font(.subheadline.weight(.bold).monospacedDigit())
				} else if accountLevel > 0 {
					Text("\(accountLevel)")
						.font(.subheadline.weight(.bold).monospacedDigit())
				} else {
					Text(didAttemptMasteryLoad ? "—" : "...")
						.font(.subheadline.weight(.bold).monospacedDigit())
						.foregroundStyle(.secondary)
				}
			}
			
			if !isFocused {
				Button {
					onFocus()
				} label: {
					HStack {
						Label("Focus Player", systemImage: "scope")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.tint)
						Spacer()
					}
					.padding(.top, 2)
				}
				.buttonStyle(.plain)
			}
		}
	}
	
	private func expandedStatRow(_ label: LocalizedStringKey, value: String) -> some View {
		HStack {
			Text(label)
				.font(.subheadline)
				.foregroundStyle(.secondary)
			Spacer()
			Text(value)
				.font(.subheadline.weight(.bold).monospacedDigit())
				.foregroundStyle(.primary)
		}
	}
	
	private func subScoreStatRow(_ label: LocalizedStringKey, value: Int) -> some View {
		HStack(spacing: 6) {
			Text(label)
				.font(.subheadline)
				.foregroundStyle(.secondary)
			Spacer()
			Text("\(value)")
				.font(.subheadline.weight(.bold).monospacedDigit())
			Group {
				if value >= 330 {
					Image(systemName: "chevron.up.2")
						.foregroundStyle(.green)
				} else if value >= 270 {
					Image(systemName: "chevron.up")
						.foregroundStyle(.green)
				} else if value >= 210 {
					Image(systemName: "minus")
						.foregroundStyle(.secondary)
				} else if value >= 170 {
					Image(systemName: "chevron.down")
						.foregroundStyle(Color.valorantRed)
				} else {
					Image(systemName: "chevron.down.2")
						.foregroundStyle(Color.valorantRed)
				}
			}
			.font(.caption.weight(.bold))
			.frame(width: 14)
		}
	}
}

// MARK: - Gauntlet Scoreboard Components

struct GauntletTeamCardView: View {
	let teamSummary: GauntletTeamSummary
	let players: [Player]
	let data: MatchViewData
	let analytics: MatchAnalytics
	let gauntlet: GauntletMatchAnalytics
	let focusedPlayerID: Player.ID
	let isFocusedTeam: Bool
	let expandedPlayers: Set<Player.ID>
	let resolvedUsers: [Player.ID: User]
	@Binding var highlight: PlayerHighlightInfo
	let onToggleExpand: (Player.ID) -> Void
	let onSelectFocus: (Player.ID) -> Void
	
	@Environment(\.colorScheme) private var colorScheme
	
	private var teamColor: Color {
		data.relativeColor(of: teamSummary.teamID) ?? .valorantRed
	}
	
	var body: some View {
		let endingHP = teamSummary.endingHealth ?? 0
		let startingHP = teamSummary.startingHealth ?? gauntlet.maxHP
		let isWinner = teamSummary.placement == 1 || teamSummary.won
		
		HStack(spacing: 0) {
			// Left colored mascot rail
			ZStack {
				Rectangle()
					.fill(teamColor.opacity(endingHP > 0 || isWinner ? Double(0.92) : Double(0.78)))
				
				VStack(spacing: 4) {
					if let mascot = teamSummary.teamID.gauntletMascotAssetName {
						Image.bundledAsset(mascot)
							.resizable()
							.scaledToFit()
							.frame(width: 28, height: 28)
							.shadow(color: .black.opacity(Double(0.28)), radius: 2, y: 1)
					} else {
						Text("#\(teamSummary.placement)")
							.font(.caption.weight(.black))
							.foregroundStyle(.white)
					}
				}
			}
			.frame(width: 40)
			.frame(maxHeight: .infinity)
			
			VStack(spacing: 0) {
				// Team header row with placement, remaining HP heart, and K/D/A/ACS headers
				HStack(spacing: 6) {
					Text(PlacementFormatter.ordinal(teamSummary.placement))
						.font(.subheadline.weight(.bold))
						.foregroundStyle(isWinner ? teamColor : .primary)
					
					if teamSummary.startingHealth != nil || teamSummary.endingHealth != nil {
						hpBadge(ending: endingHP, starting: startingHP, isWinner: isWinner)
					}
					
					if isFocusedTeam {
						Image(systemName: "person.fill")
							.scaledFont(size: 10, weight: .bold, relativeTo: .caption2, maxSize: 14)
							.foregroundStyle(Color.valorantSelf)
							.padding(4)
							.background(Color.valorantSelf.opacity(Double(0.18)), in: Circle())
					}
					
					if endingHP == 0, let lastRound = teamSummary.lastActiveRoundNumber {
						Text("R\(lastRound + 1)")
							.scaledFont(size: 10, weight: .semibold, relativeTo: .caption2, maxSize: 14, monospacedDigit: true)
							.foregroundStyle(.secondary)
							.padding(.horizontal, 5)
							.padding(.vertical, 2)
							.background(Color.tertiaryGroupedBackground, in: Capsule())
					}
					
					Spacer(minLength: 4)
					
					HStack(spacing: 6) {
						Text("K").frame(width: 22, alignment: .trailing)
						Text("D").frame(width: 22, alignment: .trailing)
						Text("A").frame(width: 18, alignment: .trailing)
						Text("ACS").frame(width: 32, alignment: .trailing)
						Color.clear.frame(width: 12)
					}
					.scaledFont(size: 10, weight: .semibold, relativeTo: .caption2, maxSize: 14)
					.foregroundStyle(.secondary)
				}
				.padding(.horizontal, 10)
				.padding(.vertical, 8)
				
				Divider().opacity(Double(0.25))
				
				ForEach(Array(players.enumerated()), id: \.element.id) { index, player in
					GauntletPlayerRowView(
						player: player,
						data: data,
						analytics: analytics,
						build: gauntlet.build(for: player.id),
						isFocused: player.id == focusedPlayerID,
						isTeamMVP: teamSummary.mvpPlayerID == player.id,
						isExpanded: expandedPlayers.contains(player.id),
						resolvedUsers: resolvedUsers,
						onToggleExpand: { onToggleExpand(player.id) },
						onFocus: { onSelectFocus(player.id) }
					)
					
					if index < players.count - 1 {
						Divider()
							.opacity(Double(0.22))
							.padding(.leading, 52)
					}
				}
			}
		}
		.clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		.overlay {
			if isFocusedTeam || isWinner {
				RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
					.strokeBorder(
						isFocusedTeam
							? Color.valorantSelf.opacity(Double(0.85))
							: teamColor.opacity(Double(0.75)),
						lineWidth: 1.5
					)
			}
		}
	}
	
	private func hpBadge(ending: Int, starting: Int, isWinner: Bool) -> some View {
		let mintColor = Color(red: Double(0.22), green: Double(0.84), blue: Double(0.56))
		let hpColor: Color = ending > 0 ? (isWinner ? mintColor : .primary) : .secondary
		let bgColor: Color = ending > 0
			? (isWinner ? mintColor.opacity(Double(0.16)) : Color.tertiaryGroupedBackground)
			: Color.tertiaryGroupedBackground.opacity(Double(0.7))
		
		return HStack(spacing: 3) {
			Image(systemName: ending > 0 ? "heart.fill" : "heart")
				.scaledFont(size: 10, weight: .bold, relativeTo: .caption2, maxSize: 14)
			Text("\(ending)")
				.font(.caption.weight(.bold).monospacedDigit())
			if ending > 0 {
				Text("/\(starting)")
					.scaledFont(size: 9, weight: .medium, relativeTo: .caption2, maxSize: 13, monospacedDigit: true)
					.opacity(Double(0.7))
			}
		}
		.foregroundStyle(hpColor)
		.padding(.horizontal, 7)
		.padding(.vertical, 2)
		.background(bgColor, in: Capsule())
	}
}

struct GauntletPlayerRowView: View {
	let player: Player
	let data: MatchViewData
	let analytics: MatchAnalytics
	let build: GauntletPlayerBuild?
	let isFocused: Bool
	let isTeamMVP: Bool
	let isExpanded: Bool
	let resolvedUsers: [Player.ID: User]
	let onToggleExpand: () -> Void
	let onFocus: () -> Void
	
	@LocalData var playerUser: User?
	@Environment(\.shouldAnonymize) private var shouldAnonymize
	@Environment(\.assets) private var assets
	
	init(
		player: Player,
		data: MatchViewData,
		analytics: MatchAnalytics,
		build: GauntletPlayerBuild?,
		isFocused: Bool,
		isTeamMVP: Bool,
		isExpanded: Bool,
		resolvedUsers: [Player.ID: User],
		onToggleExpand: @escaping () -> Void,
		onFocus: @escaping () -> Void
	) {
		self.player = player
		self.data = data
		self.analytics = analytics
		self.build = build
		self.isFocused = isFocused
		self.isTeamMVP = isTeamMVP
		self.isExpanded = isExpanded
		self.resolvedUsers = resolvedUsers
		self.onToggleExpand = onToggleExpand
		self.onFocus = onFocus
		self._playerUser = .init(id: player.id)
	}
	
	private var displayName: String {
		if shouldAnonymize(player.id) { return String(localized: "Player") }
		if AppSettings.isStreamerModeEnabled { return player.streamerDisplayName(in: data, assets: assets) }
		if !player.gameName.isEmpty { return player.gameName }
		if let u = resolvedUsers[player.id], !u.gameName.isEmpty { return u.gameName }
		if let u = playerUser, !u.gameName.isEmpty { return u.gameName }
		return player.resolvedDisplayName(using: resolvedUsers)
	}
	
	private var displayTag: String {
		if shouldAnonymize(player.id) { return "" }
		if AppSettings.isStreamerModeEnabled { return "" }
		if !player.tagLine.isEmpty { return player.tagLine }
		if let u = resolvedUsers[player.id], !u.tagLine.isEmpty { return u.tagLine }
		if let u = playerUser, !u.tagLine.isEmpty { return u.tagLine }
		return player.resolvedTagLine(using: resolvedUsers)
	}
	
	var body: some View {
		let stats = analytics.byPlayer[player.id]
		let kills = stats?.kills ?? player.stats?.kills ?? 0
		let deaths = stats?.deaths ?? player.stats?.deaths ?? 0
		let assists = stats?.assists ?? player.stats?.assists ?? 0
		let acs = Int((stats?.acs ?? Double(player.score) / Double(max(1, player.stats?.roundsPlayed ?? 1))).rounded())
		
		VStack(spacing: 0) {
			HStack(alignment: .center, spacing: 8) {
				if let agentID = player.agentID {
					AgentImage.icon(
						agentID,
						teamID: player.teamID,
						isOVariant: data.isGauntletOVariant(for: player)
					)
					.frame(width: 34, height: 34)
					.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
					.clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
				}
				
				VStack(alignment: .leading, spacing: 5) {
					HStack(spacing: 4) {
						if isTeamMVP {
							Image(systemName: "crown.fill")
								.scaledFont(size: 10, relativeTo: .caption2, maxSize: 14)
								.foregroundStyle(.yellow)
						}
						
						Text(displayName)
							.font(.subheadline.weight(isFocused ? .bold : .semibold))
							.foregroundStyle(isFocused ? Color.valorantSelf : .primary)
							.lineLimit(1)
						
						if !displayTag.isEmpty {
							Text("#\(displayTag)")
								.font(.caption2)
								.foregroundStyle(.secondary)
								.lineLimit(1)
						}
					}
					
					if let build {
						GauntletPowerUpTilesRow(build: build)
					}
				}
				.frame(maxWidth: .infinity, alignment: .leading)
				
				HStack(spacing: 6) {
					Text("\(kills)")
						.frame(width: 22, alignment: .trailing)
					Text("\(deaths)")
						.frame(width: 22, alignment: .trailing)
					Text("\(assists)")
						.frame(width: 18, alignment: .trailing)
					Text("\(acs)")
						.frame(width: 32, alignment: .trailing)
					Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
						.scaledFont(size: 10, weight: .semibold, relativeTo: .caption2, maxSize: 14)
						.foregroundStyle(.secondary)
						.frame(width: 12)
				}
				.font(.subheadline.weight(.semibold).monospacedDigit())
				.foregroundStyle(.primary)
			}
			.padding(.horizontal, 10)
			.padding(.vertical, 9)
			.contentShape(Rectangle())
			.onTapGesture {
				onToggleExpand()
			}
			
			if isExpanded {
				Divider().opacity(Double(0.22))
					.padding(.horizontal, 10)
				
				VStack(alignment: .leading, spacing: 10) {
					HStack(spacing: 8) {
						if !isFocused {
							Button {
								onFocus()
							} label: {
								Label("Focus Player", systemImage: "scope")
									.font(.caption.weight(.semibold))
									.foregroundStyle(.tint)
									.padding(.horizontal, 10)
									.padding(.vertical, 6)
									.background { RoundedRectangle(cornerRadius: 8, style: .continuous).fill(.tint).opacity(Double(0.14)) }
							}
							.buttonStyle(.plain)
						}
						
						TransparentNavigationLink {
							MatchListView(userID: player.id)
						} label: {
							HStack(spacing: 5) {
								Image(systemName: "person.circle")
								Text("Open Profile")
							}
							.font(.caption.weight(.semibold))
							.foregroundStyle(.primary)
							.padding(.horizontal, 10)
							.padding(.vertical, 6)
							.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
						}
						.buttonStyle(.plain)
						
						Spacer()
					}
					
					if let build {
						GauntletDraftedBuildDetailsView(build: build)
					}
					
					if let stats {
						HStack(spacing: 12) {
							compactMetric(label: "ADR", value: "\(Int(stats.adr.rounded()))")
							compactMetric(label: "HS%", value: "\(Int(stats.hsPercent.rounded()))%")
							compactMetric(label: "KAST", value: "\(Int(stats.kastPercent.rounded()))%")
							compactMetric(label: "DMG", value: "\(stats.totalDamage)")
							if let behavior = player.behaviorFactors {
								if let ffOut = behavior.friendlyFireOutgoing, ffOut > 0 {
									compactMetric(label: "FF Out", value: "\(Int(ffOut.rounded()))")
								}
								if let selfDmg = behavior.selfDamage, selfDmg > 0 {
									compactMetric(label: "Self", value: "\(Int(selfDmg.rounded()))")
								}
							}
							Spacer(minLength: 0)
						}
					}
				}
				.padding(.horizontal, 10)
				.padding(.vertical, 10)
			}
		}
		.withLocalData($playerUser, id: player.id)
	}
	
	private func compactMetric(label: LocalizedStringKey, value: String) -> some View {
		VStack(alignment: .leading, spacing: 1) {
			Text(value)
				.font(.caption.weight(.bold).monospacedDigit())
			Text(label)
				.scaledFont(size: 9, weight: .semibold, relativeTo: .caption2, maxSize: 13)
				.foregroundStyle(.secondary)
		}
	}
}

struct GauntletPowerUpTilesRow: View {
	let build: GauntletPlayerBuild
	
	var body: some View {
		HStack(spacing: 5) {
			ForEach(build.slots) { slot in
				tile(for: slot)
			}
		}
	}
	
	private func tile(for slot: GauntletDraftedSlot) -> some View {
		let isEmpty = slot.isEmpty
		let variant = slot.primaryVariant
		let borderTint: Color = {
			if isEmpty { return Color.secondary.opacity(Double(0.25)) }
			if variant != .base { return variant.tintColor }
			return Color.primary.opacity(Double(0.26))
		}()
		let fillTint: Color = {
			if isEmpty { return Color.tertiaryGroupedBackground.opacity(Double(0.45)) }
			if variant != .base { return variant.tintColor.opacity(Double(0.14)) }
			return Color.tertiaryGroupedBackground
		}()
		let pipColor: Color = variant != .base ? variant.tintColor : Color.valorantRed
		
		return VStack(spacing: 2.5) {
			ZStack(alignment: .topTrailing) {
				RoundedRectangle(cornerRadius: 5, style: .continuous)
					.fill(fillTint)
					.frame(width: 24, height: 24)
					.overlay(
						RoundedRectangle(cornerRadius: 5, style: .continuous)
							.strokeBorder(borderTint, lineWidth: variant != .base ? 1.2 : 0.75)
					)
					.overlay(
						Group {
							if isEmpty {
								Text(slot.slot.keyLabel)
									.scaledFont(size: 9, weight: .bold, relativeTo: .caption2, maxSize: 13)
									.foregroundStyle(.tertiary)
							} else if let catalog = slot.catalogEntry?.catalogAbility {
								AgentImage.ability(catalog.agentID, slot: catalog.agentSlot)
									.frame(width: 15, height: 15)
									.foregroundStyle(variant != .base ? variant.tintColor : .primary)
							} else {
								Image(systemName: slot.catalogEntry?.symbolName ?? slot.slot.defaultSymbol)
									.scaledFont(size: 11, weight: .semibold, relativeTo: .caption2, maxSize: 16)
									.foregroundStyle(variant != .base ? variant.tintColor : .primary)
							}
						}
					)
				
				if let badge = variant.shortBadge, !isEmpty {
					Text(badge)
						.scaledFont(size: 6.5, weight: .black, relativeTo: .caption2, maxSize: 9.5)
						.foregroundStyle(.white)
						.padding(.horizontal, 2.5)
						.padding(.vertical, 0.5)
						.background(variant.tintColor, in: Capsule())
						.offset(x: 3, y: -3)
				}
			}
			
			// 3 level pips below upgradable slots (ultimate does not upgrade)
			HStack(spacing: 1.5) {
				ForEach(1...3, id: \.self) { level in
					RoundedRectangle(cornerRadius: 1, style: .continuous)
						.fill(!isEmpty && level <= slot.currentLevel ? pipColor : Color.secondary.opacity(Double(0.28)))
						.frame(width: 6.5, height: 2.5)
				}
			}
			.opacity(slot.slot == .ultimate ? Double(0) : Double(1))
		}
	}
}

struct GauntletDraftedBuildDetailsView: View {
	let build: GauntletPlayerBuild
	
	var body: some View {
		VStack(spacing: 8) {
			ForEach(Array(build.slots.enumerated()), id: \.element.id) { index, slot in
				HStack(spacing: 8) {
					Text(slot.slot.keyLabel)
						.scaledFont(size: 10, weight: .black, relativeTo: .caption2, maxSize: 14, monospaced: true)
						.foregroundStyle(.white)
						.frame(width: 18, height: 18)
						.background(slot.isEmpty ? Color.secondary.opacity(Double(0.4)) : slot.slot.accentColor, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
					
					if let catalog = slot.catalogEntry?.catalogAbility {
						AgentImage.ability(catalog.agentID, slot: catalog.agentSlot)
							.frame(width: 16, height: 16)
							.foregroundStyle(slot.primaryVariant != .base ? slot.primaryVariant.tintColor : .primary)
					} else {
						Image(systemName: slot.catalogEntry?.symbolName ?? slot.slot.defaultSymbol)
							.font(.caption.weight(.semibold))
							.foregroundStyle(slot.primaryVariant != .base ? slot.primaryVariant.tintColor : .secondary)
							.frame(width: 16)
					}
					
					VStack(alignment: .leading, spacing: 4) {
						if slot.primaryVariant != .base, !slot.isEmpty {
							ViewThatFits(in: .horizontal) {
								HStack(spacing: 6) {
									abilityTitle(for: slot)
									variantPill(for: slot)
								}
								
								VStack(alignment: .leading, spacing: 3) {
									abilityTitle(for: slot)
									variantPill(for: slot)
								}
							}
						} else {
							abilityTitle(for: slot)
						}
						
						if slot.slot != .ultimate, !slot.steps.isEmpty {
							HStack(spacing: 4) {
								ForEach(slot.steps) { step in
									let stepText: String = {
										if let badge = step.variant.shortBadge {
											return "Lv.\(step.level) \(badge) ×\(step.casts)"
										}
										return "Lv.\(step.level) ×\(step.casts)"
									}()
									Text(stepText)
										.scaledFont(size: 9.5, weight: .semibold, relativeTo: .caption2, maxSize: 13, monospacedDigit: true)
										.foregroundStyle(step.variant == .base ? .secondary : step.variant.tintColor)
										.lineLimit(1)
										.fixedSize(horizontal: true, vertical: false)
										.padding(.horizontal, 6)
										.padding(.vertical, 2)
										.background(
											step.variant == .base
												? Color.tertiaryGroupedBackground
												: step.variant.tintColor.opacity(Double(0.12)),
											in: RoundedRectangle(cornerRadius: 4, style: .continuous)
										)
								}
							}
						}
					}
					.frame(maxWidth: .infinity, alignment: .leading)
					
					if !slot.isEmpty {
						VStack(alignment: .trailing, spacing: 1) {
							if slot.slot != .ultimate {
								Text("Lv.\(slot.currentLevel)")
									.font(.caption2.weight(.bold).monospacedDigit())
							}
							Text("×\(slot.totalCasts)")
								.scaledFont(size: 10, relativeTo: .caption2, maxSize: 14, monospacedDigit: true)
								.foregroundStyle(.secondary)
						}
						.fixedSize(horizontal: true, vertical: false)
					}
				}
				.padding(.vertical, 3)
				
				if index < build.slots.count - 1 {
					Divider()
						.opacity(Double(0.14))
				}
			}
		}
		.padding(8)
		.background(Color.tertiaryGroupedBackground.opacity(Double(0.5)), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
	}
	
	private func abilityTitle(for slot: GauntletDraftedSlot) -> some View {
		Text(slot.displayTitle)
			.font(.caption.weight(.semibold))
			.foregroundStyle(slot.isEmpty ? .secondary : .primary)
			.lineLimit(1)
			.fixedSize(horizontal: true, vertical: false)
	}
	
	private func variantPill(for slot: GauntletDraftedSlot) -> some View {
		Text(slot.variantDisplayName(for: slot.primaryVariant))
			.scaledFont(size: 9.5, weight: .bold, relativeTo: .caption2, maxSize: 13)
			.foregroundStyle(slot.primaryVariant.tintColor)
			.lineLimit(1)
			.fixedSize(horizontal: true, vertical: false)
			.padding(.horizontal, 6)
			.padding(.vertical, 2)
			.background(slot.primaryVariant.tintColor.opacity(Double(0.15)), in: Capsule())
	}
}

#if DEBUG
struct ScoreboardView_Previews: PreviewProvider {
	static var previews: some View {
		let data = PreviewData.singleMatchData
		let analytics = MatchAnalytics(details: data.details)
		ScrollView {
			ScoreboardView(
				data: data,
				analytics: analytics,
				focusedPlayerID: data.myself?.id ?? data.details.players[0].id,
				highlight: .constant(.init())
			)
			.padding()
		}
		.background(Color.groupedBackground)
	}
}
#endif
