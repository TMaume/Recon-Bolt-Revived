import Foundation
import ValorantAPI

enum LiveDebugPayloads {
	private static let isoFormatter: ISO8601DateFormatter = {
		let formatter = ISO8601DateFormatter()
		formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
		return formatter
	}()

	private static let fallbackLocalID = UUID(uuidString: "cccccccc-0000-4000-8000-000000000001")!
	private static let defaultSeasonID = "4539cac3-47ae-90e5-3d01-b3812ca3274e"
	private static let skinTypeID = "e7c63390-eda7-46e0-bb7a-a6abdacd2433"
	private static let chromaTypeID = "3ad1b2b2-acdb-4524-852f-954a76ddae0a"
	private static let buddyTypeID = "dd3bf334-87f3-40bd-b043-682a57a8dc3a"

	static func partyPlayerJSON(snapshot: LiveDebugSimulator.Snapshot, playerID: String) -> [String: Any] {
		var requests: [[String: Any]] = []
		if let inviteParty = snapshot.incomingInvitePartyID {
			let nowStr = isoFormatter.string(from: Date())
			requests.append([
				"ID": "req-\(inviteParty.uuidString.prefix(8))",
				"PartyID": inviteParty.uuidString.lowercased(),
				"RequestedBySubject": snapshot.partyMembers.first?.id.uuidString.lowercased()
					?? LiveDebugSimulator.syntheticPlayerPrefix + "000000000099",
				"Subjects": [playerID],
				"CreatedAt": nowStr,
				"RefreshedAt": nowStr,
				"ExpiresIn": 600
			])
		}
		return [
			"Subject": playerID.lowercased(),
			"CurrentPartyID": snapshot.partyID.uuidString.lowercased(),
			"Requests": requests
		]
	}

	static func partyJSON(snapshot: LiveDebugSimulator.Snapshot, localPlayerID: UUID?) -> [String: Any] {
		let localID = (localPlayerID ?? snapshot.localPlayerID ?? fallbackLocalID).uuidString.lowercased()
		var members: [[String: Any]] = [[
			"Subject": localID,
			"PlayerIdentity": [
				"Subject": localID,
				"PlayerCardID": LiveDebugSimulator.sampleCards[0].uuidString.lowercased(),
				"PlayerTitleID": LiveDebugSimulator.sampleTitleID.uuidString.lowercased(),
				"AccountLevel": 142,
				"Incognito": false
			],
			"IsReady": snapshot.localReady,
			"IsOwner": true,
			"IsModerator": false,
			"Pings": [
				["GamePodID": "aresriot.aws-euc1-prod.eu-gp-frankfurt-1", "Ping": 18],
				["GamePodID": "aresriot.aws-euw2-prod.eu-gp-london-1", "Ping": 26],
				["GamePodID": "aresriot.aws-euw3-prod.eu-gp-paris-1", "Ping": 22]
			]
		]]
		for member in snapshot.partyMembers {
			let uid = member.id.uuidString.lowercased()
			members.append([
				"Subject": uid,
				"PlayerIdentity": identityJSON(for: member),
				"IsReady": member.isReady,
				"IsOwner": false,
				"IsModerator": false,
				"Pings": [
					["GamePodID": "aresriot.aws-euc1-prod.eu-gp-frankfurt-1", "Ping": 24]
				]
			])
		}
		let stateStr: String
		if snapshot.isCustomGame {
			stateStr = "CUSTOM_GAME_SETUP"
		} else if snapshot.phase == .matchmaking {
			stateStr = "MATCHMAKING"
		} else {
			stateStr = "DEFAULT"
		}
		var dict: [String: Any] = [
			"ID": snapshot.partyID.uuidString.lowercased(),
			"MUCName": "sim-muc-\(snapshot.partyID.uuidString.prefix(8))@ares-parties.eu1.pvp.net",
			"ClientVersion": "release-09.10-shipping-10-2948102",
			"Members": members,
			"State": stateStr,
			"Accessibility": snapshot.accessibility == .closed ? "CLOSED" : "OPEN",
			"EligibleQueues": ["competitive", "unrated", "swiftplay", "spikerush", "deathmatch", "hurm", "premier"],
			"QueueEntryTime": isoFormatter.string(from: snapshot.queueEntryTime),
			"MatchmakingData": [
				"QueueID": snapshot.queueID.rawValue,
				"PreferredGamePods": snapshot.preferredServers,
				"SkillDisparityRRPenalty": 0
			],
			"InviteCode": snapshot.inviteCode,
			"Invites": [],
			"Requests": []
		]
		if snapshot.isCustomGame {
			dict["CustomGameData"] = customGameDataJSON(snapshot: snapshot, localID: localID)
		}
		return dict
	}

