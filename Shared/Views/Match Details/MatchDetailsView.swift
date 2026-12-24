import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI
import HandyOperators

struct MatchDetailsView: View {
	enum Tab: String, CaseIterable, Identifiable {
		case summary = "Summary"
		case scoreboard = "Scoreboard"
		case rounds = "Rounds"
		case duels = "Duels"
		case performance = "Performance"
		case economy = "Economy"
		
		var id: String { rawValue }
		
		var localizedTitle: String {
			switch self {
			case .summary: return String(localized: "Summary")
			case .scoreboard: return String(localized: "Scoreboard")
			case .rounds: return String(localized: "Rounds")
			case .duels: return String(localized: "Duels")
			case .performance: return String(localized: "Performance")
			case .economy: return String(localized: "Economy")
			}
		}
		
		func displayTitle(for data: MatchViewData) -> String {
			if self == .rounds && data.isTeamDeathmatch {
				return String(localized: "Stages")
			}
			return localizedTitle
		}
	}
	
	let data: MatchViewData
	let competitiveUpdate: CompetitiveUpdate?
	
	@State private var analytics: MatchAnalytics?
	@State private var activeTab: Tab = .summary
	@State private var focusedPlayerID: Player.ID
	@State private var cachedFocusedData: MatchViewData
	@State private var highlight = PlayerHighlightInfo()
	@State private var groupedByTeam = true
	@State private var isCompactScoreboard = false
	@State private var scoreboardSort: MatchScoreboardSort = .acs
	@State private var resolvedUsers: [Player.ID: User] = [:]
	@State private var menuAgentIcons: [Player.ID: UIImage] = [:]
	@State private var cachedMenuPlayers: [Player] = []
	@State private var isRefreshingProfiles = false
	@State private var refreshProfilesTask: Task<Void, Never>?
	@State private var isShowingShareSheet = false
	
	@Environment(\.valorantLoad) private var load
	@Environment(\.assets) private var assets
	@AppStorage(AppSettings.PrivacyKeys.streamerMode) private var streamerMode = false
	@Environment(\.colorScheme) private var colorScheme
	
	// Sendable: NSCache is thread-safe and UIImage entries are immutable.
	private final class MenuIconCache: @unchecked Sendable {
		static let shared = MenuIconCache()
		let cache = NSCache<NSString, UIImage>() <- {
			$0.countLimit = 64
		}
	}
	
	private struct MenuIconTaskKey: Equatable {
		var matchID: Match.ID
		var version: AssetVersion?
	}
	
	@MainActor
	private final class AnalyticsCache {
		static let shared = AnalyticsCache()
		private var entries: [Match.ID: (roundCount: Int, playerCount: Int, analytics: MatchAnalytics)] = [:]
		private var order: [Match.ID] = []
		
		func cachedAnalytics(for details: MatchDetails) -> MatchAnalytics? {
			let rCount = details.roundResults.count
			let pCount = details.players.count
			if let cached = entries[details.id], cached.roundCount == rCount, cached.playerCount == pCount {
				return cached.analytics
			}
			return nil
		}
		
		func store(_ built: MatchAnalytics, for details: MatchDetails) {
			let rCount = details.roundResults.count
			let pCount = details.players.count
			entries[details.id] = (rCount, pCount, built)
			order.removeAll { $0 == details.id }
			order.append(details.id)
			while order.count > 6 {
				let oldest = order.removeFirst()
				entries.removeValue(forKey: oldest)
			}
		}
	}
	
	@MainActor
	static func prewarmAnalyticsIfNeeded(for matches: [MatchDetails]) async {
		for details in matches.prefix(2) {
			guard !Task.isCancelled else { return }
			if AnalyticsCache.shared.cachedAnalytics(for: details) != nil {
				continue
			}
			let built = await Task.detached(priority: .utility) {
				MatchAnalytics(details: details)
			}.value
			guard !Task.isCancelled else { return }
			AnalyticsCache.shared.store(built, for: details)
		}
	}
	
	init(data: MatchViewData, competitiveUpdate: CompetitiveUpdate? = nil) {
		self.data = data
		self.competitiveUpdate = competitiveUpdate
		self._analytics = State(initialValue: AnalyticsCache.shared.cachedAnalytics(for: data.details))
		let initialFocus = data.myself?.id
			?? data.details.players.first(where: { $0.teamID != .neutral })?.id
			?? data.details.players.first?.id
			?? Player.ID()
		self._focusedPlayerID = State(initialValue: initialFocus)
		self._scoreboardSort = State(initialValue: data.isDeathmatch ? .kills : .acs)
		let initialFocusedData = (initialFocus == data.myself?.id)
			? data
			: MatchViewData(details: data.details, userID: initialFocus)
		self._cachedFocusedData = State(initialValue: initialFocusedData)
	}
	
	private var focusedPlayer: Player? {
		data.players[focusedPlayerID]
			?? data.myself
			?? data.details.players.first
	}
	
	private func resolvedFocusedData(for focusedPlayer: Player) -> MatchViewData {
		if focusedPlayer.id == cachedFocusedData.myself?.id { return cachedFocusedData }
		if focusedPlayer.id == data.myself?.id { return data }
		return MatchViewData(details: data.details, userID: focusedPlayer.id)
	}
	
	private var availableTabs: [Tab] {
		if data.isDeathmatch {
			return [.summary, .scoreboard, .performance]
		}
		if data.isTeamDeathmatch {
			return [.summary, .scoreboard, .rounds, .duels, .performance]
		}
		if data.details.teams.count == 2 && !data.details.roundResults.isEmpty {
			return Tab.allCases
		}
		if data.isGauntlet && !data.details.roundResults.isEmpty {
			return [.summary, .scoreboard, .rounds, .duels, .performance]
		}
		if !data.details.roundResults.isEmpty {
			return [.summary, .scoreboard, .rounds, .performance]
		}
		return [.summary, .scoreboard]
	}
	
