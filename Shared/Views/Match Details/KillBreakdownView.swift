import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI
import HandyOperators

struct KillBreakdownView: View {
	enum FilterKind: String, CaseIterable, Identifiable {
		case all = "All"
		case key = "Key"
		case multiKill = "3K+"
		case firstBlood = "FB"
		case clutch = "Clutch"
		
		var id: String { rawValue }
		
		var localizedTitle: String {
			switch self {
			case .all: return String(localized: "All")
			case .key: return String(localized: "Key")
			case .multiKill: return String(localized: "3K+")
			case .firstBlood: return String(localized: "FB")
			case .clutch: return String(localized: "Clutch")
			}
		}
	}
	
	let data: MatchViewData
	@Binding var highlight: PlayerHighlightInfo
	var focusedPlayer: Player? = nil
	var analytics: MatchAnalytics? = nil
	
	@State private var selectedFilter: FilterKind = .all
	@State private var allPhases: [RoundTimelinePhase] = []
	@State private var availableFilters: [FilterKind] = [.all]
	@State private var hasLoadedPhases = false
	@Environment(\.colorScheme) private var colorScheme
	
	nonisolated static func canDisplay(for data: MatchViewData) -> Bool {
		data.details.teams.count == 2
			&& data.details.roundResults.count > 1
	}
	
	private var effectiveFocusPlayer: Player? {
		focusedPlayer ?? data.myself ?? data.details.players.first(where: { $0.teamID != .neutral })
	}
	
	private var taskKey: String {
		"\(data.details.id)|\(effectiveFocusPlayer?.id.description ?? "")|\(analytics != nil)"
	}
	
	private var filteredPhases: [RoundTimelinePhase] {
		guard selectedFilter != .all else { return allPhases }
		return allPhases.compactMap { phase in
			let matches = phase.rounds.filter { item in
				switch selectedFilter {
				case .all: return true
				case .key: return item.isKeyRound
				case .multiKill: return item.isMultiKill
				case .firstBlood: return item.isFirstBlood
				case .clutch: return item.isClutch
				}
			}
			guard !matches.isEmpty else { return nil }
			return RoundTimelinePhase(
				id: phase.id,
				title: phase.title,
				sideLabel: phase.sideLabel,
				allyWins: phase.allyWins,
				enemyWins: phase.enemyWins,
				rounds: matches
			)
		}
	}
	
	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			if availableFilters.count > 1 {
				ReconSegmentedBar(
					options: availableFilters,
					selection: $selectedFilter,
					isScrollable: availableFilters.count > 4,
					label: \.localizedTitle
				)
			}
			
