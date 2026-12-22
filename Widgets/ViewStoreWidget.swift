import SwiftUI
import WidgetKit
import Intents
import ValorantAPI
import HandyOperators
import ReconBoltWidgetCore

struct ViewStoreWidget: Widget {
	var body: some WidgetConfiguration {
		IntentConfiguration(
			kind: WidgetKind.viewStore.rawValue,
			intent: ViewStoreIntent.self,
			provider: StoreEntryProvider()
		) { entry in
			StoreEntryView(entry: entry)
				.reloadingOnTap(.viewStore)
		}
		.reconWidgetConfiguration()
		.supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryCircular, .accessoryRectangular, .accessoryInline])
		.configurationDisplayName(Text("Store", comment: "Store Widget: title"))
		.description(Text("Check your current Valorant storefront and wishlist hits.", comment: "Store Widget: description"))
	}
}

struct StoreEntryView: TimelineEntryView {
	var entry: StoreEntryProvider.Entry
	
	@Environment(\.widgetFamily) private var widgetFamily
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.widgetRenderingMode) private var renderingMode
	
	private var showRefreshTime: Bool { entry.configuration.showRefreshTime != 0 }
	private var showWishlistBadges: Bool { entry.configuration.showWishlistBadges != 0 }
	
	func ambientColor(for value: StorefrontInfo) -> Color? {
		if showWishlistBadges && value.totalWishlistHits > 0 {
			return .valorantGold
		}
		return nil
	}
	
	@ViewBuilder
	func contents(for info: StorefrontInfo) -> some View {
		switch widgetFamily {
		case .accessoryCircular:
			accessoryCircularContent(for: info)
		case .accessoryInline:
			accessoryInlineContent(for: info)
		case .accessoryRectangular:
			accessoryRectangularContent(for: info)
		default:
			VStack(spacing: widgetFamily == .systemSmall ? 6 : 8) {
				headerBar(for: info)
				
				switch widgetFamily {
				case .systemSmall:
					smallContent(for: info)
				case .systemMedium:
					mediumGrid(for: info)
				default:
					largeList(for: info)
				}
			}
			.padding(widgetFamily == .systemSmall ? WidgetLayout.outerPaddingSmall : WidgetLayout.outerPadding)
		}
	}
	
	private func headerBar(for info: StorefrontInfo) -> some View {
		WidgetHeaderBar(
			icon: "bag.fill",
			title: widgetFamily == .systemSmall ? "Shop" : "Daily Shop"
		) {
			HStack(spacing: 4) {
				if showWishlistBadges && info.totalWishlistHits > 0 {
					WidgetBadgePill(
						text: widgetFamily == .systemSmall ? "\(info.totalWishlistHits)" : "\(info.totalWishlistHits) HIT",
						icon: "heart.fill",
						color: .valorantGold
					)
				}
				
				if showRefreshTime {
					refreshPill(for: info)
				}
				
				if widgetFamily != .systemSmall {
					WidgetRefreshButton(
						kind: .viewStore,
						accountScope: info.accountID?.rawID.description ?? ""
					)
				}
			}
		}
	}
	
	private func refreshPill(for info: StorefrontInfo) -> some View {
		let isExpired = info.isStale || info.nextRefresh <= .now
		let isAccented = renderingMode == .accented
		return HStack(spacing: 3) {
			Image(systemName: "clock")
				.font(.system(size: 8.5, weight: .bold))
			if isExpired {
				Text("Outdated")
					.font(.system(size: 9.5, weight: .bold))
					.lineLimit(1)
			} else {
				Text(info.nextRefresh, format: .dateTime.hour().minute())
					.font(.system(size: 9.5, weight: .bold, design: .rounded))
					.monospacedDigit()
					.lineLimit(1)
			}
		}
		.foregroundStyle(isExpired && !isAccented ? Color.valorantRed : Color.secondary)
		.reconAccentable(isAccented && isExpired)
		.padding(.horizontal, 6)
		.padding(.vertical, 2.5)
		.background(
			isAccented
				? Color.white.opacity(Double(0.12))
				: (isExpired ? Color.valorantRed.opacity(Double(0.14)) : Color.tertiaryGroupedBackground),
			in: Capsule()
		)
		.fixedSize(horizontal: true, vertical: false)
	}
	
	@ViewBuilder
	private func smallContent(for info: StorefrontInfo) -> some View {
		if entry.configuration.displayMode == .iconOnly {
			let columns = [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)]
			LazyVGrid(columns: columns, spacing: 6) {
				ForEach(Array(info.skins.prefix(4).enumerated()), id: \.offset) { _, skin in
					let tierTint = skin.tierColor?.opaque()
					let isHit = showWishlistBadges && skin.isWishlisted
					WidgetInnerCard(
						radius: WidgetLayout.compactRadius,
						ambientTint: isHit ? .valorantGold : tierTint,
						borderTint: isHit ? Color.valorantGold.opacity(Double(0.75)) : nil,
						borderWidth: isHit ? 1.2 : 0.75
					) {
						ZStack(alignment: .topTrailing) {
							Group {
								if let icon = skin.icon {
									icon
										.resizable()
										.widgetFullColorInAccented()
										.aspectRatio(contentMode: .fit)
								} else {
									Color.clear
								}
							}
							.frame(maxWidth: .infinity, maxHeight: .infinity)
							.padding(5)
							
							if isHit {
								Image(systemName: "heart.fill")
									.font(.system(size: 8.5, weight: .bold))
									.foregroundStyle(Color.valorantGold)
									.reconAccentable()
									.padding(4)
							}
						}
					}
					.frame(maxWidth: .infinity, maxHeight: .infinity)
				}
			}
		} else {
			VStack(spacing: 4.5) {
				ForEach(Array(info.skins.prefix(4).enumerated()), id: \.offset) { _, skin in
					let tierTint = skin.tierColor?.opaque() ?? widgetAccent
					let isHit = showWishlistBadges && skin.isWishlisted
					WidgetInnerCard(
						radius: WidgetLayout.compactRadius,
						ambientTint: isHit ? .valorantGold : tierTint,
						borderTint: isHit ? Color.valorantGold.opacity(Double(0.70)) : nil,
						borderWidth: isHit ? 1.1 : 0.75
					) {
						HStack(spacing: 6) {
							WidgetFullColorSwatch(color: isHit ? Color.valorantGold : tierTint)
								.frame(width: 3)
								.clipShape(Capsule())
								.padding(.vertical, 4)
							
							Text(skin.name)
								.font(.system(size: 10.5, weight: .semibold))
								.foregroundStyle(.primary)
								.lineLimit(1)
								.minimumScaleFactor(0.65)
								.allowsTightening(true)
								.frame(maxWidth: .infinity, alignment: .leading)
							
							if isHit {
								Image(systemName: "heart.fill")
									.font(.system(size: 9, weight: .bold))
									.foregroundStyle(Color.valorantGold)
									.reconAccentable()
							} else if let tierIcon = skin.tierIcon {
								tierIcon
									.resizable()
									.widgetFullColorInAccented()
									.aspectRatio(contentMode: .fit)
									.frame(width: 11, height: 11)
							}
						}
						.padding(.horizontal, 7)
						.frame(maxWidth: .infinity, maxHeight: .infinity)
					}
				}
			}
		}
	}
	
	private func mediumGrid(for info: StorefrontInfo) -> some View {
		let skins = Array(info.skins.prefix(4))
		return VStack(spacing: 6) {
			HStack(spacing: 6) {
				ForEach(0..<min(2, skins.count), id: \.self) { idx in
					mediumSkinTile(skins[idx], accountID: info.accountID)
						.frame(maxWidth: .infinity, maxHeight: .infinity)
				}
			}
			.frame(maxWidth: .infinity, maxHeight: .infinity)
			
			if skins.count > 2 {
				HStack(spacing: 6) {
					ForEach(2..<min(4, skins.count), id: \.self) { idx in
						mediumSkinTile(skins[idx], accountID: info.accountID)
							.frame(maxWidth: .infinity, maxHeight: .infinity)
					}
				}
				.frame(maxWidth: .infinity, maxHeight: .infinity)
			}
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}
	
	private func mediumSkinTile(_ skin: StorefrontInfo.Skin, accountID: User.ID?) -> some View {
		let tierTint = skin.tierColor?.opaque()
		let isHit = showWishlistBadges && skin.isWishlisted
		let showIcon = entry.configuration.shouldShowIcon
		let showLabel = entry.configuration.shouldShowLabel
		
		return WidgetInnerCard(
			radius: WidgetLayout.compactRadius,
			ambientTint: isHit ? .valorantGold : tierTint,
			borderTint: isHit ? Color.valorantGold.opacity(Double(0.75)) : nil,
			borderWidth: isHit ? 1.25 : 0.75
		) {
			ZStack(alignment: .topTrailing) {
				VStack(spacing: 2) {
					if showIcon {
						Group {
							if let icon = skin.icon {
								icon
									.resizable()
									.widgetFullColorInAccented()
									.aspectRatio(contentMode: .fit)
							} else {
								Spacer(minLength: 0)
							}
						}
						.frame(maxWidth: .infinity, maxHeight: .infinity)
						.padding(.horizontal, 4)
						.padding(.top, 2)
					}
					
					if showLabel {
						Text(skin.name)
							.font(.system(size: showIcon ? 10 : 11.5, weight: .semibold))
							.foregroundColor(renderingMode == .accented ? nil : tierTint, adjustedFor: colorScheme)
							.lineLimit(showIcon ? 1 : 2)
							.minimumScaleFactor(0.65)
							.allowsTightening(true)
							.multilineTextAlignment(.center)
							.frame(maxWidth: .infinity)
					}
				}
				.padding(.horizontal, 8)
				.padding(.vertical, 5)
				.frame(maxWidth: .infinity, maxHeight: .infinity)
				
				HStack(spacing: 3) {
					if #available(iOS 17.0, *), let skinID = skin.skinID {
						Button(intent: ToggleStoreWishlistIntent(
							skinID: skinID.description,
							accountID: accountID?.rawID.description ?? ""
						)) {
							Image(systemName: isHit ? "heart.fill" : "heart")
								.font(.system(size: 9, weight: .bold))
								.foregroundStyle(isHit ? Color.valorantGold : Color.secondary.opacity(Double(0.65)))
								.reconAccentable()
								.padding(3.5)
								.background(
									isHit
										? (renderingMode == .accented ? Color.white.opacity(Double(0.14)) : Color.valorantGold.opacity(Double(0.18)))
										: Color.primary.opacity(Double(0.06)),
									in: Circle()
								)
						}
						.buttonStyle(.plain)
					} else if isHit {
						Image(systemName: "heart.fill")
							.font(.system(size: 9, weight: .bold))
							.foregroundStyle(Color.valorantGold)
							.reconAccentable()
							.padding(3.5)
							.background((renderingMode == .accented ? Color.white.opacity(Double(0.14)) : Color.valorantGold.opacity(Double(0.18))), in: Circle())
					} else if let tierIcon = skin.tierIcon {
						tierIcon
							.resizable()
							.widgetFullColorInAccented()
							.aspectRatio(contentMode: .fit)
							.frame(width: 12, height: 12)
							.opacity(Double(0.92))
					}
				}
				.padding(5)
			}
		}
	}
	
	private func largeList(for info: StorefrontInfo) -> some View {
		VStack(spacing: 6) {
			ForEach(Array(info.skins.prefix(4).enumerated()), id: \.offset) { _, skin in
				largeSkinRow(skin, accountID: info.accountID)
					.frame(maxWidth: .infinity, maxHeight: .infinity)
			}
			
			if showWishlistBadges && (info.nightMarketWishlistCount > 0 || info.accessoryWishlistCount > 0) {
				bonusWishlistStrip(
					nightMarket: info.nightMarketWishlistCount,
					accessories: info.accessoryWishlistCount
				)
			}
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
	}
	
	private func largeSkinRow(_ skin: StorefrontInfo.Skin, accountID: User.ID?) -> some View {
		let tierTint = skin.tierColor?.opaque()
		let isHit = showWishlistBadges && skin.isWishlisted
		let showIcon = entry.configuration.shouldShowIcon
		let showLabel = entry.configuration.shouldShowLabel
		
		return WidgetInnerCard(
			radius: WidgetLayout.compactRadius,
			ambientTint: isHit ? .valorantGold : tierTint,
			borderTint: isHit ? Color.valorantGold.opacity(Double(0.75)) : nil,
			borderWidth: isHit ? 1.25 : 0.75
		) {
			HStack(spacing: 10) {
				WidgetFullColorSwatch(color: isHit ? Color.valorantGold : (tierTint ?? widgetAccent))
					.frame(width: 3.5)
					.clipShape(Capsule())
					.padding(.vertical, 8)
				
				if showIcon {
					Group {
						if let icon = skin.icon {
							icon
								.resizable()
								.widgetFullColorInAccented()
								.aspectRatio(contentMode: .fit)
						} else {
							Color.clear
						}
					}
					.frame(width: 96, height: 42)
				}
				
				VStack(alignment: .leading, spacing: 3) {
					if showLabel {
						Text(skin.name)
							.font(.caption.weight(.bold))
							.foregroundColor(renderingMode == .accented ? nil : tierTint, adjustedFor: colorScheme)
							.lineLimit(2)
							.minimumScaleFactor(0.75)
							.allowsTightening(true)
					}
					
					HStack(spacing: 5) {
						if let price = skin.priceVP {
							Text("\(price.formatted()) VP")
								.font(.system(size: 10, weight: .bold, design: .rounded))
								.monospacedDigit()
								.foregroundStyle(.secondary)
						}
						
						if isHit {
							WidgetBadgePill(text: "Wishlist", icon: "heart.fill", color: .valorantGold)
						}
					}
				}
				.frame(maxWidth: .infinity, alignment: .leading)
				
				if #available(iOS 17.0, *), let skinID = skin.skinID {
					Button(intent: ToggleStoreWishlistIntent(
						skinID: skinID.description,
						accountID: accountID?.rawID.description ?? ""
					)) {
						Image(systemName: isHit ? "heart.fill" : "heart")
							.font(.system(size: 13, weight: .bold))
							.foregroundStyle(isHit ? Color.valorantGold : Color.secondary.opacity(Double(0.55)))
							.reconAccentable()
							.padding(5)
							.background(
								isHit
									? (renderingMode == .accented ? Color.white.opacity(Double(0.14)) : Color.valorantGold.opacity(Double(0.16)))
									: Color.primary.opacity(Double(0.06)),
								in: Circle()
							)
					}
					.buttonStyle(.plain)
				} else if let tierIcon = skin.tierIcon {
					tierIcon
						.resizable()
						.widgetFullColorInAccented()
						.aspectRatio(contentMode: .fit)
						.frame(width: 16, height: 16)
				}
			}
			.padding(.horizontal, 10)
			.padding(.vertical, 6)
			.frame(maxWidth: .infinity, maxHeight: .infinity)
		}
	}
	
	private func bonusWishlistStrip(nightMarket: Int, accessories: Int) -> some View {
		WidgetInnerCard(
			radius: WidgetLayout.compactRadius,
			ambientTint: .valorantGold,
			borderTint: Color.valorantGold.opacity(Double(0.55)),
			borderWidth: 1
		) {
			HStack(spacing: 8) {
				Image(systemName: "heart.fill")
					.font(.system(size: 10, weight: .bold))
					.foregroundStyle(Color.valorantGold)
				
				if nightMarket > 0 {
					Text("Night Market: \(nightMarket)")
						.font(.system(size: 10.5, weight: .bold))
						.foregroundStyle(.primary)
				}
				
				if nightMarket > 0 && accessories > 0 {
					Text("•")
						.foregroundStyle(.secondary)
				}
				
				if accessories > 0 {
					Text("Accessories: \(accessories)")
						.font(.system(size: 10.5, weight: .bold))
						.foregroundStyle(.primary)
				}
				
				Spacer(minLength: 0)
			}
			.padding(.horizontal, 10)
			.padding(.vertical, 6)
		}
	}
	
	private func orderedSkinsForAccessory(_ info: StorefrontInfo) -> [StorefrontInfo.Skin] {
		guard showWishlistBadges else { return info.skins }
		return info.skins.sorted { lhs, rhs in
			lhs.isWishlisted && !rhs.isWishlisted
		}
	}
	
	@ViewBuilder
	private func accessoryCircularContent(for info: StorefrontInfo) -> some View {
		let hits = showWishlistBadges ? info.totalWishlistHits : 0
		if hits > 0 {
			ZStack {
				AccessoryWidgetBackground()
				VStack(spacing: 1) {
					Image(systemName: "heart.fill")
						.font(.system(size: 13, weight: .bold))
					Text("\(hits)")
						.font(.system(size: 13, weight: .heavy, design: .rounded).monospacedDigit())
				}
			}
			.widgetLabel {
				Text("\(hits) Wishlist")
			}
		} else {
			let remaining = max(0, info.nextRefresh.timeIntervalSince(.now))
			let totalDay: TimeInterval = 24 * 3_600
			let progress = min(Double(1), max(Double(0), Double(remaining / totalDay)))
			let hours = Int(remaining) / 3_600
			let minutes = (Int(remaining) % 3_600) / 60
			let shortCountdown = remaining <= 0 ? "0m" : (hours > 0 ? "\(hours)h" : "\(max(1, minutes))m")
			
			Gauge(value: progress, in: Double(0)...Double(1)) {
				Image(systemName: "bag.fill")
			} currentValueLabel: {
				Text(shortCountdown)
					.font(.system(size: 11, weight: .bold, design: .rounded).monospacedDigit())
			}
			.gaugeStyle(.accessoryCircular)
			.widgetLabel {
				Text("Shop Reset")
			}
		}
	}
	
	@ViewBuilder
	private func accessoryInlineContent(for info: StorefrontInfo) -> some View {
		if showWishlistBadges && info.totalWishlistHits > 0 {
			Label("\(info.totalWishlistHits) Wishlist Hit in Shop", systemImage: "heart.fill")
		} else if let first = info.skins.first {
			let extra = max(0, info.skins.count - 1)
			let suffix = extra > 0 ? " +\(extra)" : ""
			Label("Shop: \(first.name)\(suffix)", systemImage: "bag.fill")
		} else {
			Label("Daily Shop", systemImage: "bag.fill")
		}
	}
	
	private func accessoryRectangularContent(for info: StorefrontInfo) -> some View {
		let isExpired = info.isStale || info.nextRefresh <= .now
		let ordered = orderedSkinsForAccessory(info)
		let accountScope = info.accountID?.rawID.description ?? ""
		let hasSecondPage = ordered.count > 2
		let page = hasSecondPage ? WidgetInteractiveState.storeAccessoryPage(for: accountScope) : 0
		let startIndex = page * 2
		let displayed = Array(ordered.dropFirst(startIndex).prefix(2))
		let pageLabel = page == 0 ? "1–2" : "3–\(min(4, ordered.count))"
		
		return VStack(alignment: .leading, spacing: 2) {
			HStack(spacing: 4) {
				Image(systemName: "bag.fill")
					.font(.caption2.weight(.bold))
				Text("SHOP")
					.font(.caption2.weight(.heavy))
				if showWishlistBadges && info.totalWishlistHits > 0 {
					Text("♥ \(info.totalWishlistHits)")
						.font(.caption2.weight(.bold).monospacedDigit())
				}
				Spacer(minLength: 2)
				if hasSecondPage, #available(iOS 17.0, *) {
					Button(intent: StepStoreAccessoryPageIntent(accountScope: accountScope)) {
						Text(pageLabel)
							.font(.system(size: 9, weight: .bold, design: .rounded).monospacedDigit())
							.padding(.horizontal, 4)
							.padding(.vertical, 1)
							.background(Color.secondary.opacity(Double(0.22)), in: Capsule())
					}
					.buttonStyle(.plain)
				} else if showRefreshTime {
					if isExpired {
						Text("Outdated")
							.font(.caption2.weight(.semibold))
							.foregroundStyle(.secondary)
							.lineLimit(1)
					} else {
						Text(info.nextRefresh, format: .dateTime.hour().minute())
							.font(.caption2.monospacedDigit())
							.foregroundStyle(.secondary)
							.lineLimit(1)
					}
				}
			}
			
			if displayed.isEmpty {
				Text("No skins available")
					.font(.caption2)
					.foregroundStyle(.secondary)
			} else {
				ForEach(Array(displayed.enumerated()), id: \.offset) { _, skin in
					let prefix = (showWishlistBadges && skin.isWishlisted) ? "♥ " : ""
					Text("\(prefix)\(skin.name)")
						.font(.caption2.weight(skin.isWishlisted ? .bold : .medium))
						.lineLimit(1)
						.minimumScaleFactor(0.75)
						.allowsTightening(true)
				}
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}

extension ViewStoreIntent {
	var shouldShowIcon: Bool {
		displayMode != .textOnly
	}
	
	var shouldShowLabel: Bool {
		displayMode != .iconOnly
	}
}

#if DEBUG
struct ViewStoreWidget_Previews: PreviewProvider {
	static let skins: [StorefrontInfo.Skin] = [
		.init(
			name: "Prime Vandal",
			priceVP: 1775,
			icon: Image(systemName: "scope"),
			tierColor: Color.valorantGold,
			isWishlisted: true
		),
		.init(
			name: "Reaver Phantom",
			priceVP: 1775,
			icon: Image(systemName: "scope"),
			tierColor: Color.valorantRed,
			isWishlisted: false
		),
		.init(
			name: "Kuronami Sheriff",
			priceVP: 2375,
			icon: Image(systemName: "scope"),
			tierColor: Color.valorantBlue,
			isWishlisted: false
		),
		.init(
			name: "Oni Claw",
			priceVP: 3550,
			icon: Image(systemName: "scope"),
			tierColor: Color.valorantGold,
			isWishlisted: true
		),
	]
	
	static var previews: some View {
		let view = StoreEntryView(entry: .mocked(
			value: .init(
				nextRefresh: .init(timeIntervalSinceNow: 12345),
				skins: Self.skins
			)
		))
		
		Group {
			view.previewContext(WidgetPreviewContext(family: .systemSmall))
				.previewDisplayName("Small")
			view.previewContext(WidgetPreviewContext(family: .systemMedium))
				.previewDisplayName("Medium")
			view.previewContext(WidgetPreviewContext(family: .systemLarge))
				.previewDisplayName("Large")
		}
	}
}
#endif
