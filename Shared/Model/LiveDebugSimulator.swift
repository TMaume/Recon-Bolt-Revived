import Foundation
import SwiftUI
import ValorantAPI

enum SimPhase: String, CaseIterable, Identifiable, Codable {
	case idle
	case party
	case matchmaking
	case pregame
	case liveGame

	var id: String { rawValue }

	var label: String {
		switch self {
		case .idle: return "Game Closed"
		case .party: return "Party Lobby"
		case .matchmaking: return "In Queue"
		case .pregame: return "Agent Select"
		case .liveGame: return "In-Game"
		}
	}

	var iconName: String {
		switch self {
		case .idle: return "power"
		case .party: return "person.2.fill"
		case .matchmaking: return "magnifyingglass"
		case .pregame: return "person.crop.square.filled.and.at.rectangle"
		case .liveGame: return "gamecontroller.fill"
		}
	}

	var accentColor: Color {
		switch self {
		case .idle: return .secondary
		case .party: return .blue
		case .matchmaking: return .orange
		case .pregame: return .purple
		case .liveGame: return .green
		}
	}
}

enum SimPlayerArchetype: String, CaseIterable, Identifiable, Codable {
	case normal
	case hotStreak
	case tiltRisk
	case smurf
	case oneTrick

	var id: String { rawValue }

	var label: String {
		switch self {
		case .normal: return "Balanced"
		case .hotStreak: return "Hot Streak"
		case .tiltRisk: return "Tilt Risk"
		case .smurf: return "Smurf"
		case .oneTrick: return "One-Trick"
		}
	}
}

enum SimRole: String, CaseIterable {
	case party
	case ally
	case enemy
}

struct SimPlayer: Identifiable, Codable, Equatable {
	var id: UUID
	var gameName: String
	var tagLine: String
	var isSynthetic: Bool
	var rankTier: Int
	var accountLevel: Int
	var cardID: UUID
	var titleID: UUID
	var agentID: UUID?
	var isLockedIn: Bool
	var isReady: Bool
	var partyGroupIndex: Int
	var archetype: SimPlayerArchetype
	var customTeam: String

	var displayName: String { "\(gameName) #\(tagLine)" }
}

final class LiveDebugSimulator: ObservableObject {
	static let shared = LiveDebugSimulator()

	static let syntheticPlayerPrefix = "dddddddd-0000-4000-8000-"
	static let syntheticMatchPrefix = "eeeeeeee-0000-4000-8000-"

	struct Snapshot {
		var isEnabled: Bool
		var phase: SimPhase
		var localPlayerID: UUID?
		var partyID: UUID
		var matchID: UUID
		var queueID: QueueID
		var mapID: MapID
		var isCustomGame: Bool
		var accessibility: Party.Accessibility
		var inviteCode: String
		var preferredServers: [String]
		var queueEntryTime: Date
		var pregameStartedAt: Date
		var localReady: Bool
		var localAgentID: UUID?
		var localAgentLocked: Bool
		var localCustomTeam: String
		var partyMembers: [SimPlayer]
		var allyFillPlayers: [SimPlayer]
		var enemyPlayers: [SimPlayer]
		var incomingInvitePartyID: UUID?
		var incomingInviteSender: String
	}

	private static let enabledDefaultsKey = "liveDebugSimulator.isEnabled"
	private static let snapshotLock = NSLock()
	private static var cachedSnapshot = Snapshot(
		isEnabled: UserDefaults.standard.bool(forKey: enabledDefaultsKey),
		phase: .party,
		localPlayerID: nil,
		partyID: UUID(uuidString: "aaaaaaaa-1111-4000-8000-000000000001")!,
		matchID: UUID(uuidString: "eeeeeeee-0000-4000-8000-000000000001")!,
		queueID: .competitive,
		mapID: .ascent,
		isCustomGame: false,
		accessibility: .open,
		inviteCode: "RBV-2026",
		preferredServers: ["aresriot.aws-euc1-prod.eu-gp-frankfurt-1"],
		queueEntryTime: Date(),
		pregameStartedAt: Date(),
		localReady: true,
		localAgentID: UUID(uuidString: Agent.ID.jett.description),
		localAgentLocked: false,
		localCustomTeam: "TeamOne",
		partyMembers: [],
		allyFillPlayers: [],
		enemyPlayers: [],
		incomingInvitePartyID: nil,
		incomingInviteSender: "TenZ #SEN"
	)

