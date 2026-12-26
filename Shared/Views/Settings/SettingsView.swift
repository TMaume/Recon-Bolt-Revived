import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI
import WidgetKit

struct SettingsView: View {
	@ObservedObject var accountManager: AccountManager
	@ObservedObject var assetManager: AssetManager
	@ObservedObject var settings: AppSettings
	@ObservedObject var store: InAppStore
	
	@StateObject var iconManager = AppIconManager()
	@ObservedObject private var secretCodeManager = SecretCodeManager.shared
	/// Lives outside the scrolling hierarchy so re-renders never recreate the login sheet.
	@State private var loginTarget: AccountSettingsView.LoginTarget?
	@StateObject private var loginWebViewModel = RiotLoginWebViewModel()
	@State private var showingAccentColorPicker = false
	@State private var showingWidgetAccentColorPicker = false
	@State private var isShowingReleaseShareCard = false
	@State private var secretCodeInput = ""
	@State private var secretCodeFeedback: SecretCodeFeedback?
	private struct UnlockPopup: Equatable {
		let icon: AppIcon
		let title: Text
		let subtitle: Text
		let detail: Text
	}
	@State private var unlockPopup: UnlockPopup?
	@FocusState private var isSecretCodeFieldFocused: Bool
	@StateObject private var updateChecker = GitHubUpdateChecker()
	@Environment(\.colorScheme) private var colorScheme
	
	@Namespace private var storefrontID
	
	private struct AccentSwatch: Identifiable {
		let id: String
		let color: Color
		let uiColor: UIColor?
		
		static let presets: [AccentSwatch] = [
			AccentSwatch(id: "default", color: AppSettings.defaultAccentColor, uiColor: nil),
			AccentSwatch(id: "blue", color: Color(UIColor(red: 0.231, green: 0.510, blue: 0.965, alpha: 1)), uiColor: UIColor(red: 0.231, green: 0.510, blue: 0.965, alpha: 1)),
			AccentSwatch(id: "gold", color: Color(UIColor(red: 0.961, green: 0.620, blue: 0.043, alpha: 1)), uiColor: UIColor(red: 0.961, green: 0.620, blue: 0.043, alpha: 1)),
			AccentSwatch(id: "emerald", color: Color(UIColor(red: 0.063, green: 0.725, blue: 0.506, alpha: 1)), uiColor: UIColor(red: 0.063, green: 0.725, blue: 0.506, alpha: 1)),
			AccentSwatch(id: "violet", color: Color(UIColor(red: 0.545, green: 0.361, blue: 0.965, alpha: 1)), uiColor: UIColor(red: 0.545, green: 0.361, blue: 0.965, alpha: 1)),
			AccentSwatch(id: "cyan", color: Color(UIColor(red: 0.024, green: 0.714, blue: 0.831, alpha: 1)), uiColor: UIColor(red: 0.024, green: 0.714, blue: 0.831, alpha: 1)),
		]
	}
	
