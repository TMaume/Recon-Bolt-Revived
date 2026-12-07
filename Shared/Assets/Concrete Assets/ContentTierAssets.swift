import SwiftUI
import ValorantAPI

extension AssetClient {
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
}
