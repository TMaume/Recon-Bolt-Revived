import XCTest
import SwiftUI
#if canImport(ReconBoltCore)
@testable import ReconBoltCore
#else
@testable import Recon_Bolt
#endif

final class OKLCHGradientTests: XCTestCase {
	func testSRGBRoundTripPreservesPrimaryColors() {
		let samples: [(Double, Double, Double, Double)] = [
			(1, 0, 0, 1),
			(0, 1, 0, 1),
			(0, 0, 1, 1),
			(0.2, 0.7, 0.9, 0.6),
			(0.5, 0.5, 0.5, 1),
			(0, 0, 0, 1),
			(1, 1, 1, 1),
		]
		for (r, g, b, a) in samples {
			let out = OKLCHColor.fromSRGB(r: r, g: g, b: b, a: a).toSRGB()
			XCTAssertEqual(out.r, r, accuracy: Double(0.002))
			XCTAssertEqual(out.g, g, accuracy: Double(0.002))
			XCTAssertEqual(out.b, b, accuracy: Double(0.002))
			XCTAssertEqual(out.a, a, accuracy: Double(0.002))
		}
	}
	
	func testInterpolateTakesShortestHueArcAndHandlesAchromatic() {
		let start = OKLCHColor(lightness: Double(0.6), chroma: Double(0.2), hue: Double(3.0), alpha: Double(1))
		let end = OKLCHColor(lightness: Double(0.6), chroma: Double(0.2), hue: Double(-3.0), alpha: Double(1))
		let mid = OKLCHColor.interpolate(start, end, progress: Double(0.5))
		XCTAssertGreaterThan(abs(mid.hue), Double(3.0))
		
		let gray = OKLCHColor(lightness: Double(0.5), chroma: Double(0), hue: Double(0), alpha: Double(1))
		let midGray = OKLCHColor.interpolate(gray, end, progress: Double(0.5))
		XCTAssertEqual(midGray.hue, end.hue, accuracy: Double(0.0001))
		XCTAssertEqual(midGray.chroma, Double(0.1), accuracy: Double(0.0001))
	}
	
	func testStopsSubdivisionAndOrdering() {
		XCTAssertTrue(OKLCHGradient.stops(from: []).isEmpty)
		let single = OKLCHGradient.stops(from: [.red])
		XCTAssertEqual(single.count, 1)
		XCTAssertEqual(single.first?.location, 0)
		
		let stops = OKLCHGradient.stops(from: [.cyan, .purple, .orange], subdivisionsPerSegment: 4)
		XCTAssertEqual(stops.count, 9)
		XCTAssertEqual(stops.first?.location, 0)
		XCTAssertEqual(stops.last?.location, 1)
		for idx in 1..<stops.count {
			XCTAssertGreaterThanOrEqual(stops[idx].location, stops[idx - 1].location)
		}
		
		let smoothed = OKLCHGradient.stops(from: [.black, .white, .black], subdivisionsPerSegment: 4, smoothing: Double(0.3))
		XCTAssertEqual(smoothed.count, 9)
		XCTAssertEqual(smoothed.first?.location, 0)
		XCTAssertEqual(smoothed.last?.location, 1)
	}
}
