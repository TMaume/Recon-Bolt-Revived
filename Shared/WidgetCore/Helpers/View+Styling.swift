import SwiftUI

public extension View {
	func roundedAndStroked(cornerRadius: CGFloat) -> some View {
		roundedAndStroked(Color.separator, cornerRadius: cornerRadius)
	}
	
	@ViewBuilder
	func roundedAndStroked<S: ShapeStyle>(
		_ style: S,
		cornerRadius: CGFloat,
		lineWidth: CGFloat = 1,
		shouldInset: Bool = false
	) -> some View {
		let difference = shouldInset ? lineWidth : 0
		
		self
			.padding(difference)
			.clipShape(RoundedRectangle(cornerRadius: max(0, cornerRadius - difference), style: .continuous))
			.overlay(
				RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
					.strokeBorder(style, lineWidth: lineWidth)
			)
	}
}

// MARK: - Tactical Editorial UI Primitives

public struct ReconCardPressStyle: ButtonStyle {
	public func makeBody(configuration: Configuration) -> some View {
		configuration.label
			.overlay {
				if configuration.isPressed {
					Color.primary.opacity(Double(0.05))
				}
			}
			.scaleEffect(configuration.isPressed ? 0.985 : 1)
			.animation(.spring(response: Double(0.24), dampingFraction: Double(0.78)), value: configuration.isPressed)
	}
}

public extension ButtonStyle where Self == ReconCardPressStyle {
	static var reconCardPress: ReconCardPressStyle { .init() }
}

public struct ReconAmbientWash: View {
	public var color: Color
	public var opacity: Double = Double(0.16)
	public var center: UnitPoint = .topLeading
	public var radius: CGFloat = 160
	
	public init(
		color: Color,
		opacity: Double = Double(0.16),
		center: UnitPoint = .topLeading,
		radius: CGFloat = 160
	) {
		self.color = color
		self.opacity = opacity
		self.center = center
		self.radius = radius
	}
	
	public var body: some View {
		RadialGradient(
			colors: [color.opacity(opacity), .clear],
			center: center,
			startRadius: 4,
			endRadius: radius
		)
		.allowsHitTesting(false)
	}
}

public struct ReconSectionHeader<Trailing: View>: View {
	public let title: LocalizedStringKey
	public var systemImage: String? = nil
	public var tint: Color = .accentColor
	@ViewBuilder public var trailing: () -> Trailing
	@Environment(\.appAccent) private var appAccent
	
	public init(
		_ title: LocalizedStringKey,
		systemImage: String? = nil,
		tint: Color = .accentColor,
		@ViewBuilder trailing: @escaping () -> Trailing
	) {
		self.title = title
		self.systemImage = systemImage
		self.tint = tint
		self.trailing = trailing
	}
	
	public var body: some View {
		HStack(spacing: 6) {
			if let systemImage {
				Image(systemName: systemImage)
					.scaledFont(size: 11, weight: .bold, relativeTo: .caption2)
					.foregroundStyle(tint == .accentColor ? appAccent : tint)
			}
			Text(title)
				.scaledFont(size: 11, weight: .bold, relativeTo: .caption2)
				.tracking(1.3)
				.textCase(.uppercase)
				.foregroundStyle(.secondary)
			Spacer(minLength: 8)
			trailing()
		}
		.padding(.horizontal, 4)
	}
}

public extension ReconSectionHeader where Trailing == EmptyView {
	init(
		_ title: LocalizedStringKey,
		systemImage: String? = nil,
		tint: Color = .accentColor
	) {
		self.init(title, systemImage: systemImage, tint: tint) {
			EmptyView()
		}
	}
}

public struct ReconSegmentedBar<Option: Hashable & Identifiable>: View {
	public let options: [Option]
	@Binding public var selection: Option
	public var isScrollable: Bool = false
	public var label: (Option) -> String
	public var icon: (Option) -> String? = { _ in nil }
	public var badgeDotColor: (Option) -> Color? = { _ in nil }
	
