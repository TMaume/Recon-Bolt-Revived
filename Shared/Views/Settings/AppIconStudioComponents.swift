import ReconBoltWidgetCore
import SwiftUI

// MARK: - Category & Layout Models

enum AppIconCategory: String, CaseIterable, Identifiable {
	case core
	case editions
	case ranks
	case secret
	case legacy
	
	var id: String { rawValue }
	
	var localizedTitle: LocalizedStringKey {
		switch self {
		case .core: return "Core"
		case .editions: return "Editions"
		case .ranks: return "Ranks"
		case .secret: return "Secret"
		case .legacy: return "Legacy"
		}
	}
	
	var systemImage: String {
		switch self {
		case .core: return "sparkles"
		case .editions: return "square.stack.3d.up.fill"
		case .ranks: return "trophy.fill"
		case .secret: return "key.fill"
		case .legacy: return "clock.arrow.circlepath"
		}
	}
}

enum AppIconLayoutMode: String, CaseIterable, Identifiable {
	case grid3
	case grid2
	case list
	
	var id: String { rawValue }
	
	var localizedTitle: LocalizedStringKey {
		switch self {
		case .grid3: return "Compact Grid"
		case .grid2: return "Large Grid"
		case .list: return "List"
		}
	}
	
	var systemImage: String {
		switch self {
		case .grid3: return "square.grid.3x3.fill"
		case .grid2: return "square.grid.2x2.fill"
		case .list: return "list.bullet"
		}
	}
}

// MARK: - Favorites Persistence

@MainActor
final class AppIconFavoritesStore: ObservableObject {
	static let shared = AppIconFavoritesStore()
	
	private static let storageKey = "AppIconPicker.favoriteIconIDs"
	private let defaults: UserDefaults
	@Published private(set) var favoriteIDs: Set<String>
	
	private init(defaults: UserDefaults = .standard) {
		self.defaults = defaults
		self.favoriteIDs = Set(defaults.stringArray(forKey: Self.storageKey) ?? [])
	}
	
	func isFavorite(_ icon: AppIcon) -> Bool {
		favoriteIDs.contains(icon.id)
	}
	
	func toggle(_ icon: AppIcon) {
		if favoriteIDs.contains(icon.id) {
			favoriteIDs.remove(icon.id)
		} else {
			favoriteIDs.insert(icon.id)
		}
		defaults.set(Array(favoriteIDs).sorted(), forKey: Self.storageKey)
	}
}

// MARK: - Home Screen Preview Sheet

struct AppIconHomeScreenPreviewSheet: View {
	enum Wallpaper: String, CaseIterable, Identifiable {
		case obsidian
		case crimson
		case arctic
		case sunset
		
		var id: String { rawValue }
		
		var localizedTitle: LocalizedStringKey {
			switch self {
			case .obsidian: return "Obsidian"
			case .crimson: return "Crimson"
			case .arctic: return "Arctic"
			case .sunset: return "Sunset"
			}
		}
		
		var isLight: Bool {
			self == .arctic
		}
		
		var gradient: LinearGradient {
			switch self {
			case .obsidian:
				return LinearGradient(
					colors: [
						Color(red: 0.08, green: 0.10, blue: 0.16),
						Color(red: 0.03, green: 0.04, blue: 0.07),
					],
					startPoint: .topLeading,
					endPoint: .bottomTrailing
				)
			case .crimson:
				return LinearGradient(
					colors: [
						Color(red: 0.42, green: 0.09, blue: 0.17),
						Color(red: 0.11, green: 0.04, blue: 0.08),
					],
					startPoint: .topLeading,
					endPoint: .bottomTrailing
				)
			case .arctic:
				return LinearGradient(
					colors: [
						Color(red: 0.87, green: 0.91, blue: 0.96),
						Color(red: 0.72, green: 0.80, blue: 0.90),
					],
					startPoint: .topLeading,
					endPoint: .bottomTrailing
				)
			case .sunset:
				return LinearGradient(
					colors: [
						Color(red: 0.92, green: 0.44, blue: 0.31),
						Color(red: 0.36, green: 0.14, blue: 0.38),
					],
					startPoint: .topLeading,
					endPoint: .bottomTrailing
				)
			}
		}
	}
	
