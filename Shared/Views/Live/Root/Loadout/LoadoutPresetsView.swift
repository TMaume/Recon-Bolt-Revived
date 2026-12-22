import ReconBoltWidgetCore
import SwiftUI
import UIKit
import ValorantAPI

// MARK: - Loadout Presets

struct LoadoutPresetsView: View {
	@Binding var loadout: UpdatableLoadout
	var inventory: Inventory
	
	@EnvironmentObject private var presetManager: LoadoutPresetManager
	@Environment(\.assets) private var assets
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var showingNewSheet = false
	@State private var bannerEditTarget: LoadoutPreset?
	@State private var renameTarget: LoadoutPreset?
	@State private var deleteTarget: LoadoutPreset?
	@State private var renameText = ""
	
	var body: some View {
		let items = presetManager.presets(for: loadout.subject, favoritesOnly: false)
		
		ScrollView {
			VStack(alignment: .leading, spacing: 16) {
				PresetInfoBannerCard(
					text: "Save complete loadouts — weapon skins, buddies, player card, title, and expressions — and apply them with one tap, even during agent select."
				)
				
				VStack(alignment: .leading, spacing: 8) {
					ReconSectionHeader("Saved Presets", systemImage: "square.stack.3d.up.fill") {
						if !items.isEmpty {
							Text("\(items.count)")
								.font(.caption.weight(.bold).monospacedDigit())
								.foregroundStyle(.secondary)
						}
					}
					
					if items.isEmpty {
						EmptyPresetsCard(
							title: "No Loadout Presets Yet",
							subtitle: "Save your equipped weapons, player card, title, and expressions to switch loadouts in one tap.",
							buttonTitle: "Create Loadout Preset"
						) {
							showingNewSheet = true
						}
					} else {
						VStack(spacing: 0) {
							ForEach(Array(items.enumerated()), id: \.element.id) { index, preset in
								HStack(spacing: 8) {
									NavigationLink {
										LoadoutPresetInspectorView(
											preset: preset,
											currentLoadout: loadout,
											inventory: inventory
										) { applied in
											loadout = applied
											dismiss()
										}
									} label: {
										loadoutPresetRow(preset)
									}
									.buttonStyle(.reconCardPress)
									
									Button {
										loadout = preset.applying(to: loadout)
										dismiss()
									} label: {
										Text("Equip")
											.font(.caption.weight(.semibold))
											.foregroundStyle(Color.accentColor)
											.padding(.horizontal, 12)
											.padding(.vertical, 6)
											.background(Color.accentColor.opacity(Double(0.14)), in: Capsule())
									}
									.buttonStyle(.reconCardPress)
									.padding(.trailing, 14)
								}
								.contextMenu {
									Button {
										loadout = preset.applying(to: loadout)
										dismiss()
									} label: {
										Label("Equip Preset", systemImage: "checkmark.circle")
									}
									
									Button {
										withAnimation {
											presetManager.togglePinned(id: preset.id)
										}
									} label: {
										Label(
											preset.isPinned ? String(localized: "Unpin") : String(localized: "Pin to Top"),
											systemImage: preset.isPinned ? "pin.slash" : "pin"
										)
									}
									
									Button {
										bannerEditTarget = preset
									} label: {
										Label("Change Banner", systemImage: "photo")
									}
									
									Button {
										renameText = preset.name
										renameTarget = preset
									} label: {
										Label("Rename", systemImage: "pencil")
									}
									
									Button(role: .destructive) {
										deleteTarget = preset
									} label: {
										Label("Delete", systemImage: "trash")
									}
								}
								
								if index < items.count - 1 {
									Divider()
										.opacity(Double(0.25))
										.padding(.leading, 74)
								}
							}
						}
						.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
					}
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Loadout Presets")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .navigationBarLeading) {
				Button { dismiss() } label: {
					Image(systemName: "xmark")
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(Color.accentColor)
				}
			}
			ToolbarItem(placement: .navigationBarTrailing) {
				Button {
					showingNewSheet = true
				} label: {
					Image(systemName: "plus")
						.font(.subheadline.weight(.semibold))
				}
			}
		}
		.sheet(isPresented: $showingNewSheet) {
			NewLoadoutPresetSheet(
				currentLoadout: loadout,
				inventory: inventory,
				defaultName: String(localized: "Preset \(items.count + 1)")
			)
		}
		.sheet(item: $bannerEditTarget) { target in
			let currentTarget = presetManager.presets.first(where: { $0.id == target.id }) ?? target
			PresetBannerPickerSheet(
				currentSelection: PresetBannerChoice(
					cardID: currentTarget.bannerCardID,
					imageData: currentTarget.bannerImageData
				),
				equippedCardID: loadout.identity.card,
				inventory: inventory,
				accountID: loadout.subject
			) { choice in
				switch choice {
				case .none:
					presetManager.setBanner(id: target.id, cardID: nil, imageData: nil)
				case .card(let cardID):
					presetManager.setBanner(id: target.id, cardID: cardID, imageData: nil)
				case .image(let data):
					presetManager.setBanner(id: target.id, cardID: nil, imageData: data)
				}
			}
		}
		.alert(
			"Rename Preset",
			isPresented: Binding(
				get: { renameTarget != nil },
				set: { if !$0 { renameTarget = nil } }
			)
		) {
			TextField("Preset Name", text: $renameText)
			Button("Save") {
				if let target = renameTarget {
					presetManager.rename(target, to: renameText)
				}
				renameTarget = nil
			}
			Button("Cancel", role: .cancel) {
				renameTarget = nil
			}
		}
		.confirmationDialog(
			"Delete Preset?",
			isPresented: Binding(
				get: { deleteTarget != nil },
				set: { if !$0 { deleteTarget = nil } }
			),
			titleVisibility: .visible,
			presenting: deleteTarget
		) { target in
			Button("Delete \"\(target.name)\"", role: .destructive) {
				withAnimation {
					presetManager.delete(id: target.id)
				}
				deleteTarget = nil
			}
			Button("Cancel", role: .cancel) {
				deleteTarget = nil
			}
		} message: { _ in
			Text("This preset will be permanently removed.")
		}
	}
	
	private func loadoutPresetRow(_ preset: LoadoutPreset) -> some View {
		HStack(spacing: 14) {
			PresetThumbnailView(
				bannerCardID: preset.bannerCardID,
				bannerImageData: preset.bannerImageData,
				fallbackIcon: "square.stack.3d.up.fill",
				size: 46,
				cornerRadius: 10
			)
			
			VStack(alignment: .leading, spacing: 3) {
				HStack(spacing: 6) {
					Text(preset.name)
						.font(.headline.weight(.medium))
						.foregroundStyle(.primary)
						.lineLimit(1)
					
					if preset.isPinned {
						Image(systemName: "pin.fill")
							.font(.caption)
							.foregroundStyle(Color.valorantGold)
					}
				}
				
				Text(preset.summaryLine)
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.lineLimit(1)
			}
			
			Spacer(minLength: 4)
			
			Image(systemName: "chevron.right")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.secondary)
		}
		.padding(.leading, 14)
		.padding(.vertical, 12)
		.contentShape(Rectangle())
	}
}