	var body: some View {
		ScrollViewReader { scrollView in
			ScrollView {
				VStack(alignment: .leading, spacing: 18) {
					AccountSettingsView(
						accountManager: accountManager,
						loginTarget: $loginTarget,
						showSignOutButton: false,
						showLegalFooter: false
					)
					
					appearanceSection
					
					systemSection
					
					aboutSection
						.id(storefrontID)
					
					secretCodeSection
					
					releaseCardSection
					
					AccountSettingsView.legalBoilerplate
						.padding(.horizontal, 10)
						.padding(.bottom, 8)
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.deepLinkHandler { deepLink in
				guard case .inApp(.storefront) = deepLink else { return }
				withAnimation {
					scrollView.scrollTo(storefrontID, anchor: .center)
				}
			}
		}
		.sheet(item: $loginTarget) { _ in
			LoginForm(accountManager: accountManager, webViewModel: loginWebViewModel)
				.withLoadErrorAlerts()
		}
		.sheet(isPresented: $isShowingReleaseShareCard) {
			ReleaseShareCardSheet(iconManager: iconManager)
		}
		.onChange(of: loginTarget) { target in
			// fresh Riot login page only when a new sign-in starts, never on app/scene re-activation
			if target != nil {
				loginWebViewModel.startNewSession(clearWebData: settings.clearWebSignInDataOnOpen)
			}
		}
		.navigationTitle("Settings")
		.overlay {
			if let popup = unlockPopup {
				secretCodeUnlockPopup(for: popup)
					.transition(.opacity.combined(with: .scale(scale: Double(0.92))))
					.zIndex(Double(50))
			}
		}
		.animation(.spring(response: Double(0.32), dampingFraction: Double(0.82)), value: unlockPopup)
		.task {
			await secretCodeManager.syncPeakRanks(from: accountManager)
			await secretCodeManager.refreshOwnerStatus(from: accountManager)
			await updateChecker.checkIfNeeded()
		}
		.onChange(of: accountManager.storedAccounts) { _ in
			Task { await secretCodeManager.refreshOwnerStatus(from: accountManager) }
		}
		.onChange(of: accountManager.activeAccount?.id) { _ in
			Task { await secretCodeManager.refreshOwnerStatus(from: accountManager) }
		}
	}
	
	// MARK: - Appearance Studio
	
	private var appearanceSection: some View {
		VStack(alignment: .leading, spacing: 8) {
			SettingsSectionHeader("Appearance")
			
			SettingsCard {
				VStack(alignment: .leading, spacing: 12) {
					Text("Theme", comment: "Settings: picker")
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.primary)
					
					HStack(spacing: 10) {
						ForEach(AppSettings.Theme.allCases, id: \.self) { theme in
							themePreviewCard(for: theme)
						}
					}
				}
				.padding(14)
				
				SettingsRowDivider(leadingInset: 14)
				
				accentPaletteSection(
					title: "Custom Accent Color",
					hasCustom: settings.hasCustomAccentColor,
					effectiveColor: settings.effectiveAccentColor,
					selectedUIColor: settings.pickerSelectedUIColor,
					onReset: {
						withAnimation(.easeInOut(duration: Double(0.24))) {
							settings.resetAccentColor()
						}
					},
					onSelectPreset: { uiColor in
						withAnimation(.easeInOut(duration: Double(0.24))) {
							if let uiColor {
								settings.setCustomAccentColor(uiColor)
								settings.reloadAppForAccentChange()
							} else {
								settings.resetAccentColor()
							}
						}
					},
					onOpenWheel: { showingAccentColorPicker = true }
				)
				.background(
					AccentColorPickerPresenter(
						isPresented: $showingAccentColorPicker,
						title: String(localized: "Accent Color"),
						selectedColor: settings.pickerSelectedUIColor,
						currentComponents: { settings.customAccentColorComponents },
						onSelectColor: { color in
							withAnimation(.easeInOut(duration: Double(0.24))) {
								settings.setCustomAccentColor(color)
							}
						},
						onCommit: { settings.reloadAppForAccentChange() }
					)
					.frame(width: 0, height: 0)
				)
				
				SettingsRowDivider(leadingInset: 14)
				
				Toggle(isOn: Binding(
					get: { settings.syncWidgetAccentWithApp },
					set: { newValue in
						withAnimation(.spring(response: Double(0.28), dampingFraction: Double(0.84))) {
							settings.setSyncWidgetAccentWithApp(newValue)
						}
					}
				)) {
					VStack(alignment: .leading, spacing: 2) {
						Text("Sync Widget Accent")
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(.primary)
						Text("Widgets follow your chosen app accent color.")
							.font(.caption)
							.foregroundStyle(.secondary)
					}
				}
				.tint(settings.effectiveAccentColor)
				.padding(.horizontal, 14)
				.padding(.vertical, 12)
				
				if !settings.syncWidgetAccentWithApp {
					SettingsRowDivider(leadingInset: 14)
					
					accentPaletteSection(
						title: "Widget Accent Color",
						hasCustom: settings.hasCustomWidgetAccentColor,
						effectiveColor: settings.effectiveWidgetAccentColor,
						selectedUIColor: settings.widgetPickerSelectedUIColor,
						onReset: { settings.resetWidgetAccentColor() },
						onSelectPreset: { uiColor in
							if let uiColor {
								settings.setCustomWidgetAccentColor(uiColor)
							} else {
								settings.resetWidgetAccentColor()
							}
						},
						onOpenWheel: { showingWidgetAccentColorPicker = true }
					)
					.background(
						AccentColorPickerPresenter(
							isPresented: $showingWidgetAccentColorPicker,
							title: String(localized: "Widget Accent Color"),
							selectedColor: settings.widgetPickerSelectedUIColor,
							currentComponents: { settings.widgetCustomAccentColorComponents },
							onSelectColor: { settings.setCustomWidgetAccentColor($0, reloadWidgets: false) },
							onCommit: { SharedAppGroup.reloadAllWidgets() }
						)
						.frame(width: 0, height: 0)
					)
					.transition(.opacity.combined(with: .move(edge: .top)))
				}
				
				SettingsRowDivider(leadingInset: 14)
				
				NavigationLink {
					AppIconPicker(manager: iconManager, accountManager: accountManager)
				} label: {
					HStack(spacing: 12) {
						AppIcon.Thumbnail(icon: iconManager.currentIcon, size: 34)
						
						Text("App Icon", comment: "Settings: button")
							.font(.body.weight(.medium))
							.foregroundStyle(.primary)
						
						Spacer(minLength: 8)
						
						iconManager.currentIcon.name
							.font(.subheadline)
							.foregroundStyle(.secondary)
						
						Image(systemName: "chevron.right")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.tertiary)
					}
					.padding(.horizontal, 14)
					.padding(.vertical, 12)
					.contentShape(Rectangle())
				}
				.buttonStyle(.reconCardPress)
			}
		}
	}
	
