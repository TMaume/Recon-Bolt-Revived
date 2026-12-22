import Foundation
import ValorantAPI

public extension AssetClient {
	func getBuddyInfo() async throws -> [BuddyInfo] {
		try await send(BuddyInfoRequest())
	}
}

private struct BuddyInfoRequest: AssetDataRequest {
	let path = "/v1/buddies"
	
	typealias Response = [BuddyInfo]
}

public struct BuddyInfo: AssetItem, Codable, Identifiable {
	public var id: Weapon.Buddy.ID
	public var displayName: String
	public var displayIcon: AssetImage
	public var isHiddenIfNotOwned: Bool
	public var levels: [Level]
	
	private enum CodingKeys: String, CodingKey {
		case id = "uuid"
		case displayName
		case displayIcon
		case isHiddenIfNotOwned
		case levels
	}
	
	public struct Level: Codable, Identifiable {
		public var id: Weapon.Buddy.Level.ID
		// ignoring the rest because they don't seem to be used yet or useful lol
		
		enum CodingKeys: String, CodingKey {
			case id = "uuid"
		}
	}
}

public struct BuddyLevel: Identifiable {
	public var id: BuddyInfo.Level.ID
	public var buddy: BuddyInfo
	
	public init(id: BuddyInfo.Level.ID, buddy: BuddyInfo) {
		self.id = id
		self.buddy = buddy
	}
	
	public init(_ buddy: BuddyInfo) {
		self.buddy = buddy
		// buddies currently only have one level, and we only care about the id (the image is the same and the name is wrong)
		self.id = buddy.levels.first!.id
	}
	
	public func instance(_ instance: Weapon.Buddy.Instance.ID) -> Loadout.Gun.Buddy {
		.init(buddy: buddy.id, level: id, instance: instance)
	}
}
