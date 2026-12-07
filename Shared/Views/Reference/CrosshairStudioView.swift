import SwiftUI
import ValorantAPI

// MARK: - Crosshairs Hub View (Selector + Studio)

struct CrosshairStudioView: View {
	@EnvironmentObject private var accountManager: AccountManager
	@EnvironmentObject private var savedStore: SavedCrosshairStore
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var cloudSettings: PlayerSettings?
	@State private var parsedCloud: ParsedPlayerSettings?
	@State private var isLoadingCloud = false
	@State private var cloudError: String?
	
	@State private var selectedCrosshair: CrosshairProfile = CrosshairProfile.presets.first ?? CrosshairProfile(name: "Default")
	@State private var copiedCode = false
	@State private var statusBanner: String?
	@State private var errorBanner: String?
	
	@State private var creatorProfile: CrosshairProfile?
	@State private var isShowingImportAlert = false
	@State private var importCodeText = ""
	@State private var slotPickerTarget: CrosshairProfile?
	@State private var isUploadingToCloud = false
	
	private let gridColumns = [
		GridItem(.flexible(), spacing: 10),
		GridItem(.flexible(), spacing: 10),
	]
	
	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 20) {
				if let statusBanner {
					bannerView(text: statusBanner, tint: .valorantPositive, icon: "checkmark.circle.fill") {
						self.statusBanner = nil
					}
				}
				if let errorBanner {
					bannerView(text: errorBanner, tint: .valorantRed, icon: "exclamationmark.triangle.fill") {
						self.errorBanner = nil
					}
				}
				
				selectedCrosshairHero
				
				quickActionsRow
				
				cloudCrosshairsSection
				
				if !savedStore.savedCrosshairs.isEmpty {
					savedCrosshairsSection
				}
				
				presetsSection
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Crosshairs")
		.navigationBarTitleDisplayMode(.inline)
		.refreshable {
			await fetchCloudCrosshairs()
		}
		.task {
			if cloudSettings == nil {
				await fetchCloudCrosshairs()
			}
		}
		.sheet(item: $creatorProfile) { profile in
			NavigationStack {
				CrosshairCreatorView(
					initialProfile: profile,
					onSavedLocally: { saved in
						selectedCrosshair = saved
						statusBanner = "Saved \"\(saved.name)\" to your Crosshair Library."
					},
					onAddedToGame: { updatedSettings, message in
						cloudSettings = updatedSettings
						parsedCloud = try? PlayerSettingsPayloadCodec.parse(updatedSettings.data)
						statusBanner = message
					}
				)
			}
		}
		.sheet(item: $slotPickerTarget) { profile in
			NavigationStack {
				AddCrosshairToGameSheet(
					profile: profile,
					cloudSettings: cloudSettings,
					parsedCloud: parsedCloud
				) { updatedSettings, message in
					cloudSettings = updatedSettings
					parsedCloud = try? PlayerSettingsPayloadCodec.parse(updatedSettings.data)
					statusBanner = message
				}
			}
		}
		.alert("Import Crosshair Code", isPresented: $isShowingImportAlert) {
			TextField("0;P;c;5;...", text: $importCodeText)
			Button("Import") {
				if var parsed = CrosshairCodeCodec.parse(importCodeText) {
					parsed.name = "Imported"
					savedStore.save(parsed)
					selectedCrosshair = parsed
					copiedCode = false
					statusBanner = "Imported crosshair code."
				} else {
					errorBanner = "Invalid crosshair code format."
				}
				importCodeText = ""
			}
			Button("Cancel", role: .cancel) {
				importCodeText = ""
			}
		} message: {
			Text("Paste a VALORANT crosshair code (e.g. 0;P;c;5;...).")
		}
	}
	
	// MARK: - Hero Selected Crosshair
	
	private var selectedCrosshairHero: some View {
		let code = selectedCrosshair.shareCode
		return VStack(spacing: 14) {
			ZStack {
				RoundedRectangle(cornerRadius: AppRadius.hero, style: .continuous)
					.fill(Color(white: 0.14))
				CrosshairCanvasView(layer: selectedCrosshair.primary, scale: 3.2)
			}
			.frame(height: 170)
			.overlay(
				RoundedRectangle(cornerRadius: AppRadius.hero, style: .continuous)
					.strokeBorder(Color.white.opacity(Double(0.08)), lineWidth: 1)
			)
			
			HStack {
				VStack(alignment: .leading, spacing: 2) {
					Text(selectedCrosshair.name)
						.font(.headline.weight(.bold))
					Text(code)
						.font(.system(.caption2, design: .monospaced))
						.foregroundStyle(.secondary)
						.lineLimit(2)
				}
				Spacer()
			}
			
			HStack(spacing: 8) {
				Button {
					UIPasteboard.general.string = code
					copiedCode = true
				} label: {
					Label(copiedCode ? "Copied" : "Copy Code", systemImage: copiedCode ? "checkmark" : "doc.on.doc")
						.font(.caption.weight(.semibold))
						.foregroundStyle(copiedCode ? Color.valorantPositive : Color.valorantRed)
						.padding(.horizontal, 12)
						.padding(.vertical, 8)
						.background(
							(copiedCode ? Color.valorantPositive : Color.valorantRed).opacity(Double(0.14)),
							in: Capsule()
						)
				}
				.buttonStyle(.reconCardPress)
				
				Button {
					creatorProfile = selectedCrosshair
				} label: {
					Label("Customize", systemImage: "slider.horizontal.3")
						.font(.caption.weight(.semibold))
						.foregroundStyle(Color.accentColor)
						.padding(.horizontal, 12)
						.padding(.vertical, 8)
						.background(Color.accentColor.opacity(Double(0.14)), in: Capsule())
				}
				.buttonStyle(.reconCardPress)
				
				Spacer()
				
				if accountManager.activeAccount != nil {
					Button {
						slotPickerTarget = selectedCrosshair
					} label: {
						Label("Add to Game", systemImage: "icloud.and.arrow.up")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.white)
							.padding(.horizontal, 12)
							.padding(.vertical, 8)
							.background(Color.valorantBlue, in: Capsule())
					}
					.buttonStyle(.reconCardPress)
				}
			}
		}
		.padding(14)
		.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme)
	}
	
	// MARK: - Quick Actions
	
	private var quickActionsRow: some View {
		HStack(spacing: 10) {
			Button {
				creatorProfile = CrosshairProfile(name: "Custom Crosshair")
			} label: {
				HStack(spacing: 8) {
					Image(systemName: "plus.circle.fill")
						.font(.subheadline.weight(.bold))
					Text("Create Crosshair")
						.font(.subheadline.weight(.semibold))
				}
				.foregroundStyle(.white)
				.frame(maxWidth: .infinity)
				.padding(.vertical, 12)
				.background(Color.valorantRed, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
			}
			.buttonStyle(.reconCardPress)
			
			Button {
				isShowingImportAlert = true
			} label: {
				HStack(spacing: 8) {
					Image(systemName: "square.and.arrow.down")
						.font(.subheadline.weight(.bold))
					Text("Import Code")
						.font(.subheadline.weight(.semibold))
				}
				.foregroundStyle(.primary)
				.frame(maxWidth: .infinity)
				.padding(.vertical, 12)
				.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
			}
			.buttonStyle(.reconCardPress)
		}
	}
	
	// MARK: - Cloud Crosshairs
	
	private var cloudCrosshairsSection: some View {
		VStack(alignment: .leading, spacing: 10) {
			ReconSectionHeader("In-Game Crosshairs", systemImage: "icloud.fill") {
				if let parsedCloud {
					Text("\(parsedCloud.crosshairProfiles.count)/\(parsedCloud.maxCrosshairSlots) slots")
						.font(.caption.weight(.semibold).monospacedDigit())
						.foregroundStyle(.secondary)
				}
			}
			
			if isLoadingCloud {
				HStack(spacing: 10) {
					ProgressView()
					Text("Loading in-game crosshair slots...")
						.font(.subheadline)
						.foregroundStyle(.secondary)
				}
				.frame(maxWidth: .infinity, alignment: .leading)
				.padding(14)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			} else if let parsedCloud {
				LazyVGrid(columns: gridColumns, spacing: 10) {
					ForEach(Array(parsedCloud.crosshairProfiles.enumerated()), id: \.offset) { index, profile in
						crosshairTile(
							profile: profile,
							badge: index == parsedCloud.activeCrosshairIndex ? "Active" : "Slot \(index + 1)",
							isSelected: selectedCrosshair.shareCode == profile.shareCode
						)
					}
				}
			} else if let cloudError {
				VStack(alignment: .leading, spacing: 8) {
					Text(cloudError)
						.font(.caption)
						.foregroundStyle(.secondary)
					Button {
						Task { await fetchCloudCrosshairs() }
					} label: {
						Label("Retry", systemImage: "arrow.clockwise")
							.font(.caption.weight(.semibold))
					}
				}
				.frame(maxWidth: .infinity, alignment: .leading)
				.padding(14)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
		}
	}
	
	// MARK: - Saved Crosshairs
	
	private var savedCrosshairsSection: some View {
		VStack(alignment: .leading, spacing: 10) {
			ReconSectionHeader("Your Custom Crosshairs", systemImage: "bookmark.fill") {
				Text("\(savedStore.savedCrosshairs.count)")
					.font(.caption.weight(.semibold).monospacedDigit())
					.foregroundStyle(.secondary)
			}
			
			LazyVGrid(columns: gridColumns, spacing: 10) {
				ForEach(savedStore.savedCrosshairs) { profile in
					crosshairTile(
						profile: profile,
						badge: "Saved",
						isSelected: selectedCrosshair.id == profile.id
					)
					.contextMenu {
						Button {
							creatorProfile = profile
						} label: {
							Label("Edit", systemImage: "slider.horizontal.3")
						}
						Button(role: .destructive) {
							savedStore.delete(id: profile.id)
						} label: {
							Label("Delete", systemImage: "trash")
						}
					}
				}
			}
		}
	}
	
	// MARK: - Presets
	
	private var presetsSection: some View {
		VStack(alignment: .leading, spacing: 10) {
			ReconSectionHeader("Pro & Classic Presets", systemImage: "sparkles")
			
			LazyVGrid(columns: gridColumns, spacing: 10) {
				ForEach(CrosshairProfile.presets) { preset in
					crosshairTile(
						profile: preset,
						badge: preset.primary.resolvedColorName,
						isSelected: selectedCrosshair.shareCode == preset.shareCode
					)
				}
			}
		}
	}
	
	private func crosshairTile(profile: CrosshairProfile, badge: String, isSelected: Bool) -> some View {
		Button {
			withAnimation(.easeInOut(duration: Double(0.15))) {
				selectedCrosshair = profile
				copiedCode = false
			}
		} label: {
			VStack(spacing: 8) {
				ZStack {
					RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
						.fill(Color(white: 0.14))
					CrosshairCanvasView(layer: profile.primary, scale: 1.55)
				}
				.frame(height: 82)
				
				HStack(spacing: 4) {
					Text(profile.name)
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.primary)
						.lineLimit(1)
					Spacer(minLength: 4)
					Text(badge)
						.font(.caption2.weight(.medium))
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
			}
			.padding(10)
			.reconSurface(
				radius: AppRadius.largeCard,
				colorScheme: colorScheme,
				accentTint: isSelected ? .accentColor : nil
			)
			.overlay(
				RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
					.strokeBorder(isSelected ? Color.accentColor : Color.clear, lineWidth: 1.5)
			)
		}
		.buttonStyle(.reconCardPress)
	}
	
	private func bannerView(text: String, tint: Color, icon: String, onDismiss: @escaping () -> Void) -> some View {
		HStack(spacing: 10) {
			Image(systemName: icon)
				.foregroundStyle(tint)
			Text(text)
				.font(.subheadline.weight(.medium))
			Spacer()
			Button(action: onDismiss) {
				Image(systemName: "xmark.circle.fill")
					.foregroundStyle(.secondary)
			}
			.buttonStyle(.plain)
		}
		.padding(14)
		.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme, accentTint: tint)
	}
	
	private func fetchCloudCrosshairs() async {
		guard let client = accountManager.activeAccount?.client else {
			cloudError = "Sign in to load your in-game crosshair slots."
			return
		}
		isLoadingCloud = true
		cloudError = nil
		defer { isLoadingCloud = false }
		
		do {
			let settings = try await client.getPlayerSettings()
			cloudSettings = settings
			parsedCloud = try PlayerSettingsPayloadCodec.parse(settings.data)
		} catch {
			cloudError = error.localizedDescription
		}
	}
}

