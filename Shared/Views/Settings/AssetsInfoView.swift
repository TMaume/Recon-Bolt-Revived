import ReconBoltWidgetCore
import SwiftUI

struct AssetsInfoView: View {
	@ObservedObject var assetManager: AssetManager
	@State var newestVersion: AssetVersion?
	
	@Environment(\.imageManager) private var imageManager
	
	var body: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 20) {
				if let error = assetManager.error {
					errorContent(for: error)
				} else if let assets = assetManager.assets {
					if let newestVersion, assets.version != newestVersion {
						outdatedContent(assets: assets, newestVersion: newestVersion)
					} else {
						standardContent(assets: assets)
					}
				} else {
					missingAssetsContent()
				}
				
				VStack(alignment: .leading, spacing: 8) {
					SettingsSectionHeader("Localization")
					SettingsCard {
						NavigationLink {
							LanguagePicker(languageOverride: assetManager.languageOverride) { language in
								await assetManager.setLanguageOverride(to: language)
							}
						} label: {
							HStack(spacing: 12) {
								SettingsIconLabel(icon: "globe", title: "Language")
								Spacer()
								LanguageOverrideLabel(language: assetManager.languageOverride)
									.foregroundStyle(.secondary)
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
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Assets")
		.navigationBarTitleDisplayMode(.inline)
		.task {
			do {
				newestVersion = try await AssetClient(language: "en-US").getCurrentVersion()
			} catch {
				AppLogger.assets.error("could not fetch newest assets version: \(String(describing: error), privacy: .private)")
			}
		}
	}
	
	@ViewBuilder
	func standardContent(assets: AssetCollection) -> some View {
		VStack(alignment: .leading, spacing: 20) {
			SettingsCard {
				HStack(spacing: 12) {
					Image(systemName: newestVersion != nil ? "checkmark.seal.fill" : "checkmark.circle.fill")
						.font(.title3)
						.foregroundStyle(newestVersion != nil ? Color.valorantPositive : Color.accentColor)
					
					if newestVersion != nil {
						Text("Assets up to date!", comment: "Asset Management")
							.font(.headline)
					} else {
						Text("Assets complete.", comment: "Asset Management: shown before the newest version is fetched, so it's not know yet if the assets are up to date or outdated")
							.font(.headline)
					}
					
					Spacer()
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 14)
				
				SettingsRowDivider(leadingInset: 16)
				
				HStack {
					Text("Version", comment: "Asset Management: this row shows the version of the current assets")
						.foregroundStyle(.secondary)
					Spacer()
					Text(assets.version.version)
						.font(.body.monospacedDigit())
						.foregroundStyle(.primary)
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 14)
			}
			
			VStack(alignment: .leading, spacing: 8) {
				SettingsSectionHeader("Repair")
				SettingsCard {
					AsyncButton {
						await assetManager.reset()
						await imageManager.clear()
					} label: {
						HStack {
							SettingsIconLabel(
								icon: "arrow.counterclockwise.circle.fill",
								title: "Reset",
								isDestructiveStyle: true
							)
							Spacer()
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 14)
						.contentShape(Rectangle())
					}
					.buttonStyle(.reconCardPress)
				}
				SettingsFooter("In case something went wrong, use this button to force a full refetch of the assets and images.")
			}
		}
	}
	
	@ViewBuilder
	func outdatedContent(assets: AssetCollection, newestVersion: AssetVersion) -> some View {
		VStack(alignment: .leading, spacing: 20) {
			SettingsCard {
				VStack(alignment: .leading, spacing: 10) {
					HStack(spacing: 10) {
						Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
							.font(.title3)
							.foregroundStyle(.orange)
						Text("Assets out of date!", comment: "Asset Management")
							.font(.headline)
					}
					
					VStack(alignment: .leading, spacing: 4) {
						Text("Current version: \(assets.version.version)", comment: "Asset Management")
						Text("Newest available: \(newestVersion.version)", comment: "Asset Management")
					}
					.foregroundStyle(.secondary)
					.font(.callout.monospacedDigit())
				}
				.frame(maxWidth: .infinity, alignment: .leading)
				.padding(16)
			}
			
			VStack(alignment: .leading, spacing: 8) {
				SettingsSectionHeader("Repair")
				SettingsCard {
					AsyncButton {
						await assetManager.tryLoadAssets()
					} label: {
						HStack {
							SettingsIconLabel(icon: "arrow.down.circle.fill", title: "Update Now")
							Spacer()
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 14)
						.contentShape(Rectangle())
					}
					.buttonStyle(.reconCardPress)
				}
				SettingsFooter("Assets should be fetched automatically, but in case something went wrong, feel free to initiate the process manually.")
			}
		}
	}
	
	@ViewBuilder
	func missingAssetsContent() -> some View {
		VStack(alignment: .leading, spacing: 20) {
			SettingsCard {
				VStack(alignment: .leading, spacing: 6) {
					HStack(spacing: 10) {
						Image(systemName: "exclamationmark.triangle.fill")
							.font(.title3)
							.foregroundStyle(.orange)
						Text("Missing assets!", comment: "Asset Management")
							.font(.headline)
					}
					Text("Anything with images will not display correctly.", comment: "Asset Management")
						.font(.subheadline)
						.foregroundStyle(.secondary)
				}
				.frame(maxWidth: .infinity, alignment: .leading)
				.padding(16)
			}
			
			VStack(alignment: .leading, spacing: 8) {
				SettingsSectionHeader("Repair")
				SettingsCard {
					AsyncButton {
						await assetManager.tryLoadAssets()
					} label: {
						HStack {
							SettingsIconLabel(icon: "arrow.down.circle.fill", title: "Download Assets Now")
							Spacer()
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 14)
						.contentShape(Rectangle())
					}
					.buttonStyle(.reconCardPress)
				}
				SettingsFooter("Assets should be fetched automatically, but in case something went wrong, feel free to initiate the process manually.")
			}
		}
	}
	
	@ViewBuilder
	func errorContent(for error: Error) -> some View {
		SettingsCard {
			VStack(alignment: .leading, spacing: 10) {
				HStack(spacing: 10) {
					Image(systemName: "xmark.octagon.fill")
						.font(.title3)
						.foregroundStyle(Color.valorantRed)
					Text("Error downloading assets!", comment: "Asset Management")
						.font(.headline)
				}
				
				Text(String(describing: error))
					.font(.caption)
					.foregroundStyle(.secondary)
			}
			.frame(maxWidth: .infinity, alignment: .leading)
			.padding(16)
			
			SettingsRowDivider(leadingInset: 16)
			
			AsyncButton {
				await assetManager.tryLoadAssets()
			} label: {
				HStack {
					SettingsIconLabel(icon: "arrow.clockwise", title: "Retry")
					Spacer()
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 14)
				.contentShape(Rectangle())
			}
			.buttonStyle(.reconCardPress)
		}
	}
	
	struct LanguagePicker: View {
		var languageOverride: String?
		var select: (String?) async -> Void
		
		var body: some View {
			ScrollView {
				LazyVStack(alignment: .leading, spacing: 20) {
					SettingsCard {
						cell(forLanguage: nil)
					}
					
					SettingsCard {
						let languages = Locale.valorantLanguages
						ForEach(Array(languages.enumerated()), id: \.element) { index, language in
							cell(forLanguage: language)
							if index < languages.count - 1 {
								SettingsRowDivider(leadingInset: 16)
							}
						}
					}
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 12)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle(Text("Select Language", comment: "Asset Management: language picker title"))
			.navigationBarTitleDisplayMode(.inline)
		}
		
		func cell(forLanguage language: String?) -> some View {
			let isSelected = language == languageOverride
			return AsyncButton {
				await select(language)
			} label: {
				HStack {
					LanguageOverrideLabel(language: language)
						.foregroundStyle(.primary)
					Spacer()
					if isSelected {
						Image(systemName: "checkmark.circle.fill")
							.foregroundStyle(Color.accentColor)
					}
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 14)
				.contentShape(Rectangle())
			}
			.buttonStyle(.reconCardPress)
		}
	}
	
	struct LanguageOverrideLabel: View {
		let language: String?
		
		var body: some View {
			if let language {
				Text(Locale.current.localizedString(forIdentifier: language) ?? language)
			} else {
				Text("Match App Language", comment: "Asset Management: option to match assets language to app language")
			}
		}
	}
}

#if DEBUG
struct AssetsInfoView_Previews: PreviewProvider {
    static var previews: some View {
		AssetsInfoView(assetManager: .forPreviews)
		AssetsInfoView(assetManager: .mockEmpty)
    }
}
#endif
