import SwiftUI
import WidgetKit
import ReconBoltWidgetCore

// MARK: - Accent Environment

private struct WidgetAccentColorKey: EnvironmentKey {
	static let defaultValue: Color = AppSettings.defaultAccentColor
}

extension EnvironmentValues {
	var widgetAccentColor: Color {
		get { self[WidgetAccentColorKey.self] }
		set { self[WidgetAccentColorKey.self] = newValue }
	}
}

// MARK: - WidgetKit iOS 16 / 17+ Compatibility

extension WidgetConfiguration {
	func reconWidgetConfiguration() -> some WidgetConfiguration {
		if #available(iOS 17.0, *) {
			return contentMarginsDisabled()
		} else {
			return self
		}
	}
}

extension View {
	@ViewBuilder
	func reconWidgetBackground<Background: View>(
		@ViewBuilder _ background: @escaping () -> Background
	) -> some View {
		if #available(iOS 17.0, *) {
			containerBackground(for: .widget, content: background)
		} else {
			self.background(background())
		}
	}
}

// MARK: - Widget Concentric Corner & Padding Tokens

enum WidgetLayout {
	static let outerPaddingSmall: CGFloat = 10
	static let outerPadding: CGFloat = 11
	/// Concentric with system widget corners (~24–25 pt) at 10–11 pt outer inset.
	static let cardRadius: CGFloat = 15
	static let compactRadius: CGFloat = 13
}

extension Image {
	@ViewBuilder
	func widgetFullColorInAccented() -> some View {
		if #available(iOS 18.0, *) {
			self.widgetAccentedRenderingMode(.fullColor)
		} else {
			self
		}
	}
}

extension View {
	func reconAccentable(_ isAccentable: Bool = true) -> some View {
		widgetAccentable(isAccentable)
	}
}

struct WidgetFullColorSwatch: View {
	let color: Color
	
	@Environment(\.widgetRenderingMode) private var renderingMode
	
	var body: some View {
		if renderingMode == .accented, let image = Self.swatchImage(for: color) {
			Image(uiImage: image)
				.resizable()
				.widgetFullColorInAccented()
		} else {
			Rectangle().fill(color)
		}
	}
	
	private static let cache: NSCache<NSString, UIImage> = {
		let cache = NSCache<NSString, UIImage>()
		cache.countLimit = 32
		return cache
	}()
	
	private static func swatchImage(for color: Color) -> UIImage? {
		let uiColor = UIColor(color)
		var r: CGFloat = 0
		var g: CGFloat = 0
		var b: CGFloat = 0
		var a: CGFloat = 0
		guard uiColor.getRed(&r, green: &g, blue: &b, alpha: &a) else { return nil }
		let key = "\(Int((r * 255).rounded()))_\(Int((g * 255).rounded()))_\(Int((b * 255).rounded()))_\(Int((a * 255).rounded()))" as NSString
		if let cached = cache.object(forKey: key) {
			return cached
		}
		let format = UIGraphicsImageRendererFormat()
		format.scale = 1
		format.opaque = false
		let rendered = UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1), format: format).image { ctx in
			uiColor.setFill()
			ctx.fill(CGRect(x: 0, y: 0, width: 1, height: 1))
		}
		cache.setObject(rendered, forKey: key)
		return rendered
	}
}

// MARK: - Surface & Chrome Primitives

struct WidgetCanvasBackground: View {
	var ambientColor: Color?
	var ambientOpacity: Double = Double(0.22)
	var center: UnitPoint = .topLeading
	var radius: CGFloat = 190
	
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.widgetAccentColor) private var widgetAccent
	@Environment(\.widgetRenderingMode) private var renderingMode
	
	var body: some View {
		if renderingMode == .accented {
			Color.clear
		} else {
			let tint = ambientColor ?? widgetAccent
			ZStack {
				Color.groupedBackground
				ReconAmbientWash(
					color: tint,
					opacity: colorScheme == .dark ? ambientOpacity : ambientOpacity * Double(0.6),
					center: center,
					radius: radius
				)
			}
		}
	}
}

