import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct CrosshairCreatorView: View {
	private enum EditorTab: String, CaseIterable, Identifiable {
		case style = "Style"
		case inner = "Inner"
		case outer = "Outer"
		case settings = "Settings"
		
		var id: String { rawValue }
		var localizedTitle: String {
			switch self {
			case .style: return String(localized: "Style")
			case .inner: return String(localized: "Inner")
			case .outer: return String(localized: "Outer")
			case .settings: return String(localized: "Settings")
			}
		}
	}
	
	@EnvironmentObject private var accountManager: AccountManager
	@EnvironmentObject private var savedStore: SavedCrosshairStore
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	@State private var profile: CrosshairProfile
	@State private var activeTab: EditorTab = .style
	@State private var previewBackground: CrosshairPreviewBackground = .grid
	@State private var customColor: Color
	@State private var copiedCode = false
	@State private var copyResetTask: Task<Void, Never>?
	@State private var isShowingImportAlert = false
	@State private var importCodeText = ""
	@State private var isShowingAddToGame = false
	@State private var isShowingBackgroundPicker = false
	@State private var simulateMovementError = false
	@State private var simulateFiringError = false
	@State private var cloudSettings: PlayerSettings?
	@State private var parsedCloud: ParsedPlayerSettings?
	@State private var statusMessage: String?
	@State private var isValorantRunning = false
	
	private let onSavedLocally: ((CrosshairProfile) -> Void)?
	private let onAddedToGame: ((PlayerSettings, String) -> Void)?
	
	private let swatchColumns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 5)
	
	init(
		initialProfile: CrosshairProfile,
		cloudSettings: PlayerSettings? = nil,
		parsedCloud: ParsedPlayerSettings? = nil,
		onSavedLocally: ((CrosshairProfile) -> Void)? = nil,
		onAddedToGame: ((PlayerSettings, String) -> Void)? = nil
	) {
		self._profile = State(initialValue: initialProfile)
		self._customColor = State(initialValue: initialProfile.primary.resolvedColor)
		self._cloudSettings = State(initialValue: cloudSettings)
		self._parsedCloud = State(initialValue: parsedCloud)
		self.onSavedLocally = onSavedLocally
		self.onAddedToGame = onAddedToGame
	}
	
	var body: some View {
		VStack(spacing: 0) {
			pinnedStage
			
			Divider().opacity(Double(0.28))
			
			ReconSegmentedBar(
				options: EditorTab.allCases,
				selection: $activeTab,
				label: \.localizedTitle
			)
			.padding(.horizontal, 16)
			.padding(.vertical, 10)
			.background(Color.groupedBackground)
			
			ScrollView {
				VStack(spacing: 14) {
					if let statusMessage {
						HStack(spacing: 8) {
							Image(systemName: "checkmark.circle.fill")
								.foregroundStyle(Color.valorantPositive)
							Text(statusMessage)
								.font(.caption.weight(.semibold))
							Spacer()
						}
						.padding(12)
						.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: .valorantPositive)
					}
					
					switch activeTab {
					case .style:
						stylePanel
					case .inner:
						linePanel(
							title: "Inner Lines",
							toggleTitle: "Show Inner Lines",
							lines: $profile.primary.innerLines,
							maxOffset: Double(20)
						)
					case .outer:
						linePanel(
							title: "Outer Lines",
							toggleTitle: "Show Outer Lines",
							lines: $profile.primary.outerLines,
							maxOffset: Double(40)
						)
					case .settings:
						settingsPanel
					}
				}
				.padding(.horizontal, 16)
				.padding(.top, 4)
				.padding(.bottom, 20)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.safeAreaInset(edge: .bottom) {
			bottomActionDock
		}
		.navigationTitle("Crosshair Creator")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .cancellationAction) {
				Button("Close") { dismiss() }
			}
			ToolbarItem(placement: .confirmationAction) {
				Button("Save") {
					savedStore.save(profile)
					onSavedLocally?(profile)
					dismiss()
				}
			}
		}
		.alert("Import Crosshair Code", isPresented: $isShowingImportAlert) {
			TextField("0;P;c;5;...", text: $importCodeText)
			Button("Apply") {
				if let parsed = CrosshairCodeCodec.parse(importCodeText) {
					let existingName = profile.name
					profile = parsed
					if !existingName.isEmpty { profile.name = existingName }
					customColor = profile.primary.resolvedColor
					copiedCode = false
				}
				importCodeText = ""
			}
			Button("Cancel", role: .cancel) {
				importCodeText = ""
			}
		}
		.sheet(isPresented: $isShowingBackgroundPicker) {
			NavigationStack {
				CrosshairBackgroundPickerSheet(
					selectedBackground: $previewBackground,
					previewLayer: profile.primary
				)
			}
		}
		.sheet(isPresented: $isShowingAddToGame) {
			NavigationStack {
				AddCrosshairToGameSheet(
					profile: profile,
					cloudSettings: cloudSettings,
					parsedCloud: parsedCloud
				) { updated, message in
					cloudSettings = updated
					parsedCloud = try? PlayerSettingsPayloadCodec.parse(updated.data)
					statusMessage = message
					onAddedToGame?(updated, message)
				}
			}
		}
		.observingValorantRunning($isValorantRunning)
		.onDisappear {
			copyResetTask?.cancel()
			copyResetTask = nil
		}
		.task {
			await CloudCrosshairCacheStore.shared.awaitLoaded()
			if cloudSettings == nil, let cached = CloudCrosshairCacheStore.shared.cachedSettings(for: accountManager.activeAccount?.id) {
				cloudSettings = cached
				parsedCloud = try? PlayerSettingsPayloadCodec.parse(cached.data)
			} else if cloudSettings == nil, let client = accountManager.activeAccount?.client {
				if let settings = try? await client.getPlayerSettings() {
					cloudSettings = settings
					parsedCloud = try? PlayerSettingsPayloadCodec.parse(settings.data)
					CloudCrosshairCacheStore.shared.save(settings, for: accountManager.activeAccount?.id)
				}
			}
		}
	}
	
	private var pinnedStage: some View {
		VStack(spacing: 8) {
			ZStack(alignment: .topTrailing) {
				CrosshairStageBackground(style: previewBackground)
					.zIndex(0)
				CrosshairCanvasView(
					layer: profile.primary,
					scale: 3.0,
					simulateMovementError: simulateMovementError,
					simulateFiringError: simulateFiringError
				)
				.frame(maxWidth: .infinity, maxHeight: .infinity)
				.zIndex(1)
				
				Button {
					isShowingBackgroundPicker = true
				} label: {
					HStack(spacing: 4) {
						Image(systemName: "photo.fill")
						Text(previewBackground.localizedTitle)
					}
					.font(.caption2.weight(.semibold))
					.foregroundStyle(.white)
					.padding(.horizontal, 9)
					.padding(.vertical, 5)
					.background(.black.opacity(Double(0.5)), in: Capsule())
				}
				.padding(8)
				.zIndex(2)
			}
			.frame(height: 158)
			.frame(maxWidth: .infinity)
			.clipShape(RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
			.overlay {
				RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
					.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.75)
			}
			
			HStack(spacing: 6) {
				stagePill(title: "Move", icon: "figure.walk", isActive: simulateMovementError) {
					simulateMovementError.toggle()
				}
				stagePill(title: "Fire", icon: "flame.fill", isActive: simulateFiringError) {
					simulateFiringError.toggle()
				}
				Spacer()
				stagePill(
					title: copiedCode ? "Copied" : "Copy",
					icon: copiedCode ? "checkmark" : "doc.on.doc",
					isActive: copiedCode,
					activeTint: .valorantPositive
				) {
					UIPasteboard.general.string = profile.shareCode
					AppHaptics.impact(.light)
					copyResetTask?.cancel()
					copiedCode = true
					copyResetTask = Task { @MainActor in
						try? await Task.sleep(nanoseconds: 1_800_000_000)
						guard !Task.isCancelled else { return }
						copiedCode = false
					}
				}
				stagePill(title: "Import", icon: "square.and.arrow.down", isActive: false) {
					isShowingImportAlert = true
				}
			}
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 10)
		.background(Color.groupedBackground)
	}
	
	private func stagePill(
		title: LocalizedStringKey,
		icon: String,
		isActive: Bool,
		activeTint: Color? = nil,
		action: @escaping () -> Void
	) -> some View {
		let tint = activeTint ?? appAccent
		return Button {
			withAnimation(.easeInOut(duration: Double(0.15))) {
				action()
			}
		} label: {
			HStack(spacing: 4) {
				Image(systemName: icon)
					.font(.system(size: 10, weight: .bold))
				Text(title)
					.font(.caption2.weight(.semibold))
			}
			.foregroundStyle(isActive ? Color.white : Color.secondary)
			.padding(.horizontal, 9)
			.padding(.vertical, 5.5)
			.background(
				isActive ? tint : Color.secondaryGroupedBackground,
				in: Capsule()
			)
		}
		.buttonStyle(.reconCardPress)
	}
	
	private var stylePanel: some View {
		VStack(alignment: .leading, spacing: 14) {
			VStack(alignment: .leading, spacing: 8) {
				ReconSectionHeader("Profile Name", systemImage: "textformat")
				TextField("Profile Name", text: $profile.name)
					.padding(.horizontal, 14)
					.padding(.vertical, 11)
					.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
			}
			
			VStack(alignment: .leading, spacing: 8) {
				ReconSectionHeader("Color", systemImage: "paintpalette.fill")
				VStack(spacing: 12) {
					LazyVGrid(columns: swatchColumns, spacing: 8) {
						ForEach(CrosshairColorPreset.allCases) { preset in
							colorSwatchButton(preset)
						}
					}
					if profile.primary.colorPreset == .custom {
						SettingsRowDivider(leadingInset: 0)
						ColorPicker("Custom Color", selection: $customColor, supportsOpacity: false)
							.onChange(of: customColor) { newColor in
								profile.primary.customColorHex = newColor.rgbaHexString
							}
					}
				}
				.padding(14)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
			
			VStack(alignment: .leading, spacing: 8) {
				ReconSectionHeader("Outlines & Center Dot", systemImage: "circle.dotted")
				VStack(spacing: 0) {
					VStack(spacing: 10) {
						Toggle("Outlines", isOn: $profile.primary.outlinesEnabled)
							.tint(appAccent)
						if profile.primary.outlinesEnabled {
							sliderRow("Outline Opacity", value: $profile.primary.outlineOpacity, range: Double(0)...Double(1), step: Double(0.05))
							sliderRow("Outline Thickness", value: $profile.primary.outlineThickness, range: Double(1)...Double(6), step: Double(1))
						}
					}
					.padding(14)
					
					SettingsRowDivider(leadingInset: 14)
					
					VStack(spacing: 10) {
						Toggle("Center Dot", isOn: $profile.primary.centerDotEnabled)
							.tint(appAccent)
						if profile.primary.centerDotEnabled {
							sliderRow("Center Dot Opacity", value: $profile.primary.centerDotOpacity, range: Double(0)...Double(1), step: Double(0.05))
							sliderRow("Center Dot Thickness", value: $profile.primary.centerDotThickness, range: Double(1)...Double(6), step: Double(1))
						}
					}
					.padding(14)
				}
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
		}
	}
	
	private func colorSwatchButton(_ preset: CrosshairColorPreset) -> some View {
		let isSelected = profile.primary.colorPreset == preset
		return Button {
			withAnimation(.easeInOut(duration: Double(0.15))) {
				profile.primary.colorPreset = preset
				if preset != .custom {
					customColor = preset.color
				}
			}
		} label: {
			VStack(spacing: 4) {
				Circle()
					.fill(preset == .custom ? customColor : preset.color)
					.frame(width: 28, height: 28)
					.overlay {
						Circle()
							.strokeBorder(isSelected ? appAccent : Color.primary.opacity(Double(0.2)), lineWidth: isSelected ? 2.5 : 0.75)
					}
					.overlay {
						if preset == .custom {
							Image(systemName: "eyedropper")
								.font(.system(size: 10, weight: .bold))
								.foregroundStyle(.white)
								.shadow(radius: 2)
						}
					}
				Text(preset.displayName)
					.font(.system(size: 9, weight: isSelected ? .bold : .medium))
					.foregroundStyle(isSelected ? .primary : .secondary)
					.lineLimit(1)
					.minimumScaleFactor(0.75)
			}
			.padding(.vertical, 6)
			.frame(maxWidth: .infinity)
			.background(
				isSelected ? appAccent.opacity(Double(0.12)) : Color.tertiaryGroupedBackground,
				in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
			)
		}
		.buttonStyle(.reconCardPress)
	}
	
	private func linePanel(
		title: LocalizedStringKey,
		toggleTitle: LocalizedStringKey,
		lines: Binding<CrosshairLineSettings>,
		maxOffset: Double
	) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader(title, systemImage: "plus")
			
			VStack(spacing: 12) {
				Toggle(toggleTitle, isOn: lines.isShown)
					.tint(appAccent)
				
				if lines.wrappedValue.isShown {
					SettingsRowDivider(leadingInset: 0)
					sliderRow("Opacity", value: lines.opacity, range: Double(0)...Double(1), step: Double(0.05))
					sliderRow("Length", value: lines.length, range: Double(0)...Double(20), step: Double(1))
					Toggle("Independent Vertical Length", isOn: lines.independentLength)
						.tint(appAccent)
					if lines.wrappedValue.independentLength {
						sliderRow("Vertical Length", value: lines.verticalLength, range: Double(0)...Double(20), step: Double(1))
					}
					sliderRow("Thickness", value: lines.thickness, range: Double(1)...Double(10), step: Double(1))
					sliderRow("Offset", value: lines.offset, range: Double(0)...maxOffset, step: Double(1))
					SettingsRowDivider(leadingInset: 0)
					Toggle("Movement Error", isOn: lines.movementError)
						.tint(appAccent)
					Toggle("Firing Error", isOn: lines.firingError)
						.tint(appAccent)
				}
			}
			.padding(14)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
	
	private var settingsPanel: some View {
		let shareCode = profile.shareCode
		return VStack(alignment: .leading, spacing: 14) {
			VStack(alignment: .leading, spacing: 8) {
				ReconSectionHeader("Share Code", systemImage: "doc.on.doc")
				VStack(alignment: .leading, spacing: 8) {
					Text(shareCode)
						.font(.system(.caption, design: .monospaced))
						.textSelection(.enabled)
						.frame(maxWidth: .infinity, alignment: .leading)
				}
				.padding(14)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
			
			VStack(alignment: .leading, spacing: 8) {
				ReconSectionHeader("Behavior", systemImage: "gearshape.fill")
				VStack(spacing: 0) {
					Toggle("Fade Crosshair with Firing Error", isOn: $profile.primary.fadeWithFiringError)
						.tint(appAccent)
						.padding(14)
					SettingsRowDivider(leadingInset: 14)
					Toggle("Show Spectated Player's Crosshair", isOn: $profile.primary.showSpectatedCrosshair)
						.tint(appAccent)
						.padding(14)
				}
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
		}
	}
	
	private var bottomActionDock: some View {
		VStack(spacing: 8) {
			if isValorantRunning && accountManager.activeAccount != nil {
				ValorantRunningSettingsWarning(
					message: "VALORANT is running. Close the game before uploading — you can still save locally."
				)
			}
			
			HStack(spacing: 10) {
				Button {
					savedStore.save(profile)
					onSavedLocally?(profile)
					statusMessage = String(localized: "Saved \"\(profile.name)\" locally.")
				} label: {
					Label("Save Local", systemImage: "bookmark.fill")
						.font(.subheadline.weight(.bold))
						.foregroundStyle(appAccent)
						.frame(maxWidth: .infinity)
						.frame(height: 44)
						.background(appAccent.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
				}
				.buttonStyle(.reconCardPress)
				
				if accountManager.activeAccount != nil {
					Button {
						isShowingAddToGame = true
					} label: {
						Label("In-Game", systemImage: "icloud.and.arrow.up.fill")
							.font(.subheadline.weight(.bold))
							.foregroundStyle(isValorantRunning ? Color.secondary : Color.white)
							.frame(maxWidth: .infinity)
							.frame(height: 44)
							.background(
								isValorantRunning ? Color.secondary.opacity(Double(0.24)) : appAccent,
								in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
							)
					}
					.buttonStyle(.reconCardPress)
					.disabled(isValorantRunning)
				}
			}
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 10)
		.background(.ultraThinMaterial)
		.overlay(alignment: .top) {
			Divider().opacity(Double(0.28))
		}
	}
	
	private func sliderRow(
		_ label: LocalizedStringKey,
		value: Binding<Double>,
		range: ClosedRange<Double>,
		step: Double
	) -> some View {
		VStack(alignment: .leading, spacing: 4) {
			HStack {
				Text(label)
					.font(.subheadline)
				Spacer()
				Text(CrosshairCodeCodec.formatNumber(value.wrappedValue))
					.font(.subheadline.weight(.semibold).monospacedDigit())
					.foregroundStyle(.secondary)
			}
			Slider(value: value, in: range, step: step)
				.tint(appAccent)
		}
	}
}
