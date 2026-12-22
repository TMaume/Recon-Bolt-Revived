import ReconBoltWidgetCore
import SwiftUI

struct InAppStorefront: View {
	@ObservedObject var store: InAppStore
	@State var purchaseError: Error?
	@State var restorationError: Error?
	
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			VStack(spacing: 0) {
				HStack(spacing: 14) {
					VStack(alignment: .leading, spacing: 12) {
						Text("Recon Bolt Pro")
							.font(.title2.bold())
							.foregroundColor(.blue)
						
						VStack(alignment: .leading, spacing: 8) {
							if store.ownsProVersion {
								Text("Pro activated by default in the Revived version.", comment: "Pro Store")
									.font(.callout)
									.foregroundStyle(.secondary)
							} else {
								let bullets = [
									Text("Support Further Development!", comment: "Pro Store"),
									Text("Multiple Accounts", comment: "Pro Store"),
									Text("Home Screen Widgets", comment: "Pro Store"),
									Text("Advanced Stats", comment: "Pro Store"),
								]
								ForEach(bullets.indexed(), id: \.index) { _, bullet in
									HStack(spacing: 8) {
										Circle().frame(width: 4, height: 4)
										bullet
									}
								}
								.font(.footnote)
							}
						}
					}
					
					Spacer()
					
					Image.bundledAsset("Pro Icon")
						.resizable()
						.aspectRatio(contentMode: .fit)
						.frame(minWidth: 100, maxHeight: 160)
						.layoutPriority(-1)
				}
				.padding(16)
				
				SettingsRowDivider(leadingInset: 16)
				
				NavigationLink {
					ProFeaturesOverview()
				} label: {
					HStack {
						SettingsIconLabel(icon: "sparkles", title: "View All Features")
						Spacer()
						Image(systemName: "chevron.right")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.tertiary)
					}
					.padding(.horizontal, 16)
					.padding(.vertical, 14)
					.contentShape(Rectangle())
				}
				.buttonStyle(.reconCardPress)
			}
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: .blue)
			
			if !store.ownsProVersion {
				SettingsCard {
					VStack(alignment: .leading, spacing: 8) {
						Text("Before you Buy", comment: "Pro Store: warning title")
							.font(.title3.bold())
						let text = String(localized: """
Unfortunately, Riot is now using their intellectual property rights to take down this app. I'm trying to discuss with them to find a way forward, but I currently cannot guarantee that the app will stay available. I believe it will remain installed if you currently have it, but I'm not sure if I'll still be able to verify Pro purchases.

If you or someone you know works at Riot, get in touch with me—there's a few ways linked in the About Recon Bolt section below.

I would still be grateful for your support if you do purchase it! But it's at your own risk because I cannot guarantee that you'll enjoy the promised features going forward :(
""", comment: "Pro Store: warning text")
						
						// custom paragraph spacing
						let paragraphs = text.split(separator: "\n")
						ForEach(paragraphs.indices, id: \.self) {
							Text(paragraphs[$0])
								.font(.subheadline)
								.foregroundStyle(.secondary)
						}
					}
					.padding(16)
					
					SettingsRowDivider(leadingInset: 16)
					
					purchaseButton
					
					SettingsRowDivider(leadingInset: 16)
					
					restoreButton
				}
			}
		}
	}
	
	@ViewBuilder
	var purchaseButton: some View {
		if let product = store.proVersion.resolved {
			AsyncButton {
				do {
					try await store.purchase(product)
				} catch {
					AppLogger.iap.error("purchase failed: \(String(describing: error), privacy: .private)")
					purchaseError = error
				}
			} label: {
				Text("Purchase – \(product.displayPrice)", comment: "Pro Store: button (placeholder filled with formatted currency)")
					.fontWeight(.semibold)
					.foregroundStyle(.tint)
					.frame(maxWidth: .infinity)
					.padding(.horizontal, 16)
					.padding(.vertical, 14)
					.contentShape(Rectangle())
			}
			.buttonStyle(.reconCardPress)
			.alert(Text("Purchase Failed!", comment: "Pro Store: error alert title"), for: $purchaseError)
			.alert(
				Text("Purchase Pending", comment: "Pro Store: pending approval alert title"),
				isPresented: $store.isPurchasePending
			) {
				Button("OK", role: .cancel) {}
			} message: {
				Text(
					"Your purchase is waiting for approval (such as Ask to Buy). Recon Bolt Pro will unlock automatically once approved.",
					comment: "Pro Store: pending approval alert body"
				)
			}
		} else {
			HStack {
				Text("Loading Store Info…", comment: "Pro Store")
					.foregroundStyle(.secondary)
				Spacer()
				ProgressView()
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 14)
			.task { await store.fetchProducts() }
		}
	}
	
	@ViewBuilder
	var restoreButton: some View {
		AsyncButton {
			do {
				try await store.restorePurchase(for: store.proVersion)
			} catch {
				AppLogger.iap.error("restore purchase failed: \(String(describing: error), privacy: .private)")
				restorationError = error
			}
		} label: {
			Text("Restore Purchase", comment: "Pro Store: button")
				.frame(maxWidth: .infinity)
				.padding(.horizontal, 16)
				.padding(.vertical, 14)
				.contentShape(Rectangle())
		}
		.buttonStyle(.reconCardPress)
		.alert(Text("Restore Failed!", comment: "Pro Store: error alert title"), for: $restorationError)
	}
}