	var body: some View {
		Group {
			if let focusedPlayer {
				if let analytics {
					mainContent(for: focusedPlayer, analytics: analytics)
				} else {
					VStack(spacing: 12) {
						ProgressView()
						Text("Analyzing match…", comment: "Match Details: loading analytics")
							.font(.subheadline)
							.foregroundStyle(.secondary)
					}
					.frame(maxWidth: .infinity, maxHeight: .infinity)
					.background(Color.groupedBackground)
					.navigationTitle(Text("Match Details", comment: "Match Details: title"))
					.navigationBarTitleDisplayMode(.inline)
				}
			} else {
				Text("Match data unavailable.")
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity, maxHeight: .infinity)
					.background(Color.groupedBackground)
			}
		}
		.task(id: data.details.id) {
			if let cached = AnalyticsCache.shared.cachedAnalytics(for: data.details) {
				if analytics == nil {
					analytics = cached
				}
				return
			}
			let details = data.details
			let worker = Task.detached(priority: .userInitiated) {
				MatchAnalytics(details: details)
			}
			let built = await withTaskCancellationHandler {
				await worker.value
			} onCancel: {
				worker.cancel()
			}
			guard !Task.isCancelled else { return }
			AnalyticsCache.shared.store(built, for: details)
			analytics = built
			recomputeMenuPlayers(for: focusedPlayerID, analytics: built)
		}
		.onAppear {
			if let analytics, cachedMenuPlayers.isEmpty {
				recomputeMenuPlayers(for: focusedPlayerID, analytics: analytics)
			}
		}
		.onChange(of: focusedPlayerID) { newFocusedID in
			if let analytics {
				recomputeMenuPlayers(for: newFocusedID, analytics: analytics)
			}
		}
	}
	
	@ViewBuilder
	private func mainContent(for focusedPlayer: Player, analytics: MatchAnalytics) -> some View {
		let focusedData = resolvedFocusedData(for: focusedPlayer)
		ScrollView {
			LazyVStack(spacing: 12, pinnedViews: [.sectionHeaders]) {
				if activeTab == .summary {
					MatchHeroBanner(
						data: focusedData,
						analytics: analytics,
						focusedPlayer: focusedPlayer
					)
					.padding(.horizontal, 16)
				}
				
				Section {
					Group {
						switch activeTab {
						case .summary:
							MatchSummaryTabView(
								data: focusedData,
								analytics: analytics,
								focusedPlayer: focusedPlayer,
								resolvedUsers: resolvedUsers,
								competitiveUpdate: focusedPlayer.id == data.myself?.id ? competitiveUpdate : nil
							)
							
						case .scoreboard:
							ScoreboardView(
								data: data,
								analytics: analytics,
								focusedPlayerID: focusedPlayer.id,
								groupedByTeam: groupedByTeam,
								isCompact: isCompactScoreboard,
								sort: scoreboardSort,
								resolvedUsers: resolvedUsers,
								highlight: $highlight,
								onSelectFocus: { newID in
									focusedPlayerID = newID
								}
							)
							
						case .rounds:
							roundsTab(focusedData: focusedData, focusedPlayer: focusedPlayer, analytics: analytics)
							
						case .duels:
							MatchDuelsTabView(
								data: focusedData,
								analytics: analytics,
								focusedTeamID: focusedPlayer.teamID,
								focusedPlayerID: focusedPlayer.id,
								resolvedUsers: resolvedUsers
							)
							
						case .performance:
							MatchPerformanceTabView(
								data: focusedData,
								analytics: analytics,
								focusedPlayer: focusedPlayer,
								resolvedUsers: resolvedUsers
							)
							
						case .economy:
							MatchEconomyTabView(
								data: focusedData,
								analytics: analytics,
								focusedPlayer: focusedPlayer
							)
						}
					}
					.padding(.horizontal, 16)
					.padding(.top, 4)
				} header: {
					tabBar
						.padding(.vertical, 6)
						.background(Color.groupedBackground)
				}
			}
			.padding(.top, 8)
			.padding(.bottom, 24)
		}
		.background(Color.groupedBackground)
		.safeAreaInset(edge: .bottom) {
			focusedPlayerFloatingBar(for: focusedPlayer, analytics: analytics)
		}
		.navigationTitle(activeTab == .summary ? Text("Match Details", comment: "Match Details: title") : Text(""))
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			if activeTab != .summary {
				ToolbarItem(placement: .principal) {
					compactHeaderTitle(for: focusedPlayer, analytics: analytics)
				}
			}
			
			ToolbarItem(placement: .primaryAction) {
				Button {
					isShowingShareSheet = true
				} label: {
					Image(systemName: "square.and.arrow.up")
						.foregroundStyle(.tint)
				}
			}
		}
		.sheet(isPresented: $isShowingShareSheet) {
			MatchShareSheet(
				data: focusedData,
				analytics: analytics,
				focusedPlayer: focusedPlayer,
				resolvedUsers: resolvedUsers
			)
		}
		.onChange(of: focusedPlayerID) { newID in
			if newID == data.myself?.id {
				cachedFocusedData = data
			} else {
				cachedFocusedData = MatchViewData(details: data.details, userID: newID)
			}
		}
		.task(id: data.details.id) {
			await ensurePlayerNamesLoaded()
		}
		.task(id: MenuIconTaskKey(matchID: data.details.id, version: assets?.version)) {
			await prepareMenuAgentIcons()
		}
		.onDisappear {
			refreshProfilesTask?.cancel()
			refreshProfilesTask = nil
		}
	}
	
	// MARK: - Top Tab Bar & Compact Title
	
	private var tabBar: some View {
		ReconSegmentedBar(
			options: availableTabs,
			selection: $activeTab,
			isScrollable: true,
			label: { $0.displayTitle(for: data) }
		)
		.padding(.horizontal, 16)
	}
	
	@ViewBuilder
	private func compactHeaderTitle(for focusedPlayer: Player, analytics: MatchAnalytics) -> some View {
		let info = data.details.matchInfo
		let mapName = assets?.maps[info.mapID]?.displayName ?? String(localized: "Map")
		HStack(spacing: 6) {
			GameModeImage(id: info.modeID)
				.frame(width: 18, height: 18)
				.foregroundStyle(.secondary)
			
			Text(data.isGauntlet ? String(localized: "Gauntlet") : mapName)
				.font(.subheadline.weight(.bold))
				.lineLimit(1)
			
			if data.isGauntlet,
			   let teamSummary = analytics.gauntlet?.teamSummary(for: focusedPlayer.teamID) {
				let teamColor = data.relativeColor(of: focusedPlayer.teamID) ?? .valorantBlue
				Text("\(PlacementFormatter.ordinal(teamSummary.placement)) of \(data.details.teams.count)")
					.font(.subheadline.weight(.bold).monospacedDigit())
					.foregroundColor(teamColor)
					.lineLimit(1)
					.fixedSize(horizontal: true, vertical: false)
				
				if let endingHP = teamSummary.endingHealth, endingHP > 0 {
					HStack(spacing: 2) {
						Image(systemName: "heart.fill")
							.font(.system(size: 10, weight: .bold))
						Text("\(endingHP)")
							.font(.caption.weight(.bold).monospacedDigit())
					}
					.foregroundStyle(Color(red: Double(0.22), green: Double(0.84), blue: Double(0.56)))
					.fixedSize(horizontal: true, vertical: false)
				}
			} else if data.isDeathmatch,
					  let dmSummary = analytics.deathmatch?.summary(for: focusedPlayer.id) {
				let placementColor: Color = dmSummary.placement == 1
					? .valorantPositive
					: (dmSummary.placement <= 3 ? .valorantBlue : .secondary)
				Text("\(PlacementFormatter.ordinal(dmSummary.placement)) of \(dmSummary.totalPlayers)")
					.font(.subheadline.weight(.bold).monospacedDigit())
					.foregroundColor(placementColor)
					.lineLimit(1)
					.fixedSize(horizontal: true, vertical: false)
				
				Text("· \(dmSummary.kills)K")
					.font(.caption.weight(.bold).monospacedDigit())
					.foregroundStyle(.secondary)
					.lineLimit(1)
					.fixedSize(horizontal: true, vertical: false)
			} else if data.details.teams.count == 2,
			   let ownTeam = data.details.teams.first(where: { $0.id == focusedPlayer.teamID }),
			   let enemyTeam = data.details.teams.first(where: { $0.id != focusedPlayer.teamID }) {
				let ownScore = data.isTeamDeathmatch ? ownTeam.pointCount : ownTeam.roundsWon
				let enemyScore = data.isTeamDeathmatch ? enemyTeam.pointCount : enemyTeam.roundsWon
				(
					Text("\(ownScore)").foregroundColor(.valorantBlue)
					+ Text(" – ").foregroundColor(.secondary)
					+ Text("\(enemyScore)").foregroundColor(.valorantRed)
				)
				.font(.subheadline.weight(.bold).monospacedDigit())
				.lineLimit(1)
				.fixedSize(horizontal: true, vertical: false)
				.layoutPriority(1)
			}
		}
		.fixedSize(horizontal: true, vertical: false)
	}
	
	// MARK: - Rounds Tab
	
	@ViewBuilder
	private func roundsTab(focusedData: MatchViewData, focusedPlayer: Player, analytics: MatchAnalytics) -> some View {
		VStack(spacing: 16) {
			if focusedData.isTeamDeathmatch {
				TeamDeathmatchTimelineView(
					data: focusedData,
					analytics: analytics,
					focusedPlayer: focusedPlayer,
					resolvedUsers: resolvedUsers
				)
			} else if focusedData.isGauntlet {
				GauntletRoundsView(
					data: focusedData,
					analytics: analytics,
					focusedPlayer: focusedPlayer,
					resolvedUsers: resolvedUsers
				)
			} else if KillBreakdownView.canDisplay(for: focusedData) {
				KeyRoundHighlightsBar(data: focusedData, focusedPlayer: focusedPlayer)
				
				KillBreakdownView(data: focusedData, highlight: $highlight)
					.padding(.horizontal, -16) // KillBreakdownView handles its own horizontal insets
				
				NavigationLink {
					RoundInfoContainer(matchData: focusedData, roundNumber: 0)
				} label: {
					HStack(spacing: 14) {
						Image(systemName: "map")
							.font(.title3.weight(.semibold))
							.foregroundStyle(.tint)
							.frame(width: 34, height: 34)
							.background { RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous).fill(.tint).opacity(Double(0.14)) }
						
						VStack(alignment: .leading, spacing: 3) {
							Text("Details by Round", comment: "Match Details: button to view details by round")
								.font(.headline)
								.foregroundStyle(.primary)
							Text("View the map, timeline, and events for each round.")
								.font(.caption)
								.foregroundStyle(.secondary)
								.multilineTextAlignment(.leading)
						}
						
						Spacer()
						
						Image(systemName: "chevron.right")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.secondary)
					}
					.padding(14)
					.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
				}
				.buttonStyle(.reconCardPress)
			} else {
				Text("Round breakdown is not available for this game mode.")
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity)
					.padding(24)
					.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
			}
		}
	}
	
	// MARK: - Floating Focused Player Bar & Menu
	
	private func recomputeMenuPlayers(for focusedID: Player.ID, analytics: MatchAnalytics) {
		let focusTeamID = data.players[focusedID]?.teamID ?? data.myself?.teamID
		cachedMenuPlayers = data.details.players
			.filter { $0.teamID != .neutral }
			.sorted { lhs, rhs in
				if data.isDeathmatch,
				   let lRank = analytics.deathmatch?.summary(for: lhs.id)?.placement,
				   let rRank = analytics.deathmatch?.summary(for: rhs.id)?.placement,
				   lRank != rRank {
					return lRank < rRank
				}
				let lOwn = lhs.teamID == focusTeamID
				let rOwn = rhs.teamID == focusTeamID
				if lOwn != rOwn { return lOwn }
				return (analytics.byPlayer[lhs.id]?.acs ?? Double(lhs.score))
					> (analytics.byPlayer[rhs.id]?.acs ?? Double(rhs.score))
			}
	}
	
	private func focusedPlayerFloatingBar(for focusedPlayer: Player, analytics: MatchAnalytics) -> some View {
		let menuPlayers = cachedMenuPlayers.isEmpty
			? data.details.players.filter { $0.teamID != .neutral }
			: cachedMenuPlayers
		
		return Menu {
			if activeTab == .scoreboard {
				ControlGroup {
					if !data.isDeathmatch {
						Button {
							withAnimation(.easeInOut(duration: Double(0.2))) {
								groupedByTeam.toggle()
							}
						} label: {
							Label(
								groupedByTeam ? String(localized: "Combined Lobby") : String(localized: "Group by Team"),
								systemImage: groupedByTeam ? "person.2.fill" : "person.2"
							)
						}
					}
					
					Button {
						withAnimation(.easeInOut(duration: Double(0.2))) {
							isCompactScoreboard.toggle()
						}
					} label: {
						Label(
							isCompactScoreboard ? String(localized: "Standard View") : String(localized: "Compact View"),
							systemImage: isCompactScoreboard
								? "arrow.up.and.line.horizontal.and.arrow.down"
								: "arrow.down.and.line.horizontal.and.arrow.up"
						)
					}
				}
				
				Divider()
			}
			
			Button {
				refreshProfilesTask?.cancel()
				refreshProfilesTask = Task { await refreshAllProfiles() }
			} label: {
				Label("Refresh Profiles", systemImage: "arrow.clockwise")
			}
			
			if activeTab == .scoreboard {
				Divider()
				
				Menu {
					ForEach(MatchScoreboardSort.availableOptions(isTeamDeathmatch: data.isTeamDeathmatch, isDeathmatch: data.isDeathmatch)) { option in
						Button {
							scoreboardSort = option
						} label: {
							let title = option.displayTitle(isTeamDeathmatch: data.isTeamDeathmatch, isDeathmatch: data.isDeathmatch)
							if scoreboardSort == option {
								Label(title, systemImage: "checkmark")
							} else {
								Text(title)
							}
						}
					}
				} label: {
					Label("Sort By", systemImage: "arrow.up.arrow.down")
				}
			}
			
			Menu {
				ForEach(menuPlayers) { player in
					let labelText: String = {
						if streamerMode {
							return player.streamerDisplayName(in: data, assets: assets)
						}
						let displayName = player.resolvedDisplayName(using: resolvedUsers)
						let tag = player.resolvedTagLine(using: resolvedUsers)
						return tag.isEmpty ? displayName : "\(displayName)#\(tag)"
					}()
					let isCurrent = player.id == focusedPlayer.id
					
					Toggle(isOn: Binding(
						get: { isCurrent },
						set: { _ in focusedPlayerID = player.id }
					)) {
						Label {
							Text(labelText)
						} icon: {
							if let uiIcon = menuAgentIcons[player.id] {
								Image(uiImage: uiIcon)
							} else {
								Image(systemName: "person.fill")
							}
						}
					}
				}
			} label: {
				Label("Focused Player", systemImage: "scope")
			}
		} label: {
			HStack(spacing: 10) {
				Group {
					if let agentID = focusedPlayer.agentID {
						AgentImage.icon(
							agentID,
							teamID: focusedPlayer.teamID,
							isOVariant: data.isGauntletOVariant(for: focusedPlayer)
						)
					} else {
						Image(systemName: "person.fill")
							.foregroundStyle(.secondary)
					}
				}
				.frame(width: 30, height: 30)
				.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
				.clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
				.overlay {
					RoundedRectangle(cornerRadius: 7, style: .continuous)
						.strokeBorder(.tint, lineWidth: 1).opacity(Double(0.35))
				}
				
				VStack(alignment: .leading, spacing: 1) {
					Text("FOCUSED PLAYER")
						.font(.system(size: 9, weight: .bold))
						.tracking(0.8)
						.foregroundStyle(.secondary)
					
					let focusName = streamerMode
						? focusedPlayer.streamerDisplayName(in: data, assets: assets)
						: focusedPlayer.resolvedDisplayName(using: resolvedUsers)
					let focusTag = streamerMode ? "" : focusedPlayer.resolvedTagLine(using: resolvedUsers)
					HStack(spacing: 0) {
						Text(focusName)
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(.primary)
							.lineLimit(1)
						if !focusTag.isEmpty {
							Text("#\(focusTag)")
								.font(.subheadline)
								.foregroundStyle(.secondary)
								.lineLimit(1)
						}
					}
				}
				
				Spacer(minLength: 8)
				
				if activeTab == .scoreboard {
					VStack(alignment: .trailing, spacing: 1) {
						Text("SORT")
							.font(.system(size: 9, weight: .bold))
							.tracking(0.8)
							.foregroundStyle(.secondary)
						Text(scoreboardSort.compactTitle(isTeamDeathmatch: data.isTeamDeathmatch, isDeathmatch: data.isDeathmatch))
							.font(.caption.weight(.semibold))
							.foregroundStyle(.primary)
					}
				}
				
				if isRefreshingProfiles {
					ProgressView()
						.controlSize(.small)
				} else {
					Image(systemName: "chevron.up.chevron.down")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.secondary)
				}
			}
			.padding(.horizontal, 14)
			.padding(.vertical, 9)
			.background(.ultraThinMaterial, in: Capsule())
			.overlay(
				Capsule()
					.strokeBorder(
						LinearGradient(
							colors: colorScheme == .dark
								? [Color.white.opacity(Double(0.22)), Color.white.opacity(Double(0.06))]
								: [Color.black.opacity(Double(0.12)), Color.black.opacity(Double(0.04))],
							startPoint: .top,
							endPoint: .bottom
						),
						lineWidth: 0.75
					)
			)
			.shadow(color: .black.opacity(colorScheme == .dark ? Double(0.35) : Double(0.12)), radius: 10, y: 4)
		}
		.menuOrder(.fixed)
		.buttonStyle(.plain)
		.padding(.horizontal, 20)
		.padding(.bottom, 6)
	}
	
	private func prepareMenuAgentIcons() async {
		let players = data.details.players
		let assets = self.assets
		var specs: [(playerID: Player.ID, cacheKey: String, bundledName: String?, assetImage: AssetImage?)] = []
		specs.reserveCapacity(players.count)
		for player in players {
			if player.agentID == .abilityDraftAgent {
				let name = player.teamID.gauntletRoboAssetName(
					isOVariant: data.isGauntletOVariant(for: player),
					isKillfeed: false
				) ?? "gauntlet/robo_grey_x"
				specs.append((player.id, "bundled:\(name)", name, nil))
			} else if let aid = player.agentID, let asset = assets?.agents[aid]?.displayIcon {
				specs.append((player.id, "asset:\(asset.url.absoluteString)", nil, asset))
			}
		}
		
		let resolved = await Task.detached(priority: .userInitiated) { () -> [Player.ID: UIImage] in
			var result: [Player.ID: UIImage] = [:]
			result.reserveCapacity(specs.count)
			for spec in specs {
				let nsKey = spec.cacheKey as NSString
				if let cached = MenuIconCache.shared.cache.object(forKey: nsKey) {
					result[spec.playerID] = cached
					continue
				}
				let source: UIImage?
				if let bundledName = spec.bundledName {
					source = UIImage.bundledAsset(named: bundledName)
				} else if let assetImage = spec.assetImage {
					source = assetImage.load()
				} else {
					source = nil
				}
				guard let source else { continue }
				let side: CGFloat = 22
				let size = CGSize(width: side, height: side)
				let renderer = UIGraphicsImageRenderer(size: size)
				let rendered = renderer.image { _ in
					UIBezierPath(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 5).addClip()
					source.draw(in: CGRect(origin: .zero, size: size))
				}.withRenderingMode(.alwaysOriginal)
				MenuIconCache.shared.cache.setObject(rendered, forKey: nsKey)
				result[spec.playerID] = rendered
			}
			return result
		}.value
		
		guard !Task.isCancelled else { return }
		menuAgentIcons = resolved
	}
	
	private func syncCachedUsers() async {
		let allPlayerIDs = data.details.players.map(\.id)
		guard !allPlayerIDs.isEmpty else { return }
		async let warmedUsers = LocalDataProvider.shared.userManager.prewarmCache(for: allPlayerIDs)
		async let warmedSummaries = LocalDataProvider.shared.careerSummaryManager.prewarmCache(for: allPlayerIDs)
		let cachedUsers = await warmedUsers
		_ = await warmedSummaries
		let incognitoIDs = Set(data.details.players.filter(\.gameName.isEmpty).map(\.id))
		guard !incognitoIDs.isEmpty else { return }
		var updated = resolvedUsers
		var changed = false
		for cached in cachedUsers where incognitoIDs.contains(cached.id) && !cached.gameName.isEmpty {
			if updated[cached.id]?.gameName != cached.gameName || updated[cached.id]?.tagLine != cached.tagLine {
				updated[cached.id] = cached
				changed = true
			}
		}
		if changed {
			resolvedUsers = updated
		}
	}
	
	private func ensurePlayerNamesLoaded() async {
		await syncCachedUsers()
		let missingIDs = data.details.players
			.filter { $0.gameName.isEmpty && (resolvedUsers[$0.id]?.gameName.isEmpty ?? true) }
			.map(\.id)
		guard !missingIDs.isEmpty else { return }
		await load { client in
			let fetched = try await client.getUsers(for: missingIDs)
			LocalDataProvider.shared.userManager.store(fetched, asOf: .now)
		}
		await syncCachedUsers()
	}
	
	private func refreshAllProfiles() async {
		guard !isRefreshingProfiles else { return }
		isRefreshingProfiles = true
		defer { isRefreshingProfiles = false }
		await load { client in
			let ids = data.details.players.map(\.id)
			if let fetched = try? await client.getUsers(for: ids) {
				LocalDataProvider.shared.userManager.store(fetched, asOf: .now)
			}
			await withTaskGroup(of: Void.self) { group in
				var nextIndex = 0
				let maxConcurrent = 4
				for _ in 0..<min(maxConcurrent, ids.count) {
					let playerID = ids[nextIndex]
					nextIndex += 1
					group.addTask {
						guard !Task.isCancelled else { return }
						try? await client.fetchCareerSummary(for: playerID, forceFetch: true)
					}
				}
				for await _ in group {
					if Task.isCancelled { break }
					if nextIndex < ids.count {
						let nextID = ids[nextIndex]
						nextIndex += 1
						group.addTask {
							guard !Task.isCancelled else { return }
							try? await client.fetchCareerSummary(for: nextID, forceFetch: true)
						}
					}
				}
			}
		}
		guard !Task.isCancelled else { return }
		await syncCachedUsers()
	}
}