	private func themePreviewCard(for theme: AppSettings.Theme) -> some View {
		let isSelected = settings.theme == theme
		
		return Button {
			withAnimation(.spring(response: Double(0.28), dampingFraction: Double(0.84))) {
				settings.theme = theme
			}
		} label: {
			VStack(spacing: 8) {
				themeMiniChrome(for: theme)
					.frame(height: 54)
					.clipShape(RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
					.overlay {
						RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
							.strokeBorder(
								isSelected ? settings.effectiveAccentColor : Color.cardBorder(for: colorScheme),
								lineWidth: isSelected ? 2 : 0.75
							)
					}
				
				HStack(spacing: 4) {
					Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
						.font(.caption2.weight(.bold))
						.foregroundStyle(isSelected ? settings.effectiveAccentColor : Color.secondary)
					
					theme.shortName
						.font(.caption.weight(isSelected ? .bold : .medium))
						.foregroundStyle(isSelected ? .primary : .secondary)
						.lineLimit(1)
						.minimumScaleFactor(0.8)
				}
			}
			.frame(maxWidth: .infinity)
		}
		.buttonStyle(.reconCardPress)
	}
	
	@ViewBuilder
	private func themeMiniChrome(for theme: AppSettings.Theme) -> some View {
		switch theme {
		case .light:
			VStack(alignment: .leading, spacing: 5) {
				RoundedRectangle(cornerRadius: 4, style: .continuous)
					.fill(Color.white)
					.frame(height: 18)
					.overlay(alignment: .leading) {
						RoundedRectangle(cornerRadius: 2)
							.fill(.tint)
							.frame(width: 24, height: 6)
							.padding(.leading, 5)
					}
				HStack(spacing: 4) {
					RoundedRectangle(cornerRadius: 3)
						.fill(Color.white)
					RoundedRectangle(cornerRadius: 3)
						.fill(Color.white.opacity(Double(0.75)))
				}
			}
			.padding(6)
			.background(Color(red: 0.94, green: 0.95, blue: 0.97))
			
		case .dark:
			VStack(alignment: .leading, spacing: 5) {
				RoundedRectangle(cornerRadius: 4, style: .continuous)
					.fill(Color(red: 0.08, green: 0.10, blue: 0.14))
					.frame(height: 18)
					.overlay(alignment: .leading) {
						RoundedRectangle(cornerRadius: 2)
							.fill(.tint)
							.frame(width: 24, height: 6)
							.padding(.leading, 5)
					}
				HStack(spacing: 4) {
					RoundedRectangle(cornerRadius: 3)
						.fill(Color(red: 0.11, green: 0.13, blue: 0.18))
					RoundedRectangle(cornerRadius: 3)
						.fill(Color(red: 0.08, green: 0.10, blue: 0.14))
				}
			}
			.padding(6)
			.background(Color(red: 0.04, green: 0.05, blue: 0.07))
			
		case .system:
			HStack(spacing: 0) {
				Color(red: 0.94, green: 0.95, blue: 0.97)
				Color(red: 0.04, green: 0.05, blue: 0.07)
			}
			.overlay {
				VStack(spacing: 5) {
					RoundedRectangle(cornerRadius: 4, style: .continuous)
						.fill(.tint).opacity(Double(0.88))
						.frame(height: 14)
					RoundedRectangle(cornerRadius: 4, style: .continuous)
						.fill(Color.gray.opacity(Double(0.35)))
						.frame(height: 14)
				}
				.padding(8)
			}
		}
	}
	
	private func accentPaletteSection(
		title: LocalizedStringKey,
		hasCustom: Bool,
		effectiveColor: Color,
		selectedUIColor: UIColor,
		onReset: @escaping () -> Void,
		onSelectPreset: @escaping (UIColor?) -> Void,
		onOpenWheel: @escaping () -> Void
	) -> some View {
		VStack(alignment: .leading, spacing: 12) {
			HStack {
				Text(title)
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.primary)
				
				Spacer()
				
				Button(action: onReset) {
					HStack(spacing: 4) {
						Image(systemName: "arrow.counterclockwise")
							.font(.caption2.weight(.bold))
						Text("Reset")
							.font(.caption.weight(.bold))
					}
					.foregroundStyle(.tint)
					.padding(.horizontal, 10)
					.padding(.vertical, 3)
					.background { Capsule().fill(.tint).opacity(Double(0.14)) }
				}
				.buttonStyle(.reconCardPress)
				.opacity(hasCustom ? 1 : 0)
				.allowsHitTesting(hasCustom)
				.disabled(!hasCustom)
			}
			
			ScrollView(.horizontal, showsIndicators: false) {
				HStack(spacing: 12) {
					ForEach(AccentSwatch.presets) { swatch in
						accentSwatchButton(
							for: swatch,
							isSelected: isSwatchSelected(swatch, hasCustom: hasCustom, selectedUIColor: selectedUIColor),
							action: { onSelectPreset(swatch.uiColor) }
						)
					}
					
					customAccentPickerButton(
						isCustomWheelSelected: hasCustom && !AccentSwatch.presets.contains {
							isSwatchSelected($0, hasCustom: hasCustom, selectedUIColor: selectedUIColor)
						},
						effectiveColor: effectiveColor,
						action: onOpenWheel
					)
				}
				.padding(.vertical, 2)
			}
		}
		.padding(14)
	}
	
