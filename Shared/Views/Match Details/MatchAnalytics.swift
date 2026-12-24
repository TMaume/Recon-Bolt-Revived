import ReconBoltWidgetCore
import Foundation
import ValorantAPI

final class MatchAnalytics {
	struct PerformanceBreakdownItem: Identifiable {
		var id: String { title }
		var title: String
		var value: String
		var detail: String
	}
	
	struct HalfStats {
		var roundsWon = 0
		var roundsPlayed = 0
		var kills = 0
		var deaths = 0
		var assists = 0
		var plants = 0
		var defuses = 0
		var firstBloods = 0
		var firstDeaths = 0
	}
	
	struct MatchHighlight: Identifiable, Hashable {
		var id: String { label }
		var label: String
		var isNegative: Bool
	}
	
	struct RoundKillDetail: Identifiable {
		var id: Int
		var victimID: Player.ID
		var victimAgentID: Agent.ID?
		var weaponID: Weapon.ID?
		var fallbackSource: String?
	}
	
	struct RoundOpponentDamage: Identifiable {
		var id: Player.ID { opponentID }
		var opponentID: Player.ID
		var dealt: Int
		var dealtHead: Int
		var dealtBody: Int
		var dealtLegs: Int
		var taken: Int
		var takenHead: Int
		var takenBody: Int
		var takenLegs: Int
		var iKilledThem: Bool
		var theyKilledMe: Bool
		var iAssisted: Bool
	}
	
	struct PlayerRoundEntry: Identifiable {
		var id: Int { roundNumber }
		var roundNumber: Int
		var won: Bool
		var isAttack: Bool
		var acs: Int
		var damage: Int
		var damageTaken: Int = 0
		var kills: Int
		var deaths: Int
		var assists: Int
		var killedAgentIDs: [Agent.ID]
		var weaponID: Weapon.ID?
		var armorID: Armor.ID? = nil
		var loadoutValue: Int
		var spent: Int
		var remaining: Int
		var outcome: String
		var ceremony: String
		var headshots: Int
		var totalHits: Int
		var lobbyAvgACS: Double = 0
		var lobbyAvgDamage: Double = 0
		var lobbyAvgKills: Double = 0
		var opponentTeamID: Team.ID? = nil
		var killedPlayerIDs: [Player.ID] = []
		var killDetails: [RoundKillDetail] = []
		var opponentDamages: [RoundOpponentDamage] = []
	}
	
	struct PlayerMatchAnalytics {
		var playerID: Player.ID
		var kills: Int
		var deaths: Int
		var assists: Int
		var score: Int
		var roundsPlayed: Int
		var acs: Double
		var adr: Double
		var totalDamage: Int
		var kd: Double
		var hsPercent: Double
		var headshots: Int
		var bodyshots: Int
		var legshots: Int
		var kastPercent: Double
		var firstBloods: Int
		var firstDeaths: Int
		var fkPerRound: Double
		var plants: Int
		var defuses: Int
		var trades: Int
		var clutchesWon: Int
		var clutchesLost: Int
		var clutchWonSizes: [Int: Int]
		var multiKills: [Int: Int]
		var abilityCasts: Int
		var performanceScore: Int
		var fightsScore: Int
		var supportScore: Int
		var breakdownItems: [PerformanceBreakdownItem]
		var attackHalf: HalfStats
		var defenseHalf: HalfStats
		var highlights: [MatchHighlight]
		var roundEntries: [PlayerRoundEntry]
		var avgLoadout: Double
		var avgSpent: Double
		var totalSpent: Int
		var damagePer1kCredits: Double
		var weaponsUsed: [WeaponUsageStat]
	}
	
	struct WeaponUsageStat: Identifiable {
		var id: Weapon.ID { weaponID }
		var weaponID: Weapon.ID
		var kills: Int
		var damage: Int
		var headshots: Int
		var roundsUsed: Int
	}
	
	struct SitePreferenceStat: Identifiable {
		var id: String { site }
		var site: String
		var plants: Int
		var wins: Int
		var losses: Int
		var focusedPlayerPlants: Int
		
		var conversionRate: Double {
			plants > 0 ? Double(wins) / Double(plants) : Double(0)
		}
	}
	
	struct OpponentMatchupRow: Identifiable {
		var id: Player.ID { opponent.id }
		var opponent: Player
		var myKills: Int
		var theirKills: Int
		var damageDealt: Int
		var damageTaken: Int
		var headshotsDealt: Int
		var firstBloodsWon: Int
		var firstBloodsLost: Int
		var events: [DuelKillEvent]
	}
	
	struct LobbyComparison {
		var otherCount: Int
		var avgPerformanceScore: Double
		var avgACS: Double
		var avgADR: Double
		var avgHSPercent: Double
		var avgKASTPercent: Double
		var avgKD: Double
		var avgFKPerRound: Double
		var perfRank: Int
		var acsRank: Int
		var adrRank: Int
		var hsRank: Int
		var kastRank: Int
		var kdRank: Int
		var fkRank: Int
		var totalPlayers: Int
	}
	
	struct DuelPairKey: Hashable {
		var allyID: Player.ID
		var enemyID: Player.ID
	}
	
	enum DuelOutcome: String, Hashable {
		case kill
		case death
		case assist
	}
	
	struct DuelKillEvent: Identifiable {
		var id: String
		var roundNumber: Int
		var roundTimeMillis: Int
		var outcome: DuelOutcome
		var killerIsAlly: Bool
		var isFirstBlood: Bool
		var allyWonRound: Bool
		var weaponID: Weapon.ID?
		var allyWeaponID: Weapon.ID?
		var allyWeaponFallbackName: String?
		var enemyWeaponID: Weapon.ID?
		var enemyWeaponFallbackName: String?
		var allyArmorID: Armor.ID?
		var enemyArmorID: Armor.ID?
		var damageDealt: Int
		var dealtHeadshots: Int
		var dealtBodyshots: Int
		var dealtLegshots: Int
		var damageReceived: Int
		var receivedHeadshots: Int
		var receivedBodyshots: Int
		var receivedLegshots: Int
		var rangeMeters: Double?
	}
	
	struct DuelMatchup: Identifiable {
		var id: DuelPairKey { DuelPairKey(allyID: allyPlayer.id, enemyID: enemyPlayer.id) }
		var allyPlayer: Player
		var enemyPlayer: Player
		var allyKills: Int
		var enemyKills: Int
		var allyAssists: Int = 0
		var allyFirstBloods: Int
		var enemyFirstBloods: Int
		var allyDamage: Int
		var enemyDamage: Int
		var allyHeadshots: Int
		var enemyHeadshots: Int
		var events: [DuelKillEvent]
		
		var totalDuels: Int { allyKills + enemyKills }
		var totalEngagements: Int { events.count }
		var duelWinRate: Double {
			let decided = allyKills + enemyKills
			return decided > 0 ? Double(allyKills) / Double(decided) : Double(0)
		}
	}
	
	struct DuelMatrixData {
		var allyPlayers: [Player]
		var enemyPlayers: [Player]
		var cells: [DuelPairKey: DuelMatchup]
		var topRivalry: DuelMatchup?
		var biggestMismatch: DuelMatchup?
		var mostTraded: DuelMatchup?
		var totalDuels: Int
		var allyFirstBloods: Int
		var allyDuelWinRate: Double
	}

	struct TeamDuelRecord: Identifiable {
		var id: Team.ID { opponentTeamID }
		var opponentTeamID: Team.ID
		var arenasFought: Int
		var arenasWon: Int
		var arenasLost: Int
		var teamKills: Int
		var teamDeaths: Int
		var damageDealt: Int
		var damageTaken: Int
	}

	struct MultiTeamDuelSummary {
		var focusedPlayer: Player
		var focusedTeamID: Team.ID
		var totalKills: Int
		var totalDeaths: Int
		var totalAssists: Int
		var totalFirstBloods: Int
		var duelWinRate: Double
		var teamRecords: [TeamDuelRecord]
		var opponentMatchups: [DuelMatchup]
		var topRivalry: DuelMatchup?
		var biggestMismatch: DuelMatchup?
		var mostTraded: DuelMatchup?
	}
	
	enum BuyType: String, CaseIterable, Identifiable {
		case pistol = "Pistol"
		case bonus = "Bonus"
		case eco = "Eco"
		case semiBuy = "Semi-Buy"
		case fullBuy = "Full Buy"
		
		var id: String { rawValue }
		
		var localizedTitle: String {
			switch self {
			case .pistol: return String(localized: "Pistol")
			case .bonus: return String(localized: "Bonus")
			case .eco: return String(localized: "Eco")
			case .semiBuy: return String(localized: "Semi-Buy")
			case .fullBuy: return String(localized: "Full Buy")
			}
		}
	}
	
	struct BuyTypeSummary: Identifiable {
		var id: BuyType { type }
		var type: BuyType
		var wins: Int
		var losses: Int
		var avgLoadout: Int
		var roundResults: [Bool]
		
		var rounds: Int { wins + losses }
		var winRate: Double {
			rounds > 0 ? Double(wins) / Double(rounds) : Double(0)
		}
	}
	
	struct RoundTeamEconomy: Identifiable {
		var id: Int { roundNumber }
		var roundNumber: Int
		var allyLoadout: Int
		var enemyLoadout: Int
		var allyAvgLoadout: Int
		var enemyAvgLoadout: Int
		var allyAvgBank: Int
		var enemyAvgBank: Int
		var allySpent: Int
		var enemySpent: Int
		var allyWon: Bool
		var allyAttacking: Bool
		var outcome: String
		var allyBuyType: BuyType
		var enemyBuyType: BuyType
	}
	
	struct DamageForMoneyRow: Identifiable {
		var id: BuyType { type }
		var type: BuyType
		var playerDmgPer1k: Double
		var lobbyDmgPer1k: Double
	}
	
	struct PlayerEconomyComparison {
		var playerAvgSpend: Double
		var otherAvgSpend: Double
		var playerAvgLoadout: Double
		var otherAvgLoadout: Double
		var playerDmgPer1kSpent: Double
		var otherDmgPer1kSpent: Double
		var playerDiedHolding: Double
		var otherDiedHolding: Double
		var playerBuyTypes: [BuyTypeSummary]
		var damageForMoney: [DamageForMoneyRow]
	}
	
	struct EconomyAnalytics {
		var roundEntries: [RoundTeamEconomy]
		var allyBuyTypes: [BuyTypeSummary]
		var lobbyAvgLoadout: Double
		var lobbyAvgSpent: Double
		var lobbyAvgDmgPer1k: Double
		var disadvantageWon: Int
		var disadvantageTotal: Int
		var advantageLost: Int
		var advantageTotal: Int
		var playerComparisons: [Player.ID: PlayerEconomyComparison]
	}
	
	private struct PrecomputedRound {
		let number: Int
		let winningTeam: Team.ID
		let outcomeRawValue: String
		let ceremony: String
		let plantActor: Player.ID?
		let defusalActor: Player.ID?
		let allKills: [Kill]
		let playerStats: [RoundResult.PlayerStats]
		let statsByPlayer: [Player.ID: RoundResult.PlayerStats]
		let scoreByPlayer: [Player.ID: Int]
		let economyByPlayer: [Player.ID: RoundResult.PlayerEconomy]
		let incomingDamageByReceiver: [Player.ID: [(sender: Player.ID, damage: RoundResult.PlayerStats.Damage)]]
		let lobbyAvgACS: Double
		let lobbyAvgDamage: Double
		let lobbyAvgKills: Double
	}
	
	let details: MatchDetails
	let gauntlet: GauntletMatchAnalytics?
	let tdm: TeamDeathmatchAnalytics?
	let deathmatch: DeathmatchAnalytics?
	let byPlayer: [Player.ID: PlayerMatchAnalytics]
	let matchMVPID: Player.ID?
	let teamMVPByTeam: [Team.ID: Player.ID]
	let serverDisplayName: String?
	let lobbyAvgACS: Double
	let lobbyAvgADR: Double
	let lobbyAvgKills: Double
	
	private let precomputedRounds: [PrecomputedRound]
	private let cacheLock = NSLock()
	private var cachedLobbyComparisons: [Player.ID: LobbyComparison?] = [:]
	private var cachedDuelMatrices: [Team.ID: DuelMatrixData?] = [:]
	private var cachedMultiTeamDuels: [Player.ID: MultiTeamDuelSummary?] = [:]
	private var cachedEconomyAnalytics: [Team.ID: EconomyAnalytics?] = [:]
	private var cachedOpponentMatchups: [Player.ID: [OpponentMatchupRow]] = [:]
	private var cachedAccolades: [Player.ID: [AccoladeMatchItem]] = [:]
	