	@Namespace private var pillNamespace
	@Environment(\.colorScheme) private var colorScheme
	
	public init(
		options: [Option],
		selection: Binding<Option>,
		isScrollable: Bool = false,
		label: @escaping (Option) -> String,
		icon: @escaping (Option) -> String? = { _ in nil },
		badgeDotColor: @escaping (Option) -> Color? = { _ in nil }
	) {
		self.options = options
		self._selection = selection
		self.isScrollable = isScrollable
		self.label = label
		self.icon = icon
		self.badgeDotColor = badgeDotColor
	}
	
	public var body: some View {
		Group {
			if isScrollable {
				ScrollViewReader { proxy in
					ScrollView(.horizontal, showsIndicators: false) {
						barContent(proxy: proxy)
							.padding(4)
					}
				}
			} else {
				barContent(proxy: nil)
					.padding(4)
			}
		}
		.background(Color.tertiaryGroupedBackground, in: Capsule())
		.overlay {
			Capsule()
				.strokeBorder(
					LinearGradient(
						colors: colorScheme == .dark
							? [Color.white.opacity(Double(0.12)), Color.white.opacity(Double(0.03))]
							: [Color.black.opacity(Double(0.07)), Color.black.opacity(Double(0.02))],
						startPoint: .top,
						endPoint: .bottom
					),
					lineWidth: 0.75
				)
		}
	}
	
	private func barContent(proxy: ScrollViewProxy?) -> some View {
		HStack(spacing: 4) {
			ForEach(options) { option in
				let isSelected = selection == option
				Button {
					withAnimation(.spring(response: Double(0.28), dampingFraction: Double(0.84))) {
						selection = option
					}
					if let proxy {
						withAnimation(.easeInOut(duration: Double(0.22))) {
							proxy.scrollTo(option.id, anchor: .center)
						}
					}
				} label: {
					HStack(spacing: 5) {
						if let dotColor = badgeDotColor(option) {
							Circle()
								.fill(dotColor)
								.frame(width: 6, height: 6)
						} else if let symbol = icon(option) {
							Image(systemName: symbol)
								.font(.caption.weight(.semibold))
						}
						Text(label(option))
							.font(.subheadline.weight(isSelected ? .semibold : .medium))
							.lineLimit(1)
					}
					.foregroundStyle(isSelected ? Color.primary : Color.secondary)
					.frame(maxWidth: isScrollable ? nil : .infinity)
					.padding(.horizontal, isScrollable ? 14 : 8)
					.padding(.vertical, 8)
					.background {
						if isSelected {
							Capsule()
								.fill(Color.elevatedSegmentThumb)
								.overlay {
									Capsule()
										.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.5)
								}
								.shadow(
									color: colorScheme == .light ? .black.opacity(Double(0.08)) : .clear,
									radius: 4, x: 0, y: 2
								)
								.matchedGeometryEffect(id: "reconSegment", in: pillNamespace)
						}
					}
					.contentShape(Capsule())
				}
				.buttonStyle(.plain)
				.id(option.id)
			}
		}
	}
}

public struct ReconMetricTile: View {
	public let icon: String
	public let title: LocalizedStringKey
	public let value: String
	public var iconColor: Color = .accentColor
	public var valueColor: Color = .primary
	public var deltaText: String? = nil
	public var deltaColor: Color = .secondary
	public var subtitle: String? = nil
	public var ambientTint: Color? = nil
	
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	public init(
		icon: String,
		title: LocalizedStringKey,
		value: String,
		iconColor: Color = .accentColor,
		valueColor: Color = .primary,
		deltaText: String? = nil,
		deltaColor: Color = .secondary,
		subtitle: String? = nil,
		ambientTint: Color? = nil
	) {
		self.icon = icon
		self.title = title
		self.value = value
		self.iconColor = iconColor
		self.valueColor = valueColor
		self.deltaText = deltaText
		self.deltaColor = deltaColor
		self.subtitle = subtitle
		self.ambientTint = ambientTint
	}
	
