import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct GunCustomizer: View {
	@Binding var gun: Loadout.Gun
	@Binding var loadout: UpdatableLoadout
	var resolved: ResolvedLevel
	var inventory: Inventory
	
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	@State private var inspectedBuddy: BuddyLevel?
	
	private var currentResolved: ResolvedLevel {
		assets?.resolveSkin(gun.skin.level) ?? resolved
	}
	
	var body: some View {
		let activeResolved = currentResolved
		ScrollView {
			VStack(alignment: .leading, spacing: 18) {
				skinCard(for: activeResolved)
				
				if gun.id != .melee {
					buddyCard
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle(title)
		.navigationBarTitleDisplayMode(.inline)
		.sheet(item: $inspectedBuddy) { level in
			BuddyInspectorSheet(
				buddy: level.buddy,
				level: level,
				inventory: inventory,
				loadout: loadout
			)
		}
	}
	
	var title: Text {
		if let weapon = assets?.weapons[gun.id] {
			return Text("Customize \(weapon.displayName)", comment: "Gun Customizer: title")
		} else {
			return Text("Customize Gun", comment: "Gun Customizer: title")
		}
	}
	
	private func skinCard(for activeResolved: ResolvedLevel) -> some View {
		let chroma = activeResolved.chroma(gun.skin.chroma)
		let icon = chroma?.fullRender ?? chroma?.displayIcon ?? activeResolved.displayIcon
		let tier = activeResolved.skin.contentTierID.flatMap { assets?.contentTiers[$0] }
		let tierColor = tier?.color?.opaque()
		
		return VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader(LocalizedStringKey(activeResolved.skin.displayName), systemImage: "scope", tint: tierColor ?? .accentColor)
			
			VStack(spacing: 0) {
				ZStack {
					if let tierColor {
						RadialGradient(
							colors: [tierColor.opacity(Double(0.18)), .clear],
							center: .center,
							startRadius: 8,
							endRadius: 150
						)
					}
					
					icon.view(bucket: .full)
						.frame(height: 115)
						.frame(maxWidth: .infinity)
						.padding(.horizontal, 16)
						.padding(.top, tier != nil ? 34 : 18)
						.padding(.bottom, 14)
				}
				.overlay(alignment: .topLeading) {
					if let tier {
						HStack(spacing: 6) {
							tier.displayIcon.view(bucket: .icon)
								.frame(width: 15, height: 15)
							Text(tier.name)
								.font(.caption.weight(.semibold))
								.foregroundColor(tierColor, adjustedFor: colorScheme)
						}
						.padding(.horizontal, 10)
						.padding(.vertical, 4)
						.background(
							(tierColor ?? Color.secondary).opacity(Double(0.14)),
							in: Capsule()
						)
						.padding(12)
					}
				}
				
				if activeResolved.skin.chromas.count > 1 {
					Divider().opacity(Double(0.25))
					chromaPicker(for: activeResolved, currentChroma: chroma)
						.padding(.vertical, 12)
						.padding(.horizontal, 12)
				}
				
				if activeResolved.skin.levels.count > 1 {
					Divider().opacity(Double(0.25))
					levelPicker(for: activeResolved)
						.padding(.vertical, 14)
						.padding(.horizontal, 12)
				}
				
				if !activeResolved.skin.themeID.isFree {
					Divider().opacity(Double(0.25))
					NavigationLink {
						SkinDetailsView(skin: activeResolved.skin, inventory: inventory)
					} label: {
						customizerRow(icon: "info.circle", title: Text("View Skin Details", comment: "Gun Customizer: button"))
					}
					.buttonStyle(.reconCardPress)
				}
				
				Divider().opacity(Double(0.25))
				NavigationLink {
					SkinPicker(gun: $gun, inventory: inventory)
				} label: {
					customizerRow(icon: "paintbrush", title: Text("Change Skin", comment: "Gun Customizer: button"))
				}
				.buttonStyle(.reconCardPress)
				
				if let weaponInfo = assets?.weapons[gun.id] {
					Divider().opacity(Double(0.25))
					NavigationLink {
						WeaponInfoView(weapon: weaponInfo)
					} label: {
						customizerRow(icon: "scope", title: Text("Weapon Detail", comment: "Gun Customizer: button"))
					}
					.buttonStyle(.reconCardPress)
				}
			}
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: tierColor)
		}
	}
	
	private var buddyCard: some View {
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("Buddy", systemImage: "sparkles")
			
			VStack(spacing: 0) {
				HStack(spacing: 14) {
					if let buddy = gun.buddy {
						let info = assets?.buddies[buddy.buddy]
						let inspectLevel = info.flatMap { !$0.levels.isEmpty ? BuddyLevel($0) : nil }
						Button {
							if let inspectLevel {
								inspectedBuddy = inspectLevel
							}
						} label: {
							HStack(spacing: 14) {
								(info?.displayIcon).view(bucket: .icon)
									.frame(width: 56, height: 56)
									.padding(6)
									.background(
										Color.tertiaryGroupedBackground,
										in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
									)
								
								VStack(alignment: .leading, spacing: 3) {
									info.label()
										.font(.body.weight(.medium))
										.foregroundStyle(.primary)
									Text("Equipped")
										.font(.caption)
										.foregroundStyle(.secondary)
								}
							}
							.contentShape(Rectangle())
						}
						.buttonStyle(.plain)
						
						Spacer(minLength: 8)
						
						Button {
							withAnimation(.easeInOut(duration: Double(0.15))) {
								gun.buddy = nil
							}
						} label: {
							Text("Remove")
								.font(.caption.weight(.semibold))
								.foregroundStyle(.red)
								.padding(.horizontal, 12)
								.padding(.vertical, 6)
								.background(Color.red.opacity(Double(0.12)), in: Capsule())
						}
						.buttonStyle(.reconCardPress)
					} else {
						ZStack {
							RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
								.fill(Color.tertiaryGroupedBackground)
							Image(systemName: "tag.slash")
								.font(.title3)
								.foregroundStyle(.secondary)
						}
						.frame(width: 56, height: 56)
						
						Text("No buddy selected!", comment: "Gun Customizer: shown when a weapon has no buddy active")
							.font(.subheadline)
							.foregroundStyle(.secondary)
						
						Spacer()
					}
				}
				.padding(14)
				
				Divider().opacity(Double(0.25))
				
				NavigationLink {
					BuddyPicker(weapon: gun.id, loadout: $loadout, inventory: inventory)
				} label: {
					customizerRow(icon: "sparkles", title: Text("Change Buddy"))
				}
				.buttonStyle(.reconCardPress)
				
				if let buddy = gun.buddy,
				   let info = assets?.buddies[buddy.buddy],
				   !info.levels.isEmpty {
					Divider().opacity(Double(0.25))
					Button {
						inspectedBuddy = BuddyLevel(info)
					} label: {
						customizerRow(icon: "eye", title: Text("Inspect Buddy"))
					}
					.buttonStyle(.reconCardPress)
				}
			}
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
	
	private func customizerRow(icon: String, title: Text) -> some View {
		HStack(spacing: 12) {
			Image(systemName: icon)
				.foregroundStyle(Color.accentColor)
				.frame(width: 24)
			title
				.font(.body.weight(.medium))
				.foregroundStyle(.primary)
			Spacer()
			Image(systemName: "chevron.right")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.secondary)
		}
		.padding(.horizontal, 14)
		.padding(.vertical, 13)
		.contentShape(Rectangle())
	}
	
	private func chromaPicker(for activeResolved: ResolvedLevel, currentChroma: WeaponSkin.Chroma?) -> some View {
		VStack(spacing: 8) {
			if let currentChroma {
				Text(cleanedChromaName(currentChroma.displayName, skinName: activeResolved.skin.displayName))
					.font(.caption.weight(.medium))
					.foregroundStyle(.secondary)
					.lineLimit(1)
			}
			
			HStack(spacing: 8) {
				ForEach(activeResolved.skin.chromas.indexed(), id: \.element.id) { index, chroma in
					let isOwned = index == 0 || inventory.owns(chroma.id)
					let isSelected = chroma.id == (currentChroma?.id ?? gun.skin.chroma)
					Button {
						withAnimation(.easeInOut(duration: Double(0.15))) {
							gun.skin.chroma = chroma.id
						}
					} label: {
						chroma.swatch.view(bucket: .icon)
							.frame(width: 28, height: 28)
							.padding(4)
							.background(
								RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
									.fill(Color.tertiaryGroupedBackground)
							)
							.overlay {
								if isSelected {
									RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
										.strokeBorder(Color.accentColor, lineWidth: 2)
								}
							}
							.overlay(alignment: .bottomTrailing) {
								if !isOwned {
									Image(systemName: "lock.fill")
										.font(.system(size: 8, weight: .bold))
										.foregroundStyle(.white)
										.padding(3)
										.background(Color.black.opacity(Double(0.65)), in: Circle())
										.offset(x: 3, y: 3)
								}
							}
							.frame(minWidth: 44, minHeight: 44)
							.contentShape(Rectangle())
					}
					.buttonStyle(.reconCardPress)
					.disabled(!isOwned)
					.saturation(isOwned ? 1 : 0)
					.opacity(isOwned ? 1 : Double(0.45))
					.accessibilityLabel(cleanedChromaName(chroma.displayName, skinName: activeResolved.skin.displayName))
				}
			}
		}
		.frame(maxWidth: .infinity)
	}
	
	private func levelPicker(for activeResolved: ResolvedLevel) -> some View {
		let totalCount = activeResolved.skin.levels.count
		return HStack(alignment: .top, spacing: 0) {
			ForEach(activeResolved.skin.levels.indexed(), id: \.element.id) { index, level in
				let isOwned = index == 0 || inventory.owns(level.id)
				let isActive = activeResolved.levelIndex >= index
				let isSelected = gun.skin.level == level.id
				
				VStack(spacing: 6) {
					HStack(spacing: 0) {
						Rectangle()
							.fill(index > 0 ? (isActive ? Color.accentColor : Color.secondary.opacity(Double(0.25))) : Color.clear)
							.frame(height: 2)
						
						Button {
							withAnimation(.easeInOut(duration: Double(0.15))) {
								gun.skin.level = level.id
							}
						} label: {
							ZStack {
								Circle()
									.fill(isSelected ? Color.accentColor : (isActive ? Color.accentColor.opacity(Double(0.18)) : Color.tertiaryGroupedBackground))
									.frame(width: 34, height: 34)
									.overlay {
										Circle()
											.strokeBorder(
												isSelected ? Color.accentColor : (isActive ? Color.accentColor.opacity(Double(0.45)) : Color.cardBorder(for: colorScheme)),
												lineWidth: isSelected ? 2 : 0.75
											)
									}
								
								Text("\(index + 1)")
									.font(.callout.weight(.semibold).monospacedDigit())
									.foregroundStyle(isSelected ? Color.white : (isActive ? Color.accentColor : Color.secondary))
							}
							.overlay(alignment: .bottomTrailing) {
								if !isOwned {
									Image(systemName: "lock.fill")
										.font(.system(size: 8, weight: .bold))
										.foregroundStyle(.white)
										.padding(3)
										.background(Color.black.opacity(Double(0.65)), in: Circle())
								}
							}
							.frame(width: 44, height: 44)
							.contentShape(Rectangle())
						}
						.buttonStyle(.reconCardPress)
						.disabled(!isOwned)
						.opacity(isOwned ? 1 : Double(0.5))
						
						Rectangle()
							.fill(index + 1 < totalCount ? (activeResolved.levelIndex > index ? Color.accentColor : Color.secondary.opacity(Double(0.25))) : Color.clear)
							.frame(height: 2)
					}
					
					if let item = level.levelItem {
						item.description
							.font(.caption2)
							.foregroundStyle(.secondary)
							.multilineTextAlignment(.center)
							.lineLimit(2)
							.padding(.horizontal, 2)
							.opacity(isOwned ? 1 : Double(0.5))
					}
				}
				.frame(maxWidth: .infinity)
			}
		}
	}
	
	private func cleanedChromaName(_ rawName: String, skinName: String) -> String {
		var cleaned = rawName.replacingOccurrences(of: skinName, with: "")
		cleaned = cleaned.replacingOccurrences(of: "\n", with: " ")
		cleaned = cleaned.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(.init(charactersIn: "()-–")))
		return cleaned.isEmpty ? rawName : cleaned
	}
}

extension BuddyInfo? {
	func label() -> some View {
		UnwrappingView(
			value: self?.displayName,
			placeholder: Text("Unknown Buddy", comment: "placeholder")
		)
	}
}

#if DEBUG
struct GunCustomizer_Previews: PreviewProvider, PreviewProviderWithAssets {
	static func previews(assets: AssetCollection) -> some View {
		let gun = PreviewData.loadout.guns[13]
		GunCustomizer(
			gun: .constant(gun),
			loadout: .constant(.init(PreviewData.loadout)),
			resolved: assets.resolveSkin(gun.skin.level)!,
			inventory: PreviewData.inventory
		)
		.environmentObject(AccountManager.mocked)
		.environmentObject(FavoritesManager())
		.environmentObject(WishlistManager())
		.withToolbar()
		.previewDisplayName("Gun Customizer")
	}
}
#endif
