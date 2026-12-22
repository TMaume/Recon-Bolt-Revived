import SwiftUI

public extension View {
	func foregroundColor(_ color: Color?, adjustedFor colorScheme: ColorScheme) -> some View {
		self
			.foregroundColor(
				colorScheme == .dark
					? color?.lightened(strength: 0.12)
					: color?.darkened(strength: 0.3)
			)
	}
}

public extension CGColorSpace {
	static let sRGBSpace = CGColorSpace(name: sRGB)!
}

public extension Color {
	func adjustingSRGBComponents(_ adjust: (inout [CGFloat]) -> Void) -> Self {
		let resolvedCGColor = cgColor ?? UIColor(self).cgColor
		guard let converted = resolvedCGColor.converted(to: .sRGBSpace, intent: .defaultIntent, options: nil),
			  var components = converted.components,
			  components.count >= 3 else {
			return self
		}
		adjust(&components)
		guard let adjusted = CGColor(colorSpace: .sRGBSpace, components: &components) else {
			return self
		}
		return .init(adjusted)
	}
	
	func darkened(strength: CGFloat) -> Self {
		guard strength > 0 else { return self }
		
		return adjustingSRGBComponents { components in
			var remaining = strength
			for i in [1, 0, 2] { // darken green, then red, then blue—results in pretty hue-shifting
				if components[i] < remaining {
					remaining -= components[i]
					components[i] = 0
				} else {
					components[i] -= remaining
					break
				}
			}
		}
	}
	
	func lightened(strength: CGFloat) -> Self {
		guard strength > 0 else { return self }
		
		return adjustingSRGBComponents { components in
			for i in 0..<3 {
				components[i] = min(1, components[i] + (1 - components[i]) * strength)
			}
		}
	}
	
	func opaque() -> Self {
		adjustingSRGBComponents { $0[3] = 1 }
	}
}

public extension ShapeStyle where Self == _BlendModeShapeStyle<Color> {
	/// knocks out destination—for best results, combine with ``compositingGroup()``
	static var negative: Self { .init(style: .white, blendMode: .destinationOut) }
}

public extension ShapeStyle where Self == _AccentedOrFadedForegroundStyle {
	static var accented: Self { .init(isAccented: true) }
	static var faded: Self { .init(isAccented: false) }
}

// same type so they can be combined via ternary
public struct _AccentedOrFadedForegroundStyle: ShapeStyle {
	public var isAccented: Bool
	
	public func _apply(to shape: inout _ShapeStyle_Shape) {
		if isAccented {
			TintShapeStyle.tint._apply(to: &shape)
		} else {
			// quaternary would be perfect for this but for some reason it's more opaque in widgets specifically??
			HierarchicalShapeStyle.primary.opacity(Double(0.1))._apply(to: &shape)
		}
	}
}
