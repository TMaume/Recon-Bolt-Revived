import SwiftUI
import Algorithms
import ValorantAPI

struct WeaponInfoView: View {
	let weapon: WeaponInfo
	
	@Environment(\.horizontalSizeClass) private var horizontalSizeClass
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		List {
			Section {
				weapon.displayIcon.view(bucket: .banner)
					.frame(maxHeight: 68)
					.frame(maxWidth: .infinity) // center
					.padding()
				
				if let data = weapon.shopData {
					LabeledRow(
						Text("Category", comment: "Weapon Reference"),
						value: Text(data.category)
					)
					
					LabeledRow(
						Text("Price", comment: "Weapon Reference"),
						value: Text("\(data.price) credits", comment: "Weapon Reference: price, always at least 150")
							.monospacedDigit()
					)
				}
				
				NavigationLink {
					SkinsList(weapon: weapon)
				} label: {
					HStack {
						Text("Skins", comment: "Weapon Reference: button")
						Spacer()
						Text(max(0, weapon.skins.count - 2) /* standard, random */, format: .number)
							.foregroundStyle(.secondary)
							.monospacedDigit()
					}
				}
				.font(.body.weight(.medium))
			}
			
			if let stats = weapon.stats {
				Section {
					statsRows(for: stats)
						.monospacedDigit()
				} header: {
					Text("Weapon Statistics", comment: "Weapon Reference: section")
				}
				.headerProminence(.increased)
			}
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle(weapon.displayName)
	}
	
	@ViewBuilder
	func statsRows(for stats: WeaponStats) -> some View {
		LabeledRow(
			Text("Fire Rate", comment: "Weapon Reference: stats"),
			value: Text("\(stats.fireRate, format: .number) bullets/sec", comment: "Weapon Reference: stats")
		)
		LabeledRow(
			Text("Magazine Size", comment: "Weapon Reference: stats"),
			value: Text("\(stats.magazineSize) bullets", comment: "Weapon Reference: stats") // TODO: stringsdict
		)
		
		damageRangesGrid(for: stats.damageRanges)
		
		LabeledRow(
			Text("Equip Time", comment: "Weapon Reference: stats"),
			seconds: stats.equipTime
		)
		LabeledRow(
			Text("Reload Time", comment: "Weapon Reference: stats"),
			seconds: stats.reloadTime
		)
		LabeledRow(
			Text("Run Speed", comment: "Weapon Reference: stats"),
			value: Text(stats.runSpeedMultiplier, format: .percent)
		)
		if stats.shotgunPelletCount > 1 {
			LabeledRow(
				Text("Shotgun Pellets", comment: "Weapon Reference: stats"),
				value: Text("\(stats.shotgunPelletCount) pellets", comment: "Weapon Reference: stats") // TODO: stringsdict
			)
		}
		LabeledRow(
			Text("First Bullet Spread", comment: "Weapon Reference: stats"),
			value: Text("\(stats.firstBulletAccuracy, format: .number)°", comment: "Weapon Reference: stats")
		)
	}
	
	@ViewBuilder
	func damageRangesGrid(for ranges: [WeaponStats.DamageRange]) -> some View {
		if !ranges.isEmpty {
			let isWide = horizontalSizeClass == .regular
			Grid(alignment: .trailing, horizontalSpacing: isWide ? 20 : 12, verticalSpacing: 6) {
				GridRow {
					Text("Range", comment: "Weapon Reference: stats")
						.gridColumnAlignment(.leading)
					Text("Head", comment: "Weapon Reference: stats")
					Text("Body", comment: "Weapon Reference: stats")
					Text("Legs", comment: "Weapon Reference: stats")
				}
				.font(.subheadline.weight(.semibold))
				.foregroundStyle(.secondary)
				.lineLimit(1)
				.minimumScaleFactor(0.85)
				
				Divider()
					.gridCellUnsizedAxes(.horizontal)
				
				ForEach(ranges, id: \.start) { range in
					GridRow {
						Text("\(range.start) – \(range.end)m", comment: "Weapon Reference: stats: damage range")
							.fontWeight(.medium)
							.foregroundStyle(.secondary)
						Text(range.damageToHead, format: .number.precision(.fractionLength(2)))
						Text(range.damageToBody, format: .number.precision(.fractionLength(2)))
						Text(range.damageToLegs, format: .number.precision(.fractionLength(2)))
					}
					.font(isWide ? .body : .subheadline)
					.monospacedDigit()
				}
			}
			.padding(12)
			.frame(maxWidth: .infinity)
			.background(
				Color.tertiaryGroupedBackground,
				in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
			)
			.cardStroke(AppRadius.nested, colorScheme: colorScheme)
			.aligningListRowSeparator()
		}
	}
}

