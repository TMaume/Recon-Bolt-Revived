import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct PlayerSettingsSnapshotsView: View {
	@EnvironmentObject private var snapshotStore: PlayerSettingsSnapshotStore
	@EnvironmentObject private var accountManager: AccountManager
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var currentSettings: PlayerSettings?
	@State private var isLoadingCloud = false
	@State private var cloudError: String?
	@State private var showingSavePrompt = false
	@State private var newSnapshotTitle = ""
	@State private var statusBanner: String?
	@State private var isEditing = false
	
	private var accountID: User.ID? {
		accountManager.activeAccount?.id
	}
	
	var body: some View {
		let snapshots = snapshotStore.snapshots(for: accountID)
		
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 18) {
				cloudPreferencesSection
				
				if let statusBanner {
					HStack(spacing: 10) {
						Image(systemName: "checkmark.circle.fill")
							.foregroundStyle(Color.valorantPositive)
						Text(statusBanner)
							.font(.subheadline.weight(.medium))
						Spacer()
						Button {
							self.statusBanner = nil
						} label: {
							Image(systemName: "xmark.circle.fill")
								.foregroundStyle(.secondary)
						}
						.buttonStyle(.plain)
						.accessibilityLabel("Dismiss")
					}
					.padding(14)
					.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme, accentTint: .valorantPositive)
				}
				
				VStack(alignment: .leading, spacing: 8) {
					ReconSectionHeader("Saved Snapshots", systemImage: "clock.arrow.circlepath") {
						Text("\(snapshots.count)")
							.font(.caption.weight(.bold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
					
					if snapshots.isEmpty {
						Text("No saved snapshots yet. Pull to fetch from Riot Cloud and save a backup.")
							.font(.subheadline)
							.foregroundStyle(.secondary)
							.frame(maxWidth: .infinity, alignment: .leading)
							.padding(16)
							.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
					} else {
						LazyVStack(spacing: 10) {
							ForEach(snapshots) { snapshot in
								HStack(spacing: 10) {
									if isEditing {
										Button(role: .destructive) {
											withAnimation {
												snapshotStore.delete(id: snapshot.id)
											}
										} label: {
											Image(systemName: "minus.circle.fill")
												.font(.title3)
												.foregroundStyle(Color.valorantRed)
										}
										.buttonStyle(.reconCardPress)
									}
									
									VStack(spacing: 10) {
										NavigationLink {
											PlayerSettingsSnapshotDetailView(
												snapshot: snapshot,
												accountID: accountID,
												onRestored: { title in
													currentSettings = PlayerSettings(data: snapshot.rawData)
													statusBanner = String(localized: "Restored \"\(title)\" to Riot Cloud.")
												}
											)
										} label: {
											HStack(spacing: 12) {
												Image(systemName: "doc.text.fill")
													.font(.system(size: 14, weight: .bold))
													.foregroundStyle(Color.accentColor)
													.frame(width: 34, height: 34)
													.background(Color.accentColor.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
												
												VStack(alignment: .leading, spacing: 3) {
													Text(snapshot.title)
														.font(.headline.weight(.bold))
														.foregroundStyle(.primary)
														.lineLimit(1)
													Text("\(snapshot.createdAt.formatted(date: .abbreviated, time: .shortened)) • \(ByteCountFormatter.string(fromByteCount: Int64(snapshot.rawData.utf8.count), countStyle: .file))")
														.font(.caption.monospacedDigit())
														.foregroundStyle(.secondary)
												}
												
												Spacer()
												
												Image(systemName: "chevron.right")
													.font(.caption.weight(.semibold))
													.foregroundStyle(.tertiary)
											}
											.contentShape(Rectangle())
										}
										.buttonStyle(.plain)
										
										NavigationLink {
											if let parsed = try? PlayerSettingsPayloadCodec.parse(snapshot.rawData) {
												PlayerSettingsInspectorView(
													parsed: parsed,
													subtitleNote: String(localized: "Snapshot • \(snapshot.title)")
												)
											} else {
												Text("Could not parse snapshot payload.")
													.foregroundStyle(.secondary)
													.padding()
											}
										} label: {
											HStack(spacing: 8) {
												Image(systemName: "magnifyingglass")
												Text("Inspect Snapshot Settings")
													.font(.subheadline.weight(.semibold))
											}
											.foregroundStyle(Color.accentColor)
											.frame(maxWidth: .infinity)
											.padding(.vertical, 10)
											.background(Color.accentColor.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
										}
										.buttonStyle(.reconCardPress)
									}
									.padding(14)
									.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
									.contextMenu {
										Button(role: .destructive) {
											withAnimation {
												snapshotStore.delete(id: snapshot.id)
											}
										} label: {
											Label("Delete", systemImage: "trash")
										}
									}
								}
							}
						}
					}
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Player Settings")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			if !snapshots.isEmpty {
				ToolbarItem(placement: .navigationBarTrailing) {
					Button(isEditing ? String(localized: "Done") : String(localized: "Edit")) {
						withAnimation(.easeInOut(duration: Double(0.2))) {
							isEditing.toggle()
						}
					}
				}
			}
		}
		.refreshable {
			await fetchCloudSettings()
		}
		.task {
			if currentSettings == nil {
				await fetchCloudSettings()
			}
		}
		.alert("Save Settings Snapshot", isPresented: $showingSavePrompt) {
			TextField("Snapshot Title", text: $newSnapshotTitle)
			Button("Save") {
				if let currentSettings {
					snapshotStore.addSnapshot(
						title: newSnapshotTitle,
						rawData: currentSettings.data,
						accountID: accountID
					)
				}
			}
			Button("Cancel", role: .cancel) {}
		}
	}
	
	@ViewBuilder
	private var cloudPreferencesSection: some View {
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("Riot Cloud Preferences", systemImage: "icloud.fill")
			
			VStack(alignment: .leading, spacing: 14) {
				if isLoadingCloud {
					HStack(spacing: 10) {
						ProgressView()
						Text("Checking Riot cloud settings...")
							.font(.subheadline)
							.foregroundStyle(.secondary)
					}
					.frame(maxWidth: .infinity, alignment: .leading)
					.padding(.vertical, 8)
				} else if let currentSettings {
					cloudReadyContent(for: currentSettings)
				} else if let cloudError {
					VStack(alignment: .leading, spacing: 10) {
						Text("Unavailable")
							.font(.headline)
							.foregroundStyle(.orange)
						Text(cloudError)
							.font(.caption)
							.foregroundStyle(.secondary)
						Button {
							Task { await fetchCloudSettings() }
						} label: {
							Label("Retry", systemImage: "arrow.clockwise")
								.font(.subheadline.weight(.semibold))
								.foregroundStyle(.white)
								.padding(.horizontal, 14)
								.padding(.vertical, 8)
								.background(Color.accentColor, in: Capsule())
						}
						.buttonStyle(.reconCardPress)
					}
				}
			}
			.padding(16)
			.frame(maxWidth: .infinity, alignment: .leading)
			.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme, accentTint: .accentColor)
			
			SettingsFooter("Back up your VALORANT PC keybinds, sensitivity, crosshair profiles, and video preferences stored on Riot's servers, or restore a previous snapshot.")
		}
	}
	
	@ViewBuilder
	private func cloudReadyContent(for settings: PlayerSettings) -> some View {
		let sizeText = ByteCountFormatter.string(fromByteCount: Int64(settings.data.utf8.count), countStyle: .file)
		
		HStack(spacing: 12) {
			Image(systemName: "checkmark.icloud.fill")
				.font(.system(size: 18, weight: .bold))
				.foregroundStyle(Color.accentColor)
				.frame(width: 40, height: 40)
				.background(Color.accentColor.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
			
			VStack(alignment: .leading, spacing: 2) {
				Text("Cloud Settings Ready")
					.font(.headline.weight(.bold))
				Text("Size: \(sizeText) • Type: \(settings.type)")
					.font(.caption.monospacedDigit())
					.foregroundStyle(.secondary)
			}
		}
		
		NavigationLink {
			if let parsed = try? PlayerSettingsPayloadCodec.parse(settings.data) {
				PlayerSettingsInspectorView(
					parsed: parsed,
					subtitleNote: String(localized: "PC Settings")
				)
			} else {
				Text("Could not parse cloud settings payload.")
					.foregroundStyle(.secondary)
					.padding()
			}
		} label: {
			HStack(spacing: 8) {
				Image(systemName: "magnifyingglass")
				Text("Inspect Cloud Settings")
					.font(.subheadline.weight(.semibold))
			}
			.foregroundStyle(Color.accentColor)
			.frame(maxWidth: .infinity)
			.padding(.vertical, 12)
			.background(Color.accentColor.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
		}
		.buttonStyle(.reconCardPress)
		
		Button {
			newSnapshotTitle = String(localized: "Backup \(Date().formatted(date: .abbreviated, time: .shortened))")
			showingSavePrompt = true
		} label: {
			HStack(spacing: 8) {
				Image(systemName: "square.and.arrow.down")
				Text("Save Current Cloud Settings Snapshot")
					.font(.subheadline.weight(.semibold))
			}
			.foregroundStyle(.white)
			.frame(maxWidth: .infinity)
			.padding(.vertical, 12)
			.background(Color.accentColor, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
		}
		.buttonStyle(.reconCardPress)
	}
	
	private func fetchCloudSettings() async {
		guard let client = accountManager.activeAccount?.client else {
			cloudError = String(localized: "Sign in to access Riot cloud settings.")
			return
		}
		isLoadingCloud = true
		cloudError = nil
		defer { isLoadingCloud = false }
		
		do {
			currentSettings = try await client.getPlayerSettings()
		} catch {
			cloudError = error.localizedDescription
		}
	}
}

private struct PlayerSettingsSnapshotDetailView: View {
	@EnvironmentObject private var snapshotStore: PlayerSettingsSnapshotStore
	@Environment(\.valorantLoad) private var load
	@Environment(\.colorScheme) private var colorScheme
	
	var snapshot: PlayerSettingsSnapshot
	var accountID: User.ID?
	var onRestored: (String) -> Void
	
	@State private var isConfirmingRestore = false
	@State private var isShowingRenameAlert = false
	@State private var renameText = ""
	@State private var copiedRawData = false
	@State private var restoredBanner: String?
	
	private var activeSnapshot: PlayerSettingsSnapshot {
		snapshotStore.snapshots(for: accountID).first { $0.id == snapshot.id } ?? snapshot
	}
	
	var body: some View {
		let current = activeSnapshot
		let sizeString = ByteCountFormatter.string(fromByteCount: Int64(current.rawData.utf8.count), countStyle: .file)
		
		ScrollView {
			VStack(alignment: .leading, spacing: 18) {
				if let restoredBanner {
					HStack(spacing: 10) {
						Image(systemName: "checkmark.circle.fill")
							.foregroundStyle(Color.valorantPositive)
						Text(restoredBanner)
							.font(.subheadline.weight(.medium))
						Spacer()
						Button {
							self.restoredBanner = nil
						} label: {
							Image(systemName: "xmark.circle.fill")
								.foregroundStyle(.secondary)
						}
						.buttonStyle(.plain)
						.accessibilityLabel("Dismiss")
					}
					.padding(14)
					.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme, accentTint: .valorantPositive)
				}
				
				HStack(spacing: 10) {
					ReconMetricTile(
						icon: "calendar",
						title: "Saved",
						value: current.createdAt.formatted(date: .abbreviated, time: .omitted),
						subtitle: current.createdAt.formatted(date: .omitted, time: .shortened)
					)
					
					ReconMetricTile(
						icon: "doc.text.fill",
						title: "Payload Size",
						value: sizeString,
						iconColor: .valorantBlue,
						ambientTint: .valorantBlue
					)
				}
				
				SettingsCard {
					Button {
						isConfirmingRestore = true
					} label: {
						HStack {
							SettingsIconLabel(icon: "icloud.and.arrow.up", title: "Restore to Riot Cloud")
							Spacer()
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 13)
						.contentShape(Rectangle())
					}
					.buttonStyle(.reconCardPress)
					
					SettingsRowDivider()
					
					Button {
						renameText = current.title
						isShowingRenameAlert = true
					} label: {
						HStack {
							SettingsIconLabel(icon: "pencil", title: "Rename Snapshot")
							Spacer()
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 13)
						.contentShape(Rectangle())
					}
					.buttonStyle(.reconCardPress)
				}
				
				VStack(alignment: .leading, spacing: 8) {
					ReconSectionHeader("Raw Preview", systemImage: "curlybraces")
					
					VStack(alignment: .leading, spacing: 12) {
						Text(String(current.rawData.prefix(600)))
							.font(.system(.caption2, design: .monospaced))
							.foregroundStyle(.secondary)
							.frame(maxWidth: .infinity, alignment: .leading)
							.padding(12)
							.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
						
						Button {
							UIPasteboard.general.string = current.rawData
							copiedRawData = true
						} label: {
							HStack(spacing: 6) {
								Image(systemName: copiedRawData ? "checkmark" : "doc.on.doc")
								Text(copiedRawData ? LocalizedStringKey("Copied Raw Data") : LocalizedStringKey("Copy Raw Data"))
							}
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(copiedRawData ? Color.valorantPositive : Color.accentColor)
							.padding(.horizontal, 14)
							.padding(.vertical, 8)
							.background((copiedRawData ? Color.valorantPositive : Color.accentColor).opacity(Double(0.14)), in: Capsule())
						}
						.buttonStyle(.reconCardPress)
					}
					.padding(14)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle(current.title)
		.navigationBarTitleDisplayMode(.inline)
		.alert("Rename Snapshot", isPresented: $isShowingRenameAlert) {
			TextField("Title", text: $renameText)
			Button("Save") {
				snapshotStore.rename(id: current.id, to: renameText)
			}
			Button("Cancel", role: .cancel) {}
		}
		.confirmationDialog(
			"Restore Settings to Riot Cloud?",
			isPresented: $isConfirmingRestore,
			titleVisibility: .visible
		) {
			Button("Restore Snapshot", role: .destructive) {
				Task {
					await load { client in
						try await client.savePlayerSettings(current.rawData)
						restoredBanner = String(localized: "Restored \"\(current.title)\" to Riot Cloud.")
						onRestored(current.title)
					}
				}
			}
			Button("Cancel", role: .cancel) {}
		} message: {
			Text("This will overwrite your active Riot cloud settings with \"\(current.title)\".")
		}
	}
}
