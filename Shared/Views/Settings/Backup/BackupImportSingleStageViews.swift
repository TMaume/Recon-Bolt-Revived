import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct BackupImportReadySummary {
	let knownDescriptors: [(BackupModuleDescriptor, BackupModuleKind)]
	let allKnownModules: Set<BackupModuleKind>
	let unknownModuleSummary: String?
	let selectablePlayers: [BackupSelectablePlayer]
	let allPlayerIDs: Set<User.ID>
}

struct BackupImportIdleView: View {
	let onChooseFiles: () -> Void
	
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	var body: some View {
		VStack(spacing: 16) {
			SettingsHeroCard(
				icon: "square.and.arrow.down",
				title: "Import .rbbackup",
				subtitle: "Select one backup file or multiple split archives at once."
			)
			
			Button(action: onChooseFiles) {
				Label("Choose Backup File(s)…", systemImage: "doc.on.doc.fill")
					.font(.headline)
					.foregroundStyle(.white)
					.frame(maxWidth: .infinity)
					.padding(.vertical, 14)
					.background(appAccent, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
			}
			.buttonStyle(.reconCardPress)
			
			HStack(alignment: .top, spacing: 12) {
				Image(systemName: "info.circle.fill")
					.font(.subheadline)
					.foregroundStyle(appAccent)
					.padding(.top, 2)
				
				VStack(alignment: .leading, spacing: 4) {
					Text("Single or Multi-File Import")
						.font(.subheadline.weight(.semibold))
					Text("Tap 1 file for a standard restore, or tap Select (top-right in Files) to pick multiple split backups and import them together.")
						.font(.caption)
						.foregroundStyle(.secondary)
				}
				Spacer(minLength: 0)
			}
			.padding(14)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
}

struct BackupImportProgressSkeletonView: View {
	let title: LocalizedStringKey
	let subtitle: LocalizedStringKey
	
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	var body: some View {
		VStack(spacing: 16) {
			HStack(spacing: 14) {
				ProgressView().tint(appAccent)
				VStack(alignment: .leading, spacing: 3) {
					Text(title).font(.headline)
					Text(subtitle).font(.footnote).foregroundStyle(.secondary)
				}
				Spacer(minLength: 0)
			}
			.padding(16)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			
			VStack(spacing: 16) {
				RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
					.fill(Color.secondaryGroupedBackground)
					.frame(height: 82)
				
				Capsule()
					.fill(Color.tertiaryGroupedBackground)
					.frame(height: 40)
				
				VStack(spacing: 0) {
					ForEach(0..<4, id: \.self) { index in
						HStack(spacing: 14) {
							RoundedRectangle(cornerRadius: 6, style: .continuous)
								.fill(Color.tertiaryGroupedBackground)
								.frame(width: 24, height: 24)
							VStack(alignment: .leading, spacing: 4) {
								Text("Category Placeholder").font(.body)
								Text("123 items • 12 MB").font(.caption)
							}
							Spacer()
							Capsule()
								.fill(Color.tertiaryGroupedBackground)
								.frame(width: 48, height: 28)
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 12)
						.reconGroupedRow(
							position: .forIndex(index, count: 4),
							radius: AppRadius.largeCard,
							colorScheme: colorScheme,
							dividerLeadingInset: 54
						)
					}
				}
			}
			.redacted(reason: .placeholder)
		}
	}
}

struct BackupImportTrustBanner: View {
	let archive: VerifiedBackupArchive
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		let isThisDevice = archive.trustStatus.isThisDevice
		let tint: Color = isThisDevice ? .valorantPositive : .valorantBlue
		let title = isThisDevice
			? String(localized: "Verified — Created on This Device")
			: String(localized: "Verified — Another Recon Bolt Device")
		
		VStack(alignment: .leading, spacing: 10) {
			HStack(spacing: 10) {
				Image(systemName: "checkmark.shield.fill")
					.font(.system(size: 24))
					.foregroundStyle(tint)
				
				VStack(alignment: .leading, spacing: 2) {
					Text(title).font(.headline)
					Text("Exported \(archive.manifest.createdAt.formatted(date: .abbreviated, time: .shortened)) • App v\(archive.manifest.appVersion)")
						.font(.caption)
						.foregroundStyle(.secondary)
				}
				Spacer()
			}
			
			HStack(spacing: 8) {
				Label(archive.trustStatus.fingerprint, systemImage: "key.horizontal")
					.font(.caption.monospaced())
					.foregroundStyle(.secondary)
				Spacer()
				if archive.isPasswordEncrypted {
					Label("Password Locked", systemImage: "lock.fill")
						.font(.caption2.weight(.semibold))
						.foregroundStyle(tint)
						.padding(.horizontal, 8)
						.padding(.vertical, 3)
						.background(tint.opacity(Double(0.14)), in: Capsule())
				}
			}
		}
		.padding(16)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: tint)
	}
}

struct BackupImportFailedView: View {
	let message: String
	let onChooseAnother: () -> Void
	let onClose: () -> Void
	
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	var body: some View {
		VStack(spacing: 16) {
			VStack(alignment: .leading, spacing: 10) {
				Image(systemName: "xmark.shield.fill")
					.font(.system(size: 32))
					.foregroundStyle(Color.valorantRed)
				
				Text("Import Blocked")
					.font(.title3.bold())
				
				Text(message)
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.fixedSize(horizontal: false, vertical: true)
			}
			.frame(maxWidth: .infinity, alignment: .leading)
			.padding(18)
			.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme, accentTint: .valorantRed)
			
			VStack(spacing: 12) {
				Button(action: onChooseAnother) {
					Label("Choose Another File…", systemImage: "folder")
						.font(.headline)
						.foregroundStyle(.white)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 14)
						.background(appAccent, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
				}
				.buttonStyle(.reconCardPress)
				
				Button(action: onClose) {
					Text("Close")
						.font(.headline)
						.foregroundStyle(.primary)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 14)
						.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme)
				}
				.buttonStyle(.reconCardPress)
			}
		}
	}
}

