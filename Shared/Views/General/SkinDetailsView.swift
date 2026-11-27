import SwiftUI
import AVKit
import ValorantAPI

struct SkinDetailsView: View {
	var skin: WeaponSkin
	var inventory: Inventory? = nil
	
	@EnvironmentObject private var accountManager: AccountManager
	@EnvironmentObject private var favoritesManager: FavoritesManager
	@EnvironmentObject private var wishlistManager: WishlistManager
	@Environment(\.valorantLoad) private var load
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@State var videoPlayer: AVPlayer?
	@State private var selectedChromaIndex = 0
	
	private var activeAccountID: User.ID? {
		accountManager.activeAccount?.id
	}
	
	private var effectiveInventory: Inventory? {
		inventory ?? favoritesManager.inventory(for: activeAccountID)
	}
	
	private var currentChroma: WeaponSkin.Chroma? {
		skin.chromas.elementIfValid(at: selectedChromaIndex) ?? skin.chromas.first
	}
	
	private var isOwned: Bool {
		guard !skin.themeID.isFree, activeAccountID != nil else { return false }
		guard let effectiveInventory else { return false }
		return skin.levels.contains { effectiveInventory.owns($0.id) }
	}
	
	private var isCurrentChromaOwned: Bool {
		guard isOwned else { return false }
		guard let currentChroma else { return true }
		if currentChroma.id == skin.chromas.first?.id { return true }
		return effectiveInventory?.owns(currentChroma.id) == true
	}
	
	private var isFavorited: Bool {
		if let currentChroma {
			return favoritesManager.isChromaFavorited(currentChroma.id, for: activeAccountID)
		}
		return favoritesManager.isSkinFavorited(skin, for: activeAccountID)
	}
	
	private var isFavoriteLoading: Bool {
		if let currentChroma {
			return favoritesManager.isLoading(currentChroma.id.rawID)
		}
		return favoritesManager.isLoading(skin: skin)
	}
	
	private var isWishlisted: Bool {
		wishlistManager.contains(skin.id)
	}
	