	private func accentSwatchButton(
		for swatch: AccentSwatch,
		isSelected: Bool,
		action: @escaping () -> Void
	) -> some View {
		Button(action: action) {
			Circle()
				.fill(swatch.color)
				.frame(width: 30, height: 30)
				.overlay {
					if isSelected {
						Image(systemName: "checkmark")
							.font(.caption.weight(.black))
							.foregroundStyle(.white)
					}
				}
				.padding(3)
				.overlay {
					Circle()
						.strokeBorder(
							isSelected ? swatch.color : Color.cardBorder(for: colorScheme),
							lineWidth: isSelected ? 2 : 0.75
						)
				}
		}
		.buttonStyle(.reconCardPress)
	}
	
	private func customAccentPickerButton(
		isCustomWheelSelected: Bool,
		effectiveColor: Color,
		action: @escaping () -> Void
	) -> some View {
		Button(action: action) {
			ZStack {
				Circle()
					.fill(
						AngularGradient(
							colors: [.red, .orange, .yellow, .green, .cyan, .blue, .purple, .red],
							center: .center
						)
					)
					.frame(width: 30, height: 30)
				
				Circle()
					.fill(isCustomWheelSelected ? effectiveColor : Color.secondaryGroupedBackground)
					.frame(width: 18, height: 18)
				
				Image(systemName: isCustomWheelSelected ? "checkmark" : "eyedropper")
					.font(.system(size: 9, weight: .bold))
					.foregroundStyle(isCustomWheelSelected ? .white : .primary)
			}
			.padding(3)
			.overlay {
				Circle()
					.strokeBorder(
						isCustomWheelSelected ? effectiveColor : Color.cardBorder(for: colorScheme),
						lineWidth: isCustomWheelSelected ? 2 : 0.75
					)
			}
		}
		.buttonStyle(.reconCardPress)
	}
	
	private func isSwatchSelected(
		_ swatch: AccentSwatch,
		hasCustom: Bool,
		selectedUIColor: UIColor
	) -> Bool {
		guard let uiColor = swatch.uiColor else {
			return !hasCustom
		}
		guard hasCustom else { return false }
		return colorDistance(uiColor, selectedUIColor) < 0.03
	}
	
	private func colorDistance(_ a: UIColor, _ b: UIColor) -> CGFloat {
		var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
		var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
		guard a.getRed(&r1, green: &g1, blue: &b1, alpha: &a1),
		      b.getRed(&r2, green: &g2, blue: &b2, alpha: &a2) else {
			return 1
		}
		return abs(r1 - r2) + abs(g1 - g2) + abs(b1 - b2)
	}
	
	// MARK: - Preferences & System
	
	private var systemSection: some View {
		VStack(alignment: .leading, spacing: 8) {
			SettingsSectionHeader("System")
			
			SettingsCard {
				NavigationLink {
					NotificationSettingsView(
						accountManager: accountManager,
						assetManager: assetManager,
						settings: settings
					)
				} label: {
					settingsRow(icon: "bell.badge.fill", tint: .accentColor, title: "Notifications") {
						NotificationStatusLabel(settings: settings)
					}
				}
				.buttonStyle(.reconCardPress)
				
				SettingsRowDivider(leadingInset: 58)
				
				NavigationLink {
					StorageView(accountManager: accountManager, assetManager: assetManager, settings: settings)
				} label: {
					settingsRow(icon: "externaldrive.fill", tint: .valorantBlue, title: "Storage and Data")
				}
				.buttonStyle(.reconCardPress)
				
				SettingsRowDivider(leadingInset: 58)
				
				NavigationLink {
					AdvancedSettingsView(accountManager: accountManager, assetManager: assetManager, settings: settings)
				} label: {
					settingsRow(icon: "slider.horizontal.3", tint: .indigo, title: "Preferences")
				}
				.buttonStyle(.reconCardPress)
			}
		}
	}
	
