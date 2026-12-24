import ReconBoltWidgetCore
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
					SettingsSectionHeader("Startup & Haptics")
					
					SettingsCard {
						HStack(spacing: 14) {
							Image(systemName: "arrow.right.to.line")
								.font(.system(size: 18))
								.foregroundStyle(.tint)
								.frame(width: 24)
							
							Text("Startup Tab")
								.font(.body)
							
							Spacer(minLength: 8)
							
							Picker("Startup Tab", selection: $settings.startupTab) {
								ForEach(AppSettings.StartupTab.allCases) { tab in
									Text(tab.label).tag(tab)
								}
							}
							.pickerStyle(.menu)
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 10)
						
						SettingsRowDivider()
						
						toggleRow(
							icon: "waveform",
							title: "Haptic Feedback",
							isOn: $settings.hapticsEnabled
						)
					}
					
					SettingsFooter("Choose which tab opens when launching Recon Bolt, and enable or disable subtle haptic feedback across the app.")
				}
				
				VStack(alignment: .leading, spacing: 8) {
					SettingsSectionHeader("Streamer Mode")
					
					SettingsCard {
						toggleRow(
							icon: "eye.slash",
							title: "Streamer Mode",
							isOn: $settings.streamerMode
						)
					}
					
					SettingsFooter("Mask player names and Riot IDs across the app and disable copying names while sharing or streaming.")
				}
				
				VStack(alignment: .leading, spacing: 8) {
					SettingsSectionHeader("App Lock")
					
					SettingsCard {
						toggleRow(
							icon: "faceid",
							title: "Face ID / Touch ID Lock",
							isOn: $settings.biometricLockEnabled
						)
					}
					
					SettingsFooter("Require Face ID or Touch ID when reopening Recon Bolt, with your device passcode as fallback.")
				}
				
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
							icon: "binoculars.fill",
							title: "Auto Scout",
							isOn: $settings.autoScoutLobby
						)
						
						SettingsRowDivider()
						
						toggleRow(
							icon: "arrow.down.circle",
							title: "Auto-Download Matches",
							isOn: $settings.autoDownloadMatches
						)
						
						if settings.autoDownloadMatches {
							SettingsRowDivider()
							
							toggleRow(
								icon: "wifi",
								title: "Auto-Download on Wi-Fi Only",
								isOn: $settings.wifiOnlyAutoDownload
							)
						}
						
						SettingsRowDivider()
						
						HStack(spacing: 14) {
							Image(systemName: "arrow.clockwise")
								.font(.system(size: 18))
								.foregroundStyle(.tint)
								.frame(width: 24)
							
							Text("Live Refresh Rate")
								.font(.body)
							
							Spacer(minLength: 8)
							
							Picker("Live Refresh Rate", selection: $settings.liveRefreshInterval) {
								ForEach(AppSettings.LiveRefreshInterval.allCases) { interval in
									Text(interval.label).tag(interval)
								}
							}
							.pickerStyle(.menu)
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 10)
						
						SettingsRowDivider()
						
						HStack(spacing: 14) {
							Image(systemName: "line.3.horizontal.decrease.circle")
								.font(.system(size: 18))
								.foregroundStyle(.tint)
								.frame(width: 24)
							
							Text("Default Career Mode")
								.font(.body)
							
							Spacer(minLength: 8)
							
							Picker("Default Career Mode", selection: $settings.defaultCareerMode) {
								ForEach(AppSettings.DefaultCareerMode.allCases) { mode in
									Text(mode.label).tag(mode)
								}
							}
							.pickerStyle(.menu)
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 10)
						
						SettingsRowDivider()
						
						toggleRow(
							icon: "chart.bar.xaxis",
							title: "Exclude Quick Modes from Stats",
							isOn: $settings.excludeQuickModesFromStats
						)
					}
					
					SettingsFooter("""
					Control whether match details open and download automatically, whether a subtle haptic \
					plays when a match is found, and whether the lobby is auto-scouted once per player when \
					entering a match.
					""")
				}
				
				if LiveMatchActivityManager.isFeatureEnabled {
					VStack(alignment: .leading, spacing: 8) {
						SettingsSectionHeader("Live & Dynamic Island")
						
						SettingsCard {
							toggleRow(
								icon: "platter.filled.top.iphone",
								title: "Live Activity & Dynamic Island",
								isOn: $settings.enableLiveActivities
							)
							
							if settings.enableLiveActivities {
								SettingsRowDivider()
								
								HStack(spacing: 14) {
									Image(systemName: "slider.horizontal.3")
										.font(.system(size: 18))
										.foregroundStyle(.tint)
										.frame(width: 24)
									
									Text("Dynamic Island Style")
										.font(.body)
									
									Spacer(minLength: 8)
									
									Picker("Dynamic Island Style", selection: $settings.liveActivityDetailMode) {
										ForEach(AppSettings.LiveActivityDetailMode.allCases) { mode in
											Text(mode.label).tag(mode)
										}
									}
									.pickerStyle(.menu)
								}
								.padding(.horizontal, 16)
								.padding(.vertical, 10)
							}
						}
						.onChange(of: settings.enableLiveActivities) { enabled in
							if !enabled {
								LiveMatchActivityManager.shared.endAllActivities(immediately: true)
							}
						}
						
						SettingsFooter("Show active match progress and score directly on the Lock Screen and in Dynamic Island.")
					}
				}
				
				VStack(alignment: .leading, spacing: 8) {
					SettingsSectionHeader("Display")
					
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