	public var body: some View {
		let resolvedIconColor = iconColor == .accentColor ? appAccent : iconColor
		VStack(alignment: .leading, spacing: 8) {
			HStack(spacing: 6) {
				Image(systemName: icon)
					.scaledFont(size: 11, weight: .bold, relativeTo: .caption2, maxSize: 15)
					.foregroundStyle(resolvedIconColor)
					.frame(width: 22, height: 22)
					.background(resolvedIconColor.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
				
				Text(title)
					.scaledFont(size: 10.5, weight: .bold, relativeTo: .caption2, maxSize: 14)
					.tracking(0.8)
					.textCase(.uppercase)
					.foregroundStyle(.secondary)
					.lineLimit(1)
					.minimumScaleFactor(0.8)
				
				Spacer(minLength: 0)
			}
			
			HStack(alignment: .firstTextBaseline, spacing: 6) {
				Text(value)
					.font(.system(size: 22, weight: .heavy, design: .rounded))
					.monospacedDigit()
					.foregroundStyle(valueColor)
					.lineLimit(1)
					.minimumScaleFactor(0.7)
				
				if let deltaText {
					Text(deltaText)
						.font(.caption2.weight(.bold).monospacedDigit())
						.foregroundStyle(deltaColor)
						.padding(.horizontal, 6)
						.padding(.vertical, 2)
						.background(deltaColor.opacity(Double(0.14)), in: Capsule())
						.lineLimit(1)
				}
			}
			
			if let subtitle, !subtitle.isEmpty {
				Text(subtitle)
					.font(.caption2.monospacedDigit())
					.foregroundStyle(.secondary)
					.lineLimit(1)
			}
		}
		.padding(12)
		.frame(maxWidth: .infinity, alignment: .leading)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: ambientTint)
	}
}

public extension View {
	func reconSurface(
		radius: CGFloat = AppRadius.card,
		colorScheme: ColorScheme,
		accentTint: Color? = nil,
		isElevated: Bool = false
	) -> some View {
		let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
		let baseColor = isElevated ? Color.tertiaryGroupedBackground : Color.secondaryGroupedBackground
		return cardStroke(radius, colorScheme: colorScheme)
			.background {
				ZStack {
					shape
						.fill(baseColor)
						.shadow(
							color: colorScheme == .light ? .black.opacity(Double(0.05)) : .clear,
							radius: 6, x: 0, y: 2
						)
					if let accentTint {
						ReconSurfaceAccentOverlay(
							shape: shape,
							accentTint: accentTint,
							colorScheme: colorScheme
						)
					}
				}
			}
	}
	
	func scaledFont(
		size: CGFloat,
		weight: Font.Weight = .regular,
		design: Font.Design = .default,
		relativeTo textStyle: Font.TextStyle = .caption2,
		maxSize: CGFloat? = nil,
		monospacedDigit: Bool = false,
		monospaced: Bool = false
	) -> some View {
		modifier(
			ScaledFontModifier(
				size: size,
				weight: weight,
				design: design,
				relativeTo: textStyle,
				maxSize: maxSize,
				monospacedDigit: monospacedDigit,
				monospaced: monospaced
			)
		)
	}
}

private struct ReconSurfaceAccentOverlay: View {
	let shape: RoundedRectangle
	let accentTint: Color
	let colorScheme: ColorScheme
	@Environment(\.appAccent) private var appAccent
	
	var body: some View {
		let resolved = accentTint == .accentColor ? appAccent : accentTint
		shape
			.fill(
				LinearGradient(
					colors: [
						resolved.opacity(colorScheme == .dark ? Double(0.18) : Double(0.09)),
						.clear
					],
					startPoint: .topLeading,
					endPoint: .bottomTrailing
				)
			)
			.allowsHitTesting(false)
	}
}