	static var isEnabledSnapshot: Bool {
		snapshotLock.lock()
		defer { snapshotLock.unlock() }
		return cachedSnapshot.isEnabled
	}

	static func currentSnapshot() -> Snapshot {
		snapshotLock.lock()
		defer { snapshotLock.unlock() }
		return cachedSnapshot
	}

	static func isSyntheticPlayerID(_ id: UUID) -> Bool {
		id.uuidString.lowercased().hasPrefix(syntheticPlayerPrefix)
	}

	static func isSyntheticMatchID(_ id: UUID) -> Bool {
		id.uuidString.lowercased().hasPrefix(syntheticMatchPrefix)
	}

	@Published var isEnabled: Bool {
		didSet {
			UserDefaults.standard.set(isEnabled, forKey: Self.enabledDefaultsKey)
			syncSnapshot()
		}
	}
	@Published var phase: SimPhase = .party { didSet { syncSnapshot() } }
	@Published var queueID: QueueID = .competitive { didSet { syncSnapshot() } }
	@Published var mapID: MapID = .ascent { didSet { syncSnapshot() } }
	@Published var isCustomGame: Bool = false { didSet { syncSnapshot() } }
	@Published var accessibility: Party.Accessibility = .open { didSet { syncSnapshot() } }
	@Published var inviteCode: String = "RBV-2026" { didSet { syncSnapshot() } }
	@Published var preferredServers: [String] = ["aresriot.aws-euc1-prod.eu-gp-frankfurt-1"] {
		didSet { syncSnapshot() }
	}
	@Published var localReady: Bool = true { didSet { syncSnapshot() } }
	@Published var localAgentID: UUID? = UUID(uuidString: Agent.ID.jett.description) { didSet { syncSnapshot() } }
	@Published var localAgentLocked: Bool = false { didSet { syncSnapshot() } }
	@Published var localCustomTeam: String = "TeamOne" { didSet { syncSnapshot() } }
	@Published var partyMembers: [SimPlayer] = [] { didSet { syncSnapshot() } }
	@Published var allyFillPlayers: [SimPlayer] = [] { didSet { syncSnapshot() } }
	@Published var enemyPlayers: [SimPlayer] = [] { didSet { syncSnapshot() } }
	@Published var incomingInvitePartyID: UUID? { didSet { syncSnapshot() } }
	@Published var incomingInviteSender: String = "TenZ #SEN" { didSet { syncSnapshot() } }
	@Published var autoPopMatchmaking: Bool = true
	@Published var revision: Int = 0

	private var partyID = UUID(uuidString: "aaaaaaaa-1111-4000-8000-000000000001")!
	private var observedLocalPlayerID: UUID?
	private var matchID = UUID(uuidString: "eeeeeeee-0000-4000-8000-000000000001")!
	private var queueEntryTime = Date()
	private var pregameStartedAt = Date()
	private var nextSyntheticIndex = 1
	private var nextMatchIndex = 1
	private var autoPopWorkItem: DispatchWorkItem?

	private init() {
		self.isEnabled = UserDefaults.standard.bool(forKey: Self.enabledDefaultsKey)
		populateDefaultSampleLobby()
		syncSnapshot()
	}

	private func syncSnapshot() {
		Self.snapshotLock.lock()
		Self.cachedSnapshot = Snapshot(
			isEnabled: isEnabled,
			phase: phase,
			localPlayerID: observedLocalPlayerID,
			partyID: partyID,
			matchID: matchID,
			queueID: queueID,
			mapID: mapID,
			isCustomGame: isCustomGame,
			accessibility: accessibility,
			inviteCode: inviteCode,
			preferredServers: preferredServers,
			queueEntryTime: queueEntryTime,
			pregameStartedAt: pregameStartedAt,
			localReady: localReady,
			localAgentID: localAgentID,
			localAgentLocked: localAgentLocked,
			localCustomTeam: localCustomTeam,
			partyMembers: partyMembers,
			allyFillPlayers: allyFillPlayers,
			enemyPlayers: enemyPlayers,
			incomingInvitePartyID: incomingInvitePartyID,
			incomingInviteSender: incomingInviteSender
		)
		Self.snapshotLock.unlock()
		DispatchQueue.main.async { [weak self] in
			self?.revision &+= 1
		}
	}

