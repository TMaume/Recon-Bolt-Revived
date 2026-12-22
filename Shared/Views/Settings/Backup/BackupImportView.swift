import ReconBoltWidgetCore
import SwiftUI
import CryptoKit
import UniformTypeIdentifiers
import ValorantAPI

struct BackupImportView: View {
	let stores: BackupStores
	let initialURLs: [URL]
	var onImportCompleted: (() -> Void)? = nil
	
	init(stores: BackupStores, initialURLs: [URL], onImportCompleted: (() -> Void)? = nil) {
		self.stores = stores
		self.initialURLs = initialURLs
		self.onImportCompleted = onImportCompleted
	}
	
	init(stores: BackupStores, initialURL: URL?, onImportCompleted: (() -> Void)? = nil) {
		self.stores = stores
		self.initialURLs = initialURL.map { [$0] } ?? []
		self.onImportCompleted = onImportCompleted
	}
	
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	
	private enum BatchFileStatus: Equatable {
		case pending
		case verifying
		case importing
		case succeeded(items: Int, modules: Int)
		case failed(String)
		
		var isDone: Bool {
			switch self {
			case .succeeded, .failed: return true
			default: return false
			}
		}
	}
	
	private struct BatchImportItem: Identifiable, Equatable {
		let id = UUID()
		let url: URL
		var filename: String { url.lastPathComponent }
		var status: BatchFileStatus = .pending
	}
	
	private enum Stage {
		case idle
		case verifying
		case verificationFailed(String)
		case needsPassword(VerifiedBackupArchive, error: String?)
		case ready(VerifiedBackupArchive, SymmetricKey?)
		case importing
		case completed(BackupImportSummary)
		case batchReady
		case batchImporting
		case batchCompleted
	}
	
	private struct ReadySummary {
		let knownDescriptors: [(BackupModuleDescriptor, BackupModuleKind)]
		let allKnownModules: Set<BackupModuleKind>
		let unknownModuleSummary: String?
		let selectablePlayers: [BackupSelectablePlayer]
		let allPlayerIDs: Set<User.ID>
	}
	
	@State private var stage: Stage = .verifying
	@State private var hasInitialized = false
	@State private var isShowingFileImporter = false
	@State private var passwordInput = ""
	@State private var isUnlocking = false
	@State private var cachedReadySummary: ReadySummary?
	@State private var unlockTask: Task<Void, Never>?
	@State private var importTask: Task<Void, Never>?
	
	@State private var selectedModules: Set<BackupModuleKind> = []
	@State private var selectedPlayerIDs: Set<User.ID> = []
	@State private var importMode: BackupImportMode = .merge
	@State private var isConfirmingReplace = false
	
	@State private var currentInspectedURL: URL?
	@State private var batchItems: [BatchImportItem] = []
	@State private var batchPassword = ""
	@State private var batchTotalImportedItems = 0
	@State private var isAppendingBatchFiles = false
	
	private var isBusy: Bool {
		if isUnlocking { return true }
		switch stage {
		case .verifying, .importing, .batchImporting: return true
		default: return false
		}
	}
	