struct BackupImportPasswordView: View {
	let archive: VerifiedBackupArchive
	let errorMessage: String?
	@Binding var passwordInput: String
	let isUnlocking: Bool
	let onUnlock: () -> Void
	
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	var body: some View {
		VStack(spacing: 16) {
			BackupImportTrustBanner(archive: archive)
			
			VStack(alignment: .leading, spacing: 12) {
				Label("Password Required", systemImage: "lock.fill")
					.font(.headline)
				
				Text("This backup is password-protected. Enter the export password to unlock and verify its contents.")
					.font(.footnote)
					.foregroundStyle(.secondary)
				
				SecureField("Backup Password", text: $passwordInput)
					.textContentType(.password)
					.padding(.horizontal, 12)
					.padding(.vertical, 10)
					.background(Color.groupedBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
				
				if let errorMessage {
					HStack(spacing: 6) {
						Image(systemName: "exclamationmark.triangle.fill").font(.caption)
						Text(errorMessage).font(.caption)
					}
					.foregroundStyle(Color.valorantRed)
				}
				
				Button(action: onUnlock) {
					HStack {
						if isUnlocking { ProgressView().tint(.white) }
						Text(isUnlocking ? String(localized: "Unlocking…") : String(localized: "Unlock Backup"))
							.font(.headline)
					}
					.foregroundStyle(.white)
					.frame(maxWidth: .infinity)
					.padding(.vertical, 13)
					.background(
						(passwordInput.isEmpty || isUnlocking) ? Color.secondary.opacity(Double(0.35)) : appAccent,
						in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
					)
				}
				.buttonStyle(.reconCardPress)
				.disabled(passwordInput.isEmpty || isUnlocking)
			}
			.padding(16)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
}

struct BackupImportReadyView: View {
	let archive: VerifiedBackupArchive
	let summary: BackupImportReadySummary
	@Binding var importMode: BackupImportMode
	@Binding var selectedModules: Set<BackupModuleKind>
	@Binding var selectedPlayerIDs: Set<User.ID>
	let hasCurrentFileURL: Bool
	let onAddMoreBatchFiles: () -> Void
	
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	var body: some View {
		VStack(spacing: 16) {
			BackupImportTrustBanner(archive: archive)
			
			if let unknownSummary = summary.unknownModuleSummary {
				HStack(alignment: .top, spacing: 10) {
					Image(systemName: "exclamationmark.triangle.fill")
						.foregroundStyle(.orange)
						.font(.subheadline)
					Text(unknownSummary)
						.font(.footnote)
						.foregroundStyle(.secondary)
				}
				.padding(12)
				.frame(maxWidth: .infinity, alignment: .leading)
				.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: .orange)
			}
			
			importModeSection
			
			if summary.selectablePlayers.count > 1 {
				playersSection
			}
			
			modulesSection
			
			if hasCurrentFileURL {
				Button(action: onAddMoreBatchFiles) {
					Label("Add More Split Files (Batch)…", systemImage: "doc.on.doc")
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(appAccent)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 12)
						.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme)
				}
				.buttonStyle(.reconCardPress)
			}
		}
	}
	