	// MARK: - About
	
	private var aboutSection: some View {
		VStack(alignment: .leading, spacing: 8) {
			SettingsSectionHeader("About")
			
			SettingsCard {
				NavigationLink {
					AboutScreen()
				} label: {
					settingsRow(icon: "info.circle.fill", tint: .teal, title: "About Recon Bolt Revived")
				}
				.buttonStyle(.reconCardPress)
				
				SettingsRowDivider(leadingInset: 58)
				
				externalLinkRow(
					icon: "globe",
					tint: .blue,
					title: "Website",
					destination: "https://tmaume.github.io/Recon-Bolt-Revived/"
				)
				
				SettingsRowDivider(leadingInset: 58)
				
				externalLinkRow(
					icon: "bubble.left.and.bubble.right.fill",
					tint: .indigo,
					title: "Discord Server",
					destination: "https://discord.gg/fk5MG2gtyS"
				)
				
				SettingsRowDivider(leadingInset: 58)
				
				externalLinkRow(
					icon: "person.fill",
					tint: .purple,
					title: "DT-L21",
					destination: "https://guns.lol/dt.l21"
				)
			}
		}
	}
	
	// MARK: - Secret Codes
	
	private struct SecretCodeFeedback: Equatable {
		let message: Text
		let icon: String
		let color: Color
	}
	