	init(details: MatchDetails) {
		self.details = details
		let gauntlet = GauntletMatchAnalytics(details: details)
		self.gauntlet = gauntlet
		let tdm = TeamDeathmatchAnalytics(details: details)
		self.tdm = tdm
		let dm = DeathmatchAnalytics(details: details)
		self.deathmatch = dm
		self.serverDisplayName = Self.parseServerName(from: details.matchInfo.gamePodID)
		
		let activePlayers = details.players.filter { $0.teamID != .neutral }
		let teamByPlayer = Dictionary(uniqueKeysWithValues: details.players.map { ($0.id, $0.teamID) })
		let agentByPlayer = Dictionary(uniqueKeysWithValues: details.players.compactMap { p in
			p.agentID.map { (p.id, $0) }
		})
		
		var playersByTeam: [Team.ID: Set<Player.ID>] = [:]
		for p in activePlayers {
			playersByTeam[p.teamID, default: []].insert(p.id)
		}
		var opponentsByTeam: [Team.ID: Set<Player.ID>] = [:]
		for teamID in playersByTeam.keys {
			var opp: Set<Player.ID> = []
			for (otherTeam, members) in playersByTeam where otherTeam != teamID {
				opp.formUnion(members)
			}
			opponentsByTeam[teamID] = opp
		}
		
		let activePlayerIDs = Set(activePlayers.map(\.id))
		let precomputedRounds: [PrecomputedRound] = details.roundResults.map { round in
			let allKills = round.playerStats
				.flatMap(\.kills)
				.sorted { $0.roundTimeMillis < $1.roundTimeMillis }
			let statsByPlayer = Dictionary(
				round.playerStats.map { ($0.subject, $0) },
				uniquingKeysWith: { first, _ in first }
			)
			let scoreByPlayer = Dictionary(
				round.playerScores?.map { ($0.subject, $0.score) } ?? [],
				uniquingKeysWith: { first, _ in first }
			)
			let economyByPlayer = Dictionary(
				(round.playerEconomies ?? []).compactMap { e in e.subject.map { ($0, e) } },
				uniquingKeysWith: { first, _ in first }
			)
			var incomingDamageByReceiver: [Player.ID: [(sender: Player.ID, damage: RoundResult.PlayerStats.Damage)]] = [:]
			var totalACS = 0
			var totalDamage = 0
			var totalKills = 0
			var participantCount = 0
			for ps in round.playerStats where activePlayerIDs.contains(ps.subject) {
				participantCount += 1
				totalACS += ps.combatScore
				totalKills += ps.kills.count
				for d in ps.damageDealt {
					totalDamage += d.damage
					incomingDamageByReceiver[d.receiver, default: []].append((sender: ps.subject, damage: d))
				}
			}
			let denom = max(1, participantCount)
			return PrecomputedRound(
				number: round.number,
				winningTeam: round.winningTeam,
				outcomeRawValue: round.outcome.rawValue,
				ceremony: round.ceremony,
				plantActor: round.plant?.actor,
				defusalActor: round.defusal?.actor,
				allKills: allKills,
				playerStats: round.playerStats,
				statsByPlayer: statsByPlayer,
				scoreByPlayer: scoreByPlayer,
				economyByPlayer: economyByPlayer,
				incomingDamageByReceiver: incomingDamageByReceiver,
				lobbyAvgACS: Double(totalACS) / Double(denom),
				lobbyAvgDamage: Double(totalDamage) / Double(denom),
				lobbyAvgKills: Double(totalKills) / Double(denom)
			)
		}
		self.precomputedRounds = precomputedRounds
		
		// Determine which team starts on Attack during half 1 (defaults to .red per Riot API).
		let roundStruct = details.roundStructure
		let half1Attackers: Team.ID = {
			for r in precomputedRounds {
				if let planter = r.plantActor, let planterTeam = teamByPlayer[planter] {
					let swapped = roundStruct?.areRolesSwapped(inRound: r.number) ?? false
					if swapped {
						return planterTeam == .red ? .blue : .red
					}
					return planterTeam
				}
			}
			return .red
		}()
		
		func isAttackTeam(_ teamID: Team.ID, roundNumber: Int) -> Bool {
			let swapped = roundStruct?.areRolesSwapped(inRound: roundNumber) ?? false
			return swapped ? (teamID != half1Attackers) : (teamID == half1Attackers)
		}
		
		var tempStats: [Player.ID: PlayerMatchAnalytics] = [:]
		var totalLobbyACS: Double = 0
		var totalLobbyADR: Double = 0
		var totalLobbyKills: Double = 0
		var lobbyCount = 0
		
		for player in activePlayers {
			let stats = player.stats
			let roundsPlayed = max(1, stats?.roundsPlayed ?? details.roundResults.count)
			let kills = stats?.kills ?? 0
			let deaths = stats?.deaths ?? 0
			let assists = stats?.assists ?? 0
			let score = stats?.score ?? 0
			let acs = Double(score) / Double(roundsPlayed)
			let kd = deaths > 0 ? Double(kills) / Double(deaths) : Double(kills)
			
			let teammates = playersByTeam[player.teamID] ?? []
			let opponents = opponentsByTeam[player.teamID] ?? []
			
			var headshots = 0
			var bodyshots = 0
			var legshots = 0
			var totalDamage = 0
			var firstBloods = 0
			var firstDeaths = 0
			var plants = 0
			var defuses = 0
			var trades = 0
			var kastRounds = 0
			var clutchesWon = 0
			var clutchesLost = 0
			var clutchWonSizes: [Int: Int] = [:]
			var clutchLostSizes: [Int: Int] = [:]
			var multiKills: [Int: Int] = [:]
			var atkHalf = HalfStats()
			var defHalf = HalfStats()
			var roundEntries: [PlayerRoundEntry] = []
			roundEntries.reserveCapacity(precomputedRounds.count)
			var totalLoadout = 0
			var totalSpent = 0
			var economyRoundCount = 0
			var killsByWeapon: [Weapon.ID: Int] = [:]
			var damageByWeapon: [Weapon.ID: Int] = [:]
			var headshotsByWeapon: [Weapon.ID: Int] = [:]
			var roundsUsedByWeapon: [Weapon.ID: Int] = [:]
			var participatedRounds = 0
			
			for round in precomputedRounds {
				let arena = gauntlet?.roundSummary(for: round.number)?.arena(for: player.teamID)
				if gauntlet != nil && arena == nil {
					continue
				}
				participatedRounds += 1
				let won = arena.map { $0.winningTeamID == player.teamID } ?? (round.winningTeam == player.teamID)
				let isAtk = isAttackTeam(player.teamID, roundNumber: round.number)
				
				if isAtk {
					atkHalf.roundsPlayed += 1
					if won { atkHalf.roundsWon += 1 }
				} else {
					defHalf.roundsPlayed += 1
					if won { defHalf.roundsWon += 1 }
				}
				
				let allKills: [Kill]
				let roundOpponents: Set<Player.ID>
				let roundOpponentTeamID: Team.ID?
				if let arena {
					let arenaTeamSet = Set(arena.teamIDs)
					allKills = round.allKills.filter {
						arenaTeamSet.contains(teamByPlayer[$0.victim] ?? .neutral)
							|| ($0.killer.flatMap { teamByPlayer[$0] }.map { arenaTeamSet.contains($0) } ?? false)
					}
					roundOpponents = Set(
						arena.teamIDs
							.filter { $0 != player.teamID }
							.flatMap { playersByTeam[$0] ?? [] }
					)
					roundOpponentTeamID = arena.teamIDs.first { $0 != player.teamID }
				} else {
					allKills = round.allKills
					roundOpponents = opponents
					roundOpponentTeamID = nil
				}
				
				if let firstKill = allKills.first {
					if firstKill.killer == player.id {
						firstBloods += 1
						if isAtk { atkHalf.firstBloods += 1 } else { defHalf.firstBloods += 1 }
					}
					if firstKill.victim == player.id {
						firstDeaths += 1
						if isAtk { atkHalf.firstDeaths += 1 } else { defHalf.firstDeaths += 1 }
					}
				}
				
				let didPlant = round.plantActor == player.id
				let didDefuse = round.defusalActor == player.id
				if didPlant {
					plants += 1
					atkHalf.plants += 1
				}
				if didDefuse {
					defuses += 1
					defHalf.defuses += 1
				}
				
				// Kills, deaths, assists, killed enemy agents in this round
				var roundKills = 0
				var killedAgents: [Agent.ID] = []
				var killedPlayerIDs: [Player.ID] = []
				var killDetails: [RoundKillDetail] = []
				var assistedVictims: Set<Player.ID> = []
				var roundAssists = 0
				var diedTime: Int?
				var killerOfPlayer: Player.ID?
				var weaponKillsInRound: [Weapon.ID: Int] = [:]
				
				for k in allKills {
					if k.killer == player.id && teamByPlayer[k.victim] != player.teamID {
						roundKills += 1
						killedPlayerIDs.append(k.victim)
						let victimAgent = agentByPlayer[k.victim]
						if let victimAgent {
							killedAgents.append(victimAgent)
						}
						var killWeaponID: Weapon.ID? = nil
						var fallbackSource: String? = nil
						if k.finishingDamage.type == .weapon,
						let uuid = UUID(uuidString: k.finishingDamage.source),
						let wid = Weapon.ID(uuid.uuidString.lowercased()) {
							killWeaponID = wid
							weaponKillsInRound[wid, default: 0] += 1
							killsByWeapon[wid, default: 0] += 1
						} else if k.finishingDamage.type == .melee {
							killWeaponID = Weapon.ID.melee
							weaponKillsInRound[Weapon.ID.melee, default: 0] += 1
							killsByWeapon[Weapon.ID.melee, default: 0] += 1
						} else if !k.finishingDamage.source.isEmpty {
							fallbackSource = k.finishingDamage.source
						}
						killDetails.append(RoundKillDetail(
							id: killDetails.count,
							victimID: k.victim,
							victimAgentID: victimAgent,
							weaponID: killWeaponID,
							fallbackSource: fallbackSource
						))
					}
					if k.assistants.contains(player.id) {
						roundAssists += 1
						assistedVictims.insert(k.victim)
					}
					if k.victim == player.id && diedTime == nil {
						diedTime = k.roundTimeMillis
						killerOfPlayer = k.killer
					}
				}
				let roundDeaths = diedTime != nil ? 1 : 0
				if roundKills >= 2 {
					let bucket = min(5, roundKills)
					multiKills[bucket, default: 0] += 1
				}
				
				if isAtk {
					atkHalf.kills += roundKills
					atkHalf.deaths += roundDeaths
					atkHalf.assists += roundAssists
				} else {
					defHalf.kills += roundKills
					defHalf.deaths += roundDeaths
					defHalf.assists += roundAssists
				}
				
				// Offensive trades & KAST check
				var lastVictimKillByEnemy: [Player.ID: Int] = [:]
				var wasTraded = false
				for k in allKills {
					guard let killer = k.killer else { continue }
					if let killerTeam = teamByPlayer[killer], killerTeam == player.teamID,
					   let tEnemyKill = lastVictimKillByEnemy[k.victim],
					   k.roundTimeMillis - tEnemyKill <= 5000,
					   killer == player.id {
						trades += 1
					}
					if let vTeam = teamByPlayer[k.victim], vTeam == player.teamID {
						lastVictimKillByEnemy[killer] = k.roundTimeMillis
					}
					if let diedTime, let killerOfPlayer,
					   k.victim == killerOfPlayer,
					   let avengerTeam = teamByPlayer[killer],
					   avengerTeam == player.teamID,
					   k.roundTimeMillis >= diedTime,
					   k.roundTimeMillis - diedTime <= 5000 {
						wasTraded = true
					}
				}
				
				if roundKills > 0 || roundAssists > 0 || diedTime == nil || wasTraded {
					kastRounds += 1
				}
				
				// Clutch detection: walk kills in chronological order to check if player ended up last alive on their team vs enemies.
				if teammates.count > 1 && !roundOpponents.isEmpty {
					var aliveAllies = teammates
					var aliveEnemies = roundOpponents
					var maxClutchOpponents = 0
					for k in allKills {
						aliveAllies.remove(k.victim)
						aliveEnemies.remove(k.victim)
						if aliveAllies.count == 1 && aliveAllies.contains(player.id) && !aliveEnemies.isEmpty {
							maxClutchOpponents = max(maxClutchOpponents, aliveEnemies.count)
						}
					}
					if maxClutchOpponents >= 1 {
						if won {
							clutchesWon += 1
							clutchWonSizes[maxClutchOpponents, default: 0] += 1
						} else if diedTime != nil || !won {
							clutchesLost += 1
							clutchLostSizes[maxClutchOpponents, default: 0] += 1
						}
					}
				}
				
				// Damage & hits in this round
				let myRoundStats = round.statsByPlayer[player.id]
				var rDmg = 0
				var rHS = 0
				var rHits = 0
				var opponentAccum: [Player.ID: (
					dealt: Int, dealtH: Int, dealtB: Int, dealtL: Int,
					taken: Int, takenH: Int, takenB: Int, takenL: Int
				)] = [:]
				if let myRoundStats {
					for d in myRoundStats.damageDealt {
						rDmg += d.damage
						rHS += d.headshots
						rHits += d.headshots + d.bodyshots + d.legshots
						headshots += d.headshots
						bodyshots += d.bodyshots
						legshots += d.legshots
						if d.receiver != player.id {
							var entry = opponentAccum[d.receiver] ?? (0, 0, 0, 0, 0, 0, 0, 0)
							entry.dealt += d.damage
							entry.dealtH += d.headshots
							entry.dealtB += d.bodyshots
							entry.dealtL += d.legshots
							opponentAccum[d.receiver] = entry
						}
					}
				}
				var rDmgTaken = 0
				for incoming in round.incomingDamageByReceiver[player.id] ?? [] where incoming.sender != player.id {
					rDmgTaken += incoming.damage.damage
					var entry = opponentAccum[incoming.sender] ?? (0, 0, 0, 0, 0, 0, 0, 0)
					entry.taken += incoming.damage.damage
					entry.takenH += incoming.damage.headshots
					entry.takenB += incoming.damage.bodyshots
					entry.takenL += incoming.damage.legshots
					opponentAccum[incoming.sender] = entry
				}
				let killedSet = Set(killedPlayerIDs)
				if let killerOfPlayer, killerOfPlayer != player.id, opponentAccum[killerOfPlayer] == nil {
					opponentAccum[killerOfPlayer] = (0, 0, 0, 0, 0, 0, 0, 0)
				}
				let opponentDamages: [RoundOpponentDamage] = opponentAccum.map { oppID, acc in
					RoundOpponentDamage(
						opponentID: oppID,
						dealt: acc.dealt,
						dealtHead: acc.dealtH,
						dealtBody: acc.dealtB,
						dealtLegs: acc.dealtL,
						taken: acc.taken,
						takenHead: acc.takenH,
						takenBody: acc.takenB,
						takenLegs: acc.takenL,
						iKilledThem: killedSet.contains(oppID),
						theyKilledMe: killerOfPlayer == oppID,
						iAssisted: assistedVictims.contains(oppID)
					)
				}
				.sorted { lhs, rhs in
					let lPriority = (lhs.iKilledThem || lhs.theyKilledMe) ? 1 : 0
					let rPriority = (rhs.iKilledThem || rhs.theyKilledMe) ? 1 : 0
					if lPriority != rPriority { return lPriority > rPriority }
					return (lhs.dealt + lhs.taken) > (rhs.dealt + rhs.taken)
				}
				totalDamage += rDmg
				
				let rScore = myRoundStats?.combatScore
					?? round.scoreByPlayer[player.id]
					?? 0
				let econ = myRoundStats?.economy
					?? round.economyByPlayer[player.id]
				let loadoutVal = econ?.loadoutValue ?? 0
				let spentVal = econ?.spent ?? 0
				let remainingVal = econ?.remaining ?? 0
				if econ != nil {
					totalLoadout += loadoutVal
					totalSpent += spentVal
					economyRoundCount += 1
				}
				
				let totalWK = weaponKillsInRound.values.reduce(0, +)
				if totalWK > 0 {
					var allocatedDmg = 0
					var allocatedHS = 0
					let sortedWK = weaponKillsInRound.sorted { $0.value > $1.value }
					for (idx, item) in sortedWK.enumerated() {
						roundsUsedByWeapon[item.key, default: 0] += 1
						if idx == sortedWK.count - 1 {
							damageByWeapon[item.key, default: 0] += max(0, rDmg - allocatedDmg)
							headshotsByWeapon[item.key, default: 0] += max(0, rHS - allocatedHS)
						} else {
							let shareD = Int((Double(rDmg) * Double(item.value) / Double(totalWK)).rounded())
							let shareH = Int((Double(rHS) * Double(item.value) / Double(totalWK)).rounded())
							allocatedDmg += shareD
							allocatedHS += shareH
							damageByWeapon[item.key, default: 0] += shareD
							headshotsByWeapon[item.key, default: 0] += shareH
						}
					}
				} else if let heldWeapon = econ?.weapon {
					roundsUsedByWeapon[heldWeapon, default: 0] += 1
					if rDmg > 0 {
						damageByWeapon[heldWeapon, default: 0] += rDmg
						headshotsByWeapon[heldWeapon, default: 0] += rHS
					}
				}
				
				roundEntries.append(PlayerRoundEntry(
					roundNumber: round.number,
					won: won,
					isAttack: isAtk,
					acs: rScore,
					damage: rDmg,
					damageTaken: rDmgTaken,
					kills: roundKills,
					deaths: roundDeaths,
					assists: roundAssists,
					killedAgentIDs: killedAgents,
					weaponID: econ?.weapon,
					armorID: econ?.armor,
					loadoutValue: loadoutVal,
					spent: spentVal,
					remaining: remainingVal,
					outcome: round.outcomeRawValue,
					ceremony: round.ceremony,
					headshots: rHS,
					totalHits: rHits,
					lobbyAvgACS: round.lobbyAvgACS,
					lobbyAvgDamage: round.lobbyAvgDamage,
					lobbyAvgKills: round.lobbyAvgKills,
					opponentTeamID: roundOpponentTeamID,
					killedPlayerIDs: killedPlayerIDs,
					killDetails: killDetails,
					opponentDamages: opponentDamages
				))
			}
			
			// Deathmatch / non-round modes have empty roundResults: fall back to roundDamage
			if details.roundResults.isEmpty, let dmgArr = player.damageDealtByRound {
				totalDamage = dmgArr.reduce(0) { $0 + $1.damage }
			}
			
			let effectiveRoundsForADR = (gauntlet != nil && participatedRounds > 0) ? participatedRounds : roundsPlayed
			let adr = Double(totalDamage) / Double(effectiveRoundsForADR)
			let totalHits = headshots + bodyshots + legshots
			let hsPercent = totalHits > 0 ? (Double(headshots) * Double(100) / Double(totalHits)) : Double(0)
			let evaluatedRounds = gauntlet != nil ? max(1, participatedRounds) : max(1, details.roundResults.count)
			let effectiveKastPercent: Double = (details.roundResults.isEmpty || tdm != nil || dm != nil)
				? Double(0)
				: (Double(kastRounds) * Double(100) / Double(evaluatedRounds))
			let fkPerRound = (tdm != nil || dm != nil) ? Double(0) : (Double(firstBloods) / Double(effectiveRoundsForADR))
			
			let abilityCasts = stats?.abilityCasts?.totalCasts ?? 0
			let tdmSummary = tdm?.summary(for: player.id)
			let dmSummary = dm?.summary(for: player.id)
			let effectiveMultiKills = tdmSummary?.rapidMultiKills ?? dmSummary?.rapidMultiKills ?? multiKills
			let isDeathmatchLike = (tdm != nil || dm != nil)
			let effectivePlants = isDeathmatchLike ? 0 : plants
			let effectiveDefuses = isDeathmatchLike ? 0 : defuses
			let effectiveClutchesWon = isDeathmatchLike ? 0 : clutchesWon
			let effectiveClutchesLost = isDeathmatchLike ? 0 : clutchesLost
			let effectiveFirstBloods = isDeathmatchLike ? 0 : firstBloods
			let effectiveFirstDeaths = isDeathmatchLike ? 0 : firstDeaths
			
			let fightsScore: Int
			let supportScore: Int
			let performanceScore: Int
			let breakdownItems: [PerformanceBreakdownItem]
			var highlights: [MatchHighlight] = []
			
			if let dm, let dmSummary {
				let mins = max(Double(1.0), dm.durationMinutes)
				let multiBonus = Double(
					dmSummary.rapidMultiKills[2, default: 0] * 6
					+ dmSummary.rapidMultiKills[3, default: 0] * 16
					+ dmSummary.rapidMultiKills[4, default: 0] * 28
					+ dmSummary.rapidMultiKills[5, default: 0] * 40
				) / mins
				let streakBonus = Double(max(0, dmSummary.bestKillStreak - 2)) * Double(7.5)
				let killProgress = Double(dmSummary.kills) / Double(max(1, dm.targetKills))
				let fightsRaw = Double(45)
					+ (dmSummary.killsPerMinute / Double(4.0)) * Double(115)
					+ min(Double(3.0), kd) * Double(55)
					+ killProgress * Double(85)
					+ streakBonus
					+ multiBonus
				fightsScore = min(500, max(0, Int(fightsRaw.rounded())))
				
				let placementFraction = dmSummary.totalPlayers > 1
					? Double(dmSummary.totalPlayers - dmSummary.placement) / Double(dmSummary.totalPlayers - 1)
					: Double(1)
				let supportRaw = Double(70)
					+ placementFraction * Double(180)
					+ min(Double(2.5), kd) * Double(60)
					+ (Double(assists) / mins) * Double(90)
				supportScore = min(500, max(0, Int(supportRaw.rounded())))
				performanceScore = min(500, max(0, Int((Double(fightsScore) * Double(0.80) + Double(supportScore) * Double(0.20)).rounded())))
				
				var dmItems: [PerformanceBreakdownItem] = [
					PerformanceBreakdownItem(
						title: String(localized: "Placement"),
						value: PlacementFormatter.ordinal(dmSummary.placement),
						detail: String(localized: "\(dmSummary.kills) / \(dm.targetKills) kills")
					),
					PerformanceBreakdownItem(
						title: String(localized: "Kill / Death Ratio"),
						value: String(format: "%.2f", kd),
						detail: String(localized: "\(kills) / \(deaths) · \(assists)A")
					),
					PerformanceBreakdownItem(
						title: String(localized: "Kills / Minute"),
						value: String(format: "%.2f", dmSummary.killsPerMinute),
						detail: String(localized: "\(DeathmatchAnalytics.formatDuration(TimeInterval(dm.durationMillis) / Double(1000))) match")
					),
					PerformanceBreakdownItem(
						title: String(localized: "Best Kill Streak"),
						value: "\(dmSummary.bestKillStreak)",
						detail: dmSummary.avgSecondsBetweenKills.map { String(localized: "\(String(format: "%.1f", $0))s avg pace") } ?? String(localized: "Peak spree")
					),
					PerformanceBreakdownItem(
						title: String(localized: "Match Score"),
						value: "\(dmSummary.score)",
						detail: String(localized: "Total combat score")
					),
				]
				if let avgRange = dmSummary.avgKillRangeMeters {
					let longestStr = dmSummary.longestKillRangeMeters.map { String(localized: "Max \(String(format: "%.0f", $0))m") } ?? String(localized: "Kill distance")
					dmItems.append(PerformanceBreakdownItem(
						title: String(localized: "Avg Kill Range"),
						value: String(format: "%.1fm", avgRange),
						detail: longestStr
					))
				}
				breakdownItems = dmItems
				
				if dmSummary.placement == 1 {
					highlights.append(.init(label: String(localized: "WINNER"), isNegative: false))
				} else if dmSummary.placement <= 3 {
					highlights.append(.init(label: String(localized: "TOP \(dmSummary.placement)"), isNegative: false))
				}
				if dmSummary.bestKillStreak >= 5 {
					highlights.append(.init(label: String(localized: "STREAK ×\(dmSummary.bestKillStreak)"), isNegative: false))
				}
				if let k2 = dmSummary.rapidMultiKills[2], k2 > 0 { highlights.append(.init(label: k2 > 1 ? String(localized: "DOUBLE ×\(k2)") : String(localized: "DOUBLE"), isNegative: false)) }
				if let k3 = dmSummary.rapidMultiKills[3], k3 > 0 { highlights.append(.init(label: k3 > 1 ? String(localized: "TRIPLE ×\(k3)") : String(localized: "TRIPLE"), isNegative: false)) }
				if let k4 = dmSummary.rapidMultiKills[4], k4 > 0 { highlights.append(.init(label: k4 > 1 ? String(localized: "QUAD ×\(k4)") : String(localized: "QUAD"), isNegative: false)) }
				if let k5 = dmSummary.rapidMultiKills[5], k5 > 0 { highlights.append(.init(label: k5 > 1 ? String(localized: "PENTA ×\(k5)") : String(localized: "PENTA"), isNegative: false)) }
				if dmSummary.killsPerMinute >= Double(4.0) {
					highlights.append(.init(label: String(localized: "HIGH PACE"), isNegative: false))
				}
				if dmSummary.kills >= dm.targetKills {
					highlights.append(.init(label: String(localized: "\(dmSummary.kills) KILLS"), isNegative: false))
				}
				if dmSummary.isOpeningKill {
					highlights.append(.init(label: String(localized: "OPENING KILL"), isNegative: false))
				}
			} else if let tdm, let tdmSummary {
				let mins = max(Double(1.0), tdm.durationMinutes)
				let multiBonus = Double(
					tdmSummary.rapidMultiKills[2, default: 0] * 8
					+ tdmSummary.rapidMultiKills[3, default: 0] * 18
					+ tdmSummary.rapidMultiKills[4, default: 0] * 30
					+ tdmSummary.rapidMultiKills[5, default: 0] * 42
				) / mins
				let streakBonus = Double(max(0, tdmSummary.bestKillStreak - 2)) * Double(9.0)
				let fightsRaw = Double(55)
					+ (tdmSummary.killsPerMinute / Double(2.2)) * Double(120)
					+ min(Double(3.0), kd) * Double(48)
					+ (tdmSummary.damagePerMinute / Double(380)) * Double(55)
					+ streakBonus
					+ multiBonus
				fightsScore = min(500, max(0, Int(fightsRaw.rounded())))
				
				let supportRaw = Double(75)
					+ (Double(assists) / mins) * Double(140)
					+ (Double(trades) / mins) * Double(160)
					+ (tdmSummary.killSharePercent / Double(22)) * Double(45)
				supportScore = min(500, max(0, Int(supportRaw.rounded())))
				performanceScore = min(500, max(0, Int((Double(fightsScore) * Double(0.75) + Double(supportScore) * Double(0.25)).rounded())))
				
				breakdownItems = [
					PerformanceBreakdownItem(title: String(localized: "Match Score"), value: "\(tdmSummary.score)", detail: String(localized: "Total combat score")),
					PerformanceBreakdownItem(title: String(localized: "Kill / Death Ratio"), value: String(format: "%.2f", kd), detail: "\(kills) / \(deaths)"),
					PerformanceBreakdownItem(title: String(localized: "Kills / Minute"), value: String(format: "%.2f", tdmSummary.killsPerMinute), detail: String(localized: "\(TeamDeathmatchAnalytics.formatDuration(TimeInterval(tdm.durationMillis) / Double(1000))) match")),
					PerformanceBreakdownItem(title: String(localized: "Damage / Minute"), value: "\(Int(tdmSummary.damagePerMinute.rounded()))", detail: String(localized: "\(tdmSummary.totalDamage) total damage")),
					PerformanceBreakdownItem(title: String(localized: "Best Kill Streak"), value: "\(tdmSummary.bestKillStreak)", detail: String(localized: "\(trades) trades · \(assists) assists")),
					PerformanceBreakdownItem(title: String(localized: "Headshot Rate"), value: String(format: "%.0f%%", hsPercent), detail: headshots == 1 ? String(localized: "1 headshot") : String(localized: "\(headshots) headshots")),
				]
				
				if tdmSummary.bestKillStreak >= 4 {
					highlights.append(.init(label: String(localized: "STREAK ×\(tdmSummary.bestKillStreak)"), isNegative: false))
				}
				if let k2 = tdmSummary.rapidMultiKills[2], k2 > 0 { highlights.append(.init(label: k2 > 1 ? String(localized: "DOUBLE ×\(k2)") : String(localized: "DOUBLE"), isNegative: false)) }
				if let k3 = tdmSummary.rapidMultiKills[3], k3 > 0 { highlights.append(.init(label: k3 > 1 ? String(localized: "TRIPLE ×\(k3)") : String(localized: "TRIPLE"), isNegative: false)) }
				if let k4 = tdmSummary.rapidMultiKills[4], k4 > 0 { highlights.append(.init(label: k4 > 1 ? String(localized: "QUAD ×\(k4)") : String(localized: "QUAD"), isNegative: false)) }
				if let k5 = tdmSummary.rapidMultiKills[5], k5 > 0 { highlights.append(.init(label: k5 > 1 ? String(localized: "PENTA ×\(k5)") : String(localized: "PENTA"), isNegative: false)) }
				if hsPercent >= 30 && totalHits >= 10 {
					highlights.append(.init(label: String(localized: "HIGH HS%"), isNegative: false))
				}
				if tdmSummary.killsPerMinute >= 3.0 {
					highlights.append(.init(label: String(localized: "HIGH PACE"), isNegative: false))
				}
				if kills >= 25 {
					highlights.append(.init(label: String(localized: "\(kills) KILLS"), isNegative: false))
				}
				if tdmSummary.isOpeningKill {
					highlights.append(.init(label: String(localized: "OPENING KILL"), isNegative: false))
				}
			} else {
				// Calibrated 0...500 Fights & Support scores (250 = lobby average, 330+ = strong, 420+ = Masterful)
				let rp = Double(roundsPlayed)
				let multiKillBonus = Double(multiKills[2, default: 0] * 10 + multiKills[3, default: 0] * 22 + multiKills[4, default: 0] * 38 + multiKills[5, default: 0] * 55) / rp
				let clutchBonus = Double(clutchesWon) / rp * Double(140)
				let fightsRaw = Double(70)
					+ (acs / Double(210)) * Double(110)
					+ min(Double(3.0), kd) * Double(52)
					+ (adr / Double(135)) * Double(60)
					+ fkPerRound * Double(140)
					+ multiKillBonus * Double(1.4)
					+ clutchBonus
				fightsScore = min(500, max(0, Int(fightsRaw.rounded())))
				
				let assistsPerRound = Double(assists) / rp
				let tradesPerRound = Double(trades) / rp
				let objPerRound = Double(plants + defuses) / rp
				let fdRate = Double(firstDeaths) / rp
				let supportRaw = Double(45)
					+ (effectiveKastPercent / Double(100)) * Double(175)
					+ assistsPerRound * Double(180)
					+ tradesPerRound * Double(220)
					+ objPerRound * Double(160)
					- fdRate * Double(110)
				supportScore = min(500, max(0, Int(supportRaw.rounded())))
				
				let perfRaw = Double(fightsScore) * Double(0.70) + Double(supportScore) * Double(0.30)
				performanceScore = min(500, max(0, Int(perfRaw.rounded())))
				
				breakdownItems = [
					PerformanceBreakdownItem(title: String(localized: "Combat Score (ACS)"), value: "\(Int(acs.rounded()))", detail: String(localized: "Primary fight impact")),
					PerformanceBreakdownItem(title: String(localized: "Kill / Death Ratio"), value: String(format: "%.2f", kd), detail: "\(kills) / \(deaths)"),
					PerformanceBreakdownItem(title: String(localized: "Damage / Round"), value: "\(Int(adr.rounded()))", detail: roundsPlayed == 1 ? String(localized: "ADR across 1 round") : String(localized: "ADR across \(roundsPlayed) rounds")),
					PerformanceBreakdownItem(title: String(localized: "KAST %"), value: String(format: "%.0f%%", effectiveKastPercent), detail: String(localized: "Kills, Assists, Survived, Traded")),
					PerformanceBreakdownItem(title: String(localized: "First Bloods / Deaths"), value: "\(firstBloods) / \(firstDeaths)", detail: String(localized: "\(String(format: "%.2f", fkPerRound)) FK/round")),
					PerformanceBreakdownItem(title: String(localized: "Clutches & Multi-Kills"), value: "\(clutchesWon) / \(multiKills.values.reduce(0, +))", detail: trades == 1 ? String(localized: "1 trade") : String(localized: "\(trades) trades")),
				]
				
				if let k2 = multiKills[2], k2 > 0 { highlights.append(.init(label: k2 > 1 ? String(localized: "2K ×\(k2)") : String(localized: "2K"), isNegative: false)) }
				if let k3 = multiKills[3], k3 > 0 { highlights.append(.init(label: k3 > 1 ? String(localized: "3K ×\(k3)") : String(localized: "3K"), isNegative: false)) }
				if let k4 = multiKills[4], k4 > 0 { highlights.append(.init(label: k4 > 1 ? String(localized: "4K ×\(k4)") : String(localized: "4K"), isNegative: false)) }
				if let k5 = multiKills[5], k5 > 0 { highlights.append(.init(label: k5 > 1 ? String(localized: "ACE ×\(k5)") : String(localized: "ACE"), isNegative: false)) }
				for enemiesCount in clutchWonSizes.keys.sorted() {
					let c = clutchWonSizes[enemiesCount, default: 0]
					let base = String(localized: "1V\(enemiesCount) CLUTCH")
					highlights.append(.init(label: c > 1 ? String(localized: "\(base) ×\(c)") : base, isNegative: false))
				}
				if effectiveKastPercent >= 80 && !details.roundResults.isEmpty {
					highlights.append(.init(label: String(localized: "HIGH KAST"), isNegative: false))
				}
				if hsPercent >= 30 && totalHits >= 10 {
					highlights.append(.init(label: String(localized: "HIGH HS%"), isNegative: false))
				}
				if firstBloods >= 3 {
					highlights.append(.init(label: String(localized: "FIRST BLOODS ×\(firstBloods)"), isNegative: false))
				}
				for enemiesCount in clutchLostSizes.keys.sorted() {
					guard enemiesCount >= 2 else { continue }
					let c = clutchLostSizes[enemiesCount, default: 0]
					let base = String(localized: "1V\(enemiesCount) LOST")
					highlights.append(.init(label: c > 1 ? String(localized: "\(base) ×\(c)") : base, isNegative: true))
				}
			}
			
			let avgLoadout = economyRoundCount > 0 ? Double(totalLoadout) / Double(economyRoundCount) : Double(0)
			let avgSpent = economyRoundCount > 0 ? Double(totalSpent) / Double(economyRoundCount) : Double(0)
			let dmgPer1k = totalSpent > 0 ? (Double(totalDamage) * Double(1000) / Double(totalSpent)) : Double(0)
			
			let allWeapons = Set(killsByWeapon.keys).union(damageByWeapon.keys)
			var weaponsUsed: [WeaponUsageStat] = allWeapons.compactMap { wid in
				let kCount = killsByWeapon[wid, default: 0]
				let dCount = damageByWeapon[wid, default: 0]
				guard kCount > 0 || dCount > 0 else { return nil }
				return WeaponUsageStat(
					weaponID: wid,
					kills: kCount,
					damage: dCount,
					headshots: headshotsByWeapon[wid, default: 0],
					roundsUsed: roundsUsedByWeapon[wid, default: 0]
				)
			}
			.sorted { lhs, rhs in
				if lhs.kills != rhs.kills { return lhs.kills > rhs.kills }
				if lhs.damage != rhs.damage { return lhs.damage > rhs.damage }
				return lhs.roundsUsed > rhs.roundsUsed
			}
			if weaponsUsed.isEmpty, let dmSummary {
				weaponsUsed = dmSummary.weapons.map {
					WeaponUsageStat(weaponID: $0.weaponID, kills: $0.kills, damage: 0, headshots: 0, roundsUsed: 1)
				}
			}
			
			tempStats[player.id] = PlayerMatchAnalytics(
				playerID: player.id,
				kills: kills,
				deaths: deaths,
				assists: assists,
				score: score,
				roundsPlayed: roundsPlayed,
				acs: acs,
				adr: adr,
				totalDamage: totalDamage,
				kd: kd,
				hsPercent: hsPercent,
				headshots: headshots,
				bodyshots: bodyshots,
				legshots: legshots,
				kastPercent: effectiveKastPercent,
				firstBloods: effectiveFirstBloods,
				firstDeaths: effectiveFirstDeaths,
				fkPerRound: fkPerRound,
				plants: effectivePlants,
				defuses: effectiveDefuses,
				trades: trades,
				clutchesWon: effectiveClutchesWon,
				clutchesLost: effectiveClutchesLost,
				clutchWonSizes: isDeathmatchLike ? [:] : clutchWonSizes,
				multiKills: effectiveMultiKills,
				abilityCasts: abilityCasts,
				performanceScore: performanceScore,
				fightsScore: fightsScore,
				supportScore: supportScore,
				breakdownItems: breakdownItems,
				attackHalf: atkHalf,
				defenseHalf: defHalf,
				highlights: highlights,
				roundEntries: roundEntries,
				avgLoadout: avgLoadout,
				avgSpent: avgSpent,
				totalSpent: totalSpent,
				damagePer1kCredits: dmgPer1k,
				weaponsUsed: weaponsUsed
			)
			
			totalLobbyACS += acs
			totalLobbyADR += adr
			totalLobbyKills += Double(kills) / Double(roundsPlayed)
			lobbyCount += 1
		}
		
		self.byPlayer = tempStats
		self.lobbyAvgACS = lobbyCount > 0 ? totalLobbyACS / Double(lobbyCount) : Double(0)
		self.lobbyAvgADR = lobbyCount > 0 ? totalLobbyADR / Double(lobbyCount) : Double(0)
		self.lobbyAvgKills = lobbyCount > 0 ? totalLobbyKills / Double(lobbyCount) : Double(0)
		
		if let dm {
			self.matchMVPID = dm.orderedSummaries.first?.playerID
			self.teamMVPByTeam = [:]
		} else {
			self.matchMVPID = activePlayers.max { lhs, rhs in
				let lACS = tempStats[lhs.id]?.acs ?? 0
				let rACS = tempStats[rhs.id]?.acs ?? 0
				if abs(lACS - rACS) > 0.01 { return lACS < rACS }
				return lhs.score < rhs.score
			}?.id
			
			let teamsByID = Dictionary(uniqueKeysWithValues: details.teams.map { ($0.id, $0) })
			var teamMVPs: [Team.ID: Player.ID] = [:]
			for (teamID, teamPlayers) in Dictionary(grouping: activePlayers, by: \.teamID) {
				guard teamPlayers.count > 1 else { continue }
				if let explicitMVP = teamsByID[teamID]?.mvp,
				   teamPlayers.contains(where: { $0.id == explicitMVP }) {
					teamMVPs[teamID] = explicitMVP
				} else if let best = teamPlayers.max(by: { (tempStats[$0.id]?.acs ?? 0) < (tempStats[$1.id]?.acs ?? 0) }) {
					teamMVPs[teamID] = best.id
				}
			}
			self.teamMVPByTeam = teamMVPs
		}
	}
	