	func mutateFromProtocol(_ block: @escaping (LiveDebugSimulator) -> Void) {
		if Thread.isMainThread {
			block(self)
			syncSnapshot()
		} else {
			DispatchQueue.main.sync {
				block(self)
				self.syncSnapshot()
			}
		}
	}

	func recordObservedLocalPlayerID(_ id: UUID?) {
		guard let id else { return }
		Self.snapshotLock.lock()
		let needsUpdate = Self.cachedSnapshot.localPlayerID != id
		if needsUpdate {
			Self.cachedSnapshot.localPlayerID = id
		}
		Self.snapshotLock.unlock()
		if needsUpdate {
			DispatchQueue.main.async { [weak self] in
				self?.observedLocalPlayerID = id
			}
		}
	}

	// MARK: - Phase Controls

	func launchMatchmaking() {
		autoPopWorkItem?.cancel()
		queueEntryTime = Date()
		phase = .matchmaking
		guard autoPopMatchmaking else { return }
		let item = DispatchWorkItem { [weak self] in
			guard let self, self.isEnabled, self.phase == .matchmaking else { return }
			self.startPregame()
		}
		autoPopWorkItem = item
		DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(3), execute: item)
	}

	func cancelMatchmaking() {
		autoPopWorkItem?.cancel()
		if phase == .matchmaking {
			phase = .party
		}
	}

	func startPregame() {
		autoPopWorkItem?.cancel()
		ensureFiveVFivePopulated()
		nextMatchIndex += 1
		let suffix = String(format: "%012x", nextMatchIndex)
		matchID = UUID(uuidString: Self.syntheticMatchPrefix + suffix) ?? UUID()
		pregameStartedAt = Date()
		localAgentLocked = false
		if localAgentID == nil {
			localAgentID = UUID(uuidString: Agent.ID.jett.description)
		}
		for idx in partyMembers.indices {
			partyMembers[idx].isLockedIn = false
		}
		for idx in allyFillPlayers.indices {
			allyFillPlayers[idx].isLockedIn = false
		}
		phase = .pregame
	}

	func startLiveGame() {
		autoPopWorkItem?.cancel()
		ensureFiveVFivePopulated()
		if localAgentID == nil {
			localAgentID = UUID(uuidString: Agent.ID.jett.description)
		}
		localAgentLocked = true
		let pool = Self.agentPool
		var used = Set<UUID>()
		if let local = localAgentID { used.insert(local) }
		for idx in partyMembers.indices {
			if partyMembers[idx].agentID == nil || used.contains(partyMembers[idx].agentID!) {
				let pick = pool.first(where: { !used.contains($0) }) ?? pool[idx % pool.count]
				partyMembers[idx].agentID = pick
				used.insert(pick)
			}
			partyMembers[idx].isLockedIn = true
		}
		for idx in allyFillPlayers.indices {
			if allyFillPlayers[idx].agentID == nil || used.contains(allyFillPlayers[idx].agentID!) {
				let pick = pool.first(where: { !used.contains($0) }) ?? pool[(idx + 2) % pool.count]
				allyFillPlayers[idx].agentID = pick
				used.insert(pick)
			}
			allyFillPlayers[idx].isLockedIn = true
		}
		var enemyUsed = Set<UUID>()
		for idx in enemyPlayers.indices {
			if enemyPlayers[idx].agentID == nil || enemyUsed.contains(enemyPlayers[idx].agentID!) {
				let pick = pool.first(where: { !enemyUsed.contains($0) }) ?? pool[idx % pool.count]
				enemyPlayers[idx].agentID = pick
				enemyUsed.insert(pick)
			}
			enemyPlayers[idx].isLockedIn = true
		}
		phase = .liveGame
	}

	func endMatchToParty() {
		autoPopWorkItem?.cancel()
		localAgentLocked = false
		phase = .party
	}

	func simulateIncomingInvite(from name: String = "TenZ #SEN") {
		incomingInviteSender = name
		incomingInvitePartyID = UUID(uuidString: "bbbbbbbb-2222-4000-8000-000000000099")
	}

	func clearIncomingInvite() {
		incomingInvitePartyID = nil
	}

	// MARK: - Roster Management

	func addFriend(_ friend: XMPPFriend, to role: SimRole) {
		let uid = friend.puuid.flatMap { UUID(uuidString: $0.description) } ?? makeSyntheticUUID()
		let isSynth = friend.puuid == nil
		let player = SimPlayer(
			id: uid,
			gameName: friend.gameName,
			tagLine: friend.tagLine.isEmpty ? "EUW" : friend.tagLine,
			isSynthetic: isSynth,
			rankTier: Int.random(in: 14...22),
			accountLevel: Int.random(in: 85...340),
			cardID: Self.sampleCards.randomElement()!,
			titleID: Self.sampleTitleID,
			agentID: Self.agentPool.randomElement(),
			isLockedIn: false,
			isReady: true,
			partyGroupIndex: role == .party ? 1 : 0,
			archetype: .normal,
			customTeam: role == .enemy ? "TeamTwo" : "TeamOne"
		)
		insert(player, into: role)
	}

	func addRandomPlayer(to role: SimRole, archetype: SimPlayerArchetype = .normal) {
		let namePair = Self.randomNames.randomElement() ?? ("Phantom", "001")
		let rank: Int
		let level: Int
		switch archetype {
		case .smurf:
			rank = Int.random(in: 18...23)
			level = Int.random(in: 21...38)
		case .hotStreak:
			rank = Int.random(in: 16...24)
			level = Int.random(in: 110...280)
		case .tiltRisk:
			rank = Int.random(in: 12...19)
			level = Int.random(in: 140...420)
		case .oneTrick:
			rank = Int.random(in: 15...22)
			level = Int.random(in: 180...500)
		case .normal:
			rank = Int.random(in: 13...21)
			level = Int.random(in: 60...260)
		}
		let player = SimPlayer(
			id: makeSyntheticUUID(),
			gameName: namePair.0,
			tagLine: namePair.1,
			isSynthetic: true,
			rankTier: rank,
			accountLevel: level,
			cardID: Self.sampleCards.randomElement()!,
			titleID: Self.sampleTitleID,
			agentID: Self.agentPool.randomElement(),
			isLockedIn: false,
			isReady: true,
			partyGroupIndex: role == .party ? 1 : (role == .enemy ? 2 : 0),
			archetype: archetype,
			customTeam: role == .enemy ? "TeamTwo" : "TeamOne"
		)
		insert(player, into: role)
	}

	func removePlayer(id: UUID, from role: SimRole) {
		switch role {
		case .party: partyMembers.removeAll { $0.id == id }
		case .ally: allyFillPlayers.removeAll { $0.id == id }
		case .enemy: enemyPlayers.removeAll { $0.id == id }
		}
	}

	func ensureFiveVFivePopulated() {
		while partyMembers.count + allyFillPlayers.count < 4 {
			addRandomPlayer(to: .ally, archetype: .normal)
		}
		while enemyPlayers.count < 5 {
			let arch: SimPlayerArchetype = enemyPlayers.isEmpty ? .smurf : (enemyPlayers.count == 1 ? .tiltRisk : .normal)
			addRandomPlayer(to: .enemy, archetype: arch)
		}
	}

	private func makeSyntheticUUID() -> UUID {
		let idx = nextSyntheticIndex
		nextSyntheticIndex += 1
		let suffix = String(format: "%012x", idx)
		return UUID(uuidString: Self.syntheticPlayerPrefix + suffix) ?? UUID()
	}
}