	private static func customGameDataJSON(snapshot: LiveDebugSimulator.Snapshot, localID: String) -> [String: Any] {
		var teamOne: [[String: String]] = []
		var teamTwo: [[String: String]] = []
		var spectate: [[String: String]] = []
		let assign = { (uid: String, team: String) in
			switch team {
			case "TeamTwo": teamTwo.append(["Subject": uid])
			case "TeamSpectate": spectate.append(["Subject": uid])
			default: teamOne.append(["Subject": uid])
			}
		}
		assign(localID, snapshot.localCustomTeam)
		for member in snapshot.partyMembers {
			assign(member.id.uuidString.lowercased(), member.customTeam)
		}
		return [
			"Settings": [
				"Map": snapshot.mapID.rawValue,
				"Mode": "/Game/GameModes/Bomb/BombGameMode.BombGameMode_C",
				"UseBots": false,
				"GamePod": snapshot.preferredServers.first ?? "aresriot.aws-euc1-prod.eu-gp-frankfurt-1",
				"GameRules": [
					"AllowGameModifiers": "false",
					"IsOvertimeWinByTwo": "true",
					"PlayOutAllRounds": "false",
					"SkipMatchHistory": "false",
					"TournamentMode": "false"
				]
			],
			"Membership": [
				"TeamOne": teamOne,
				"TeamTwo": teamTwo,
				"TeamSpectate": spectate,
				"TeamOneCoaches": [],
				"TeamTwoCoaches": []
			],
			"MaxPartySize": 10,
			"AutobalanceEnabled": false,
			"AutobalanceMinPlayers": 2
		]
	}

	static func customGameConfigsJSON() -> [String: Any] {
		let maps = MapID.knownStandardMaps.map(\.rawValue)
		return [
			"Enabled": true,
			"EnabledMaps": maps,
			"EnabledModes": ["/Game/GameModes/Bomb/BombGameMode.BombGameMode_C"],
			"Queues": [
				[
					"QueueID": "competitive",
					"Enabled": true,
					"Mode": "/Game/GameModes/Bomb/BombGameMode.BombGameMode_C",
					"MapWeights": [:],
					"MapPool": maps
				]
			]
		]
	}

	static func pregameInfoJSON(snapshot: LiveDebugSimulator.Snapshot) -> [String: Any] {
		let localID = (snapshot.localPlayerID ?? fallbackLocalID).uuidString.lowercased()
		var players: [[String: Any]] = [[
			"Subject": localID,
			"CharacterID": snapshot.localAgentID?.uuidString.lowercased() ?? "",
			"CharacterSelectionState": snapshot.localAgentLocked ? "locked" : (snapshot.localAgentID != nil ? "selected" : ""),
			"PregamePlayerState": "joined",
			"PlayerIdentity": [
				"Subject": localID,
				"PlayerCardID": LiveDebugSimulator.sampleCards[0].uuidString.lowercased(),
				"PlayerTitleID": LiveDebugSimulator.sampleTitleID.uuidString.lowercased(),
				"AccountLevel": 142,
				"Incognito": false
			]
		]]
		for member in snapshot.partyMembers + snapshot.allyFillPlayers {
			let uid = member.id.uuidString.lowercased()
			players.append([
				"Subject": uid,
				"CharacterID": member.agentID?.uuidString.lowercased() ?? "",
				"CharacterSelectionState": member.isLockedIn ? "locked" : (member.agentID != nil ? "selected" : ""),
				"PregamePlayerState": "joined",
				"PlayerIdentity": identityJSON(for: member)
			])
		}
		let elapsed = max(0, Date().timeIntervalSince(snapshot.pregameStartedAt))
		let remainingSec = max(5.0, 75.0 - elapsed)
		let remainingNS = Int64(remainingSec * 1_000_000_000)
		return [
			"ID": snapshot.matchID.uuidString.lowercased(),
			"AllyTeam": ["TeamID": "Blue", "Players": players],
			"ObserverSubjects": [],
			"MatchCoaches": [],
			"EnemyTeamSize": max(5, snapshot.enemyPlayers.count),
			"EnemyTeamLockCount": snapshot.enemyPlayers.count,
			"PregameState": "character_select_active",
			"MapID": snapshot.mapID.rawValue,
			"Mode": "/Game/GameModes/Bomb/BombGameMode.BombGameMode_C",
			"QueueID": snapshot.queueID.rawValue,
			"ProvisioningFlowID": snapshot.isCustomGame ? "CustomGame" : "Matchmaking",
			"IsRanked": snapshot.queueID == .competitive ? 1 : 0,
			"PhaseTimeRemainingNS": remainingNS,
			"GamePodID": snapshot.preferredServers.first ?? "aresriot.aws-euc1-prod.eu-gp-frankfurt-1",
			"MUCName": "sim-pregame-\(snapshot.matchID.uuidString.prefix(8))@ares-pregame.eu1.pvp.net"
		]
	}