	let icons: [AppIcon]
	@State var previewedIcon: AppIcon
	@ObservedObject var manager: AppIconManager
	@ObservedObject var favorites: AppIconFavoritesStore
	@ObservedObject var secretCodeManager: SecretCodeManager
	let ownsProVersion: Bool
	let isInPreview: Bool
	let onSelect: (AppIcon) async -> Void
	
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	@State private var wallpaper: Wallpaper = .obsidian
	@State private var isApplying = false
	
	private var currentIndex: Int? {
		icons.firstIndex(of: previewedIcon)
	}
	
	private var isRankLocked: Bool {
		previewedIcon.requiredRankTier != nil && !secretCodeManager.isRankIconUnlocked(previewedIcon)
	}
	
	private var isSecretLocked: Bool {
		previewedIcon.category == .secret && !secretCodeManager.isUnlocked(previewedIcon)
	}
	
	private var isAllowed: Bool {
		if isRankLocked || isSecretLocked { return false }
		return ownsProVersion || previewedIcon.isFree || isInPreview
	}
	
	private var isCurrentlyActive: Bool {
		manager.currentIcon == previewedIcon
	}
	
	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(spacing: 18) {
					homeScreenMockup
					
					wallpaperStrip
					
					metadataCard
					
					primaryActionButton
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle("Home Screen Preview")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .navigationBarTrailing) {
					Button("Done") { dismiss() }
						.fontWeight(.semibold)
				}
			}
		}
		.presentationDetents([.large])
		.presentationDragIndicator(.visible)
	}
	
	private var homeScreenMockup: some View {
		let labelColor: Color = wallpaper.isLight ? Color.black.opacity(Double(0.84)) : Color.white
		let tileFill: Color = wallpaper.isLight ? Color.white.opacity(Double(0.62)) : Color.white.opacity(Double(0.14))
		let tileGlyphColor: Color = wallpaper.isLight ? Color.black.opacity(Double(0.32)) : Color.white.opacity(Double(0.45))
		
		return VStack(spacing: 16) {
			// Status bar
			HStack {
				Text(verbatim: "9:41")
					.font(.system(size: 12, weight: .semibold))
					.foregroundStyle(labelColor)
				Spacer()
				HStack(spacing: 5) {
					Image(systemName: "cellularbars")
					Image(systemName: "wifi")
					Image(systemName: "battery.100")
				}
				.font(.system(size: 11, weight: .semibold))
				.foregroundStyle(labelColor)
			}
			.padding(.horizontal, 18)
			.padding(.top, 14)
			
			// App icon grid (2x4)
			let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)
			LazyVGrid(columns: columns, spacing: 16) {
				mockTile(icon: "envelope.fill", fill: tileFill, glyph: tileGlyphColor, labelColor: labelColor)
				mockTile(icon: "message.fill", fill: tileFill, glyph: tileGlyphColor, labelColor: labelColor)
				mockTile(icon: "camera.fill", fill: tileFill, glyph: tileGlyphColor, labelColor: labelColor)
				mockTile(icon: "photo.fill", fill: tileFill, glyph: tileGlyphColor, labelColor: labelColor)
				
				mockTile(icon: "music.note", fill: tileFill, glyph: tileGlyphColor, labelColor: labelColor)
				
				// Highlighted Recon Bolt Icon
				VStack(spacing: 5) {
					AppIcon.Thumbnail(icon: previewedIcon, size: 58)
						.shadow(
							color: .black.opacity(Double(wallpaper.isLight ? 0.18 : 0.45)),
							radius: 8, x: 0, y: 4
						)
						.overlay {
							if isRankLocked || isSecretLocked {
								RoundedRectangle(cornerRadius: 58 * 0.2, style: .continuous)
									.fill(Color.black.opacity(Double(0.45)))
									.overlay {
										Image(systemName: "lock.fill")
											.font(.body.weight(.bold))
											.foregroundStyle(.white)
									}
							}
						}
					Text(verbatim: "Recon Bolt")
						.font(.system(size: 11, weight: .semibold))
						.foregroundStyle(labelColor)
						.lineLimit(1)
				}
				
				mockTile(icon: "safari.fill", fill: tileFill, glyph: tileGlyphColor, labelColor: labelColor)
				mockTile(icon: "gearshape.fill", fill: tileFill, glyph: tileGlyphColor, labelColor: labelColor)
			}
			.padding(.horizontal, 16)
			
			// Dock
			HStack(spacing: 14) {
				ForEach(["phone.fill", "safari.fill", "bubble.left.fill", "headphones"], id: \.self) { symbol in
					RoundedRectangle(cornerRadius: 12, style: .continuous)
						.fill(tileFill)
						.frame(width: 46, height: 46)
						.overlay {
							Image(systemName: symbol)
								.font(.system(size: 18, weight: .medium))
								.foregroundStyle(tileGlyphColor)
						}
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 10)
			.background(
				wallpaper.isLight ? Color.white.opacity(Double(0.48)) : Color.white.opacity(Double(0.10)),
				in: RoundedRectangle(cornerRadius: 24, style: .continuous)
			)
			.padding(.horizontal, 16)
			.padding(.bottom, 16)
		}
		.background(wallpaper.gradient)
		.clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: 26, style: .continuous)
				.strokeBorder(Color.primary.opacity(Double(0.14)), lineWidth: 1)
		}
		.overlay(alignment: .leading) {
			if icons.count > 1 {
				stepperButton(systemImage: "chevron.left", label: "Previous Icon") {
					stepIcon(by: -1)
				}
				.padding(.leading, 8)
			}
		}
		.overlay(alignment: .trailing) {
			if icons.count > 1 {
				stepperButton(systemImage: "chevron.right", label: "Next Icon") {
					stepIcon(by: 1)
				}
				.padding(.trailing, 8)
			}
		}
		.shadow(color: .black.opacity(Double(colorScheme == .dark ? 0.35 : 0.14)), radius: 14, x: 0, y: 6)
	}
	
	private func mockTile(icon: String, fill: Color, glyph: Color, labelColor: Color) -> some View {
		VStack(spacing: 5) {
			RoundedRectangle(cornerRadius: 13, style: .continuous)
				.fill(fill)
				.frame(width: 58, height: 58)
				.overlay {
					Image(systemName: icon)
						.font(.system(size: 22, weight: .medium))
						.foregroundStyle(glyph)
				}
			Capsule()
				.fill(labelColor.opacity(Double(0.26)))
				.frame(width: 34, height: 5)
				.padding(.vertical, 4)
		}
	}
	
	private func stepperButton(systemImage: String, label: LocalizedStringKey, action: @escaping () -> Void) -> some View {
		Button(action: action) {
			Image(systemName: systemImage)
				.font(.caption.weight(.bold))
				.foregroundStyle(wallpaper.isLight ? .black : .white)
				.frame(width: 28, height: 28)
				.background(
					(wallpaper.isLight ? Color.white : Color.black).opacity(Double(0.42)),
					in: Circle()
				)
		}
		.buttonStyle(.plain)
		.accessibilityLabel(label)
	}
	
	private var wallpaperStrip: some View {
		HStack(spacing: 10) {
			ForEach(Wallpaper.allCases) { preset in
				let isSelected = wallpaper == preset
				Button {
					AppHaptics.selection()
					withAnimation(.easeInOut(duration: Double(0.2))) {
						wallpaper = preset
					}
				} label: {
					HStack(spacing: 6) {
						Circle()
							.fill(preset.gradient)
							.frame(width: 18, height: 18)
							.overlay {
								Circle()
									.strokeBorder(Color.primary.opacity(Double(0.18)), lineWidth: 1)
							}
						Text(preset.localizedTitle)
							.font(.caption.weight(isSelected ? .bold : .medium))
							.foregroundStyle(isSelected ? .primary : .secondary)
							.lineLimit(1)
					}
					.padding(.horizontal, 10)
					.padding(.vertical, 7)
					.background(
						isSelected ? Color.secondaryGroupedBackground : Color.clear,
						in: Capsule()
					)
					.overlay {
						Capsule()
							.strokeBorder(
								isSelected ? Color.accentColor : Color.cardBorder(for: colorScheme),
								lineWidth: isSelected ? 1.5 : 1
							)
					}
				}
				.buttonStyle(.plain)
			}
		}
	}
	
	private var metadataCard: some View {
		let isFav = favorites.isFavorite(previewedIcon)
		return VStack(alignment: .leading, spacing: 12) {
			HStack(spacing: 14) {
				AppIcon.Thumbnail(icon: previewedIcon, size: 60)
				
				VStack(alignment: .leading, spacing: 4) {
					HStack(spacing: 6) {
						Text(previewedIcon.category.localizedTitle)
							.font(.caption2.weight(.bold))
							.textCase(.uppercase)
							.foregroundStyle(.tint)
							.padding(.horizontal, 7)
							.padding(.vertical, 2)
							.background { Capsule().fill(.tint).opacity(Double(0.14)) }
						
						if let tag = previewedIcon.releaseTag {
							Text(verbatim: tag)
								.font(.caption2.weight(.semibold))
								.foregroundStyle(.secondary)
								.padding(.horizontal, 7)
								.padding(.vertical, 2)
								.background(Color.secondary.opacity(Double(0.14)), in: Capsule())
						}
						
						if previewedIcon.isNew {
							Text("NEW")
								.font(.system(size: 9, weight: .black))
								.foregroundStyle(.white)
								.padding(.horizontal, 6)
								.padding(.vertical, 2)
								.background(Color.accentColor, in: Capsule())
						}
					}
					
					previewedIcon.name
						.font(.title3.weight(.bold))
						.foregroundStyle(.primary)
				}
				
				Spacer(minLength: 4)
				
				Button {
					AppHaptics.selection()
					withAnimation(.spring(response: Double(0.25), dampingFraction: Double(0.75))) {
						favorites.toggle(previewedIcon)
					}
				} label: {
					Image(systemName: isFav ? "star.fill" : "star")
						.font(.title3)
						.foregroundStyle(isFav ? Color.valorantGold : Color.secondary)
						.frame(width: 36, height: 36)
						.background(Color.tertiaryGroupedBackground, in: Circle())
				}
				.buttonStyle(.plain)
				.accessibilityLabel(isFav ? Text("Unfavorite") : Text("Favorite"))
			}
			
			previewedIcon.description
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.fixedSize(horizontal: false, vertical: true)
		}
		.padding(16)
		.frame(maxWidth: .infinity, alignment: .leading)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	@ViewBuilder
	private var primaryActionButton: some View {
		if isCurrentlyActive {
			HStack(spacing: 8) {
				Image(systemName: "checkmark.circle.fill")
				Text("Currently Active")
			}
			.font(.body.weight(.semibold))
			.foregroundStyle(Color.valorantPositive)
			.frame(maxWidth: .infinity)
			.padding(.vertical, 14)
			.background(Color.valorantPositive.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
		} else if isAllowed {
			Button {
				guard !isApplying else { return }
				isApplying = true
				Task {
					await onSelect(previewedIcon)
					isApplying = false
				}
			} label: {
				HStack(spacing: 8) {
					if isApplying {
						ProgressView()
							.tint(.white)
					} else {
						Image(systemName: "checkmark.circle")
					}
					Text("Use This Icon")
				}
				.font(.body.weight(.semibold))
				.foregroundStyle(.white)
				.frame(maxWidth: .infinity)
				.padding(.vertical, 14)
				.background(.tint, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
			}
			.buttonStyle(.reconCardPress)
			.disabled(isApplying)
		} else {
			HStack(spacing: 8) {
				Image(systemName: isRankLocked || isSecretLocked ? "lock.fill" : "star.fill")
				if isRankLocked {
					Text("Reach this peak rank to unlock.")
				} else if isSecretLocked {
					Text("Redeem a secret code to unlock.")
				} else {
					Text("Pro Exclusive")
				}
			}
			.font(.subheadline.weight(.semibold))
			.foregroundStyle(.secondary)
			.frame(maxWidth: .infinity)
			.padding(.vertical, 14)
			.background(Color.secondary.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
		}
	}
	
	private func stepIcon(by delta: Int) {
		guard let currentIndex, !icons.isEmpty else { return }
		let nextIndex = (currentIndex + delta + icons.count) % icons.count
		AppHaptics.selection()
		withAnimation(.easeInOut(duration: Double(0.18))) {
			previewedIcon = icons[nextIndex]
		}
	}
}

// MARK: - Inline Secret Code Card (Inside Secret Tab)

struct AppIconSecretCodeCard: View {
	@ObservedObject var secretCodeManager: SecretCodeManager
	var accountManager: AccountManager? = nil
	@Environment(\.colorScheme) private var colorScheme
	@State private var codeInput = ""
	@State private var feedback: Feedback?
	@FocusState private var isFocused: Bool
	
	private struct Feedback {
		let message: Text
		let icon: String
		let color: Color
	}
	
	var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			SettingsCard {
				VStack(alignment: .leading, spacing: 10) {
					HStack(spacing: 12) {
						Image(systemName: "key.fill")
							.font(.system(size: 14, weight: .semibold))
							.foregroundStyle(.indigo)
							.frame(width: 30, height: 30)
							.background(Color.indigo.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
						
						TextField("Enter secret code", text: $codeInput)
							.textInputAutocapitalization(.never)
							.autocorrectionDisabled(true)
							.submitLabel(.done)
							.focused($isFocused)
							.onSubmit(redeem)
							.font(.body)
						
						Button(action: redeem) {
							Group {
								if secretCodeManager.isRedeeming {
									ProgressView()
										.controlSize(.mini)
										.tint(.white)
								} else {
									Text("Unlock")
										.font(.caption.weight(.semibold))
										.foregroundStyle(.white)
								}
							}
							.frame(minWidth: 50)
							.padding(.horizontal, 12)
							.padding(.vertical, 6)
							.background(
								codeInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || secretCodeManager.isRedeeming
									? Color.secondary.opacity(Double(0.35))
									: Color.accentColor,
								in: Capsule()
							)
						}
						.buttonStyle(.plain)
						.disabled(codeInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || secretCodeManager.isRedeeming)
					}
					
					if let feedback {
						HStack(spacing: 6) {
							Image(systemName: feedback.icon)
								.font(.caption.weight(.semibold))
							feedback.message
								.font(.caption.weight(.medium))
						}
						.foregroundStyle(feedback.color)
						.padding(.leading, 42)
						.transition(.opacity)
					}
				}
				.padding(.horizontal, 14)
				.padding(.vertical, 12)
			}
			
			Text("Join our [Discord server](https://discord.gg/fk5MG2gtyS) to find secret codes and unlock hidden app icons.")
				.font(.footnote)
				.foregroundStyle(.secondary)
				.padding(.horizontal, 6)
		}
	}
	
	private func redeem() {
		let code = codeInput
		guard !code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !secretCodeManager.isRedeeming else { return }
		isFocused = false
		Task {
			let result = await secretCodeManager.redeem(code, accountManager: accountManager)
			withAnimation(.easeInOut(duration: Double(0.2))) {
				switch result {
				case .unlocked(let icon):
					AppHaptics.notification(.success)
					feedback = Feedback(
						message: Text("Unlocked \(icon.name) icon! Check Appearance → App Icon."),
						icon: "checkmark.circle.fill",
						color: .green
					)
					codeInput = ""
				case .alreadyUnlocked(let icon):
					feedback = Feedback(
						message: Text("\(icon.name) icon is already unlocked."),
						icon: "info.circle.fill",
						color: .secondary
					)
					codeInput = ""
				case .unlockedAllRanks:
					AppHaptics.notification(.success)
					feedback = Feedback(
						message: Text("Unlocked all rank icons! Check Appearance → App Icon."),
						icon: "checkmark.circle.fill",
						color: .green
					)
					codeInput = ""
				case .alreadyUnlockedAllRanks:
					feedback = Feedback(
						message: Text("All rank icons are already unlocked."),
						icon: "info.circle.fill",
						color: .secondary
					)
					codeInput = ""
				case .expired:
					feedback = Feedback(
						message: Text("This code has expired."),
						icon: "clock.badge.xmark",
						color: .orange
					)
				case .networkUnavailable:
					feedback = Feedback(
						message: Text("Could not reach GitHub to verify this code. Please try again later."),
						icon: "wifi.exclamationmark",
						color: .orange
					)
				case .invalid:
					AppHaptics.notification(.error)
					feedback = Feedback(
						message: Text("Invalid code. Check the Discord for active codes."),
						icon: "xmark.circle.fill",
						color: .red
					)
				}
			}
		}
	}
}
