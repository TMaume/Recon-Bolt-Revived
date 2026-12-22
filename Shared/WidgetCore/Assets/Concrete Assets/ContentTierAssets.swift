import SwiftUI
import ValorantAPI

public extension AssetClient {
	func getContentTiers() async throws -> [ContentTier] {
		try await send(ContentTierRequest())
	}
}

private struct ContentTierRequest: AssetDataRequest {
	let path = "/v1/contenttiers"
	
	typealias Response = [ContentTier]
}

public struct ContentTier: AssetItem, Codable, Identifiable {
	public var id: ObjectID<Self, LowercaseUUID>
	public var name: String
	public var rank: Int
	@HexEncodedColor public var color: Color?
	public var displayIcon: AssetImage
	
	private enum CodingKeys: String, CodingKey {
		case id = "uuid"
		case name = "devName"
		case rank
		case color = "highlightColor"
		case displayIcon
	}
	
	public static func estimatedVP(for tier: ContentTier?, isMelee: Bool) -> Int {
		guard let rank = tier?.rank else { return 0 }
		switch rank {
		case 0: return isMelee ? 1_750 : 875
		case 1: return isMelee ? 2_550 : 1_275
		case 2: return isMelee ? 3_550 : 1_775
		case 3: return isMelee ? 4_350 : 2_175
		case 4: return isMelee ? 4_950 : 2_475
		default: return isMelee ? 3_550 : 1_775
		}
	}
}
