import SwiftUI

struct AppIconPicker: View {
	@ObservedObject var manager: AppIconManager
	@ObservedObject private var secretCodeManager = SecretCodeManager.shared
	@Environment(\.ownsProVersion) var ownsProVersion
	@Environment(\.colorScheme) private var colorScheme
	@State var selectionError: Error?
	
	var body: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 20) {
				SettingsHeroCard(
					icon: "app.badge.fill",
					title: "App Icon",
					subtitle: "Personalize how Recon Bolt appears on your Home Screen."
				)
				
				VStack(alignment: .leading, spacing: 8) {
					SettingsSectionHeader("Default Icons")
					SettingsCard {
						cell(for: .default)
						SettingsRowDivider(leadingInset: 94)
						cell(for: .revived)
						SettingsRowDivider(leadingInset: 94)
						cell(for: .og)
					}
				}
				
				VStack(alignment: .leading, spacing: 8) {
					SettingsSectionHeader("Tactical")
					SettingsCard {
						cell(for: .wrappedGold)
						SettingsRowDivider(leadingInset: 94)
						cell(for: .radarEmerald)
					}
					SettingsFooter("v2.6 Tactical & Wrapped editions built on the Recon Bolt silhouette.")
				}

				VStack(alignment: .leading, spacing: 8) {
					SettingsSectionHeader("Blueprint")
					SettingsCard {
						cell(for: .blueprintDark)
						SettingsRowDivider(leadingInset: 94)
						cell(for: .blueprintBlue)
					}
					SettingsFooter("Architectural v2.5 blueprint editions built on the classic Recon Bolt silhouette.")
				}
				
				VStack(alignment: .leading, spacing: 8) {
					SettingsSectionHeader("Overhaul")
					SettingsCard {
						cell(for: .stealthCrimson)
						SettingsRowDivider(leadingInset: 94)
						cell(for: .obsidianCrimson)
						SettingsRowDivider(leadingInset: 94)
						cell(for: .crimsonStats)
					}
					SettingsFooter("v2.4 Overhaul colorways built on the classic Recon Bolt icon.")
				}
				
				if !secretCodeManager.unlockedSecretIcons.isEmpty {
					VStack(alignment: .leading, spacing: 8) {
						SettingsSectionHeader("Secret")
						SettingsCard {
							ForEach(Array(secretCodeManager.unlockedSecretIcons.enumerated()), id: \.element.id) { index, icon in
								if index > 0 {
									SettingsRowDivider(leadingInset: 94)
								}
								cell(for: icon)
							}
						}
						SettingsFooter("Exclusive icons unlocked with secret codes.")
					}
				}
				
				HStack(spacing: 10) {
					Rectangle()
						.fill(Color.secondary.opacity(Double(0.25)))
						.frame(height: 1)
					Text("Legacy Pro / Special Icons")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.secondary)
						.fixedSize()
					Rectangle()
						.fill(Color.secondary.opacity(Double(0.25)))
						.frame(height: 1)
				}
				.padding(.top, 4)
				
				VStack(alignment: .leading, spacing: 8) {
					SettingsSectionHeader("Pro Icons")
					SettingsCard {
						cell(for: .proBlue)
						if isProud {
							SettingsRowDivider(leadingInset: 94)
							cell(for: .prideDark)
						}
					}
					SettingsFooter("The pro version lets you change the app icon! More icons might be coming in future updates.")
				}
				
				if isProud {
					VStack(alignment: .leading, spacing: 8) {
						SettingsSectionHeader("Special Icons")
						SettingsCard {
							cell(for: .pride)
						}
						SettingsFooter("Special Icons are available year-round for Pro users, while free users can only select them during a certain time window.")
					}
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Choose App Icon")
		.navigationBarTitleDisplayMode(.inline)
		.alert(Text("Could not Change App Icon!"), for: $selectionError)
	}
	
	func cell(for icon: AppIcon) -> some View {
		let isAllowed = ownsProVersion || icon.isFree || isInSwiftUIPreview
		let isSelected = manager.currentIcon == icon
		return AsyncButton {
			do {
				try await manager.select(icon)
			} catch {
				selectionError = error
			}
		} label: {
			HStack(spacing: 14) {
				AppIcon.Thumbnail(icon: icon, size: 64)
				
				VStack(alignment: .leading, spacing: 4) {
					HStack(spacing: 6) {
						if !isAllowed {
							ProExclusiveBadge()
						}
						icon.name
							.font(.headline)
							.foregroundStyle(.primary)
					}
					
					icon.description
						.font(.footnote)
						.foregroundStyle(.secondary)
						.fixedSize(horizontal: false, vertical: true)
				}
				
				Spacer(minLength: 8)
				
				Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
					.font(.title3)
					.foregroundStyle(isSelected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.tertiary))
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
			.contentShape(Rectangle())
		}
		.buttonStyle(.reconCardPress)
		.disabled(!isAllowed)
		.opacity(isAllowed ? 1 : 0.6)
	}
}

private let isProud = !Locale.current.identifier.starts(with: "ru_")

extension AppIcon {
	struct Thumbnail: View {
		var icon: AppIcon
		var size: CGFloat = 80
		@Environment(\.colorScheme) private var colorScheme
		
		var body: some View {
			let squircle = RoundedRectangle(cornerRadius: 0.2 * size, style: .continuous)
			return Image.bundledAsset("app icons/\(icon.key ?? "AppIconTacticalHeatmap")")
				.resizable()
				.aspectRatio(contentMode: .fit)
				.mask { squircle }
				.overlay {
					squircle
						.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 1)
				}
				.shadow(color: .black.opacity(0.1), radius: 2, x: 0, y: 2)
				.frame(width: size, height: size)
		}
	}
}