	static func coreGameInfoJSON(snapshot: LiveDebugSimulator.Snapshot) -> [String: Any] {
		let localID = (snapshot.localPlayerID ?? fallbackLocalID).uuidString.lowercased()
		var players: [[String: Any]] = [[
			"Subject": localID,
			"TeamID": "Blue",
			"CharacterID": snapshot.localAgentID?.uuidString.lowercased() ?? Agent.ID.jett.description,
			"PlayerIdentity": [
				"Subject": localID,
				"PlayerCardID": LiveDebugSimulator.sampleCards[0].uuidString.lowercased(),
				"PlayerTitleID": LiveDebugSimulator.sampleTitleID.uuidString.lowercased(),
				"AccountLevel": 142,
				"Incognito": false
			]
		]]
		for ally in snapshot.partyMembers + snapshot.allyFillPlayers {
			players.append([
				"Subject": ally.id.uuidString.lowercased(),
				"TeamID": "Blue",
				"CharacterID": ally.agentID?.uuidString.lowercased() ?? Agent.ID.omen.description,
				"PlayerIdentity": identityJSON(for: ally)
			])
		}
		if snapshot.mapID != .range {
			for enemy in snapshot.enemyPlayers {
				players.append([
					"Subject": enemy.id.uuidString.lowercased(),
					"TeamID": "Red",
					"CharacterID": enemy.agentID?.uuidString.lowercased() ?? Agent.ID.reyna.description,
					"PlayerIdentity": identityJSON(for: enemy)
				])
			}
		}
		return [
			"MatchID": snapshot.matchID.uuidString.lowercased(),
			"Players": players,
			"State": "IN_PROGRESS",
			"MapID": snapshot.mapID.rawValue,
			"ModeID": "/Game/GameModes/Bomb/BombGameMode.BombGameMode_C",
			"ProvisioningFlow": snapshot.mapID == .range ? "ShootingRange" : (snapshot.isCustomGame ? "CustomGame" : "Matchmaking"),
			"MatchmakingData": [
				"QueueID": snapshot.queueID.rawValue,
				"IsRanked": snapshot.queueID == .competitive
			],
			"IsReconnectable": true,
			"GamePodID": snapshot.preferredServers.first ?? "aresriot.aws-euc1-prod.eu-gp-frankfurt-1",
			"AllMUCName": "sim-all-\(snapshot.matchID.uuidString.prefix(8))@ares-coregame.eu1.pvp.net",
			"TeamMUCName": "sim-team-\(snapshot.matchID.uuidString.prefix(8))@ares-coregame.eu1.pvp.net"
		]
	}

	static func loadoutsJSON(snapshot: LiveDebugSimulator.Snapshot, isPregame: Bool) -> [String: Any] {
		let localID = (snapshot.localPlayerID ?? fallbackLocalID).uuidString.lowercased()
		let fallbackLocalAgent = UUID(uuidString: Agent.ID.jett.description)!
		let fallbackAllyAgent = UUID(uuidString: Agent.ID.omen.description)!
		let fallbackEnemyAgent = UUID(uuidString: Agent.ID.reyna.description)!
		var entries: [[String: Any]] = [
			makeLoadoutEntry(subject: localID, agentID: snapshot.localAgentID ?? fallbackLocalAgent, seed: 0)
		]
		let allies = snapshot.partyMembers + snapshot.allyFillPlayers
		for (idx, player) in allies.enumerated() {
			entries.append(makeLoadoutEntry(
				subject: player.id.uuidString.lowercased(),
				agentID: player.agentID ?? fallbackAllyAgent,
				seed: idx + 1
			))
		}
		if !isPregame {
			for (idx, player) in snapshot.enemyPlayers.enumerated() {
				entries.append(makeLoadoutEntry(
					subject: player.id.uuidString.lowercased(),
					agentID: player.agentID ?? fallbackEnemyAgent,
					seed: idx + 5
				))
			}
		}
		if isPregame {
			return ["Loadouts": entries, "LoadoutsValid": true]
		}
		return ["Loadouts": entries]
	}