	var body: some View {
		ScrollView {
			VStack(spacing: 16) {
				switch stage {
				case .idle:
					idleView
				case .verifying:
					progressCard(
						title: "Verifying Backup Integrity…",
						subtitle: "Checking SHA-256 hashes, HMAC, and device ECDSA signature."
					)
				case .verificationFailed(let message):
					verificationFailedView(message: message)
				case .needsPassword(let archive, let error):
					passwordPromptView(archive: archive, errorMessage: error)
				case .ready(let archive, let key):
					readyView(archive: archive, encryptionKey: key)
				case .importing:
					progressCard(
						title: "Validating & Importing Data…",
						subtitle: "Verifying plaintext checksums and sanity-checking records before writing."
					)
				case .completed(let summary):
					completedView(summary: summary)
				case .batchReady:
					batchReadyView
				case .batchImporting:
					batchProgressView(isFinished: false)
				case .batchCompleted:
					batchProgressView(isFinished: true)
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.interactiveDismissDisabled(isBusy)
		.navigationTitle("Import Backup")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .cancellationAction) {
				switch stage {
				case .completed, .importing, .batchImporting, .batchCompleted:
					EmptyView()
				default:
					Button("Cancel") {
						dismiss()
					}
				}
			}
		}
		.fileImporter(
			isPresented: $isShowingFileImporter,
			allowedContentTypes: [.reconBoltBackup, .data],
			allowsMultipleSelection: true
		) { result in
			switch result {
			case .success(let urls):
				handlePickedURLs(urls)
			case .failure(let error):
				isAppendingBatchFiles = false
				if case .idle = stage {
					stage = .verificationFailed(error.localizedDescription)
				}
			}
		}
		.task {
			guard !hasInitialized else { return }
			hasInitialized = true
			if initialURLs.count == 1 {
				await inspect(url: initialURLs[0])
			} else if initialURLs.count > 1 {
				handlePickedURLs(initialURLs)
			} else {
				stage = .idle
			}
		}
		.onDisappear {
			unlockTask?.cancel()
			unlockTask = nil
			importTask?.cancel()
			importTask = nil
		}
		.confirmationDialog(
			"Replace Existing Data?",
			isPresented: $isConfirmingReplace,
			titleVisibility: .visible
		) {
			Button("Replace & Import", role: .destructive) {
				if case .ready(let archive, let key) = stage {
					runImport(archive: archive, encryptionKey: key)
				}
			}
		} message: {
			Text("Existing local data for the selected categories will be replaced with the contents of this backup.")
		}
	}
	
	private var idleView: some View {
		VStack(spacing: 16) {
			SettingsHeroCard(
				icon: "square.and.arrow.down",
				title: "Import .rbbackup",
				subtitle: "Select one backup file or multiple split archives at once."
			)
			
			Button {
				isAppendingBatchFiles = false
				isShowingFileImporter = true
			} label: {
				Label("Choose Backup File(s)…", systemImage: "doc.on.doc.fill")
					.font(.headline)
					.foregroundStyle(.white)
					.frame(maxWidth: .infinity)
					.padding(.vertical, 14)
					.background(Color.accentColor, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
			}
			.buttonStyle(.plain)
			
			SettingsCard {
				HStack(alignment: .top, spacing: 12) {
					Image(systemName: "info.circle.fill")
						.font(.subheadline)
						.foregroundStyle(.tint)
						.padding(.top, 2)
					
					VStack(alignment: .leading, spacing: 4) {
						Text("Single or Multi-File Import")
							.font(.subheadline.weight(.semibold))
						Text("Tap 1 file for a standard restore, or tap Select (top-right in Files) to pick multiple split archives and import them sequentially.")
							.font(.caption)
							.foregroundStyle(.secondary)
					}
					Spacer(minLength: 0)
				}
				.padding(14)
			}
		}
	}
	
	private var batchReadyView: some View {
		VStack(spacing: 16) {
			if batchItems.count == 1 {
				SettingsHeroCard(
					icon: "doc.on.doc.fill",
					title: "Batch Import (1 File)",
					subtitle: "Files will be verified, decompressed, and merged sequentially one by one to keep memory usage low."
				)
			} else {
				SettingsHeroCard(
					icon: "doc.on.doc.fill",
					title: "Batch Import (\(batchItems.count) Files)",
					subtitle: "Files will be verified, decompressed, and merged sequentially one by one to keep memory usage low."
				)
			}
			
			VStack(alignment: .leading, spacing: 8) {
				SettingsSectionHeader("Queued Archives")
				
				SettingsCard {
					ForEach(Array(batchItems.enumerated()), id: \.element.id) { index, item in
						HStack(spacing: 12) {
							Text("\(index + 1)")
								.font(.caption.bold().monospacedDigit())
								.foregroundStyle(.tint)
								.frame(width: 22, height: 22)
								.background(Color.accentColor.opacity(Double(0.14)), in: Circle())
							
							Text(item.filename)
								.font(.subheadline)
								.lineLimit(1)
								.truncationMode(.middle)
							
							Spacer()
							
							Button {
								batchItems.removeAll { $0.id == item.id }
								if batchItems.isEmpty {
									stage = .idle
								}
							} label: {
								Image(systemName: "minus.circle.fill")
									.foregroundStyle(.secondary)
							}
							.buttonStyle(.plain)
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 11)
						
						if index < batchItems.count - 1 {
							SettingsRowDivider(leadingInset: 50)
						}
					}
					
					SettingsRowDivider()
					
					Button {
						isAppendingBatchFiles = true
						isShowingFileImporter = true
					} label: {
						HStack(spacing: 12) {
							Image(systemName: "plus.circle.fill")
								.foregroundStyle(.tint)
							Text("Add More Files…")
								.font(.subheadline.weight(.semibold))
								.foregroundStyle(.tint)
							Spacer()
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 12)
						.contentShape(Rectangle())
					}
					.buttonStyle(.plain)
				}
			}
			
			VStack(alignment: .leading, spacing: 8) {
				SettingsSectionHeader("Encryption (Optional)")
				
				SettingsCard {
					VStack(alignment: .leading, spacing: 8) {
						batchPasswordField(placeholder: "Shared Password (if encrypted)")
						
						Text("Leave blank if your backups are not password-protected. Multi-file imports always merge data.")
							.font(.caption)
							.foregroundStyle(.secondary)
					}
					.padding(16)
				}
			}
			
			Button {
				runBatchImport(onlyFailed: false)
			} label: {
				Group {
					if batchItems.count == 1 {
						Label("Import 1 File", systemImage: "square.and.arrow.down.on.square.fill")
					} else {
						Label("Import \(batchItems.count) Files", systemImage: "square.and.arrow.down.on.square.fill")
					}
				}
				.font(.headline)
					.foregroundStyle(.white)
					.frame(maxWidth: .infinity)
					.padding(.vertical, 15)
					.background(
						batchItems.isEmpty ? Color.secondary.opacity(Double(0.35)) : Color.accentColor,
						in: RoundedRectangle(cornerRadius: 16, style: .continuous)
					)
			}
			.buttonStyle(.plain)
			.disabled(batchItems.isEmpty)
		}
	}
	
	private func batchProgressView(isFinished: Bool) -> some View {
		let succeededCount = batchItems.filter {
			if case .succeeded = $0.status { return true }
			return false
		}.count
		let failedCount = batchItems.filter {
			if case .failed = $0.status { return true }
			return false
		}.count
		let doneCount = succeededCount + failedCount
		let totalCount = max(1, batchItems.count)
		let fraction = Double(doneCount) / Double(totalCount)
		
		return VStack(spacing: 16) {
			if isFinished {
				if failedCount == 0 {
					SettingsHeroCard(
						icon: "checkmark.seal.fill",
						title: "Batch Import Complete",
						subtitle: "\(succeededCount) passed, \(failedCount) failed • \(batchTotalImportedItems) total items imported."
					)
				} else {
					SettingsHeroCard(
						icon: "exclamationmark.triangle.fill",
						title: "Batch Import Finished with Errors",
						subtitle: "\(succeededCount) passed, \(failedCount) failed • \(batchTotalImportedItems) total items imported."
					)
				}
			} else {
				SettingsHeroCard(
					icon: "arrow.triangle.2.circlepath",
					title: "Importing \(min(doneCount + 1, batchItems.count)) of \(batchItems.count)…",
					subtitle: "Verifying, decompressing, and merging files sequentially."
				)
			}
			
			SettingsCard {
				VStack(alignment: .leading, spacing: 10) {
					ZStack(alignment: .leading) {
						Capsule()
							.fill(Color.secondary.opacity(Double(0.18)))
						HorizontalFillCapsuleShape(fraction: fraction, minWidth: 6)
							.fill(failedCount > 0 && isFinished ? Color.orange : Color.accentColor)
					}
					.frame(height: 8)
					
					HStack(spacing: 16) {
						batchCounterPill(label: "Passed", count: succeededCount, tint: Color.valorantPositive)
						batchCounterPill(label: "Failed", count: failedCount, tint: Color.valorantRed)
						batchCounterPill(label: "Remaining", count: max(0, batchItems.count - doneCount), tint: .secondary)
						Spacer()
					}
				}
				.padding(16)
			}
			
			VStack(alignment: .leading, spacing: 8) {
				SettingsSectionHeader("File Status")
				
				SettingsCard {
					ForEach(Array(batchItems.enumerated()), id: \.element.id) { index, item in
						batchItemRow(item: item)
						if index < batchItems.count - 1 {
							SettingsRowDivider(leadingInset: 50)
						}
					}
				}
			}
			
			if isFinished {
				VStack(spacing: 12) {
					if failedCount > 0 {
						SettingsCard {
							batchPasswordField(placeholder: "Password for encrypted files (if needed)")
								.padding(16)
						}
						
						Button {
							runBatchImport(onlyFailed: true)
						} label: {
							Label("Retry Failed Files (\(failedCount))", systemImage: "arrow.clockwise")
								.font(.headline)
								.foregroundStyle(.tint)
								.frame(maxWidth: .infinity)
								.padding(.vertical, 14)
								.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
								.cardStroke(AppRadius.compactCard, colorScheme: colorScheme)
						}
						.buttonStyle(.plain)
					}
					
					Button {
						dismiss()
					} label: {
						Text("Done")
							.font(.headline)
							.foregroundStyle(.white)
							.frame(maxWidth: .infinity)
							.padding(.vertical, 14)
							.background(Color.accentColor, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
					}
					.buttonStyle(.plain)
				}
			}
		}
	}
	
	private func batchPasswordField(placeholder: LocalizedStringKey) -> some View {
		SecureField(placeholder, text: $batchPassword)
			.textContentType(.password)
			.padding(.horizontal, 12)
			.padding(.vertical, 10)
			.background(Color.groupedBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
	}
	
	private func batchCounterPill(label: LocalizedStringKey, count: Int, tint: Color) -> some View {
		HStack(spacing: 5) {
			Text("\(count)")
				.font(.subheadline.bold().monospacedDigit())
				.foregroundStyle(tint)
			Text(label)
				.font(.caption)
				.foregroundStyle(.secondary)
		}
	}
	
	private func batchItemRow(item: BatchImportItem) -> some View {
		HStack(alignment: .top, spacing: 12) {
			Group {
				switch item.status {
				case .pending:
					Image(systemName: "clock")
						.foregroundStyle(.tertiary)
				case .verifying, .importing:
					ProgressView()
				case .succeeded:
					Image(systemName: "checkmark.circle.fill")
						.foregroundStyle(Color.valorantPositive)
				case .failed:
					Image(systemName: "xmark.circle.fill")
						.foregroundStyle(Color.valorantRed)
				}
			}
			.frame(width: 22, height: 22)
			
			VStack(alignment: .leading, spacing: 3) {
				Text(item.filename)
					.font(.subheadline.weight(.medium))
					.lineLimit(1)
					.truncationMode(.middle)
				
				switch item.status {
				case .pending:
					Text("Waiting in queue…")
						.font(.caption)
						.foregroundStyle(.secondary)
				case .verifying:
					Text("Verifying integrity…")
						.font(.caption)
						.foregroundStyle(.tint)
				case .importing:
					Text("Decompressing & importing…")
						.font(.caption)
						.foregroundStyle(.tint)
				case .succeeded(let items, let modules):
					Group {
						if items == 1 && modules == 1 {
							Text("Imported 1 item across 1 category")
						} else if items == 1 {
							Text("Imported 1 item across \(modules) categories")
						} else if modules == 1 {
							Text("Imported \(items) items across 1 category")
						} else {
							Text("Imported \(items) items across \(modules) categories")
						}
					}
					.font(.caption.monospacedDigit())
					.foregroundStyle(Color.valorantPositive)
				case .failed(let message):
					Text(message)
						.font(.caption)
						.foregroundStyle(Color.valorantRed)
						.fixedSize(horizontal: false, vertical: true)
				}
			}
			
			Spacer(minLength: 0)
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 11)
	}
	
	private func progressCard(title: LocalizedStringKey, subtitle: LocalizedStringKey) -> some View {
		SettingsCard {
			HStack(spacing: 14) {
				ProgressView()
				VStack(alignment: .leading, spacing: 4) {
					Text(title)
						.font(.headline)
					Text(subtitle)
						.font(.footnote)
						.foregroundStyle(.secondary)
				}
				Spacer()
			}
			.padding(18)
		}
	}
	
	private func verificationFailedView(message: String) -> some View {
		VStack(spacing: 16) {
			VStack(alignment: .leading, spacing: 10) {
				Image(systemName: "xmark.shield.fill")
					.font(.system(size: 32))
					.foregroundStyle(Color.valorantRed)
				
				Text("Import Blocked")
					.font(.title3.bold())
					.foregroundStyle(.primary)
				
				Text(message)
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.fixedSize(horizontal: false, vertical: true)
			}
			.frame(maxWidth: .infinity, alignment: .leading)
			.padding(18)
			.background(Color.valorantRed.opacity(Double(0.12)), in: RoundedRectangle(cornerRadius: AppRadius.hero, style: .continuous))
			
			VStack(spacing: 12) {
				Button {
					isAppendingBatchFiles = false
					isShowingFileImporter = true
				} label: {
					Label("Choose Another File…", systemImage: "folder")
						.font(.headline)
						.foregroundStyle(.white)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 14)
						.background(Color.accentColor, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
				}
				.buttonStyle(.plain)
				
				Button {
					dismiss()
				} label: {
					Text("Close")
						.font(.headline)
						.foregroundStyle(.primary)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 14)
						.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
						.cardStroke(AppRadius.compactCard, colorScheme: colorScheme)
				}
				.buttonStyle(.plain)
			}
		}
	}
	
	private func passwordPromptView(archive: VerifiedBackupArchive, errorMessage: String?) -> some View {
		VStack(spacing: 16) {
			trustBanner(archive: archive)
			
			SettingsCard {
				VStack(alignment: .leading, spacing: 12) {
					Label("Password Required", systemImage: "lock.fill")
						.font(.headline)
					
					Text("This archive is encrypted with AES-256-GCM. Enter the export password to unlock and verify its contents.")
						.font(.footnote)
						.foregroundStyle(.secondary)
					
					SecureField("Backup Password", text: $passwordInput)
						.textContentType(.password)
						.padding(.horizontal, 12)
						.padding(.vertical, 10)
						.background(Color.groupedBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
					
					if let errorMessage {
						HStack(spacing: 6) {
							Image(systemName: "exclamationmark.triangle.fill")
								.font(.caption)
							Text(errorMessage)
								.font(.caption)
						}
						.foregroundStyle(Color.valorantRed)
					}
					
					Button {
						unlock(archive: archive)
					} label: {
						HStack {
							if isUnlocking {
								ProgressView()
									.tint(.white)
							}
							if isUnlocking {
								Text("Deriving Key…")
									.font(.headline)
							} else {
								Text("Unlock Backup")
									.font(.headline)
							}
						}
						.foregroundStyle(.white)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 13)
						.background(
							passwordInput.isEmpty || isUnlocking ? Color.secondary.opacity(Double(0.35)) : Color.accentColor,
							in: RoundedRectangle(cornerRadius: 12, style: .continuous)
						)
					}
					.buttonStyle(.plain)
					.disabled(passwordInput.isEmpty || isUnlocking)
				}
				.padding(16)
			}
		}
	}
	
	private nonisolated static func buildReadySummary(
		from archive: VerifiedBackupArchive,
		knownFriendIDs: Set<User.ID>
	) -> ReadySummary {
		let manifest = archive.manifest
		let knownDescriptors = manifest.modules.compactMap { descriptor -> (BackupModuleDescriptor, BackupModuleKind)? in
			guard let kind = descriptor.knownKind else { return nil }
			return (descriptor, kind)
		}
		let unknownModules = manifest.modules.filter { $0.knownKind == nil }
		let joinedUnknown = unknownModules.map(\.id).joined(separator: ", ")
		let unknownModuleSummary: String? = if unknownModules.isEmpty {
			nil
		} else if unknownModules.count == 1 {
			String(localized: "This archive contains 1 newer module (\(joinedUnknown)) not recognized by this version of Recon Bolt. It will be skipped.")
		} else {
			String(localized: "This archive contains \(unknownModules.count) newer modules (\(joinedUnknown)) not recognized by this version of Recon Bolt. They will be skipped.")
		}
		
		var sortablePlayers: [(player: BackupSelectablePlayer, sortKey: String)] = []
		sortablePlayers.reserveCapacity(manifest.players.count)
		var allIDs: Set<User.ID> = []
		allIDs.reserveCapacity(manifest.players.count)
		
		for summary in manifest.players {
			let isFriend = (summary.role == .cached) && knownFriendIDs.contains(summary.id)
			let selectable = BackupSelectablePlayer(
				id: summary.id,
				gameName: summary.gameName,
				tagLine: summary.tagLine,
				role: summary.role,
				isFriend: isFriend,
				matchCount: summary.matchCount,
				estimatedBytes: nil
			)
			let sortKey = selectable.displayName.folding(
				options: [.caseInsensitive, .diacriticInsensitive],
				locale: .current
			)
			sortablePlayers.append((selectable, sortKey))
			allIDs.insert(summary.id)
		}
		
		sortablePlayers.sort { lhs, rhs in
			if lhs.player.displayGroup != rhs.player.displayGroup {
				return lhs.player.displayGroup < rhs.player.displayGroup
			}
			if lhs.player.matchCount != rhs.player.matchCount {
				return lhs.player.matchCount > rhs.player.matchCount
			}
			return lhs.sortKey < rhs.sortKey
		}
		
		return ReadySummary(
			knownDescriptors: knownDescriptors,
			allKnownModules: Set(knownDescriptors.map(\.1)),
			unknownModuleSummary: unknownModuleSummary,
			selectablePlayers: sortablePlayers.map(\.player),
			allPlayerIDs: allIDs
		)
	}
	
	private func readyView(archive: VerifiedBackupArchive, encryptionKey: SymmetricKey?) -> some View {
		let summary = cachedReadySummary ?? Self.buildReadySummary(from: archive, knownFriendIDs: [])
		let knownDescriptors = summary.knownDescriptors
		let selectablePlayers = summary.selectablePlayers
		let hasPlayerScopedModules = knownDescriptors.contains { $0.1.isPlayerScoped && selectedModules.contains($0.1) }
		let canImport = !selectedModules.isEmpty && (!hasPlayerScopedModules || !selectedPlayerIDs.isEmpty || summary.allPlayerIDs.isEmpty)
		
		return VStack(spacing: 16) {
			trustBanner(archive: archive)
			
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
				.background(Color.orange.opacity(Double(0.12)), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
			}
			
			VStack(alignment: .leading, spacing: 8) {
				SettingsSectionHeader("Import Mode")
				
				SettingsCard {
					ForEach(Array(BackupImportMode.allCases.enumerated()), id: \.element.id) { index, mode in
						Button {
							importMode = mode
						} label: {
							HStack(alignment: .top, spacing: 12) {
								VStack(alignment: .leading, spacing: 2) {
									Text(mode.title)
										.font(.body)
										.foregroundStyle(.primary)
									Text(mode.subtitle)
										.font(.caption)
										.foregroundStyle(.secondary)
								}
								Spacer()
								if importMode == mode {
									Image(systemName: "checkmark")
										.font(.body.weight(.semibold))
										.foregroundStyle(.tint)
								}
							}
							.padding(.horizontal, 16)
							.padding(.vertical, 12)
							.contentShape(Rectangle())
						}
						.buttonStyle(.tactileRow)
						
						if index < BackupImportMode.allCases.count - 1 {
							SettingsRowDivider(leadingInset: 16)
						}
					}
				}
			}
			
			if selectablePlayers.count > 1 {
				VStack(alignment: .leading, spacing: 8) {
					SettingsSectionHeader("Players in Backup")
					
					SettingsCard {
						NavigationLink {
							BackupPlayerPickerView(
								players: selectablePlayers,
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
									.foregroundStyle(.tint)
									.frame(width: 24)
								
								Text("Players to Import")
									.font(.body)
									.foregroundStyle(.primary)
								
								Spacer()
								
								Group {
									if selectedPlayerIDs.count == selectablePlayers.count {
										Text("All (\(selectablePlayers.count))")
									} else {
										Text("\(selectedPlayerIDs.count) of \(selectablePlayers.count)")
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
						}
						.buttonStyle(.tactileRow)
					}
				}
			}
			
			VStack(alignment: .leading, spacing: 8) {
				HStack {
					SettingsSectionHeader("Data in Archive")
					Spacer()
					let allKnown = summary.allKnownModules
					Button(selectedModules == allKnown ? String(localized: "Deselect All") : String(localized: "Select All")) {
						if selectedModules == allKnown {
							selectedModules.removeAll()
						} else {
							selectedModules = allKnown
						}
					}
					.font(.caption.weight(.medium))
					.padding(.trailing, 8)
				}
				
				SettingsCard {
					ForEach(Array(knownDescriptors.enumerated()), id: \.element.1.id) { index, pair in
						let (descriptor, kind) = pair
						Toggle(isOn: $selectedModules.contains(kind)) {
							HStack(spacing: 14) {
								Image(systemName: kind.icon)
									.font(.system(size: 18))
									.foregroundStyle(.tint)
									.frame(width: 24)
								
								VStack(alignment: .leading, spacing: 2) {
									Text(kind.displayName)
										.font(.body)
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
						.padding(.horizontal, 16)
						.padding(.vertical, 12)
						
						if index < knownDescriptors.count - 1 {
							SettingsRowDivider()
						}
					}
				}
			}
			
			Button {
				if importMode == .replace {
					isConfirmingReplace = true
				} else {
					runImport(archive: archive, encryptionKey: encryptionKey)
				}
			} label: {
				Label(
					importMode == .replace ? String(localized: "Replace & Import Backup") : String(localized: "Merge & Import Backup"),
					systemImage: "square.and.arrow.down.fill"
				)
				.font(.headline)
				.foregroundStyle(.white)
				.frame(maxWidth: .infinity)
				.padding(.vertical, 15)
				.background(
					canImport ? (importMode == .replace ? Color.valorantRed : Color.accentColor) : Color.secondary.opacity(Double(0.35)),
					in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
				)
			}
			.buttonStyle(.plain)
			.disabled(!canImport)
			
			if let currentInspectedURL {
				Button {
					batchItems = [BatchImportItem(url: currentInspectedURL)]
					isAppendingBatchFiles = true
					isShowingFileImporter = true
				} label: {
					Label("Add More Split Files (Batch)…", systemImage: "doc.on.doc")
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.tint)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 12)
						.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
						.cardStroke(AppRadius.compactCard, colorScheme: colorScheme)
				}
				.buttonStyle(.plain)
			}
		}
	}
	
	private func trustBanner(archive: VerifiedBackupArchive) -> some View {
		let isThisDevice = archive.trustStatus.isThisDevice
		let accentColor: Color = isThisDevice ? .valorantPositive : .valorantBlue
		let title = isThisDevice
			? String(localized: "Verified — Signed by This Device")
			: String(localized: "Integrity Verified — Another Recon Bolt Device")
		
		return VStack(alignment: .leading, spacing: 10) {
			HStack(spacing: 10) {
				Image(systemName: "checkmark.shield.fill")
					.font(.system(size: 24))
					.foregroundStyle(accentColor)
				
				VStack(alignment: .leading, spacing: 2) {
					Text(title)
						.font(.headline)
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
					Label("AES-256-GCM", systemImage: "lock.fill")
						.font(.caption2.weight(.semibold))
						.foregroundStyle(accentColor)
						.padding(.horizontal, 8)
						.padding(.vertical, 3)
						.background(accentColor.opacity(Double(0.14)), in: Capsule())
				}
			}
		}
		.padding(16)
		.background(accentColor.opacity(Double(0.10)), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
	}
	
	private func completedView(summary: BackupImportSummary) -> some View {
		let sortedEntries = summary.importedCounts
			.sorted { $0.key.displayName < $1.key.displayName }
		
		return VStack(spacing: 16) {
			let modeLower = summary.mode.title.lowercased()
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
				SettingsCard {
					ForEach(Array(sortedEntries.enumerated()), id: \.element.key.id) { index, entry in
						HStack(spacing: 12) {
							Image(systemName: entry.key.icon)
								.font(.system(size: 16))
								.foregroundStyle(.tint)
								.frame(width: 22)
							
							Text(entry.key.displayName)
								.font(.body)
							
							Spacer()
							
							Text("\(entry.value)")
								.font(.body.monospacedDigit())
								.foregroundStyle(.secondary)
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 12)
						
						if index < sortedEntries.count - 1 {
							SettingsRowDivider()
						}
					}
				}
			}
			
			Button {
				dismiss()
			} label: {
				Text("Done")
					.font(.headline)
					.foregroundStyle(.white)
					.frame(maxWidth: .infinity)
					.padding(.vertical, 14)
					.background(Color.accentColor, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
			}
			.buttonStyle(.plain)
		}
	}
	
	private static func sortBatchURLComparator(_ lhsName: String, _ rhsName: String) -> Bool {
		let lhsIsCore = lhsName.localizedCaseInsensitiveContains("-Core")
		let rhsIsCore = rhsName.localizedCaseInsensitiveContains("-Core")
		if lhsIsCore != rhsIsCore {
			return lhsIsCore
		}
		return lhsName.localizedStandardCompare(rhsName) == .orderedAscending
	}
	
	private func handlePickedURLs(_ urls: [URL]) {
		guard !urls.isEmpty else {
			isAppendingBatchFiles = false
			return
		}
		let sorted = urls.sorted { Self.sortBatchURLComparator($0.lastPathComponent, $1.lastPathComponent) }
		
		if sorted.count == 1 && !isAppendingBatchFiles {
			Task { await inspect(url: sorted[0]) }
			return
		}
		
		if isAppendingBatchFiles {
			isAppendingBatchFiles = false
			let existingURLs = Set(batchItems.map(\.url))
			let newItems = sorted.filter { !existingURLs.contains($0) }.map { BatchImportItem(url: $0) }
			batchItems.append(contentsOf: newItems)
			batchItems.sort { Self.sortBatchURLComparator($0.filename, $1.filename) }
			stage = .batchReady
		} else {
			batchItems = sorted.map { BatchImportItem(url: $0) }
			stage = .batchReady
		}
	}
	
	private func runBatchImport(onlyFailed: Bool) {
		importTask?.cancel()
		if !onlyFailed {
			batchTotalImportedItems = 0
		}
		for idx in batchItems.indices {
			if onlyFailed {
				if case .failed = batchItems[idx].status {
					batchItems[idx].status = .pending
				}
			} else {
				batchItems[idx].status = .pending
			}
		}
		
		let candidatePassword = batchPassword
		stage = .batchImporting
		importTask = Task {
			defer { importTask = nil }
			var anySucceeded = false
			for idx in batchItems.indices {
				if Task.isCancelled { return }
				if onlyFailed, case .succeeded = batchItems[idx].status {
					continue
				}
				batchItems[idx].status = .verifying
				do {
					let archive = try await BackupService.inspectBackup(at: batchItems[idx].url)
					var key: SymmetricKey? = nil
					if archive.isPasswordEncrypted {
						guard !candidatePassword.isEmpty else {
							throw BackupError.wrongPassword
						}
						key = try await BackupService.unlockBackup(archive, password: candidatePassword)
					}
					batchItems[idx].status = .importing
					let knownModules = Set(archive.manifest.modules.compactMap(\.knownKind))
					let allPlayerIDs = Set(archive.manifest.players.map(\.id))
					let options = BackupImportOptions(
						selectedModules: knownModules,
						selectedPlayerIDs: allPlayerIDs,
						allManifestPlayersSelected: true,
						mode: .merge
					)
					let summary = try await BackupService.importBackup(
						archive: archive,
						encryptionKey: key,
						options: options,
						stores: stores
					)
					batchTotalImportedItems += summary.totalImportedItems
					anySucceeded = true
					batchItems[idx].status = .succeeded(
						items: summary.totalImportedItems,
						modules: summary.importedCounts.count
					)
				} catch is CancellationError {
					return
				} catch {
					batchItems[idx].status = .failed(error.localizedDescription)
				}
			}
			if anySucceeded {
				onImportCompleted?()
			}
			stage = .batchCompleted
		}
	}
	
	private func inspect(url: URL) async {
		unlockTask?.cancel()
		importTask?.cancel()
		currentInspectedURL = url
		stage = .verifying
		do {
			async let archiveTask = BackupService.inspectBackup(at: url)
			async let socialFriendIDsTask = stores.socialManager.allKnownFriendUserIDs()
			let historyFriendIDs = stores.usernameHistoryStore.friendIDs
			
			let archive = try await archiveTask
			let knownFriendIDs = historyFriendIDs.union(await socialFriendIDsTask)
			guard !Task.isCancelled else { return }
			
			let summary = await Task.detached(priority: .userInitiated) {
				Self.buildReadySummary(from: archive, knownFriendIDs: knownFriendIDs)
			}.value
			guard !Task.isCancelled else { return }
			
			cachedReadySummary = summary
			selectedModules = summary.allKnownModules
			selectedPlayerIDs = summary.allPlayerIDs
			if archive.isPasswordEncrypted {
				passwordInput = ""
				stage = .needsPassword(archive, error: nil)
			} else {
				stage = .ready(archive, nil)
			}
		} catch is CancellationError {
			return
		} catch {
			stage = .verificationFailed(error.localizedDescription)
		}
	}
	
	private func unlock(archive: VerifiedBackupArchive) {
		unlockTask?.cancel()
		isUnlocking = true
		let candidate = passwordInput
		unlockTask = Task {
			defer {
				isUnlocking = false
				unlockTask = nil
			}
			do {
				let key = try await BackupService.unlockBackup(archive, password: candidate)
				guard !Task.isCancelled else { return }
				if cachedReadySummary == nil {
					let historyFriendIDs = stores.usernameHistoryStore.friendIDs
					let knownFriendIDs = historyFriendIDs.union(await stores.socialManager.allKnownFriendUserIDs())
					guard !Task.isCancelled else { return }
					let summary = await Task.detached(priority: .userInitiated) {
						Self.buildReadySummary(from: archive, knownFriendIDs: knownFriendIDs)
					}.value
					guard !Task.isCancelled else { return }
					cachedReadySummary = summary
				}
				stage = .ready(archive, key)
			} catch is CancellationError {
				return
			} catch {
				stage = .needsPassword(archive, error: error.localizedDescription)
			}
		}
	}
	
	private func runImport(archive: VerifiedBackupArchive, encryptionKey: SymmetricKey?) {
		importTask?.cancel()
		let allIDs = cachedReadySummary?.allPlayerIDs ?? Set(archive.manifest.players.map(\.id))
		let options = BackupImportOptions(
			selectedModules: selectedModules,
			selectedPlayerIDs: selectedPlayerIDs,
			allManifestPlayersSelected: selectedPlayerIDs.count == allIDs.count && selectedPlayerIDs == allIDs,
			mode: importMode
		)
		stage = .importing
		importTask = Task {
			defer { importTask = nil }
			do {
				let summary = try await BackupService.importBackup(
					archive: archive,
					encryptionKey: encryptionKey,
					options: options,
					stores: stores
				)
				guard !Task.isCancelled else { return }
				onImportCompleted?()
				stage = .completed(summary)
			} catch is CancellationError {
				return
			} catch {
				stage = .verificationFailed(error.localizedDescription)
			}
		}
	}
}