	private var importModeSection: some View {
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("Import Mode", systemImage: "arrow.triangle.merge")
			
			ReconSegmentedBar(
				options: BackupImportMode.allCases,
				selection: $importMode,
				label: { mode in
					switch mode {
					case .merge: return String(localized: "Merge")
					case .replace: return String(localized: "Replace")
					}
				}
			)
			
			if importMode == .replace {
				HStack(alignment: .top, spacing: 8) {
					Image(systemName: "exclamationmark.triangle.fill")
						.foregroundStyle(Color.valorantRed)
						.font(.caption)
						.padding(.top, 2)
					Text(importMode.subtitle)
						.font(.caption)
						.foregroundStyle(Color.valorantRed)
				}
				.padding(12)
				.frame(maxWidth: .infinity, alignment: .leading)
				.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: .valorantRed)
			} else {
				SettingsFooter("\(importMode.subtitle)")
			}
		}
	}
	
	private var playersSection: some View {
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("Players in Backup", systemImage: "person.2.fill")
			
			NavigationLink {
				BackupPlayerPickerView(
					players: summary.selectablePlayers,
					initialSelectedPlayerIDs: selectedPlayerIDs,
					allPlayerIDs: summary.allPlayerIDs,
					persistenceMode: .importSession
				) { savedSelection in
					selectedPlayerIDs = savedSelection
				}
			} label: {
				HStack(spacing: 14) {
					Image(systemName: "person.2")
						.font(.system(size: 18))
						.foregroundStyle(appAccent)
						.frame(width: 24)
					Text("Players to Import")
						.font(.body)
						.foregroundStyle(.primary)
					Spacer()
					Group {
						if selectedPlayerIDs.count == summary.selectablePlayers.count {
							Text("All (\(summary.selectablePlayers.count))")
						} else {
							Text("\(selectedPlayerIDs.count) of \(summary.selectablePlayers.count)")
						}
					}
					.font(.body.monospacedDigit())
					.foregroundStyle(.secondary)
					Image(systemName: "chevron.right")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.secondary)
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 14)
				.contentShape(Rectangle())
				.reconGroupedRow(position: .single, radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
			.buttonStyle(.reconCardPress)
		}
	}
	
	private var modulesSection: some View {
		let allKnown = summary.allKnownModules
		let allSelected = selectedModules == allKnown
		return VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("Data in Archive", systemImage: "square.grid.2x2") {
				Button(allSelected ? String(localized: "Deselect All") : String(localized: "Select All")) {
					selectedModules = allSelected ? [] : allKnown
				}
				.font(.caption.weight(.semibold))
				.foregroundStyle(appAccent)
			}
			
			LazyVStack(spacing: 0) {
				ForEach(Array(summary.knownDescriptors.enumerated()), id: \.element.1.id) { index, pair in
					let (descriptor, kind) = pair
					Toggle(isOn: $selectedModules.contains(kind)) {
						HStack(spacing: 14) {
							Image(systemName: kind.icon)
								.font(.system(size: 18))
								.foregroundStyle(appAccent)
								.frame(width: 24)
							VStack(alignment: .leading, spacing: 2) {
								Text(kind.displayName).font(.body)
								let bytesStr = Int64(descriptor.uncompressedBytes).formatted(.byteCount(style: .file))
								Group {
									if descriptor.itemCount == 1 {
										Text("1 item • \(bytesStr)")
									} else {
										Text("\(descriptor.itemCount) items • \(bytesStr)")
									}
								}
								.font(.caption.monospacedDigit())
								.foregroundStyle(.secondary)
							}
						}
					}
					.tint(appAccent)
					.padding(.horizontal, 16)
					.padding(.vertical, 12)
					.reconGroupedRow(
						position: .forIndex(index, count: summary.knownDescriptors.count),
						radius: AppRadius.largeCard,
						colorScheme: colorScheme,
						dividerLeadingInset: 54
					)
				}
			}
		}
	}
}

struct BackupImportCompletedView: View {
	let summary: BackupImportSummary
	
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	var body: some View {
		let sortedEntries = summary.importedCounts.sorted { $0.key.displayName < $1.key.displayName }
		let modeLower = summary.mode.title.lowercased()
		
		VStack(spacing: 16) {
			if summary.totalImportedItems == 1 {
				SettingsHeroCard(
					icon: "checkmark.circle.fill",
					title: "Import Complete",
					subtitle: "Validated and restored 1 item using \(modeLower)."
				)
			} else {
				SettingsHeroCard(
					icon: "checkmark.circle.fill",
					title: "Import Complete",
					subtitle: "Validated and restored \(summary.totalImportedItems) items using \(modeLower)."
				)
			}
			
			if !sortedEntries.isEmpty {
				LazyVStack(spacing: 0) {
					ForEach(Array(sortedEntries.enumerated()), id: \.element.key.id) { index, entry in
						HStack(spacing: 12) {
							Image(systemName: entry.key.icon)
								.font(.system(size: 16))
								.foregroundStyle(appAccent)
								.frame(width: 22)
							Text(entry.key.displayName).font(.body)
							Spacer()
							Text("\(entry.value)")
								.font(.body.monospacedDigit())
								.foregroundStyle(.secondary)
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 12)
						.reconGroupedRow(
							position: .forIndex(index, count: sortedEntries.count),
							radius: AppRadius.largeCard,
							colorScheme: colorScheme,
							dividerLeadingInset: 50
						)
					}
				}
			}
		}
	}
}
