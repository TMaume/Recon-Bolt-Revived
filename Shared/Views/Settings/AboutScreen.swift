import ReconBoltWidgetCore
import SwiftUI

struct AboutScreen: View {
	var body: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 20) {
				SettingsHeroCard(
					icon: "bolt.shield.fill",
					title: "Recon Bolt Revived",
					subtitle: "Tactical Valorant companion app."
				)
				
				SettingsCard {
					Text("""
						Recon Bolt was originally created in October 2022 as a companion app for Valorant, helping players check hidden RR changes, match history, live lobbies, agent select, store offers, missions, loadouts, and detailed stats.

						Development was forced to stop after legal threats from Riot in 2024, even though Riot had reviewed and approved the app two years earlier. Without updates, Riot's API changes throughout 2024 gradually broke the app until users could no longer connect.

						Recon Bolt Revived brings the app back online with Riot WebView OAuth and 2FA login, fixed API endpoints, newer weapons, a confirmed Dodge button in agent select, and Pro features unlocked by default.
						""", comment: "About Screen"
					)
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity, alignment: .leading)
					.padding(16)
				}
				
				VStack(alignment: .leading, spacing: 8) {
					SettingsSectionHeader("Links")
					SettingsCard {
						ListLink("GitHub Repo", icon: "chevron.left.forwardslash.chevron.right", destination: "https://github.com/TMaume/Recon-Bolt-Revived")
						SettingsRowDivider(leadingInset: 54)
						ListLink("Original Creator Page", icon: "person.crop.circle", destination: "https://juliand665.com/")
						SettingsRowDivider(leadingInset: 54)
						ListLink("Revived Creator Page", icon: "sparkles", destination: "https://guns.lol/dt.l21")
					}
				}
				
				VStack(alignment: .leading, spacing: 8) {
					SettingsSectionHeader("Credits")
					SettingsCard {
						Text("Originally created by [Julian Dunskus](https://juliand665.com/).")
							.font(.subheadline)
							.frame(maxWidth: .infinity, alignment: .leading)
							.padding(.horizontal, 16)
							.padding(.vertical, 14)
						
						SettingsRowDivider(leadingInset: 16)
						
						Text("Many thanks to the volunteer translators from our Discord server who have been hard at working translating the app to new languages!", comment: "About Screen")
							.font(.subheadline)
							.foregroundStyle(.secondary)
							.frame(maxWidth: .infinity, alignment: .leading)
							.padding(.horizontal, 16)
							.padding(.vertical, 14)
						
						SettingsRowDivider(leadingInset: 16)
						
						VStack(alignment: .leading, spacing: 6) {
							Link("Valorant-API.com" as String, destination: URL(string: "https://valorant-api.com")!)
								.font(.subheadline.weight(.semibold))
							Text("An invaluable API hosting all the assets (images, data, etc.) used throughout Valorant. This is where almost every image in the app comes from.", comment: "About Screen")
								.font(.subheadline)
								.foregroundStyle(.secondary)
						}
						.frame(maxWidth: .infinity, alignment: .leading)
						.padding(.horizontal, 16)
						.padding(.vertical, 14)
					}
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("About")
		.navigationBarTitleDisplayMode(.inline)
	}
}

struct ListLink: View {
	var label: LocalizedStringKey
	var icon: String?
	var destination: URL
	
	init(_ label: LocalizedStringKey, icon: String? = nil, destination: String) {
		self.label = label
		self.destination = .init(string: destination)!
		self.icon = icon
	}
	
	var body: some View {
		Link(destination: destination) {
			HStack(spacing: 12) {
				SettingsIconLabel(icon: icon ?? "link", title: label)
				Spacer()
				Image(systemName: "arrow.up.right")
					.font(.footnote.weight(.semibold))
					.foregroundStyle(.tertiary)
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 14)
			.contentShape(Rectangle())
		}
		.buttonStyle(.reconCardPress)
	}
}

#if DEBUG
struct AboutScreen_Previews: PreviewProvider {
    static var previews: some View {
        AboutScreen()
			.withToolbar()
    }
}
#endif