struct WidgetInnerCard<Content: View>: View {
	var radius: CGFloat = WidgetLayout.cardRadius
	var ambientTint: Color? = nil
	var borderTint: Color? = nil
	var borderWidth: CGFloat = 0.75
	var isElevated: Bool = false
	@ViewBuilder var content: () -> Content
	
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.widgetRenderingMode) private var renderingMode
	
	var body: some View {
		let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
		let isAccented = renderingMode == .accented
		content()
			.background {
				if isAccented {
					shape.fill(Color.white.opacity(isElevated ? Double(0.14) : Double(0.08)))
				} else {
					shape
						.fill(isElevated ? Color.tertiaryGroupedBackground : Color.secondaryGroupedBackground)
						.overlay {
							if let ambientTint {
								ReconAmbientWash(
									color: ambientTint,
									opacity: colorScheme == .dark ? Double(0.18) : Double(0.10),
									center: .topLeading,
									radius: 130
								)
								.clipShape(shape)
							}
						}
						.shadow(
							color: colorScheme == .light ? .black.opacity(Double(0.04)) : .clear,
							radius: 6, x: 0, y: 2
						)
				}
			}
			.overlay {
				if isAccented {
					if let borderTint {
						WidgetFullColorSwatch(color: borderTint)
							.mask {
								shape.strokeBorder(lineWidth: borderWidth)
							}
					} else {
						shape.strokeBorder(Color.white.opacity(Double(0.18)), lineWidth: borderWidth)
					}
				} else if let borderTint {
					shape.strokeBorder(borderTint, lineWidth: borderWidth)
				} else {
					shape.strokeBorder(
						LinearGradient(
							colors: colorScheme == .dark
								? [Color.white.opacity(Double(0.14)), Color.white.opacity(Double(0.03))]
								: [Color.black.opacity(Double(0.08)), Color.black.opacity(Double(0.03))],
							startPoint: .top,
							endPoint: .bottom
						),
						lineWidth: borderWidth
					)
				}
			}
			.clipShape(shape)
	}
}

struct WidgetHeaderBar<Trailing: View>: View {
	let icon: String
	let title: LocalizedStringKey
	var iconColor: Color? = nil
	@ViewBuilder var trailing: () -> Trailing
	
	@Environment(\.widgetAccentColor) private var widgetAccent
	@Environment(\.widgetFamily) private var widgetFamily
	@Environment(\.widgetRenderingMode) private var renderingMode
	
	init(
		icon: String,
		title: LocalizedStringKey,
		iconColor: Color? = nil,
		@ViewBuilder trailing: @escaping () -> Trailing
	) {
		self.icon = icon
		self.title = title
		self.iconColor = iconColor
		self.trailing = trailing
	}
	
	var body: some View {
		let resolvedColor = iconColor ?? widgetAccent
		let isSmall = widgetFamily == .systemSmall
		let isAccented = renderingMode == .accented
		HStack(spacing: isSmall ? 5 : 6) {
			Image(systemName: icon)
				.font(.system(size: 10, weight: .bold))
				.foregroundStyle(isAccented ? Color.primary : resolvedColor)
				.reconAccentable(isAccented)
				.frame(width: 18, height: 18)
				.background((isAccented ? Color.white.opacity(Double(0.14)) : resolvedColor.opacity(Double(0.16))), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
			
			Text(title)
				.font(.system(size: 10, weight: .bold))
				.tracking(isSmall ? 0.6 : 1.0)
				.textCase(.uppercase)
				.foregroundStyle(.secondary)
				.lineLimit(1)
				.minimumScaleFactor(0.65)
				.allowsTightening(true)
			
			Spacer(minLength: 4)
			
			trailing()
				.fixedSize(horizontal: true, vertical: false)
		}
	}
}

extension WidgetHeaderBar where Trailing == EmptyView {
	init(icon: String, title: LocalizedStringKey, iconColor: Color? = nil) {
		self.init(icon: icon, title: title, iconColor: iconColor) {
			EmptyView()
		}
	}
}

struct WidgetBadgePill: View {
	let text: String
	var icon: String? = nil
	var color: Color
	
	@Environment(\.widgetRenderingMode) private var renderingMode
	
	var body: some View {
		let isAccented = renderingMode == .accented
		HStack(spacing: 3) {
			if let icon {
				Image(systemName: icon)
					.font(.system(size: 8.5, weight: .bold))
			}
			Text(text)
				.font(.system(size: 9.5, weight: .bold, design: .rounded))
				.monospacedDigit()
				.lineLimit(1)
		}
		.foregroundStyle(isAccented ? Color.primary : color)
		.reconAccentable(isAccented && color != .secondary)
		.padding(.horizontal, 6)
		.padding(.vertical, 2.5)
		.background((isAccented ? Color.white.opacity(Double(0.12)) : color.opacity(Double(0.15))), in: Capsule())
		.fixedSize(horizontal: true, vertical: false)
	}
}

struct WidgetKPIBox: View {
	let label: LocalizedStringKey
	let value: String
	let color: Color
	
	@Environment(\.widgetRenderingMode) private var renderingMode
	
	var body: some View {
		let isAccented = renderingMode == .accented
		WidgetInnerCard(radius: WidgetLayout.compactRadius) {
			VStack(alignment: .leading, spacing: 1) {
				Text(label)
					.font(.system(size: 8.5, weight: .semibold))
					.foregroundStyle(.secondary)
					.lineLimit(1)
					.minimumScaleFactor(0.7)
					.allowsTightening(true)
				Text(value)
					.font(.system(size: 11.5, weight: .heavy, design: .rounded))
					.monospacedDigit()
					.foregroundStyle(isAccented ? Color.primary : color)
					.reconAccentable(isAccented && color != .primary && color != .secondary)
					.lineLimit(1)
					.minimumScaleFactor(0.7)
					.allowsTightening(true)
			}
			.padding(.horizontal, 9)
			.padding(.vertical, 5)
			.frame(maxWidth: .infinity, alignment: .leading)
		}
	}
}

struct WidgetErrorStateView: View {
	let message: String
	let nextRefresh: Date
	
