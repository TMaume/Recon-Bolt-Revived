import Foundation
import ValorantAPI
import Protoquest

public extension AssetClient {
	func getAgentInfo() async throws -> [AgentInfo] {
		try await send(AgentInfoRequest())
	}
}

private struct AgentInfoRequest: AssetDataRequest {
	let path = "/v1/agents"
	
	typealias Response = [AgentInfo]
}

public struct AgentInfo: AssetItem, Codable, Identifiable {
	public typealias ID = Agent.ID
	
	private var uuid: ID
	public var id: ID { uuid } // lazy rename
	public var displayName: String
	public var developerName: String
	
	public var description: String?
	public var characterTags: [String]?
	public var role: Role?
	public var abilities: [Ability]?
	public var recruitmentData: RecruitmentData?
	
	public struct RecruitmentData: Codable, Hashable {
		public var counterID: LowercaseUUID?
		public var milestoneID: LowercaseUUID?
		public var milestoneThreshold: Int
		public var useLevelVpCostOverride: Bool?
		public var levelVpCostOverride: Int?
		public var startDate: Date
		public var endDate: Date
		
		private enum CodingKeys: String, CodingKey {
			case counterID = "counterId"
			case milestoneID = "milestoneId"
			case milestoneThreshold
			case useLevelVpCostOverride
			case levelVpCostOverride
			case startDate
			case endDate
		}
	}
	
	public var displayIcon: AssetImage
	public var fullPortrait: AssetImage?
	public var killfeedPortrait: AssetImage
	public var background: AssetImage?
	public var isFullPortraitRightFacing: Bool
	public var isPlayableCharacter: Bool
	public var assetPath: String
	public var backgroundGradientColors: [HexEncodedColor]?
	
	/// abilities are given in the wrong order; this reorders them appropriately
	public func ability(_ slot: Ability.Slot) -> Ability? {
		abilities?.first { $0.slot == slot }
	}
	/// abilities are given in the wrong order; this reorders them appropriately
	public var abilitiesInOrder: [Ability] {
		Ability.Slot.allCases.compactMap(ability)
	}
	
	public struct Role: Codable, Hashable {
		public typealias ID = ObjectID<Self, LowercaseUUID>
		
		private var uuid: ID
		public var id: ID { uuid } // lazy rename
		public var displayName: String
		public var description: String
		public var displayIcon: AssetImage
		public var assetPath: String
	}
	
	public struct Ability: Codable {
		public var displayName: String
		public var description: String
		public var slot: Slot
		public var displayIcon: AssetImage?
		
		public enum Slot: String, Codable, CaseIterable {
			case passive = "Passive"
			case grenade = "Grenade"
			case ability1 = "Ability1"
			case ability2 = "Ability2"
			case ultimate = "Ultimate"
		}
	}
}
