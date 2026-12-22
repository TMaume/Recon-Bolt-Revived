import Foundation
import ValorantAPI
import ErgonomicCodable

public extension AssetClient {
	func getContractInfo() async throws -> [ContractInfo] {
		try await send(ContractInfoRequest())
	}
}

private struct ContractInfoRequest: AssetDataRequest {
	let path = "/v1/contracts"
	
	typealias Response = [ContractInfo]
}

public struct ContractInfo: AssetItem, Codable, Identifiable {
	public typealias ID = Contract.ID
	
	private var uuid: ID
	public var id: ID { uuid }
	
	public var displayName: String
	public var displayIcon: AssetImage?
	public var content: Content
	
	public struct Content: Codable {
		public var relationType: RelationType?
		public var relationID: String?
		public var chapters: [Chapter]
		@SpecialOptional(.negativeOne)
		public var premiumVPCost: Int?
		public var premiumRewardScheduleID: String?
		
		public var agentID: Agent.ID? {
			guard relationType == .agent else { return nil }
			return relationID.flatMap(Agent.ID.init)
		}
		
		public var seasonID: Season.ID? {
			guard relationType == .season else { return nil }
			return relationID.flatMap(Season.ID.init)
		}
		
		private enum CodingKeys: String, CodingKey {
			case relationType
			case relationID = "relationUuid"
			case chapters
			case premiumVPCost
			case premiumRewardScheduleID = "premiumRewardScheduleUuid"
		}
	}
	
	public struct RelationType: SimpleRawWrapper {
		public static let agent = Self("Agent")
		public static let event = Self("Event")
		public static let season = Self("Season")
		
		public var rawValue: String
		
		public init(_ rawValue: String) {
			self.rawValue = rawValue
		}
	}
	
	public struct Chapter: Codable {
		public var isEpilogue: Bool
		public var levels: [Level]
		public var freeRewards: [Reward]?
	}
	
	public struct Level: Codable {
		public var xp: Int
		public var vpCost: Int
		public var isPurchasableWithVP: Bool
		public var doughCost: Int?
		public var isPurchasableWithDough: Bool?
		public var reward: Reward
	}
	
	public struct Reward: Codable {
		public var type: RewardType
		/// id of the reward whose type we grant
		public var id: String
		public var amount: Int
		public var isHighlighted: Bool
		
		private enum CodingKeys: String, CodingKey {
			case type
			case id = "uuid"
			case amount
			case isHighlighted
		}
	}
	
	public struct RewardType: SimpleRawWrapper {
		public static let title = Self("Title")
		public static let spray = Self("Spray")
		public static let playerCard = Self("PlayerCard")
		public static let gunBuddy = Self("EquippableCharmLevel")
		public static let skin = Self("EquippableSkinLevel")
		public static let currency = Self("Currency")
		public static let agent = Self("Character")
		public static let flex = Self("Totem")
		
		public var rawValue: String
		
		public init(_ rawValue: String) {
			self.rawValue = rawValue
		}
	}
}

/// Treats numbers equal to -1 as `nil`.
public struct NegativeOneOptionalStrategy: SpecialOptionalStrategy {
	public static func isNil(_ value: Int) -> Bool {
		value == -1
	}
}

public extension SpecialOptionalStrategy where Self == NegativeOneOptionalStrategy {
	static var negativeOne: Self { .init() }
}
