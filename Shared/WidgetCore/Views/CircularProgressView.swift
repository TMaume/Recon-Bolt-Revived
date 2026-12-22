import SwiftUI
import ArrayBuilder
import HandyOperators

public struct CircularProgressView<Base: View, Background: View>: View {
	public typealias Layer = CircularProgressLayer
	
	public var lineWidth = 4.0
	@ArrayBuilder<Layer> let layers: () -> [Layer]
	@ViewBuilder public let base: () -> Base
	@ViewBuilder public let background: () -> Background
	
	public var body: some View {
		if Background.self == EmptyView.self, Base.self == Color.self {
			canvasRing
		} else {
			legacyRing
		}
	}
	
	private var canvasRing: some View {
		let builtLayers = layers()
		let baseColor = (base() as? Color) ?? Color.gray.opacity(Double(0.2))
		return Canvas { context, size in
			let diameter = min(size.width, size.height)
			guard diameter > 0 else { return }
			let radius = diameter * 0.5
			let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
			let stroke = StrokeStyle(lineWidth: lineWidth, lineCap: .round)
			let knockoutStroke = StrokeStyle(lineWidth: lineWidth * 1.5, lineCap: .round)
			
			let fullRing = Path(ellipseIn: CGRect(
				x: center.x - radius,
				y: center.y - radius,
				width: diameter,
				height: diameter
			))
			context.stroke(fullRing, with: .color(baseColor), style: stroke)
			
			for layer in builtLayers {
				let arcPath = Self.arcPath(center: center, radius: radius, start: layer.start, end: layer.end)
				if layer.shouldKnockOutSurroundings {
					context.drawLayer { layerCtx in
						layerCtx.blendMode = .destinationOut
						layerCtx.stroke(arcPath, with: .color(.black), style: knockoutStroke)
					}
				}
				context.drawLayer { layerCtx in
					layerCtx.opacity = Double(layer.opacity)
					layerCtx.blendMode = Self.graphicsBlendMode(for: layer.blendMode)
					layerCtx.stroke(arcPath, with: .color(layer.color), style: stroke)
				}
			}
		}
	}
	
	private static func arcPath(center: CGPoint, radius: CGFloat, start: CGFloat, end: CGFloat) -> Path {
		let crossesZero = start > end
		let span = end - start + (crossesZero ? 1 : 0)
		let startAngle = Angle(degrees: Double(-90) + Double(360) * Double(start))
		let endAngle = Angle(degrees: Double(-90) + Double(360) * Double(start + span))
		var path = Path()
		path.addArc(
			center: center,
			radius: radius,
			startAngle: startAngle,
			endAngle: endAngle,
			clockwise: false
		)
		return path
	}
	
	private static func graphicsBlendMode(for mode: BlendMode) -> GraphicsContext.BlendMode {
		switch mode {
		case .plusLighter: return .plusLighter
		case .plusDarker: return .plusDarker
		case .difference: return .difference
		case .destinationOut: return .destinationOut
		default: return .normal
		}
	}
	
	private var legacyRing: some View {
		ZStack {
			let thickerWidth = lineWidth * 1.5
			let thickPadding = thickerWidth * 0.5
			
			let stroke = StrokeStyle(lineWidth: lineWidth, lineCap: .round)
			let thickerStroke = StrokeStyle(lineWidth: thickerWidth, lineCap: .round)
			
			let ring = Circle()
			
			let background = self.background()
				.mask(Circle())
				.padding(-thickPadding)
			
			background
			
			ZStack {
				ZStack {
					background
					base()
				}
				.padding(-thickPadding)
				.mask(ring.stroke(style: stroke))
				
				let layers = layers()
				
				ForEach(Array(layers.enumerated()), id: \.offset) { _, layer in
					if layer.shouldKnockOutSurroundings {
						ZStack {
							layer.arc.stroke(style: thickerStroke)
							layer.arc.stroke(style: stroke)
								.blendMode(.destinationOut)
						}
						.compositingGroup()
						.blendMode(.destinationOut)
					}
					
					layer.arc
						.stroke(layer.color, style: stroke)
						.opacity(layer.opacity)
						.blendMode(layer.blendMode)
				}
			}
			.compositingGroup()
		}
	}
	