	private var secretCodeSection: some View {
		VStack(alignment: .leading, spacing: 8) {
			SettingsSectionHeader("Secret Codes")
			
			SettingsCard {
				VStack(alignment: .leading, spacing: 10) {
					HStack(spacing: 12) {
						Image(systemName: "key.fill")
							.font(.system(size: 14, weight: .semibold))
							.foregroundStyle(.indigo)
							.frame(width: 30, height: 30)
							.background(Color.indigo.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
						
						TextField("Enter secret code", text: $secretCodeInput)
							.textInputAutocapitalization(.never)
							.autocorrectionDisabled(true)
							.submitLabel(.done)
							.focused($isSecretCodeFieldFocused)
							.onSubmit(redeemSecretCode)
							.font(.body)
						
						Button(action: redeemSecretCode) {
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
								secretCodeInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || secretCodeManager.isRedeeming
									? Color.secondary.opacity(Double(0.35))
									: settings.effectiveAccentColor,
								in: Capsule()
							)
						}
						.buttonStyle(.plain)
						.disabled(secretCodeInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || secretCodeManager.isRedeeming)
					}
					
					if let feedback = secretCodeFeedback {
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
				.tint(settings.effectiveAccentColor)
				.padding(.horizontal, 10)
		}
	}
	
	private func redeemSecretCode() {
		let code = secretCodeInput
		guard !code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !secretCodeManager.isRedeeming else { return }
		isSecretCodeFieldFocused = false
		Task {
			let result = await secretCodeManager.redeem(code, accountManager: accountManager)
			withAnimation(.easeInOut(duration: Double(0.2))) {
				switch result {
				case .unlocked(let icon):
					secretCodeFeedback = SecretCodeFeedback(
						message: Text("Unlocked \(icon.name) icon! Check Appearance → App Icon."),
						icon: "checkmark.circle.fill",
						color: .green
					)
					secretCodeInput = ""
					unlockPopup = UnlockPopup(
						icon: icon,
						title: Text("Icon Unlocked!"),
						subtitle: icon.name,
						detail: icon.description
					)
				case .alreadyUnlocked(let icon):
					secretCodeFeedback = SecretCodeFeedback(
						message: Text("\(icon.name) icon is already unlocked."),
						icon: "info.circle.fill",
						color: .secondary
					)
					secretCodeInput = ""
				case .unlockedAllRanks:
					secretCodeFeedback = SecretCodeFeedback(
						message: Text("Unlocked all rank icons! Check Appearance → App Icon."),
						icon: "checkmark.circle.fill",
						color: .green
					)
					secretCodeInput = ""
					unlockPopup = UnlockPopup(
						icon: .rankRadiant,
						title: Text("All Ranks Unlocked!"),
						subtitle: Text("Iron → Radiant"),
						detail: Text("Every rank app icon is now available in Appearance → App Icon.")
					)
				case .alreadyUnlockedAllRanks:
					secretCodeFeedback = SecretCodeFeedback(
						message: Text("All rank icons are already unlocked."),
						icon: "info.circle.fill",
						color: .secondary
					)
					secretCodeInput = ""
				case .expired:
					secretCodeFeedback = SecretCodeFeedback(
						message: Text("This code has expired."),
						icon: "clock.badge.xmark",
						color: .orange
					)
				case .networkUnavailable:
					secretCodeFeedback = SecretCodeFeedback(
						message: Text("Could not reach GitHub to verify this code. Please try again later."),
						icon: "wifi.exclamationmark",
						color: .orange
					)
				case .invalid:
					secretCodeFeedback = SecretCodeFeedback(
						message: Text("Invalid code. Check the Discord for active codes."),
						icon: "xmark.circle.fill",
						color: .red
					)
				}
			}
		}
	}
	
	private func secretCodeUnlockPopup(for popup: UnlockPopup) -> some View {
		ZStack {
			Color.black.opacity(Double(0.45))
				.ignoresSafeArea()
				.onTapGesture {
					unlockPopup = nil
				}
			
			VStack(spacing: 16) {
				AppIcon.Thumbnail(icon: popup.icon, size: 96)
					.shadow(color: .black.opacity(Double(0.25)), radius: 12, x: 0, y: 6)
				
				VStack(spacing: 6) {
					HStack(spacing: 6) {
						Image(systemName: "sparkles")
							.foregroundStyle(.tint)
						popup.title
							.font(.title3.weight(.bold))
					}
					
					popup.subtitle
						.font(.headline)
						.foregroundStyle(.primary)
					
					popup.detail
						.font(.footnote)
						.foregroundStyle(.secondary)
						.multilineTextAlignment(.center)
				}
				
				Button {
					unlockPopup = nil
				} label: {
					Text("Awesome")
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.white)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 11)
						.background(.tint, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
				}
				.buttonStyle(.reconCardPress)
			}
			.padding(22)
			.frame(maxWidth: 290)
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
			.overlay {
				RoundedRectangle(cornerRadius: 22, style: .continuous)
					.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 1)
			}
			.shadow(color: .black.opacity(Double(0.25)), radius: 24, x: 0, y: 12)
			.padding(.horizontal, 24)
		}
	}
	
	// MARK: - GitHub Release Card
	
	private var releaseCardSection: some View {
		VStack(alignment: .leading, spacing: 8) {
			SettingsSectionHeader("GitHub Release")
			
			updateStatusBanner
			
			SettingsCard {
				Button {
					isShowingReleaseShareCard = true
				} label: {
					HStack(spacing: 12) {
						Image(systemName: "sparkles.rectangle.stack.fill")
							.font(.system(size: 14, weight: .semibold))
							.foregroundStyle(.tint)
							.frame(width: 30, height: 30)
							.background { RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous).fill(.tint).opacity(Double(0.14)) }
						
						VStack(alignment: .leading, spacing: 2) {
							Text("Share Release Card")
								.font(.body.weight(.medium))
								.foregroundStyle(.primary)
							
							Text("Preview & export \(AppReleaseCatalog.latest.versionTag) card")
								.font(.caption)
								.foregroundStyle(.secondary)
						}
						
						Spacer(minLength: 8)
						
						Text(AppReleaseCatalog.latest.versionTag)
							.font(.caption.weight(.bold).monospacedDigit())
							.foregroundStyle(.tint)
							.padding(.horizontal, 8)
							.padding(.vertical, 3)
							.background { Capsule().fill(.tint).opacity(Double(0.14)) }
						
						Image(systemName: "chevron.right")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.tertiary)
					}
					.padding(.horizontal, 14)
					.padding(.vertical, 12)
					.contentShape(Rectangle())
				}
				.buttonStyle(.reconCardPress)
				
				SettingsRowDivider(leadingInset: 58)
				
				Link(destination: URL(string: "https://github.com/TMaume/Recon-Bolt-Revived")!) {
					HStack(spacing: 12) {
						Image(systemName: "star.fill")
							.font(.system(size: 14, weight: .semibold))
							.foregroundStyle(.orange)
							.frame(width: 30, height: 30)
							.background(Color.orange.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
						
						VStack(alignment: .leading, spacing: 2) {
							Text("Star on GitHub")
								.font(.body.weight(.medium))
								.foregroundStyle(.primary)
							
							Text("Enjoying the app? A star helps a lot!")
								.font(.caption)
								.foregroundStyle(.secondary)
						}
						
						Spacer(minLength: 8)
						
						Image(systemName: "arrow.up.right")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.tertiary)
					}
					.padding(.horizontal, 14)
					.padding(.vertical, 12)
					.contentShape(Rectangle())
				}
				.buttonStyle(.reconCardPress)
			}
		}
	}
	
	private var updateStatusBanner: some View {
		let info = updateBannerInfo
		return SettingsCard {
			HStack(spacing: 12) {
				ZStack {
					RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
						.fill(info.color.opacity(Double(0.14)))
						.frame(width: 30, height: 30)
					
					if case .checking = updateChecker.status {
						ProgressView()
							.controlSize(.small)
					} else {
						Circle()
							.fill(info.color)
							.frame(width: 10, height: 10)
					}
				}
				
				VStack(alignment: .leading, spacing: 2) {
					Text(info.title)
						.font(.body.weight(.medium))
						.foregroundStyle(.primary)
						.lineLimit(1)
					
					Text(info.subtitle)
						.font(.caption)
						.foregroundStyle(.secondary)
						.lineLimit(1)
						.minimumScaleFactor(Double(0.85))
				}
				
				Spacer(minLength: 6)
				
				HStack(spacing: 8) {
					Link(destination: info.releaseURL) {
						HStack(spacing: 4) {
							Text(info.linkLabel)
							Image(systemName: "arrow.up.right")
						}
						.font(.caption.weight(.semibold))
						.foregroundStyle(info.color)
						.padding(.horizontal, 8)
						.padding(.vertical, 4)
						.background(info.color.opacity(Double(0.14)), in: Capsule())
					}
					
					Button {
						Task {
							await updateChecker.forceCheck()
						}
					} label: {
						Image(systemName: "arrow.clockwise")
							.font(.system(size: 12, weight: .semibold))
							.foregroundStyle(.secondary)
							.frame(width: 28, height: 28)
							.background(Color.secondary.opacity(Double(0.12)), in: Circle())
					}
					.buttonStyle(.plain)
					.disabled(updateChecker.status == .checking)
					.accessibilityLabel("Check for updates")
				}
			}
			.padding(.horizontal, 14)
			.padding(.vertical, 10)
		}
	}
	
	private var updateBannerInfo: (
		color: Color,
		title: String,
		subtitle: String,
		linkLabel: String,
		releaseURL: URL
	) {
		switch updateChecker.status {
		case .checking:
			return (
				color: .secondary,
				title: String(localized: "Checking for updates…"),
				subtitle: String(localized: "Installed \(updateChecker.currentVersion)"),
				linkLabel: String(localized: "Releases"),
				releaseURL: updateChecker.fallbackReleasesURL
			)
		case .upToDate(let latestVersion, let releaseURL):
			return (
				color: .green,
				title: String(localized: "Up to date"),
				subtitle: String(localized: "Installed \(updateChecker.currentVersion)"),
				linkLabel: latestVersion,
				releaseURL: releaseURL
			)
		case .updateAvailable(let latestVersion, let releaseURL):
			return (
				color: .orange,
				title: String(localized: "Update available"),
				subtitle: "\(updateChecker.currentVersion) → \(latestVersion)",
				linkLabel: String(localized: "Download"),
				releaseURL: releaseURL
			)
		case .error(let message, let releaseURL):
			return (
				color: .red,
				title: String(localized: "Update check failed"),
				subtitle: message,
				linkLabel: String(localized: "Releases"),
				releaseURL: releaseURL
			)
		}
	}
	
	private func settingsRow<Trailing: View>(
		icon: String,
		tint: Color,
		title: LocalizedStringKey,
		@ViewBuilder trailing: () -> Trailing = { EmptyView() }
	) -> some View {
		HStack(spacing: 12) {
			Image(systemName: icon)
				.font(.system(size: 14, weight: .semibold))
				.foregroundStyle(tint)
				.frame(width: 30, height: 30)
				.background(tint.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
			
			Text(title)
				.font(.body.weight(.medium))
				.foregroundStyle(.primary)
			
			Spacer(minLength: 8)
			
			trailing()
			
			Image(systemName: "chevron.right")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.tertiary)
		}
		.padding(.horizontal, 14)
		.padding(.vertical, 12)
		.contentShape(Rectangle())
	}
	
	private func externalLinkRow(
		icon: String,
		tint: Color,
		title: LocalizedStringKey,
		destination: String
	) -> some View {
		Link(destination: URL(string: destination)!) {
			HStack(spacing: 12) {
				Image(systemName: icon)
					.font(.system(size: 14, weight: .semibold))
					.foregroundStyle(tint)
					.frame(width: 30, height: 30)
					.background(tint.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
				
				Text(title)
					.font(.body.weight(.medium))
					.foregroundStyle(.primary)
				
				Spacer()
				
				Image(systemName: "arrow.up.right")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.tertiary)
			}
			.padding(.horizontal, 14)
			.padding(.vertical, 12)
			.contentShape(Rectangle())
		}
		.buttonStyle(.reconCardPress)
	}
}

