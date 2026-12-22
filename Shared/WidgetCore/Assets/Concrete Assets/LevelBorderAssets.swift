import Foundation
import ValorantAPI

public extension AssetClient {
	func getLevelBorders() async throws -> [LevelBorderInfo] {
		try await send(LevelBorderInfoRequest())
	}
}

private struct LevelBorderInfoRequest: AssetDataRequest {
	let path = "/v1/levelborders"
	
	typealias Response = [LevelBorderInfo]
}

public struct LevelBorderInfo: AssetItem, Codable, Identifiable, Hashable {
	private var uuid: LevelBorder.ID
	public var id: LevelBorder.ID { uuid }
	public var displayName: String
	public var startingLevel: Int
	public var levelNumberAppearance: AssetImage
	public var smallPlayerCardAppearance: AssetImage
}
