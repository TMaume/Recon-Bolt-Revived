import Foundation
import ValorantAPI

public extension AssetClient {
	func getCurrencyInfo() async throws -> [CurrencyInfo] {
		try await send(CurrencyInfoRequest())
	}
}

private struct CurrencyInfoRequest: AssetDataRequest {
	let path = "/v1/currencies"
	
	typealias Response = [CurrencyInfo]
}

public struct CurrencyInfo: AssetItem, Codable, Identifiable {
	public var id: Currency.ID
	public var displayNamePlural: String
	public var displayNameSingular: String
	public var displayIcon: AssetImage
	//var largeIcon: AssetImage
	
	private enum CodingKeys: String, CodingKey {
		case id = "uuid"
		case displayNamePlural = "displayName"
		case displayNameSingular = "displayNameSingular"
		case displayIcon
		//case largeIcon
	}
}