private struct NotificationStatusLabel: View {
	@ObservedObject var settings: AppSettings
	@EnvironmentObject private var notificationManager: StoreNotificationManager
	
	var body: some View {
		Text(statusText)
			.font(.subheadline.weight(.medium))
			.foregroundStyle(statusColor)
	}
	
	private var statusText: LocalizedStringKey {
		if notificationManager.authorizationStatus == .denied {
			return "Blocked"
		}
		if settings.anyStoreNotificationEnabled {
			return "On"
		}
		return "Off"
	}
	
	private var statusColor: Color {
		if notificationManager.authorizationStatus == .denied {
			return .valorantRed
		}
		return settings.anyStoreNotificationEnabled ? .valorantPositive : .secondary
	}
}

private extension AppSettings.Theme {
	var name: Text {
		switch self {
		case .system:
			return Text("Match System", comment: "App Theme: automatically match the system theme")
		case .light:
			return Text("Light Mode", comment: "App Theme")
		case .dark:
			return Text("Dark Mode", comment: "App Theme")
		}
	}
	
	var shortName: Text {
		switch self {
		case .system:
			return Text("System", comment: "App Theme short label: automatically match the system theme")
		case .light:
			return Text("Light", comment: "App Theme short label")
		case .dark:
			return Text("Dark", comment: "App Theme short label")
		}
	}
}

