import Foundation
import ValorantAPI

public extension AssetClient {
	func getQueues() async throws -> [QueueInfo] {
		try await send(QueueInfoRequest())
	}
}

private struct QueueInfoRequest: AssetDataRequest {
	let path = "/v1/gamemodes/queues"
	
	typealias Response = [QueueInfo]
}

public struct QueueInfo: AssetItem, Codable, Identifiable {
	public var id: QueueID
	public var name: String
	public var capsName: String
	public var description: String?
	
	private enum CodingKeys: String, CodingKey {
		case id = "queueId"
		case name = "dropdownText"
		case capsName = "selectedText"
		case description
	}
}
