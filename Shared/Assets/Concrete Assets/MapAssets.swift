import Foundation
import SwiftUI
import ValorantAPI
import CGeometry

extension AssetClient {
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
	var xMultiplier, yMultiplier: Double
	var xScalarToAdd, yScalarToAdd: Double
	var callouts: [Callout]?
	
	var multiplier: CGSize {
		.init(width: xMultiplier, height: yMultiplier)
	}
	
	var offset: CGVector {
		.init(dx: xScalarToAdd, dy: yScalarToAdd)
	}
	
	func convert(_ position: CGPoint) -> CGPoint {
		// these are literally just flipped lmfao
		position.withFlippedAxes * multiplier + offset
	}
	
	struct Callout: Codable {
		var regionName: String
		var superRegionName: String
		var location: Position
		
		var point: CGPoint {
			CGPoint(location)
		}
		
		var fullName: String {
			"\(superRegionName) \(regionName)"
		}
	}
}
