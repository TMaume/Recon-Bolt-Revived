import ReconBoltWidgetCore
import SwiftUI

enum CrosshairPreviewBackground: String, CaseIterable, Identifiable {
	case dark = "Dark"
	case grid = "Grid"
	case light = "Light"
	case vcrdbDefault = "Ascent Wall"
	case vcrdbGreen = "Radianite Crate"
	case vcrdbYellow = "Bind Wood"
	case vcrdbBlaugelb = "Haven Brick"
	case vcrdbMetall = "Yellow Box"
	case vcrdbOrange = "Kingdom Orange"
	case vcrdbBlue = "Kingdom Blue"
	case vcrdbGrass = "Breeze Grass"
	case vcrdbSky = "Overcast Sky"
	
	var id: String { rawValue }
	var localizedTitle: LocalizedStringKey { LocalizedStringKey(rawValue) }
	
	var bundledImageName: String? {
		switch self {
		case .dark, .grid, .light: return nil
		case .vcrdbDefault: return "default"
		case .vcrdbGreen: return "green"
		case .vcrdbYellow: return "yellow"
		case .vcrdbBlaugelb: return "blaugelb"
		case .vcrdbMetall: return "metall"
		case .vcrdbOrange: return "orange"
		case .vcrdbBlue: return "blue"
		case .vcrdbGrass: return "grass"
		case .vcrdbSky: return "sky"
		}
	}
}

struct CrosshairCanvasView: View {
	let layer: CrosshairLayerSettings
	var scale: CGFloat = 2.5
	var autoFit: Bool = true
	var simulateMovementError: Bool = false
	var simulateFiringError: Bool = false
	
	var body: some View {
		Canvas { context, size in
			let center = CGPoint(x: size.width / 2, y: size.height / 2)
			let color = layer.resolvedColor
			let effectiveScale = computedScale(for: size)
			
			if layer.centerDotEnabled {
				let dotSize = CGFloat(layer.centerDotThickness) * effectiveScale
				let rect = CGRect(
					x: center.x - dotSize / 2,
					y: center.y - dotSize / 2,
					width: dotSize,
					height: dotSize
				)
				drawBox(rect, in: &context, color: color.opacity(layer.centerDotOpacity), scale: effectiveScale)
			}
			
			if layer.innerLines.isShown {
				drawLines(
					in: &context,
					center: center,
					lines: layer.innerLines,
					isInner: true,
					color: color,
					scale: effectiveScale
				)
			}
			
			if layer.outerLines.isShown {
				drawLines(
					in: &context,
					center: center,
					lines: layer.outerLines,
					isInner: false,
					color: color,
					scale: effectiveScale
				)
			}
		}
	}
	
	private func effectiveOffset(for lines: CrosshairLineSettings, isInner: Bool) -> Double {
		var offset = lines.offset
		if lines.firingError {
			let idleFloor = (isInner ? Double(2.0) : Double(4.0)) * max(Double(0), lines.firingErrorMultiplier)
			offset = max(offset, idleFloor)
			if simulateFiringError {
				let activeFiring = isInner ? Double(4.5) : Double(6.5)
				offset += activeFiring * max(Double(0), lines.firingErrorMultiplier)
			}
		}
		if simulateMovementError, lines.movementError {
			let activeMovement = isInner ? Double(4.0) : Double(6.0)
			offset += activeMovement * max(Double(0), lines.movementErrorMultiplier)
		}
		return offset
	}
	
	private func computedScale(for size: CGSize) -> CGFloat {
		guard autoFit else { return scale }
		var maxExtent: CGFloat = 1
		if layer.innerLines.isShown {
			let innerOffset = effectiveOffset(for: layer.innerLines, isInner: true)
			let h = CGFloat(innerOffset + layer.innerLines.length)
			let v = CGFloat(innerOffset + layer.innerLines.effectiveVerticalLength)
			let t = CGFloat(layer.innerLines.thickness) / 2
			maxExtent = max(maxExtent, h, v, t)
		}
		if layer.outerLines.isShown {
			let outerOffset = effectiveOffset(for: layer.outerLines, isInner: false)
			let h = CGFloat(outerOffset + layer.outerLines.length)
			let v = CGFloat(outerOffset + layer.outerLines.effectiveVerticalLength)
			let t = CGFloat(layer.outerLines.thickness) / 2
			maxExtent = max(maxExtent, h, v, t)
		}
		if layer.centerDotEnabled {
			maxExtent = max(maxExtent, CGFloat(layer.centerDotThickness) / 2)
		}
		if layer.outlinesEnabled {
			maxExtent += CGFloat(layer.outlineThickness)
		}
		let availableRadius = min(size.width, size.height) * 0.44
		let fitScale = availableRadius / max(1, maxExtent)
		return min(scale, fitScale)
	}
	