private struct NewLoadoutPresetSheet: View {
	let currentLoadout: UpdatableLoadout
	let inventory: Inventory
	let defaultName: String
	
	@EnvironmentObject private var presetManager: LoadoutPresetManager
	@Environment(\.assets) private var assets
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var name: String = ""
	@State private var isPinned = false
	@State private var bannerCardID: PlayerCard.ID?
	@State private var bannerImageData: Data?
	@State private var showingBannerPicker = false
	
	@State private var includeCard = true
	@State private var includeTitle = true
	@State private var includeExpressions = true
	@State private var includeAllWeapons = true
	@State private var selectedWeapons: Set<Weapon.ID> = Set(Weapon.ID.orderInCollection)
	
	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(alignment: .leading, spacing: 18) {
					VStack(alignment: .leading, spacing: 8) {
						ReconSectionHeader("Details", systemImage: "square.stack.3d.up.fill")
						
						SettingsCard {
							TextField("Preset Name", text: $name)
								.font(.body.weight(.medium))
								.padding(.horizontal, 14)
								.padding(.vertical, 13)
							
							SettingsRowDivider(leadingInset: 14)
							
							Button {
								showingBannerPicker = true
							} label: {
								HStack(spacing: 12) {
									PresetThumbnailView(
										bannerCardID: bannerCardID,
										bannerImageData: bannerImageData,
										fallbackIcon: "square.stack.3d.up.fill",
										size: 40,
										cornerRadius: 8
									)
									
									VStack(alignment: .leading, spacing: 2) {
										Text("Banner Image")
											.font(.body.weight(.medium))
											.foregroundStyle(.primary)
										Text(bannerDescription)
											.font(.caption)
											.foregroundStyle(.secondary)
									}
									
									Spacer()
									
									Text("Choose")
										.font(.subheadline.weight(.semibold))
										.foregroundStyle(Color.accentColor)
								}
								.padding(.horizontal, 14)
								.padding(.vertical, 11)
								.contentShape(Rectangle())
							}
							.buttonStyle(.reconCardPress)
							
							if bannerCardID != nil || bannerImageData != nil {
								SettingsRowDivider(leadingInset: 14)
								
								Button(role: .destructive) {
									bannerCardID = nil
									bannerImageData = nil
								} label: {
									HStack {
										SettingsIconLabel(icon: "trash", title: "Remove Banner", isDestructiveStyle: true)
										Spacer()
									}
									.padding(.horizontal, 14)
									.padding(.vertical, 12)
									.contentShape(Rectangle())
								}
								.buttonStyle(.reconCardPress)
							}
							
							SettingsRowDivider(leadingInset: 14)
							
							Toggle(isOn: $isPinned) {
								Label("Pin to Top", systemImage: "pin")
									.font(.body.weight(.medium))
							}
							.padding(.horizontal, 14)
							.padding(.vertical, 11)
						}
					}
					
					VStack(alignment: .leading, spacing: 8) {
						ReconSectionHeader("Included Items", systemImage: "checklist")
						
						SettingsCard {
							Toggle("Player Card", isOn: $includeCard)
								.font(.body.weight(.medium))
								.padding(.horizontal, 14)
								.padding(.vertical, 12)
							
							SettingsRowDivider(leadingInset: 14)
							
							Toggle("Player Title", isOn: $includeTitle)
								.font(.body.weight(.medium))
								.padding(.horizontal, 14)
								.padding(.vertical, 12)
							
							SettingsRowDivider(leadingInset: 14)
							
							Toggle("Expressions", isOn: $includeExpressions)
								.font(.body.weight(.medium))
								.padding(.horizontal, 14)
								.padding(.vertical, 12)
							
							SettingsRowDivider(leadingInset: 14)
							
							Toggle("All Weapons", isOn: $includeAllWeapons.animation(.spring(response: Double(0.28), dampingFraction: Double(0.84))))
								.font(.body.weight(.medium))
								.padding(.horizontal, 14)
								.padding(.vertical, 12)
							
							if !includeAllWeapons {
								let availableWeapons = Weapon.ID.orderInCollection.filter { currentLoadout.guns[$0] != nil }
								let allSelected = !availableWeapons.isEmpty && availableWeapons.allSatisfy { selectedWeapons.contains($0) }
								
								SettingsRowDivider(leadingInset: 14)
								
								Button {
									if allSelected {
										selectedWeapons.removeAll()
									} else {
										selectedWeapons.formUnion(availableWeapons)
									}
								} label: {
									HStack {
										Text(allSelected ? LocalizedStringKey("Clear Weapon Selection") : LocalizedStringKey("Select All Weapons"))
											.font(.subheadline.weight(.semibold))
											.foregroundStyle(Color.accentColor)
										Spacer()
										Text("\(selectedWeapons.count)/\(availableWeapons.count)")
											.font(.caption.weight(.bold).monospacedDigit())
											.foregroundStyle(.secondary)
									}
									.padding(.horizontal, 14)
									.padding(.vertical, 11)
									.contentShape(Rectangle())
								}
								.buttonStyle(.reconCardPress)
								
								ForEach(availableWeapons, id: \.self) { weaponID in
									if let weapon = assets?.weapons[weaponID] {
										SettingsRowDivider(leadingInset: 14)
										
										let isSelected = selectedWeapons.contains(weaponID)
										Button {
											if isSelected {
												selectedWeapons.remove(weaponID)
											} else {
												selectedWeapons.insert(weaponID)
											}
										} label: {
											HStack(spacing: 10) {
												Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
													.foregroundStyle(isSelected ? Color.accentColor : Color.secondary.opacity(Double(0.5)))
												
												Text(weapon.displayName)
													.font(.body.weight(.medium))
													.foregroundStyle(.primary)
												
												Spacer()
												
												if let gun = currentLoadout.guns[weaponID],
												   let resolved = assets?.resolveSkin(gun.skin.level) {
													Text(resolved.skin.displayName)
														.font(.caption)
														.foregroundStyle(.secondary)
														.lineLimit(1)
												}
											}
											.padding(.horizontal, 14)
											.padding(.vertical, 11)
											.contentShape(Rectangle())
										}
										.buttonStyle(.reconCardPress)
									}
								}
							}
						}
					}
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle("New Loadout Preset")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button("Cancel") { dismiss() }
				}
				ToolbarItem(placement: .confirmationAction) {
					Button("Save") {
						let chosenWeapons: [Weapon.ID]? = includeAllWeapons
							? nil
							: Weapon.ID.orderInCollection.filter {
								selectedWeapons.contains($0) && currentLoadout.guns[$0] != nil
							}
						presetManager.saveNewPreset(
							name: name.isEmpty ? defaultName : name,
							loadout: currentLoadout,
							accountID: currentLoadout.subject,
							isPinned: isPinned,
							bannerCardID: bannerCardID,
							bannerImageData: bannerImageData,
							includeCard: includeCard,
							includeTitle: includeTitle,
							includeExpressions: includeExpressions,
							includedWeapons: chosenWeapons
						)
						dismiss()
					}
					.disabled(!includeCard && !includeTitle && !includeExpressions && !includeAllWeapons && selectedWeapons.isEmpty)
				}
			}
			.onAppear {
				if name.isEmpty {
					name = defaultName
				}
			}
			.sheet(isPresented: $showingBannerPicker) {
				PresetBannerPickerSheet(
					currentSelection: PresetBannerChoice(
						cardID: bannerCardID,
						imageData: bannerImageData
					),
					equippedCardID: currentLoadout.identity.card,
					inventory: inventory,
					accountID: currentLoadout.subject
				) { choice in
					switch choice {
					case .none:
						bannerCardID = nil
						bannerImageData = nil
					case .card(let cardID):
						bannerCardID = cardID
						bannerImageData = nil
					case .image(let data):
						bannerCardID = nil
						bannerImageData = data
					}
				}
			}
		}
	}
	
	private var bannerDescription: String {
		if bannerImageData != nil {
			return String(localized: "Custom photo")
		} else if let bannerCardID, let card = assets?.playerCards[bannerCardID] {
			return card.displayName
		}
		return String(localized: "None (default icon)")
	}
}