// MARK: - Share Match Summary Sheet

private struct MatchShareSheet: View {
	let data: MatchViewData
	let analytics: MatchAnalytics
	let focusedPlayer: Player
	var resolvedUsers: [Player.ID: User] = [:]
	
	@LocalData private var summary: CareerSummary?
	
	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons
	@Environment(\.configs) private var configs
	@Environment(\.location) private var location
	@Environment(\.dismiss) private var dismiss
	@Environment(\.imageManager) private var imageManager
	
	@State private var showRiotID = true
	@State private var preloadedImages: [AssetImage: UIImage] = [:]
	@State private var renderedImage: UIImage?
	@State private var isRendering = true
	@State private var didCopyImage = false
	@AppStorage("ShareCard.useDefaultAccentGlow") private var useDefaultGlow = false
	
	init(
		data: MatchViewData,
		analytics: MatchAnalytics,
		focusedPlayer: Player,
		resolvedUsers: [Player.ID: User] = [:]
	) {
		self.data = data
		self.analytics = analytics
		self.focusedPlayer = focusedPlayer
		self.resolvedUsers = resolvedUsers
		self._summary = LocalData(id: focusedPlayer.id)
	}
	
	private var agentAsset: AssetImage? {
		guard focusedPlayer.agentID != .abilityDraftAgent else { return nil }
		return focusedPlayer.agentID.flatMap { assets?.agents[$0]?.displayIcon }
	}
	
