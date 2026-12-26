import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI
import Algorithms
import CGeometry
import HandyOperators

struct RoundHeaderSummary: Equatable {
	let allyScore: Int
	let enemyScore: Int
	let allyWon: Bool
	let isAttacking: Bool
	let outcome: RoundResult.Outcome
	let plantSite: String?
}

struct RoundData: Animatable {
	let id = UUID()
	let result: RoundResult
	let summary: RoundHeaderSummary
	let events: [PositionedEvent]
	let bounds: ClosedRange<Double>
	var currentPosition: Double {
		didSet {
			currentPosition = currentPosition.clamped(to: bounds)
			updateNeighbors()
		}
	}
	var currentTime: TimeInterval = 0
	var currentIndex = 0
	
	var animatableData: Double {
		get { currentPosition }
		set {
			currentPosition = newValue
		}
	}
	
	private(set) var currentEvent: PositionedEvent?
	private(set) var nextEvent: PositionedEvent?
	private(set) var progress: Double = 0
	
	init(round: Int, in matchData: MatchViewData) {
		let result = matchData.details.roundResults[round]
		let summary = Self.buildSummary(for: round, result: result, in: matchData)
		let headshots = Self.headshotLookup(in: result)
		self.init(
			result: result,
			summary: summary,
			events: result.eventsInOrder(),
			headshotLookup: headshots,
			in: matchData
		)
	}
	
	init(combiningAllRoundsOf matchData: MatchViewData) {
		let result = matchData.details.roundResults.first!
		let summary = Self.buildSummary(for: 0, result: result, in: matchData)
		let events = matchData.details.roundResults
			.flatMap { $0.eventsInOrder() }
			.sorted(on: \.roundTimeMillis)
		self.init(result: result, summary: summary, events: events, headshotLookup: [:], in: matchData)
	}
	
	private init(
		result: RoundResult,
		summary: RoundHeaderSummary,
		events: [RoundEvent],
		headshotLookup: [String: Bool],
		in matchData: MatchViewData
	) {
		self.result = result
		self.summary = summary
		
		let eventTimes = events.map(\.time)
		let intervals = ([0] + eventTimes).adjacentPairs().map { $1 - $0 }
		let totalTime = intervals.reduce(0, +)
		let staticFraction = 0.5
		let dynamicFraction = 1 - staticFraction
		let baseLength = intervals.isEmpty ? 0 : (staticFraction * totalTime) / Double(intervals.count)
		let adjustedLengths = intervals.map { dynamicFraction * $0 + baseLength }
		let positions = adjustedLengths.reductions(+)
		
		self.bounds = (positions.first ?? 0)...(positions.last ?? 0)
		
		self.events = zip(events, positions).map { event, position in
			PositionedEvent(
				event: event,
				matchData: matchData,
				position: position,
				plantSite: result.plantSite,
				headshotLookup: headshotLookup
			)
		}
		
		self.currentPosition = positions.first ?? 0
		updateNeighbors()
	}
	
	private static func buildSummary(for roundIndex: Int, result: RoundResult, in matchData: MatchViewData) -> RoundHeaderSummary {
		let allyTeamID = matchData.myself?.teamID ?? matchData.details.teams.first?.id
		var allyScore = 0
		var enemyScore = 0
		for idx in 0...min(roundIndex, matchData.details.roundResults.count - 1) {
			if matchData.details.roundResults[idx].winningTeam == allyTeamID {
				allyScore += 1
			} else {
				enemyScore += 1
			}
		}
		let allyWon = result.winningTeam == allyTeamID
		let halfLength = matchData.details.roundStructure?.roundsPerHalf ?? 12
		let isAttacking: Bool = {
			if let role = result.winningTeamRole?.lowercased() {
				let winnerAttacked = role.contains("attack")
				return allyWon ? winnerAttacked : !winnerAttacked
			}
			return result.number < halfLength
		}()
		return RoundHeaderSummary(
			allyScore: allyScore,
			enemyScore: enemyScore,
			allyWon: allyWon,
			isAttacking: isAttacking,
			outcome: result.outcome,
			plantSite: result.plantSite
		)
	}
	
	private static func headshotLookup(in result: RoundResult) -> [String: Bool] {
		var lookup: [String: Bool] = [:]
		for stat in result.playerStats {
			for damage in stat.damageDealt where damage.headshots > 0 {
				lookup["\(stat.subject)|\(damage.receiver)"] = true
			}
		}
		return lookup
	}
	
	private mutating func updateNeighbors() {
		guard !events.isEmpty else { return }
		let (index, current) = events.indexed().last { $0.element.position <= currentPosition } ?? (0, events[0])
		self.currentEvent = current
		self.currentIndex = index
		nextEvent = events.first { $0.position > currentPosition }
		
		if let next = nextEvent {
			let distance = next.position - current.position
			let offset = currentPosition - current.position
			progress = distance > 0 ? offset / distance : 0
			currentTime = (1 - progress) * current.event.time + progress * next.event.time
		} else {
			progress = 0
			currentTime = current.event.time
		}
	}
	
	func proximity(of event: PositionedEvent) -> Double {
		if event == currentEvent {
			return 1 - progress
		} else if event == nextEvent {
			return progress
		} else {
			return 0
		}
	}
	