private struct SkinsList: View {
	private static let specialThemes: Set<WeaponSkin.Theme.ID> = [.standard, .random]
	
	var weapon: WeaponInfo
	@State var search = ""
	
	@Environment(\.assets) private var assets
	@Environment(\.horizontalSizeClass) private var horizontalSizeClass
	
	var body: some View {
		let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
		let skins = weapon.skins
			.filter { !Self.specialThemes.contains($0.themeID) }
			.filter { query.isEmpty || $0.displayName.localizedCaseInsensitiveContains(query) }
			.sorted(on: \.displayName)
		
		List {
			if skins.isEmpty {
				VStack(spacing: 6) {
					Text("No matching skins", comment: "Weapon Reference: empty skin search title")
						.font(.headline)
					Text("Try a different skin name.", comment: "Weapon Reference: empty skin search subtitle")
						.font(.subheadline)
						.foregroundStyle(.secondary)
				}
				.frame(maxWidth: .infinity)
				.padding(.vertical, 24)
			} else {
				ForEach(skins) { skin in
					NavigationLink {
						SkinDetailsView(skin: skin)
					} label: {
						let icon = (skin.chromas.first?.fullRender).view(bucket: .banner)
						let tierIcon = skin.contentTierID.flatMap { assets?.contentTiers[$0] }?.displayIcon
						
						if horizontalSizeClass == .regular { // wide
							HStack(spacing: 12) {
								if let tierIcon {
									tierIcon.view(bucket: .icon)
										.frame(width: 22, height: 22)
								}
								Text(skin.displayName)
								Spacer()
								icon.frame(height: 60)
									.fixedSize()
							}
						} else {
							VStack(alignment: .leading, spacing: 8) {
								icon.frame(maxHeight: 60)
									.frame(maxWidth: .infinity)
								
								HStack(spacing: 8) {
									if let tierIcon {
										tierIcon.view(bucket: .icon)
											.frame(width: 20, height: 20)
									}
									Text(skin.displayName)
										.frame(maxWidth: .infinity, alignment: .leading)
								}
							}
							.padding(.vertical, 6)
							.aligningListRowSeparator()
						}
					}
					.font(.title3.weight(.medium))
				}
			}
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle(Text("Skins", comment: "Weapon Reference: skins list title"))
		.searchable(text: $search, prompt: Text("Search skins", comment: "Weapon Reference: skin search prompt"))
	}
}

private extension LabeledRow {
	init(_ label: Text, seconds: TimeInterval) {
		self.init(label, value: Text(
			"\(seconds, format: .number.precision(.fractionLength(2)))s",
			comment: "Weapon Reference: time in seconds (with decimal digits)"
		))
	}
}

extension TimeInterval {
	struct TimeIntervalFormatStyle: FormatStyle {
		let style: Date.ComponentsFormatStyle.Style
		let fields: Set<Date.ComponentsFormatStyle.Field>?
		
		func format(_ value: TimeInterval) -> String {
			let start = Date(timeIntervalSinceReferenceDate: 0)
			let end = Date(timeIntervalSinceReferenceDate: value)
			return (start..<end).formatted(.components(style: style, fields: fields))
		}
	}
}

extension FormatStyle where Self == TimeInterval.TimeIntervalFormatStyle {
	static func timeInterval(
		style: Date.ComponentsFormatStyle.Style,
		fields: Set<Date.ComponentsFormatStyle.Field>? = nil
	) -> Self {
		.init(style: style, fields: fields)
	}
}

#if DEBUG
struct WeaponInfoView_Previews: PreviewProvider, PreviewProviderWithAssets {
	static func previews(assets: AssetCollection) -> some View {
		WeaponInfoView(weapon: assets.weapons[.bucky]!)
			.withToolbar()
		
		NavigationLink("Example" as String, isActive: .constant(true)) {
			WeaponInfoView(weapon: assets.weapons[.phantom]!)
		}
		.withToolbar()
	}
}
#endif
