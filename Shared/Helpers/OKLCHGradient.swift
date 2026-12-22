import ReconBoltWidgetCore
import SwiftUI
import UIKit

/// Perceptually uniform OKLCH color representation for smooth sRGB gradient interpolation.
struct OKLCHColor: Equatable, Sendable {
	var lightness: Double
	var chroma: Double
	var hue: Double
	var alpha: Double
	
	private static let achromaticEpsilon: Double = 0.0001
	
	static func fromSRGB(r: Double, g: Double, b: Double, a: Double = Double(1)) -> OKLCHColor {
		let lr = srgbToLinear(r)
		let lg = srgbToLinear(g)
		let lb = srgbToLinear(b)
		
		let lCone = cbrt(Double(0.4122214708) * lr + Double(0.5363325363) * lg + Double(0.0514459929) * lb)
		let mCone = cbrt(Double(0.2119034982) * lr + Double(0.6806995451) * lg + Double(0.1073969566) * lb)
		let sCone = cbrt(Double(0.0883024619) * lr + Double(0.2817188376) * lg + Double(0.6299787005) * lb)
		
		let okL = Double(0.2104542553) * lCone + Double(0.7936177850) * mCone - Double(0.0040720468) * sCone
		let okA = Double(1.9779984951) * lCone - Double(2.4285922050) * mCone + Double(0.4505937099) * sCone
		let okB = Double(0.0259040371) * lCone + Double(0.7827717662) * mCone - Double(0.8086757660) * sCone
		
		let chroma = (okA * okA + okB * okB).squareRoot()
		let hue = chroma < achromaticEpsilon ? Double(0) : atan2(okB, okA)
		return OKLCHColor(lightness: okL, chroma: chroma, hue: hue, alpha: a)
	}
	
	func toSRGB() -> (r: Double, g: Double, b: Double, a: Double) {
		let okA = chroma * cos(hue)
		let okB = chroma * sin(hue)
		
		let lRoot = lightness + Double(0.3963377774) * okA + Double(0.2158037573) * okB
		let mRoot = lightness - Double(0.1055613458) * okA - Double(0.0638541728) * okB
		let sRoot = lightness - Double(0.0894841775) * okA - Double(1.2914855480) * okB
		
		let lCone = lRoot * lRoot * lRoot
		let mCone = mRoot * mRoot * mRoot
		let sCone = sRoot * sRoot * sRoot
		
		let lr = Double(4.0767416621) * lCone - Double(3.3077115913) * mCone + Double(0.2309699292) * sCone
		let lg = Double(-1.2684380046) * lCone + Double(2.6097574011) * mCone - Double(0.3413193965) * sCone
		let lb = Double(-0.0041960863) * lCone - Double(0.7034186147) * mCone + Double(1.7076147010) * sCone
		
		return (
			r: Self.clamp01(Self.linearToSRGB(lr)),
			g: Self.clamp01(Self.linearToSRGB(lg)),
			b: Self.clamp01(Self.linearToSRGB(lb)),
			a: Self.clamp01(alpha)
		)
	}
	
	static func interpolate(_ start: OKLCHColor, _ end: OKLCHColor, progress: Double) -> OKLCHColor {
		let clamped = clamp01(progress)
		let okL = start.lightness + (end.lightness - start.lightness) * clamped
		let okC = start.chroma + (end.chroma - start.chroma) * clamped
		let okA = start.alpha + (end.alpha - start.alpha) * clamped
		
		let okH: Double
		if start.chroma < achromaticEpsilon && end.chroma < achromaticEpsilon {
			okH = Double(0)
		} else if start.chroma < achromaticEpsilon {
			okH = end.hue
		} else if end.chroma < achromaticEpsilon {
			okH = start.hue
		} else {
			var delta = end.hue - start.hue
			let pi = Double.pi
			while delta > pi { delta -= Double(2) * pi }
			while delta < -pi { delta += Double(2) * pi }
			okH = start.hue + delta * clamped
		}
		
		return OKLCHColor(lightness: okL, chroma: okC, hue: okH, alpha: okA)
	}
	
	private static func srgbToLinear(_ value: Double) -> Double {
		let clamped = clamp01(value)
		return clamped <= Double(0.04045)
			? clamped / Double(12.92)
			: pow((clamped + Double(0.055)) / Double(1.055), Double(2.4))
	}
	
