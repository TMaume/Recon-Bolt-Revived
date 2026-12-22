import ReconBoltWidgetCore
import SwiftUI
import Algorithms
import ValorantAPI

struct WeaponInfoView: View {
	let weapon: WeaponInfo
	
	@Environment(\.horizontalSizeClass) private var horizontalSizeClass
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 18) {
				heroCard
				
				NavigationLink {
					SkinsList(weapon: weapon)
				} label: {
					HStack(spacing: 12) {
						Image(systemName: "sparkles")
							.font(.system(size: 14, weight: .bold))
							.foregroundStyle(Color.accentColor)
							.frame(width: 30, height: 30)
							.background(Color.accentColor.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
						
						Text("Skins", comment: "Weapon Reference: button")
							.font(.body.weight(.semibold))
							.foregroundStyle(.primary)
						
						Spacer()
						
						Text(max(0, weapon.skins.count - 2) /* standard, random */, format: .number)
							.font(.subheadline.weight(.bold).monospacedDigit())
							.foregroundStyle(Color.accentColor)
							.padding(.horizontal, 10)
							.padding(.vertical, 4)
							.background(Color.accentColor.opacity(Double(0.14)), in: Capsule())
						
						Image(systemName: "chevron.right")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.tertiary)
					}
					.padding(14)
					.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
				}
				.buttonStyle(.reconCardPress)
				
				if let stats = weapon.stats {
					VStack(alignment: .leading, spacing: 10) {
						ReconSectionHeader("Weapon Statistics", systemImage: "chart.bar.fill")
						
						statsRows(for: stats)
							.monospacedDigit()
					}
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle(weapon.displayName)
		.navigationBarTitleDisplayMode(.inline)
	}
	
	private var heroCard: some View {
		VStack(spacing: 14) {
			ZStack {
				ReconAmbientWash(
					color: .accentColor,
					opacity: colorScheme == .dark ? Double(0.18) : Double(0.08),
					center: .center,
					radius: 140
				)
				
				weapon.displayIcon.view(bucket: .banner)
					.scaledToFit()
					.frame(maxHeight: 78)
					.frame(maxWidth: .infinity)
					.padding(.horizontal, 16)
					.padding(.vertical, 12)
			}
			
			if let data = weapon.shopData {
				HStack(spacing: 10) {
					HStack(spacing: 6) {
						Image(systemName: "tag.fill")
							.font(.caption2.weight(.bold))
							.foregroundStyle(.secondary)
						Text(data.category)
							.font(.caption.weight(.bold))
							.foregroundStyle(.primary)
					}
					.padding(.horizontal, 10)
					.padding(.vertical, 5)
					.background(Color.tertiaryGroupedBackground, in: Capsule())
					
					Spacer()
					
					Text(
						data.price == 0
						? String(localized: "Free", comment: "Weapon Reference: sidearm/melee price")
						: String(localized: "\(data.price) credits", comment: "Weapon Reference: price, always at least 150")
					)
					.font(.caption.weight(.bold).monospacedDigit())
					.foregroundStyle(Color.accentColor)
					.padding(.horizontal, 10)
					.padding(.vertical, 5)
					.background(Color.accentColor.opacity(Double(0.14)), in: Capsule())
				}
			}
		}
		.padding(16)
		.frame(maxWidth: .infinity)
		.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme, accentTint: .accentColor)
	}
	
	@ViewBuilder
	func statsRows(for stats: WeaponStats) -> some View {
		let columns = [
			GridItem(.flexible(), spacing: 10),
			GridItem(.flexible(), spacing: 10),
		]
		
		VStack(alignment: .leading, spacing: 12) {
			LazyVGrid(columns: columns, spacing: 10) {
				ReconMetricTile(
					icon: "bolt.fill",
					title: "Fire Rate",
					value: "\(stats.fireRate.formatted(.number))/s"
				)
				
				ReconMetricTile(
					icon: "rectangle.stack.fill",
					title: "Magazine Size",
					value: "\(stats.magazineSize)"
				)
				
				ReconMetricTile(
					icon: "arrow.up.right.circle.fill",
					title: "Equip Time",
					value: "\(stats.equipTime.formatted(.number.precision(.fractionLength(2))))s",
					iconColor: .valorantBlue
				)
				
				ReconMetricTile(
					icon: "arrow.clockwise",
					title: "Reload Time",
					value: "\(stats.reloadTime.formatted(.number.precision(.fractionLength(2))))s",
					iconColor: .valorantBlue
				)
				
				ReconMetricTile(
					icon: "figure.run",
					title: "Run Speed",
					value: stats.runSpeedMultiplier.formatted(.percent),
					iconColor: .valorantPositive
				)
				
				ReconMetricTile(
					icon: "scope",
					title: "First Bullet Spread",
					value: "\(stats.firstBulletAccuracy.formatted(.number))°",
					iconColor: .orange
				)
				
				if stats.shotgunPelletCount > 1 {
					ReconMetricTile(
						icon: "circle.grid.3x3.fill",
						title: "Shotgun Pellets",
						value: "\(stats.shotgunPelletCount)",
						iconColor: .purple
					)
				}
			}
			
			damageRangesGrid(for: stats.damageRanges)
		}
	}
	
	@ViewBuilder
	func damageRangesGrid(for ranges: [WeaponStats.DamageRange]) -> some View {
		if !ranges.isEmpty {
			let isWide = horizontalSizeClass == .regular
			VStack(alignment: .leading, spacing: 8) {
				ReconSectionHeader("Damage Falloff", systemImage: "scope")
				
				Grid(alignment: .trailing, horizontalSpacing: isWide ? 20 : 12, verticalSpacing: 8) {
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
				.padding(14)
				.frame(maxWidth: .infinity)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
		}
	}
}

private struct SkinsList: View {
	private static let specialThemes: Set<WeaponSkin.Theme.ID> = [.standard, .random]
	
	var weapon: WeaponInfo
	@State var search = ""
	@State private var debouncedSearch = ""
	
	@Environment(\.assets) private var assets
	@Environment(\.horizontalSizeClass) private var horizontalSizeClass
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		let query = debouncedSearch.trimmingCharacters(in: .whitespacesAndNewlines)
		let skins = weapon.skins
			.filter { !Self.specialThemes.contains($0.themeID) }
			.filter { query.isEmpty || $0.displayName.localizedCaseInsensitiveContains(query) }
			.sorted(on: \.displayName)
		
		ScrollView {
			if skins.isEmpty {
				VStack(spacing: 6) {
					Text("No matching skins", comment: "Weapon Reference: empty skin search title")
						.font(.headline)
					Text("Try a different skin name.", comment: "Weapon Reference: empty skin search subtitle")
						.font(.subheadline)
						.foregroundStyle(.secondary)
				}
				.frame(maxWidth: .infinity)
				.padding(.vertical, 32)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				.padding(16)
			} else {
				LazyVStack(spacing: 12) {
					ForEach(skins) { skin in
						let tier = skin.contentTierID.flatMap { assets?.contentTiers[$0] }
						let tierColor = tier?.color?.opaque()
						let tierIcon = tier?.displayIcon
						let icon = (skin.chromas.first?.fullRender ?? skin.displayIcon).view(bucket: .medium)
						
						NavigationLink {
							SkinDetailsView(skin: skin)
						} label: {
							VStack(alignment: .leading, spacing: 10) {
								HStack(spacing: 8) {
									if let tierIcon {
										tierIcon.view(bucket: .icon)
											.frame(width: 20, height: 20)
									}
									Text(skin.displayName)
										.font(.headline.weight(.bold))
										.foregroundColor(tierColor, adjustedFor: colorScheme)
										.lineLimit(1)
									
									Spacer()
									
									Image(systemName: "chevron.right")
										.font(.caption.weight(.semibold))
										.foregroundStyle(.tertiary)
								}
								
								icon
									.scaledToFit()
									.frame(maxHeight: 68)
									.frame(maxWidth: .infinity)
							}
							.padding(14)
							.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: tierColor)
							.overlay {
								if let tierColor {
									RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
										.strokeBorder(tierColor.opacity(colorScheme == .dark ? Double(0.30) : Double(0.22)), lineWidth: 0.75)
								}
							}
						}
						.buttonStyle(.reconCardPress)
					}
				}
				.padding(16)
			}
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle(Text("Skins", comment: "Weapon Reference: skins list title"))
		.navigationBarTitleDisplayMode(.inline)
		.searchable(text: $search, prompt: Text("Search skins", comment: "Weapon Reference: skin search prompt"))
		.task(id: search) {
			if search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
				debouncedSearch = ""
				return
			}
			try? await Task.sleep(nanoseconds: 120_000_000)
			guard !Task.isCancelled else { return }
			debouncedSearch = search
		}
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
		
		NavigationStack {
			WeaponInfoView(weapon: assets.weapons[.phantom]!)
		}
		.withToolbar()
	}
}
#endif