			Group {
				if !hasLoadedPhases {
					roundsSkeleton
						.transition(.opacity)
				} else if filteredPhases.isEmpty {
					Text("No rounds match this filter.")
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.frame(maxWidth: .infinity)
						.padding(24)
						.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
						.transition(.opacity)
				} else {
					LazyVStack(alignment: .leading, spacing: 16) {
						ForEach(filteredPhases) { phase in
							VStack(alignment: .leading, spacing: 0) {
								phaseHeader(phase)
									.padding(.bottom, 8)
								
								ForEach(Array(phase.rounds.enumerated()), id: \.element.id) { index, item in
									NavigationLink {
										RoundInfoContainer(matchData: data, roundNumber: item.roundIndex)
									} label: {
										RoundTimelineRowView(
											item: item,
											position: .forIndex(index, count: phase.rounds.count),
											colorScheme: colorScheme
										)
										.equatable()
									}
									.buttonStyle(.reconCardPress)
								}
							}
						}
					}
					.transition(.opacity)
				}
			}
			.skeletonCrossfade(value: hasLoadedPhases)
		}
		.task(id: taskKey) {
			let matchData = data
			let focusID = effectiveFocusPlayer?.id
			let focusTeamID = effectiveFocusPlayer?.teamID ?? data.myself?.teamID
			let isAtkLookup: [Int: Bool] = {
				guard let focusID, let entries = analytics?.byPlayer[focusID]?.roundEntries else { return [:] }
				return Dictionary(uniqueKeysWithValues: entries.map { ($0.roundNumber, $0.isAttack) })
			}()
			let result = await Task.detached(priority: .userInitiated) {
				Self.buildPhases(
					for: matchData,
					focusID: focusID,
					focusTeamID: focusTeamID,
					isAttackByRound: isAtkLookup
				)
			}.value
			guard !Task.isCancelled else { return }
			allPhases = result.phases
			availableFilters = result.filters
			if !result.filters.contains(selectedFilter) {
				selectedFilter = .all
			}
			hasLoadedPhases = true
		}
	}
	
	private func phaseHeader(_ phase: RoundTimelinePhase) -> some View {
		let headerTitle = phase.sideLabel.map { "\(phase.title) · \($0)" } ?? phase.title
		return ReconSectionHeader(LocalizedStringKey(headerTitle), systemImage: "flag.fill") {
			HStack(spacing: 3) {
				Text("\(phase.allyWins)")
					.foregroundStyle(Color.valorantBlue)
				Text("–")
					.foregroundStyle(.secondary)
				Text("\(phase.enemyWins)")
					.foregroundStyle(Color.valorantRed)
			}
			.font(.caption.weight(.heavy).monospacedDigit())
		}
	}
	
	private var roundsSkeleton: some View {
		VStack(alignment: .leading, spacing: 14) {
			ReconSectionHeader("First Half", systemImage: "flag.fill")
			VStack(spacing: 0) {
				ForEach(0..<6, id: \.self) { index in
					HStack(spacing: 10) {
						Capsule()
							.fill(Color.secondary.opacity(Double(0.25)))
							.frame(width: 3, height: 34)
						VStack(alignment: .leading, spacing: 4) {
							Text("R1  1–0  ATK")
								.font(.subheadline.weight(.bold).monospacedDigit())
							Text("Eliminated")
								.font(.caption)
								.foregroundStyle(.secondary)
						}
						Spacer()
						Circle()
							.fill(Color.secondary.opacity(Double(0.18)))
							.frame(width: 19, height: 19)
					}
					.padding(.horizontal, 12)
					.padding(.vertical, 10)
					.reconGroupedRow(
						position: .forIndex(index, count: 6),
						radius: AppRadius.largeCard,
						colorScheme: colorScheme,
						dividerLeadingInset: 26
					)
				}
			}
		}
		.redacted(reason: .placeholder)
		.accessibilityLabel("Loading rounds")
	}
	
	private nonisolated static func buildPhases(
		for data: MatchViewData,
		focusID: Player.ID?,
		focusTeamID: Team.ID?,
		isAttackByRound: [Int: Bool]
	) -> (phases: [RoundTimelinePhase], filters: [FilterKind]) {
		let halfLength = data.details.roundStructure?.roundsPerHalf ?? 12
		let roundKills = data.details.killsByRound()
		let allyTeamID = focusTeamID ?? data.details.teams.first?.id
		let teammates = Set(data.details.players.filter { $0.teamID == allyTeamID }.map(\.id))
		let playersByID = data.players
		
		var items: [RoundTimelineItem] = []
		items.reserveCapacity(data.details.roundResults.count)
		var runningAlly = 0
		var runningEnemy = 0
		var hasKey = false
		var hasMulti = false
		var hasFB = false
		var hasClutch = false
		
		for (index, result) in data.details.roundResults.enumerated() {
			let allyWon = result.winningTeam == allyTeamID
			if allyWon {
				runningAlly += 1
			} else {
				runningEnemy += 1
			}
			let kills = index < roundKills.count ? roundKills[index] : []
			let isAtk = isAttackByRound[result.number] ?? inferAttack(result: result, allyWon: allyWon, halfLength: halfLength)
			
			let allyAgents = kills.compactMap { kill -> Agent.ID? in
				guard let killerID = kill.killer, let killer = playersByID[killerID], killer.teamID == allyTeamID else { return nil }
				return killer.agentID
			}
			let enemyAgents = kills.compactMap { kill -> Agent.ID? in
				guard let killerID = kill.killer, let killer = playersByID[killerID], killer.teamID != allyTeamID else { return nil }
				return killer.agentID
			}
			
			let playerKills = focusID.map { id in kills.filter { $0.killer == id }.count } ?? 0
			let isMultiKill = playerKills >= 3
			let isFirstBlood = focusID != nil && kills.first?.killer == focusID
			let deadTeammates = Set(kills.map(\.victim)).intersection(teammates)
			let playerDied = focusID.map { id in kills.contains { $0.victim == id } } ?? true
			let isClutch = allyWon && !playerDied && playerKills >= 1 && deadTeammates.count >= max(1, teammates.count - 1)
			
			if isMultiKill { hasMulti = true; hasKey = true }
			if isFirstBlood { hasFB = true; hasKey = true }
			if isClutch { hasClutch = true; hasKey = true }
			
			let badgeText = highlightBadge(playerKills: playerKills, isMultiKill: isMultiKill, isClutch: isClutch, isFirstBlood: isFirstBlood)
			items.append(RoundTimelineItem(
				roundIndex: index,
				allyScore: runningAlly,
				enemyScore: runningEnemy,
				allyWon: allyWon,
				isSurrendered: result.outcome == .surrendered,
				isAttacking: isAtk,
				outcome: result.outcome,
				plantSite: result.plantSite,
				allyKillerAgents: allyAgents,
				enemyKillerAgents: enemyAgents,
				focusedPlayerKills: playerKills,
				isMultiKill: isMultiKill,
				isFirstBlood: isFirstBlood,
				isClutch: isClutch,
				badgeText: badgeText
			))
		}
		
		let phases = groupIntoPhases(items: items, halfLength: halfLength)
		var filters: [FilterKind] = [.all]
		if hasKey { filters.append(.key) }
		if hasMulti { filters.append(.multiKill) }
		if hasFB { filters.append(.firstBlood) }
		if hasClutch { filters.append(.clutch) }
		return (phases, filters)
	}
	
	private nonisolated static func inferAttack(result: RoundResult, allyWon: Bool, halfLength: Int) -> Bool {
		if let role = result.winningTeamRole?.lowercased() {
			let winnerAttacked = role.contains("attack")
			return allyWon ? winnerAttacked : !winnerAttacked
		}
		return result.number < halfLength
	}
	
	private nonisolated static func highlightBadge(
		playerKills: Int,
		isMultiKill: Bool,
		isClutch: Bool,
		isFirstBlood: Bool
	) -> String? {
		if playerKills >= 5 { return String(localized: "ACE") }
		if isMultiKill { return String(localized: "\(playerKills)K") }
		if isClutch { return String(localized: "Clutch") }
		if isFirstBlood { return String(localized: "FB") }
		return nil
	}
	
	private nonisolated static func groupIntoPhases(items: [RoundTimelineItem], halfLength: Int) -> [RoundTimelinePhase] {
		var first: [RoundTimelineItem] = []
		var second: [RoundTimelineItem] = []
		var overtime: [RoundTimelineItem] = []
		for item in items {
			if item.roundIndex < halfLength {
				first.append(item)
			} else if item.roundIndex < halfLength * 2 {
				second.append(item)
			} else {
				overtime.append(item)
			}
		}
		var result: [RoundTimelinePhase] = []
		if !first.isEmpty {
			let side = first.first?.isAttacking == true ? String(localized: "Attack") : String(localized: "Defense")
			result.append(makePhase(id: "h1", title: String(localized: "First Half"), side: side, rounds: first))
		}
		if !second.isEmpty {
			let side = second.first?.isAttacking == true ? String(localized: "Attack") : String(localized: "Defense")
			result.append(makePhase(id: "h2", title: String(localized: "Second Half"), side: side, rounds: second))
		}
		if !overtime.isEmpty {
			result.append(makePhase(id: "ot", title: String(localized: "Overtime"), side: nil, rounds: overtime))
		}
		return result
	}
	
	private nonisolated static func makePhase(
		id: String,
		title: String,
		side: String?,
		rounds: [RoundTimelineItem]
	) -> RoundTimelinePhase {
		let allyWins = rounds.filter(\.allyWon).count
		return RoundTimelinePhase(
			id: id,
			title: title,
			sideLabel: side,
			allyWins: allyWins,
			enemyWins: rounds.count - allyWins,
			rounds: rounds
		)
	}
}

extension MatchDetails {
	func validKills() -> [Kill] {
		let teams = Dictionary(uniqueKeysWithValues: players.map { ($0.id, $0.teamID) })
		
		return kills
			.lazy
			.filter { $0.finishingDamage.type != .bomb }
			.filter { $0.killer != nil }
			.filter { teams[$0.killer!] != teams[$0.victim] }
	}
	
	func killsByRound() -> [[Kill]] {
		Array(
			repeating: [] as [Kill],
			count: roundResults.count
		) <- {
			for kill in validKills() {
				if let round = kill.round, $0.indices.contains(round) {
					$0[round].append(kill)
				}
			}
		}
	}
}
