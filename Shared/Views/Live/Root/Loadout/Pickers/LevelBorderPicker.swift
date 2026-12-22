import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct LevelBorderPicker: View {
	@Binding var selection: LevelBorder.ID
	var cardID: PlayerCard.ID
	var accountLevel: Int
	
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	@State private var cachedSortedBorders: [LevelBorderInfo] = []
	
	private var activeSortedBorders: [LevelBorderInfo] {
		if !cachedSortedBorders.isEmpty {
			return cachedSortedBorders
		}
		return assets?.levelBorders.values.sorted { $0.startingLevel < $1.startingLevel } ?? []
	}
	
	var body: some View {
		AssetsUnwrappingView { assets in
			let sortedBorders = activeSortedBorders
			let unlockedBorders = accountLevel > 0
				? sortedBorders.filter { $0.startingLevel <= accountLevel }
				: sortedBorders
			let lockedBorders = accountLevel > 0
				? sortedBorders.filter { $0.startingLevel > accountLevel }
				: []
			let activeBorder = resolvedBorder(for: selection, sortedBorders: sortedBorders)
			
			ScrollView {
				VStack(alignment: .leading, spacing: 18) {
					previewHeader(activeBorder: activeBorder)
						.frame(maxWidth: .infinity, alignment: .leading)
						.padding(16)
						.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme, accentTint: .accentColor)
					
					VStack(alignment: .leading, spacing: 8) {
						ReconSectionHeader("Default", systemImage: "wand.and.stars")
						
						SelectableRow(
							isSelected: selection.isPseudoNull,
							select: { selection = LevelBorder.ID(rawID: .stupidNullID) }
						) {
							HStack(spacing: 12) {
								Image(systemName: "wand.and.stars")
									.font(.title3)
									.foregroundStyle(Color.accentColor)
									.frame(width: 44, height: 44)
									.background(
										Color.tertiaryGroupedBackground,
										in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
									)
								
								VStack(alignment: .leading, spacing: 2) {
									Text("Automatic")
										.font(.body.weight(.medium))
									if let autoBorder = resolvedBorder(for: LevelBorder.ID(rawID: .stupidNullID), sortedBorders: sortedBorders) {
										Text("Matches your account level (\(autoBorder.displayName))")
											.font(.caption)
											.foregroundStyle(.secondary)
									} else {
										Text("Matches your current account level")
											.font(.caption)
											.foregroundStyle(.secondary)
									}
								}
							}
						}
						.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
					}
					
					if sortedBorders.isEmpty {
						Text("Level border assets are still loading. Pull down in Assets Settings to refresh if needed.")
							.font(.subheadline)
							.foregroundStyle(.secondary)
							.frame(maxWidth: .infinity, alignment: .leading)
							.padding(16)
							.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
					} else {
						VStack(alignment: .leading, spacing: 8) {
							ReconSectionHeader("Unlocked Borders", systemImage: "checkmark.shield.fill") {
								Text("\(unlockedBorders.count)")
									.font(.caption.weight(.bold).monospacedDigit())
									.foregroundStyle(.secondary)
							}
							
							LazyVStack(spacing: 0) {
								ForEach(Array(unlockedBorders.enumerated()), id: \.element.id) { index, border in
									if index > 0 {
										SettingsRowDivider(leadingInset: 70)
									}
									SelectableRow(selection: $selection, item: border.id) {
										borderRowContent(border, isLocked: false)
									}
								}
							}
							.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
						}
						
						if !lockedBorders.isEmpty {
							VStack(alignment: .leading, spacing: 8) {
								ReconSectionHeader("Locked Borders", systemImage: "lock.fill") {
									Text("\(lockedBorders.count)")
										.font(.caption.weight(.bold).monospacedDigit())
										.foregroundStyle(.secondary)
								}
								
								LazyVStack(spacing: 0) {
									ForEach(Array(lockedBorders.enumerated()), id: \.element.id) { index, border in
										if index > 0 {
											SettingsRowDivider(leadingInset: 70)
										}
										HStack {
											borderRowContent(border, isLocked: true)
											Spacer()
											Image(systemName: "lock.fill")
												.font(.caption)
												.foregroundStyle(.secondary)
										}
										.padding(.horizontal, 14)
										.padding(.vertical, 11)
									}
								}
								.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
							}
						}
					}
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.task(id: assets.version) {
				cachedSortedBorders = assets.levelBorders.values.sorted { $0.startingLevel < $1.startingLevel }
			}
		}
		.navigationTitle("Level Border")
		.navigationBarTitleDisplayMode(.inline)
	}
	
	private func previewHeader(activeBorder: LevelBorderInfo?) -> some View {
		let displayLevel = max(1, accountLevel)
		return HStack(spacing: 16) {
			ZStack(alignment: .bottom) {
				ZStack {
					PlayerCardImage.small(cardID)
						.frame(width: 82, height: 82)
						.clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
					
					if let activeBorder {
						activeBorder.smallPlayerCardAppearance.view(bucket: .icon)
							.frame(width: 90, height: 90)
					}
				}
				
				if let activeBorder {
					ZStack {
						activeBorder.levelNumberAppearance.view(bucket: .icon)
							.frame(width: 68, height: 22)
						Text("\(displayLevel)")
							.font(.caption2.weight(.bold).monospacedDigit())
							.foregroundStyle(.white)
							.shadow(color: .black.opacity(Double(0.85)), radius: 2, y: 1)
					}
					.offset(y: 9)
				}
			}
			.padding(.top, 6)
			.padding(.bottom, 12)
			
			VStack(alignment: .leading, spacing: 6) {
				Group {
					if selection.isPseudoNull {
						Text("Automatic")
					} else if let name = activeBorder?.displayName {
						Text(name)
					} else {
						Text("Custom Border")
					}
				}
				.font(.headline)
				if let activeBorder {
					Group {
						if selection.isPseudoNull {
							Text("Using \(activeBorder.displayName) at Level \(displayLevel)")
						} else {
							Text("Requires Level \(activeBorder.startingLevel)+")
						}
					}
					.font(.subheadline)
					.foregroundStyle(.secondary)
				}
				if accountLevel > 0 {
					Text("Account Level \(accountLevel)")
						.font(.caption2.weight(.semibold).monospacedDigit())
						.foregroundStyle(Color.accentColor)
						.padding(.horizontal, 8)
						.padding(.vertical, 3)
						.background(Color.accentColor.opacity(Double(0.12)), in: Capsule())
				}
			}
		}
	}
	
	private func borderRowContent(_ border: LevelBorderInfo, isLocked: Bool) -> some View {
		HStack(spacing: 12) {
			ZStack(alignment: .bottom) {
				ZStack {
					PlayerCardImage.small(cardID)
						.opacity(Double(0.45))
						.frame(width: 40, height: 40)
						.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
					
					border.smallPlayerCardAppearance.view(bucket: .icon)
						.frame(width: 44, height: 44)
				}
				
				border.levelNumberAppearance.view(bucket: .icon)
					.frame(width: 36, height: 12)
					.offset(y: 4)
			}
			.padding(.top, 2)
			.padding(.bottom, 6)
			.opacity(isLocked ? Double(0.45) : 1)
			
			VStack(alignment: .leading, spacing: 2) {
				Text(border.displayName)
					.font(.body.weight(.medium))
					.foregroundStyle(isLocked ? .secondary : .primary)
				Group {
					if isLocked {
						Text("Unlocks at Level \(border.startingLevel)")
					} else {
						Text("Level \(border.startingLevel)+")
					}
				}
				.font(.caption)
				.foregroundStyle(.secondary)
			}
		}
	}
	
	private func resolvedBorder(for id: LevelBorder.ID, sortedBorders: [LevelBorderInfo]) -> LevelBorderInfo? {
		if id.isPseudoNull {
			let level = max(1, accountLevel)
			return sortedBorders.last(where: { $0.startingLevel <= level }) ?? sortedBorders.first
		}
		return sortedBorders.first(where: { $0.id == id })
	}
}
