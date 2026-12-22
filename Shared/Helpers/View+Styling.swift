import SwiftUI

extension View {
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

struct ReconCardPressStyle: ButtonStyle {
	func makeBody(configuration: Configuration) -> some View {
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

extension ButtonStyle where Self == ReconCardPressStyle {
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

struct ReconSectionHeader<Trailing: View>: View {
	let title: LocalizedStringKey
	var systemImage: String? = nil
	var tint: Color = .accentColor
	@ViewBuilder var trailing: () -> Trailing
	
	init(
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
	
	var body: some View {
		HStack(spacing: 6) {
			if let systemImage {
				Image(systemName: systemImage)
					.scaledFont(size: 11, weight: .bold, relativeTo: .caption2)
					.foregroundStyle(tint)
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

extension ReconSectionHeader where Trailing == EmptyView {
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

struct ReconSegmentedBar<Option: Hashable & Identifiable>: View {
	let options: [Option]
	@Binding var selection: Option
	var isScrollable: Bool = false
	var label: (Option) -> String
	var icon: (Option) -> String? = { _ in nil }
	var badgeDotColor: (Option) -> Color? = { _ in nil }
	
	@Namespace private var pillNamespace
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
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

struct ReconMetricTile: View {
	let icon: String
	let title: LocalizedStringKey
	let value: String
	var iconColor: Color = .accentColor
	var valueColor: Color = .primary
	var deltaText: String? = nil
	var deltaColor: Color = .secondary
	var subtitle: String? = nil
	var ambientTint: Color? = nil
	
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			HStack(spacing: 6) {
				Image(systemName: icon)
					.scaledFont(size: 11, weight: .bold, relativeTo: .caption2, maxSize: 15)
					.foregroundStyle(iconColor)
					.frame(width: 22, height: 22)
					.background(iconColor.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
				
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
						shape
							.fill(
								LinearGradient(
									colors: [
										accentTint.opacity(colorScheme == .dark ? Double(0.18) : Double(0.09)),
										.clear
									],
									startPoint: .topLeading,
									endPoint: .bottomTrailing
								)
							)
							.allowsHitTesting(false)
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