struct LoadoutPresetInspectorView: View {
	@State var preset: LoadoutPreset
	var currentLoadout: UpdatableLoadout
	var inventory: Inventory
	var onApply: (UpdatableLoadout) -> Void
	
	@EnvironmentObject private var presetManager: LoadoutPresetManager
	@Environment(\.assets) private var assets
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var showingRename = false
	@State private var renameText = ""
	@State private var showingBannerPicker = false
	@State private var showingOverwriteConfirmation = false
	@State private var showingDeleteConfirmation = false
	
	private static let expressionSlotNames = [
		0: String(localized: "Bottom Slot"),
		1: String(localized: "Left Slot"),
		2: String(localized: "Top Slot"),
		3: String(localized: "Right Slot"),
	]
	
	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 18) {
				VStack(alignment: .leading, spacing: 14) {
					HStack(spacing: 14) {
						PresetThumbnailView(
							bannerCardID: preset.bannerCardID,
							bannerImageData: preset.bannerImageData,
							fallbackIcon: "square.stack.3d.up.fill",
							size: 58,
							cornerRadius: 12
						)
						
						VStack(alignment: .leading, spacing: 4) {
							HStack(spacing: 6) {
								Text(preset.name)
									.font(.title3.weight(.bold))
								if preset.isPinned {
									Image(systemName: "pin.fill")
										.font(.caption)
										.foregroundStyle(Color.valorantGold)
								}
							}
							Text(preset.summaryLine)
								.font(.subheadline)
								.foregroundStyle(.secondary)
							Text("Updated \(preset.updatedAt.formatted(date: .abbreviated, time: .shortened))")
								.font(.caption)
								.foregroundStyle(.secondary)
						}
						
						Spacer(minLength: 0)
					}
					
					Button {
						onApply(preset.applying(to: currentLoadout))
						dismiss()
					} label: {
						HStack(spacing: 8) {
							Image(systemName: "checkmark.circle.fill")
							Text("Equip Preset")
								.font(.body.weight(.semibold))
						}
						.foregroundStyle(.white)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 12)
						.background(Color.accentColor, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
					}
					.buttonStyle(.reconCardPress)
				}
				.padding(16)
				.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme, accentTint: .accentColor)
				
				VStack(alignment: .leading, spacing: 8) {
					ReconSectionHeader("Customize", systemImage: "slider.horizontal.3")
					
					SettingsCard {
						Toggle(
							isOn: Binding(
								get: { preset.isPinned },
								set: { newValue in
									preset.isPinned = newValue
									presetManager.update(preset, refreshTimestamp: false)
								}
							)
						) {
							SettingsIconLabel(icon: "pin", title: "Pin to Top")
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 12)
						
						SettingsRowDivider()
						
						Button {
							showingBannerPicker = true
						} label: {
							HStack {
								SettingsIconLabel(icon: "photo", title: "Change Banner")
								Spacer()
								Image(systemName: "chevron.right")
									.font(.caption.weight(.semibold))
									.foregroundStyle(.tertiary)
							}
							.padding(.horizontal, 16)
							.padding(.vertical, 12)
							.contentShape(Rectangle())
						}
						.buttonStyle(.reconCardPress)
						
						SettingsRowDivider()
						
						Button {
							renameText = preset.name
							showingRename = true
						} label: {
							HStack {
								SettingsIconLabel(icon: "pencil", title: "Rename Preset")
								Spacer()
							}
							.padding(.horizontal, 16)
							.padding(.vertical, 12)
							.contentShape(Rectangle())
						}
						.buttonStyle(.reconCardPress)
						
						SettingsRowDivider()
						
						Button {
							showingOverwriteConfirmation = true
						} label: {
							HStack {
								SettingsIconLabel(icon: "arrow.triangle.2.circlepath", title: "Overwrite with Current Loadout")
								Spacer()
							}
							.padding(.horizontal, 16)
							.padding(.vertical, 12)
							.contentShape(Rectangle())
						}
						.buttonStyle(.reconCardPress)
						
						SettingsRowDivider()
						
						Button(role: .destructive) {
							showingDeleteConfirmation = true
						} label: {
							HStack {
								SettingsIconLabel(icon: "trash", title: "Delete Preset", isDestructiveStyle: true)
								Spacer()
							}
							.padding(.horizontal, 16)
							.padding(.vertical, 12)
							.contentShape(Rectangle())
						}
						.buttonStyle(.reconCardPress)
					}
				}
				
				VStack(alignment: .leading, spacing: 8) {
					ReconSectionHeader("Included Sections", systemImage: "checkmark.circle.fill")
					
					SettingsCard {
						Toggle(
							"Player Card",
							isOn: Binding(
								get: { preset.includeCard },
								set: { newValue in
									preset.includeCard = newValue
									presetManager.update(preset)
								}
							)
						)
						.font(.body.weight(.medium))
						.padding(.horizontal, 16)
						.padding(.vertical, 12)
						
						SettingsRowDivider(leadingInset: 16)
						
						Toggle(
							"Player Title",
							isOn: Binding(
								get: { preset.includeTitle },
								set: { newValue in
									preset.includeTitle = newValue
									presetManager.update(preset)
								}
							)
						)
						.font(.body.weight(.medium))
						.padding(.horizontal, 16)
						.padding(.vertical, 12)
						
						SettingsRowDivider(leadingInset: 16)
						
						Toggle(
							"Expressions",
							isOn: Binding(
								get: { preset.includeExpressions },
								set: { newValue in
									preset.includeExpressions = newValue
									presetManager.update(preset)
								}
							)
						)
						.font(.body.weight(.medium))
						.padding(.horizontal, 16)
						.padding(.vertical, 12)
					}
				}
				
				if preset.includeCard || preset.includeTitle {
					VStack(alignment: .leading, spacing: 8) {
						ReconSectionHeader("Identity", systemImage: "person.text.rectangle")
						
						SettingsCard {
							if preset.includeCard {
								PlayerCardImage.wide(preset.loadout.identity.card)
									.clipShape(RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
									.padding(12)
							}
							if preset.includeCard && preset.includeTitle {
								SettingsRowDivider(leadingInset: 16)
							}
							if preset.includeTitle {
								HStack {
									Text("Title")
										.font(.body.weight(.medium))
									Spacer()
									PlayerTitleLabel(titleID: preset.loadout.identity.title)
										.foregroundStyle(.secondary)
								}
								.padding(.horizontal, 16)
								.padding(.vertical, 12)
							}
						}
					}
				}
				
				if preset.includeExpressions {
					VStack(alignment: .leading, spacing: 8) {
						ReconSectionHeader("Expressions", systemImage: "paintbrush.pointed.fill")
						
						SettingsCard {
							ForEach(0..<4, id: \.self) { index in
								if index > 0 {
									SettingsRowDivider(leadingInset: 16)
								}
								let expr = preset.loadout.expressions[index] ?? .empty
								HStack {
									Text(Self.expressionSlotNames[index] ?? String(localized: "Slot \(index + 1)"))
										.font(.body.weight(.medium))
									Spacer()
									if expr.isEmpty {
										Text("Empty")
											.font(.subheadline)
											.foregroundStyle(.secondary)
									} else {
										ExpressionImageView(expression: expr)
											.frame(width: 30, height: 30)
											.padding(4)
											.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
									}
								}
								.padding(.horizontal, 16)
								.padding(.vertical, 10)
							}
						}
					}
				}
				
				VStack(alignment: .leading, spacing: 8) {
					ReconSectionHeader("Weapons", systemImage: "scope") {
						Text("\(preset.activeWeaponIDs.count)")
							.font(.caption.weight(.bold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
					
					VStack(spacing: 0) {
						let activeGuns = preset.activeWeaponIDs.compactMap { gunID -> (Weapon.ID, WeaponInfo, ResolvedLevel)? in
							guard let gun = preset.loadout.guns[gunID],
							      let weapon = assets?.weapons[gunID],
							      let resolved = assets?.resolveSkin(gun.skin.level) else { return nil }
							return (gunID, weapon, resolved)
						}
						ForEach(activeGuns.indices, id: \.self) { index in
							let item = activeGuns[index]
							if index > 0 {
								SettingsRowDivider(leadingInset: 16)
							}
							HStack {
								Text(item.1.displayName)
									.font(.body.weight(.medium))
								Spacer()
								Text(item.2.skin.displayName)
									.font(.subheadline)
									.foregroundStyle(.secondary)
									.lineLimit(1)
							}
							.padding(.horizontal, 16)
							.padding(.vertical, 11)
						}
					}
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle(preset.name)
		.navigationBarTitleDisplayMode(.inline)
		.sheet(isPresented: $showingBannerPicker) {
			PresetBannerPickerSheet(
				currentSelection: PresetBannerChoice(
					cardID: preset.bannerCardID,
					imageData: preset.bannerImageData
				),
				equippedCardID: currentLoadout.identity.card,
				inventory: inventory,
				accountID: preset.accountID ?? currentLoadout.subject
			) { choice in
				switch choice {
				case .none:
					preset.bannerCardID = nil
					preset.bannerImageData = nil
				case .card(let cardID):
					preset.bannerCardID = cardID
					preset.bannerImageData = nil
				case .image(let data):
					preset.bannerCardID = nil
					preset.bannerImageData = data
				}
				presetManager.update(preset)
			}
		}
		.alert("Rename Preset", isPresented: $showingRename) {
			TextField("Name", text: $renameText)
			Button("Save") {
				preset.name = renameText
				presetManager.update(preset)
			}
			Button("Cancel", role: .cancel) {}
		}
		.confirmationDialog("Overwrite Preset?", isPresented: $showingOverwriteConfirmation, titleVisibility: .visible) {
			Button("Overwrite with Current Loadout", role: .destructive) {
				preset.loadout = currentLoadout
				presetManager.update(preset)
			}
			Button("Cancel", role: .cancel) {}
		} message: {
			Text("Replaces this preset's saved skins, card, title, and expressions with your currently equipped loadout.")
		}
		.confirmationDialog("Delete Preset?", isPresented: $showingDeleteConfirmation, titleVisibility: .visible) {
			Button("Delete Preset", role: .destructive) {
				presetManager.delete(id: preset.id)
				dismiss()
			}
			Button("Cancel", role: .cancel) {}
		} message: {
			Text("This preset will be permanently removed.")
		}
	}
}

// MARK: - Favorites Presets

struct FavoritesPresetsView: View {
	let accountID: User.ID
	var equippedCardID: PlayerCard.ID?
	var inventory: Inventory
	
	@EnvironmentObject private var presetManager: LoadoutPresetManager
	@EnvironmentObject private var favoritesManager: FavoritesManager
	@Environment(\.assets) private var assets
	@Environment(\.dismiss) private var dismiss
	@Environment(\.valorantLoad) private var load
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var showingNewSheet = false
	@State private var bannerEditTarget: FavoritesPreset?
	@State private var renameTarget: FavoritesPreset?
	@State private var deleteTarget: FavoritesPreset?
	@State private var renameText = ""
	@State private var applyingStatus: String?
	@State private var applyError: String?
	
	var body: some View {
		let items = presetManager.favoritesPresets(for: accountID)
		
		ScrollView {
			VStack(alignment: .leading, spacing: 16) {
				PresetInfoBannerCard(
					text: "Save your full set of favorites — skin chromas, player cards, sprays, buddies, and titles — as presets, and switch between them with one tap."
				)
				
				if let applyingStatus {
					HStack(spacing: 10) {
						ProgressView()
							.controlSize(.small)
						Text(applyingStatus)
							.font(.subheadline.weight(.medium))
						Spacer()
					}
					.padding(14)
					.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme, accentTint: .accentColor)
				}
				
				VStack(alignment: .leading, spacing: 8) {
					ReconSectionHeader("Saved Presets", systemImage: "star.square.on.square.fill", tint: .valorantGold) {
						if !items.isEmpty {
							Text("\(items.count)")
								.font(.caption.weight(.bold).monospacedDigit())
								.foregroundStyle(.secondary)
						}
					}
					
					if items.isEmpty {
						EmptyPresetsCard(
							title: "No Favorites Presets Yet",
							subtitle: "Snapshot your current in-game VALORANT favorites so you can swap collections anytime in one tap.",
							buttonTitle: "Save Current Favorites"
						) {
							showingNewSheet = true
						}
					} else {
						VStack(spacing: 0) {
							ForEach(Array(items.enumerated()), id: \.element.id) { index, preset in
								HStack(spacing: 8) {
									NavigationLink {
										FavoritesPresetInspectorView(
											preset: preset,
											accountID: accountID,
											equippedCardID: equippedCardID,
											inventory: inventory
										)
									} label: {
										favoritesPresetRow(preset)
									}
									.buttonStyle(.reconCardPress)
									
									Button {
										Task { await applyPreset(preset) }
									} label: {
										Text("Apply")
											.font(.caption.weight(.semibold))
											.foregroundStyle(Color.accentColor)
											.padding(.horizontal, 12)
											.padding(.vertical, 6)
											.background(Color.accentColor.opacity(Double(0.14)), in: Capsule())
									}
									.buttonStyle(.reconCardPress)
									.disabled(favoritesManager.isApplyingPreset)
									.padding(.trailing, 14)
								}
								.contextMenu {
									Button {
										Task { await applyPreset(preset) }
									} label: {
										Label("Apply Favorites Preset", systemImage: "checkmark.circle")
									}
									.disabled(favoritesManager.isApplyingPreset)
									
									Button {
										withAnimation {
											presetManager.toggleFavoritesPresetPinned(id: preset.id)
										}
									} label: {
										Label(
											preset.isPinned ? String(localized: "Unpin") : String(localized: "Pin to Top"),
											systemImage: preset.isPinned ? "pin.slash" : "pin"
										)
									}
									
									Button {
										bannerEditTarget = preset
									} label: {
										Label("Change Banner", systemImage: "photo")
									}
									
									Button {
										renameText = preset.name
										renameTarget = preset
									} label: {
										Label("Rename", systemImage: "pencil")
									}
									
									Button(role: .destructive) {
										deleteTarget = preset
									} label: {
										Label("Delete", systemImage: "trash")
									}
								}
								
								if index < items.count - 1 {
									Divider()
										.opacity(Double(0.25))
										.padding(.leading, 74)
								}
							}
						}
						.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
					}
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Favorites Presets")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .navigationBarLeading) {
				Button { dismiss() } label: {
					Image(systemName: "xmark")
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(Color.accentColor)
				}
			}
			ToolbarItem(placement: .navigationBarTrailing) {
				Button {
					showingNewSheet = true
				} label: {
					Image(systemName: "plus")
						.font(.subheadline.weight(.semibold))
				}
			}
		}
		.task {
			await load { client in
				await favoritesManager.refreshIfNeeded(using: client)
			}
		}
		.sheet(isPresented: $showingNewSheet) {
			NewFavoritesPresetSheet(
				accountID: accountID,
				equippedCardID: equippedCardID,
				inventory: inventory,
				defaultName: String(localized: "Favorites Preset \(items.count + 1)")
			)
		}
		.sheet(item: $bannerEditTarget) { target in
			let currentTarget = presetManager.favoritesPresets.first(where: { $0.id == target.id }) ?? target
			PresetBannerPickerSheet(
				currentSelection: PresetBannerChoice(
					cardID: currentTarget.bannerCardID,
					imageData: currentTarget.bannerImageData
				),
				equippedCardID: equippedCardID,
				inventory: inventory,
				accountID: accountID
			) { choice in
				switch choice {
				case .none:
					presetManager.setFavoritesPresetBanner(id: target.id, cardID: nil, imageData: nil)
				case .card(let cardID):
					presetManager.setFavoritesPresetBanner(id: target.id, cardID: cardID, imageData: nil)
				case .image(let data):
					presetManager.setFavoritesPresetBanner(id: target.id, cardID: nil, imageData: data)
				}
			}
		}
		.alert(
			"Rename Preset",
			isPresented: Binding(
				get: { renameTarget != nil },
				set: { if !$0 { renameTarget = nil } }
			)
		) {
			TextField("Preset Name", text: $renameText)
			Button("Save") {
				if let target = renameTarget {
					presetManager.renameFavoritesPreset(target, to: renameText)
				}
				renameTarget = nil
			}
			Button("Cancel", role: .cancel) {
				renameTarget = nil
			}
		}
		.alert(
			"Could Not Apply Favorites",
			isPresented: Binding(
				get: { applyError != nil },
				set: { if !$0 { applyError = nil } }
			)
		) {
			Button("OK", role: .cancel) {}
		} message: {
			if let applyError {
				Text(applyError)
			}
		}
		.confirmationDialog(
			"Delete Favorites Preset?",
			isPresented: Binding(
				get: { deleteTarget != nil },
				set: { if !$0 { deleteTarget = nil } }
			),
			titleVisibility: .visible,
			presenting: deleteTarget
		) { target in
			Button("Delete \"\(target.name)\"", role: .destructive) {
				withAnimation {
					presetManager.deleteFavoritesPreset(id: target.id)
				}
				deleteTarget = nil
			}
			Button("Cancel", role: .cancel) {
				deleteTarget = nil
			}
		} message: { _ in
			Text("This favorites preset will be permanently removed.")
		}
	}
	
	private func favoritesPresetRow(_ preset: FavoritesPreset) -> some View {
		HStack(spacing: 14) {
			PresetThumbnailView(
				bannerCardID: preset.bannerCardID,
				bannerImageData: preset.bannerImageData,
				fallbackIcon: "star.square.on.square",
				size: 46,
				cornerRadius: 10
			)
			
			VStack(alignment: .leading, spacing: 3) {
				HStack(spacing: 6) {
					Text(preset.name)
						.font(.headline.weight(.medium))
						.foregroundStyle(.primary)
						.lineLimit(1)
					
					if preset.isPinned {
						Image(systemName: "pin.fill")
							.font(.caption)
							.foregroundStyle(Color.valorantGold)
					}
				}
				
				Text(preset.subtitleLine)
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.lineLimit(1)
			}
			
			Spacer(minLength: 4)
			
			Image(systemName: "chevron.right")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.secondary)
		}
		.padding(.leading, 14)
		.padding(.vertical, 12)
		.contentShape(Rectangle())
	}
	
	@MainActor
	private func applyPreset(_ preset: FavoritesPreset) async {
		applyingStatus = String(localized: "Syncing \(preset.name)...")
		defer { applyingStatus = nil }
		await load { client in
			do {
				try await favoritesManager.applyFavoritesPreset(
					itemIDs: preset.itemIDs,
					using: client
				) { completed, total in
					Task { @MainActor in
						applyingStatus = String(localized: "Syncing \(completed) / \(total)...")
					}
				}
			} catch {
				applyError = error.localizedDescription
			}
		}
	}
}

private struct NewFavoritesPresetSheet: View {
	let accountID: User.ID
	let equippedCardID: PlayerCard.ID?
	let inventory: Inventory
	let defaultName: String
	
	@EnvironmentObject private var presetManager: LoadoutPresetManager
	@EnvironmentObject private var favoritesManager: FavoritesManager
	@Environment(\.assets) private var assets
	@Environment(\.dismiss) private var dismiss
	@Environment(\.valorantLoad) private var load
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var name = ""
	@State private var isPinned = false
	@State private var bannerCardID: PlayerCard.ID?
	@State private var bannerImageData: Data?
	@State private var showingBannerPicker = false
	@State private var isRefreshingFavorites = false
	
	private var currentFavoriteIDs: [LowercaseUUID] {
		let set = favoritesManager.itemIDs(for: accountID)
		return set.sorted { $0.description < $1.description }
	}
	
	private var currentFavoriteCount: Int {
		favoritesManager.itemIDs(for: accountID).count
	}
	
	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(alignment: .leading, spacing: 18) {
					VStack(alignment: .leading, spacing: 8) {
						ReconSectionHeader("Details", systemImage: "star.square.on.square.fill", tint: .valorantGold)
						
						SettingsCard {
							TextField("Preset Name", text: $name)
								.font(.body.weight(.medium))
								.padding(.horizontal, 14)
								.padding(.vertical, 13)
							
							SettingsRowDivider(leadingInset: 14)
							
							Button {
								showingBannerPicker = true
							} label: {
								HStack(spacing: 12) {
									PresetThumbnailView(
										bannerCardID: bannerCardID,
										bannerImageData: bannerImageData,
										fallbackIcon: "star.square.on.square",
										size: 40,
										cornerRadius: 8
									)
									
									VStack(alignment: .leading, spacing: 2) {
										Text("Banner Image")
											.font(.body.weight(.medium))
											.foregroundStyle(.primary)
										Text(bannerDescription)
											.font(.caption)
											.foregroundStyle(.secondary)
									}
									
									Spacer()
									
									Text("Choose")
										.font(.subheadline.weight(.semibold))
										.foregroundStyle(Color.accentColor)
								}
								.padding(.horizontal, 14)
								.padding(.vertical, 11)
								.contentShape(Rectangle())
							}
							.buttonStyle(.reconCardPress)
							
							if bannerCardID != nil || bannerImageData != nil {
								SettingsRowDivider(leadingInset: 14)
								
								Button(role: .destructive) {
									bannerCardID = nil
									bannerImageData = nil
								} label: {
									HStack {
										SettingsIconLabel(icon: "trash", title: "Remove Banner", isDestructiveStyle: true)
										Spacer()
									}
									.padding(.horizontal, 14)
									.padding(.vertical, 12)
									.contentShape(Rectangle())
								}
								.buttonStyle(.reconCardPress)
							}
							
							SettingsRowDivider(leadingInset: 14)
							
							Toggle(isOn: $isPinned) {
								Label("Pin to Top", systemImage: "pin")
									.font(.body.weight(.medium))
							}
							.padding(.horizontal, 14)
							.padding(.vertical, 11)
						}
					}
					
					VStack(alignment: .leading, spacing: 8) {
						ReconSectionHeader("In-Game Favorites", systemImage: "star.fill", tint: .valorantGold)
						
						SettingsCard {
							HStack {
								Text("In-Game Favorites")
									.font(.body.weight(.medium))
								Spacer()
								if isRefreshingFavorites {
									ProgressView()
										.controlSize(.small)
								} else {
									Text("\(currentFavoriteCount) items")
										.font(.subheadline.weight(.bold).monospacedDigit())
										.foregroundStyle(.secondary)
								}
							}
							.padding(.horizontal, 14)
							.padding(.vertical, 13)
							
							SettingsRowDivider(leadingInset: 14)
							
							Button {
								Task {
									isRefreshingFavorites = true
									await load { client in
										await favoritesManager.refresh(using: client)
									}
									isRefreshingFavorites = false
								}
							} label: {
								HStack {
									Label("Refresh From VALORANT", systemImage: "arrow.clockwise")
										.font(.body.weight(.medium))
										.foregroundStyle(Color.accentColor)
									Spacer()
								}
								.padding(.horizontal, 14)
								.padding(.vertical, 12)
								.contentShape(Rectangle())
							}
							.buttonStyle(.reconCardPress)
							.disabled(isRefreshingFavorites)
						}
						
						SettingsFooter("Captures your current in-game VALORANT favorites (skins, cards, sprays, buddies, and titles).")
					}
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle("New Favorites Preset")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button("Cancel") { dismiss() }
				}
				ToolbarItem(placement: .confirmationAction) {
					Button("Save") {
						presetManager.saveNewFavoritesPreset(
							name: name.isEmpty ? defaultName : name,
							itemIDs: currentFavoriteIDs,
							accountID: accountID,
							isPinned: isPinned,
							bannerCardID: bannerCardID,
							bannerImageData: bannerImageData
						)
						dismiss()
					}
				}
			}
			.onAppear {
				if name.isEmpty {
					name = defaultName
				}
			}
			.task {
				if favoritesManager.favorites(for: accountID) == nil {
					isRefreshingFavorites = true
					await load { client in
						await favoritesManager.refresh(using: client)
					}
					isRefreshingFavorites = false
				}
			}
			.sheet(isPresented: $showingBannerPicker) {
				PresetBannerPickerSheet(
					currentSelection: PresetBannerChoice(
						cardID: bannerCardID,
						imageData: bannerImageData
					),
					equippedCardID: equippedCardID,
					inventory: inventory,
					accountID: accountID
				) { choice in
					switch choice {
					case .none:
						bannerCardID = nil
						bannerImageData = nil
					case .card(let cardID):
						bannerCardID = cardID
						bannerImageData = nil
					case .image(let data):
						bannerCardID = nil
						bannerImageData = data
					}
				}
			}
		}
	}
	
	private var bannerDescription: String {
		if bannerImageData != nil {
			return String(localized: "Custom photo")
		} else if let bannerCardID, let card = assets?.playerCards[bannerCardID] {
			return card.displayName
		}
		return String(localized: "None (default icon)")
	}
}

