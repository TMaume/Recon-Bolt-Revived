import Foundation
import ValorantAPI

public extension AssetClient {
	func getPlayerCardInfo() async throws -> [PlayerCardInfo] {
		try await send(PlayerCardInfoRequest())
	}
}

private struct PlayerCardInfoRequest: AssetDataRequest {
	let path = "/v1/playercards"
	
	typealias Response = [PlayerCardInfo]
}

public struct PlayerCardInfo: AssetItem, Codable, Identifiable {
	private var uuid: ID
	public var id: PlayerCard.ID { uuid }
	public var displayName: String
	public var isHiddenIfNotOwned: Bool
	
	/// Small square icon.
	public var smallArt: AssetImage
	/// Wide artwork used in the loading screen.
	public var wideArt: AssetImage
	/// Tall artwork used in the lobby (optional for newer/special cards on valorant-api.com).
	public var largeArt: AssetImage?
}
