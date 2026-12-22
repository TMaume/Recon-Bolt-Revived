import ReconBoltWidgetCore
import SwiftUI

struct SettingsHeroCard: View {
	let icon: String
	let title: LocalizedStringKey
	let subtitle: LocalizedStringKey
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		VStack(alignment: .leading, spacing: 12) {
			Image(systemName: icon)
				.font(.system(size: 20, weight: .semibold))
				.foregroundStyle(.tint)
				.frame(width: 44, height: 44)
				.background(Color.accentColor.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
			
			Text(title)
				.font(.title3.bold())
				.foregroundStyle(.primary)
			
			Text(subtitle)
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.fixedSize(horizontal: false, vertical: true)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(18)
		.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme, accentTint: .accentColor)
	}
}

struct SettingsCard<Content: View>: View {
	@ViewBuilder var content: Content
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		VStack(spacing: 0) {
			content
		}
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
}

struct SettingsSectionHeader: View {
	let title: LocalizedStringKey
	
	init(_ title: LocalizedStringKey) {
		self.title = title
	}
	
	var body: some View {
		Text(title)
			.scaledFont(size: 11.5, weight: .bold, relativeTo: .caption2)
			.tracking(1.1)
			.textCase(.uppercase)
			.foregroundStyle(.secondary)
			.frame(maxWidth: .infinity, alignment: .leading)
			.padding(.horizontal, 8)
			.padding(.top, 8)
	}
}

struct SettingsFooter: View {
	let text: LocalizedStringKey
	
	init(_ text: LocalizedStringKey) {
		self.text = text
	}
	
	var body: some View {
		Text(text)
			.font(.footnote)
			.foregroundStyle(.secondary)
			.frame(maxWidth: .infinity, alignment: .leading)
			.padding(.horizontal, 10)
	}
}

struct SettingsRowDivider: View {
	var leadingInset: CGFloat = 52
	
	var body: some View {
		Divider()
			.opacity(Double(0.25))
			.padding(.leading, leadingInset)
	}
}

struct SettingsToggleCard: View {
	let icon: String
	let title: LocalizedStringKey
	@Binding var isOn: Bool
	let footer: LocalizedStringKey
	
	var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			SettingsCard {
				Toggle(isOn: $isOn) {
					HStack(spacing: 14) {
						Image(systemName: icon)
							.font(.system(size: 18))
							.foregroundStyle(.tint)
							.frame(width: 24)
						
						Text(title)
							.font(.body)
							.foregroundStyle(.primary)
					}
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 12)
			}
			
			SettingsFooter(footer)
		}
	}
}

struct SettingsIconLabel: View {
	let icon: String
	let title: LocalizedStringKey
	var isDestructiveStyle: Bool = false
	var isDisabledAppearance: Bool = false
	
	var body: some View {
		let iconStyle: AnyShapeStyle = if isDisabledAppearance {
			AnyShapeStyle(.tertiary)
		} else if isDestructiveStyle {
			AnyShapeStyle(Color.valorantRed)
		} else {
			AnyShapeStyle(.tint)
		}
		
		let titleStyle: AnyShapeStyle = if isDisabledAppearance {
			AnyShapeStyle(.tertiary)
		} else if isDestructiveStyle {
			AnyShapeStyle(Color.valorantRed)
		} else {
			AnyShapeStyle(.primary)
		}
		
		HStack(spacing: 14) {
			Image(systemName: icon)
				.font(.system(size: 18))
				.foregroundStyle(iconStyle)
				.frame(width: 24)
			
			Text(title)
				.font(.body)
				.foregroundStyle(titleStyle)
		}
	}
}
