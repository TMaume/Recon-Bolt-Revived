import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

enum StudioInspectorPickerSheet: Identifiable {
	case playerCard
	case agent
	case primarySkin
	case secondarySkin
	case buddy
	case map
	
	var id: Self { self }
}

struct StudioStylePanel: View {
	@Binding var design: ProfileStudioDesign
	@Binding var isSlidingBackdrop: Bool
	let selectedAgent: AgentInfo?
	let hasAgents: Bool
	let onOpenAgentPicker: () -> Void
	let onRandomize: () -> Void
	
	var body: some View {
		VStack(spacing: 12) {
			SettingsCard {
				studioMenuRow("Ratio", selection: $design.ratio) {
					ForEach(ProfileStudioRatio.allCases) { ratio in Text(ratio.localizedTitle).tag(ratio) }
				}
				SettingsRowDivider(leadingInset: 16)
				studioMenuRow("Layout", selection: $design.layoutMode) {
					ForEach(ProfileStudioLayoutMode.allCases) { mode in Text(mode.localizedTitle).tag(mode) }
				}
				SettingsRowDivider(leadingInset: 16)
				studioMenuRow("Tile Style", selection: $design.tileStyle) {
					ForEach(ProfileStudioTileStyle.allCases) { style in Text(style.localizedTitle).tag(style) }
				}
				SettingsRowDivider(leadingInset: 16)
				studioMenuRow("Footer", selection: $design.footerStyle) {
					ForEach(ProfileStudioFooterStyle.allCases) { footer in Text(footer.localizedTitle).tag(footer) }
				}
			}
			
			SettingsCard {
				studioMenuRow("Background", selection: $design.cardTheme) {
					ForEach(ProfileStudioTheme.allCases) { theme in Text(theme.localizedTitle).tag(theme) }
				}
				SettingsRowDivider(leadingInset: 16)
				studioMenuRow("Glow", selection: $design.glowMode) {
					ForEach(ProfileStudioGlowMode.allCases) { glow in Text(glow.localizedTitle).tag(glow) }
				}
				if design.glowMode == .agent && hasAgents {
					SettingsRowDivider(leadingInset: 16)
					StudioVisualPickerRow(
						title: "Glow Agent",
						valueText: selectedAgent?.displayName ?? String(localized: "Select"),
						image: selectedAgent?.displayIcon,
						fallbackIcon: "person.fill",
						action: onOpenAgentPicker
					)
				}
				if design.glowMode == .custom {
					SettingsRowDivider(leadingInset: 16)
					ColorPicker("Custom Glow Color", selection: Binding(
						get: { Color(rgbaHex: design.customColorHex) ?? AppSettings.defaultAccentColor },
						set: { design.customColorHex = $0.rgbaHexString }
					), supportsOpacity: false)
					.padding(.horizontal, 16)
					.padding(.vertical, 10)
				}
				SettingsRowDivider(leadingInset: 16)
				studioMenuRow("Border", selection: $design.borderStyle) {
					ForEach(ProfileStudioBorderStyle.allCases) { border in Text(border.localizedTitle).tag(border) }
				}
				SettingsRowDivider(leadingInset: 16)
				studioMenuRow("Typography", selection: $design.typography) {
					ForEach(ProfileStudioTypography.allCases) { typo in Text(typo.localizedTitle).tag(typo) }
				}
			}
			
			if design.cardTheme == .blurredBanner {
				SettingsCard {
					VStack(alignment: .leading, spacing: 6) {
						HStack {
							Text("Banner Opacity")
							Spacer()
							Text("\(Int(design.backdropOpacity * 100))%")
								.font(.caption.monospacedDigit())
								.foregroundStyle(.secondary)
						}
						Slider(value: $design.backdropOpacity, in: Double(0.1)...Double(0.85)) { editing in
							isSlidingBackdrop = editing
						}
					}
					.padding(.horizontal, 16)
					.padding(.vertical, 10)
					
					SettingsRowDivider(leadingInset: 16)
					VStack(alignment: .leading, spacing: 6) {
						HStack {
							Text("Banner Blur")
							Spacer()
							Text("\(Int(design.backdropBlur)) pt")
								.font(.caption.monospacedDigit())
								.foregroundStyle(.secondary)
						}
						Slider(value: $design.backdropBlur, in: Double(0)...Double(30)) { editing in
							isSlidingBackdrop = editing
						}
					}
					.padding(.horizontal, 16)
					.padding(.vertical, 10)
				}
			}
			
			SettingsCard {
				Button(action: onRandomize) {
					HStack {
						Spacer()
						Label("Randomize Style", systemImage: "dice.fill")
							.font(.subheadline.weight(.bold))
						Spacer()
					}
					.padding(.vertical, 12)
				}
			}
		}
	}
}

