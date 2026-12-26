import ReconBoltWidgetCore
import SwiftUI

struct CommunitySupportPromptView: View {
	@ObservedObject var manager: CommunitySupportPromptManager
	@Environment(\.openURL) private var openURL
	@Environment(\.colorScheme) private var colorScheme
	
	private var currentAppIcon: AppIcon {
		let key = UIApplication.shared.alternateIconName
		return AppIcon.all.first { $0.key == key } ?? .default
	}
	
	var body: some View {
		ZStack {
			Color.black.opacity(Double(colorScheme == .dark ? 0.42 : 0.25))
				.ignoresSafeArea()
			
			VStack(spacing: 18) {
				VStack(spacing: 10) {
					AppIcon.Thumbnail(icon: currentAppIcon, size: 64)
					
					Text("Enjoying Recon Bolt?")
						.font(.title3.weight(.bold))
						.multilineTextAlignment(.center)
						.foregroundStyle(.primary)
					
					Text("Recon Bolt is free and open-source. Support the project by starring it on GitHub or joining our Discord community.")
						.font(.subheadline)
						.multilineTextAlignment(.center)
						.foregroundStyle(.secondary)
						.fixedSize(horizontal: false, vertical: true)
				}
				
				VStack(spacing: 10) {
					Button {
						AppHaptics.impact(.light)
						manager.handlePrimaryEngagement(
							openURL: openURL,
							destination: CommunitySupportPromptManager.githubURL
						)
					} label: {
						HStack(spacing: 8) {
							Image(systemName: "star.fill")
							Text("Star on GitHub")
						}
						.font(.body.weight(.semibold))
						.frame(maxWidth: .infinity)
					}
					.modifier(LiquidGlassProminentButtonModifier())
					
					Button {
						AppHaptics.impact(.light)
						manager.handlePrimaryEngagement(
							openURL: openURL,
							destination: CommunitySupportPromptManager.discordURL
						)
					} label: {
						HStack(spacing: 8) {
							Image(systemName: "bubble.left.and.bubble.right.fill")
								.foregroundStyle(Color(red: Double(0.345), green: Double(0.396), blue: Double(0.949)))
							Text("Join Discord")
								.foregroundStyle(.primary)
						}
						.font(.body.weight(.semibold))
						.frame(maxWidth: .infinity)
					}
					.modifier(LiquidGlassSecondaryButtonModifier())
					
					Button {
						manager.handleDismiss()
					} label: {
						Text("No Thanks")
							.font(.body.weight(.medium))
							.foregroundStyle(.secondary)
							.frame(maxWidth: .infinity)
					}
					.modifier(LiquidGlassSecondaryButtonModifier())
				}
			}
			.padding(22)
			.frame(maxWidth: 310)
			.modifier(LiquidGlassCardSurfaceModifier(cornerRadius: 28, colorScheme: colorScheme))
			.padding(.horizontal, 28)
		}
	}
}

private struct LiquidGlassCardSurfaceModifier: ViewModifier {
	let cornerRadius: CGFloat
	let colorScheme: ColorScheme
	
	func body(content: Content) -> some View {
		if #available(iOS 26.0, *) {
			content
				.glassEffect(.regular, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
		} else {
			content
				.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
				.overlay(
					RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
						.strokeBorder(Color.primary.opacity(Double(0.14)), lineWidth: 0.75)
				)
				.shadow(color: .black.opacity(Double(0.24)), radius: 24, x: 0, y: 10)
		}
	}
}

private struct LiquidGlassProminentButtonModifier: ViewModifier {
	func body(content: Content) -> some View {
		if #available(iOS 26.0, *) {
			content
				.buttonStyle(.glassProminent)
				.controlSize(.large)
		} else {
			content
				.buttonStyle(.borderedProminent)
				.buttonBorderShape(.capsule)
				.controlSize(.large)
		}
	}
}

private struct LiquidGlassSecondaryButtonModifier: ViewModifier {
	func body(content: Content) -> some View {
		if #available(iOS 26.0, *) {
			content
				.buttonStyle(.glass)
				.controlSize(.large)
		} else {
			content
				.buttonStyle(.bordered)
				.buttonBorderShape(.capsule)
				.controlSize(.large)
		}
	}
}