	func lobbyComparison(for playerID: Player.ID) -> LobbyComparison? {
		cacheLock.lock()
		if let cached = cachedLobbyComparisons[playerID] {
			cacheLock.unlock()
			return cached
		}
		cacheLock.unlock()
		
		let result: LobbyComparison? = {
			guard let mine = byPlayer[playerID] else { return nil }
			let all = Array(byPlayer.values)
			let others = all.filter { $0.playerID != playerID }
			guard !others.isEmpty else { return nil }
			
			let n = Double(others.count)
			func rank(_ value: (PlayerMatchAnalytics) -> Double) -> Int {
				1 + others.filter { value($0) > value(mine) + Double(0.0001) }.count
			}
			
			return LobbyComparison(
				otherCount: others.count,
				avgPerformanceScore: Double(others.reduce(0) { $0 + $1.performanceScore }) / n,
				avgACS: others.reduce(Double(0)) { $0 + $1.acs } / n,
				avgADR: others.reduce(Double(0)) { $0 + $1.adr } / n,
				avgHSPercent: others.reduce(Double(0)) { $0 + $1.hsPercent } / n,
				avgKASTPercent: others.reduce(Double(0)) { $0 + $1.kastPercent } / n,
				avgKD: others.reduce(Double(0)) { $0 + $1.kd } / n,
				avgFKPerRound: others.reduce(Double(0)) { $0 + $1.fkPerRound } / n,
				perfRank: rank { Double($0.performanceScore) },
				acsRank: rank(\.acs),
				adrRank: rank(\.adr),
				hsRank: rank(\.hsPercent),
				kastRank: rank(\.kastPercent),
				kdRank: rank(\.kd),
				fkRank: rank(\.fkPerRound),
				totalPlayers: all.count
			)
		}()
		
		cacheLock.lock()
		cachedLobbyComparisons[playerID] = result
		cacheLock.unlock()
		return result
	}
	