struct StudioIdentityPanel: View {
	@Binding var design: ProfileStudioDesign
	let selectedPlayerCard: PlayerCardInfo?
	let hasPlayerCards: Bool
	let onOpenPlayerCardPicker: () -> Void
	
	@State private var newBadgeText = ""
	@State private var newBadgeIcon = "star.fill"
	@State private var newBadgeColorHex = "F0054FFF"
	@State private var editingBadgeID: UUID?
	@Environment(\.appAccent) private var appAccent
	
	var body: some View {
		VStack(spacing: 12) {
			SettingsCard {
				if hasPlayerCards {
					StudioVisualPickerRow(
						title: "Player Card",
						valueText: design.customCardRawID.isEmpty
							? String(localized: "Equipped")
							: (selectedPlayerCard?.displayName ?? String(localized: "Equipped")),
						image: selectedPlayerCard?.smallArt,
						fallbackIcon: "person.crop.rectangle",
						action: onOpenPlayerCardPicker
					)
					SettingsRowDivider(leadingInset: 16)
				}
				studioToggleRow("Show Riot ID", isOn: $design.showRiotID)
				SettingsRowDivider(leadingInset: 16)
				studioToggleRow("Level & Title", isOn: $design.showLevelAndTitle)
				SettingsRowDivider(leadingInset: 16)
				HStack(spacing: 12) {
					Text("Personal Note")
						.lineLimit(1)
						.fixedSize(horizontal: true, vertical: false)
					Spacer(minLength: 8)
					TextField("e.g. EU • Controller • LFT", text: $design.customTagline)
						.multilineTextAlignment(.trailing)
						.foregroundStyle(.secondary)
				}
				.frame(minHeight: 32)
				.padding(.horizontal, 16)
				.padding(.vertical, 8)
			}
			
			if !design.badges.isEmpty {
				SettingsCard {
					ForEach(Array(design.badges.enumerated()), id: \.element.id) { idx, badge in
						if idx > 0 { SettingsRowDivider(leadingInset: 16) }
						HStack(spacing: 10) {
							Image(systemName: badge.icon)
								.foregroundStyle(Color(rgbaHex: badge.hexColor) ?? .white)
							Text(badge.text)
								.font(.subheadline.weight(.semibold))
							Spacer()
							Button {
								editingBadgeID = badge.id
								newBadgeText = badge.text
								newBadgeIcon = badge.icon
								newBadgeColorHex = badge.hexColor
							} label: {
								Image(systemName: editingBadgeID == badge.id ? "pencil.circle.fill" : "pencil")
									.font(.caption)
									.foregroundStyle(appAccent)
							}
							Button(role: .destructive) {
								if editingBadgeID == badge.id {
									editingBadgeID = nil
									newBadgeText = ""
								}
								design.badges.removeAll { $0.id == badge.id }
							} label: {
								Image(systemName: "trash")
									.font(.caption)
									.foregroundStyle(Color.valorantRed)
							}
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 12)
					}
				}
			}
			
			if design.badges.count < 4 || editingBadgeID != nil {
				badgeEditorCard
			}
		}
	}
	
