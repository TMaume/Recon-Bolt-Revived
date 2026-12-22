import SwiftUI
import WidgetKit
import Intents
import ValorantAPI
import ReconBoltWidgetCore

struct ViewWalletWidget: Widget {
	var body: some WidgetConfiguration {
		IntentConfiguration(
			kind: WidgetKind.viewWallet.rawValue,
			intent: ViewWalletIntent.self,
			provider: WalletEntryProvider()
		) { entry in
			WalletEntryView(entry: entry)
				.reloadingOnTap(.viewWallet)
		}
		.reconWidgetConfiguration()
		.supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryCircular, .accessoryInline])
		.configurationDisplayName(Text("Wallet", comment: "Wallet Widget: title"))
		.description(Text("Check your Valorant Points, Radianite Points, and Kingdom Credits cap.", comment: "Wallet Widget: description"))
	}
}

struct WalletEntryView: TimelineEntryView {
	var entry: WalletEntryProvider.Entry
	
	@Environment(\.widgetFamily) private var widgetFamily
	@Environment(\.widgetRenderingMode) private var renderingMode
	
	private var isSmall: Bool { widgetFamily == .systemSmall }
	private var showKCCap: Bool { configuration.showKCCap != 0 }
	
	func ambientColor(for value: WalletWidgetInfo) -> Color? {
		value.snapshot.isNearKCCap ? .valorantGold : nil
	}
	
	@ViewBuilder
	func contents(for info: WalletWidgetInfo) -> some View {
		switch widgetFamily {
		case .accessoryInline:
			accessoryInlineContent(info: info)
		case .accessoryCircular:
			accessoryCircularContent(info: info)
		case .accessoryRectangular:
			accessoryRectangularContent(info: info)
		case .systemSmall:
			smallBody(info: info)
		default:
			mediumBody(info: info)
		}
	}
	
	private func smallBody(info: WalletWidgetInfo) -> some View {
		let s = info.snapshot
		let kcColor: Color = s.isNearKCCap ? .valorantGold : widgetAccent
		return VStack(spacing: 6) {
			WidgetHeaderBar(icon: "creditcard.fill", title: "Wallet") {
				if showKCCap && s.isNearKCCap {
					WidgetBadgePill(text: "KC CAP", color: .valorantGold)
				}
			}
			
			WidgetInnerCard(radius: WidgetLayout.cardRadius, ambientTint: widgetAccent) {
				VStack(spacing: 6) {
					currencyRow(icon: info.vpIcon, fallbackSymbol: "v.circle.fill", label: "VP", value: s.vp.formatted(), tint: .valorantRed)
					currencyRow(icon: info.rpIcon, fallbackSymbol: "r.circle.fill", label: "RP", value: s.rp.formatted(), tint: .valorantBlue)
					
					VStack(alignment: .leading, spacing: 3.5) {
						currencyRow(icon: info.kcIcon, fallbackSymbol: "k.circle.fill", label: "KC", value: s.kc.formatted(), tint: kcColor)
						
						if showKCCap {
							Capsule()
								.fill(Color.primary.opacity(Double(0.10)))
								.frame(height: 5)
								.overlay(alignment: .leading) {
									HorizontalFillCapsuleShape(fraction: s.kcProgress, minWidth: 5)
										.fill(kcColor)
										.reconAccentable()
								}
						}
					}
				}
				.padding(9)
				.frame(maxWidth: .infinity, maxHeight: .infinity)
			}
		}
		.padding(WidgetLayout.outerPaddingSmall)
	}
	