extension LiveDebugSimulator {
	func resetAll() {
		autoPopWorkItem?.cancel()
		phase = .party
		queueID = .competitive
		mapID = .ascent
		isCustomGame = false
		accessibility = .open
		inviteCode = "RBV-2026"
		localReady = true
		localAgentID = UUID(uuidString: Agent.ID.jett.description)
		localAgentLocked = false
		incomingInvitePartyID = nil
		populateDefaultSampleLobby()
	}

	private func insert(_ player: SimPlayer, into role: SimRole) {
		switch role {
		case .party:
			guard partyMembers.count < 4, !partyMembers.contains(where: { $0.id == player.id }) else { return }
			partyMembers.append(player)
		case .ally:
			guard partyMembers.count + allyFillPlayers.count < 4, !allyFillPlayers.contains(where: { $0.id == player.id }) else { return }
			allyFillPlayers.append(player)
		case .enemy:
			guard enemyPlayers.count < 5, !enemyPlayers.contains(where: { $0.id == player.id }) else { return }
			enemyPlayers.append(player)
		}
	}

	func populateDefaultSampleLobby() {
		partyMembers = [
			makePreset(name: "Nova", tag: "777", rank: 18, level: 164, agent: .omen, partyGroup: 1, archetype: .hotStreak, team: "TeamOne")
		]
		allyFillPlayers = [
			makePreset(name: "Vortex", tag: "FR1", rank: 17, level: 215, agent: .sova, partyGroup: 0, archetype: .oneTrick, team: "TeamOne"),
			makePreset(name: "Kuro", tag: "EUW", rank: 19, level: 92, agent: .killjoy, partyGroup: 0, archetype: .normal, team: "TeamOne"),
			makePreset(name: "Sora", tag: "104", rank: 16, level: 138, agent: .skye, partyGroup: 0, archetype: .normal, team: "TeamOne")
		]
		enemyPlayers = [
			makePreset(
				name: "GhostPeak", tag: "001", rank: 20, level: 24,
				agent: .reyna, partyGroup: 2, archetype: .smurf, team: "TeamTwo"
			),
			makePreset(
				name: "Mina", tag: "BAE", rank: 18, level: 190,
				agent: .sage, partyGroup: 2, archetype: .hotStreak, team: "TeamTwo"
			),
			makePreset(
				name: "TiltKing", tag: "GG", rank: 15, level: 312,
				agent: .phoenix, partyGroup: 0, archetype: .tiltRisk, team: "TeamTwo"
			),
			makePreset(
				name: "ApexSmoke", tag: "EU", rank: 17, level: 145,
				agent: .brimstone, partyGroup: 3, archetype: .normal, team: "TeamTwo"
			),
			makePreset(
				name: "CypherCam", tag: "404", rank: 18, level: 278,
				agent: .cypher, partyGroup: 3, archetype: .oneTrick, team: "TeamTwo"
			)
		]
	}

