import Foundation
import ValorantAPI

public extension AssetClient {
	func getObjectiveInfo() async throws -> [ObjectiveInfo] {
		try await send(ObjectiveInfoRequest())
	}
}

private struct ObjectiveInfoRequest: AssetDataRequest {
	let path = "/v1/objectives"
	
	typealias Response = [ObjectiveInfo]
}

public struct ObjectiveInfo: AssetItem, Codable, Identifiable {
	public typealias ID = Objective.ID
	
	private var uuid: ID
	public var id: ID { uuid }
	
	public var directive: String?
	public var assetPath: String
}
