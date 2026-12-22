import Foundation
import SwiftUI
import ValorantAPI
import CGeometry

public extension AssetClient {
	func getMapInfo() async throws -> [MapInfo] {
		try await send(MapInfoRequest())
	}
}

private struct MapInfoRequest: AssetDataRequest {
	let path = "/v1/maps"
	
	typealias Response = [MapInfo]
}

public struct MapInfo: AssetItem, Codable, Identifiable {
	private var mapUrl: MapID
	public var id: MapID { mapUrl } // lazy rename
	public var displayName: String
	public var tacticalDescription: String?
	public var coordinates: String?
	/// the minimap (also used for game event visualization)
	public var displayIcon: AssetImage?
	/// a smaller icon used in-game for lists
	public var listViewIcon: AssetImage
	public var splash: AssetImage
	public var assetPath: String
	public var xMultiplier, yMultiplier: Double
	public var xScalarToAdd, yScalarToAdd: Double
	public var callouts: [Callout]?
	
	public var multiplier: CGSize {
		.init(width: xMultiplier, height: yMultiplier)
	}
	
	public var offset: CGVector {
		.init(dx: xScalarToAdd, dy: yScalarToAdd)
	}
	
	public func convert(_ position: CGPoint) -> CGPoint {
		// these are literally just flipped lmfao
		position.withFlippedAxes * multiplier + offset
	}
	
	public struct Callout: Codable {
		public var regionName: String
		public var superRegionName: String
		public var location: Position
		
		public var point: CGPoint {
			CGPoint(x: Double(location.x), y: Double(location.y))
		}
		
		public var fullName: String {
			"\(superRegionName) \(regionName)"
		}
	}
}