	private func makePreset(
		name: String,
		tag: String,
		rank: Int,
		level: Int,
		agent: Agent.ID,
		partyGroup: Int = 0,
		archetype: SimPlayerArchetype = .normal,
		team: String = "TeamOne"
	) -> SimPlayer {
		SimPlayer(
			id: makeSyntheticUUID(),
			gameName: name,
			tagLine: tag,
			isSynthetic: true,
			rankTier: rank,
			accountLevel: level,
			cardID: Self.sampleCards.randomElement()!,
			titleID: Self.sampleTitleID,
			agentID: UUID(uuidString: agent.description),
			isLockedIn: false,
			isReady: true,
			partyGroupIndex: partyGroup,
			archetype: archetype,
			customTeam: team
		)
	}

	static let agentPool: [UUID] = [
		Agent.ID.jett,
		Agent.ID.reyna,
		Agent.ID.omen,
		Agent.ID.sova,
		Agent.ID.killjoy,
		Agent.ID.skye,
		Agent.ID.cypher,
		Agent.ID.raze,
		Agent.ID.viper,
		Agent.ID.sage,
		Agent.ID.brimstone,
		Agent.ID.phoenix,
		Agent.ID.chamber,
		Agent.ID.neon
	].compactMap { UUID(uuidString: $0.description) }

	static let sampleCards: [UUID] = [
		UUID(uuidString: "9fb348bc-41a0-91ad-8a3e-8f8035c45561")!,
		UUID(uuidString: "c89194bd-477f-b540-e6e6-3996cb35c8fa")!,
		UUID(uuidString: "42f6f052-4069-28b4-8b2f-2f891a25b9d5")!
	]

	static let sampleTitleID = UUID(uuidString: "d13e579c-4679-d74d-4226-99b6a57a3c03")!

	private static let randomNames: [(String, String)] = [
		("Zekken", "NA1"), ("Chronicle", "FNC"), ("Derke", "VIT"),
		("Alfajer", "TR"), ("Less", "LOUD"), ("aspas", "LEV"),
		("Boaster", "UK"), ("Jinggg", "PRX"), ("f0rsakeN", "ID"),
		("Shadow", "999"), ("Aether", "EUW"), ("Kitsune", "JP")
	]
}