	private static func makeLoadoutEntry(subject: String, agentID: UUID, seed: Int) -> [String: Any] {
		let vandalID = Weapon.ID.vandal.description
		let phantomID = Weapon.ID.phantom.description
		let opID = Weapon.ID.operator.description
		let sheriffID = Weapon.ID.sheriff.description
		let vandalSkins = [
			"48283b84-49d0-b97f-70d2-389ea6b30a43", // Prime
			"1e468941-425f-17da-250f-2c917d7f466e", // Reaver
			"b8d19e7a-485a-0338-0923-e58f235b7a98"  // Prelude
		]
		let phantomSkins = [
			"58478f84-456d-408c-b416-7a85d4083e2a", // Oni
			"7b4d31f8-452b-d241-f487-f88f5053e1aa"  // Recon
		]
		let items: [String: Any] = [
			vandalID: makeGunItem(weaponID: vandalID, skinLevelID: vandalSkins[seed % vandalSkins.count]),
			phantomID: makeGunItem(weaponID: phantomID, skinLevelID: phantomSkins[seed % phantomSkins.count]),
			opID: makeGunItem(weaponID: opID, skinLevelID: "6d0217f7-4475-6b69-77d6-0f839482e453"),
			sheriffID: makeGunItem(weaponID: sheriffID, skinLevelID: "37525e84-4c8d-b2d1-a76e-f98d98b13c47")
		]
		return [
			"CharacterID": agentID.uuidString.lowercased(),
			"Loadout": [
				"Subject": subject,
				"Items": items,
				"Sprays": ["SpraySelections": []],
				"Expressions": ["AESSelections": []]
			]
		]
	}

	private static func makeGunItem(weaponID: String, skinLevelID: String) -> [String: Any] {
		[
			"ID": weaponID,
			"Sockets": [
				skinTypeID: ["Item": ["ID": skinLevelID, "TypeID": skinTypeID]]
			]
		]
	}
}

extension LiveDebugPayloads {
	static func careerSummaryJSON(for idStr: String) -> [String: Any] {
		let player = findSimPlayer(idStr: idStr)
		let tier = player?.rankTier ?? 17
		let wins: Int
		let games: Int
		switch player?.archetype ?? .normal {
		case .smurf:
			wins = 19; games = 24
		case .hotStreak:
			wins = 34; games = 54
		case .tiltRisk:
			wins = 18; games = 46
		case .oneTrick:
			wins = 42; games = 80
		case .normal:
			wins = 28; games = 55
		}
		return [
			"Subject": idStr,
			"NewPlayerExperienceFinished": true,
			"IsLeaderboardAnonymized": false,
			"IsActRankBadgeHidden": false,
			"QueueSkills": [
				"competitive": [
					"TotalGamesNeededForRating": 5,
					"TotalGamesNeededForLeaderboard": 50,
					"CurrentSeasonGamesNeededForRating": 0,
					"SeasonalInfoBySeasonID": [
						defaultSeasonID: [
							"SeasonID": defaultSeasonID,
							"NumberOfWins": wins,
							"NumberOfWinsWithPlacements": wins,
							"NumberOfGames": games,
							"Rank": tier,
							"LeaderboardRank": tier >= 24 ? 420 : 0,
							"CompetitiveTier": tier,
							"RankedRating": (wins * 17) % 95,
							"GamesNeededForRating": 0,
							"TotalWinsNeededForRank": 9
						]
					]
				]
			]
		]
	}

	static func matchHistoryJSON(for idStr: String) -> [String: Any] {
		let suffix = String(idStr.suffix(4))
		let baseTime = Int64(Date().timeIntervalSince1970 * 1000)
		var entries: [[String: Any]] = []
		for idx in 0..<5 {
			let matchID = "\(LiveDebugSimulator.syntheticMatchPrefix)\(String(format: "%08x", idx + 10))\(suffix)"
			entries.append([
				"MatchID": matchID,
				"GameStartTime": baseTime - Int64((idx + 1) * 2_400_000),
				"TeamID": "Blue",
				"QueueID": "competitive"
			])
		}
		return [
			"Subject": idStr,
			"BeginIndex": 0,
			"EndIndex": entries.count,
			"Total": entries.count,
			"History": entries
		]
	}