	public init(
		lineWidth: CGFloat = 4.0,
		@ArrayBuilder<Layer> layers: @escaping () -> [Layer],
		@ViewBuilder base: @escaping () -> Base,
		@ViewBuilder background: @escaping () -> Background
	) {
		self.lineWidth = lineWidth
		self.layers = layers
		self.base = base
		self.background = background
	}
}

public extension CircularProgressView where Background == EmptyView {
	init(
		lineWidth: CGFloat = 4.0,
		@ArrayBuilder<Layer> layers: @escaping () -> [Layer],
		@ViewBuilder base: @escaping () -> Base
	) {
		self.lineWidth = lineWidth
		self.layers = layers
		self.base = base
		self.background = { EmptyView() }
	}
}

public struct CircularProgressLayer {
	public var start: CGFloat = 0
	public var end: CGFloat
	
	public var shouldKnockOutSurroundings = false
	
	public var color: Color = .primary
	public var opacity: CGFloat = 1
	public var blendMode: BlendMode = .normal
	
	public init(
		start: CGFloat = 0,
		end: CGFloat,
		shouldKnockOutSurroundings: Bool = false,
		color: Color = .primary,
		opacity: CGFloat = 1,
		blendMode: BlendMode = .normal
	) {
		self.start = start
		self.end = end
		self.shouldKnockOutSurroundings = shouldKnockOutSurroundings
		self.color = color
		self.opacity = opacity
		self.blendMode = blendMode
	}
	
	public var arc: some Shape {
		let crossesZero = start > end
		
		return Circle()
			.rotation(Angle(degrees: -90))
			.trim(from: 0, to: end - start + (crossesZero ? 1 : 0))
			.rotation(Angle(degrees: 360.0 * start))
	}
}

#if DEBUG
struct CircularProgressView_Previews: PreviewProvider {
	static var previews: some View {
		CircularProgressView {
			CircularProgressLayer(
				end: 70 / 100,
				shouldKnockOutSurroundings: true,
				color: .white, opacity: 0.5, blendMode: .plusLighter
			)
		} base: {
			Color.white.opacity(Double(0.25)).blendMode(.plusLighter)
		} background: {
			ZStack {
				Color.green
				Color.black.opacity(Double(0.25)).blendMode(.plusDarker)
			}
		}
		.padding()
		.previewLayout(.fixed(width: 100, height: 100))
		
		NavigationLink(destination: Color.pink) {
			CircularProgressView(lineWidth: 8) {
				CircularProgressLayer(
					end: 0.8,
					color: .gray
				)
				CircularProgressLayer(
					start: 0.5,
					end: 0.8,
					shouldKnockOutSurroundings: true,
					color: .green
				)
			} base: { Color.gray.opacity(Double(0.25)) }
		}
		.padding()
		.previewLayout(.fixed(width: 100, height: 100))
		
		CircularProgressView(lineWidth: 12) {
			CircularProgressLayer(
				end: 0.7,
				shouldKnockOutSurroundings: true,
				opacity: 0.5
			)
			CircularProgressLayer(
				end: 0.5,
				shouldKnockOutSurroundings: true,
				opacity: 0.5
			)
			CircularProgressLayer(
				end: 0.3,
				shouldKnockOutSurroundings: true,
				opacity: 0.5
			)
			CircularProgressLayer(
				start: 0.25, end: 0.75,
				shouldKnockOutSurroundings: false,
				color: .white, opacity: 0.9,
				blendMode: .difference
			)
			CircularProgressLayer(
				start: 0.9,
				end: 0.1,
				shouldKnockOutSurroundings: true,
				color: .green
			)
		} base: {
			Color.red
				.blendMode(.plusLighter)
		}
		.padding()
		.previewLayout(.fixed(width: 200, height: 200))
	}
}
#endif