// MARK: - In-Game Crosshair Creator

struct CrosshairCreatorView: View {
	@EnvironmentObject private var accountManager: AccountManager
	@EnvironmentObject private var savedStore: SavedCrosshairStore
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var profile: CrosshairProfile
	@State private var previewBackground: CrosshairPreviewBackground = .grid
	@State private var customColor: Color
	@State private var copiedCode = false
	@State private var isShowingImportAlert = false
	@State private var importCodeText = ""
	@State private var isShowingAddToGame = false
	@State private var cloudSettings: PlayerSettings?
	@State private var parsedCloud: ParsedPlayerSettings?
	@State private var statusMessage: String?
	
	var onSavedLocally: ((CrosshairProfile) -> Void)?
	var onAddedToGame: ((PlayerSettings, String) -> Void)?
	
	init(
		initialProfile: CrosshairProfile = CrosshairProfile(name: "Custom Crosshair"),
		onSavedLocally: ((CrosshairProfile) -> Void)? = nil,
		onAddedToGame: ((PlayerSettings, String) -> Void)? = nil
	) {
		self._profile = State(initialValue: initialProfile)
		self._customColor = State(initialValue: initialProfile.primary.resolvedColor)
		self.onSavedLocally = onSavedLocally
		self.onAddedToGame = onAddedToGame
	}
	