	private var badgeEditorCard: some View {
		SettingsCard {
			HStack(spacing: 12) {
				Text("Label")
					.lineLimit(1)
					.fixedSize(horizontal: true, vertical: false)
				Spacer(minLength: 8)
				TextField("e.g. LFT, EU, Controller", text: $newBadgeText)
					.multilineTextAlignment(.trailing)
			}
			.frame(minHeight: 32)
			.padding(.horizontal, 16)
			.padding(.vertical, 8)
			
			SettingsRowDivider(leadingInset: 16)
			VStack(alignment: .leading, spacing: 8) {
				Text("Icon").font(.subheadline)
				LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 7), spacing: 8) {
					ForEach(ProfileStudioBadge.availableIcons, id: \.self) { sym in
						let isPicked = newBadgeIcon == sym
						Button {
							newBadgeIcon = sym
						} label: {
							Image(systemName: sym)
								.font(.system(size: 14, weight: .semibold))
								.frame(width: 34, height: 34)
								.background(
									isPicked ? appAccent.opacity(Double(0.20)) : Color.tertiaryGroupedBackground,
									in: RoundedRectangle(cornerRadius: 8, style: .continuous)
								)
								.foregroundStyle(isPicked ? appAccent : .primary)
								.overlay {
									if isPicked {
										RoundedRectangle(cornerRadius: 8, style: .continuous)
											.strokeBorder(appAccent, lineWidth: 1.5)
									}
								}
						}
						.buttonStyle(.plain)
					}
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 10)
			
			SettingsRowDivider(leadingInset: 16)
			HStack(spacing: 10) {
				Text("Color").font(.subheadline)
				Spacer()
				ForEach(ProfileStudioBadge.presetColors, id: \.hex) { preset in
					let isPicked = newBadgeColorHex == preset.hex
					Button {
						newBadgeColorHex = preset.hex
					} label: {
						Circle()
							.fill(Color(rgbaHex: preset.hex) ?? .white)
							.frame(width: 22, height: 22)
							.overlay {
								if isPicked { Circle().strokeBorder(.white, lineWidth: 2) }
							}
					}
					.buttonStyle(.plain)
				}
				ColorPicker("", selection: Binding(
					get: { Color(rgbaHex: newBadgeColorHex) ?? .white },
					set: { newBadgeColorHex = $0.rgbaHexString }
				), supportsOpacity: false)
				.labelsHidden()
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 10)
			
			SettingsRowDivider(leadingInset: 16)
			HStack(spacing: 12) {
				if editingBadgeID != nil {
					Button("Cancel", role: .cancel) {
						editingBadgeID = nil
						newBadgeText = ""
					}
					.foregroundStyle(.secondary)
					Spacer()
				}
				Button {
					saveBadge()
				} label: {
					HStack {
						if editingBadgeID == nil { Spacer() }
						Label(
							editingBadgeID != nil
								? String(localized: "Update Badge")
								: String(localized: "Add Badge (\(design.badges.count)/4)"),
							systemImage: editingBadgeID != nil ? "checkmark.circle.fill" : "plus.circle.fill"
						)
						.font(.subheadline.weight(.bold))
						if editingBadgeID == nil { Spacer() }
					}
					.padding(.vertical, 12)
				}
				.disabled(newBadgeText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
			}
			.padding(.horizontal, 16)
		}
	}
	
	private func saveBadge() {
		let trimmed = newBadgeText.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !trimmed.isEmpty else { return }
		if let editID = editingBadgeID,
		   let idx = design.badges.firstIndex(where: { $0.id == editID }) {
			design.badges[idx].text = trimmed
			design.badges[idx].icon = newBadgeIcon
			design.badges[idx].hexColor = newBadgeColorHex
			editingBadgeID = nil
		} else {
			design.badges.append(ProfileStudioBadge(text: trimmed, icon: newBadgeIcon, hexColor: newBadgeColorHex))
		}
		newBadgeText = ""
	}
}

struct StudioLoadoutPanel: View {
	@Binding var design: ProfileStudioDesign
	let availableWeapons: [WeaponInfo]
	let selectedAgent: AgentInfo?
	let selectedWeapon: WeaponInfo?
	let selectedSkin: WeaponSkin?
	let secondaryWeapon: WeaponInfo?
	let selectedSecondarySkin: WeaponSkin?
	let selectedBuddy: BuddyInfo?
	let selectedMap: MapInfo?
	let savedCrosshairs: [CrosshairProfile]
	let hasAgents: Bool
	let hasMaps: Bool
	let hasBuddies: Bool
	let onOpenPicker: (StudioInspectorPickerSheet) -> Void
	