struct ProFeaturesOverview: View {
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 16) {
				featureCard {
					description(Text("Support Development :)", comment: "Pro Features List")) {
						Text("Recon Bolt does not have and will never have ads. The only way it can make money is through in-app purchases.", comment: "Pro Features List")
						
						Text("Getting money from Recon Bolt gives me the flexibility and motivation to keep improving the app!", comment: "Pro Features List")
					}
				}
				
				featureCard {
					image("multiple accounts")
					SettingsRowDivider(leadingInset: 0)
					description(Text("Multiple Account Support", comment: "Pro Features List")) {
						Text("Add multiple accounts and seamlessly switch between them at any time.", comment: "Pro Features List")
						Text("If you have accounts in multiple regions to play with friends around the world, this is the feature for you!", comment: "Pro Features List")
					}
				}
				
				featureCard {
					image("widgets")
					SettingsRowDivider(leadingInset: 0)
					description(Text("Home Screen Widgets", comment: "Pro Features List")) {
						Text("View your storefront, daily/weekly missions, or current rank without even having to open the app!", comment: "Pro Features List")
						Text("If you have multiple accounts, you can configure separate widgets for each and have them on your Home Screen at the same time.", comment: "Pro Features List")
						Text("Note: Widgets are only available on iOS 16 and newer.", comment: "Pro Features List")
							.fontWeight(.medium)
							.font(.footnote)
					}
				}
				
				featureCard {
					image("stats")
					SettingsRowDivider(leadingInset: 0)
					description(Text("Advanced Stats", comment: "Pro Features List")) {
						Text("Gather statistics from anyone's games to gain insights on things like time played by mode/premade, headshot rate over time/by weapon, win rate over time/by map & side, and more!", comment: "Pro Features List")
						Text("Note: Statistics are only available on iOS 16 and newer.", comment: "Pro Features List")
							.fontWeight(.medium)
							.font(.footnote)
					}
				}
				
				featureCard {
					HStack {
						Spacer()
						AppIcon.Thumbnail(icon: .default, size: 120)
						Spacer()
						AppIcon.Thumbnail(icon: .proBlue, size: 120)
						Spacer()
					}
					.padding()
					.frame(maxHeight: 256)
					
					SettingsRowDivider(leadingInset: 0)
					
					description(Text("Exclusive App Icon", comment: "Pro Features List")) {
						Text("As thanks for your support, you get to show off your status with an exclusive app icon!", comment: "Pro Features List")
						Text("(You can switch between available icons at any time.)", comment: "Pro Features List")
					}
				}
				
				featureCard {
					description(Text("Family Sharing", comment: "Pro Features List")) {
						Text("Recon Bolt Pro supports Family Sharing, meaning if just one member of your iCloud family buys it, everyone can use it!", comment: "Pro Features List")
					}
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Pro Features")
		.navigationBarTitleDisplayMode(.inline) // longer localizations don't fit on all devices
	}
	
	func featureCard<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
		VStack(alignment: .leading, spacing: 0) {
			content()
		}
		.clipShape(RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	func image(_ name: String) -> some View {
		Image.bundledAsset("pro features/\(name)")
			.resizable()
			.aspectRatio(contentMode: .fit)
			.fixedSize(horizontal: false, vertical: true)
			.frame(maxWidth: 414)
			.frame(maxWidth: .infinity)
	}
	
	func description(_ headline: Text, @ViewBuilder _ content: () -> some View) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			headline
				.font(.title3.bold())
				.padding(.bottom, 4)
			
			content()
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(16)
	}
}

#if DEBUG
struct InAppStorefront_Previews: PreviewProvider {
    static var previews: some View {
		ScrollView {
			InAppStorefront(store: .init())
				.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.withToolbar()
		//.previewDevice("iPad Pro (11-inch) (4th generation)")
		
		ProFeaturesOverview()
			.withToolbar()
    }
}
#endif