	private func drawLines(
		in context: inout GraphicsContext,
		center: CGPoint,
		lines: CrosshairLineSettings,
		isInner: Bool,
		color: Color,
		scale: CGFloat
	) {
		let thickness = CGFloat(lines.thickness) * scale
		let hLength = CGFloat(lines.length) * scale
		let vLength = CGFloat(lines.effectiveVerticalLength) * scale
		let offset = CGFloat(effectiveOffset(for: lines, isInner: isInner)) * scale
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
			drawBox(left, in: &context, color: fillColor, scale: scale)
			drawBox(right, in: &context, color: fillColor, scale: scale)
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
			let topColor = (isInner && simulateFiringError && layer.fadeWithFiringError)
				? fillColor.opacity(Double(0.2))
				: fillColor
			drawBox(top, in: &context, color: topColor, scale: scale)
			drawBox(bottom, in: &context, color: fillColor, scale: scale)
		}
	}
	
	private func drawBox(_ rect: CGRect, in context: inout GraphicsContext, color: Color, scale: CGFloat) {
		if layer.outlinesEnabled, layer.outlineOpacity > Double(0), layer.outlineThickness > Double(0) {
			let w = CGFloat(layer.outlineThickness) * scale
			let outlineColor = Color.black.opacity(layer.outlineOpacity)
			// Draw 4 non-overlapping border strips so translucent crosshair fills are never darkened
			let top = CGRect(x: rect.minX - w, y: rect.minY - w, width: rect.width + w * 2, height: w)
			let bottom = CGRect(x: rect.minX - w, y: rect.maxY, width: rect.width + w * 2, height: w)
			let left = CGRect(x: rect.minX - w, y: rect.minY, width: w, height: rect.height)
			let right = CGRect(x: rect.maxX, y: rect.minY, width: w, height: rect.height)
			context.fill(Path(top), with: .color(outlineColor))
			context.fill(Path(bottom), with: .color(outlineColor))
			context.fill(Path(left), with: .color(outlineColor))
			context.fill(Path(right), with: .color(outlineColor))
		}
		context.fill(Path(rect), with: .color(color))
	}
}

// Sendable: NSCache is thread-safe and UIImage values are immutable once decoded.
private final class CrosshairBackgroundImageCache: @unchecked Sendable {
	static let shared = CrosshairBackgroundImageCache()
	
	private let cache = NSCache<NSString, UIImage>()
	private let lock = NSLock()
	private var inFlight: [String: Task<UIImage?, Never>] = [:]
	
	private init() {
		cache.countLimit = 16
	}
	
	func cachedImage(named name: String) -> UIImage? {
		cache.object(forKey: name as NSString)
	}
	
	func loadImage(named name: String) async -> UIImage? {
		if let cached = cache.object(forKey: name as NSString) {
			return cached
		}
		let task: Task<UIImage?, Never> = lock.withLock {
			if let existing = inFlight[name] {
				return existing
			}
			let created = Task.detached(priority: .userInitiated) { [weak self] () -> UIImage? in
				guard let baseURL = BundledAssetsLocator.baseURL else {
					return nil
				}
				let url = baseURL
					.appendingPathComponent("crosshair_bgs", isDirectory: true)
					.appendingPathComponent("\(name).webp", isDirectory: false)
				guard let data = try? Data(contentsOf: url),
				      let rawImage = UIImage(data: data) else {
					return nil
				}
				let decoded = rawImage.preparingForDisplay() ?? rawImage
				self?.cache.setObject(decoded, forKey: name as NSString)
				return decoded
			}
			inFlight[name] = created
			return created
		}
		
		let result = await task.value
		lock.withLock {
			_ = inFlight.removeValue(forKey: name)
		}
		return result
	}
}

struct CrosshairStageBackground: View {
	let style: CrosshairPreviewBackground
	@State private var loadedImage: UIImage?
	
