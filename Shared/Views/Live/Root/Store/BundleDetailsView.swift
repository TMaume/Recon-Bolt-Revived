import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct BundleDetailsView: View {
	let assetID: StoreBundle.Asset.ID
	let currencyID: Currency.ID
	let items: [RecordedBundleItem]
	let fallbackTotalCost: Int?
	let fallbackBaseTotal: Int?
	var historyContextText: String? = nil
	var wallet: StoreWallet? = nil
	
	@State var fullscreenImages: AssetImageCollection?
	@State private var isRefreshingAssets = false
	
	@Environment(\.assets) private var assets
	@Environment(\.assetManager) private var assetManager
	@Environment(\.colorScheme) private var colorScheme
	
	init(bundle: StoreBundle, wallet: StoreWallet? = nil) {
		self.init(recordedBundle: RecordedBundle(from: bundle), wallet: wallet)
	}
	
	init(recordedBundle: RecordedBundle, historyContextText: String? = nil, wallet: StoreWallet? = nil) {
		self.assetID = recordedBundle.assetID
		self.currencyID = recordedBundle.currencyID
		self.items = recordedBundle.items
		self.fallbackTotalCost = recordedBundle.totalPrice
		self.fallbackBaseTotal = recordedBundle.baseTotalPrice
		self.historyContextText = historyContextText
		self.wallet = wallet
	}
	
	private var bundleTotalCost: Int {
		items.isEmpty ? (fallbackTotalCost ?? 0) : items.lazy.map(\.discountedPrice).reduce(0, +)
	}
	
	var body: some View {
		Group {
			if let info = assets?.bundles[assetID] {
				ScrollView {
					VStack(alignment: .leading, spacing: 18) {
						heroBanner(for: info)
						walletBudgetNote(totalCost: bundleTotalCost)
						if !items.isEmpty {
							includedItemsSection
						}
					}
					.padding(16)
				}
				.background(Color.groupedBackground.ignoresSafeArea())
				.navigationTitle(info.displayName)
				.navigationBarTitleDisplayMode(.inline)
				.lightbox(for: $fullscreenImages)
			} else {
				ScrollView {
					VStack(alignment: .leading, spacing: 18) {
						unknownBundleCard
						walletBudgetNote(totalCost: bundleTotalCost)
						if !items.isEmpty {
							includedItemsSection
						}
					}
					.padding(16)
				}
				.background(Color.groupedBackground.ignoresSafeArea())
				.navigationTitle(Text("Unknown Bundle", comment: "placeholder"))
				.navigationBarTitleDisplayMode(.inline)
				.lightbox(for: $fullscreenImages)
			}
		}
		.task(id: assetID) {
			if assets?.bundles[assetID] == nil {
				await assetManager?.fetchMissingBundleIfNeeded(id: assetID)
			}
		}
	}
	
	@ViewBuilder
	private func walletBudgetNote(totalCost: Int) -> some View {
		if let wallet, totalCost > 0 {
			let balance = wallet[currencyID]
			let missing = max(0, totalCost - balance)
			let unit = currencyShortLabel(for: currencyID)
			HStack(spacing: 8) {
				Image(systemName: missing == 0 ? "checkmark.circle.fill" : "wallet.pass")
					.font(.caption.weight(.semibold))
					.foregroundStyle(missing == 0 ? Color.valorantPositive : .secondary)
				if missing == 0 {
					Text("Wallet: \(balance.formatted()) \(unit) · Covered by your balance")
						.font(.caption)
						.foregroundStyle(.secondary)
				} else {
					Text("Wallet: \(balance.formatted()) \(unit) · \(missing.formatted()) \(unit) needed")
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
	
	private func currencyShortLabel(for currencyID: Currency.ID) -> String {
		switch currencyID {
		case .valorantPoints:
			return "VP"
		case .kingdomCredits:
			return "KC"
		case .radianitePoints:
			return "RP"
		default:
			return assets?.currencies[currencyID]?.displayNamePlural ?? "VP"
		}
	}
	
	private var includedItemsSection: some View {
		VStack(alignment: .leading, spacing: 10) {
			ReconSectionHeader("Included Items", systemImage: "bag.fill") {
				Text("\(items.count)")
					.font(.caption.weight(.bold).monospacedDigit())
					.foregroundStyle(.secondary)
			}
			
			LazyVStack(spacing: 10) {
				ForEach(Array(items.enumerated()), id: \.offset) { _, item in
					StoreItemView(
						item: item,
						fullscreenImages: $fullscreenImages,
						offerPriceVP: item.currencyID == .valorantPoints ? item.discountedPrice : nil,
						walletVP: wallet?[.valorantPoints]
					) {
						HStack(spacing: 6) {
							if item.discountedPrice != item.basePrice {
								Text(item.basePrice.formatted())
									.font(.caption2.monospacedDigit())
									.strikethrough()
									.foregroundStyle(.tertiary)
							}
							CurrencyLabel(amount: item.discountedPrice, currencyID: item.currencyID)
								.font(.subheadline.weight(.bold))
								.foregroundStyle(.primary)
						}
					}
				}
			}
		}
	}
	
	private var unknownBundleCard: some View {
		VStack(spacing: 10) {
			Image(systemName: "questionmark.folder")
				.font(.system(size: 30, weight: .light))
				.foregroundStyle(.secondary)
			Text("Unknown bundle!")
				.font(.headline)
			Text("Are your assets outdated?")
				.font(.subheadline)
				.foregroundStyle(.secondary)
			
			Button {
				Task { await refreshAssets() }
			} label: {
				HStack(spacing: 6) {
					if isRefreshingAssets {
						ProgressView()
							.controlSize(.small)
					} else {
						Image(systemName: "arrow.clockwise")
					}
					Text("Refresh Assets")
				}
				.font(.subheadline.weight(.semibold))
				.padding(.horizontal, 14)
				.padding(.vertical, 8)
			}
			.buttonStyle(.borderedProminent)
			.disabled(isRefreshingAssets)
			.padding(.top, 2)
		}
		.frame(maxWidth: .infinity)
		.padding(18)
		.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme)
	}
	
	@MainActor
	private func refreshAssets() async {
		guard !isRefreshingAssets else { return }
		isRefreshingAssets = true
		defer { isRefreshingAssets = false }
		
		let foundBundle = await assetManager?.fetchMissingBundleIfNeeded(id: assetID, force: true) ?? false
		if !foundBundle {
			_ = try? await assetManager?.checkForUpdates(force: true)
		}
	}
	
	private func heroBanner(for info: StoreBundleInfo) -> some View {
		let totalCost = items.isEmpty ? (fallbackTotalCost ?? 0) : items.lazy.map(\.discountedPrice).reduce(0, +)
		let baseTotal = items.isEmpty ? (fallbackBaseTotal ?? totalCost) : items.lazy.map(\.basePrice).reduce(0, +)
		let saved = max(0, baseTotal - totalCost)
		let shape = RoundedRectangle(cornerRadius: AppRadius.hero, style: .continuous)
		
		return Color.secondaryGroupedBackground
			.aspectRatio(16.0 / 9.0, contentMode: .fit)
			.frame(maxWidth: .infinity)
			.overlay {
				info.displayIcon.view(aspectRatio: 16.0 / 9.0, preferFullResolution: true)
					.scaledToFill()
			}
			.clipped()
			.overlay {
				LinearGradient(
					colors: [.clear, .black.opacity(Double(0.25)), .black.opacity(Double(0.88))],
					startPoint: .top,
					endPoint: .bottom
				)
			}
			.overlay(alignment: .topLeading) {
				if let historyContextText {
					HStack(spacing: 5) {
						Image(systemName: "clock.arrow.circlepath")
						Text(historyContextText)
					}
					.font(.caption2.weight(.semibold))
					.foregroundStyle(.white)
					.padding(.horizontal, 10)
					.padding(.vertical, 5)
					.background(.black.opacity(Double(0.55)), in: Capsule())
					.padding(12)
				}
			}
			.overlay(alignment: .topTrailing) {
				HStack(spacing: 6) {
					if saved > 0 {
						Text("-\(saved.formatted())")
							.font(.caption2.weight(.bold).monospacedDigit())
							.foregroundStyle(.white)
							.padding(.horizontal, 8)
							.padding(.vertical, 4)
							.background(Color.valorantPositive.opacity(Double(0.85)), in: Capsule())
					}
					
					Image(systemName: "arrow.up.left.and.arrow.down.right")
						.font(.caption.weight(.bold))
						.foregroundStyle(.white)
						.padding(7)
						.background(.black.opacity(Double(0.45)), in: Circle())
				}
				.padding(12)
			}
			.overlay(alignment: .bottom) {
				HStack(alignment: .bottom, spacing: 10) {
					VStack(alignment: .leading, spacing: 3) {
						Text(info.displayName)
							.font(.title3.weight(.heavy))
							.foregroundStyle(.white)
							.lineLimit(2)
						
						if let extraDescription = info.extraDescription {
							Text(extraDescription)
								.font(.caption)
								.foregroundStyle(.white.opacity(Double(0.80)))
								.lineLimit(2)
						}
					}
					
					Spacer(minLength: 8)
					
					CurrencyLabel(amount: totalCost, currencyID: currencyID)
						.font(.subheadline.weight(.heavy))
						.foregroundStyle(.white)
						.padding(.horizontal, 12)
						.padding(.vertical, 6)
						.background(Color.accentColor, in: Capsule())
				}
				.padding(14)
			}
			.clipShape(shape)
			.cardStroke(AppRadius.hero, colorScheme: colorScheme)
			.shadow(
				color: colorScheme == .light ? .black.opacity(Double(0.10)) : .clear,
				radius: 12, x: 0, y: 6
			)
			.contentShape(shape)
			.onTapGesture {
				fullscreenImages = [info.displayIcon]
			}
	}
}

#if DEBUG
struct BundleDetailsView_Previews: PreviewProvider {
	static var previews: some View {
		BundleDetailsView(bundle: PreviewData.storefront.featuredBundle.bundles.first!)
			.environmentObject(WishlistManager())
			.environmentObject(FavoritesManager())
			.environmentObject(AccountManager.mocked)
			.withToolbar()
	}
}
#endif
