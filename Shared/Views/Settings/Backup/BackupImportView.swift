import CryptoKit
import ReconBoltWidgetCore
import SwiftUI
import UniformTypeIdentifiers
import ValorantAPI

struct BackupImportView: View {
	let stores: BackupStores
	let initialURLs: [URL]
	var onImportCompleted: (() -> Void)? = nil
	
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
	
	init(stores: BackupStores, initialURLs: [URL], onImportCompleted: (() -> Void)? = nil) {
		self.stores = stores
		self.initialURLs = initialURLs
		self.onImportCompleted = onImportCompleted
		if initialURLs.isEmpty {
			self._stage = State(initialValue: .idle)
			self._batchItems = State(initialValue: [])
		} else if initialURLs.count == 1 {
			self._stage = State(initialValue: .verifying)
			self._batchItems = State(initialValue: [])
		} else {
			let sorted = initialURLs.sorted { Self.sortBatchURLComparator($0.lastPathComponent, $1.lastPathComponent) }
			self._stage = State(initialValue: .batchReady)
			self._batchItems = State(initialValue: sorted.map { BackupBatchImportItem(url: $0) })
		}
	}
	
	init(stores: BackupStores, initialURL: URL?, onImportCompleted: (() -> Void)? = nil) {
		self.init(stores: stores, initialURLs: initialURL.map { [$0] } ?? [], onImportCompleted: onImportCompleted)
	}
	
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	@State private var stage: Stage
	@State private var hasInitialized = false
	@State private var isShowingFileImporter = false
	@State private var passwordInput = ""
	@State private var isUnlocking = false
	@State private var cachedReadySummary: BackupImportReadySummary?
	@State private var unlockTask: Task<Void, Never>?
	@State private var importTask: Task<Void, Never>?
	
	@State private var selectedModules: Set<BackupModuleKind> = []
	@State private var selectedPlayerIDs: Set<User.ID> = []
	@State private var importMode: BackupImportMode = .merge
	@State private var isConfirmingReplace = false
	
	@State private var currentInspectedURL: URL?
	@State private var batchItems: [BackupBatchImportItem]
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
	
	private var currentStepIndex: Int? {
		switch stage {
		case .verifying, .needsPassword: return 0
		case .ready: return 1
		case .importing, .completed: return 2
		default: return nil
		}
	}
	