	var body: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 20) {
				colorVariantsSection
				
				if !skin.levels.isEmpty {
					skinLevelsSection
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground)
		.navigationTitle(skin.displayName)
		.navigationBarTitleDisplayMode(.inline)
		.fullScreenVideoPlayer(player: $videoPlayer)
		.toolbar {
			if !skin.themeID.isFree {
				ToolbarItemGroup(placement: .navigationBarTrailing) {
					if isOwned {
						LoadoutActionCircleButton(
							icon: isFavorited ? "star.fill" : "star",
							isActive: isFavorited,
							activeColor: .accentColor,
							isLoading: isFavoriteLoading,
							isDisabled: activeAccountID == nil || !isCurrentChromaOwned
						) {
							Task {
								await load { client in
									try await favoritesManager.toggleSkinFavorite(skin, chroma: currentChroma, using: client)
								}
							}
						}
					}
					
					LoadoutActionCircleButton(
						icon: isWishlisted ? "heart.fill" : "heart",
						isActive: isWishlisted,
						activeColor: .accentColor
					) {
						wishlistManager.toggle(skin.id)
					}
				}
			}
		}
		.valorantLoadTask(id: activeAccountID) { client in
			if let inventory {
				favoritesManager.cacheInventory(inventory, for: client.userID)
				await favoritesManager.refreshIfNeeded(using: client)
			} else {
				async let favsTask: Void = favoritesManager.refreshIfNeeded(using: client)
				async let invTask: Void = favoritesManager.refreshInventoryIfNeeded(using: client)
				_ = await (favsTask, invTask)
			}
		}
	}
	
	@ViewBuilder
	private var colorVariantsSection: some View {
		let chromas = skin.chromas
		let currentChroma = chromas.elementIfValid(at: selectedChromaIndex) ?? chromas.first
		let tier = skin.contentTierID.flatMap { assets?.contentTiers[$0] }
		let tierColor = tier?.color?.opaque()
		
		VStack(alignment: .leading, spacing: 8) {
			Text("Color Variants", comment: "Skin Details: section")
				.font(.subheadline.weight(.semibold))
				.foregroundStyle(.secondary)
				.padding(.horizontal, 6)
			
			VStack(spacing: 12) {
				ZStack {
					if let tierColor {
						RadialGradient(
							colors: [tierColor.opacity(0.18), .clear],
							center: .center,
							startRadius: 8,
							endRadius: 160
						)
					}
					
					Group {
						if let currentChroma {
							currentChroma.fullRender.view(preferFullResolution: true)
						} else {
							(skin.displayIcon ?? skin.levels.first?.displayIcon)?.view(preferFullResolution: true)
						}
					}
					.frame(maxHeight: 145)
					.frame(maxWidth: .infinity)
					.padding(.horizontal, 16)
					.padding(.top, tier != nil ? 30 : 20)
					.padding(.bottom, chromas.count > 1 ? 8 : 20)
				}
				.overlay(alignment: .topLeading) {
					if let tier {
						HStack(spacing: 6) {
							tier.displayIcon.view(bucket: .icon)
								.frame(width: 16, height: 16)
							Text(tier.name)
								.font(.caption.weight(.semibold))
								.foregroundColor(tierColor, adjustedFor: colorScheme)
						}
						.padding(.horizontal, 10)
						.padding(.vertical, 5)
						.background(
							(tierColor ?? Color.secondary).opacity(0.14),
							in: Capsule()
						)
						.padding(12)
					}
				}
				.overlay(alignment: .bottomTrailing) {
					if let url = currentChroma?.streamedVideo {
						videoButton(for: url)
							.padding(8)
					}
				}
				
				if chromas.count > 1 {
					VStack(spacing: 8) {
						if let currentChroma {
							Text(cleanedChromaName(currentChroma.displayName))
								.font(.caption.weight(.medium))
								.foregroundStyle(.secondary)
								.lineLimit(1)
						}
						
						HStack(spacing: 6) {
							ForEach(Array(chromas.enumerated()), id: \.element.id) { index, chroma in
								let isSelected = index == selectedChromaIndex
								Button {
									withAnimation(.easeInOut(duration: 0.15)) {
										selectedChromaIndex = index
									}
								} label: {
									chroma.swatch.view(bucket: .icon)
										.frame(width: 28, height: 28)
										.padding(4)
										.background(
											RoundedRectangle(cornerRadius: 8, style: .continuous)
												.fill(Color.tertiaryGroupedBackground)
										)
										.overlay {
											if isSelected {
												RoundedRectangle(cornerRadius: 8, style: .continuous)
													.strokeBorder(Color.accentColor, lineWidth: 2)
											}
										}
										.frame(minWidth: 44, minHeight: 44)
										.contentShape(Rectangle())
								}
								.buttonStyle(.plain)
								.accessibilityLabel(cleanedChromaName(chroma.displayName))
							}
						}
					}
					.padding(.bottom, 12)
				}
			}
			.frame(maxWidth: .infinity)
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
			.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
	
	private func cleanedChromaName(_ rawName: String) -> String {
		if let start = rawName.lastIndex(of: "("),
		   let end = rawName.lastIndex(of: ")"),
		   start < end {
			let inner = rawName[rawName.index(after: start)..<end].trimmingCharacters(in: .whitespacesAndNewlines)
			if !inner.isEmpty { return inner }
		}
		return rawName
	}
	
	private var skinLevelsSection: some View {
		VStack(alignment: .leading, spacing: 8) {
			Text("Skin Levels", comment: "Skin Details: section")
				.font(.subheadline.weight(.semibold))
				.foregroundStyle(.secondary)
				.padding(.horizontal, 6)
			
			VStack(spacing: 0) {
				ForEach(Array(skin.levels.enumerated()), id: \.element.id) { index, level in
					HStack(spacing: 12) {
						Text(String(localized: "Skin Level %lld", defaultValue: "Level \(index + 1)", comment: "Skin Details: level name"))
							.font(.body.monospacedDigit())
							.foregroundStyle(.primary)
						
						Spacer()
						
						if let item = level.levelItem {
							item.description
								.font(.subheadline)
								.foregroundStyle(.secondary)
						}
						
						if let url = level.streamedVideo {
							videoButton(for: url)
						}
					}
					.padding(.horizontal, 16)
					.padding(.vertical, 12)
					
					if index < skin.levels.count - 1 {
						Divider()
							.opacity(0.25)
							.padding(.leading, 16)
					}
				}
			}
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
			.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
	
	private func videoButton(for url: URL) -> some View {
		Button {
			videoPlayer = .init(url: url, autoplay: true)
		} label: {
			Image(systemName: "play.circle.fill")
				.font(.title3)
				.foregroundStyle(Color.accentColor)
				.frame(width: 44, height: 44)
				.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
		.accessibilityLabel("Play video preview")
	}
}

#if DEBUG
struct SkinDetailsView_Previews: PreviewProvider, PreviewProviderWithAssets {
	static func previews(assets: AssetCollection) -> some View {
		SkinDetailsView(skin: assets.weapons[.phantom]!.skins[1])
			.withToolbar()
			.environmentObject(AccountManager.mocked)
			.environmentObject(FavoritesManager())
			.environmentObject(WishlistManager())
	}
}
#endif
