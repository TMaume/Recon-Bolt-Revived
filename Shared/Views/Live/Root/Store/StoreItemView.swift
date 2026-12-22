import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct StoreItemView<Item: UntypedStoreItem, PriceLabel: View>: View {
	var item: Item
	@Binding var fullscreenImages: AssetImageCollection?
	var usesCardSurface: Bool = true
	var offerPriceVP: Int? = nil
	var walletVP: Int? = nil
	
	@ViewBuilder var priceLabel: PriceLabel
	
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var previewingCard: PlayerCardInfo?
	@State private var inspectingBuddy: BuddyLevel?
	@State private var previewingTitle: PlayerTitleInfo?
	
	var body: some View {
		contents()
			.frame(maxWidth: .infinity)
			.sheet(item: $previewingCard) { card in
				PlayerCardFormatsPreviewSheet(card: card)
			}
			.sheet(item: $inspectingBuddy) { level in
				BuddyInspectorSheet(buddy: level.buddy, level: level)
			}
			.sheet(item: $previewingTitle) { title in
				PlayerTitlePreviewSheet(title: title)
			}
	}
	
	@ViewBuilder
	func contents() -> some View {
		if let skinLevel = item.skinLevel {
			let resolved = assets?.resolveSkin(skinLevel)
			let tier = resolved?.skin.contentTierID.flatMap { assets?.contentTiers[$0] }
			let tierColor = tier?.color?.opaque()
			
			NavigationLink {
				if let resolved {
					SkinDetailsView(skin: resolved.skin, offerPriceVP: offerPriceVP, walletVP: walletVP)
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
									.strokeBorder(tierColor.opacity(colorScheme == .dark ? Double(0.32) : Double(0.24)), lineWidth: 0.75)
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
				trailingIcon: "chevron.right",
				onTap: {
					if let info {
						inspectingBuddy = BuddyLevel(id: buddy, buddy: info)
					}
				}
			)
			.disabled(info == nil)
		} else if let card = item.card {
			let info = assets?.playerCards[card]
			accessoryCardRow(
				title: { info.label() },
				icon: {
					info?.smallArt.view(bucket: .icon)
				},
				trailingIcon: "chevron.right",
				onTap: {
					if let info {
						previewingCard = info
					}
				}
			)
			.disabled(info == nil)
		} else if let title = item.title {
			let info = assets?.playerTitles[title]
			accessoryCardRow(
				title: {
					PlayerTitleLabel(titleID: title)
				},
				icon: {
					Image.bundledAsset("Player Title", renderingMode: .template)
						.resizable()
						.scaledToFit()
						.foregroundStyle(.secondary)
						.padding(10)
				},
				trailingIcon: "chevron.right",
				onTap: {
					if let info {
						previewingTitle = info
					}
				}
			)
			.disabled(info == nil)
		} else if let spray = item.spray {
			let info = assets?.sprays[spray]
			accessoryLinkRow(
				title: { info.label() },
				icon: {
					info?.bestIcon.view(bucket: .icon)
				},
				destination: {
					if let info {
						ExpressionDetailsView(subject: .spray(info))
					}
				}
			)
			.disabled(info == nil)
		} else if let totem = item.totem {
			let info = assets?.flex[totem]
			accessoryLinkRow(
				title: { info.label() },
				icon: {
					info?.displayIcon?.view(bucket: .icon)
				},
				destination: {
					if let info {
						ExpressionDetailsView(subject: .totem(info))
					}
				}
			)
			.disabled(info == nil)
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
		trailingIcon: String = "chevron.right",
		onTap: @escaping () -> Void
	) -> some View {
		Button(action: onTap) {
			accessoryRowContent(title: title, icon: icon, trailingIcon: trailingIcon)
		}
		.buttonStyle(.reconCardPress)
	}
	
	private func accessoryLinkRow<TitleView: View, IconView: View, Destination: View>(
		@ViewBuilder title: () -> TitleView,
		@ViewBuilder icon: () -> IconView,
		@ViewBuilder destination: () -> Destination
	) -> some View {
		NavigationLink(destination: destination) {
			accessoryRowContent(title: title, icon: icon, trailingIcon: "chevron.right")
		}
		.buttonStyle(.reconCardPress)
	}
	
	private func accessoryRowContent<TitleView: View, IconView: View>(
		@ViewBuilder title: () -> TitleView,
		@ViewBuilder icon: () -> IconView,
		trailingIcon: String
	) -> some View {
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
			
			Image(systemName: trailingIcon)
				.font(.caption.weight(.semibold))
				.foregroundStyle(.tertiary)
		}
		.padding(12)
		.if(usesCardSurface) {
			$0.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		}
		.contentShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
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

struct PlayerTitlePreviewSheet: View {
	let title: PlayerTitleInfo
	
	@EnvironmentObject private var accountManager: AccountManager
	@EnvironmentObject private var favoritesManager: FavoritesManager
	@EnvironmentObject private var wishlistManager: WishlistManager
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	
	private var activeAccountID: User.ID? {
		accountManager.activeAccount?.id
	}
	
	private var isOwned: Bool {
		favoritesManager.inventory(for: activeAccountID)?.titles.contains(title.id) ?? false
	}
	
	private var isWishlisted: Bool {
		wishlistManager.contains(kind: .title, itemID: title.id.rawID)
	}
	
	private var resolvedTitleText: String {
		title.titleText ?? title.displayName ?? String(localized: "Title")
	}
	
	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(alignment: .leading, spacing: 18) {
					VStack(spacing: 16) {
						Image.bundledAsset("Player Title", renderingMode: .template)
							.resizable()
							.scaledToFit()
							.foregroundStyle(Color.accentColor)
							.frame(width: 44, height: 44)
							.padding(14)
							.background(Color.accentColor.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
						
						VStack(spacing: 6) {
							Text("IN-GAME TITLE")
								.font(.system(size: 10, weight: .bold))
								.tracking(1.3)
								.foregroundStyle(.secondary)
							
							Text(resolvedTitleText)
								.font(.title2.weight(.bold))
								.foregroundStyle(.primary)
								.multilineTextAlignment(.center)
							
							if let displayName = title.displayName, displayName != resolvedTitleText {
								Text(displayName)
									.font(.caption)
									.foregroundStyle(.secondary)
							}
						}
						
						if activeAccountID != nil {
							Label(
								isOwned ? String(localized: "Owned") : String(localized: "Not Owned"),
								systemImage: isOwned ? "checkmark.circle.fill" : "circle.dashed"
							)
							.font(.caption.weight(.semibold))
							.foregroundStyle(isOwned ? Color.valorantPositive : Color.secondary)
							.padding(.horizontal, 12)
							.padding(.vertical, 6)
							.background(
								(isOwned ? Color.valorantPositive : Color.secondary).opacity(Double(0.14)),
								in: Capsule()
							)
						}
					}
					.frame(maxWidth: .infinity)
					.padding(.vertical, 28)
					.padding(.horizontal, 20)
					.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme, accentTint: .accentColor)
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle(resolvedTitleText)
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button {
						dismiss()
					} label: {
						Image(systemName: "xmark")
							.font(.subheadline.weight(.bold))
							.foregroundStyle(.tint)
					}
				}
				
				ToolbarItemGroup(placement: .navigationBarTrailing) {
					LoadoutActionCircleButton(
						icon: isWishlisted ? "heart.fill" : "heart",
						isActive: isWishlisted,
						activeColor: .accentColor
					) {
						wishlistManager.toggle(kind: .title, itemID: title.id.rawID)
					}
				}
			}
			.valorantLoadTask(id: activeAccountID) { client in
				await favoritesManager.refreshInventoryIfNeeded(using: client)
			}
		}
	}
}
