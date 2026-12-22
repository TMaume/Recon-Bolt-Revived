import ReconBoltWidgetCore
import SwiftUI
import UniformTypeIdentifiers

struct StorageView: View {
	@ObservedObject var accountManager: AccountManager
	let assetManager: AssetManager
	@ObservedObject var settings: AppSettings
	
	@EnvironmentObject private var bookmarkList: BookmarkList
	@EnvironmentObject private var presetManager: LoadoutPresetManager
	@Environment(\.backupStores) private var backupStores
	@StateObject private var storageManager = StorageManager()
	
	@State private var breakdown = StorageBreakdown()
	@State private var isLoaded = false
	@State private var reloadGeneration = 0
	
	@State private var isShowingImportPicker = false
	@State private var pickedImportFiles: ImportedBackupFiles?
	@State private var importPickerError: String?
	
	@State private var confirmRemoveAccounts = false
	@State private var confirmDeleteBookmarks = false
	@State private var confirmDeletePresets = false
	@State private var confirmResetSettings = false
	
	private struct ImportedBackupFiles: Identifiable {
		let id = UUID()
		let urls: [URL]
	}
	
	var body: some View {
		ScrollView {
			VStack(spacing: 16) {
				summaryCard
				
				SettingsCard {
					NavigationLink {
						AssetStorageView(assetManager: assetManager)
					} label: {
						HStack(spacing: 14) {
							Image(systemName: "cube")
								.font(.system(size: 18))
								.foregroundStyle(.tint)
								.frame(width: 24)
							
							Text("Game Assets")
								.font(.body)
								.foregroundStyle(.primary)
							
							Spacer()
							
							Text(breakdown.gameAssetsBytes, format: .byteCount(style: .file))
								.font(.body.monospacedDigit())
								.foregroundStyle(.secondary)
							
							Image(systemName: "chevron.right")
								.font(.caption.weight(.semibold))
								.foregroundStyle(.secondary)
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 14)
						.contentShape(Rectangle())
					}
					.buttonStyle(.tactileRow)
					
					SettingsRowDivider()
					
					NavigationLink {
						StorageManagementView(manager: storageManager, accountManager: accountManager)
							.withLoadErrorAlerts()
					} label: {
						HStack(spacing: 14) {
							Image(systemName: "internaldrive")
								.font(.system(size: 18))
								.foregroundStyle(.tint)
								.frame(width: 24)
							
							VStack(alignment: .leading, spacing: 2) {
								Text("Matches and Downloads")
									.font(.body)
									.foregroundStyle(.primary)
								
								Text(breakdown.matchesAndDownloadsBytes, format: .byteCount(style: .file))
									.font(.footnote.monospacedDigit())
									.foregroundStyle(.secondary)
							}
							
							Spacer()
							
							Image(systemName: "chevron.right")
								.font(.caption.weight(.semibold))
								.foregroundStyle(.secondary)
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 12)
						.contentShape(Rectangle())
					}
					.buttonStyle(.tactileRow)
					
					SettingsRowDivider()
					
					NavigationLink {
						MatchRetentionView(accountManager: accountManager, settings: settings)
					} label: {
						HStack(spacing: 14) {
							Image(systemName: "clock.badge.xmark")
								.font(.system(size: 18))
								.foregroundStyle(.tint)
								.frame(width: 24)
							
							Text("Auto-Delete Matches")
								.font(.body)
								.foregroundStyle(.primary)
							
							Spacer()
							
							Text(settings.matchRetentionLabel)
								.font(.body.monospacedDigit())
								.foregroundStyle(.secondary)
							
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
				
				VStack(alignment: .leading, spacing: 8) {
					SettingsSectionHeader("Backup & Transfer")
					
					SettingsCard {
						if let backupStores {
							NavigationLink {
								BackupExportView(stores: backupStores)
							} label: {
								HStack(spacing: 14) {
									Image(systemName: "square.and.arrow.up")
										.font(.system(size: 18))
										.foregroundStyle(.tint)
										.frame(width: 24)
									
									Text("Export Cached Data")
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
							
							SettingsRowDivider()
						}
						
						Button {
							isShowingImportPicker = true
						} label: {
							HStack(spacing: 14) {
								Image(systemName: "square.and.arrow.down")
									.font(.system(size: 18))
									.foregroundStyle(.tint)
									.frame(width: 24)
								
								Text("Import Backup (.rbbackup)")
									.font(.body)
									.foregroundStyle(.primary)
								
								Spacer()
							}
							.padding(.horizontal, 16)
							.padding(.vertical, 14)
							.contentShape(Rectangle())
						}
						.buttonStyle(.tactileRow)
					}
					
					SettingsFooter("Export cached matches, profiles, and personal data to a tamper-checked .rbbackup archive before reinstalling or switching builds. Riot login tokens are never exported.")
				}
				
				VStack(alignment: .leading, spacing: 8) {
					SettingsSectionHeader("Your Data")
					
					SettingsCard {
						destructiveCountRow(
							icon: "person.crop.circle.badge.minus",
							title: "Remove All Accounts",
							count: accountManager.storedAccounts.count
						) {
							confirmRemoveAccounts = true
						}
						
						SettingsRowDivider()
						
						destructiveCountRow(
							icon: "bookmark.slash",
							title: "Delete All Bookmarks",
							count: bookmarkList.bookmarks.count
						) {
							confirmDeleteBookmarks = true
						}
						
						SettingsRowDivider()
						
						destructiveCountRow(
							icon: "square.3.layers.3d.slash",
							title: "Delete Loadout Presets",
							count: presetManager.presets.count + presetManager.favoritesPresets.count
						) {
							confirmDeletePresets = true
						}
						
						SettingsRowDivider()
						
						Button(role: .destructive) {
							confirmResetSettings = true
						} label: {
							HStack(spacing: 14) {
								SettingsIconLabel(
									icon: "arrow.counterclockwise",
									title: "Reset App Settings",
									isDestructiveStyle: true
								)
								
								Spacer()
							}
							.padding(.horizontal, 16)
							.padding(.vertical, 14)
							.contentShape(Rectangle())
						}
						.buttonStyle(.tactileRow)
					}
					
					SettingsFooter("Recon Bolt keeps them only on this device and does not back them up to iCloud. Deleting Recon Bolt deletes them too.")
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Storage and Data")
		.navigationBarTitleDisplayMode(.inline)
		.task(id: reloadGeneration) {
			await reloadBreakdown()
		}
		.confirmationDialog("Remove All Accounts?", isPresented: $confirmRemoveAccounts, titleVisibility: .visible) {
			Button("Remove All Accounts", role: .destructive) {
				accountManager.clear()
				reloadGeneration &+= 1
			}
		} message: {
			Text("Signs out of all Riot accounts stored on this device.")
		}
		.confirmationDialog("Delete All Bookmarks?", isPresented: $confirmDeleteBookmarks, titleVisibility: .visible) {
			Button("Delete All Bookmarks", role: .destructive) {
				bookmarkList.clearAll()
				reloadGeneration &+= 1
			}
		} message: {
			Text("Removes all bookmarked players from your list.")
		}
		.confirmationDialog("Delete Loadout Presets?", isPresented: $confirmDeletePresets, titleVisibility: .visible) {
			Button("Delete Loadout Presets", role: .destructive) {
				presetManager.deleteAll()
				reloadGeneration &+= 1
			}
		} message: {
			Text("Deletes all saved loadout presets from this device.")
		}
		.confirmationDialog("Reset App Settings?", isPresented: $confirmResetSettings, titleVisibility: .visible) {
			Button("Reset App Settings", role: .destructive) {
				settings.resetAll()
			}
		} message: {
			Text("Restores all interface, sign-in, accent color, and auto-delete preferences to their defaults.")
		}
		.fileImporter(
			isPresented: $isShowingImportPicker,
			allowedContentTypes: [.reconBoltBackup, .data],
			allowsMultipleSelection: true
		) { result in
			switch result {
			case .success(let urls):
				if !urls.isEmpty {
					pickedImportFiles = ImportedBackupFiles(urls: urls)
				}
			case .failure(let error):
				importPickerError = error.localizedDescription
			}
		}
		.sheet(item: $pickedImportFiles) { item in
			if let backupStores {
				NavigationStack {
					BackupImportView(stores: backupStores, initialURLs: item.urls) {
						reloadGeneration &+= 1
					}
				}
			}
		}
		.alert("Could Not Open File", isPresented: Binding(
			get: { importPickerError != nil },
			set: { if !$0 { importPickerError = nil } }
		)) {
			Button("OK", role: .cancel) {}
		} message: {
			if let importPickerError {
				Text(importPickerError)
			}
		}
	}
	
	private var summaryCard: some View {
		SettingsCard {
			VStack(alignment: .leading, spacing: 12) {
				VStack(alignment: .leading, spacing: 2) {
					Text(breakdown.totalBytes, format: .byteCount(style: .file))
						.font(.title2.bold().monospacedDigit())
						.opacity(isLoaded ? 1 : Double(0.6))
					
					Text("Used by Recon Bolt on this device")
						.font(.subheadline)
						.foregroundStyle(.secondary)
				}
				
				storageBar
				
				VStack(alignment: .leading, spacing: 6) {
					HStack(spacing: 14) {
						legendItem(color: .blue, title: "Game Assets")
						legendItem(color: .orange, title: "Matches")
						legendItem(color: .cyan, title: "Player Profiles")
					}
					HStack(spacing: 14) {
						legendItem(color: .purple, title: "Cached Images")
						legendItem(color: .valorantRed, title: "Only on This Device")
					}
				}
			}
			.padding(16)
		}
	}
	
	private var storageBar: some View {
		let segments: [(bytes: Int64, color: Color)] = [
			(breakdown.gameAssetsBytes, .blue),
			(breakdown.matchesBytes, .orange),
			(breakdown.playerProfilesBytes, .cyan),
			(breakdown.cachedImagesBytes, .purple),
			(breakdown.deviceOnlyBytes, .valorantRed),
		]
		let total = max(1, breakdown.totalBytes)
		
		return GeometryReader { geo in
			let nonZero = segments.filter { $0.bytes > 0 }
			if nonZero.isEmpty {
				Capsule()
					.fill(Color.secondary.opacity(Double(0.22)))
			} else {
				let spacing: CGFloat = 2
				let totalSpacing = spacing * CGFloat(max(0, nonZero.count - 1))
				let usableWidth = max(0, geo.size.width - totalSpacing)
				let minSeg: CGFloat = min(4, usableWidth / CGFloat(max(1, nonZero.count)))
				let remainingWidth = max(0, usableWidth - minSeg * CGFloat(nonZero.count))
				
				HStack(spacing: spacing) {
					ForEach(Array(nonZero.enumerated()), id: \.offset) { _, seg in
						let fraction = CGFloat(seg.bytes) / CGFloat(total)
						Rectangle()
							.fill(seg.color)
							.frame(width: minSeg + remainingWidth * fraction)
					}
				}
				.frame(maxWidth: .infinity, alignment: .leading)
				.background(Color.secondary.opacity(Double(0.18)))
				.clipShape(Capsule())
			}
		}
		.frame(height: 14)
	}
	
	private func legendItem(color: Color, title: LocalizedStringKey) -> some View {
		HStack(spacing: 6) {
			Circle()
				.fill(color)
				.frame(width: 7, height: 7)
			Text(title)
				.font(.caption)
				.foregroundStyle(.secondary)
				.lineLimit(1)
		}
	}
	
	private func destructiveCountRow(
		icon: String,
		title: LocalizedStringKey,
		count: Int,
		action: @escaping () -> Void
	) -> some View {
		let isDisabled = count == 0
		return Button(role: .destructive, action: action) {
			HStack(spacing: 14) {
				SettingsIconLabel(
					icon: icon,
					title: title,
					isDestructiveStyle: true,
					isDisabledAppearance: isDisabled
				)
				
				Spacer()
				
				Text("\(count)")
					.font(.body.monospacedDigit())
					.foregroundStyle(.secondary)
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 14)
			.contentShape(Rectangle())
		}
		.buttonStyle(.tactileRow)
		.disabled(isDisabled)
	}
	
	@MainActor
	private func reloadBreakdown() async {
		breakdown = await StorageBreakdown.compute(assetManager: assetManager)
		isLoaded = true
	}
}