	var body: some View {
		VStack(spacing: 12) {
			SettingsCard {
				studioToggleRow("Show Agent", isOn: $design.showFavoriteAgent)
				if design.showFavoriteAgent {
					SettingsRowDivider(leadingInset: 16)
					studioMenuRow("Agent Style", selection: $design.agentStyle) {
						ForEach(ProfileStudioAgentStyle.allCases) { style in Text(style.localizedTitle).tag(style) }
					}
					if hasAgents {
						SettingsRowDivider(leadingInset: 16)
						StudioVisualPickerRow(
							title: "Agent",
							valueText: selectedAgent?.displayName ?? String(localized: "Select"),
							image: selectedAgent?.displayIcon,
							fallbackIcon: "person.fill",
							action: { onOpenPicker(.agent) }
						)
					}
				}
			}
			
			SettingsCard {
				studioMenuRow("Skins", selection: $design.skinMode) {
					ForEach(ProfileStudioSkinMode.allCases) { mode in Text(mode.localizedTitle).tag(mode) }
				}
				if design.skinMode != .none && !availableWeapons.isEmpty {
					SettingsRowDivider(leadingInset: 16)
					studioMenuRow("Primary Weapon", selection: Binding(
						get: { selectedWeapon?.id.description ?? "" },
						set: {
							design.favoriteWeaponRawID = $0
							design.favoriteSkinRawID = ""
						}
					)) {
						ForEach(availableWeapons) { weapon in Text(weapon.displayName).tag(weapon.id.description) }
					}
					SettingsRowDivider(leadingInset: 16)
					StudioVisualPickerRow(
						title: "Primary Skin",
						valueText: design.favoriteSkinRawID.isEmpty
							? String(localized: "Standard")
							: (selectedSkin?.displayName ?? String(localized: "Standard")),
						image: selectedSkin?.displayIcon,
						fallbackIcon: "scope",
						action: { onOpenPicker(.primarySkin) }
					)
				}
				if design.skinMode == .dual && !availableWeapons.isEmpty {
					SettingsRowDivider(leadingInset: 16)
					studioMenuRow("Second Weapon", selection: Binding(
						get: { secondaryWeapon?.id.description ?? "" },
						set: {
							design.secondaryWeaponRawID = $0
							design.secondarySkinRawID = ""
						}
					)) {
						ForEach(availableWeapons) { weapon in Text(weapon.displayName).tag(weapon.id.description) }
					}
					SettingsRowDivider(leadingInset: 16)
					StudioVisualPickerRow(
						title: "Second Skin",
						valueText: design.secondarySkinRawID.isEmpty
							? String(localized: "Standard")
							: (selectedSecondarySkin?.displayName ?? String(localized: "Standard")),
						image: selectedSecondarySkin?.displayIcon,
						fallbackIcon: "scope",
						action: { onOpenPicker(.secondarySkin) }
					)
				}
			}
			
			SettingsCard {
				if !savedCrosshairs.isEmpty {
					studioMenuRow("Crosshair", selection: $design.savedCrosshairID) {
						Text("None").tag("")
						ForEach(savedCrosshairs) { ch in Text(ch.name).tag(ch.id.uuidString) }
					}
					if !design.savedCrosshairID.isEmpty {
						SettingsRowDivider(leadingInset: 16)
						studioToggleRow("Show Crosshair Code", isOn: $design.showCrosshairCode)
					}
					SettingsRowDivider(leadingInset: 16)
				}
				if hasMaps {
					StudioVisualPickerRow(
						title: "Favorite Map",
						valueText: selectedMap?.displayName ?? String(localized: "None"),
						image: selectedMap?.listViewIcon,
						fallbackIcon: "map.fill",
						action: { onOpenPicker(.map) }
					)
					SettingsRowDivider(leadingInset: 16)
				}
				if hasBuddies {
					StudioVisualPickerRow(
						title: "Gun Buddy",
						valueText: selectedBuddy?.displayName ?? String(localized: "None"),
						image: selectedBuddy?.displayIcon,
						fallbackIcon: "tag.fill",
						action: { onOpenPicker(.buddy) }
					)
				}
			}
		}
	}
}

struct StudioStatsOrderPanel: View {
	@Binding var design: ProfileStudioDesign
	let availableRanks: [CompetitiveTier]
	let selectedTargetTier: CompetitiveTier?
	let activeBlocks: [ProfileStudioBlock]
	let onMoveBlock: (ProfileStudioBlock, Int) -> Void
	
