import SwiftUI

struct InterfaceSettingsView: View {
	@ObservedObject var settings: AppSettings
	
	var body: some View {
		ScrollView {
			VStack(spacing: 16) {
				SettingsHeroCard(
					icon: "rectangle.on.rectangle",
					title: "Interface",
					subtitle: "Control how the app responds to your interactions and displays content."
				)
				
				VStack(alignment: .leading, spacing: 8) {
					SettingsSectionHeader("Matches")
					
					SettingsCard {
						toggleRow(
							icon: "arrow.up.right.square",
							title: "Auto-open match details",
							isOn: $settings.autoOpenMatchDetails
						)
						
						SettingsRowDivider()
						
						toggleRow(
							icon: "bell",
							title: "Vibrate when Match Found",
							isOn: $settings.vibrateOnMatchFound
						)
						
						SettingsRowDivider()
						
						toggleRow(
							icon: "arrow.down.circle",
							title: "Auto-Download Matches",
							isOn: $settings.autoDownloadMatches
						)
					}
					
					SettingsFooter("Control whether match details open and download automatically, and whether a subtle haptic plays when a match is found.")
				}
				
				VStack(alignment: .leading, spacing: 8) {
					SettingsSectionHeader("Lists & Players")
					
					SettingsCard {
						toggleRow(
							icon: "rectangle.compress.vertical",
							title: "Compact List Style",
							isOn: $settings.isCompactListStyle
						)
						
						SettingsRowDivider()
						
						toggleRow(
							icon: "doc.on.doc",
							title: "Copy Player Names",
							isOn: $settings.copyPlayerNames
						)
					}
					
					SettingsFooter("Show list items without spacing to fit more on screen, and allow tapping player names to copy them to the clipboard.")
				}
				
				VStack(alignment: .leading, spacing: 8) {
					SettingsSectionHeader("Friends")
					
					SettingsCard {
						toggleRow(
							icon: "person.crop.circle",
							title: "Open Profile Directly",
							isOn: $settings.openProfileDirectly
						)
						
						SettingsRowDivider()
						
						toggleRow(
							icon: "clock.arrow.circlepath",
							title: "Sort Offline by Last Seen",
							isOn: $settings.sortOfflineByLastSeen
						)
					}
					
					SettingsFooter("Open friend profiles directly when tapping a friend without unread messages, and sort offline friends by when they were last online.")
				}
				
				VStack(alignment: .leading, spacing: 8) {
					SettingsSectionHeader("Name History")
					
					SettingsCard {
						toggleRow(
							icon: "person.2.fill",
							title: "Track Friends",
							isOn: $settings.trackFriendNameHistory
						)
						
						SettingsRowDivider()
						
						toggleRow(
							icon: "person.3.fill",
							title: "Track Party Members",
							isOn: $settings.trackPartyNameHistory
						)
						
						SettingsRowDivider()
						
						toggleRow(
							icon: "person.crop.circle.badge.questionmark",
							title: "Track Other Players",
							isOn: $settings.trackOtherNameHistory
						)
					}
					
					SettingsFooter("Control which player categories are recorded in Name History. Keeping Other Players disabled keeps lookups and refreshes fast.")
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Interface")
		.navigationBarTitleDisplayMode(.inline)
	}
	
	private func toggleRow(icon: String, title: LocalizedStringKey, isOn: Binding<Bool>) -> some View {
		Toggle(isOn: isOn) {
			SettingsIconLabel(icon: icon, title: title)
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 12)
	}
}