	func duelMatrix(for allyTeamID: Team.ID) -> DuelMatrixData? {
		cacheLock.lock()
		if let cached = cachedDuelMatrices[allyTeamID] {
			cacheLock.unlock()
			return cached
		}
		cacheLock.unlock()
		
		let result = computeDuelMatrix(for: allyTeamID)
		
		cacheLock.lock()
		cachedDuelMatrices[allyTeamID] = result
		cacheLock.unlock()
		return result
	}
	
	private func computeDuelMatrix(for allyTeamID: Team.ID) -> DuelMatrixData? {
		guard details.teams.count == 2 else { return nil }
		let enemyTeamID = details.teams.first(where: { $0.id != allyTeamID })?.id ?? (allyTeamID == .blue ? .red : .blue)
		
		func sortedTeam(_ teamID: Team.ID) -> [Player] {
			details.players
				.filter { $0.teamID == teamID }
				.sorted {
					let l = byPlayer[$0.id]?.acs ?? Double($0.score)
					let r = byPlayer[$1.id]?.acs ?? Double($1.score)
					return l > r
				}
		}
		
		let allies = sortedTeam(allyTeamID)
		let enemies = sortedTeam(enemyTeamID)
		guard !allies.isEmpty && !enemies.isEmpty else { return nil }
		
		let allySet = Set(allies.map(\.id))
		let enemySet = Set(enemies.map(\.id))
		let allyMap = Dictionary(uniqueKeysWithValues: allies.map { ($0.id, $0) })
		let enemyMap = Dictionary(uniqueKeysWithValues: enemies.map { ($0.id, $0) })
		
		struct PairDamageKey: Hashable {
			let attacker: Player.ID
			let receiver: Player.ID
		}
		
		struct PairDamageTally {
			var damage = 0
			var head = 0
			var body = 0
			var leg = 0
		}
		
		var matchups: [DuelPairKey: DuelMatchup] = [:]
		for a in allies {
			for e in enemies {
				let key = DuelPairKey(allyID: a.id, enemyID: e.id)
				matchups[key] = DuelMatchup(
					allyPlayer: a,
					enemyPlayer: e,
					allyKills: 0,
					enemyKills: 0,
					allyAssists: 0,
					allyFirstBloods: 0,
					enemyFirstBloods: 0,
					allyDamage: 0,
					enemyDamage: 0,
					allyHeadshots: 0,
					enemyHeadshots: 0,
					events: []
				)
			}
		}
		
		let allActivePlayers = allies + enemies
		var eventCounter = 0
		for round in precomputedRounds {
			let killsInRound = round.allKills
			let firstKill = killsInRound.first
			let allyWonRound = round.winningTeam == allyTeamID
			
			var roundDamage: [PairDamageKey: PairDamageTally] = [:]
			for ps in round.playerStats {
				for dmg in ps.damageDealt {
					let key = PairDamageKey(attacker: ps.subject, receiver: dmg.receiver)
					var tally = roundDamage[key] ?? PairDamageTally()
					tally.damage += dmg.damage
					tally.head += dmg.headshots
					tally.body += dmg.bodyshots
					tally.leg += dmg.legshots
					roundDamage[key] = tally
				}
			}
			
			var lastWeaponByPlayer: [Player.ID: Weapon.ID] = [:]
			for p in allActivePlayers {
				if let w = round.economyByPlayer[p.id]?.weapon ?? round.statsByPlayer[p.id]?.economy.weapon {
					lastWeaponByPlayer[p.id] = w
				}
			}
			
			func armor(for playerID: Player.ID) -> Armor.ID? {
				round.economyByPlayer[playerID]?.armor ?? round.statsByPlayer[playerID]?.economy.armor
			}
			
			for kill in killsInRound {
				let isFirst = (kill.roundTimeMillis == firstKill?.roundTimeMillis && kill.killer == firstKill?.killer && kill.victim == firstKill?.victim)
				let (finishingWeaponID, finishingFallback) = Self.duelWeaponInfo(from: kill.finishingDamage)
				
				if let killer = kill.killer {
					if let fw = finishingWeaponID {
						lastWeaponByPlayer[killer] = fw
					}
					
					if allySet.contains(killer), enemySet.contains(kill.victim),
					   allyMap[killer] != nil, enemyMap[kill.victim] != nil {
						let key = DuelPairKey(allyID: killer, enemyID: kill.victim)
						let dealt = tdm == nil ? (roundDamage[PairDamageKey(attacker: killer, receiver: kill.victim)] ?? PairDamageTally()) : PairDamageTally()
						let received = tdm == nil ? (roundDamage[PairDamageKey(attacker: kill.victim, receiver: killer)] ?? PairDamageTally()) : PairDamageTally()
						let range = Self.duelDistanceMeters(from: killer, to: kill.victimPosition, in: kill.playerLocations)
						
						matchups[key]?.allyKills += 1
						if isFirst && tdm == nil { matchups[key]?.allyFirstBloods += 1 }
						eventCounter += 1
						matchups[key]?.events.append(DuelKillEvent(
							id: "\(round.number)-\(kill.roundTimeMillis)-kill-\(eventCounter)",
							roundNumber: round.number,
							roundTimeMillis: kill.roundTimeMillis,
							outcome: .kill,
							killerIsAlly: true,
							isFirstBlood: isFirst && tdm == nil,
							allyWonRound: allyWonRound,
							weaponID: finishingWeaponID,
							allyWeaponID: finishingWeaponID ?? lastWeaponByPlayer[killer],
							allyWeaponFallbackName: finishingWeaponID == nil ? finishingFallback : nil,
							enemyWeaponID: lastWeaponByPlayer[kill.victim],
							enemyWeaponFallbackName: nil,
							allyArmorID: armor(for: killer),
							enemyArmorID: armor(for: kill.victim),
							damageDealt: dealt.damage,
							dealtHeadshots: dealt.head,
							dealtBodyshots: dealt.body,
							dealtLegshots: dealt.leg,
							damageReceived: received.damage,
							receivedHeadshots: received.head,
							receivedBodyshots: received.body,
							receivedLegshots: received.leg,
							rangeMeters: range
						))
					} else if enemySet.contains(killer), allySet.contains(kill.victim),
							  allyMap[kill.victim] != nil, enemyMap[killer] != nil {
						let key = DuelPairKey(allyID: kill.victim, enemyID: killer)
						let dealt = tdm == nil ? (roundDamage[PairDamageKey(attacker: kill.victim, receiver: killer)] ?? PairDamageTally()) : PairDamageTally()
						let received = tdm == nil ? (roundDamage[PairDamageKey(attacker: killer, receiver: kill.victim)] ?? PairDamageTally()) : PairDamageTally()
						let range = Self.duelDistanceMeters(from: killer, to: kill.victimPosition, in: kill.playerLocations)
						
						matchups[key]?.enemyKills += 1
						if isFirst && tdm == nil { matchups[key]?.enemyFirstBloods += 1 }
						eventCounter += 1
						matchups[key]?.events.append(DuelKillEvent(
							id: "\(round.number)-\(kill.roundTimeMillis)-death-\(eventCounter)",
							roundNumber: round.number,
							roundTimeMillis: kill.roundTimeMillis,
							outcome: .death,
							killerIsAlly: false,
							isFirstBlood: isFirst && tdm == nil,
							allyWonRound: allyWonRound,
							weaponID: finishingWeaponID,
							allyWeaponID: lastWeaponByPlayer[kill.victim],
							allyWeaponFallbackName: nil,
							enemyWeaponID: finishingWeaponID ?? lastWeaponByPlayer[killer],
							enemyWeaponFallbackName: finishingWeaponID == nil ? finishingFallback : nil,
							allyArmorID: armor(for: kill.victim),
							enemyArmorID: armor(for: killer),
							damageDealt: dealt.damage,
							dealtHeadshots: dealt.head,
							dealtBodyshots: dealt.body,
							dealtLegshots: dealt.leg,
							damageReceived: received.damage,
							receivedHeadshots: received.head,
							receivedBodyshots: received.body,
							receivedLegshots: received.leg,
							rangeMeters: range
						))
					}
				}
				
				if enemySet.contains(kill.victim) {
					for assistantID in kill.assistants where allySet.contains(assistantID) && assistantID != kill.killer {
						guard allyMap[assistantID] != nil, enemyMap[kill.victim] != nil else { continue }
						let key = DuelPairKey(allyID: assistantID, enemyID: kill.victim)
						let dealt = tdm == nil ? (roundDamage[PairDamageKey(attacker: assistantID, receiver: kill.victim)] ?? PairDamageTally()) : PairDamageTally()
						let received = tdm == nil ? (roundDamage[PairDamageKey(attacker: kill.victim, receiver: assistantID)] ?? PairDamageTally()) : PairDamageTally()
						let range = Self.duelDistanceMeters(from: assistantID, to: kill.victimPosition, in: kill.playerLocations)
						
						matchups[key]?.allyAssists += 1
						eventCounter += 1
						matchups[key]?.events.append(DuelKillEvent(
							id: "\(round.number)-\(kill.roundTimeMillis)-assist-\(eventCounter)",
							roundNumber: round.number,
							roundTimeMillis: kill.roundTimeMillis,
							outcome: .assist,
							killerIsAlly: false,
							isFirstBlood: false,
							allyWonRound: allyWonRound,
							weaponID: lastWeaponByPlayer[assistantID],
							allyWeaponID: lastWeaponByPlayer[assistantID],
							allyWeaponFallbackName: nil,
							enemyWeaponID: lastWeaponByPlayer[kill.victim],
							enemyWeaponFallbackName: nil,
							allyArmorID: armor(for: assistantID),
							enemyArmorID: armor(for: kill.victim),
							damageDealt: dealt.damage,
							dealtHeadshots: dealt.head,
							dealtBodyshots: dealt.body,
							dealtLegshots: dealt.leg,
							damageReceived: received.damage,
							receivedHeadshots: received.head,
							receivedBodyshots: received.body,
							receivedLegshots: received.leg,
							rangeMeters: range
						))
					}
				}
			}
			
			for ps in round.playerStats {
				if allySet.contains(ps.subject) {
					for dmg in ps.damageDealt where enemySet.contains(dmg.receiver) {
						let key = DuelPairKey(allyID: ps.subject, enemyID: dmg.receiver)
						matchups[key]?.allyDamage += dmg.damage
						matchups[key]?.allyHeadshots += dmg.headshots
					}
				} else if enemySet.contains(ps.subject) {
					for dmg in ps.damageDealt where allySet.contains(dmg.receiver) {
						let key = DuelPairKey(allyID: dmg.receiver, enemyID: ps.subject)
						matchups[key]?.enemyDamage += dmg.damage
						matchups[key]?.enemyHeadshots += dmg.headshots
					}
				}
			}
		}
		
		for key in Array(matchups.keys) {
			matchups[key]?.events.sort {
				if $0.roundNumber != $1.roundNumber { return $0.roundNumber < $1.roundNumber }
				return $0.roundTimeMillis < $1.roundTimeMillis
			}
		}
		
		let nonZero = matchups.values.filter { $0.totalDuels > 0 }
		let highlights = Self.resolveDuelHighlights(from: nonZero)
		
		let totalAllyKills = nonZero.reduce(0) { $0 + $1.allyKills }
		let totalEnemyKills = nonZero.reduce(0) { $0 + $1.enemyKills }
		let totalDuels = totalAllyKills + totalEnemyKills
		let allyFBs = nonZero.reduce(0) { $0 + $1.allyFirstBloods }
		let winRate = totalDuels > 0 ? Double(totalAllyKills) / Double(totalDuels) : Double(0)
		
		return DuelMatrixData(
			allyPlayers: allies,
			enemyPlayers: enemies,
			cells: matchups,
			topRivalry: highlights.topRivalry,
			biggestMismatch: highlights.biggestMismatch,
			mostTraded: highlights.mostTraded,
			totalDuels: totalDuels,
			allyFirstBloods: allyFBs,
			allyDuelWinRate: winRate
		)
	}
	
