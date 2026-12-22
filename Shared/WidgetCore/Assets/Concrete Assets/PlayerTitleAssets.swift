import Foundation
import ValorantAPI

public extension AssetClient {
	func getPlayerTitleInfo() async throws -> [PlayerTitleInfo] {
		try await send(PlayerTitleInfoRequest())
	}
}

private struct PlayerTitleInfoRequest: AssetDataRequest {
	let path = "/v1/playertitles"
	
	typealias Response = [PlayerTitleInfo]
}

public struct PlayerTitleInfo: AssetItem, Codable, Identifiable {
	private var uuid: ID
	public var id: PlayerTitle.ID { uuid }
	/// This is `nil` for the default title.
	public var displayName: String?
	/// This is `nil` for the default title.
	public var titleText: String?
	public var isHiddenIfNotOwned: Bool
}
