import ReconBoltWidgetCore
import SwiftUI
import UserNotifications

struct NotificationSettingsView: View {
	@ObservedObject var accountManager: AccountManager
	@ObservedObject var assetManager: AssetManager
	@ObservedObject var settings: AppSettings
	
	@EnvironmentObject private var notificationManager: StoreNotificationManager
	@Environment(\.colorScheme) private var colorScheme
	@State private var showingPermissionDeniedAlert = false
	
	private static let leadTimeOptions = [6, 12, 24, 48]
	private static let quietHourOptions = Array(0..<24)
	
	var body: some View {
		ScrollView {
			VStack(spacing: 16) {
				SettingsHeroCard(
					icon: "bell.badge",
					title: "Notifications",
					subtitle: "Notifications for shop resets, wishlist items, bundles, Battle Pass, and Night Market."
				)
				
				permissionStatusBanner
				backgroundRefreshBanner
				storeAndPassSection
				optionsSection
				statusAndDiagnosticsSection
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Notifications")
		.navigationBarTitleDisplayMode(.inline)
		.task {
			await notificationManager.refreshStatus()
		}
		.onChange(of: settings.notifyShopRefresh) { isOn in
			Task { await handleToggleChanged(isOn: isOn) }
		}
		.onChange(of: settings.notifyWishlistMatch) { isOn in
			Task { await handleToggleChanged(isOn: isOn) }
		}
		.onChange(of: settings.notifyWishlistAccessories) { _ in
			Task { await notificationManager.syncSchedules() }
		}
		.onChange(of: settings.notifyBundleLeavingSoon) { isOn in
			Task { await handleToggleChanged(isOn: isOn) }
		}
		.onChange(of: settings.notifyNightMarket) { isOn in
			Task { await handleToggleChanged(isOn: isOn) }
		}
		.onChange(of: settings.notifyBattlePassEndingSoon) { isOn in
			Task { await handleToggleChanged(isOn: isOn) }
		}
		.onChange(of: settings.notifyPinnedFriendsOnline) { isOn in
			Task { await handleToggleChanged(isOn: isOn) }
		}
		.onChange(of: settings.notificationLeadTimeHours) { _ in
			Task { await notificationManager.syncSchedules() }
		}
		.onChange(of: settings.notifyAllAccounts) { _ in
			Task { await notificationManager.syncSchedules() }
		}
		.onChange(of: settings.quietHoursEnabled) { _ in
			Task { await notificationManager.syncSchedules() }
		}
		.onChange(of: settings.quietHoursStartHour) { _ in
			Task { await notificationManager.syncSchedules() }
		}
		.onChange(of: settings.quietHoursEndHour) { _ in
			Task { await notificationManager.syncSchedules() }
		}
		.alert("Notifications Blocked", isPresented: $showingPermissionDeniedAlert) {
			Button("Open Settings") {
				if let url = URL(string: UIApplication.openSettingsURLString) {
					UIApplication.shared.open(url)
				}
			}
			Button("Cancel", role: .cancel) {}
		} message: {
			Text("Allow notifications for Recon Bolt Revived in iOS Settings so store notifications can be delivered.")
		}
	}
	
	private var storeAndPassSection: some View {
		VStack(alignment: .leading, spacing: 16) {
			VStack(alignment: .leading, spacing: 8) {
				SettingsSectionHeader("Store & Night Market")
				
				SettingsCard {
					notificationToggleRow(
						icon: "clock.arrow.circlepath",
						title: "Daily Shop Refresh",
						subtitle: "At the 00:00 UTC daily store reset",
						isOn: $settings.notifyShopRefresh
					)
					
					SettingsRowDivider(leadingInset: 58)
					
					notificationToggleRow(
						icon: "heart.fill",
						title: "Wishlist Match",
						subtitle: "Notifies with prices via Background Refresh",
						isOn: $settings.notifyWishlistMatch
					)
					
					if settings.notifyWishlistMatch {
						SettingsRowDivider(leadingInset: 58)
						
						notificationToggleRow(
							icon: "tag.fill",
							title: "Include Accessories",
							subtitle: "Buddies, sprays, cards & titles in Accessory Store",
							isOn: $settings.notifyWishlistAccessories
						)
					}
					
					SettingsRowDivider(leadingInset: 58)
					
					notificationToggleRow(
						icon: "shippingbox.fill",
						title: "Bundle Leaving Soon",
						subtitle: "Reminder before each featured bundle leaves",
						isOn: $settings.notifyBundleLeavingSoon
					)
					
					SettingsRowDivider(leadingInset: 58)
					
					notificationToggleRow(
						icon: "moon.stars.fill",
						title: "Night Market",
						subtitle: "When Night Market opens and before it closes",
						isOn: $settings.notifyNightMarket
					)
				}
			}
			
			VStack(alignment: .leading, spacing: 8) {
				SettingsSectionHeader("Battle Pass & Social")
				
				SettingsCard {
					notificationToggleRow(
						icon: "star.circle.fill",
						title: "Battle Pass Ending Soon",
						subtitle: "Automatic reminders before the Act pass expires",
						isOn: $settings.notifyBattlePassEndingSoon
					)
					
					SettingsRowDivider(leadingInset: 58)
					
					notificationToggleRow(
						icon: "person.2.wave.2.fill",
						title: "Pinned Friends Online",
						subtitle: "When a pinned friend comes online while connected",
						isOn: $settings.notifyPinnedFriendsOnline
					)
				}
			}
		}
	}
	
	private func notificationToggleRow(
		icon: String,
		title: LocalizedStringKey,
		subtitle: LocalizedStringKey,
		isOn: Binding<Bool>
	) -> some View {
		Toggle(isOn: isOn) {
			HStack(spacing: 12) {
				Image(systemName: icon)
					.font(.system(size: 14, weight: .semibold))
					.foregroundStyle(.tint)
					.frame(width: 30, height: 30)
					.background {
						RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
							.fill(.tint)
							.opacity(Double(0.14))
					}
				
				VStack(alignment: .leading, spacing: 2) {
					Text(title)
						.font(.body)
						.foregroundStyle(.primary)
					Text(subtitle)
						.font(.caption)
						.foregroundStyle(.secondary)
						.lineLimit(2)
				}
			}
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 12)
	}
	
	private var statusAndDiagnosticsSection: some View {
		VStack(alignment: .leading, spacing: 8) {
			SettingsSectionHeader("Status & Diagnostics")
			
			SettingsCard {
				VStack(spacing: 0) {
					HStack(spacing: 14) {
						Image(systemName: "calendar.badge.clock")
							.font(.system(size: 18))
							.foregroundStyle(.tint)
							.frame(width: 24)
						
						VStack(alignment: .leading, spacing: 2) {
							Text("Scheduled Notifications")
								.font(.body)
							Text(statusSummaryText)
								.font(.caption)
								.foregroundStyle(.secondary)
						}
						
						Spacer()
						
						Text("\(notificationManager.pendingRequests.count)")
							.font(.subheadline.monospacedDigit())
							.foregroundStyle(.secondary)
					}
					.padding(.horizontal, 16)
					.padding(.vertical, 12)
					
					SettingsRowDivider()
					
					NavigationLink {
						NotificationDiagnosticsView(
							accountManager: accountManager,
							assetManager: assetManager,
							settings: settings
						)
					} label: {
						HStack(spacing: 14) {
							Image(systemName: "bell.and.waves.left.and.right")
								.font(.system(size: 18))
								.foregroundStyle(.tint)
								.frame(width: 24)
							
							Text("Testing & Diagnostics")
								.font(.body)
								.foregroundStyle(.primary)
							
							Spacer()
							
							Image(systemName: "chevron.right")
								.font(.caption.weight(.semibold))
								.foregroundStyle(.secondary)
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 14)
						.contentShape(Rectangle())
					}
					.buttonStyle(.tactileRow)
				}
			}
			
			SettingsFooter("Open Testing & Diagnostics to preview banners, send test notifications, or inspect the queue.")
		}
	}
	
	@ViewBuilder
	private var optionsSection: some View {
		let showLeadTime = settings.notifyBundleLeavingSoon || settings.notifyNightMarket || settings.notifyBattlePassEndingSoon
		let showAllAccounts = accountManager.storedAccounts.count > 1 && (settings.notifyWishlistMatch || settings.notifyNightMarket)
		
		VStack(alignment: .leading, spacing: 8) {
			SettingsSectionHeader("Options")
			
			SettingsCard {
				if showLeadTime {
					HStack(spacing: 14) {
						Image(systemName: "timer")
							.font(.system(size: 18))
							.foregroundStyle(.tint)
							.frame(width: 24)
						
						Text("Reminder Lead Time")
							.font(.body)
						
						Spacer(minLength: 8)
						
						Menu {
							ForEach(Self.leadTimeOptions, id: \.self) { hours in
								Button {
									settings.notificationLeadTimeHours = hours
								} label: {
									if settings.notificationLeadTimeHours == hours {
										Label(leadTimeLabel(for: hours), systemImage: "checkmark")
									} else {
										Text(leadTimeLabel(for: hours))
									}
								}
							}
						} label: {
							HStack(spacing: 5) {
								Text(leadTimeLabel(for: settings.notificationLeadTimeHours))
									.lineLimit(1)
								Image(systemName: "chevron.up.chevron.down")
									.font(.caption2.weight(.semibold))
							}
							.font(.subheadline.weight(.medium))
							.foregroundStyle(.tint)
							.fixedSize(horizontal: true, vertical: false)
						}
					}
					.padding(.horizontal, 16)
					.padding(.vertical, 10)
					
					SettingsRowDivider()
				}
				
				if showAllAccounts {
					Toggle(isOn: $settings.notifyAllAccounts) {
						HStack(spacing: 14) {
							Image(systemName: "person.2")
								.font(.system(size: 18))
								.foregroundStyle(.tint)
								.frame(width: 24)
							
							Text("Check All Signed-In Accounts")
								.font(.body)
						}
					}
					.padding(.horizontal, 16)
					.padding(.vertical, 12)
					
					SettingsRowDivider()
				}
				
				Toggle(isOn: $settings.quietHoursEnabled) {
					HStack(spacing: 14) {
						Image(systemName: "moon.zzz.fill")
							.font(.system(size: 18))
							.foregroundStyle(.tint)
							.frame(width: 24)
						
						Text("Quiet Hours")
							.font(.body)
					}
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 12)
				
				if settings.quietHoursEnabled {
					SettingsRowDivider()
					quietHourPickerRow(title: "Starts At", hour: $settings.quietHoursStartHour)
					SettingsRowDivider()
					quietHourPickerRow(title: "Ends At", hour: $settings.quietHoursEndHour)
				}
			}
			
			if settings.quietHoursEnabled {
				SettingsFooter("Delays scheduled and background notifications during \(formatHour(settings.quietHoursStartHour))–\(formatHour(settings.quietHoursEndHour)) until quiet hours end.")
			}
		}
	}
	
	private func quietHourPickerRow(title: LocalizedStringKey, hour: Binding<Int>) -> some View {
		HStack(spacing: 14) {
			Image(systemName: "clock")
				.font(.system(size: 18))
				.foregroundStyle(.tint)
				.frame(width: 24)
			
			Text(title)
				.font(.body)
			
			Spacer(minLength: 8)
			
			Menu {
				ForEach(Self.quietHourOptions, id: \.self) { candidate in
					Button {
						hour.wrappedValue = candidate
					} label: {
						if hour.wrappedValue == candidate {
							Label {
								Text(verbatim: formatHour(candidate))
							} icon: {
								Image(systemName: "checkmark")
							}
						} else {
							Text(verbatim: formatHour(candidate))
						}
					}
				}
			} label: {
				HStack(spacing: 5) {
					Text(verbatim: formatHour(hour.wrappedValue))
						.monospacedDigit()
					Image(systemName: "chevron.up.chevron.down")
						.font(.caption2.weight(.semibold))
				}
				.font(.subheadline.weight(.medium))
				.foregroundStyle(.tint)
			}
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 10)
	}
	
	private func formatHour(_ hour: Int) -> String {
		String(format: "%02d:00", ((hour % 24) + 24) % 24)
	}
	
	@ViewBuilder
	private var permissionStatusBanner: some View {
		if notificationManager.authorizationStatus == .denied {
			VStack(alignment: .leading, spacing: 10) {
				HStack(alignment: .top, spacing: 10) {
					Image(systemName: "bell.slash.fill")
						.foregroundStyle(.orange)
						.font(.subheadline)
					VStack(alignment: .leading, spacing: 4) {
						Text("Notifications Are Disabled in iOS")
							.font(.subheadline.weight(.semibold))
						Text("Turn on Allow Notifications in iOS Settings to receive store notifications.")
							.font(.footnote)
							.foregroundStyle(.secondary)
					}
				}
				
				Link(destination: URL(string: UIApplication.openSettingsURLString)!) {
					Text("Open iOS Settings")
						.font(.footnote.weight(.semibold))
						.foregroundStyle(.orange)
				}
			}
			.padding(14)
			.frame(maxWidth: .infinity, alignment: .leading)
			.background(Color.orange.opacity(Double(0.12)), in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
			.overlay {
				RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous)
					.strokeBorder(Color.orange.opacity(Double(0.25)), lineWidth: 0.5)
			}
		} else if notificationManager.authorizationStatus == .notDetermined && settings.anyStoreNotificationEnabled {
			HStack(spacing: 12) {
				Image(systemName: "bell.badge")
					.foregroundStyle(.tint)
					.font(.title3)
				VStack(alignment: .leading, spacing: 2) {
					Text("Permission Required")
						.font(.subheadline.weight(.semibold))
					Text("Grant permission so iOS can display your scheduled notifications.")
						.font(.caption)
						.foregroundStyle(.secondary)
				}
				Spacer()
				Button("Allow") {
					Task {
						let granted = await notificationManager.requestAuthorizationIfNeeded()
						if granted {
							await notificationManager.syncSchedules()
						}
					}
				}
				.buttonStyle(.borderedProminent)
				.controlSize(.small)
			}
			.padding(14)
			.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme)
		}
	}
	
	@ViewBuilder
	private var backgroundRefreshBanner: some View {
		if (settings.notifyWishlistMatch || settings.notifyNightMarket),
		   notificationManager.backgroundRefreshStatus != .available {
			HStack(alignment: .top, spacing: 10) {
				Image(systemName: "exclamationmark.triangle.fill")
					.foregroundStyle(.orange)
					.font(.subheadline)
				Text("""
				Background App Refresh is disabled (or Low Power Mode is on). \
				Enable it in iOS Settings for wishlist and Night Market notifications.
				""")
					.font(.footnote)
					.foregroundStyle(.secondary)
			}
			.padding(12)
			.frame(maxWidth: .infinity, alignment: .leading)
			.background(Color.orange.opacity(Double(0.12)), in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
			.overlay {
				RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
					.strokeBorder(Color.orange.opacity(Double(0.25)), lineWidth: 0.5)
			}
		}
	}
	
	private var statusSummaryText: String {
		let bundleCount = notificationManager.state.trackedBundles.count
		if let nextRefresh = notificationManager.state.lastKnownDailyRefreshDate, nextRefresh > Date() {
			let resetTime = nextRefresh.formatted(date: .omitted, time: .shortened)
			return bundleCount == 1
				? String(localized: "Next reset \(resetTime) · 1 tracked bundle")
				: String(localized: "Next reset \(resetTime) · \(bundleCount) tracked bundles")
		}
		return bundleCount == 1
			? String(localized: "1 tracked bundle · Open Live Store once to sync timers")
			: String(localized: "\(bundleCount) tracked bundles · Open Live Store once to sync timers")
	}
	
	private func leadTimeLabel(for hours: Int) -> String {
		if hours >= 48 && hours % 24 == 0 {
			let days = hours / 24
			return days == 1
				? String(localized: "1 day before")
				: String(localized: "\(days) days before")
		}
		return hours == 1
			? String(localized: "1 hour before")
			: String(localized: "\(hours) hours before")
	}
	
	private func handleToggleChanged(isOn: Bool) async {
		if isOn {
			let granted = await notificationManager.requestAuthorizationIfNeeded()
			if !granted {
				showingPermissionDeniedAlert = true
			}
		}
		await notificationManager.syncSchedules()
	}
}
