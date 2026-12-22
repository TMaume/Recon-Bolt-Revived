import ReconBoltWidgetCore
import SwiftUI

struct AppIconPicker: View {
	@ObservedObject var manager: AppIconManager
	var accountManager: AccountManager? = nil
	@ObservedObject private var secretCodeManager = SecretCodeManager.shared
	@Environment(\.ownsProVersion) var ownsProVersion
	@Environment(\.colorScheme) private var colorScheme
	@State var selectionError: Error?
	@State private var expandedSections: Set<SectionID> = [
		.defaults, .v27, .tactical, .blueprint, .overhaul, .secret, .pro, .special,
	]
	
	private enum SectionID: Hashable {
		case defaults, v27, tactical, blueprint, overhaul, ranks, secret, pro, special
	}
	
	var body: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 20) {
				SettingsHeroCard(
					icon: "app.badge.fill",
					title: "App Icon",
					subtitle: "Personalize how Recon Bolt appears on your Home Screen."
				)
				
				collapsibleSection(id: .defaults, title: "Default Icons", badge: "3") {
					cell(for: .default)
					SettingsRowDivider(leadingInset: 94)
					cell(for: .revived)
					SettingsRowDivider(leadingInset: 94)
					cell(for: .og)
				}
				
				collapsibleSection(
					id: .v27,
					title: "v2.7",
					badge: "2",
					footer: "v2.7 Reveal & Damascus editions built on the Recon Bolt silhouette."
				) {
					cell(for: .default)
					SettingsRowDivider(leadingInset: 94)
					cell(for: .damascus)
				}
				
				collapsibleSection(
					id: .tactical,
					title: "v2.6",
					badge: "2",
					footer: "v2.6 Tactical & Wrapped editions built on the Recon Bolt silhouette."
				) {
					cell(for: .tacticalHeatmap)
					SettingsRowDivider(leadingInset: 94)
					cell(for: .wrappedGold)
				}

				collapsibleSection(
					id: .blueprint,
					title: "v2.5",
					badge: "2",
					footer: "Architectural v2.5 blueprint editions built on the classic Recon Bolt silhouette."
				) {
					cell(for: .blueprintDark)
					SettingsRowDivider(leadingInset: 94)
					cell(for: .blueprintBlue)
				}
				
				collapsibleSection(
					id: .overhaul,
					title: "v2.4",
					badge: "2",
					footer: "v2.4 Overhaul colorways built on the classic Recon Bolt icon."
				) {
					cell(for: .stealthCrimson)
					SettingsRowDivider(leadingInset: 94)
					cell(for: .obsidianCrimson)
				}
				
				let unlockedRankCount = AppIcon.rankIcons.filter { secretCodeManager.isRankIconUnlocked($0) }.count
				collapsibleSection(
					id: .ranks,
					title: "Ranks",
					badge: "\(unlockedRankCount)/\(AppIcon.rankIcons.count)",
					footer: "Reach the peak rank on any connected account to unlock each icon. Unlocked icons persist even if an account expires."
				) {
					ForEach(Array(AppIcon.rankIcons.enumerated()), id: \.element.id) { index, icon in
						if index > 0 {
							SettingsRowDivider(leadingInset: 94)
						}
						cell(for: icon)
					}
				}
				
				if !secretCodeManager.unlockedSecretIcons.isEmpty {
					collapsibleSection(
						id: .secret,
						title: "Secret",
						badge: "\(secretCodeManager.unlockedSecretIcons.count)",
						footer: "Exclusive icons unlocked with secret codes."
					) {
						ForEach(Array(secretCodeManager.unlockedSecretIcons.enumerated()), id: \.element.id) { index, icon in
							if index > 0 {
								SettingsRowDivider(leadingInset: 94)
							}
							cell(for: icon)
						}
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
				
				collapsibleSection(
					id: .pro,
					title: "Pro Icons",
					badge: isProud ? "2" : "1",
					footer: "The pro version lets you change the app icon! More icons might be coming in future updates."
				) {
					cell(for: .proBlue)
					if isProud {
						SettingsRowDivider(leadingInset: 94)
						cell(for: .prideDark)
					}
				}
				
				if isProud {
					collapsibleSection(
						id: .special,
						title: "Special Icons",
						badge: "1",
						footer: "Special Icons are available year-round for Pro users, while free users can only select them during a certain time window."
					) {
						cell(for: .pride)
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
		.task {
			if let accountManager {
				await secretCodeManager.syncPeakRanks(from: accountManager)
			}
		}
	}
	
	private func collapsibleSection<Content: View>(
		id: SectionID,
		title: LocalizedStringKey,
		badge: String? = nil,
		footer: LocalizedStringKey? = nil,
		@ViewBuilder content: () -> Content
	) -> some View {
		let isExpanded = expandedSections.contains(id)
		return VStack(alignment: .leading, spacing: 8) {
			Button {
				withAnimation(.spring(response: Double(0.28), dampingFraction: Double(0.84))) {
					if isExpanded {
						expandedSections.remove(id)
					} else {
						expandedSections.insert(id)
					}
				}
			} label: {
				HStack(spacing: 8) {
					Text(title)
						.font(.footnote.weight(.semibold))
						.foregroundStyle(.secondary)
						.textCase(.uppercase)
					
					if let badge {
						Text(verbatim: badge)
							.font(.caption2.weight(.semibold).monospacedDigit())
							.foregroundStyle(.secondary)
							.padding(.horizontal, 6)
							.padding(.vertical, 2)
							.background(Color.secondary.opacity(Double(0.14)), in: Capsule())
					}
					
					Spacer()
					
					Image(systemName: "chevron.down")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.secondary)
						.rotationEffect(.degrees(Double(isExpanded ? 0 : -90)))
				}
				.padding(.horizontal, 6)
				.padding(.vertical, 2)
				.contentShape(Rectangle())
			}
			.buttonStyle(.plain)
			
			if isExpanded {
				SettingsCard {
					content()
				}
				.transition(.opacity.combined(with: .move(edge: .top)))
				
				if let footer {
					SettingsFooter(footer)
						.transition(.opacity)
				}
			}
		}
	}
	
	func cell(for icon: AppIcon) -> some View {
		let isRankLocked = icon.requiredRankTier != nil && !secretCodeManager.isRankIconUnlocked(icon)
		let isAllowed = isRankLocked ? false : (ownsProVersion || icon.isFree || isInSwiftUIPreview)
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
						if isRankLocked {
							Image(systemName: "lock.fill")
								.font(.caption.weight(.semibold))
								.foregroundStyle(.secondary)
						} else if !isAllowed {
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
		.opacity(isAllowed ? 1 : Double(0.6))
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
			return Image.bundledAsset("app icons/\(icon.key ?? "AppIconReveal")")
				.resizable()
				.aspectRatio(contentMode: .fit)
				.mask { squircle }
				.overlay {
					squircle
						.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 1)
				}
				.shadow(color: .black.opacity(Double(0.1)), radius: 2, x: 0, y: 2)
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
	static let rankIcons = [
		rankIron, rankBronze, rankSilver,
		rankGold, rankPlatinum, rankDiamond,
		rankAscendant, rankImmortal, rankRadiant,
	]
	static let secretIcons = [
		france, chrome, template, sunset, marbleBlackGold, marbleWhiteGold,
	]
	static let all = [
		`default`, damascus, tacticalHeatmap, wrappedGold,
		revived, og,
		blueprintDark, blueprintBlue,
		stealthCrimson, obsidianCrimson,
		rankIron, rankBronze, rankSilver,
		rankGold, rankPlatinum, rankDiamond,
		rankAscendant, rankImmortal, rankRadiant,
		france, chrome, template, sunset, marbleBlackGold, marbleWhiteGold,
		pride, proBlue, prideDark,
	]
	static let `default` = Self(
		key: nil, isFree: true,
		name: Text("Reveal", comment: "App Icon Name"),
		description: Text("Inspired by Sova's wall-reveal glow in crimson, rose, and gold.", comment: "App Icon Description: reveal")
	)
	static let damascus = Self(
		key: "AppIconDamascus", isFree: true,
		name: Text("Damascus", comment: "App Icon Name"),
		description: Text("Forged dark Damascus steel with a satin platinum Recon Bolt inlay.", comment: "App Icon Description: damascus")
	)
	static let tacticalHeatmap = Self(
		key: "AppIconTacticalHeatmap", isFree: true,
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
	static let sunset = Self(
		key: "AppIconSunset", isFree: true,
		name: Text("Sunset", comment: "App Icon Name"),
		description: Text("Sunset palm gradient with a glowing white Recon Bolt emblem.", comment: "App Icon Description: sunset")
	)
	static let marbleBlackGold = Self(
		key: "AppIconMarbleBlackGold", isFree: true,
		name: Text("Black Gold Marble", comment: "App Icon Name"),
		description: Text("Obsidian Calacatta marble with gold veins and a brushed gold emblem.", comment: "App Icon Description: black gold marble")
	)
	static let marbleWhiteGold = Self(
		key: "AppIconMarbleWhiteGold", isFree: true,
		name: Text("White Gold Marble", comment: "App Icon Name"),
		description: Text("White Calacatta marble with gold veins and an antique gold emblem.", comment: "App Icon Description: white gold marble")
	)
	static let rankIron = Self(
		key: "AppIconRankIron", isFree: true,
		name: Text("Iron", comment: "App Icon Name"),
		description: Text("Unlock by reaching Iron peak rank.", comment: "App Icon Description: rank iron"),
		requiredRankTier: 3
	)
	static let rankBronze = Self(
		key: "AppIconRankBronze", isFree: true,
		name: Text("Bronze", comment: "App Icon Name"),
		description: Text("Unlock by reaching Bronze peak rank.", comment: "App Icon Description: rank bronze"),
		requiredRankTier: 6
	)
	static let rankSilver = Self(
		key: "AppIconRankSilver", isFree: true,
		name: Text("Silver", comment: "App Icon Name"),
		description: Text("Unlock by reaching Silver peak rank.", comment: "App Icon Description: rank silver"),
		requiredRankTier: 9
	)
	static let rankGold = Self(
		key: "AppIconRankGold", isFree: true,
		name: Text("Gold", comment: "App Icon Name"),
		description: Text("Unlock by reaching Gold peak rank.", comment: "App Icon Description: rank gold"),
		requiredRankTier: 12
	)
	static let rankPlatinum = Self(
		key: "AppIconRankPlatinum", isFree: true,
		name: Text("Platinum", comment: "App Icon Name"),
		description: Text("Unlock by reaching Platinum peak rank.", comment: "App Icon Description: rank platinum"),
		requiredRankTier: 15
	)
	static let rankDiamond = Self(
		key: "AppIconRankDiamond", isFree: true,
		name: Text("Diamond", comment: "App Icon Name"),
		description: Text("Unlock by reaching Diamond peak rank.", comment: "App Icon Description: rank diamond"),
		requiredRankTier: 18
	)
	static let rankAscendant = Self(
		key: "AppIconRankAscendant", isFree: true,
		name: Text("Ascendant", comment: "App Icon Name"),
		description: Text("Unlock by reaching Ascendant peak rank.", comment: "App Icon Description: rank ascendant"),
		requiredRankTier: 21
	)
	static let rankImmortal = Self(
		key: "AppIconRankImmortal", isFree: true,
		name: Text("Immortal", comment: "App Icon Name"),
		description: Text("Unlock by reaching Immortal peak rank.", comment: "App Icon Description: rank immortal"),
		requiredRankTier: 24
	)
	static let rankRadiant = Self(
		key: "AppIconRankRadiant", isFree: true,
		name: Text("Radiant", comment: "App Icon Name"),
		description: Text("Unlock by reaching Radiant peak rank.", comment: "App Icon Description: rank radiant"),
		requiredRankTier: 27
	)
	
	var key: String?
	var isFree: Bool
	var name: Text
	var description: Text
	var requiredRankTier: Int? = nil
	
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