	func multiTeamDuelSummary(for playerID: Player.ID) -> MultiTeamDuelSummary? {
		cacheLock.lock()
		if let cached = cachedMultiTeamDuels[playerID] {
			cacheLock.unlock()
			return cached
		}
		cacheLock.unlock()
		
		let result = computeMultiTeamDuelSummary(for: playerID)
		
		cacheLock.lock()
		cachedMultiTeamDuels[playerID] = result
		cacheLock.unlock()
		return result
	}
	
	private func computeMultiTeamDuelSummary(for playerID: Player.ID) -> MultiTeamDuelSummary? {
		guard details.teams.count > 2,
			  let focusedPlayer = details.players.first(where: { $0.id == playerID }),
			  focusedPlayer.teamID != .neutral else {
			return nil
		}
		
		let focusedTeamID = focusedPlayer.teamID
		let enemies = details.players.filter { $0.teamID != .neutral && $0.teamID != focusedTeamID }
		guard !enemies.isEmpty else { return nil }
		
		let teamByPlayer = Dictionary(uniqueKeysWithValues: details.players.map { ($0.id, $0.teamID) })
		let enemyMap = Dictionary(uniqueKeysWithValues: enemies.map { ($0.id, $0) })
		
		struct PairDamageKey: Hashable {
			let attacker: Player.ID
			let receiver: Player.ID
		}
		
		struct PairDamageTally {
			var damage = 0
			var head = 0
			var body = 0
			var leg = 0
		}
		
		var matchups: [Player.ID: DuelMatchup] = [:]
		for enemy in enemies {
			matchups[enemy.id] = DuelMatchup(
				allyPlayer: focusedPlayer,
				enemyPlayer: enemy,
				allyKills: 0,
				enemyKills: 0,
				allyAssists: 0,
				allyFirstBloods: 0,
				enemyFirstBloods: 0,
				allyDamage: 0,
				enemyDamage: 0,
				allyHeadshots: 0,
				enemyHeadshots: 0,
				events: []
			)
		}
		
		var teamRecordsByID: [Team.ID: TeamDuelRecord] = [:]
		var eventCounter = 0
		
		let effectiveRounds: [PrecomputedRound] = {
			if !precomputedRounds.isEmpty || deathmatch == nil || details.kills.isEmpty {
				return precomputedRounds
			}
			let sorted = details.kills.sorted { $0.roundTimeMillis < $1.roundTimeMillis }
			return [
				PrecomputedRound(
					number: 0,
					winningTeam: focusedTeamID,
					outcomeRawValue: "",
					ceremony: "",
					plantActor: nil,
					defusalActor: nil,
					allKills: sorted,
					playerStats: [],
					statsByPlayer: [:],
					scoreByPlayer: [:],
					economyByPlayer: [:],
					incomingDamageByReceiver: [:],
					lobbyAvgACS: 0,
					lobbyAvgDamage: 0,
					lobbyAvgKills: 0
				),
			]
		}()
		
		for round in effectiveRounds {
			let roundArena = gauntlet?.roundSummary(for: round.number)?.arena(for: focusedTeamID)
			if gauntlet != nil && roundArena == nil {
				continue
			}
			
			let allyWonRound = roundArena.map { $0.winningTeamID == focusedTeamID } ?? (round.winningTeam == focusedTeamID)
			
			if let arena = roundArena {
				let arenaTeams = Set(arena.teamIDs)
				let myTeamKills = arena.killsByTeam[focusedTeamID] ?? 0
				let myTeamDeaths = arena.deathsByTeam[focusedTeamID] ?? 0
				for oppTeamID in arena.teamIDs where oppTeamID != focusedTeamID {
					var rec = teamRecordsByID[oppTeamID] ?? TeamDuelRecord(
						opponentTeamID: oppTeamID,
						arenasFought: 0,
						arenasWon: 0,
						arenasLost: 0,
						teamKills: 0,
						teamDeaths: 0,
						damageDealt: 0,
						damageTaken: 0
					)
					rec.arenasFought += 1
					if arena.winningTeamID == focusedTeamID {
						rec.arenasWon += 1
					} else if arena.winningTeamID == oppTeamID {
						rec.arenasLost += 1
					}
					rec.teamKills += myTeamKills
					rec.teamDeaths += myTeamDeaths
					for ps in round.playerStats {
						guard let actorTeam = teamByPlayer[ps.subject] else { continue }
						for dmg in ps.damageDealt {
							guard let receiverTeam = teamByPlayer[dmg.receiver], arenaTeams.contains(receiverTeam) else { continue }
							if actorTeam == focusedTeamID && receiverTeam == oppTeamID {
								rec.damageDealt += dmg.damage
							} else if actorTeam == oppTeamID && receiverTeam == focusedTeamID {
								rec.damageTaken += dmg.damage
							}
						}
					}
					teamRecordsByID[oppTeamID] = rec
				}
			}
			
			var roundDamage: [PairDamageKey: PairDamageTally] = [:]
			for ps in round.playerStats {
				for dmg in ps.damageDealt {
					let key = PairDamageKey(attacker: ps.subject, receiver: dmg.receiver)
					var tally = roundDamage[key] ?? PairDamageTally()
					tally.damage += dmg.damage
					tally.head += dmg.headshots
					tally.body += dmg.bodyshots
					tally.leg += dmg.legshots
					roundDamage[key] = tally
				}
			}
			
			var lastWeaponByPlayer: [Player.ID: Weapon.ID] = [:]
			for ps in round.playerStats {
				if let w = round.economyByPlayer[ps.subject]?.weapon ?? ps.economy.weapon {
					lastWeaponByPlayer[ps.subject] = w
				}
			}
			func armor(for targetID: Player.ID) -> Armor.ID? {
				round.economyByPlayer[targetID]?.armor ?? round.statsByPlayer[targetID]?.economy.armor
			}
			
			let scopedKills: [Kill]
			if let arena = roundArena {
				let arenaTeams = Set(arena.teamIDs)
				scopedKills = round.allKills.filter {
					arenaTeams.contains(teamByPlayer[$0.victim] ?? .neutral)
						|| ($0.killer.flatMap { teamByPlayer[$0] }.map { arenaTeams.contains($0) } ?? false)
				}
			} else {
				scopedKills = round.allKills
			}
			let firstKill = scopedKills.first
			
			for kill in scopedKills {
				let isFirst = (kill.roundTimeMillis == firstKill?.roundTimeMillis && kill.killer == firstKill?.killer && kill.victim == firstKill?.victim)
				let (finishingWeaponID, finishingFallback) = Self.duelWeaponInfo(from: kill.finishingDamage)
				
				if let killer = kill.killer {
					if let fw = finishingWeaponID {
						lastWeaponByPlayer[killer] = fw
					}
					
					if killer == playerID, enemyMap[kill.victim] != nil {
						let dealt = roundDamage[PairDamageKey(attacker: playerID, receiver: kill.victim)] ?? PairDamageTally()
						let received = roundDamage[PairDamageKey(attacker: kill.victim, receiver: playerID)] ?? PairDamageTally()
						let range = Self.duelDistanceMeters(from: playerID, to: kill.victimPosition, in: kill.playerLocations)
						
						matchups[kill.victim]?.allyKills += 1
						if isFirst && deathmatch == nil { matchups[kill.victim]?.allyFirstBloods += 1 }
						eventCounter += 1
						matchups[kill.victim]?.events.append(DuelKillEvent(
							id: "\(round.number)-\(kill.roundTimeMillis)-mt-kill-\(eventCounter)",
							roundNumber: round.number,
							roundTimeMillis: kill.roundTimeMillis,
							outcome: .kill,
							killerIsAlly: true,
							isFirstBlood: isFirst && deathmatch == nil,
							allyWonRound: allyWonRound,
							weaponID: finishingWeaponID,
							allyWeaponID: finishingWeaponID ?? lastWeaponByPlayer[playerID],
							allyWeaponFallbackName: finishingWeaponID == nil ? finishingFallback : nil,
							enemyWeaponID: lastWeaponByPlayer[kill.victim],
							enemyWeaponFallbackName: nil,
							allyArmorID: armor(for: playerID),
							enemyArmorID: armor(for: kill.victim),
							damageDealt: dealt.damage,
							dealtHeadshots: dealt.head,
							dealtBodyshots: dealt.body,
							dealtLegshots: dealt.leg,
							damageReceived: received.damage,
							receivedHeadshots: received.head,
							receivedBodyshots: received.body,
							receivedLegshots: received.leg,
							rangeMeters: range
						))
					} else if kill.victim == playerID, enemyMap[killer] != nil {
						let dealt = roundDamage[PairDamageKey(attacker: playerID, receiver: killer)] ?? PairDamageTally()
						let received = roundDamage[PairDamageKey(attacker: killer, receiver: playerID)] ?? PairDamageTally()
						let range = Self.duelDistanceMeters(from: killer, to: kill.victimPosition, in: kill.playerLocations)
						
						matchups[killer]?.enemyKills += 1
						if isFirst && deathmatch == nil { matchups[killer]?.enemyFirstBloods += 1 }
						eventCounter += 1
						matchups[killer]?.events.append(DuelKillEvent(
							id: "\(round.number)-\(kill.roundTimeMillis)-mt-death-\(eventCounter)",
							roundNumber: round.number,
							roundTimeMillis: kill.roundTimeMillis,
							outcome: .death,
							killerIsAlly: false,
							isFirstBlood: isFirst && deathmatch == nil,
							allyWonRound: allyWonRound,
							weaponID: finishingWeaponID,
							allyWeaponID: lastWeaponByPlayer[playerID],
							allyWeaponFallbackName: nil,
							enemyWeaponID: finishingWeaponID ?? lastWeaponByPlayer[killer],
							enemyWeaponFallbackName: finishingWeaponID == nil ? finishingFallback : nil,
							allyArmorID: armor(for: playerID),
							enemyArmorID: armor(for: killer),
							damageDealt: dealt.damage,
							dealtHeadshots: dealt.head,
							dealtBodyshots: dealt.body,
							dealtLegshots: dealt.leg,
							damageReceived: received.damage,
							receivedHeadshots: received.head,
							receivedBodyshots: received.body,
							receivedLegshots: received.leg,
							rangeMeters: range
						))
					}
				}
				
				if enemyMap[kill.victim] != nil, kill.assistants.contains(playerID), kill.killer != playerID {
					let dealt = roundDamage[PairDamageKey(attacker: playerID, receiver: kill.victim)] ?? PairDamageTally()
					let received = roundDamage[PairDamageKey(attacker: kill.victim, receiver: playerID)] ?? PairDamageTally()
					let range = Self.duelDistanceMeters(from: playerID, to: kill.victimPosition, in: kill.playerLocations)
					
					matchups[kill.victim]?.allyAssists += 1
					eventCounter += 1
					matchups[kill.victim]?.events.append(DuelKillEvent(
						id: "\(round.number)-\(kill.roundTimeMillis)-mt-assist-\(eventCounter)",
						roundNumber: round.number,
						roundTimeMillis: kill.roundTimeMillis,
						outcome: .assist,
						killerIsAlly: false,
						isFirstBlood: false,
						allyWonRound: allyWonRound,
						weaponID: lastWeaponByPlayer[playerID],
						allyWeaponID: lastWeaponByPlayer[playerID],
						allyWeaponFallbackName: nil,
						enemyWeaponID: lastWeaponByPlayer[kill.victim],
						enemyWeaponFallbackName: nil,
						allyArmorID: armor(for: playerID),
						enemyArmorID: armor(for: kill.victim),
						damageDealt: dealt.damage,
						dealtHeadshots: dealt.head,
						dealtBodyshots: dealt.body,
						dealtLegshots: dealt.leg,
						damageReceived: received.damage,
						receivedHeadshots: received.head,
						receivedBodyshots: received.body,
						receivedLegshots: received.leg,
						rangeMeters: range
					))
				}
			}
			
			for ps in round.playerStats {
				if ps.subject == playerID {
					for dmg in ps.damageDealt where enemyMap[dmg.receiver] != nil {
						matchups[dmg.receiver]?.allyDamage += dmg.damage
						matchups[dmg.receiver]?.allyHeadshots += dmg.headshots
					}
				} else if enemyMap[ps.subject] != nil {
					for dmg in ps.damageDealt where dmg.receiver == playerID {
						matchups[ps.subject]?.enemyDamage += dmg.damage
						matchups[ps.subject]?.enemyHeadshots += dmg.headshots
					}
				}
			}
		}
		
		for key in Array(matchups.keys) {
			matchups[key]?.events.sort {
				if $0.roundNumber != $1.roundNumber { return $0.roundNumber < $1.roundNumber }
				return $0.roundTimeMillis < $1.roundTimeMillis
			}
		}
		
		let engagedMatchups = matchups.values
			.filter { $0.totalDuels > 0 || $0.allyAssists > 0 || $0.allyDamage > 0 || $0.enemyDamage > 0 }
			.sorted { lhs, rhs in
				if lhs.totalDuels != rhs.totalDuels { return lhs.totalDuels > rhs.totalDuels }
				if lhs.allyKills != rhs.allyKills { return lhs.allyKills > rhs.allyKills }
				return (lhs.allyDamage + lhs.enemyDamage) > (rhs.allyDamage + rhs.enemyDamage)
			}
		
		let nonZero = engagedMatchups.filter { $0.totalDuels > 0 }
		let highlights = Self.resolveDuelHighlights(from: nonZero)
		
		let totalKills = engagedMatchups.reduce(0) { $0 + $1.allyKills }
		let totalDeaths = engagedMatchups.reduce(0) { $0 + $1.enemyKills }
		let totalAssists = engagedMatchups.reduce(0) { $0 + $1.allyAssists }
		let totalFBs = engagedMatchups.reduce(0) { $0 + $1.allyFirstBloods }
		let totalDuels = totalKills + totalDeaths
		let winRate = totalDuels > 0 ? Double(totalKills) / Double(totalDuels) : Double(0)
		
		let sortedTeamRecords = teamRecordsByID.values.sorted { lhs, rhs in
			if lhs.arenasFought != rhs.arenasFought { return lhs.arenasFought > rhs.arenasFought }
			if lhs.arenasWon != rhs.arenasWon { return lhs.arenasWon > rhs.arenasWon }
			return lhs.damageDealt > rhs.damageDealt
		}
		
		return MultiTeamDuelSummary(
			focusedPlayer: focusedPlayer,
			focusedTeamID: focusedTeamID,
			totalKills: totalKills,
			totalDeaths: totalDeaths,
			totalAssists: totalAssists,
			totalFirstBloods: totalFBs,
			duelWinRate: winRate,
			teamRecords: sortedTeamRecords,
			opponentMatchups: engagedMatchups,
			topRivalry: highlights.topRivalry,
			biggestMismatch: highlights.biggestMismatch,
			mostTraded: highlights.mostTraded
		)
	}
	
