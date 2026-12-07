import SwiftUI

enum CrosshairPreviewBackground: String, CaseIterable, Identifiable {
	case dark = "Dark"
	case light = "Light"
	case grid = "Grid"
	case sky = "Sky"
	case sand = "Sand"
	
	var id: String { rawValue }
}

struct CrosshairCanvasView: View {
	let layer: CrosshairLayerSettings
	var scale: CGFloat = 2.5
	
	var body: some View {
		Canvas { context, size in
			let center = CGPoint(x: size.width / 2, y: size.height / 2)
			let color = layer.resolvedColor
			
			if layer.outerLines.isShown {
				drawLines(
					in: &context,
					center: center,
					lines: layer.outerLines,
					color: color
				)
			}
			
			if layer.innerLines.isShown {
				drawLines(
					in: &context,
					center: center,
					lines: layer.innerLines,
					color: color
				)
			}
			
			if layer.centerDotEnabled, layer.centerDotOpacity > Double(0) {
				let dotSize = CGFloat(layer.centerDotThickness) * scale
				let rect = CGRect(
					x: center.x - dotSize / 2,
					y: center.y - dotSize / 2,
					width: dotSize,
					height: dotSize
				)
				drawBox(rect, in: &context, color: color.opacity(layer.centerDotOpacity))
			}
		}
	}
	
	private func drawLines(
		in context: inout GraphicsContext,
		center: CGPoint,
		lines: CrosshairLineSettings,
		color: Color
	) {
		guard lines.opacity > Double(0) else { return }
		let thickness = CGFloat(lines.thickness) * scale
		let hLength = CGFloat(lines.length) * scale
		let vLength = CGFloat(lines.effectiveVerticalLength) * scale
		let offset = CGFloat(lines.offset) * scale
		let fillColor = color.opacity(lines.opacity)
		
		if hLength > 0, thickness > 0 {
			let left = CGRect(
				x: center.x - offset - hLength,
				y: center.y - thickness / 2,
				width: hLength,
				height: thickness
			)
			let right = CGRect(
				x: center.x + offset,
				y: center.y - thickness / 2,
				width: hLength,
				height: thickness
			)
			drawBox(left, in: &context, color: fillColor)
			drawBox(right, in: &context, color: fillColor)
		}
		
		if vLength > 0, thickness > 0 {
			let top = CGRect(
				x: center.x - thickness / 2,
				y: center.y - offset - vLength,
				width: thickness,
				height: vLength
			)
			let bottom = CGRect(
				x: center.x - thickness / 2,
				y: center.y + offset,
				width: thickness,
				height: vLength
			)
			drawBox(top, in: &context, color: fillColor)
			drawBox(bottom, in: &context, color: fillColor)
		}
	}
	
	private func drawBox(_ rect: CGRect, in context: inout GraphicsContext, color: Color) {
		if layer.outlinesEnabled, layer.outlineOpacity > Double(0), layer.outlineThickness > Double(0) {
			let outlineWidth = CGFloat(layer.outlineThickness) * max(1, scale * 0.45)
			let outlineRect = rect.insetBy(dx: -outlineWidth, dy: -outlineWidth)
			context.fill(
				Path(outlineRect),
				with: .color(Color.black.opacity(layer.outlineOpacity))
			)
		}
		context.fill(Path(rect), with: .color(color))
	}
}

struct CrosshairStageBackground: View {
	let style: CrosshairPreviewBackground
	
	var body: some View {
		switch style {
		case .dark:
			Color(white: 0.14)
		case .light:
			Color(white: 0.88)
		case .grid:
			ZStack {
				Color(white: 0.16)
				Canvas { context, size in
					let step: CGFloat = 18
					var path = Path()
					for x in stride(from: CGFloat(0), through: size.width, by: step) {
						path.move(to: CGPoint(x: x, y: 0))
						path.addLine(to: CGPoint(x: x, y: size.height))
					}
					for y in stride(from: CGFloat(0), through: size.height, by: step) {
						path.move(to: CGPoint(x: 0, y: y))
						path.addLine(to: CGPoint(x: size.width, y: y))
					}
					context.stroke(path, with: .color(Color.white.opacity(Double(0.06))), lineWidth: 1)
				}
			}
		case .sky:
			LinearGradient(
				colors: [Color(red: 0.27, green: 0.52, blue: 0.82), Color(red: 0.56, green: 0.76, blue: 0.92)],
				startPoint: .top,
				endPoint: .bottom
			)
		case .sand:
			LinearGradient(
				colors: [Color(red: 0.68, green: 0.56, blue: 0.42), Color(red: 0.48, green: 0.38, blue: 0.28)],
				startPoint: .top,
				endPoint: .bottom
			)
		}
	}
}
