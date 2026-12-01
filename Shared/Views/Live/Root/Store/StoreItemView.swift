import SwiftUI
import ValorantAPI

struct StoreItemView<Item: UntypedStoreItem, PriceLabel: View>: View {
	var item: Item
	@Binding var fullscreenImages: AssetImageCollection?
	var usesCardSurface: Bool = true
	
	@ViewBuilder var priceLabel: PriceLabel
	
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		contents()
			.frame(maxWidth: .infinity)
	}
	
	@ViewBuilder
	func contents() -> some View {
		let iconSize: CGFloat = 56
		
		if let skinLevel = item.skinLevel {
			let resolved = assets?.resolveSkin(skinLevel)
			let tier = resolved?.skin.contentTierID.flatMap { assets?.contentTiers[$0] }
			let tierColor = tier?.color?.opaque()
			
			NavigationLink {
				if let resolved {
					SkinDetailsView(skin: resolved.skin)
				}
			} label: {
				VStack(alignment: .leading, spacing: 10) {
					HStack(spacing: 8) {
						if let tier {
							tier.displayIcon.view(bucket: .icon)
								.frame(width: 18, height: 18)
						}
						
						(resolved?.skin).label()
							.font(.subheadline.weight(.bold))
							.foregroundColor(tierColor, adjustedFor: colorScheme)
							.lineLimit(1)
						
						Spacer(minLength: 6)
						
						priceLabel
						
						Image(systemName: "chevron.right")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.tertiary)
					}
					
					(resolved?.skin.chromas.first?.fullRender ?? resolved?.displayIcon)?.view(bucket: .medium)
						.frame(maxWidth: .infinity)
						.frame(height: 64)
				}
				.padding(14)
				.if(usesCardSurface) { view in
					view
						.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: tierColor)
						.overlay {
							if let tierColor {
								RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
									.strokeBorder(tierColor.opacity(colorScheme == .dark ? 0.32 : 0.24), lineWidth: 0.75)
							}
						}
				}
			}
			.buttonStyle(.reconCardPress)
			.disabled(resolved == nil)
		} else if let buddy = item.buddy {
			let info = assets?.resolveBuddy(buddy)
			accessoryCardRow(
				title: { info.label() },
				icon: {
					info?.displayIcon.view(bucket: .icon)
				},
				onTap: {
					fullscreenImages = info.map { [$0.displayIcon] }
				}
			)
		} else if let card = item.card {
			let info = assets?.playerCards[card]
			accessoryCardRow(
				title: { info.label() },
				icon: {
					info?.smallArt.view(bucket: .icon)
				},
				onTap: {
					fullscreenImages = info.map { [$0.largeArt, $0.wideArt, $0.smallArt] }
				}
			)
		} else if let title = item.title {
			HStack(spacing: 12) {
				Image.bundledAsset("Player Title", renderingMode: .template)
					.resizable()
					.scaledToFit()
					.foregroundStyle(.secondary)
					.frame(width: iconSize * 0.65, height: iconSize * 0.65)
					.frame(width: iconSize, height: iconSize)
					.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
				
				PlayerTitleLabel(titleID: title)
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.primary)
					.lineLimit(2)
				
				Spacer(minLength: 6)
				
				priceLabel
			}
			.padding(12)
			.if(usesCardSurface) {
				$0.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
			}
		} else if let spray = item.spray {
			let info = assets?.sprays[spray]
			accessoryCardRow(
				title: { info.label() },
				icon: {
					info?.bestIcon.view(bucket: .icon)
				},
				onTap: {
					fullscreenImages = info.map { [$0.fullIcon, $0.displayIcon] }
				}
			)
		} else if let totem = item.totem {
			let info = assets?.flex[totem]
			accessoryCardRow(
				title: { info.label() },
				icon: {
					info?.displayIcon?.view(bucket: .icon)
				},
				onTap: {
					fullscreenImages = info?.displayIcon.map { AssetImageCollection(images: [$0]) }
				}
			)
		} else {
			Text("Unknown item of type \(item.itemTypeID.description)", comment: "Store Bundle Details: should never show, but if Riot adds a new kind of item to a bundle, this would show")
				.foregroundStyle(.secondary)
				.multilineTextAlignment(.center)
				.padding(14)
				.if(usesCardSurface) {
					$0.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
				}
		}
	}
	
	private func accessoryCardRow<TitleView: View, IconView: View>(
		@ViewBuilder title: () -> TitleView,
		@ViewBuilder icon: () -> IconView,
		onTap: @escaping () -> Void
	) -> some View {
		Button(action: onTap) {
			HStack(spacing: 12) {
				icon()
					.frame(width: 56, height: 56)
					.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
					.clipShape(RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
				
				title()
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.primary)
					.multilineTextAlignment(.leading)
					.lineLimit(2)
				
				Spacer(minLength: 6)
				
				priceLabel
				
				Image(systemName: "arrow.up.left.and.arrow.down.right")
					.font(.caption2.weight(.semibold))
					.foregroundStyle(.tertiary)
			}
			.padding(12)
			.if(usesCardSurface) {
				$0.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
			}
			.contentShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
		}
		.buttonStyle(.reconCardPress)
	}
}

extension PlayerCardInfo? {
	func label() -> some View {
		UnwrappingView(
			value: self?.displayName,
			placeholder: Text("Unknown Card", comment: "placeholder")
		)
	}
}

extension SprayInfo? {
	func label() -> some View {
		UnwrappingView(
			value: self?.displayName,
			placeholder: Text("Unknown Spray", comment: "placeholder")
		)
	}
}