	private static func duelWeaponInfo(from damage: Kill.Damage) -> (Weapon.ID?, String?) {
		switch damage.type {
		case .weapon:
			let wid = UUID(uuidString: damage.source).flatMap { Weapon.ID($0.uuidString.lowercased()) }
			return (wid, wid == nil ? String(localized: "Weapon") : nil)
		case .melee:
			return (.melee, String(localized: "Melee"))
		case .ability:
			let slot = damage.remappedAbilitySlot
			return (nil, slot.isEmpty ? String(localized: "Ability") : slot)
		case .bomb:
			return (nil, String(localized: "Spike"))
		case .fall:
			return (nil, String(localized: "Fall"))
		default:
			return (nil, damage.source.isEmpty ? nil : damage.source)
		}
	}
	
	private static func duelDistanceMeters(from actorID: Player.ID, to victimPos: Position, in locations: [PlayerLocation]) -> Double? {
		guard let pos = locations.first(where: { $0.subject == actorID })?.position else { return nil }
		let dist = hypot(pos.x - victimPos.x, pos.y - victimPos.y) / Double(100)
		guard dist.isFinite, dist >= Double(0) else { return nil }
		return dist
	}
	
	private static func resolveDuelHighlights(from nonZero: [DuelMatchup]) -> (
		topRivalry: DuelMatchup?,
		biggestMismatch: DuelMatchup?,
		mostTraded: DuelMatchup?
	) {
		let topRivalry = nonZero.max { lhs, rhs in
			if lhs.totalDuels != rhs.totalDuels { return lhs.totalDuels < rhs.totalDuels }
			return (lhs.allyDamage + lhs.enemyDamage) < (rhs.allyDamage + rhs.enemyDamage)
		}
		let biggestMismatch = nonZero
			.filter { $0.totalDuels >= 2 }
			.max { abs($0.allyKills - $0.enemyKills) < abs($1.allyKills - $1.enemyKills) }
		let mostTraded = nonZero
			.filter { $0.allyKills > 0 && $0.enemyKills > 0 }
			.max { lhs, rhs in
				let lMin = min(lhs.allyKills, lhs.enemyKills)
				let rMin = min(rhs.allyKills, rhs.enemyKills)
				if lMin != rMin { return lMin < rMin }
				return lhs.totalDuels < rhs.totalDuels
			}
		return (topRivalry, biggestMismatch, mostTraded)
	}
	
