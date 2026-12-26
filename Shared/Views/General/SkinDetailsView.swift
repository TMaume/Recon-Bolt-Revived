import ReconBoltWidgetCore
import SwiftUI
import AVKit
import ValorantAPI

struct SkinDetailsView: View {
	var skin: WeaponSkin
	var inventory: Inventory? = nil
	var offerPriceVP: Int? = nil
	var walletVP: Int? = nil
	
	@EnvironmentObject private var accountManager: AccountManager
	@EnvironmentObject private var favoritesManager: FavoritesManager
	@EnvironmentObject private var wishlistManager: WishlistManager
	@Environment(\.valorantLoad) private var load
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@State var videoPlayer: AVPlayer?
	@State private var selectedChromaIndex = 0
	@State private var lightboxImages: AssetImageCollection?
	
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
				
				walletBudgetNote
				
				if !skin.levels.isEmpty {
					skinLevelsSection
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle(skin.displayName)
		.navigationBarTitleDisplayMode(.inline)
		.fullScreenVideoPlayer(player: $videoPlayer)
		.lightbox(for: $lightboxImages)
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
	private var walletBudgetNote: some View {
		if let offerPriceVP, let walletVP, !isOwned {
			let missing = max(0, offerPriceVP - walletVP)
			HStack(spacing: 8) {
				Image(systemName: missing == 0 ? "checkmark.circle.fill" : "wallet.pass")
					.font(.caption.weight(.semibold))
					.foregroundStyle(missing == 0 ? Color.valorantPositive : .secondary)
				if missing == 0 {
					Text("Wallet: \(walletVP.formatted()) VP · Covered by your balance")
						.font(.caption)
						.foregroundStyle(.secondary)
				} else {
					Text("Wallet: \(walletVP.formatted()) VP · \(missing.formatted()) VP needed")
						.font(.caption)
						.foregroundStyle(.secondary)
				}
				Spacer()
			}
			.padding(.horizontal, 12)
			.padding(.vertical, 9)
			.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme)
		}
	}
	