struct FavoritesPresetInspectorView: View {
	@State var preset: FavoritesPreset
	let accountID: User.ID
	var equippedCardID: PlayerCard.ID?
	var inventory: Inventory
	
	@EnvironmentObject private var presetManager: LoadoutPresetManager
	@EnvironmentObject private var favoritesManager: FavoritesManager
	@Environment(\.assets) private var assets
	@Environment(\.dismiss) private var dismiss
	@Environment(\.valorantLoad) private var load
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var showingRename = false
	@State private var renameText = ""
	@State private var showingBannerPicker = false
	@State private var showingOverwriteConfirmation = false
	@State private var showingDeleteConfirmation = false
	@State private var applyProgress: (completed: Int, total: Int)?
	@State private var applyError: String?
	@State private var cachedResolvedItems: [ResolvedFavoriteRow] = []
	
	// Sendable: all fields are immutable value types (LowercaseUUID is non-Sendable in ValorantAPI).
	private struct ResolvedFavoriteRow: Identifiable, @unchecked Sendable {
		let id: LowercaseUUID
		let title: String
		let category: String
		let icon: AssetImage?
	}
	
	private struct ItemsKey: Equatable {
		let itemIDs: [LowercaseUUID]
		let version: AssetVersion?
	}
	
	var body: some View {
		let resolved = cachedResolvedItems
		
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 0) {
				VStack(alignment: .leading, spacing: 14) {
					HStack(spacing: 14) {
						PresetThumbnailView(
							bannerCardID: preset.bannerCardID,
							bannerImageData: preset.bannerImageData,
							fallbackIcon: "star.square.on.square",
							size: 58,
							cornerRadius: 12
						)
						
						VStack(alignment: .leading, spacing: 4) {
							HStack(spacing: 6) {
								Text(preset.name)
									.font(.title3.weight(.bold))
								if preset.isPinned {
									Image(systemName: "pin.fill")
										.font(.caption)
										.foregroundStyle(Color.valorantGold)
								}
							}
							Text(preset.subtitleLine)
								.font(.subheadline)
								.foregroundStyle(.secondary)
						}
						
						Spacer(minLength: 0)
					}
					
					Button {
						Task { await applyPreset() }
					} label: {
						HStack(spacing: 8) {
							if let applyProgress {
								ProgressView()
									.tint(.white)
									.controlSize(.small)
								Text("Applying \(applyProgress.completed)/\(applyProgress.total)...")
									.font(.body.weight(.semibold).monospacedDigit())
							} else {
								Image(systemName: "checkmark.circle.fill")
								Text("Apply Favorites Preset")
									.font(.body.weight(.semibold))
							}
						}
						.foregroundStyle(.white)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 12)
						.background(Color.accentColor, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
					}
					.buttonStyle(.reconCardPress)
					.disabled(favoritesManager.isApplyingPreset)
				}
				.padding(16)
				.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme, accentTint: .valorantGold)
				.padding(.bottom, 18)
				