	@Environment(\.widgetAccentColor) private var widgetAccent
	@Environment(\.widgetRenderingMode) private var renderingMode
	@Environment(\.widgetFamily) private var widgetFamily
	
	var body: some View {
		switch widgetFamily {
		case .accessoryCircular:
			ZStack {
				AccessoryWidgetBackground()
				Image(systemName: "exclamationmark.triangle.fill")
					.font(.system(size: 18, weight: .bold))
			}
		case .accessoryInline:
			Label("Widget Error", systemImage: "exclamationmark.triangle.fill")
		case .accessoryRectangular:
			VStack(alignment: .leading, spacing: 2) {
				HStack(spacing: 4) {
					Image(systemName: "exclamationmark.triangle.fill")
						.font(.caption2.weight(.bold))
					Text("Error")
						.font(.caption2.weight(.heavy))
					Spacer(minLength: 0)
					Text(nextRefresh, format: .dateTime.hour().minute())
						.font(.caption2.monospacedDigit())
						.foregroundStyle(.secondary)
				}
				Text(message)
					.font(.caption2)
					.foregroundStyle(.secondary)
					.lineLimit(2)
					.minimumScaleFactor(0.8)
			}
			.frame(maxWidth: .infinity, alignment: .leading)
		default:
			let isAccented = renderingMode == .accented
			VStack(spacing: 8) {
				Image(systemName: "exclamationmark.triangle.fill")
					.font(.system(size: 16, weight: .bold))
					.foregroundStyle(widgetAccent)
					.reconAccentable()
					.frame(width: 32, height: 32)
					.background((isAccented ? Color.white.opacity(Double(0.12)) : widgetAccent.opacity(Double(0.16))), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
				
				Text(message)
					.font(.caption2.weight(.medium))
					.foregroundStyle(.secondary)
					.multilineTextAlignment(.center)
					.lineLimit(4)
				
				HStack(spacing: 4) {
					Image(systemName: "arrow.clockwise")
						.font(.system(size: 8.5, weight: .bold))
					Text(nextRefresh, format: .dateTime.hour().minute())
						.font(.system(size: 9.5, weight: .semibold).monospacedDigit())
				}
				.foregroundStyle(.secondary)
				.padding(.horizontal, 7)
				.padding(.vertical, 3)
				.background(isAccented ? Color.white.opacity(Double(0.12)) : Color.tertiaryGroupedBackground, in: Capsule())
			}
			.frame(maxWidth: .infinity, maxHeight: .infinity)
			.padding(12)
		}
	}
}

struct WidgetEmptyStateView: View {
	let icon: String
	let headerTitle: LocalizedStringKey
	let title: LocalizedStringKey
	let subtitle: LocalizedStringKey
	
	@Environment(\.widgetAccentColor) private var widgetAccent
	@Environment(\.widgetFamily) private var widgetFamily
	
	var body: some View {
		switch widgetFamily {
		case .accessoryCircular:
			ZStack {
				AccessoryWidgetBackground()
				Image(systemName: icon)
					.font(.system(size: 18, weight: .bold))
			}
		case .accessoryInline:
			Label(title, systemImage: icon)
		case .accessoryRectangular:
			VStack(alignment: .leading, spacing: 2) {
				HStack(spacing: 4) {
					Image(systemName: icon)
						.font(.caption2.weight(.bold))
					Text(title)
						.font(.caption2.weight(.heavy))
						.lineLimit(1)
						.minimumScaleFactor(0.8)
				}
				Text(subtitle)
					.font(.caption2)
					.foregroundStyle(.secondary)
					.lineLimit(2)
					.minimumScaleFactor(0.8)
			}
			.frame(maxWidth: .infinity, alignment: .leading)
		default:
			VStack(alignment: .leading, spacing: 8) {
				WidgetHeaderBar(icon: icon, title: headerTitle)
				
				Spacer(minLength: 0)
				
				WidgetInnerCard(ambientTint: widgetAccent) {
					VStack(alignment: .leading, spacing: 4) {
						Text(title)
							.font(.caption.weight(.bold))
							.foregroundStyle(.primary)
							.lineLimit(1)
						Text(subtitle)
							.font(.caption2)
							.foregroundStyle(.secondary)
							.lineLimit(2)
					}
					.frame(maxWidth: .infinity, alignment: .leading)
					.padding(10)
				}
			}
			.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
			.padding(12)
		}
	}
}
