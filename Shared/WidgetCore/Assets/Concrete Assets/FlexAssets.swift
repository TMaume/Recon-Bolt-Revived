import SwiftUI
import ValorantAPI

public extension AssetClient {
	func getFlexInfo() async throws -> [FlexInfo] {
		try await send(FlexInfoRequest())
	}
}

private struct FlexInfoRequest: AssetDataRequest {
	let path = "/v1/flex"
	
	typealias Response = [FlexInfo]
}

public struct FlexInfo: AssetItem, Codable, Identifiable {
	public typealias ID = Totem.ID
	
	public var id: ID
	public var displayName: String
	public var displayIcon: AssetImage?
	
	private enum CodingKeys: String, CodingKey {
		case id = "uuid"
		case displayName
		case displayIcon
	}
}