private struct ScaledFontModifier: ViewModifier {
	@ScaledMetric private var size: CGFloat
	private let maxSize: CGFloat?
	private let weight: Font.Weight
	private let design: Font.Design
	private let monospacedDigit: Bool
	private let monospaced: Bool
	
	init(
		size: CGFloat,
		weight: Font.Weight = .regular,
		design: Font.Design = .default,
		relativeTo textStyle: Font.TextStyle = .caption2,
		maxSize: CGFloat? = nil,
		monospacedDigit: Bool = false,
		monospaced: Bool = false
	) {
		self._size = ScaledMetric(wrappedValue: size, relativeTo: textStyle)
		self.maxSize = maxSize
		self.weight = weight
		self.design = design
		self.monospacedDigit = monospacedDigit
		self.monospaced = monospaced
	}
	
	func body(content: Content) -> some View {
		let resolvedSize = maxSize.map { min(size, $0) } ?? size
		var font = Font.system(size: resolvedSize, weight: weight, design: design)
		if monospacedDigit {
			font = font.monospacedDigit()
		}
		if monospaced {
			font = font.monospaced()
		}
		return content.font(font)
	}
}

// MARK: - Per-Row Grouped Card Chrome for Lazy Lists

public enum ReconGroupedRowPosition: Hashable, Sendable {
	case single
	case top
	case middle
	case bottom
	
	public static func forIndex(_ index: Int, count: Int) -> Self {
		if count <= 1 { return .single }
		if index == 0 { return .top }
		if index == count - 1 { return .bottom }
		return .middle
	}
	
	public var roundTop: Bool { self == .single || self == .top }
	public var roundBottom: Bool { self == .single || self == .bottom }
}

public struct ReconGroupedRowShape: Shape {
	public let position: ReconGroupedRowPosition
	public let radius: CGFloat
	
	public init(position: ReconGroupedRowPosition, radius: CGFloat = AppRadius.largeCard) {
		self.position = position
		self.radius = radius
	}
	
	public func path(in rect: CGRect) -> Path {
		let clamped = min(radius, min(rect.width, rect.height) / 2)
		let tl: CGFloat = position.roundTop ? clamped : 0
		let tr: CGFloat = position.roundTop ? clamped : 0
		let br: CGFloat = position.roundBottom ? clamped : 0
		let bl: CGFloat = position.roundBottom ? clamped : 0
		
		var path = Path()
		path.move(to: CGPoint(x: rect.minX + tl, y: rect.minY))
		path.addLine(to: CGPoint(x: rect.maxX - tr, y: rect.minY))
		if tr > 0 {
			path.addArc(
				center: CGPoint(x: rect.maxX - tr, y: rect.minY + tr),
				radius: tr,
				startAngle: .degrees(Double(-90)),
				endAngle: .degrees(Double(0)),
				clockwise: false
			)
		}
		path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - br))
		if br > 0 {
			path.addArc(
				center: CGPoint(x: rect.maxX - br, y: rect.maxY - br),
				radius: br,
				startAngle: .degrees(Double(0)),
				endAngle: .degrees(Double(90)),
				clockwise: false
			)
		}
		path.addLine(to: CGPoint(x: rect.minX + bl, y: rect.maxY))
		if bl > 0 {
			path.addArc(
				center: CGPoint(x: rect.minX + bl, y: rect.maxY - bl),
				radius: bl,
				startAngle: .degrees(Double(90)),
				endAngle: .degrees(Double(180)),
				clockwise: false
			)
		}
		path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + tl))
		if tl > 0 {
			path.addArc(
				center: CGPoint(x: rect.minX + tl, y: rect.minY + tl),
				radius: tl,
				startAngle: .degrees(Double(180)),
				endAngle: .degrees(Double(270)),
				clockwise: false
			)
		}
		path.closeSubpath()
		return path
	}
}