				VStack(alignment: .leading, spacing: 8) {
					ReconSectionHeader("Customize", systemImage: "slider.horizontal.3")
					
					SettingsCard {
						Toggle(
							isOn: Binding(
								get: { preset.isPinned },
								set: { newValue in
									preset.isPinned = newValue
									presetManager.updateFavoritesPreset(preset, refreshTimestamp: false)
								}
							)
						) {
							SettingsIconLabel(icon: "pin", title: "Pin to Top")
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 12)
						
						SettingsRowDivider()
						
						Button {
							showingBannerPicker = true
						} label: {
							HStack {
								SettingsIconLabel(icon: "photo", title: "Change Banner")
								Spacer()
								Image(systemName: "chevron.right")
									.font(.caption.weight(.semibold))
									.foregroundStyle(.tertiary)
							}
							.padding(.horizontal, 16)
							.padding(.vertical, 12)
							.contentShape(Rectangle())
						}
						.buttonStyle(.reconCardPress)
						
						SettingsRowDivider()
						
						Button {
							renameText = preset.name
							showingRename = true
						} label: {
							HStack {
								SettingsIconLabel(icon: "pencil", title: "Rename Preset")
								Spacer()
							}
							.padding(.horizontal, 16)
							.padding(.vertical, 12)
							.contentShape(Rectangle())
						}
						.buttonStyle(.reconCardPress)
						
						SettingsRowDivider()
						
						Button {
							showingOverwriteConfirmation = true
						} label: {
							HStack {
								SettingsIconLabel(icon: "arrow.triangle.2.circlepath", title: "Overwrite with Current In-Game Favorites")
								Spacer()
							}
							.padding(.horizontal, 16)
							.padding(.vertical, 12)
							.contentShape(Rectangle())
						}
						.buttonStyle(.reconCardPress)
						
						SettingsRowDivider()
						
						Button(role: .destructive) {
							showingDeleteConfirmation = true
						} label: {
							HStack {
								SettingsIconLabel(icon: "trash", title: "Delete Preset", isDestructiveStyle: true)
								Spacer()
							}
							.padding(.horizontal, 16)
							.padding(.vertical, 12)
							.contentShape(Rectangle())
						}
						.buttonStyle(.reconCardPress)
					}
				}
				.padding(.bottom, 18)
				
