import Foundation
import ValorantAPI
import ErgonomicCodable

public extension AssetClient {
	func getMissionInfo() async throws -> [MissionInfo] {
		try await send(MissionInfoRequest())
	}
}

private struct MissionInfoRequest: AssetDataRequest {
	let path = "/v1/missions"
	
	typealias Response = [MissionInfo]
}

public struct MissionInfo: AssetItem, Codable, Identifiable {
	public typealias ID = Mission.ID
	
	private var uuid: ID
	public var id: ID { uuid }
	
	public var displayName: String?
	public var title: String?
	public var assetPath: String
	public var type: MissionType?
	public var xpGrant: Int
	@SpecialOptional(.distantPast)
	public var activationDate: Date?
	@SpecialOptional(.distantPast)
	public var expirationDate: Date?
	public var tags: [Tag]?
	public var progressToComplete: Int
	public var objectives: [ObjectiveValue]?
	
	public func objective(id: Objective.ID?) -> ObjectiveValue? {
		if let id {
			return objectives?.onlyElement { $0.objectiveID == id }
		} else {
			return objectives?.onlyElement()!
		}
	}
	
	public struct MissionType: NamespacedID {
		public static let weekly = Self("Weekly")
		public static let daily = Self("Daily")
		public static let tutorial = Self("Tutorial")
		public static let newPlayerExperience = Self("NPE")
		
		public static let namespace = "EAresMissionType"
		public var rawValue: String
		
		public init(rawValue: String) {
			self.rawValue = rawValue
		}
	}
	
	public struct Tag: NamespacedID {
		public static let combat = Self("Combat")
		public static let economy = Self("Econ")
		
		public static let namespace = "EAresMissionTag"
		public var rawValue: String
		
		public init(rawValue: String) {
			self.rawValue = rawValue
		}
	}
	
	public struct ObjectiveValue: Codable {
		public var objectiveID: Objective.ID
		public var value: Int
		
		private enum CodingKeys: String, CodingKey {
			case objectiveID = "objectiveUuid"
			case value
		}
	}
}