	var body: some View {
		VStack(spacing: 12) {
			SettingsCard {
				studioToggleRow("Current Rank & RR", isOn: $design.showCurrentRank)
				SettingsRowDivider(leadingInset: 16)
				studioToggleRow("Lifetime Peak", isOn: $design.showPeakRank)
				SettingsRowDivider(leadingInset: 16)
				studioToggleRow("Target Rank", isOn: $design.showTargetRank)
				if design.showTargetRank && !availableRanks.isEmpty {
					SettingsRowDivider(leadingInset: 16)
					studioMenuRow("Target", selection: Binding(
						get: { selectedTargetTier?.number ?? 0 },
						set: { design.targetRankNumber = $0 }
					)) {
						ForEach(availableRanks, id: \.number) { tier in Text(tier.name).tag(tier.number) }
					}
				}
			}
			
			SettingsCard {
				studioToggleRow("Current Act Win Rate", isOn: $design.showActStats)
				SettingsRowDivider(leadingInset: 16)
				studioToggleRow("Lifetime Career Totals", isOn: $design.showCareerTotals)
				SettingsRowDivider(leadingInset: 16)
				studioToggleRow("Performance (K/D • HS% • ACS)", isOn: $design.showPerformance)
				SettingsRowDivider(leadingInset: 16)
				studioToggleRow("Recent Form (5G)", isOn: $design.showRecentForm)
				SettingsRowDivider(leadingInset: 16)
				studioToggleRow("Top Ranked Agents", isOn: $design.showTopAgents)
			}
			
			SettingsCard {
				studioToggleRow("Show Currencies", isOn: $design.showCurrencies)
				if design.showCurrencies {
					SettingsRowDivider(leadingInset: 16)
					studioToggleRow("VALORANT Points (VP)", isOn: $design.showVP)
					SettingsRowDivider(leadingInset: 16)
					studioToggleRow("Radianite Points (RP)", isOn: $design.showRP)
					SettingsRowDivider(leadingInset: 16)
					studioToggleRow("Kingdom Credits (KC)", isOn: $design.showKC)
				}
				SettingsRowDivider(leadingInset: 16)
				studioMenuRow("Collection Stats", selection: $design.collectionMode) {
					ForEach(ProfileStudioCollectionMode.allCases) { mode in Text(mode.localizedTitle).tag(mode) }
				}
			}
			
			VStack(alignment: .leading, spacing: 8) {
				ReconSectionHeader("Block Order", systemImage: "arrow.up.arrow.down")
				if activeBlocks.isEmpty {
					SettingsCard {
						Text("No active blocks yet. Enable blocks in Loadout, Identity, or Stats.")
							.font(.subheadline)
							.foregroundStyle(.secondary)
							.padding(16)
							.frame(maxWidth: .infinity, alignment: .leading)
					}
				} else {
					SettingsCard {
						ForEach(Array(activeBlocks.enumerated()), id: \.element) { idx, block in
							if idx > 0 { SettingsRowDivider(leadingInset: 16) }
							HStack(spacing: 10) {
								Image(systemName: block.icon)
									.foregroundStyle(.tint)
									.frame(width: 20)
								Text(block.localizedTitle)
									.font(.subheadline.weight(.medium))
									.lineLimit(1)
								Spacer(minLength: 4)
								HStack(spacing: 10) {
									Button { onMoveBlock(block, -1) } label: {
										Image(systemName: "chevron.up").font(.caption.weight(.bold))
									}
									.disabled(idx == 0)
									Button { onMoveBlock(block, 1) } label: {
										Image(systemName: "chevron.down").font(.caption.weight(.bold))
									}
									.disabled(idx == activeBlocks.count - 1)
								}
							}
							.padding(.horizontal, 16)
							.padding(.vertical, 10)
						}
					}
				}
			}
		}
	}
}

private func studioMenuRow<Selection: Hashable, Content: View>(
	_ title: LocalizedStringKey,
	selection: Binding<Selection>,
	@ViewBuilder content: () -> Content
) -> some View {
	HStack(spacing: 12) {
		Text(title)
			.lineLimit(1)
			.fixedSize(horizontal: true, vertical: false)
		Spacer(minLength: 8)
		Picker(title, selection: selection) {
			content()
		}
		.pickerStyle(.menu)
		.lineLimit(1)
	}
	.frame(minHeight: 32)
	.padding(.horizontal, 16)
	.padding(.vertical, 8)
}

private func studioToggleRow(_ title: LocalizedStringKey, isOn: Binding<Bool>) -> some View {
	Toggle(title, isOn: isOn)
		.padding(.horizontal, 16)
		.padding(.vertical, 12)
}