	var body: some View {
		VStack(spacing: 0) {
			// Sticky Live Preview Stage (like in-game Crosshair settings)
			previewStage
			
			Form {
				if let statusMessage {
					Section {
						Label(statusMessage, systemImage: "checkmark.circle.fill")
							.foregroundStyle(Color.valorantPositive)
					}
				}
				
				Section("Profile") {
					TextField("Profile Name", text: $profile.name)
					
					VStack(alignment: .leading, spacing: 6) {
						Text("Share Code")
							.font(.caption)
							.foregroundStyle(.secondary)
						Text(profile.shareCode)
							.font(.system(.caption, design: .monospaced))
							.textSelection(.enabled)
					}
					
					HStack(spacing: 12) {
						Button {
							UIPasteboard.general.string = profile.shareCode
							copiedCode = true
						} label: {
							Label(copiedCode ? "Copied" : "Copy Code", systemImage: copiedCode ? "checkmark" : "doc.on.doc")
						}
						
						Spacer()
						
						Button("Import Code") {
							isShowingImportAlert = true
						}
					}
				}
				
				Section("Crosshair") {
					Picker("Color", selection: $profile.primary.colorPreset) {
						ForEach(CrosshairColorPreset.allCases) { preset in
							HStack {
								Circle()
									.fill(preset.color)
									.frame(width: 12, height: 12)
								Text(preset.displayName)
							}
							.tag(preset)
						}
					}
					
					if profile.primary.colorPreset == .custom {
						ColorPicker("Custom Color", selection: $customColor, supportsOpacity: false)
							.onChange(of: customColor) { newColor in
								profile.primary.customColorHex = newColor.rgbaHexString
							}
					}
					
					Toggle("Outlines", isOn: $profile.primary.outlinesEnabled)
					if profile.primary.outlinesEnabled {
						sliderRow("Outline Opacity", value: $profile.primary.outlineOpacity, range: Double(0)...Double(1), step: Double(0.05))
						sliderRow("Outline Thickness", value: $profile.primary.outlineThickness, range: Double(1)...Double(6), step: Double(1))
					}
					
					Toggle("Center Dot", isOn: $profile.primary.centerDotEnabled)
					if profile.primary.centerDotEnabled {
						sliderRow("Center Dot Opacity", value: $profile.primary.centerDotOpacity, range: Double(0)...Double(1), step: Double(0.05))
						sliderRow("Center Dot Thickness", value: $profile.primary.centerDotThickness, range: Double(1)...Double(6), step: Double(1))
					}
					
					Toggle("Fade Crosshair with Firing Error", isOn: $profile.primary.fadeWithFiringError)
					Toggle("Show Spectated Player's Crosshair", isOn: $profile.primary.showSpectatedCrosshair)
				}
				
				lineSection(title: "Inner Lines", lines: $profile.primary.innerLines, maxOffset: Double(20))
				lineSection(title: "Outer Lines", lines: $profile.primary.outerLines, maxOffset: Double(40))
				
				Section {
					Button {
						savedStore.save(profile)
						onSavedLocally?(profile)
						statusMessage = "Saved \"\(profile.name)\" locally."
					} label: {
						Label("Save to Crosshair Library", systemImage: "bookmark.fill")
							.font(.subheadline.weight(.semibold))
					}
					
					if accountManager.activeAccount != nil {
						Button {
							isShowingAddToGame = true
						} label: {
							Label("Add to In-Game Crosshair Slot", systemImage: "icloud.and.arrow.up.fill")
								.font(.subheadline.weight(.semibold))
								.foregroundStyle(Color.valorantBlue)
						}
					}
				}
			}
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
		.task {
			if cloudSettings == nil, let client = accountManager.activeAccount?.client {
				if let settings = try? await client.getPlayerSettings() {
					cloudSettings = settings
					parsedCloud = try? PlayerSettingsPayloadCodec.parse(settings.data)
				}
			}
		}
	}
	
	private var previewStage: some View {
		VStack(spacing: 8) {
			ZStack(alignment: .bottomTrailing) {
				CrosshairStageBackground(style: previewBackground)
				CrosshairCanvasView(layer: profile.primary, scale: 3.0)
					.frame(maxWidth: .infinity, maxHeight: .infinity)
				
				Picker("Stage", selection: $previewBackground) {
					ForEach(CrosshairPreviewBackground.allCases) { bg in
						Text(bg.rawValue).tag(bg)
					}
				}
				.pickerStyle(.menu)
				.padding(6)
				.background(.ultraThinMaterial, in: Capsule())
				.padding(10)
			}
			.frame(height: 170)
			.clipShape(RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
			.padding(.horizontal, 16)
			.padding(.vertical, 10)
		}
		.background(Color.groupedBackground)
	}
	
	private func lineSection(
		title: String,
		lines: Binding<CrosshairLineSettings>,
		maxOffset: Double
	) -> some View {
		Section(title) {
			Toggle("Show \(title)", isOn: lines.isShown)
			if lines.wrappedValue.isShown {
				sliderRow("Opacity", value: lines.opacity, range: Double(0)...Double(1), step: Double(0.05))
				sliderRow("Length", value: lines.length, range: Double(0)...Double(20), step: Double(1))
				Toggle("Independent Vertical Length", isOn: lines.independentLength)
				if lines.wrappedValue.independentLength {
					sliderRow("Vertical Length", value: lines.verticalLength, range: Double(0)...Double(20), step: Double(1))
				}
				sliderRow("Thickness", value: lines.thickness, range: Double(1)...Double(10), step: Double(1))
				sliderRow("Offset", value: lines.offset, range: Double(0)...maxOffset, step: Double(1))
				Toggle("Movement Error", isOn: lines.movementError)
				Toggle("Firing Error", isOn: lines.firingError)
			}
		}
	}
	
	private func sliderRow(
		_ label: String,
		value: Binding<Double>,
		range: ClosedRange<Double>,
		step: Double
	) -> some View {
		VStack(alignment: .leading, spacing: 4) {
			HStack {
				Text(label)
				Spacer()
				Text(CrosshairCodeCodec.formatNumber(value.wrappedValue))
					.font(.subheadline.monospacedDigit())
					.foregroundStyle(.secondary)
			}
			Slider(value: value, in: range, step: step)
		}
	}
}

// MARK: - Add Crosshair to In-Game Slot Sheet

struct AddCrosshairToGameSheet: View {
	let profile: CrosshairProfile
	@State var cloudSettings: PlayerSettings?
	@State var parsedCloud: ParsedPlayerSettings?
	var onCompleted: (PlayerSettings, String) -> Void
	
	@EnvironmentObject private var accountManager: AccountManager
	@Environment(\.dismiss) private var dismiss
	
	@State private var setAsActive = true
	@State private var isLoading = false
	@State private var isSaving = false
	@State private var errorText: String?
	
	var body: some View {
		Form {
			Section("Crosshair to Add") {
				HStack(spacing: 12) {
					ZStack {
						RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
							.fill(Color(white: 0.14))
						CrosshairCanvasView(layer: profile.primary, scale: 1.3)
					}
					.frame(width: 56, height: 56)
					
					VStack(alignment: .leading, spacing: 2) {
						Text(profile.name)
							.font(.headline)
						Text(profile.shareCode)
							.font(.system(.caption2, design: .monospaced))
							.foregroundStyle(.secondary)
							.lineLimit(2)
					}
				}
				
				Toggle("Set as Active In-Game Crosshair", isOn: $setAsActive)
			}
			
			if isLoading {
				Section {
					HStack(spacing: 10) {
						ProgressView()
						Text("Checking available in-game crosshair slots...")
					}
				}
			} else if let parsedCloud {
				let freeSlots = parsedCloud.availableCrosshairSlots
				Section("In-Game Slots (\(parsedCloud.crosshairProfiles.count)/\(parsedCloud.maxCrosshairSlots) used)") {
					if freeSlots > 0 {
						Button {
							Task { await pushCrosshair(replacingSlot: nil) }
						} label: {
							HStack {
								Label("Add to Next Free Slot (Slot \(parsedCloud.crosshairProfiles.count + 1))", systemImage: "plus.circle.fill")
									.font(.subheadline.weight(.semibold))
								Spacer()
								if isSaving { ProgressView() }
							}
						}
						.disabled(isSaving)
					} else {
						Text("All \(parsedCloud.maxCrosshairSlots) in-game slots are currently used. Tap a slot below to replace it.")
							.font(.caption)
							.foregroundStyle(.secondary)
					}
				}
				
				Section("Or Replace an Existing Slot") {
					ForEach(Array(parsedCloud.crosshairProfiles.enumerated()), id: \.offset) { index, existing in
						Button {
							Task { await pushCrosshair(replacingSlot: index) }
						} label: {
							HStack(spacing: 12) {
								ZStack {
									RoundedRectangle(cornerRadius: 8, style: .continuous)
										.fill(Color(white: 0.14))
									CrosshairCanvasView(layer: existing.primary, scale: 1.0)
								}
								.frame(width: 40, height: 40)
								
								VStack(alignment: .leading, spacing: 2) {
									Text(existing.name)
										.font(.subheadline.weight(.semibold))
										.foregroundStyle(.primary)
									Text(index == parsedCloud.activeCrosshairIndex ? "Slot \(index + 1) • Active" : "Slot \(index + 1)")
										.font(.caption)
										.foregroundStyle(.secondary)
								}
								Spacer()
								Text("Replace")
									.font(.caption.weight(.semibold))
									.foregroundStyle(Color.valorantRed)
							}
						}
						.disabled(isSaving)
					}
				}
			}
			
			if let errorText {
				Section {
					Text(errorText)
						.font(.caption)
						.foregroundStyle(Color.valorantRed)
				}
			}
		}
		.navigationTitle("Add to In-Game")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .cancellationAction) {
				Button("Cancel") { dismiss() }
			}
		}
		.task {
			if cloudSettings == nil || parsedCloud == nil {
				await loadCloud()
			}
		}
	}
	
