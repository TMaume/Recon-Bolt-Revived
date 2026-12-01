import SwiftUI
import ValorantAPI

struct PlayerSettingsSnapshotsView: View {
	@EnvironmentObject private var snapshotStore: PlayerSettingsSnapshotStore
	@EnvironmentObject private var accountManager: AccountManager
	
	@State private var currentSettings: PlayerSettings?
	@State private var isLoadingCloud = false
	@State private var cloudError: String?
	@State private var showingSavePrompt = false
	@State private var newSnapshotTitle = ""
	@State private var statusBanner: String?
	
	private var accountID: User.ID? {
		accountManager.activeAccount?.id
	}
	
	var body: some View {
		let snapshots = snapshotStore.snapshots(for: accountID)
		
		List {
			Section {
				if isLoadingCloud {
					HStack(spacing: 10) {
						ProgressView()
						Text("Checking Riot cloud settings...")
							.font(.subheadline)
							.foregroundStyle(.secondary)
					}
				} else if let currentSettings {
					VStack(alignment: .leading, spacing: 6) {
						Text("Cloud Settings Ready")
							.font(.headline)
						Text("Size: \(ByteCountFormatter.string(fromByteCount: Int64(currentSettings.data.utf8.count), countStyle: .file)) • Type: \(currentSettings.type)")
							.font(.caption.monospacedDigit())
							.foregroundStyle(.secondary)
					}
					.padding(.vertical, 2)
					
					Button {
						newSnapshotTitle = "Backup \(Date().formatted(date: .abbreviated, time: .shortened))"
						showingSavePrompt = true
					} label: {
						Label("Save Current Cloud Settings Snapshot", systemImage: "square.and.arrow.down")
					}
				} else if let cloudError {
					VStack(alignment: .leading, spacing: 8) {
						Text("Unavailable")
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(.orange)
						Text(cloudError)
							.font(.caption)
							.foregroundStyle(.secondary)
						Button {
							Task { await fetchCloudSettings() }
						} label: {
							Label("Retry", systemImage: "arrow.clockwise")
								.font(.subheadline.weight(.medium))
						}
					}
				}
			} header: {
				Text("Riot Cloud Preferences")
			} footer: {
				Text("Back up your VALORANT PC keybinds, sensitivity, crosshair profiles, and video preferences stored on Riot's servers, or restore a previous snapshot.")
			}
			
			if let statusBanner {
				Section {
					HStack {
						Label(statusBanner, systemImage: "checkmark.circle.fill")
							.foregroundStyle(Color.valorantPositive)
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
				}
			}
			
			Section {
				if snapshots.isEmpty {
					Text("No saved snapshots yet. Pull to fetch from Riot Cloud and save a backup.")
						.foregroundStyle(.secondary)
				} else {
					ForEach(snapshots) { snapshot in
						NavigationLink {
							PlayerSettingsSnapshotDetailView(
								snapshot: snapshot,
								accountID: accountID,
								onRestored: { title in
									currentSettings = PlayerSettings(data: snapshot.rawData)
									statusBanner = "Restored \"\(title)\" to Riot Cloud."
								}
							)
						} label: {
							VStack(alignment: .leading, spacing: 4) {
								Text(snapshot.title)
									.font(.headline)
								Text("\(snapshot.createdAt.formatted(date: .abbreviated, time: .shortened)) • \(ByteCountFormatter.string(fromByteCount: Int64(snapshot.rawData.utf8.count), countStyle: .file))")
									.font(.caption.monospacedDigit())
									.foregroundStyle(.secondary)
							}
							.padding(.vertical, 2)
						}
						.swipeActions(edge: .trailing) {
							Button(role: .destructive) {
								snapshotStore.delete(id: snapshot.id)
							} label: {
								Label("Delete", systemImage: "trash")
							}
						}
					}
				}
			} header: {
				Text("Saved Snapshots (\(snapshots.count))")
					.monospacedDigit()
			}
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Player Settings")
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
	
	private func fetchCloudSettings() async {
		guard let client = accountManager.activeAccount?.client else {
			cloudError = "Sign in to access Riot cloud settings."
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
		
		List {
			if let restoredBanner {
				Section {
					HStack {
						Label(restoredBanner, systemImage: "checkmark.circle.fill")
							.foregroundStyle(Color.valorantPositive)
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
				}
			}
			
			Section {
				LabeledRow("Title", describing: current.title)
				LabeledRow("Saved", describing: current.createdAt.formatted(date: .abbreviated, time: .shortened))
				LabeledRow("Payload Size", describing: ByteCountFormatter.string(fromByteCount: Int64(current.rawData.utf8.count), countStyle: .file))
			}
			.monospacedDigit()
			
			Section {
				Button {
					isConfirmingRestore = true
				} label: {
					Label("Restore to Riot Cloud", systemImage: "icloud.and.arrow.up")
						.foregroundStyle(Color.accentColor)
				}
				
				Button {
					renameText = current.title
					isShowingRenameAlert = true
				} label: {
					Label("Rename Snapshot", systemImage: "pencil")
				}
			}
			
			Section {
				Text(String(current.rawData.prefix(600)))
					.font(.system(.caption2, design: .monospaced))
					.foregroundStyle(.secondary)
				
				Button {
					UIPasteboard.general.string = current.rawData
					copiedRawData = true
				} label: {
					Label(
						copiedRawData ? "Copied Raw Data" : "Copy Raw Data",
						systemImage: copiedRawData ? "checkmark" : "doc.on.doc"
					)
				}
			} header: {
				Text("Raw Preview")
			}
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle(current.title)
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
						restoredBanner = "Restored \"\(current.title)\" to Riot Cloud."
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
