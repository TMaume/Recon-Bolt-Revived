import Foundation
import ValorantAPI

public extension AssetClient {
	func getSprayInfo() async throws -> [SprayInfo] {
		try await send(SprayInfoRequest())
	}
}

private struct SprayInfoRequest: AssetDataRequest {
	let path = "/v1/sprays"
	
	typealias Response = [SprayInfo]
}

public struct SprayInfo: AssetItem, Codable, Identifiable {
	public var id: Spray.ID
	public var displayName: String
	public var displayIcon: AssetImage
	public var fullIcon: AssetImage?
	public var category: Category?
	
	public var bestIcon: AssetImage { fullIcon ?? displayIcon }
	
	private enum CodingKeys: String, CodingKey {
		case id = "uuid"
		case displayName
		case displayIcon
		case category
		case fullIcon = "fullTransparentIcon"
	}
	
	public struct Category: NamespacedID {
		/// this seems to mean the spray cannot be used mid-round because it's too distracting
		public static let contextual = Self("Contextual")
		
		public static let namespace = "EAresSprayCategory"
		public var rawValue: String
		
		public init(rawValue: String) {
			self.rawValue = rawValue
		}
	}
}
