import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct PlayerSettingsInspectorView: View {
	let parsed: ParsedPlayerSettings
	var accountLabel: String?
	var subtitleNote: String?
	
	@Environment(\.colorScheme) private var colorScheme
	@State private var selectedProfileIndex: Int
	@State private var copiedCode = false
	@State private var editorProfile: CrosshairProfile?
	
	init(
		parsed: ParsedPlayerSettings,
		accountLabel: String? = nil,
		subtitleNote: String? = nil
	) {
		self.parsed = parsed
		self.accountLabel = accountLabel
		self.subtitleNote = subtitleNote
		self._selectedProfileIndex = State(initialValue: parsed.activeCrosshairIndex)
	}
	
	private var selectedProfile: CrosshairProfile {
		guard parsed.crosshairProfiles.indices.contains(selectedProfileIndex) else {
			return parsed.crosshairProfiles.first ?? CrosshairProfile(name: String(localized: "Default"))
		}
		return parsed.crosshairProfiles[selectedProfileIndex]
	}
	
	private var isActiveSlot: Bool {
		selectedProfileIndex == parsed.activeCrosshairIndex
	}
	
	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 22) {
				headerSection
				crosshairSection
				sensitivitySection
				keybindsSection
				crosshairSettingsDetailSection
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Settings Inspector")
		.navigationBarTitleDisplayMode(.inline)
		.sheet(item: $editorProfile) { profile in
			NavigationStack {
				CrosshairCreatorView(initialProfile: profile)
			}
		}
	}
	
	// MARK: - Header
	
	private var headerSection: some View {
		VStack(alignment: .leading, spacing: 6) {
			Text("Settings Inspector")
				.font(.title2.weight(.bold))
			
			Text("Inspect your settings snapshots: crosshairs drawn with codes to copy, sensitivity and keybinds, and detailed crosshair values. PC settings only.")
				.font(.subheadline)
				.foregroundStyle(.secondary)
			
			HStack(spacing: 6) {
				Text(subtitleNote ?? String(localized: "PC Settings"))
				if let accountLabel, !accountLabel.isEmpty {
					Text("•")
					Text(accountLabel)
				}
			}
			.font(.caption.weight(.medium))
			.foregroundStyle(.secondary)
			.padding(.top, 2)
		}
	}
	
	// MARK: - Crosshair
	
	private var crosshairSection: some View {
		VStack(alignment: .leading, spacing: 14) {
			ReconSectionHeader("Crosshair", systemImage: "scope") {
				Text("\(parsed.crosshairProfiles.count)/\(parsed.maxCrosshairSlots) slots")
					.font(.caption.weight(.semibold).monospacedDigit())
					.foregroundStyle(.secondary)
			}
			
			// Large Crosshair Preview
			VStack(spacing: 12) {
				ZStack {
					RoundedRectangle(cornerRadius: AppRadius.hero, style: .continuous)
						.fill(Color(white: 0.14))
					CrosshairCanvasView(layer: selectedProfile.primary, scale: 3.4)
				}
				.frame(width: 210, height: 210)
				.overlay(
					RoundedRectangle(cornerRadius: AppRadius.hero, style: .continuous)
						.strokeBorder(Color.white.opacity(Double(0.08)), lineWidth: 1)
				)
				
				HStack(spacing: 6) {
					Text(selectedProfile.name)
						.font(.headline.weight(.bold))
					if isActiveSlot {
						Image(systemName: "checkmark.circle.fill")
							.font(.subheadline)
							.foregroundStyle(.secondary)
					}
				}
			}
			.frame(maxWidth: .infinity)
			
			// Profile Selector Strip
			ScrollView(.horizontal, showsIndicators: false) {
				HStack(spacing: 12) {
					ForEach(Array(parsed.crosshairProfiles.enumerated()), id: \.offset) { index, profile in
						let isSelected = index == selectedProfileIndex
						Button {
							withAnimation(.easeInOut(duration: Double(0.15))) {
								selectedProfileIndex = index
								copiedCode = false
							}
						} label: {
							VStack(spacing: 6) {
								ZStack {
									RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
										.fill(Color(white: 0.14))
									CrosshairCanvasView(layer: profile.primary, scale: 1.35)
								}
								.frame(width: 72, height: 72)
								.padding(6)
								.background(
									RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
										.fill(isSelected ? Color(UIColor.secondarySystemGroupedBackground) : Color.clear)
								)
								.overlay(
									RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
										.strokeBorder(
											isSelected ? Color.accentColor.opacity(Double(0.6)) : Color.clear,
											lineWidth: 1.5
										)
								)
								
								HStack(spacing: 3) {
									Text(profile.name)
										.font(.caption.weight(isSelected ? .semibold : .regular))
										.foregroundStyle(isSelected ? .primary : .secondary)
										.lineLimit(1)
									if index == parsed.activeCrosshairIndex {
										Image(systemName: "checkmark.circle.fill")
											.font(.caption2)
											.foregroundStyle(.secondary)
									}
								}
								.frame(maxWidth: 80)
							}
						}
						.buttonStyle(.plain)
					}
				}
				.padding(.horizontal, 2)
			}
			
			// Crosshair Code Card
			let code = selectedProfile.shareCode
			VStack(alignment: .leading, spacing: 10) {
				Text("Crosshair Code")
					.font(.caption.weight(.medium))
					.foregroundStyle(.secondary)
				
				Text(code)
					.font(.system(.caption, design: .monospaced))
					.foregroundStyle(.primary)
					.textSelection(.enabled)
					.frame(maxWidth: .infinity, alignment: .leading)
				
				HStack(spacing: 10) {
					Button {
						UIPasteboard.general.string = code
						copiedCode = true
					} label: {
						HStack(spacing: 6) {
							Image(systemName: copiedCode ? "checkmark" : "doc.on.doc")
							Text(copiedCode ? LocalizedStringKey("Copied") : LocalizedStringKey("Copy Code"))
						}
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(copiedCode ? Color.valorantPositive : Color.valorantRed)
						.padding(.horizontal, 14)
						.padding(.vertical, 8)
						.background(
							(copiedCode ? Color.valorantPositive : Color.valorantRed).opacity(Double(0.14)),
							in: Capsule()
						)
					}
					.buttonStyle(.reconCardPress)
					
					Button {
						editorProfile = selectedProfile
					} label: {
						HStack(spacing: 6) {
							Image(systemName: "slider.horizontal.3")
							Text("Open in Creator")
						}
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(Color.accentColor)
						.padding(.horizontal, 14)
						.padding(.vertical, 8)
						.background(Color.accentColor.opacity(Double(0.14)), in: Capsule())
					}
					.buttonStyle(.reconCardPress)
				}
			}
			.padding(14)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
	
	// MARK: - Sensitivity
	
	private var sensitivitySection: some View {
		VStack(alignment: .leading, spacing: 10) {
			ReconSectionHeader("Sensitivity", systemImage: "computermouse.fill")
			
			HStack(spacing: 10) {
				VStack(alignment: .leading, spacing: 4) {
					Text(formatSensitivity(parsed.mouseSensitivity))
						.font(.title.weight(.bold).monospacedDigit())
						.minimumScaleFactor(0.75)
						.lineLimit(1)
					Text("Mouse Sensitivity")
						.font(.caption)
						.foregroundStyle(.secondary)
				}
				.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
				.padding(14)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				
				VStack(alignment: .leading, spacing: 4) {
					Text(parsed.scopedSensitivityMultiplier.map(formatSensitivity) ?? String(localized: "Game default"))
						.font(.title3.weight(.bold))
						.minimumScaleFactor(0.75)
						.lineLimit(1)
					Text("Scoped Sensitivity Multiplier")
						.font(.caption)
						.foregroundStyle(.secondary)
				}
				.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
				.padding(14)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
		}
	}
	
	// MARK: - Keybinds
	
	private var keybindsSection: some View {
		VStack(alignment: .leading, spacing: 12) {
			ReconSectionHeader("Keybinds", systemImage: "keyboard.fill")
			
			if parsed.globalKeybindSections.isEmpty {
				Text("No custom keybinds found — using game defaults.")
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity, alignment: .leading)
					.padding(14)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			} else {
				ForEach(parsed.globalKeybindSections) { section in
					keybindCard(title: section.title, entries: section.entries)
				}
			}
			
			VStack(alignment: .leading, spacing: 4) {
				Text("Anything not listed uses the game's default.")
				if parsed.unmappedKeybindCount > 0 {
					Text("\(parsed.unmappedKeybindCount) more keybinds Recon Bolt can't name.")
				}
			}
			.font(.caption)
			.foregroundStyle(.secondary)
			.padding(.horizontal, 4)
			
			NavigationLink {
				AgentKeybindsListView(groups: parsed.agentKeybinds)
			} label: {
				HStack(spacing: 10) {
					Image(systemName: "chevron.right")
						.font(.caption.weight(.bold))
						.foregroundStyle(Color.valorantRed)
					Text("Agent-Specific Keybinds")
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.primary)
					Spacer()
					if !parsed.agentKeybinds.isEmpty {
						Text("\(parsed.agentKeybinds.count)")
							.font(.caption.weight(.semibold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
				}
				.padding(14)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
			.buttonStyle(.reconCardPress)
		}
	}
	
	private func keybindCard(title: String, entries: [KeybindEntry]) -> some View {
		VStack(alignment: .leading, spacing: 12) {
			Text(title)
				.font(.headline.weight(.bold))
			
			ForEach(entries) { entry in
				HStack(alignment: .center, spacing: 8) {
					Text(entry.displayName)
						.font(.subheadline)
						.foregroundStyle(.secondary)
					
					Spacer(minLength: 8)
					
					HStack(spacing: 6) {
						if let primary = entry.primaryBind {
							keycapBadge(primary)
						}
						if entry.primaryBind != nil, entry.secondaryBind != nil {
							Text("or")
								.font(.caption2)
								.foregroundStyle(.secondary)
						}
						if let secondary = entry.secondaryBind {
							keycapBadge(secondary)
						}
					}
				}
			}
		}
		.padding(14)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	private func keycapBadge(_ text: String) -> some View {
		Text(text)
			.font(.caption.weight(.semibold))
			.foregroundStyle(.primary)
			.padding(.horizontal, 8)
			.padding(.vertical, 4)
			.background(
				Color.tertiaryGroupedBackground,
				in: RoundedRectangle(cornerRadius: 6, style: .continuous)
			)
			.overlay(
				RoundedRectangle(cornerRadius: 6, style: .continuous)
					.strokeBorder(Color.primary.opacity(Double(0.12)), lineWidth: 1)
			)
	}
	
	// MARK: - Crosshair Settings Detail
	
	private var crosshairSettingsDetailSection: some View {
		let layer = selectedProfile.primary
		return VStack(alignment: .leading, spacing: 12) {
			VStack(alignment: .leading, spacing: 2) {
				ReconSectionHeader("Crosshair Settings", systemImage: "list.bullet.rectangle")
				Text(selectedProfile.name)
					.font(.subheadline)
					.foregroundStyle(.secondary)
			}
			
			// General Crosshair Card
			detailGroupCard(title: "Crosshair") {
				detailRow("Color", value: layer.resolvedColorName)
				detailRow("Fade Crosshair with Firing Error", value: layer.fadeWithFiringError ? String(localized: "On") : String(localized: "Off"))
				detailRow("Show Spectated Player's Crosshair", value: layer.showSpectatedCrosshair ? String(localized: "On") : String(localized: "Off"))
				detailRow("Outlines", value: layer.outlinesEnabled ? String(localized: "On") : String(localized: "Off"))
				if layer.outlinesEnabled {
					detailRow("Outline Opacity", value: CrosshairCodeCodec.formatNumber(layer.outlineOpacity))
					detailRow("Outline Thickness", value: CrosshairCodeCodec.formatNumber(layer.outlineThickness))
				}
				detailRow("Center Dot", value: layer.centerDotEnabled ? String(localized: "On") : String(localized: "Off"))
				if layer.centerDotEnabled {
					detailRow("Center Dot Opacity", value: CrosshairCodeCodec.formatNumber(layer.centerDotOpacity))
					detailRow("Center Dot Thickness", value: CrosshairCodeCodec.formatNumber(layer.centerDotThickness))
				}
			}
			
			// Inner Lines Card
			linesDetailCard(title: "Inner Lines", lines: layer.innerLines)
			
			// Outer Lines Card
			linesDetailCard(title: "Outer Lines", lines: layer.outerLines)
		}
	}
	
	private func linesDetailCard(title: LocalizedStringKey, lines: CrosshairLineSettings) -> some View {
		detailGroupCard(title: title) {
			detailRow("Shown", value: lines.isShown ? String(localized: "On") : String(localized: "Off"))
			if lines.isShown {
				detailRow("Thickness", value: CrosshairCodeCodec.formatNumber(lines.thickness))
				detailRow("Length", value: CrosshairCodeCodec.formatNumber(lines.length))
				if lines.independentLength {
					detailRow("Vertical Length", value: CrosshairCodeCodec.formatNumber(lines.verticalLength))
				}
				detailRow("Offset", value: CrosshairCodeCodec.formatNumber(lines.offset))
				detailRow("Opacity", value: CrosshairCodeCodec.formatNumber(lines.opacity))
				detailRow("Movement Error", value: lines.movementError ? String(localized: "On") : String(localized: "Off"))
				detailRow("Firing Error", value: lines.firingError ? String(localized: "On") : String(localized: "Off"))
			}
		}
	}
	
	private func detailGroupCard<Content: View>(title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
		VStack(alignment: .leading, spacing: 10) {
			Text(title)
				.font(.headline.weight(.bold))
			content()
		}
		.padding(14)
		.frame(maxWidth: .infinity, alignment: .leading)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	private func detailRow(_ label: LocalizedStringKey, value: String) -> some View {
		HStack {
			Text(label)
				.font(.subheadline)
				.foregroundStyle(.secondary)
			Spacer(minLength: 12)
			Text(value)
				.font(.subheadline.weight(.medium).monospacedDigit())
				.foregroundStyle(.primary)
		}
	}
	
	private func formatSensitivity(_ value: Double) -> String {
		CrosshairCodeCodec.formatNumber(value)
	}
}

// MARK: - Agent-Specific Keybinds Subview

private struct AgentKeybindsListView: View {
	let groups: [AgentKeybindGroup]
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 14) {
				if groups.isEmpty {
					Text("No agent-specific keybinds configured.")
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.frame(maxWidth: .infinity, alignment: .leading)
						.padding(16)
						.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				} else {
					ForEach(groups) { group in
						VStack(alignment: .leading, spacing: 10) {
							Text(group.displayName)
								.font(.headline.weight(.bold))
							
							ForEach(group.entries) { entry in
								HStack {
									Text(entry.displayName)
										.font(.subheadline)
										.foregroundStyle(.secondary)
									Spacer()
									HStack(spacing: 6) {
										if let primary = entry.primaryBind {
											Text(primary)
												.font(.caption.weight(.semibold))
												.padding(.horizontal, 8)
												.padding(.vertical, 4)
												.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
										}
										if let secondary = entry.secondaryBind {
											Text(secondary)
												.font(.caption.weight(.semibold))
												.padding(.horizontal, 8)
												.padding(.vertical, 4)
												.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
										}
									}
								}
							}
						}
						.padding(14)
						.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
					}
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Agent-Specific Keybinds")
		.navigationBarTitleDisplayMode(.inline)
	}
}