	func economyAnalytics(for allyTeamID: Team.ID) -> EconomyAnalytics? {
		cacheLock.lock()
		if let cached = cachedEconomyAnalytics[allyTeamID] {
			cacheLock.unlock()
			return cached
		}
		cacheLock.unlock()
		
		let result = computeEconomyAnalytics(for: allyTeamID)
		
		cacheLock.lock()
		cachedEconomyAnalytics[allyTeamID] = result
		cacheLock.unlock()
		return result
	}
	
	private static func classifyBuyType(roundNumber: Int, halfLength: Int, avgLoadout: Int, avgSpent: Int) -> BuyType {
		if roundNumber == 0 || roundNumber == halfLength {
			return .pistol
		}
		if (roundNumber == 2 || roundNumber == halfLength + 2), avgSpent < 1_500, avgLoadout >= 1_500 {
			return .bonus
		}
		if avgLoadout < 1_800 { return .eco }
		if avgLoadout < 3_600 { return .semiBuy }
		return .fullBuy
	}
	
	private func computeEconomyAnalytics(for allyTeamID: Team.ID) -> EconomyAnalytics? {
		guard details.teams.count == 2, !details.roundResults.isEmpty else { return nil }
		let allySet = Set(details.players.filter { $0.teamID == allyTeamID }.map(\.id))
		let halfLength = details.roundStructure?.roundsPerHalf ?? 12
		let firstAllyID = allySet.first
		let allyAttackByRound: [Int: Bool] = {
			guard let firstAllyID, let entries = byPlayer[firstAllyID]?.roundEntries else { return [:] }
			return Dictionary(uniqueKeysWithValues: entries.map { ($0.roundNumber, $0.isAttack) })
		}()
		
		var rounds: [RoundTeamEconomy] = []
		var countsByType: [BuyType: (wins: Int, losses: Int, loadoutSum: Int, results: [Bool])] = [:]
		var disadvantageWon = 0
		var disadvantageTotal = 0
		var advantageLost = 0
		var advantageTotal = 0
		
		for round in details.roundResults {
			var allyLoadout = 0
			var enemyLoadout = 0
			var allyBank = 0
			var enemyBank = 0
			var allySpent = 0
			var enemySpent = 0
			var allyCount = 0
			var enemyCount = 0
			
			if let economies = round.playerEconomies, !economies.isEmpty {
				for e in economies {
					guard let subj = e.subject else { continue }
					if allySet.contains(subj) {
						allyLoadout += e.loadoutValue
						allyBank += e.remaining
						allySpent += e.spent
						allyCount += 1
					} else {
						enemyLoadout += e.loadoutValue
						enemyBank += e.remaining
						enemySpent += e.spent
						enemyCount += 1
					}
				}
			} else {
				for ps in round.playerStats {
					if allySet.contains(ps.subject) {
						allyLoadout += ps.economy.loadoutValue
						allyBank += ps.economy.remaining
						allySpent += ps.economy.spent
						allyCount += 1
					} else {
						enemyLoadout += ps.economy.loadoutValue
						enemyBank += ps.economy.remaining
						enemySpent += ps.economy.spent
						enemyCount += 1
					}
				}
			}
			
			let avgAlly = allyCount > 0 ? allyLoadout / allyCount : 0
			let avgAllySpent = allyCount > 0 ? allySpent / allyCount : 0
			let avgAllyBank = allyCount > 0 ? allyBank / allyCount : 0
			let avgEnemy = enemyCount > 0 ? enemyLoadout / enemyCount : 0
			let avgEnemySpent = enemyCount > 0 ? enemySpent / enemyCount : 0
			let avgEnemyBank = enemyCount > 0 ? enemyBank / enemyCount : 0
			
			let buyType = Self.classifyBuyType(roundNumber: round.number, halfLength: halfLength, avgLoadout: avgAlly, avgSpent: avgAllySpent)
			let enemyBuyType = Self.classifyBuyType(roundNumber: round.number, halfLength: halfLength, avgLoadout: avgEnemy, avgSpent: avgEnemySpent)
			let won = round.winningTeam == allyTeamID
			
			if avgEnemy - avgAlly >= 1_000 {
				disadvantageTotal += 1
				if won { disadvantageWon += 1 }
			}
			if avgAlly - avgEnemy >= 1_000 {
				advantageTotal += 1
				if !won { advantageLost += 1 }
			}
			
			var bucket = countsByType[buyType] ?? (0, 0, 0, [])
			if won { bucket.wins += 1 } else { bucket.losses += 1 }
			bucket.loadoutSum += avgAlly
			bucket.results.append(won)
			countsByType[buyType] = bucket
			
			let isAtk = allyAttackByRound[round.number] ?? (round.number < halfLength)
			
			rounds.append(RoundTeamEconomy(
				roundNumber: round.number,
				allyLoadout: allyLoadout,
				enemyLoadout: enemyLoadout,
				allyAvgLoadout: avgAlly,
				enemyAvgLoadout: avgEnemy,
				allyAvgBank: avgAllyBank,
				enemyAvgBank: avgEnemyBank,
				allySpent: allySpent,
				enemySpent: enemySpent,
				allyWon: won,
				allyAttacking: isAtk,
				outcome: round.outcome.rawValue,
				allyBuyType: buyType,
				enemyBuyType: enemyBuyType
			))
		}
		
		let buyTypes: [BuyTypeSummary] = BuyType.allCases.compactMap { type in
			guard let b = countsByType[type], b.wins + b.losses > 0 else { return nil }
			return BuyTypeSummary(
				type: type,
				wins: b.wins,
				losses: b.losses,
				avgLoadout: b.loadoutSum / (b.wins + b.losses),
				roundResults: b.results
			)
		}
		
		let all = Array(byPlayer.values)
		let n = max(1, all.count)
		let avgLoadout = all.reduce(Double(0)) { $0 + $1.avgLoadout } / Double(n)
		let avgSpent = all.reduce(Double(0)) { $0 + $1.avgSpent } / Double(n)
		let avgDmgPer1k = all.reduce(Double(0)) { $0 + $1.damagePer1kCredits } / Double(n)
		
		// Per-player died-holding & buy-type damage efficiency
		var diedHoldingByPlayer: [Player.ID: Double] = [:]
		var buyBucketsByPlayer: [Player.ID: [BuyType: (wins: Int, losses: Int, loadoutSum: Int, dmgSum: Int, results: [Bool])]] = [:]
		var lobbyByBuyType: [BuyType: (dmgSum: Int, loadoutSum: Int)] = [:]
		
		for (playerID, pStats) in byPlayer {
			var diedLoadoutSum = 0
			var diedRounds = 0
			var pBuckets: [BuyType: (wins: Int, losses: Int, loadoutSum: Int, dmgSum: Int, results: [Bool])] = [:]
			
			for entry in pStats.roundEntries {
				if entry.deaths > 0 {
					diedLoadoutSum += entry.loadoutValue
					diedRounds += 1
				}
				let bt = Self.classifyBuyType(
					roundNumber: entry.roundNumber,
					halfLength: halfLength,
					avgLoadout: entry.loadoutValue,
					avgSpent: entry.spent
				)
				var b = pBuckets[bt] ?? (0, 0, 0, 0, [])
				if entry.won { b.wins += 1 } else { b.losses += 1 }
				b.loadoutSum += entry.loadoutValue
				b.dmgSum += entry.damage
				b.results.append(entry.won)
				pBuckets[bt] = b
				
				var lb = lobbyByBuyType[bt] ?? (0, 0)
				lb.dmgSum += entry.damage
				lb.loadoutSum += entry.loadoutValue
				lobbyByBuyType[bt] = lb
			}
			diedHoldingByPlayer[playerID] = diedRounds > 0 ? Double(diedLoadoutSum) / Double(diedRounds) : Double(0)
			buyBucketsByPlayer[playerID] = pBuckets
		}
		
		let totalSpendSum = all.reduce(Double(0)) { $0 + $1.avgSpent }
		let totalLoadoutSum = all.reduce(Double(0)) { $0 + $1.avgLoadout }
		let totalDmg1kSum = all.reduce(Double(0)) { $0 + $1.damagePer1kCredits }
		let totalDiedHoldingSum = diedHoldingByPlayer.values.reduce(Double(0), +)
		let otherCount = max(1, all.count - 1)
		
		var comparisons: [Player.ID: PlayerEconomyComparison] = [:]
		for (playerID, pStats) in byPlayer {
			let pDied = diedHoldingByPlayer[playerID] ?? Double(0)
			let otherSpend = all.count > 1 ? (totalSpendSum - pStats.avgSpent) / Double(otherCount) : pStats.avgSpent
			let otherLoadout = all.count > 1 ? (totalLoadoutSum - pStats.avgLoadout) / Double(otherCount) : pStats.avgLoadout
			let otherDmg1k = all.count > 1 ? (totalDmg1kSum - pStats.damagePer1kCredits) / Double(otherCount) : pStats.damagePer1kCredits
			let otherDied = all.count > 1 ? (totalDiedHoldingSum - pDied) / Double(otherCount) : pDied
			
			let pBuckets = buyBucketsByPlayer[playerID] ?? [:]
			let pBuyTypes: [BuyTypeSummary] = BuyType.allCases.compactMap { bt in
				guard let b = pBuckets[bt], b.wins + b.losses > 0 else { return nil }
				return BuyTypeSummary(
					type: bt,
					wins: b.wins,
					losses: b.losses,
					avgLoadout: b.loadoutSum / (b.wins + b.losses),
					roundResults: b.results
				)
			}
			
			let dmgRows: [DamageForMoneyRow] = BuyType.allCases.compactMap { bt in
				guard let b = pBuckets[bt], b.loadoutSum > 0 else { return nil }
				let pDmg = (Double(b.dmgSum) / Double(b.loadoutSum)) * Double(1_000)
				let lb = lobbyByBuyType[bt]
				let lobbyOtherDmg = (lb?.dmgSum ?? 0) - b.dmgSum
				let lobbyOtherLoadout = (lb?.loadoutSum ?? 0) - b.loadoutSum
				let lDmg: Double = lobbyOtherLoadout > 0
					? (Double(lobbyOtherDmg) / Double(lobbyOtherLoadout)) * Double(1_000)
					: pDmg
				return DamageForMoneyRow(type: bt, playerDmgPer1k: pDmg, lobbyDmgPer1k: lDmg)
			}
			
			comparisons[playerID] = PlayerEconomyComparison(
				playerAvgSpend: pStats.avgSpent,
				otherAvgSpend: otherSpend,
				playerAvgLoadout: pStats.avgLoadout,
				otherAvgLoadout: otherLoadout,
				playerDmgPer1kSpent: pStats.damagePer1kCredits,
				otherDmgPer1kSpent: otherDmg1k,
				playerDiedHolding: pDied,
				otherDiedHolding: otherDied,
				playerBuyTypes: pBuyTypes,
				damageForMoney: dmgRows
			)
		}
		
		return EconomyAnalytics(
			roundEntries: rounds,
			allyBuyTypes: buyTypes,
			lobbyAvgLoadout: avgLoadout,
			lobbyAvgSpent: avgSpent,
			lobbyAvgDmgPer1k: avgDmgPer1k,
			disadvantageWon: disadvantageWon,
			disadvantageTotal: disadvantageTotal,
			advantageLost: advantageLost,
			advantageTotal: advantageTotal,
			playerComparisons: comparisons
		)
	}
	