@MainActor
final class AppIconManager: ObservableObject {
	@Published private(set) var currentIcon = getCurrent()
	
	init() {}
	
	private static func getCurrent() -> AppIcon {
		let key = UIApplication.shared.alternateIconName
		return AppIcon.all.first { $0.key == key } ?? {
			AppLogger.app.warning("unknown selected icon: \(key ?? "<nil>", privacy: .public)")
			return .default
		}()
	}
	
	func select(_ icon: AppIcon) async throws {
		try await UIApplication.shared.setAlternateIconName(icon.key)
		currentIcon = icon
	}
}

struct AppIcon: Identifiable, Equatable {
	static let secretIcons = [
		france, chrome, template,
	]
	static let all = [
		`default`, wrappedGold, radarEmerald,
		revived, og,
		blueprintDark, blueprintBlue,
		stealthCrimson, obsidianCrimson, crimsonStats,
		france, chrome, template,
		pride, proBlue, prideDark,
	]
	static let `default` = Self(
		key: nil, isFree: true,
		name: Text("Tactical Heatmap", comment: "App Icon Name"),
		description: Text("Thermal emerald-to-crimson gradient over a tactical minimap grid.", comment: "App Icon Description: tactical heatmap")
	)
	static let wrappedGold = Self(
		key: "AppIconWrappedGold", isFree: true,
		name: Text("Wrapped Gold", comment: "App Icon Name"),
		description: Text("Matte obsidian with brushed championship gold rings.", comment: "App Icon Description: wrapped gold")
	)
	static let radarEmerald = Self(
		key: "AppIconRadarEmerald", isFree: true,
		name: Text("Radar Emerald", comment: "App Icon Name"),
		description: Text("Night-ops dark teal with tactical range rings and emerald glow.", comment: "App Icon Description: radar emerald")
	)
	static let blueprintBlue = Self(
		key: "AppIconBlueprintBlue", isFree: true,
		name: Text("Blueprint Blue", comment: "App Icon Name"),
		description: Text("Classic Apple blueprint drafting grid with white Recon Bolt geometry.", comment: "App Icon Description: blueprint blue")
	)
	static let revived = Self(
		key: "AppIconRevived", isFree: true,
		name: Text("Revived", comment: "App Icon Name"),
		description: Text("The classic purple look of Recon Bolt Revived.", comment: "App Icon Description: revived")
	)
	static let og = Self(
		key: "AppIconOG", isFree: true,
		name: Text("OG", comment: "App Icon Name"),
		description: Text("The classic original look of Recon Bolt.", comment: "App Icon Description: og")
	)
	static let stealthCrimson = Self(
		key: "AppIconStealthCrimson", isFree: true,
		name: Text("Stealth Crimson", comment: "App Icon Name"),
		description: Text("Matte obsidian background with crimson rings and a crisp white bolt.", comment: "App Icon Description: stealth crimson")
	)
	static let obsidianCrimson = Self(
		key: "AppIconObsidianCrimson", isFree: true,
		name: Text("Obsidian Crimson", comment: "App Icon Name"),
		description: Text("Obsidian slate with crimson bolt and brushed platinum rings.", comment: "App Icon Description: obsidian crimson")
	)
	static let crimsonStats = Self(
		key: "AppIconCrimsonStats", isFree: true,
		name: Text("Crimson Stats", comment: "App Icon Name"),
		description: Text("Dual-tone overhaul colorway with crimson bolt and tactical teal rings.", comment: "App Icon Description: crimson stats")
	)
	static let blueprintDark = Self(
		key: "AppIconBlueprintDark", isFree: true,
		name: Text("Blueprint Dark", comment: "App Icon Name"),
		description: Text("Matte charcoal schematic grid with crisp white Recon Bolt geometry.", comment: "App Icon Description: blueprint dark")
	)
	static let pride = Self(
		key: "AppIconPride", isFree: Calendar.current.date(.now, matchesComponents: .init(month: 6)), // free during pride month
		name: Text("Rainbow", comment: "App Icon Name"),
		description: Text("Celebrate LGBTQ Pride month with a colorful look! (Free during June)", comment: "App Icon Description: pride")
	)
	static let proBlue = Self(
		key: "AppIconProBlue", isFree: false,
		name: Text("Pro Blue", comment: "App Icon Name"),
		description: Text("Show off your pro status with an exclusive icon!", comment: "App Icon Description: pro blue")
	)
	static let prideDark = Self(
		key: "AppIconPrideDark", isFree: false,
		name: Text("Dark Rainbow", comment: "App Icon Name"),
		description: Text("Celebrate LGBTQ Pride month, but in dark!", comment: "App Icon Description: pride")
	)
	static let france = Self(
		key: "AppIconFrance", isFree: true,
		name: Text("France", comment: "App Icon Name"),
		description: Text("Tricolor edition built on the Recon Bolt silhouette.", comment: "App Icon Description: france")
	)
	static let chrome = Self(
		key: "AppIconChrome", isFree: true,
		name: Text("Chrome", comment: "App Icon Name"),
		description: Text("Polished chrome edition of the Recon Bolt icon.", comment: "App Icon Description: chrome")
	)
	static let template = Self(
		key: "AppIconTemplate", isFree: true,
		name: Text("Template", comment: "App Icon Name"),
		description: Text("Minimalist template edition of the Recon Bolt icon.", comment: "App Icon Description: template")
	)
	
	var key: String?
	var isFree: Bool
	var name: Text
	var description: Text
	
	var id: String {
		key ?? ""
	}
	
	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.key == rhs.key
	}
}

#if DEBUG
struct AppIconPicker_Previews: PreviewProvider {
    static var previews: some View {
		AppIconPicker(manager: AppIconManager())
    }
}
#endif