	@ViewBuilder
	private var colorVariantsSection: some View {
		let chromas = skin.chromas
		let currentChroma = chromas.elementIfValid(at: selectedChromaIndex) ?? chromas.first
		let tier = skin.contentTierID.flatMap { assets?.contentTiers[$0] }
		let tierColor = tier?.color?.opaque()
		
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("Color Variants", systemImage: "paintpalette.fill", tint: tierColor ?? .accentColor)
			
			VStack(spacing: 12) {
				ZStack {
					if let tierColor {
						RadialGradient(
							colors: [tierColor.opacity(Double(0.18)), .clear],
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
					.frame(maxHeight: 196)
					.frame(maxWidth: .infinity)
					.padding(.horizontal, 16)
					.padding(.top, tier != nil ? 36 : 22)
					.padding(.bottom, chromas.count > 1 ? 8 : 22)
				}
				.contentShape(Rectangle())
				.onTapGesture {
					openShowcaseLightbox(chromas: chromas, activeChroma: currentChroma)
				}
				.accessibilityAddTraits(.isButton)
				.accessibilityHint("Tap to inspect full screen")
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
							(tierColor ?? Color.secondary).opacity(Double(0.14)),
							in: Capsule()
						)
						.padding(12)
					}
				}
				.overlay(alignment: .topTrailing) {
					Image(systemName: "arrow.up.left.and.arrow.down.right")
						.font(.caption2.weight(.bold))
						.foregroundStyle(Color.secondary)
						.padding(7)
						.background(Color.tertiaryGroupedBackground.opacity(Double(0.9)), in: Circle())
						.padding(12)
						.allowsHitTesting(false)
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
						
						chromaSwatchesRow(chromas: chromas)
					}
					.padding(.bottom, 12)
				}
			}
			.frame(maxWidth: .infinity)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: tierColor)
			.overlay {
				if let tierColor {
					RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
						.strokeBorder(tierColor.opacity(colorScheme == .dark ? Double(0.30) : Double(0.22)), lineWidth: 0.75)
				}
			}
		}
	}
	
	private func openShowcaseLightbox(chromas: [WeaponSkin.Chroma], activeChroma: WeaponSkin.Chroma?) {
		if let activeChroma {
			let ordered = [activeChroma.fullRender] + chromas
				.filter { $0.id != activeChroma.id }
				.map(\.fullRender)
			lightboxImages = AssetImageCollection(images: ordered)
		} else if let fallback = skin.displayIcon ?? skin.levels.first?.displayIcon {
			lightboxImages = AssetImageCollection(images: [fallback])
		}
	}
	
	@ViewBuilder
	private func chromaSwatchesRow(chromas: [WeaponSkin.Chroma]) -> some View {
		let rowContent = HStack(spacing: 8) {
			ForEach(Array(chromas.enumerated()), id: \.element.id) { index, chroma in
				let isSelected = index == selectedChromaIndex
				let isChromaOwned = index == 0 || (effectiveInventory?.owns(chroma.id) == true)
				Button {
					withAnimation(.easeInOut(duration: Double(0.15))) {
						selectedChromaIndex = index
					}
				} label: {
					chroma.swatch.view(bucket: .icon)
						.frame(width: 32, height: 32)
						.padding(4)
						.background(
							RoundedRectangle(cornerRadius: 8, style: .continuous)
								.fill(Color.tertiaryGroupedBackground)
						)
						.overlay {
							if isSelected {
								RoundedRectangle(cornerRadius: 8, style: .continuous)
									.strokeBorder(.tint, lineWidth: 2)
							}
						}
						.overlay(alignment: .bottomTrailing) {
							if isOwned && !isChromaOwned {
								Image(systemName: "lock.fill")
									.font(.system(size: 8, weight: .bold))
									.foregroundStyle(.white)
									.padding(3)
									.background(Color.black.opacity(Double(0.72)), in: Circle())
									.offset(x: 2, y: 2)
							}
						}
						.frame(minWidth: 44, minHeight: 44)
						.contentShape(Rectangle())
				}
				.buttonStyle(.reconCardPress)
				.accessibilityLabel(cleanedChromaName(chroma.displayName))
			}
		}
		.padding(.horizontal, 12)
		
		if chromas.count > 4 {
			ScrollView(.horizontal, showsIndicators: false) {
				rowContent
			}
		} else {
			rowContent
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
			ReconSectionHeader("Skin Levels", systemImage: "sparkles")
			
			VStack(spacing: 0) {
				ForEach(Array(skin.levels.enumerated()), id: \.element.id) { index, level in
					let levelOwned = isOwned && (effectiveInventory?.owns(level.id) == true)
					let rowContent = HStack(spacing: 12) {
						Text("\(index + 1)")
							.font(.caption.weight(.bold).monospacedDigit())
							.foregroundStyle(levelOwned ? Color.white : Color.primary)
							.frame(width: 24, height: 24)
							.background {
								if levelOwned {
									RoundedRectangle(cornerRadius: 7, style: .continuous).fill(.tint)
								} else {
									RoundedRectangle(cornerRadius: 7, style: .continuous).fill(.tint).opacity(Double(0.14))
								}
							}
						
						Text(String(localized: "Skin Level %lld", defaultValue: "Level \(index + 1)", comment: "Skin Details: level name"))
							.font(.body.weight(.medium).monospacedDigit())
							.foregroundStyle(.primary)
						
						Spacer()
						
						if let item = level.levelItem {
							item.description
								.font(.subheadline)
								.foregroundStyle(.secondary)
						}
						
						if level.streamedVideo != nil {
							Image(systemName: "play.circle.fill")
								.font(.title3)
								.foregroundStyle(.tint)
								.frame(width: 32, height: 32)
						}
					}
					.padding(.horizontal, 16)
					.padding(.vertical, 12)
					.contentShape(Rectangle())
					
					if let url = level.streamedVideo {
						Button {
							videoPlayer = .init(url: url, autoplay: true)
						} label: {
							rowContent
						}
						.buttonStyle(.reconCardPress)
						.accessibilityHint("Play video preview")
					} else {
						rowContent
					}
					
					if index < skin.levels.count - 1 {
						Divider()
							.opacity(Double(0.25))
							.padding(.leading, 52)
					}
				}
			}
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
	
	private func videoButton(for url: URL) -> some View {
		Button {
			videoPlayer = .init(url: url, autoplay: true)
		} label: {
			Image(systemName: "play.circle.fill")
				.font(.title3)
				.foregroundStyle(.tint)
				.frame(width: 44, height: 44)
				.contentShape(Rectangle())
		}
		.buttonStyle(.reconCardPress)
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
