import Foundation
import ValorantAPI

public extension AssetClient {
	func getBundleInfo() async throws -> [StoreBundleInfo] {
		try await send(BundleInfoRequest())
	}
	
	func getBundleInfo(id: StoreBundle.Asset.ID) async throws -> StoreBundleInfo {
		try await send(SingleBundleInfoRequest(id: id))
	}
}

private struct BundleInfoRequest: AssetDataRequest {
	let path = "/v1/bundles"
	
	typealias Response = [StoreBundleInfo]
}

private struct SingleBundleInfoRequest: AssetDataRequest {
	let id: StoreBundle.Asset.ID
	var path: String { "/v1/bundles/\(id)" }
	
	typealias Response = StoreBundleInfo
}

public struct StoreBundleInfo: AssetItem, Codable, Identifiable {
	private var uuid: ID
	public var id: StoreBundle.Asset.ID { uuid }
	public var displayName: String
	public var displayNameSubtext: String?
	public var description: String
	public var extraDescription: String?
	public var promoDescription: String?
	public var useAdditionalContext: Bool
	public var displayIcon: AssetImage
	public var displayIcon2: AssetImage
	public var verticalPromoImage: AssetImage?
}