	var body: some View {
		ScrollView {
			LazyVStack(spacing: 16) {
				if let stepIndex = currentStepIndex {
					stepIndicator(activeStep: stepIndex)
				}
				stageContent
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
			.skeletonCrossfade(value: !isVerifyingOrImporting)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.safeAreaInset(edge: .bottom, spacing: 0) {
			bottomActionDock
		}
		.interactiveDismissDisabled(isBusy)
		.navigationTitle("Import Backup")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .cancellationAction) {
				switch stage {
				case .completed, .importing, .batchImporting, .batchCompleted:
					EmptyView()
				default:
					Button("Cancel") { dismiss() }
				}
			}
		}
		.fileImporter(
			isPresented: $isShowingFileImporter,
			allowedContentTypes: [.reconBoltBackup, .data],
			allowsMultipleSelection: true
		) { result in
			switch result {
			case .success(let urls): handlePickedURLs(urls)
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
	
	private var isVerifyingOrImporting: Bool {
		switch stage {
		case .verifying, .importing: return true
		default: return false
		}
	}
	
	@ViewBuilder
	private var stageContent: some View {
		switch stage {
		case .idle:
			BackupImportIdleView {
				isAppendingBatchFiles = false
				isShowingFileImporter = true
			}
		case .verifying:
			BackupImportProgressSkeletonView(
				title: "Verifying Backup…",
				subtitle: "Checking archive integrity and origin."
			)
		case .verificationFailed(let message):
			BackupImportFailedView(
				message: message,
				onChooseAnother: {
					isAppendingBatchFiles = false
					isShowingFileImporter = true
				},
				onClose: { dismiss() }
			)
		case .needsPassword(let archive, let error):
			BackupImportPasswordView(
				archive: archive,
				errorMessage: error,
				passwordInput: $passwordInput,
				isUnlocking: isUnlocking,
				onUnlock: { unlock(archive: archive) }
			)
		case .ready(let archive, _):
			let summary = cachedReadySummary ?? Self.buildReadySummary(from: archive, knownFriendIDs: [])
			BackupImportReadyView(
				archive: archive,
				summary: summary,
				importMode: $importMode,
				selectedModules: $selectedModules,
				selectedPlayerIDs: $selectedPlayerIDs,
				hasCurrentFileURL: currentInspectedURL != nil,
				onAddMoreBatchFiles: {
					guard let url = currentInspectedURL else { return }
					batchItems = [BackupBatchImportItem(url: url)]
					isAppendingBatchFiles = true
					isShowingFileImporter = true
				}
			)
		case .importing:
			BackupImportProgressSkeletonView(
				title: "Restoring Data…",
				subtitle: "Validating records before saving to your device."
			)
		case .completed(let summary):
			BackupImportCompletedView(summary: summary)
		case .batchReady:
			BackupImportBatchReadyView(
				items: batchItems,
				batchPassword: $batchPassword,
				onRemoveItem: { id in
					batchItems.removeAll { $0.id == id }
					if batchItems.isEmpty { stage = .idle }
				},
				onAddMoreFiles: {
					isAppendingBatchFiles = true
					isShowingFileImporter = true
				}
			)
		case .batchImporting:
			BackupImportBatchProgressView(
				items: batchItems,
				totalImportedItems: batchTotalImportedItems,
				isFinished: false,
				batchPassword: $batchPassword,
				onRetryFailed: {}
			)
		case .batchCompleted:
			BackupImportBatchProgressView(
				items: batchItems,
				totalImportedItems: batchTotalImportedItems,
				isFinished: true,
				batchPassword: $batchPassword,
				onRetryFailed: { runBatchImport(onlyFailed: true) }
			)
		}
	}
	
	private func stepIndicator(activeStep: Int) -> some View {
		let steps: [LocalizedStringKey] = ["Verify", "Configure", "Restore"]
		return HStack(spacing: 8) {
			ForEach(Array(steps.enumerated()), id: \.offset) { idx, label in
				let isActive = idx == activeStep
				let isDone = idx < activeStep
				HStack(spacing: 5) {
					Image(systemName: isDone ? "checkmark.circle.fill" : "\(idx + 1).circle.fill")
						.font(.caption.weight(.bold))
					Text(label)
						.font(.caption.weight(.semibold))
						.lineLimit(1)
				}
				.foregroundStyle(isActive ? Color.white : (isDone ? Color.valorantPositive : .secondary))
				.frame(maxWidth: .infinity)
				.padding(.vertical, 7)
				.background(
					isActive ? appAccent : (isDone ? Color.valorantPositive.opacity(Double(0.14)) : Color.secondaryGroupedBackground),
					in: Capsule()
				)
			}
		}
	}
	
	@ViewBuilder
	private var bottomActionDock: some View {
		switch stage {
		case .ready(let archive, let key):
			let summary = cachedReadySummary ?? Self.buildReadySummary(from: archive, knownFriendIDs: [])
			let hasPlayerScoped = summary.knownDescriptors.contains { $0.1.isPlayerScoped && selectedModules.contains($0.1) }
			let canImport = !selectedModules.isEmpty && (!hasPlayerScoped || !selectedPlayerIDs.isEmpty || summary.allPlayerIDs.isEmpty)
			dockContainer {
				Button {
					if importMode == .replace { isConfirmingReplace = true } else { runImport(archive: archive, encryptionKey: key) }
				} label: {
					Label(
						importMode == .replace ? String(localized: "Replace & Import") : String(localized: "Merge & Import"),
						systemImage: "square.and.arrow.down.fill"
					)
					.font(.headline)
					.foregroundStyle(.white)
					.frame(maxWidth: .infinity)
					.padding(.vertical, 14)
					.background(
						canImport ? (importMode == .replace ? Color.valorantRed : appAccent) : Color.secondary.opacity(Double(0.35)),
						in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous)
					)
				}
				.buttonStyle(.reconCardPress)
				.disabled(!canImport)
			}
		case .batchReady:
			dockContainer {
				Button { runBatchImport(onlyFailed: false) } label: {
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
					.padding(.vertical, 14)
					.background(
						batchItems.isEmpty ? Color.secondary.opacity(Double(0.35)) : appAccent,
						in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous)
					)
				}
				.buttonStyle(.reconCardPress)
				.disabled(batchItems.isEmpty)
			}
		case .completed, .batchCompleted:
			dockContainer {
				Button { dismiss() } label: {
					Text("Done")
						.font(.headline)
						.foregroundStyle(.white)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 14)
						.background(appAccent, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
				}
				.buttonStyle(.reconCardPress)
			}
		default:
			EmptyView()
		}
	}
	
	private func dockContainer<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
		VStack(spacing: 0) {
			Divider().opacity(Double(0.3))
			content()
				.padding(.horizontal, 16)
				.padding(.vertical, 12)
				.background(.ultraThinMaterial)
		}
	}
}