	func opponentMatchups(for playerID: Player.ID) -> [OpponentMatchupRow] {
		cacheLock.lock()
		if let cached = cachedOpponentMatchups[playerID] {
			cacheLock.unlock()
			return cached
		}
		cacheLock.unlock()
		
		let result: [OpponentMatchupRow] = {
			guard let player = details.players.first(where: { $0.id == playerID }) else {
				return []
			}
			let matchups: [DuelMatchup]
			if let matrix = duelMatrix(for: player.teamID) {
				matchups = matrix.enemyPlayers.compactMap { enemy in
					matrix.cells[DuelPairKey(allyID: playerID, enemyID: enemy.id)]
				}
			} else if let multi = multiTeamDuelSummary(for: playerID) {
				matchups = multi.opponentMatchups
			} else {
				return []
			}
			return matchups.map { m in
				OpponentMatchupRow(
					opponent: m.enemyPlayer,
					myKills: m.allyKills,
					theirKills: m.enemyKills,
					damageDealt: m.allyDamage,
					damageTaken: m.enemyDamage,
					headshotsDealt: m.allyHeadshots,
					firstBloodsWon: m.allyFirstBloods,
					firstBloodsLost: m.enemyFirstBloods,
					events: m.events
				)
			}
			.sorted { lhs, rhs in
				let lTotal = lhs.myKills + lhs.theirKills
				let rTotal = rhs.myKills + rhs.theirKills
				if lTotal != rTotal { return lTotal > rTotal }
				if lhs.myKills != rhs.myKills { return lhs.myKills > rhs.myKills }
				return lhs.damageDealt > rhs.damageDealt
			}
		}()
		
		cacheLock.lock()
		cachedOpponentMatchups[playerID] = result
		cacheLock.unlock()
		return result
	}
	
	func accolades(for playerID: Player.ID) -> [AccoladeMatchItem] {
		cacheLock.lock()
		if let cached = cachedAccolades[playerID] {
			cacheLock.unlock()
			return cached
		}
		cacheLock.unlock()
		
		let computed = AccoladesCalculator.accolades(for: playerID, in: details, analytics: self)
		cacheLock.lock()
		cachedAccolades[playerID] = computed
		cacheLock.unlock()
		return computed
	}
	
	func sitePreferences(for teamID: Team.ID, focusedPlayerID: Player.ID) -> [SitePreferenceStat] {
		let teamByPlayer = Dictionary(uniqueKeysWithValues: details.players.map { ($0.id, $0.teamID) })
		var buckets: [String: (plants: Int, wins: Int, losses: Int, selfPlants: Int)] = [:]
		
		for round in details.roundResults {
			guard let site = round.plantSite, !site.isEmpty,
				  let planter = round.plant?.actor,
				  teamByPlayer[planter] == teamID else {
				continue
			}
			let key = site.uppercased()
			var b = buckets[key] ?? (0, 0, 0, 0)
			b.plants += 1
			if round.winningTeam == teamID {
				b.wins += 1
			} else {
				b.losses += 1
			}
			if planter == focusedPlayerID {
				b.selfPlants += 1
			}
			buckets[key] = b
		}
		
		return buckets.keys.sorted().map { site in
			let b = buckets[site]!
			return SitePreferenceStat(
				site: site,
				plants: b.plants,
				wins: b.wins,
				losses: b.losses,
				focusedPlayerPlants: b.selfPlants
			)
		}
	}
	
	static func parseServerName(from gamePodID: String?) -> String? {
		AssetCollection.parseServerName(from: gamePodID)
	}
}

extension Player {
	@MainActor
	func streamerDisplayName(in data: MatchViewData, assets: AssetCollection?) -> String {
		let baseName: String
		if let agentID, let name = assets?.agents[agentID]?.displayName, !name.isEmpty {
			baseName = name
		} else {
			baseName = String(localized: "Player")
		}
		guard let agentID else { return baseName }
		let duplicateCount = data.details.players.filter { $0.agentID == agentID && $0.teamID != .neutral }.count
		guard duplicateCount > 1 else { return baseName }
		if let ownTeamID = data.myself?.teamID {
			let sideLabel = teamID == ownTeamID
				? String(localized: "Ally")
				: String(localized: "Enemy")
			return "\(baseName) (\(sideLabel))"
		}
		return baseName
	}
	
	@MainActor
	func resolvedDisplayName(using resolvedUsers: [Player.ID: User]) -> String {
		if AppSettings.isStreamerModeEnabled {
			return String(localized: "Player")
		}
		if !gameName.isEmpty { return gameName }
		if let u = resolvedUsers[id], !u.gameName.isEmpty { return u.gameName }
		if let cached = LocalDataProvider.shared.userManager.loadedObject(for: id), !cached.gameName.isEmpty {
			return cached.gameName
		}
		return String(localized: "Player")
	}
	
	@MainActor
	func resolvedTagLine(using resolvedUsers: [Player.ID: User]) -> String {
		if AppSettings.isStreamerModeEnabled {
			return ""
		}
		if !tagLine.isEmpty { return tagLine }
		if let u = resolvedUsers[id], !u.tagLine.isEmpty { return u.tagLine }
		if let cached = LocalDataProvider.shared.userManager.loadedObject(for: id), !cached.tagLine.isEmpty {
			return cached.tagLine
		}
		return ""
	}
}