public struct ReconGroupedRowBorderShape: Shape {
	public let position: ReconGroupedRowPosition
	public let radius: CGFloat
	
	public init(position: ReconGroupedRowPosition, radius: CGFloat = AppRadius.largeCard) {
		self.position = position
		self.radius = radius
	}
	
	public func path(in rect: CGRect) -> Path {
		let inset: CGFloat = 0.375
		let rRect = rect.insetBy(dx: inset, dy: inset)
		let clamped = min(radius, min(rRect.width, rRect.height) / 2)
		var path = Path()
		
		switch position {
		case .single:
			return RoundedRectangle(cornerRadius: clamped, style: .continuous).path(in: rRect)
		case .top:
			path.move(to: CGPoint(x: rRect.minX, y: rRect.maxY))
			path.addLine(to: CGPoint(x: rRect.minX, y: rRect.minY + clamped))
			path.addArc(
				center: CGPoint(x: rRect.minX + clamped, y: rRect.minY + clamped),
				radius: clamped,
				startAngle: .degrees(Double(180)),
				endAngle: .degrees(Double(270)),
				clockwise: false
			)
			path.addLine(to: CGPoint(x: rRect.maxX - clamped, y: rRect.minY))
			path.addArc(
				center: CGPoint(x: rRect.maxX - clamped, y: rRect.minY + clamped),
				radius: clamped,
				startAngle: .degrees(Double(270)),
				endAngle: .degrees(Double(0)),
				clockwise: false
			)
			path.addLine(to: CGPoint(x: rRect.maxX, y: rRect.maxY))
		case .middle:
			path.move(to: CGPoint(x: rRect.minX, y: rRect.minY))
			path.addLine(to: CGPoint(x: rRect.minX, y: rRect.maxY))
			path.move(to: CGPoint(x: rRect.maxX, y: rRect.minY))
			path.addLine(to: CGPoint(x: rRect.maxX, y: rRect.maxY))
		case .bottom:
			path.move(to: CGPoint(x: rRect.maxX, y: rRect.minY))
			path.addLine(to: CGPoint(x: rRect.maxX, y: rRect.maxY - clamped))
			path.addArc(
				center: CGPoint(x: rRect.maxX - clamped, y: rRect.maxY - clamped),
				radius: clamped,
				startAngle: .degrees(Double(0)),
				endAngle: .degrees(Double(90)),
				clockwise: false
			)
			path.addLine(to: CGPoint(x: rRect.minX + clamped, y: rRect.maxY))
			path.addArc(
				center: CGPoint(x: rRect.minX + clamped, y: rRect.maxY - clamped),
				radius: clamped,
				startAngle: .degrees(Double(90)),
				endAngle: .degrees(Double(180)),
				clockwise: false
			)
			path.addLine(to: CGPoint(x: rRect.minX, y: rRect.minY))
		}
		return path
	}
}

public extension View {
	func reconGroupedRow(
		position: ReconGroupedRowPosition,
		radius: CGFloat = AppRadius.largeCard,
		colorScheme: ColorScheme,
		dividerLeadingInset: CGFloat = 14,
		showsDivider: Bool = true
	) -> some View {
		let borderColor = colorScheme == .dark
			? Color.white.opacity(Double(0.11))
			: Color.black.opacity(Double(0.07))
		
		return background(
			Color.secondaryGroupedBackground,
			in: ReconGroupedRowShape(position: position, radius: radius)
		)
		.overlay {
			ReconGroupedRowBorderShape(position: position, radius: radius)
				.stroke(borderColor, lineWidth: 0.75)
		}
		.overlay(alignment: .bottom) {
			if showsDivider && !position.roundBottom {
				Divider()
					.opacity(Double(0.22))
					.padding(.leading, dividerLeadingInset)
			}
		}
	}
}