	private func loadCloud() async {
		guard let client = accountManager.activeAccount?.client else {
			errorText = "Sign in to access your Riot cloud settings."
			return
		}
		isLoading = true
		errorText = nil
		defer { isLoading = false }
		
		do {
			let settings = try await client.getPlayerSettings()
			cloudSettings = settings
			parsedCloud = try PlayerSettingsPayloadCodec.parse(settings.data)
		} catch {
			errorText = error.localizedDescription
		}
	}
	
	private func pushCrosshair(replacingSlot slotIndex: Int?) async {
		guard let client = accountManager.activeAccount?.client,
			  let rawData = cloudSettings?.data else {
			errorText = "Cloud settings not loaded."
			return
		}
		isSaving = true
		errorText = nil
		defer { isSaving = false }
		
		do {
			let updatedData = try PlayerSettingsPayloadCodec.addingCrosshair(
				profile,
				into: rawData,
				replacingSlot: slotIndex,
				setActive: setAsActive
			)
			try await client.savePlayerSettings(updatedData)
			let updatedSettings = PlayerSettings(data: updatedData)
			let msg = if let slotIndex {
				"Replaced Slot \(slotIndex + 1) with \"\(profile.name)\" in Riot Cloud."
			} else {
				"Added \"\(profile.name)\" to your in-game crosshair slots."
			}
			onCompleted(updatedSettings, msg)
			dismiss()
		} catch {
			errorText = error.localizedDescription
		}
	}
}