private struct AccentColorPickerPresenter: UIViewControllerRepresentable {
	@Binding var isPresented: Bool
	let title: String
	let selectedColor: UIColor
	let currentComponents: () -> String
	let onSelectColor: @MainActor (UIColor) -> Void
	let onCommit: @MainActor () -> Void
	
	func makeCoordinator() -> Coordinator {
		Coordinator(parent: self)
	}
	
	func makeUIViewController(context: Context) -> UIViewController {
		UIViewController()
	}
	
	func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
		context.coordinator.parent = self
		guard isPresented, context.coordinator.presentedPicker == nil else { return }
		
		let picker = UIColorPickerViewController()
		picker.title = title
		picker.supportsAlpha = false
		picker.selectedColor = selectedColor
		picker.delegate = context.coordinator
		picker.presentationController?.delegate = context.coordinator
		
		context.coordinator.initialComponents = currentComponents()
		context.coordinator.didFinish = false
		context.coordinator.presentedPicker = picker
		
		DispatchQueue.main.async {
			let host: UIViewController?
			if uiViewController.viewIfLoaded?.window != nil, uiViewController.presentedViewController == nil {
				host = uiViewController
			} else {
				host = Self.topViewController()
			}
			guard let host, host.presentedViewController == nil else {
				context.coordinator.presentedPicker = nil
				isPresented = false
				return
			}
			host.present(picker, animated: true)
		}
	}
	
	private static func topViewController() -> UIViewController? {
		let keyWindow = UIApplication.shared.connectedScenes
			.compactMap { $0 as? UIWindowScene }
			.flatMap(\.windows)
			.first(where: \.isKeyWindow)
			?? UIApplication.shared.connectedScenes
			.compactMap { $0 as? UIWindowScene }
			.flatMap(\.windows)
			.first
		var current = keyWindow?.rootViewController
		while let presented = current?.presentedViewController {
			current = presented
		}
		return current
	}
	
	final class Coordinator: NSObject, UIColorPickerViewControllerDelegate, UIAdaptivePresentationControllerDelegate {
		var parent: AccentColorPickerPresenter
		weak var presentedPicker: UIColorPickerViewController?
		var initialComponents = ""
		var didFinish = false
		
		init(parent: AccentColorPickerPresenter) {
			self.parent = parent
		}
		
		func colorPickerViewController(
			_ viewController: UIColorPickerViewController,
			didSelect color: UIColor,
			continuously: Bool
		) {
			guard !continuously else { return }
			let onSelect = parent.onSelectColor
			Task { @MainActor in
				onSelect(color)
			}
		}
		
		func colorPickerViewControllerDidFinish(_ viewController: UIColorPickerViewController) {
			finishIfNeeded()
		}
		
		func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
			finishIfNeeded()
		}
		
		private func finishIfNeeded() {
			guard !didFinish else { return }
			didFinish = true
			presentedPicker = nil
			let initial = initialComponents
			let getCurrent = parent.currentComponents
			let onCommit = parent.onCommit
			Task { @MainActor [weak self] in
				self?.parent.isPresented = false
				try? await Task.sleep(for: .milliseconds(180))
				if getCurrent() != initial {
					onCommit()
				}
			}
		}
	}
}

#if DEBUG
struct SettingsView_Previews: PreviewProvider {
	static var previews: some View {
		Group {
			SettingsView(accountManager: .mocked, assetManager: .forPreviews, settings: .init(), store: .init())
				.withToolbar()
			
			AdvancedSettingsView(accountManager: .mocked, assetManager: .forPreviews, settings: .init())
				.withToolbar()
				.previewDisplayName("Advanced Settings")
			
			SettingsView(accountManager: .mockEmpty, assetManager: .mockEmpty, settings: .init(), store: .init())
				.withToolbar()
				.previewDisplayName("Empty Managers")
			
			AppIconPicker(manager: .init())
				.withToolbar()
				.previewDisplayName("App Icon Picker")
		}
		.environmentObject(StoreNotificationManager.shared)
	}
}
#endif
