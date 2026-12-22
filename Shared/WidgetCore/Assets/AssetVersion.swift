import Foundation

public extension AssetClient {
	func getCurrentVersion() async throws -> AssetVersion {
		try await send(VersionRequest())
	}
}

private struct VersionRequest: AssetDataRequest {
	let path = "/v1/version"
	
	typealias Response = AssetVersion
}

public struct AssetVersion: Codable, Hashable {
	public var branch: String
	public var version: String
	public var buildVersion: String
	public var buildDate: Date
	public var riotClientVersion: String
}
