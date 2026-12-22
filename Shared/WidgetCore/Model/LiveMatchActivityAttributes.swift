#if canImport(ActivityKit)
import ActivityKit
import Foundation

@available(iOS 16.1, *)
public struct LiveMatchActivityAttributes: ActivityAttributes {
	public struct ContentState: Codable, Hashable, Sendable {
		public enum Phase: String, Codable, Hashable, Sendable {
			case queue
			case agentSelect
			case inGame
		}
		
		public var phase: Phase
		public var mapName: String
		public var queueName: String
		public var agentName: String?
		public var isLockedIn: Bool
		public var allyLocks: Int
		public var allyTotal: Int
		public var enemyLocks: Int
		public var enemyTotal: Int
		public var teamSide: String?
		public var phaseEndDate: Date?
		public var allyScore: Int?
		public var enemyScore: Int?
		public var partySize: Int?
		public var maxPartySize: Int?
		public var detailModeRaw: String
		public var updatedAt: Date
		
		public init(
			phase: Phase,
			mapName: String,
			queueName: String,
			agentName: String? = nil,
			isLockedIn: Bool = false,
			allyLocks: Int = 0,
			allyTotal: Int = 5,
			enemyLocks: Int = 0,
			enemyTotal: Int = 5,
			teamSide: String? = nil,
			phaseEndDate: Date? = nil,
			allyScore: Int? = nil,
			enemyScore: Int? = nil,
			partySize: Int? = nil,
			maxPartySize: Int? = nil,
			detailModeRaw: String = "full",
			updatedAt: Date = Date()
		) {
			self.phase = phase
			self.mapName = mapName
			self.queueName = queueName
			self.agentName = agentName
			self.isLockedIn = isLockedIn
			self.allyLocks = allyLocks
			self.allyTotal = allyTotal
			self.enemyLocks = enemyLocks
			self.enemyTotal = enemyTotal
			self.teamSide = teamSide
			self.phaseEndDate = phaseEndDate
			self.allyScore = allyScore
			self.enemyScore = enemyScore
			self.partySize = partySize
			self.maxPartySize = maxPartySize
			self.detailModeRaw = detailModeRaw
			self.updatedAt = updatedAt
		}
		
		public func isSemanticallyEqual(to other: ContentState) -> Bool {
			guard phase == other.phase,
				  mapName == other.mapName,
				  queueName == other.queueName,
				  agentName == other.agentName,
				  isLockedIn == other.isLockedIn,
				  allyLocks == other.allyLocks,
				  allyTotal == other.allyTotal,
				  enemyLocks == other.enemyLocks,
				  enemyTotal == other.enemyTotal,
				  teamSide == other.teamSide,
				  allyScore == other.allyScore,
				  enemyScore == other.enemyScore,
				  partySize == other.partySize,
				  maxPartySize == other.maxPartySize,
				  detailModeRaw == other.detailModeRaw else {
				return false
			}
			switch (phaseEndDate, other.phaseEndDate) {
			case (nil, nil):
				return true
			case let (lhs?, rhs?):
				return abs(lhs.timeIntervalSince(rhs)) < TimeInterval(2)
			default:
				return false
			}
		}
	}
	
	public var matchID: String
	public var accountName: String
	
	public init(matchID: String, accountName: String) {
		self.matchID = matchID
		self.accountName = accountName
	}
}
#endif