private extension BackupImportView {
	static func sortBatchURLComparator(_ lhsName: String, _ rhsName: String) -> Bool {
		let lhsIsCore = lhsName.localizedCaseInsensitiveContains("-Core")
		let rhsIsCore = rhsName.localizedCaseInsensitiveContains("-Core")
		if lhsIsCore != rhsIsCore { return lhsIsCore }
		return lhsName.localizedStandardCompare(rhsName) == .orderedAscending
	}
	
	nonisolated static func buildReadySummary(
		from archive: VerifiedBackupArchive,
		knownFriendIDs: Set<User.ID>
	) -> BackupImportReadySummary {
		let manifest = archive.manifest
		let knownDescriptors = manifest.modules.compactMap { descriptor -> (BackupModuleDescriptor, BackupModuleKind)? in
			descriptor.knownKind.map { (descriptor, $0) }
		}
		let unknownCount = manifest.modules.filter { $0.knownKind == nil }.count
		let unknownSummary: String? = if unknownCount == 0 {
			nil
		} else if unknownCount == 1 {
			String(localized: "This backup contains 1 newer category not supported by this version of Recon Bolt. It will be skipped.")
		} else {
			String(localized: "This backup contains \(unknownCount) newer categories not supported by this version of Recon Bolt. They will be skipped.")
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
			if lhs.player.displayGroup != rhs.player.displayGroup { return lhs.player.displayGroup < rhs.player.displayGroup }
			if lhs.player.matchCount != rhs.player.matchCount { return lhs.player.matchCount > rhs.player.matchCount }
			return lhs.sortKey < rhs.sortKey
		}
		
		return BackupImportReadySummary(
			knownDescriptors: knownDescriptors,
			allKnownModules: Set(knownDescriptors.map(\.1)),
			unknownModuleSummary: unknownSummary,
			selectablePlayers: sortablePlayers.map(\.player),
			allPlayerIDs: allIDs
		)
	}
	
	func handlePickedURLs(_ urls: [URL]) {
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
			let newItems = sorted.filter { !existingURLs.contains($0) }.map { BackupBatchImportItem(url: $0) }
			batchItems.append(contentsOf: newItems)
			batchItems.sort { Self.sortBatchURLComparator($0.filename, $1.filename) }
		} else {
			batchItems = sorted.map { BackupBatchImportItem(url: $0) }
		}
		stage = .batchReady
	}
	
	func runBatchImport(onlyFailed: Bool) {
		importTask?.cancel()
		if !onlyFailed { batchTotalImportedItems = 0 }
		for idx in batchItems.indices {
			if onlyFailed {
				if case .failed = batchItems[idx].status { batchItems[idx].status = .pending }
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
				if onlyFailed, case .succeeded = batchItems[idx].status { continue }
				batchItems[idx].status = .verifying
				do {
					let archive = try await BackupService.inspectBackup(at: batchItems[idx].url)
					var key: SymmetricKey? = nil
					if archive.isPasswordEncrypted {
						guard !candidatePassword.isEmpty else { throw BackupError.wrongPassword }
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
					batchItems[idx].status = .succeeded(items: summary.totalImportedItems, modules: summary.importedCounts.count)
				} catch is CancellationError {
					return
				} catch {
					batchItems[idx].status = .failed(error.localizedDescription)
				}
			}
			if anySucceeded { onImportCompleted?() }
			stage = .batchCompleted
		}
	}
	
	func inspect(url: URL) async {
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
	
	func unlock(archive: VerifiedBackupArchive) {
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
	
	func runImport(archive: VerifiedBackupArchive, encryptionKey: SymmetricKey?) {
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