				ReconSectionHeader("Items", systemImage: "star.square.on.square.fill", tint: .valorantGold) {
					Text("\(preset.itemIDs.count)")
						.font(.caption.weight(.bold).monospacedDigit())
						.foregroundStyle(.secondary)
				}
				.padding(.bottom, 8)
				
				if resolved.isEmpty {
					Text("No items in this preset.")
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.frame(maxWidth: .infinity, alignment: .leading)
						.padding(16)
						.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
				} else {
					ForEach(resolved.indices, id: \.self) { index in
						let item = resolved[index]
						let isFirst = index == 0
						let isLast = index == resolved.count - 1
						let corners: UIRectCorner = {
							if isFirst && isLast { return .allCorners }
							if isFirst { return [.topLeft, .topRight] }
							if isLast { return [.bottomLeft, .bottomRight] }
							return []
						}()
						let shape = PresetGroupedRowShape(corners: corners, radius: AppRadius.largeCard)
						
						VStack(spacing: 0) {
							if !isFirst {
								SettingsRowDivider(leadingInset: 62)
							}
							HStack(spacing: 12) {
								if let icon = item.icon {
									icon.view(bucket: .icon)
										.frame(width: 34, height: 34)
										.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
								} else {
									RoundedRectangle(cornerRadius: 6, style: .continuous)
										.fill(Color.tertiaryGroupedBackground)
										.frame(width: 34, height: 34)
										.overlay {
											Image(systemName: "star.fill")
												.font(.caption)
												.foregroundStyle(.secondary)
										}
								}
								
								VStack(alignment: .leading, spacing: 2) {
									Text(item.title)
										.font(.subheadline.weight(.medium))
										.lineLimit(1)
									Text(item.category)
										.font(.caption)
										.foregroundStyle(.secondary)
								}
								
								Spacer(minLength: 8)
								
								Button(role: .destructive) {
									removeItem(id: item.id)
								} label: {
									Image(systemName: "minus.circle.fill")
										.font(.body)
										.foregroundStyle(Color.valorantRed.opacity(Double(0.88)))
										.frame(width: 30, height: 30)
										.contentShape(Circle())
								}
								.buttonStyle(.reconCardPress)
								.accessibilityLabel("Remove")
							}
							.padding(.horizontal, 14)
							.padding(.vertical, 10)
						}
						.background(Color.secondaryGroupedBackground, in: shape)
						.overlay {
							if isFirst || isLast {
								shape.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.5)
							}
						}
						.contextMenu {
							Button(role: .destructive) {
								removeItem(id: item.id)
							} label: {
								Label("Remove", systemImage: "trash")
							}
						}
					}
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle(preset.name)
		.navigationBarTitleDisplayMode(.inline)
		.task(id: ItemsKey(itemIDs: preset.itemIDs, version: assets?.version)) {
			let itemIDs = preset.itemIDs
			let currentAssets = assets
			let items = await Task.detached(priority: .userInitiated) {
				Self.resolveAndSortItems(itemIDs: itemIDs, assets: currentAssets)
			}.value
			guard !Task.isCancelled else { return }
			cachedResolvedItems = items
		}
		.sheet(isPresented: $showingBannerPicker) {
			PresetBannerPickerSheet(
				currentSelection: PresetBannerChoice(
					cardID: preset.bannerCardID,
					imageData: preset.bannerImageData
				),
				equippedCardID: equippedCardID,
				inventory: inventory,
				accountID: accountID
			) { choice in
				switch choice {
				case .none:
					preset.bannerCardID = nil
					preset.bannerImageData = nil
				case .card(let cardID):
					preset.bannerCardID = cardID
					preset.bannerImageData = nil
				case .image(let data):
					preset.bannerCardID = nil
					preset.bannerImageData = data
				}
				presetManager.updateFavoritesPreset(preset)
			}
		}
		.alert("Rename Preset", isPresented: $showingRename) {
			TextField("Name", text: $renameText)
			Button("Save") {
				preset.name = renameText
				presetManager.updateFavoritesPreset(preset)
			}
			Button("Cancel", role: .cancel) {}
		}
		.alert(
			"Could Not Apply Favorites",
			isPresented: Binding(
				get: { applyError != nil },
				set: { if !$0 { applyError = nil } }
			)
		) {
			Button("OK", role: .cancel) {}
		} message: {
			if let applyError {
				Text(applyError)
			}
		}
		.confirmationDialog("Overwrite Favorites Preset?", isPresented: $showingOverwriteConfirmation, titleVisibility: .visible) {
			Button("Overwrite with Current In-Game Favorites", role: .destructive) {
				Task {
					await load { client in
						await favoritesManager.refresh(using: client)
						let updatedIDs = favoritesManager.itemIDs(for: accountID)
							.sorted { $0.description < $1.description }
						preset.itemIDs = updatedIDs
						presetManager.updateFavoritesPreset(preset)
					}
				}
			}
			Button("Cancel", role: .cancel) {}
		} message: {
			Text("Replaces this preset's saved items with your current in-game VALORANT favorites.")
		}
		.confirmationDialog("Delete Favorites Preset?", isPresented: $showingDeleteConfirmation, titleVisibility: .visible) {
			Button("Delete Preset", role: .destructive) {
				presetManager.deleteFavoritesPreset(id: preset.id)
				dismiss()
			}
			Button("Cancel", role: .cancel) {}
		} message: {
			Text("This favorites preset will be permanently removed.")
		}
	}
	
	@MainActor
	private func removeItem(id: LowercaseUUID) {
		withAnimation {
			cachedResolvedItems.removeAll { $0.id == id }
			preset.itemIDs.removeAll { $0 == id }
			presetManager.updateFavoritesPreset(preset)
		}
	}
	
	@MainActor
	private func applyPreset() async {
		applyProgress = (0, max(1, preset.itemIDs.count))
		defer { applyProgress = nil }
		await load { client in
			do {
				try await favoritesManager.applyFavoritesPreset(
					itemIDs: preset.itemIDs,
					using: client
				) { completed, total in
					applyProgress = (completed, total)
				}
			} catch {
				applyError = error.localizedDescription
			}
		}
	}
	
	private nonisolated static func resolveAndSortItems(
		itemIDs: [LowercaseUUID],
		assets: AssetCollection?
	) -> [ResolvedFavoriteRow] {
		guard let assets else {
			return itemIDs.map {
				ResolvedFavoriteRow(id: $0, title: $0.description, category: String(localized: "Item"), icon: nil)
			}
		}
		
		let lookup = FavoriteSkinLookupCache.shared.lookup(for: assets)
		
		let resolved = itemIDs.map { rawID -> ResolvedFavoriteRow in
			if let card = assets.playerCards[PlayerCard.ID(rawID: rawID)] {
				return ResolvedFavoriteRow(
					id: rawID,
					title: card.displayName,
					category: String(localized: "Player Card"),
					icon: card.smallArt
				)
			}
			if let spray = assets.sprays[Spray.ID(rawID: rawID)] {
				return ResolvedFavoriteRow(
					id: rawID,
					title: spray.displayName,
					category: String(localized: "Spray"),
					icon: spray.bestIcon
				)
			}
			if let buddy = assets.buddies[Weapon.Buddy.ID(rawID: rawID)]
				?? assets.resolveBuddy(Weapon.Buddy.Level.ID(rawID: rawID)) {
				return ResolvedFavoriteRow(
					id: rawID,
					title: buddy.displayName,
					category: String(localized: "Gun Buddy"),
					icon: buddy.displayIcon
				)
			}
			if let title = assets.playerTitles[PlayerTitle.ID(rawID: rawID)] {
				return ResolvedFavoriteRow(
					id: rawID,
					title: title.titleText ?? title.displayName ?? String(localized: "Title"),
					category: String(localized: "Player Title"),
					icon: nil
				)
			}
			if let flex = assets.flex[Totem.ID(rawID: rawID)] {
				return ResolvedFavoriteRow(
					id: rawID,
					title: flex.displayName,
					category: String(localized: "Flex"),
					icon: flex.displayIcon
				)
			}
			if let skin = lookup.skinByID[rawID] {
				let icon = lookup.chromaIconByID[rawID] ?? skin.displayIcon
				return ResolvedFavoriteRow(
					id: rawID,
					title: skin.displayName,
					category: String(localized: "Weapon Skin"),
					icon: icon
				)
			}
			return ResolvedFavoriteRow(
				id: rawID,
				title: String(rawID.description.prefix(8)) + "…",
				category: String(localized: "Item"),
				icon: nil
			)
		}
		return resolved.sorted { lhs, rhs in
			if lhs.category != rhs.category {
				return lhs.category.localizedCaseInsensitiveCompare(rhs.category) == .orderedAscending
			}
			return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
		}
	}
}