	private static func linearToSRGB(_ value: Double) -> Double {
		let clamped = clamp01(value)
		return clamped <= Double(0.0031308)
			? clamped * Double(12.92)
			: Double(1.055) * pow(clamped, Double(1.0) / Double(2.4)) - Double(0.055)
	}
	
	private static func clamp01(_ value: Double) -> Double {
		min(max(value, Double(0)), Double(1))
	}
}

enum OKLCHGradient {
	static func linearGradient(
		colors: [Color],
		locations: [CGFloat]? = nil,
		subdivisionsPerSegment: Int = 10,
		smoothing: Double = Double(0),
		startPoint: UnitPoint,
		endPoint: UnitPoint
	) -> LinearGradient {
		LinearGradient(
			stops: stops(
				from: colors,
				locations: locations,
				subdivisionsPerSegment: subdivisionsPerSegment,
				smoothing: smoothing
			),
			startPoint: startPoint,
			endPoint: endPoint
		)
	}
	
	static func stops(
		from colors: [Color],
		locations: [CGFloat]? = nil,
		subdivisionsPerSegment: Int = 10,
		smoothing: Double = Double(0)
	) -> [Gradient.Stop] {
		let count: Int
		if let locations {
			count = min(colors.count, locations.count)
		} else {
			count = colors.count
		}
		guard count > 0 else { return [] }
		
		let resolvedLocations: [CGFloat]
		if let locations {
			resolvedLocations = Array(locations.prefix(count))
		} else if count == 1 {
			resolvedLocations = [0]
		} else {
			let last = CGFloat(count - 1)
			resolvedLocations = (0..<count).map { CGFloat($0) / last }
		}
		
		guard count >= 2 else {
			return [Gradient.Stop(color: colors[0], location: resolvedLocations[0])]
		}
		
		let steps = max(1, subdivisionsPerSegment)
		let rawOKLCH = colors.prefix(count).map(extractOKLCH)
		let oklchColors = softenInteriorStops(rawOKLCH, amount: smoothing)
		var result: [Gradient.Stop] = []
		result.reserveCapacity((count - 1) * steps + 1)
		
		for segment in 0..<(count - 1) {
			let c0 = oklchColors[segment]
			let c1 = oklchColors[segment + 1]
			let l0 = resolvedLocations[segment]
			let l1 = resolvedLocations[segment + 1]
			
			let stepRange = segment == count - 2 ? 0...steps : 0...(steps - 1)
			for step in stepRange {
				let linearFraction = Double(step) / Double(steps)
				// Smoothstep easing removes derivative kinks (Mach bands) at color stop boundaries.
				let easedFraction = linearFraction * linearFraction * (Double(3) - Double(2) * linearFraction)
				let loc = l0 + (l1 - l0) * CGFloat(linearFraction)
				let srgb = OKLCHColor.interpolate(c0, c1, progress: easedFraction).toSRGB()
				result.append(Gradient.Stop(
					color: Color(.sRGB, red: srgb.r, green: srgb.g, blue: srgb.b, opacity: srgb.a),
					location: loc
				))
			}
		}
		return result
	}
	
	private static func softenInteriorStops(_ colors: [OKLCHColor], amount: Double) -> [OKLCHColor] {
		let clamped = min(max(amount, Double(0)), Double(0.45))
		guard clamped > Double(0), colors.count >= 3 else { return colors }
		var result = colors
		for index in 1..<(colors.count - 1) {
			let prev = colors[index - 1]
			let current = colors[index]
			let next = colors[index + 1]
			let neighbors = OKLCHColor.interpolate(prev, next, progress: Double(0.5))
			result[index] = OKLCHColor.interpolate(current, neighbors, progress: clamped)
		}
		return result
	}
	
	private static func extractOKLCH(from color: Color) -> OKLCHColor {
		let uiColor = UIColor(color)
		var r: CGFloat = 0
		var g: CGFloat = 0
		var b: CGFloat = 0
		var a: CGFloat = 0
		if uiColor.getRed(&r, green: &g, blue: &b, alpha: &a) {
			return OKLCHColor.fromSRGB(r: Double(r), g: Double(g), b: Double(b), a: Double(a))
		}
		var white: CGFloat = 0
		if uiColor.getWhite(&white, alpha: &a) {
			return OKLCHColor.fromSRGB(r: Double(white), g: Double(white), b: Double(white), a: Double(a))
		}
		return OKLCHColor(lightness: Double(0), chroma: Double(0), hue: Double(0), alpha: Double(0))
	}
}