	var body: some View {
		Group {
			if let imageName = style.bundledImageName {
				if let uiImage = loadedImage ?? CrosshairBackgroundImageCache.shared.cachedImage(named: imageName) {
					Image(uiImage: uiImage)
						.resizable()
						.scaledToFit()
						.frame(maxWidth: .infinity, maxHeight: .infinity)
				} else {
					Color(white: 0.16)
				}
			} else {
				switch style {
				case .light:
					Color(white: 0.90)
				case .grid:
					ZStack {
						Color(white: 0.16)
						Canvas { context, size in
							guard size.width > 0, size.height > 0 else { return }
							let step: CGFloat = 18
							let centerX = size.width / 2
							let centerY = size.height / 2
							let maxStepsX = Int(floor(centerX / step))
							let maxStepsY = Int(floor(centerY / step))
							var path = Path()
							for index in -maxStepsX...maxStepsX {
								let x = centerX + CGFloat(index) * step
								path.move(to: CGPoint(x: x, y: 0))
								path.addLine(to: CGPoint(x: x, y: size.height))
							}
							for index in -maxStepsY...maxStepsY {
								let y = centerY + CGFloat(index) * step
								path.move(to: CGPoint(x: 0, y: y))
								path.addLine(to: CGPoint(x: size.width, y: y))
							}
							context.stroke(path, with: .color(Color.white.opacity(Double(0.06))), lineWidth: 1)
						}
					}
					.frame(maxWidth: .infinity, maxHeight: .infinity)
				default:
					Color(white: 0.14)
				}
			}
		}
		.task(id: style.bundledImageName) {
			guard let imageName = style.bundledImageName else {
				loadedImage = nil
				return
			}
			if let cached = CrosshairBackgroundImageCache.shared.cachedImage(named: imageName) {
				loadedImage = cached
				return
			}
			let decoded = await CrosshairBackgroundImageCache.shared.loadImage(named: imageName)
			guard !Task.isCancelled else { return }
			loadedImage = decoded
		}
	}
}

extension CrosshairPreviewBackground {
	static let quickSwitcherCases: [CrosshairPreviewBackground] = [
		.dark,
		.light,
		.vcrdbDefault,
		.vcrdbYellow,
		.vcrdbGrass,
		.vcrdbSky,
	]
}

struct CrosshairQuickBackgroundStrip: View {
	@Binding var selectedBackground: CrosshairPreviewBackground
	var onOpenAll: () -> Void
	
	var body: some View {
		ScrollView(.horizontal, showsIndicators: false) {
			HStack(spacing: 6) {
				ForEach(CrosshairPreviewBackground.quickSwitcherCases) { bg in
					let isActive = selectedBackground == bg
					Button {
						selectedBackground = bg
					} label: {
						Text(bg.localizedTitle)
							.font(.caption2.weight(.semibold))
							.foregroundStyle(isActive ? Color.white : Color.accentColor)
							.padding(.horizontal, 10)
							.padding(.vertical, 6)
							.background(
								isActive ? Color.accentColor : Color.accentColor.opacity(Double(0.13)),
								in: Capsule()
							)
					}
					.buttonStyle(.plain)
				}
				
				Button(action: onOpenAll) {
					Label("All", systemImage: "photo.on.rectangle")
						.font(.caption2.weight(.semibold))
						.foregroundStyle(.secondary)
						.padding(.horizontal, 10)
						.padding(.vertical, 6)
						.background(Color.tertiaryGroupedBackground, in: Capsule())
				}
				.buttonStyle(.plain)
			}
			.padding(.vertical, 2)
		}
	}
}

struct CrosshairBackgroundPickerSheet: View {
	@Binding var selectedBackground: CrosshairPreviewBackground
	let previewLayer: CrosshairLayerSettings
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	
	private let columns = [
		GridItem(.flexible(), spacing: 10),
		GridItem(.flexible(), spacing: 10),
		GridItem(.flexible(), spacing: 10),
	]
	
	var body: some View {
		ScrollView {
			LazyVGrid(columns: columns, spacing: 10) {
				ForEach(CrosshairPreviewBackground.allCases) { bg in
					let isSelected = bg == selectedBackground
					Button {
						selectedBackground = bg
						dismiss()
					} label: {
						VStack(spacing: 6) {
							ZStack(alignment: .topTrailing) {
								CrosshairStageBackground(style: bg)
									.zIndex(0)
								CrosshairCanvasView(layer: previewLayer, scale: 1.5)
									.frame(maxWidth: .infinity, maxHeight: .infinity)
									.zIndex(1)
								if isSelected {
									Image(systemName: "checkmark.circle.fill")
										.font(.caption)
										.foregroundStyle(.white, Color.accentColor)
										.padding(5)
										.zIndex(2)
								}
							}
							.aspectRatio(1, contentMode: .fit)
							.clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
							
							Text(bg.localizedTitle)
								.font(.caption.weight(isSelected ? .semibold : .regular))
								.foregroundStyle(isSelected ? Color.accentColor : .primary)
								.lineLimit(1)
						}
						.padding(6)
						.reconSurface(
							radius: AppRadius.largeCard,
							colorScheme: colorScheme,
							accentTint: isSelected ? .accentColor : nil
						)
						.overlay(
							RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
								.strokeBorder(isSelected ? Color.accentColor : Color.clear, lineWidth: 1.5)
						)
					}
					.buttonStyle(.reconCardPress)
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Preview Background")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .cancellationAction) {
				Button("Done") { dismiss() }
			}
		}
	}
}