// Sendable: cached lookup is immutable after construction and replaced under NSLock.
private final class FavoriteSkinLookupCache: @unchecked Sendable {
	struct Lookup {
		let version: AssetVersion
		let skinByID: [LowercaseUUID: WeaponSkin]
		let chromaIconByID: [LowercaseUUID: AssetImage]
	}
	
	static let shared = FavoriteSkinLookupCache()
	private let lock = NSLock()
	private var cached: Lookup?
	
	func lookup(for assets: AssetCollection) -> Lookup {
		lock.lock()
		if let cached, cached.version == assets.version {
			lock.unlock()
			return cached
		}
		lock.unlock()
		
		var skinByID: [LowercaseUUID: WeaponSkin] = [:]
		var chromaIconByID: [LowercaseUUID: AssetImage] = [:]
		for weapon in assets.weapons.values {
			for skin in weapon.skins {
				skinByID[skin.id.rawID] = skin
				for level in skin.levels {
					skinByID[level.id.rawID] = skin
				}
				for chroma in skin.chromas {
					skinByID[chroma.id.rawID] = skin
					chromaIconByID[chroma.id.rawID] = chroma.displayIcon ?? chroma.fullRender
				}
			}
		}
		let built = Lookup(version: assets.version, skinByID: skinByID, chromaIconByID: chromaIconByID)
		lock.lock()
		cached = built
		lock.unlock()
		return built
	}
}