	private var tierIconAsset: AssetImage? {
		guard let summary else { return nil }
		let act = seasons?.currentAct()
		let info = summary.competitiveInfo?.inSeason(act?.id)
		let tier = info?.competitiveTier ?? 0
		if tier == 0, let peak = summary.peakRankInfo(seasons: seasons) {
			return peak.icon
		}
		return seasons?.tierInfo(number: tier, in: act)?.icon
	}
	
	private struct RenderKey: Equatable {
		let showRiotID: Bool
		let hasSummary: Bool
		let version: AssetVersion?
		let useDefaultGlow: Bool
	}
	
	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(spacing: 18) {
					matchCardCanvas(images: preloadedImages, clipCorners: true)
						.clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
						.shadow(color: .black.opacity(Double(0.45)), radius: 22, y: 10)
					
					SettingsCard {
						Toggle("Show Riot ID", isOn: $showRiotID)
							.padding(.horizontal, 16)
							.padding(.vertical, 12)
					}
					
					ShareCardDefaultGlowToggle(useDefaultGlow: $useDefaultGlow)
					
					ShareCardActionButtons(
						renderedImage: renderedImage,
						isPreparing: isRendering,
						shareTitle: "Share Match Card",
						previewTitle: String(localized: "VALORANT Match"),
						didCopyImage: $didCopyImage
					)
				}
				.padding(16)
			}
			.background(Color.groupedBackground)
			.navigationTitle("Share Match")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button {
						dismiss()
					} label: {
						Image(systemName: "xmark")
							.font(.subheadline.weight(.bold))
							.foregroundStyle(.tint)
					}
				}
			}
			.withLocalData($summary, id: focusedPlayer.id)
			.task(id: RenderKey(showRiotID: showRiotID, hasSummary: summary != nil, version: assets?.version, useDefaultGlow: useDefaultGlow)) {
				await prepareAndRender()
			}
		}
	}
	
	private func matchCardCanvas(images: [AssetImage: UIImage], clipCorners: Bool) -> some View {
		let info = data.details.matchInfo
		let mapName = assets?.maps[info.mapID]?.displayName ?? String(localized: "Map")
		let gauntlet = analytics.gauntlet
		let tdm = data.isTeamDeathmatch ? analytics.tdm : nil
		let tdmSummary = tdm?.summary(for: focusedPlayer.id)
		let dm = data.isDeathmatch ? analytics.deathmatch : nil
		let dmSummary = dm?.summary(for: focusedPlayer.id)
		let gauntletTeam = data.isGauntlet ? gauntlet?.teamSummary(for: focusedPlayer.teamID) : nil
		let gauntletBuild = data.isGauntlet ? gauntlet?.build(for: focusedPlayer.id) : nil
		let agentName: String? = {
			if data.isGauntlet {
				return focusedPlayer.teamID.gauntletDisplayName ?? String(localized: "Gauntlet Robot")
			}
			return focusedPlayer.agentID.flatMap { assets?.agents[$0]?.displayName }
		}()
		let stats = analytics.byPlayer[focusedPlayer.id]
		let comparison = analytics.lobbyComparison(for: focusedPlayer.id)
		let ownTeam = data.details.teams.first(where: { $0.id == focusedPlayer.teamID })
		let enemyTeam = data.details.teams.first(where: { $0.id != focusedPlayer.teamID })
		let highlights = (stats?.highlights ?? []).filter { !$0.isNegative }.prefix(4)
		let cardHighlightLabels: [String] = {
			if data.isTeamDeathmatch {
				var labels: [String] = []
				if analytics.matchMVPID == focusedPlayer.id {
					labels.append(String(localized: "MATCH MVP"))
				} else if analytics.teamMVPByTeam[focusedPlayer.teamID] == focusedPlayer.id {
					labels.append(String(localized: "TEAM MVP"))
				}
				for item in highlights where !labels.contains(item.label) {
					labels.append(item.label)
				}
				return Array(labels.prefix(4))
			}
			if data.isDeathmatch, let dmSummary {
				var labels: [String] = []
				if dmSummary.placement == 1 {
					labels.append(String(localized: "1ST PLACE"))
				}
				for item in highlights where !labels.contains(item.label) {
					labels.append(item.label)
				}
				return Array(labels.prefix(4))
			}
			return highlights.map(\.label)
		}()
		
		let outcome: (title: String, color: Color) = {
			if data.isGauntlet, let gauntletTeam {
				let totalTeams = gauntlet?.orderedTeamSummaries.count ?? 8
				let ordinal = PlacementFormatter.ordinal(gauntletTeam.placement).uppercased()
				if gauntletTeam.won || gauntletTeam.placement == 1 {
					return (String(localized: "\(ordinal) OF \(totalTeams) · VICTORY"), Color(red: Double(0.24), green: Double(0.85), blue: Double(0.50)))
				}
				return (String(localized: "\(ordinal) OF \(totalTeams) · ELIMINATED"), Color(red: Double(0.96), green: Double(0.34), blue: Double(0.42)))
			}
			if data.isDeathmatch, let dmSummary {
				let ordinal = PlacementFormatter.ordinal(dmSummary.placement).uppercased()
				if dmSummary.placement == 1 {
					return (String(localized: "\(ordinal) OF \(dmSummary.totalPlayers) · VICTORY"), Color(red: Double(0.24), green: Double(0.85), blue: Double(0.50)))
				} else if dmSummary.placement <= 3 {
					return (String(localized: "\(ordinal) OF \(dmSummary.totalPlayers) · TOP 3"), Color.valorantBlue)
				}
				return (String(localized: "\(ordinal) OF \(dmSummary.totalPlayers)"), .white.opacity(Double(0.70)))
			}
			if data.isTeamDeathmatch, let own = ownTeam, let enemy = enemyTeam {
				if own.won || own.pointCount > enemy.pointCount {
					return (String(localized: "VICTORY"), Color(red: Double(0.24), green: Double(0.85), blue: Double(0.50)))
				} else if enemy.won || own.pointCount < enemy.pointCount {
					return (String(localized: "DEFEAT"), Color(red: Double(0.96), green: Double(0.34), blue: Double(0.42)))
				} else {
					return (String(localized: "DRAW"), .white.opacity(Double(0.7)))
				}
			}
			guard let own = ownTeam, let enemy = enemyTeam else {
				return (String(localized: "MATCH"), .white.opacity(Double(0.7)))
			}
			if own.roundsWon > enemy.roundsWon {
				return (String(localized: "VICTORY"), Color(red: Double(0.24), green: Double(0.85), blue: Double(0.50)))
			} else if own.roundsWon < enemy.roundsWon {
				return (String(localized: "DEFEAT"), Color(red: Double(0.96), green: Double(0.34), blue: Double(0.42)))
			} else {
				return (String(localized: "DRAW"), .white.opacity(Double(0.7)))
			}
		}()
		
		return VStack(alignment: .leading, spacing: 16) {
			HStack(alignment: .top) {
				VStack(alignment: .leading, spacing: 2) {
					info.queueLabel
						.textCase(.uppercase)
						.font(.system(size: 11, weight: .semibold))
						.tracking(1.1)
						.foregroundStyle(.white.opacity(Double(0.48)))
					
					Text(mapName)
						.font(.system(size: 18, weight: .bold))
						.foregroundStyle(.white)
				}
				
				Spacer()
				
				Text(info.gameStart.formatted(.dateTime.day().month(.wide).year()))
					.font(.system(size: 11.5, weight: .medium))
					.foregroundStyle(.white.opacity(Double(0.48)))
			}
			
			VStack(alignment: .leading, spacing: 4) {
				Text(outcome.title)
					.font(.system(size: 13, weight: .heavy))
					.tracking(0.8)
					.foregroundStyle(outcome.color)
				
				if data.isGauntlet, let gauntletTeam {
					HStack(alignment: .center, spacing: 10) {
						if let mascot = focusedPlayer.teamID.gauntletMascotAssetName {
							Image.bundledAsset(mascot)
								.resizable()
								.scaledToFit()
								.frame(width: 34, height: 34)
						}
						
						Text(PlacementFormatter.ordinal(gauntletTeam.placement))
							.font(.system(size: 40, weight: .heavy, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(.white)
						
						Text("\(gauntletTeam.roundsWon)W")
							.font(.system(size: 15, weight: .bold, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(.white.opacity(Double(0.72)))
							.padding(.horizontal, 10)
							.padding(.vertical, 5)
							.background(Color.white.opacity(Double(0.08)), in: Capsule())
						
						if gauntletTeam.won || gauntletTeam.placement == 1,
						   let endHP = gauntletTeam.endingHealth {
							HStack(spacing: 4) {
								Image(systemName: "heart.fill")
									.font(.system(size: 11, weight: .bold))
								Text("\(endHP) HP")
									.font(.system(size: 14, weight: .heavy, design: .rounded))
									.monospacedDigit()
							}
							.foregroundStyle(Color(red: 0.24, green: 0.85, blue: 0.50))
							.padding(.horizontal, 10)
							.padding(.vertical, 5)
							.background(Color(red: 0.24, green: 0.85, blue: 0.50).opacity(Double(0.16)), in: Capsule())
						}
					}
				} else if data.isDeathmatch, let dm, let dmSummary {
					HStack(alignment: .center, spacing: 12) {
						Text(PlacementFormatter.ordinal(dmSummary.placement))
							.font(.system(size: 40, weight: .heavy, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(.white)
						
						Spacer(minLength: 4)
						
						Text("\(dmSummary.kills)/\(dm.targetKills) KILLS · \(DeathmatchAnalytics.formatDuration(TimeInterval(dm.durationMillis) / Double(1000)))")
							.font(.system(size: 10.5, weight: .bold, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(.white.opacity(Double(0.76)))
							.padding(.horizontal, 10)
							.padding(.vertical, 5)
							.background(Color.white.opacity(Double(0.08)), in: Capsule())
							.lineLimit(1)
					}
				} else if data.isTeamDeathmatch, let own = ownTeam, let enemy = enemyTeam {
					HStack(alignment: .center, spacing: 12) {
						HStack(spacing: 8) {
							Text("\(own.pointCount)")
								.foregroundStyle(.white)
							Text("–")
								.foregroundStyle(.white.opacity(Double(0.35)))
							Text("\(enemy.pointCount)")
								.foregroundStyle(.white.opacity(Double(0.55)))
						}
						.font(.system(size: 46, weight: .heavy, design: .rounded))
						.monospacedDigit()
						
						Spacer(minLength: 4)
						
						if let tdm {
							Text("FIRST TO \(tdm.targetPoints) · \(TeamDeathmatchAnalytics.formatDuration(info.gameLength))")
								.font(.system(size: 10.5, weight: .bold, design: .rounded))
								.monospacedDigit()
								.foregroundStyle(.white.opacity(Double(0.76)))
								.padding(.horizontal, 10)
								.padding(.vertical, 5)
								.background(Color.white.opacity(Double(0.08)), in: Capsule())
								.lineLimit(1)
						}
					}
				} else if let own = ownTeam, let enemy = enemyTeam {
					HStack(spacing: 8) {
						Text("\(own.roundsWon)")
							.foregroundStyle(.white)
						Text("–")
							.foregroundStyle(.white.opacity(Double(0.35)))
						Text("\(enemy.roundsWon)")
							.foregroundStyle(.white.opacity(Double(0.55)))
					}
					.font(.system(size: 46, weight: .heavy, design: .rounded))
					.monospacedDigit()
				}
			}
			
			HStack(spacing: 12) {
				Group {
					if focusedPlayer.agentID == .abilityDraftAgent || data.isGauntlet,
					   let roboAsset = focusedPlayer.teamID.gauntletRoboAssetName(
						isOVariant: data.isGauntletOVariant(for: focusedPlayer)
					   ) {
						Image.bundledAsset(roboAsset)
							.resizable()
							.scaledToFill()
					} else if let agentAsset, let ui = images[agentAsset] {
						Image(uiImage: ui)
							.resizable()
							.scaledToFill()
					} else if let aid = focusedPlayer.agentID {
						AgentImage.icon(
							aid,
							teamID: focusedPlayer.teamID,
							isOVariant: data.isGauntletOVariant(for: focusedPlayer)
						)
					} else {
						ZStack {
							Color(red: 0.21, green: 0.29, blue: 0.28)
							Image(systemName: "person.fill")
								.font(.system(size: 24))
								.foregroundStyle(.white.opacity(Double(0.55)))
						}
					}
				}
				.frame(width: 50, height: 50)
				.background(Color(red: 0.21, green: 0.29, blue: 0.28), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
				.clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
				.overlay {
					RoundedRectangle(cornerRadius: 12, style: .continuous)
						.stroke(.white.opacity(Double(0.10)), lineWidth: 1)
				}
				
				VStack(alignment: .leading, spacing: 3) {
					if showRiotID {
						let name = AppSettings.isStreamerModeEnabled
							? focusedPlayer.streamerDisplayName(in: data, assets: assets)
							: focusedPlayer.resolvedDisplayName(using: resolvedUsers)
						let tag = AppSettings.isStreamerModeEnabled ? "" : focusedPlayer.resolvedTagLine(using: resolvedUsers)
						HStack(spacing: 4) {
							Text(name)
								.font(.system(size: 17, weight: .heavy))
								.foregroundStyle(.white)
							if !tag.isEmpty {
								Text("#\(tag)")
									.font(.system(size: 17, weight: .medium))
									.foregroundStyle(.white.opacity(Double(0.45)))
							}
						}
						.lineLimit(1)
						.minimumScaleFactor(0.75)
					} else {
						Text("VALORANT Player")
							.font(.system(size: 17, weight: .heavy))
							.foregroundStyle(.white)
					}
					
					if let agentName {
						Text(agentName)
							.font(.system(size: 12.5, weight: .medium))
							.foregroundStyle(.white.opacity(Double(0.58)))
					}
				}
				
				Spacer(minLength: 6)
				
				if summary != nil {
					RankInfoView(summary: summary, size: 46, lineWidth: 3.5, shouldShowProgress: true)
				}
			}
			
			if let stats {
				let acsDelta = comparison.map { Int((stats.acs - $0.avgACS).rounded()) }
				let adrDelta = comparison.map { Int((stats.adr - $0.avgADR).rounded()) }
				let hsDelta = comparison.map { Int((stats.hsPercent - $0.avgHSPercent).rounded()) }
				let kastDelta = comparison.map { Int((stats.kastPercent - $0.avgKASTPercent).rounded()) }
				
				HStack(spacing: 0) {
					if data.isDeathmatch, let dm, let dmSummary {
						let scoreDelta = Int((Double(dmSummary.score) - dm.lobbyAvgScore).rounded())
						statColumn(
							value: "\(stats.kills)/\(stats.deaths)/\(stats.assists)",
							label: "K/D/A",
							delta: nil,
							isPercent: false
						)
						statDivider
						statColumn(
							value: "\(dmSummary.score)",
							label: "SCORE",
							delta: scoreDelta,
							isPercent: false
						)
						statDivider
						statColumn(
							value: String(format: "%.2f", stats.kd),
							label: "K/D",
							delta: nil,
							isPercent: false
						)
						statDivider
						statColumn(
							value: String(format: "%.2f", dmSummary.killsPerMinute),
							label: "K/MIN",
							delta: nil,
							isPercent: false
						)
						statDivider
						statColumn(
							value: "\(dmSummary.bestKillStreak)",
							label: "STREAK",
							delta: nil,
							isPercent: false
						)
					} else if data.isTeamDeathmatch, let tdm, let tdmSummary {
						let scoreDelta = Int((Double(tdmSummary.score) - tdm.lobbyAvgScore).rounded())
						statColumn(
							value: "\(stats.kills)/\(stats.deaths)/\(stats.assists)",
							label: "K/D/A",
							delta: nil,
							isPercent: false
						)
						statDivider
						statColumn(
							value: "\(tdmSummary.score)",
							label: "SCORE",
							delta: scoreDelta,
							isPercent: false
						)
						statDivider
						statColumn(
							value: String(format: "%.2f", stats.kd),
							label: "K/D",
							delta: nil,
							isPercent: false
						)
						statDivider
						statColumn(
							value: "\(Int(stats.hsPercent.rounded()))%",
							label: "HS%",
							delta: hsDelta,
							isPercent: true
						)
						statDivider
						statColumn(
							value: "\(tdmSummary.totalDamage)",
							label: "DMG",
							delta: nil,
							isPercent: false
						)
					} else {
						statColumn(
							value: "\(stats.kills)/\(stats.deaths)/\(stats.assists)",
							label: "K/D/A",
							delta: nil,
							isPercent: false
						)
						statDivider
						statColumn(
							value: "\(Int(stats.acs.rounded()))",
							label: "ACS",
							delta: acsDelta,
							isPercent: false
						)
						statDivider
						statColumn(
							value: "\(Int(stats.adr.rounded()))",
							label: "ADR",
							delta: adrDelta,
							isPercent: false
						)
						statDivider
						statColumn(
							value: "\(Int(stats.hsPercent.rounded()))%",
							label: "HS%",
							delta: hsDelta,
							isPercent: true
						)
						statDivider
						if data.isGauntlet, let gauntletTeam {
							statColumn(
								value: "\(gauntletTeam.roundsWon)W",
								label: "ARENAS",
								delta: nil,
								isPercent: false
							)
						} else {
							statColumn(
								value: "\(Int(stats.kastPercent.rounded()))%",
								label: "KAST",
								delta: kastDelta,
								isPercent: true
							)
						}
					}
				}
				.padding(.vertical, 13)
				.padding(.horizontal, 4)
				.background(Color.white.opacity(Double(0.055)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
				.overlay {
					RoundedRectangle(cornerRadius: 14, style: .continuous)
						.stroke(.white.opacity(Double(0.08)), lineWidth: 1)
				}
			}
			
			if data.isGauntlet, let gauntletBuild {
				HStack(spacing: 8) {
					ForEach(gauntletBuild.slots) { slot in
						shareCardPowerUpTile(slot: slot, images: images)
					}
				}
			}
			
			if !cardHighlightLabels.isEmpty {
				HighlightFlowLayout(spacing: 6) {
					ForEach(cardHighlightLabels, id: \.self) { label in
						Text(label)
							.font(.system(size: 9.5, weight: .bold))
							.tracking(0.5)
							.foregroundStyle(.white.opacity(Double(0.72)))
							.padding(.horizontal, 9)
							.padding(.vertical, 5)
							.background(Color.white.opacity(Double(0.065)), in: Capsule())
							.overlay {
								Capsule()
									.stroke(.white.opacity(Double(0.09)), lineWidth: 1)
							}
							.lineLimit(1)
					}
				}
				.frame(maxWidth: .infinity, alignment: .leading)
			}
		}
		.padding(18)
		.padding(.bottom, 12)
		.background { ShareCardBackdrop() }
		.overlay(alignment: .bottomTrailing) {
			ShareCardWatermarkBadge()
				.padding(12)
		}
		.modifier(ShareCardChromeModifier(clipCorners: clipCorners))
	}
	
	private func shareCardPowerUpTile(slot: GauntletDraftedSlot, images: [AssetImage: UIImage]) -> some View {
		let isEmpty = slot.isEmpty
		let variant = slot.primaryVariant
		let tint: Color = variant != .base ? variant.tintColor : .white
		let abilityAsset = slot.catalogEntry?.catalogAbility.flatMap { assets?.agents[$0.agentID]?.ability($0.agentSlot)?.displayIcon }
		
		return VStack(spacing: 4) {
			ZStack(alignment: .topTrailing) {
				RoundedRectangle(cornerRadius: 8, style: .continuous)
					.fill(variant != .base ? variant.tintColor.opacity(Double(0.18)) : Color.white.opacity(Double(0.08)))
					.frame(width: 34, height: 34)
					.overlay(
						RoundedRectangle(cornerRadius: 8, style: .continuous)
							.stroke(variant != .base ? variant.tintColor.opacity(Double(0.7)) : Color.white.opacity(Double(0.14)), lineWidth: 1)
					)
					.overlay {
						if isEmpty {
							Text(slot.slot.keyLabel)
								.font(.system(size: 11, weight: .bold))
								.foregroundStyle(.white.opacity(Double(0.35)))
						} else if let abilityAsset, let ui = images[abilityAsset] {
							Image(uiImage: ui)
								.renderingMode(.template)
								.resizable()
								.scaledToFit()
								.frame(width: 20, height: 20)
								.foregroundStyle(tint)
						} else {
							Image(systemName: slot.catalogEntry?.symbolName ?? slot.slot.defaultSymbol)
								.font(.system(size: 14, weight: .semibold))
								.foregroundStyle(tint)
						}
					}
				
				if let badge = variant.shortBadge, !isEmpty {
					Text(badge)
						.font(.system(size: 7, weight: .black))
						.foregroundStyle(.white)
						.padding(.horizontal, 3.5)
						.padding(.vertical, 1)
						.background(variant.tintColor, in: Capsule())
						.offset(x: 4, y: -4)
				}
			}
			
			HStack(spacing: 2) {
				ForEach(1...3, id: \.self) { level in
					RoundedRectangle(cornerRadius: 1, style: .continuous)
						.fill(!isEmpty && level <= slot.currentLevel ? (variant != .base ? variant.tintColor : Color.valorantRed) : Color.white.opacity(Double(0.2)))
						.frame(width: 9, height: 2.5)
				}
			}
			.opacity(slot.slot == .ultimate ? Double(0) : Double(1))
			
			Text(isEmpty ? slot.slot.keyLabel : slot.displayTitle)
				.font(.system(size: 8.5, weight: .semibold))
				.foregroundStyle(.white.opacity(isEmpty ? Double(0.35) : Double(0.78)))
				.lineLimit(1)
				.minimumScaleFactor(0.7)
		}
		.frame(maxWidth: .infinity)
		.padding(.vertical, 6)
		.padding(.horizontal, 4)
		.background(Color.white.opacity(Double(0.05)), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
	}
	
	private var statDivider: some View {
		Rectangle()
			.fill(.white.opacity(Double(0.09)))
			.frame(width: 1, height: 34)
	}
	
	private func statColumn(value: String, label: LocalizedStringKey, delta: Int?, isPercent: Bool) -> some View {
		VStack(spacing: 3) {
			Text(value)
				.font(.system(size: 14.5, weight: .bold, design: .rounded))
				.monospacedDigit()
				.foregroundStyle(.white)
				.lineLimit(1)
				.minimumScaleFactor(0.75)
			
			Text(label)
				.font(.system(size: 9, weight: .semibold))
				.tracking(0.5)
				.foregroundStyle(.white.opacity(Double(0.45)))
			
			if let delta, delta != 0 {
				let sign = delta > 0 ? "+" : ""
				let suffix = isPercent ? "%" : ""
				Text("\(sign)\(delta)\(suffix)")
					.font(.system(size: 9.5, weight: .bold, design: .rounded))
					.monospacedDigit()
					.foregroundStyle(
						delta > 0
							? Color(red: 0.24, green: 0.85, blue: 0.50)
							: Color(red: 0.96, green: 0.34, blue: 0.42)
					)
			} else {
				Text(" ")
					.font(.system(size: 9.5, weight: .bold))
			}
		}
		.frame(maxWidth: .infinity)
	}
	
	@MainActor
	private func prepareAndRender() async {
		isRendering = true
		var loaded = preloadedImages
		var toPreload: [AssetImage] = []
		if let agentAsset, loaded[agentAsset] == nil {
			toPreload.append(agentAsset)
		}
		if let tierIconAsset, loaded[tierIconAsset] == nil {
			toPreload.append(tierIconAsset)
		}
		if data.isGauntlet, let slots = analytics.gauntlet?.build(for: focusedPlayer.id)?.slots {
			for slot in slots {
				if let ability = slot.catalogEntry?.catalogAbility,
				   let asset = assets?.agents[ability.agentID]?.ability(ability.agentSlot)?.displayIcon,
				   loaded[asset] == nil {
					toPreload.append(asset)
				}
			}
		}
		for asset in toPreload {
			if let cached = imageManager.cachedImage(for: asset, bucket: .icon) {
				loaded[asset] = cached
			} else if let downloaded = await imageManager.awaitImage(for: asset, bucket: .icon) {
				loaded[asset] = downloaded
			}
		}
		preloadedImages = loaded
		
		await Task.yield()
		guard !Task.isCancelled else { return }
		
		let snapshot = matchCardCanvas(images: loaded, clipCorners: false)
			.environment(\.assets, assets)
			.environment(\.configs, configs)
			.environment(\.location, location)
			.environment(\.imageManager, imageManager)
		
		renderedImage = ShareCardRenderer.render(snapshot)
		isRendering = false
	}
}

private struct KeyRoundHighlightsBar: View {
	enum FilterKind: String, CaseIterable, Identifiable {
		case all = "Key Rounds"
		case multiKill = "3K+"
		case firstBlood = "First Blood"
		case clutch = "Clutch"
		
		var id: String { rawValue }
		
		var localizedTitle: LocalizedStringKey {
			switch self {
			case .all: return "Key Rounds"
			case .multiKill: return "3K+"
			case .firstBlood: return "First Blood"
			case .clutch: return "Clutch"
			}
		}
	}
	
	struct HighlightRound: Identifiable {
		let roundIndex: Int
		let tag: String
		let isMultiKill: Bool
		let isFirstBlood: Bool
		let isClutch: Bool
		var id: Int { roundIndex }
	}
	
	let data: MatchViewData
	let focusedPlayer: Player
	
	@State private var filter: FilterKind = .all
	@Environment(\.colorScheme) private var colorScheme
	
	private var highlights: [HighlightRound] {
		let roundKills = data.details.killsByRound()
		let teammates = Set(data.details.players.filter { $0.teamID == focusedPlayer.teamID }.map(\.id))
		let rounds = data.details.roundResults
		var items: [HighlightRound] = []
		
		for idx in rounds.indices {
			let kills = idx < roundKills.count ? roundKills[idx] : []
			let playerKills = kills.count(where: { $0.killer == focusedPlayer.id })
			let isMultiKill = playerKills >= 3
			let isFirstBlood = kills.first?.killer == focusedPlayer.id
			let roundWon = rounds[idx].winningTeam == focusedPlayer.teamID
			let deadTeammates = Set(kills.map(\.victim)).intersection(teammates)
			let playerDied = kills.contains(where: { $0.victim == focusedPlayer.id })
			let isClutch = roundWon && !playerDied && playerKills >= 1 && deadTeammates.count >= max(1, teammates.count - 1)
			
			guard isMultiKill || isFirstBlood || isClutch else { continue }
			let tag: String
			if playerKills >= 5 {
				tag = String(localized: "ACE")
			} else if isMultiKill {
				tag = String(localized: "\(playerKills)K")
			} else if isClutch {
				tag = String(localized: "Clutch")
			} else {
				tag = String(localized: "FB")
			}
			items.append(HighlightRound(
				roundIndex: idx,
				tag: tag,
				isMultiKill: isMultiKill,
				isFirstBlood: isFirstBlood,
				isClutch: isClutch
			))
		}
		return items
	}
	
	private var filteredHighlights: [HighlightRound] {
		highlights.filter { item in
			switch filter {
			case .all: return true
			case .multiKill: return item.isMultiKill
			case .firstBlood: return item.isFirstBlood
			case .clutch: return item.isClutch
			}
		}
	}
	
	var body: some View {
		if !highlights.isEmpty {
			VStack(alignment: .leading, spacing: 10) {
				ScrollView(.horizontal, showsIndicators: false) {
					HStack(spacing: 6) {
						ForEach(FilterKind.allCases) { kind in
							let isActive = filter == kind
							Button {
								filter = kind
							} label: {
								Text(kind.localizedTitle)
									.font(.caption2.weight(.semibold))
									.foregroundStyle(isActive ? .white : .secondary)
									.padding(.horizontal, 10)
									.padding(.vertical, 5)
									.background(
										isActive ? Color.accentColor : Color.secondary.opacity(Double(0.14)),
										in: Capsule()
									)
							}
							.buttonStyle(.plain)
						}
					}
				}
				
				if !filteredHighlights.isEmpty {
					ScrollView(.horizontal, showsIndicators: false) {
						HStack(spacing: 8) {
							ForEach(filteredHighlights) { item in
								NavigationLink {
									RoundInfoContainer(matchData: data, roundNumber: item.roundIndex)
								} label: {
									HStack(spacing: 5) {
										Text("R\(item.roundIndex + 1)")
											.font(.caption.weight(.bold).monospacedDigit())
										Text("· \(item.tag)")
											.font(.caption.weight(.semibold))
											.foregroundStyle(.tint)
									}
									.padding(.horizontal, 10)
									.padding(.vertical, 6)
									.reconSurface(radius: AppRadius.nested, colorScheme: colorScheme)
								}
								.buttonStyle(.reconCardPress)
							}
						}
					}
				}
			}
		}
	}
}

#if DEBUG
struct MatchDetailsView_Previews: PreviewProvider {
	static var previews: some View {
		NavigationStack {
			MatchDetailsView(
				data: PreviewData.singleMatchData
			)
		}
		.withToolbar(allowLargeTitles: false)
	}
}
#endif