	static func matchDetailsJSON(for matchIDStr: String) -> [String: Any] {
		let suffix = String(matchIDStr.suffix(4))
		let playerID = "\(LiveDebugSimulator.syntheticPlayerPrefix)00000000\(suffix)"
		let simPlayer = findSimPlayer(idStr: playerID)
		let snap = LiveDebugSimulator.currentSnapshot()
		let matchIdx = Int(matchIDStr.dropFirst(LiveDebugSimulator.syntheticMatchPrefix.count).prefix(8), radix: 16) ?? 10
		let arch = simPlayer?.archetype ?? .normal
		let won: Bool
		let kills: Int
		let deaths: Int
		switch arch {
		case .smurf:
			won = true; kills = 29; deaths = 11
		case .hotStreak:
			won = true; kills = 22; deaths = 13
		case .tiltRisk:
			won = false; kills = 9; deaths = 19
		case .oneTrick:
			won = matchIdx.isMultiple(of: 2); kills = 20; deaths = 15
		case .normal:
			won = matchIdx.isMultiple(of: 2); kills = 16; deaths = 15
		}
		let allSim = snap.partyMembers + snap.allyFillPlayers + snap.enemyPlayers
		let partyMates = allSim.filter {
			simPlayer != nil && simPlayer!.partyGroupIndex > 0 && $0.partyGroupIndex == simPlayer!.partyGroupIndex
		}
		let sharedPartyID = simPlayer.map {
			$0.partyGroupIndex > 0
				? "pppppppp-0000-4000-8000-00000000000\($0.partyGroupIndex)"
				: "pppppppp-0000-4000-8000-000000000099"
		} ?? "pppppppp-0000-4000-8000-000000000099"

		var playersJSON: [[String: Any]] = []
		let roster = partyMates.isEmpty ? (simPlayer.map { [$0] } ?? []) : partyMates
		for player in roster {
			playersJSON.append([
				"subject": player.id.uuidString.lowercased(),
				"gameName": player.gameName,
				"tagLine": player.tagLine,
				"platformInfo": ["platformType": "PC", "platformOS": "Windows", "platformOSVersion": "10", "platformChipset": "Unknown"],
				"teamId": "Blue",
				"partyId": sharedPartyID,
				"characterId": player.agentID?.uuidString.lowercased() ?? Agent.ID.jett.description,
				"competitiveTier": player.rankTier,
				"playerCard": player.cardID.uuidString.lowercased(),
				"playerTitle": player.titleID.uuidString.lowercased(),
				"accountLevel": player.accountLevel,
				"stats": [
					"score": kills * 230,
					"roundsPlayed": 21,
					"kills": kills,
					"deaths": deaths,
					"assists": 5,
					"playtimeMillis": 1_850_000
				]
			])
		}
		return [
			"matchInfo": [
				"matchId": matchIDStr,
				"mapId": snap.mapID.rawValue,
				"gameVersion": "release-09.10",
				"gameLengthMillis": 1_850_000,
				"gameStartMillis": Int64(Date().timeIntervalSince1970 * 1000) - 3_600_000,
				"provisioningFlowID": "Matchmaking",
				"isCompleted": true,
				"queueID": "competitive",
				"gameMode": "/Game/GameModes/Bomb/BombGameMode.BombGameMode_C",
				"isRanked": true,
				"seasonId": defaultSeasonID
			],
			"players": playersJSON,
			"teams": [
				["teamId": "Blue", "won": won, "roundsPlayed": 21, "roundsWon": won ? 13 : 8, "numPoints": won ? 13 : 8],
				["teamId": "Red", "won": !won, "roundsPlayed": 21, "roundsWon": won ? 8 : 13, "numPoints": won ? 8 : 13]
			],
			"roundResults": [],
			"kills": []
		]
	}

	private static func findSimPlayer(idStr: String) -> SimPlayer? {
		let snap = LiveDebugSimulator.currentSnapshot()
		let lower = idStr.lowercased()
		return (snap.partyMembers + snap.allyFillPlayers + snap.enemyPlayers)
			.first { $0.id.uuidString.lowercased() == lower }
	}

	private static func identityJSON(for player: SimPlayer) -> [String: Any] {
		[
			"Subject": player.id.uuidString.lowercased(),
			"PlayerCardID": player.cardID.uuidString.lowercased(),
			"PlayerTitleID": player.titleID.uuidString.lowercased(),
			"AccountLevel": player.accountLevel,
			"Incognito": false
		]
	}
}