private struct PresetGroupedRowShape: InsettableShape {
	var corners: UIRectCorner
	var radius: CGFloat
	var insetAmount: CGFloat = 0
	
	func path(in rect: CGRect) -> Path {
		let insetRect = rect.insetBy(dx: insetAmount, dy: insetAmount)
		let adjustedRadius = max(0, radius - insetAmount)
		let path = UIBezierPath(
			roundedRect: insetRect,
			byRoundingCorners: corners,
			cornerRadii: CGSize(width: adjustedRadius, height: adjustedRadius)
		)
		return Path(path.cgPath)
	}
	
	func inset(by amount: CGFloat) -> Self {
		var copy = self
		copy.insetAmount += amount
		return copy
	}
}

// MARK: - Shared Helpers

private struct PresetInfoBannerCard: View {
	let text: LocalizedStringKey
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		HStack(alignment: .top, spacing: 12) {
			Image(systemName: "sparkles")
				.font(.system(size: 14, weight: .bold))
				.foregroundStyle(Color.accentColor)
				.frame(width: 28, height: 28)
				.background(Color.accentColor.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
			
			Text(text)
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.frame(maxWidth: .infinity, alignment: .leading)
		}
		.padding(14)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: .accentColor)
	}
}

private struct EmptyPresetsCard: View {
	let title: LocalizedStringKey
	let subtitle: LocalizedStringKey
	let buttonTitle: LocalizedStringKey
	let action: () -> Void
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		VStack(spacing: 12) {
			Text(title)
				.font(.headline)
			Text(subtitle)
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.multilineTextAlignment(.center)
			Button(action: action) {
				Text(buttonTitle)
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.white)
					.padding(.horizontal, 18)
					.padding(.vertical, 10)
					.background(Color.accentColor, in: Capsule())
			}
			.buttonStyle(.reconCardPress)
			.padding(.top, 2)
		}
		.frame(maxWidth: .infinity)
		.padding(22)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: .accentColor)
	}
}