	private func mediumBody(info: WalletWidgetInfo) -> some View {
		let s = info.snapshot
		let kcPct = Int((s.kcProgress * Double(100)).rounded())
		let kcColor: Color = s.isNearKCCap ? .valorantGold : widgetAccent
		
		return VStack(spacing: 8) {
			WidgetHeaderBar(icon: "creditcard.fill", title: "Valorant Wallet") {
				if showKCCap {
					WidgetBadgePill(
						text: "KC \(kcPct)%",
						color: s.isNearKCCap ? .valorantGold : .secondary
					)
				}
			}
			
			HStack(spacing: 7) {
				currencyCard(icon: info.vpIcon, fallbackSymbol: "v.circle.fill", name: "VP", value: s.vp.formatted(), tint: .valorantRed)
				currencyCard(icon: info.rpIcon, fallbackSymbol: "r.circle.fill", name: "Radianite", value: s.rp.formatted(), tint: .valorantBlue)
				currencyCard(icon: info.kcIcon, fallbackSymbol: "k.circle.fill", name: "Kingdom", value: s.kc.formatted(), tint: kcColor)
			}
			.frame(maxWidth: .infinity, maxHeight: .infinity)
			
			if showKCCap {
				WidgetInnerCard(radius: AppRadius.thumb) {
					HStack(spacing: 8) {
						Text("Kingdom Cap")
							.font(.system(size: 9.5, weight: .bold))
							.foregroundStyle(.secondary)
							.lineLimit(1)
						
						Capsule()
							.fill(Color.primary.opacity(Double(0.10)))
							.frame(height: 5.5)
							.overlay(alignment: .leading) {
								HorizontalFillCapsuleShape(fraction: s.kcProgress, minWidth: 5.5)
									.fill(kcColor)
									.reconAccentable()
							}
						
						Text("\(s.kc.formatted()) / \(WidgetSnapshotStore.WalletSnapshot.kingdomCreditsCap.formatted())")
							.font(.system(size: 9.5, weight: .bold, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(s.isNearKCCap ? Color.valorantGold : .primary)
							.fixedSize(horizontal: true, vertical: false)
					}
					.padding(.horizontal, 9)
					.padding(.vertical, 6)
				}
			}
		}
		.padding(WidgetLayout.outerPadding)
	}
	
	private func currencyRow(icon: Image?, fallbackSymbol: String, label: String, value: String, tint: Color) -> some View {
		HStack(spacing: 6) {
			currencyBadgeIcon(icon: icon, fallbackSymbol: fallbackSymbol, tint: tint, size: 15)
			Text(label)
				.font(.system(size: 10.5, weight: .bold))
				.foregroundStyle(.secondary)
			Spacer(minLength: 2)
			Text(value)
				.font(.system(size: 12.5, weight: .heavy, design: .rounded))
				.monospacedDigit()
				.foregroundStyle(.primary)
				.lineLimit(1)
				.minimumScaleFactor(0.75)
		}
	}
	
	private func currencyCard(icon: Image?, fallbackSymbol: String, name: String, value: String, tint: Color) -> some View {
		WidgetInnerCard(radius: WidgetLayout.compactRadius, ambientTint: tint) {
			VStack(alignment: .leading, spacing: 4) {
				HStack(spacing: 5) {
					currencyBadgeIcon(icon: icon, fallbackSymbol: fallbackSymbol, tint: tint, size: 18)
					Text(name)
						.font(.system(size: 10, weight: .bold))
						.foregroundStyle(.secondary)
						.lineLimit(1)
						.minimumScaleFactor(0.75)
				}
				
				Spacer(minLength: 0)
				
				Text(value)
					.font(.system(size: 17, weight: .heavy, design: .rounded))
					.monospacedDigit()
					.foregroundStyle(.primary)
					.lineLimit(1)
					.minimumScaleFactor(0.7)
			}
			.padding(9)
			.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
		}
	}
	
	private func currencyBadgeIcon(icon: Image?, fallbackSymbol: String, tint: Color, size: CGFloat) -> some View {
		Group {
			if let icon {
				icon
					.resizable()
					.renderingMode(.template)
					.foregroundStyle(renderingMode == .accented ? .primary : tint)
					.aspectRatio(contentMode: .fit)
			} else {
				Image(systemName: fallbackSymbol)
					.resizable()
					.foregroundStyle(renderingMode == .accented ? .primary : tint)
					.aspectRatio(contentMode: .fit)
			}
		}
		.frame(width: size, height: size)
	}
	
	private func accessoryInlineContent(info: WalletWidgetInfo) -> some View {
		let s = info.snapshot
		return Label("\(s.vp.formatted()) VP · \(s.rp.formatted()) RP", systemImage: "creditcard.fill")
	}
	
	private func accessoryCircularContent(info: WalletWidgetInfo) -> some View {
		let kc = info.snapshot.kc
		let label: String = kc >= 1000
			? String(format: "%.1fk", Double(kc) / Double(1000))
			: "\(kc)"
		return Gauge(value: info.snapshot.kcProgress, in: Double(0)...Double(1)) {
			Text("KC")
		} currentValueLabel: {
			Text(label)
				.font(.system(size: 12, weight: .bold, design: .rounded))
				.monospacedDigit()
				.minimumScaleFactor(0.75)
		}
		.gaugeStyle(.accessoryCircular)
	}
	
	private func accessoryRectangularContent(info: WalletWidgetInfo) -> some View {
		let s = info.snapshot
		return VStack(alignment: .leading, spacing: 2) {
			Text("WALLET")
				.font(.caption2.weight(.heavy))
			Text("\(s.vp.formatted()) VP · \(s.rp.formatted()) RP")
				.font(.caption2.weight(.semibold).monospacedDigit())
				.lineLimit(1)
				.minimumScaleFactor(0.75)
				.allowsTightening(true)
			Text("KC \(s.kc.formatted()) / 10,000")
				.font(.caption2.monospacedDigit())
				.foregroundStyle(.secondary)
				.lineLimit(1)
				.minimumScaleFactor(0.8)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}
