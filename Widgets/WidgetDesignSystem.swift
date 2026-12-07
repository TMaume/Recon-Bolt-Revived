import SwiftUI
import WidgetKit
import ReconBoltCore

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

// MARK: - Surface & Chrome Primitives

struct WidgetCanvasBackground: View {
	var ambientColor: Color?
	var ambientOpacity: Double = Double(0.22)
	var center: UnitPoint = .topLeading
	var radius: CGFloat = 190
	
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.widgetAccentColor) private var widgetAccent
	
	var body: some View {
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

struct WidgetInnerCard<Content: View>: View {
	var radius: CGFloat = WidgetLayout.cardRadius
	var ambientTint: Color? = nil
	var borderTint: Color? = nil
	var borderWidth: CGFloat = 0.75
	var isElevated: Bool = false
	@ViewBuilder var content: () -> Content
	
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
		content()
			.background {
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
						color: colorScheme == .light ? .black.opacity(0.04) : .clear,
						radius: 6, x: 0, y: 2
					)
			}
			.overlay {
				if let borderTint {
					shape.strokeBorder(borderTint, lineWidth: borderWidth)
				} else {
					shape.strokeBorder(
						LinearGradient(
							colors: colorScheme == .dark
								? [Color.white.opacity(0.14), Color.white.opacity(0.03)]
								: [Color.black.opacity(0.08), Color.black.opacity(0.03)],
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
		HStack(spacing: isSmall ? 5 : 6) {
			Image(systemName: icon)
				.font(.system(size: 10, weight: .bold))
				.foregroundStyle(resolvedColor)
				.frame(width: 18, height: 18)
				.background(resolvedColor.opacity(0.16), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
			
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
	
	var body: some View {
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
		.foregroundStyle(color)
		.padding(.horizontal, 6)
		.padding(.vertical, 2.5)
		.background(color.opacity(0.15), in: Capsule())
		.fixedSize(horizontal: true, vertical: false)
	}
}

struct WidgetKPIBox: View {
	let label: LocalizedStringKey
	let value: String
	let color: Color
	
	var body: some View {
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
					.foregroundStyle(color)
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
	
	var body: some View {
		VStack(spacing: 8) {
			Image(systemName: "exclamationmark.triangle.fill")
				.font(.system(size: 16, weight: .bold))
				.foregroundStyle(widgetAccent)
				.frame(width: 32, height: 32)
				.background(widgetAccent.opacity(0.16), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
			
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
			.background(Color.tertiaryGroupedBackground, in: Capsule())
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
		.padding(12)
	}
}

struct WidgetEmptyStateView: View {
	let icon: String
	let headerTitle: LocalizedStringKey
	let title: LocalizedStringKey
	let subtitle: LocalizedStringKey
	
	@Environment(\.widgetAccentColor) private var widgetAccent
	
	var body: some View {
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