	func interpolatedLocations() -> [DisplayedPlayerLocation] {
		guard let previous = currentEvent else { return [] }
		guard let next = nextEvent else { return previous.playerLocations }
		let nextByID = next.locationsByID
		return previous.playerLocations.map { location in
			if let nextLocation = nextByID[location.id] {
				return location.interpolated(towards: nextLocation, progress: progress)
			} else {
				return location
			}
		}
	}
}

struct PositionedEvent: Identifiable, Equatable {
	let id = UUID()
	let event: RoundEvent
	let position: Double
	let playerLocations: [DisplayedPlayerLocation]
	let locationsByID: [Player.ID: DisplayedPlayerLocation]
	let relativeColor: Color?
	let isHeadshot: Bool
	let assistantAgentIDs: [Agent.ID]
	let plantSite: String?
	
	init(
		event: RoundEvent,
		matchData: MatchViewData,
		position: Double,
		plantSite: String? = nil,
		headshotLookup: [String: Bool] = [:]
	) {
		self.event = event
		self.position = position
		self.plantSite = plantSite
		
		let locations: [DisplayedPlayerLocation] = .build {
			event.playerLocations.compactMap { DisplayedPlayerLocation($0, matchData: matchData) }
			if let kill = event as? Kill, let victim = matchData.players[kill.victim] {
				DisplayedPlayerLocation(
					id: victim.id,
					isDead: true,
					position: .init(kill.victimPosition),
					relativeColor: matchData.relativeColor(of: victim),
					agentID: victim.agentID
				)
			}
		}
		self.playerLocations = locations
		self.locationsByID = Dictionary(uniqueKeysWithValues: locations.map { ($0.id, $0) })
		
		if let kill = event as? Kill {
			if let killer = kill.killer {
				self.isHeadshot = headshotLookup["\(killer)|\(kill.victim)"] == true
			} else {
				self.isHeadshot = false
			}
			self.assistantAgentIDs = kill.assistants.compactMap { matchData.players[$0]?.agentID }
		} else {
			self.isHeadshot = false
			self.assistantAgentIDs = []
		}
		
		if let kill = event as? Kill, kill.finishingDamage.type == .bomb {
			self.relativeColor = .secondary
		} else if let actor = event.actor {
			self.relativeColor = matchData.relativeColor(of: actor)
		} else {
			self.relativeColor = .secondary
		}
	}
	
	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.id == rhs.id
	}
}

struct DisplayedPlayerLocation: Identifiable {
	var id: Player.ID
	var isDead = false
	var position: CGPoint
	var angle: Double?
	var relativeColor: Color?
	var agentID: Agent.ID?
	var teamID: Team.ID?
	var isOVariant = true
	
	func interpolated(towards end: Self, progress: Double) -> Self {
		self <- { $0.interpolate(towards: end, progress: progress) }
	}
	
	mutating func interpolate(towards end: Self, progress: Double) {
		assert(end.id == id)
		
		if let angle0 = angle, let angle1 = end.angle {
			let distance = (angle1 - angle0).truncatingAngle()
			if distance < .pi {
				angle = (angle0 + progress * distance).truncatingAngle()
			} else {
				let delta = 2 * .pi - distance
				angle = (angle0 - progress * delta).truncatingAngle()
			}
		} else {
			angle = angle ?? end.angle
		}
		
		position += (end.position - position) * progress
	}
}

private extension FloatingPoint {
	static var tau: Self { 2 * .pi }
	
	func truncatingAngle() -> Self {
		(.tau + self).truncatingRemainder(dividingBy: .tau)
	}
}

extension DisplayedPlayerLocation {
	init?(_ location: PlayerLocation, matchData: MatchViewData) {
		guard let player = matchData.players[location.subject] else { return nil }
		self.id = location.subject
		self.position = .init(location.position)
		self.angle = location.angle
		self.relativeColor = matchData.relativeColor(of: player)
		self.agentID = player.agentID
		self.teamID = player.teamID
		self.isOVariant = matchData.isGauntletOVariant(for: player)
	}
}

extension RoundResult {
	func eventsInOrder() -> [RoundEvent] {
		.build {
			playerStats.flatMap(\.kills)
			plant.map { BombEvent(isDefusal: false, action: $0) }
			defusal.map { BombEvent(isDefusal: true, action: $0) }
		}
		.sorted(on: \.roundTimeMillis)
	}
}

protocol RoundEvent {
	var roundTimeMillis: Int { get }
	var time: TimeInterval { get }
	var actor: Player.ID? { get }
	var playerLocations: [PlayerLocation] { get }
}

extension RoundEvent {
	var time: TimeInterval {
		TimeInterval(roundTimeMillis) / 1000
	}
}

extension Kill: RoundEvent {
	var actor: Player.ID? { killer }
}

struct BombEvent: RoundEvent {
	var isDefusal: Bool
	var action: RoundResult.BombAction
	
	var roundTimeMillis: Int { action.roundTimeMillis }
	var actor: Player.ID? { action.actor }
	var playerLocations: [PlayerLocation] { action.playerLocations }
}
