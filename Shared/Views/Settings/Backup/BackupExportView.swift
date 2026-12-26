import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct BackupExportView: View {
	let stores: BackupStores
	
	private static let matchesOnlySelection: Set<BackupModuleKind> = [
		.matchLists, .matchDetails, .users, .playerIdentities,
	]
	
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	@State private var inventory: BackupInventory?
	@State private var isLoadingInventory = true
	@State private var isRecomputingStats = false
	@State private var selectedModules: Set<BackupModuleKind> = BackupModuleKind.defaultExportSelection
	@State private var selectedPlayerIDs: Set<User.ID> = []
	@State private var isUsingSavedSelection = false
	@State private var playerSelectionRevision = 0
	
	@State private var encryptWithPassword = false
	@State private var password = ""
	@State private var confirmPassword = ""
	
	@State private var isExporting = false
	@State private var exportProgressText: String?
	@State private var exportError: String?
	@State private var exportResult: BackupExportResult?
	@State private var pendingTemporaryURLs: [URL] = []
	@State private var documentExportURLs: [URL] = []
	@State private var exportTask: Task<Void, Never>?
	
	@State private var splitMode: BackupMatchSplitMode = .none
	@State private var cachedMonthlyBuckets: [BackupMatchPeriodBucket] = []
	@State private var cachedWeeklyBuckets: [BackupMatchPeriodBucket] = []
	@State private var maxMonthlyEstBytes: Int64 = 0
	@State private var maxWeeklyEstBytes: Int64 = 0
	@State private var cachedRecommendation: BackupSplitRecommendation?
	@State private var selectedMonthIDs: Set<String> = []
	@State private var selectedWeekIDs: Set<String> = []
	@State private var isPeriodListExpanded = false
	@State private var hasInitializedPeriodSelection = false
	
	@State private var cachedModuleStats: [BackupModuleKind: BackupModuleStats] = [:]
	@State private var cachedEffectiveSelectedModulesCount = 0
	@State private var cachedEstimatedSelectedDiskBytes: Int64 = 0
	
	private var passwordValidationError: String? {
		guard encryptWithPassword else { return nil }
		if password.isEmpty {
			return String(localized: "Enter a password to protect the backup.")
		}
		if password != confirmPassword {
			return String(localized: "Passwords do not match.")
		}
		return nil
	}
	
	private var activeBuckets: [BackupMatchPeriodBucket] {
		switch splitMode {
		case .none: return []
		case .monthly: return cachedMonthlyBuckets
		case .weekly: return cachedWeeklyBuckets
		}
	}
	
	private var activeSelectedPeriodIDs: Set<String> {
		switch splitMode {
		case .none: return []
		case .monthly: return selectedMonthIDs
		case .weekly: return selectedWeekIDs
		}
	}
	
	private var activeSelectedBuckets: [BackupMatchPeriodBucket] {
		let ids = activeSelectedPeriodIDs
		return activeBuckets.filter { ids.contains($0.id) }
	}
	
	private var estimatedArchiveBytes: Int64 {
		guard cachedEstimatedSelectedDiskBytes > 0 else { return 0 }
		return max(Int64(1024), Int64((Double(cachedEstimatedSelectedDiskBytes) * Double(0.22)).rounded()))
	}
	
	private var canExport: Bool {
		!isLoadingInventory
			&& !isRecomputingStats
			&& !isExporting
			&& cachedEffectiveSelectedModulesCount > 0
			&& passwordValidationError == nil
	}
	
	var body: some View {
		ScrollView {
			LazyVStack(spacing: 16) {
				if isLoadingInventory {
					BackupExportSkeletonView()
						.transition(.opacity)
				} else if let inventory {
					exportContent(inventory: inventory)
						.transition(.opacity)
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
			.skeletonCrossfade(value: !isLoadingInventory)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.safeAreaInset(edge: .bottom, spacing: 0) {
			if !isLoadingInventory && inventory != nil {
				bottomExportBar
			}
		}
		.interactiveDismissDisabled(isExporting)
		.navigationTitle("Export Backup")
		.navigationBarTitleDisplayMode(.inline)
		.task { await loadInventory() }
		.task(id: playerSelectionRevision) { await recomputeForPlayerSelection() }
		.onChange(of: selectedModules) { _ in recomputeSelectionTotals() }
		.onChange(of: splitMode) { newValue in
			if newValue != .none { isPeriodListExpanded = true }
			recomputeSelectionTotals()
		}
		.onChange(of: selectedMonthIDs) { _ in recomputeSelectionTotals() }
		.onChange(of: selectedWeekIDs) { _ in recomputeSelectionTotals() }
		.onDisappear {
			exportTask?.cancel()
			exportTask = nil
			cleanupTemporaryExport()
		}
		.sheet(item: $exportResult, onDismiss: { cleanupTemporaryExport() }) { result in
			NavigationStack {
				BackupExportReadySheet(
					result: result,
					documentExportURLs: $documentExportURLs,
					onDone: { cleanupTemporaryExport() }
				)
			}
		}
		.alert("Export Failed", isPresented: Binding(
			get: { exportError != nil },
			set: { if !$0 { exportError = nil } }
		)) {
			Button("OK", role: .cancel) {}
		} message: {
			if let exportError { Text(exportError) }
		}
	}
	
	@ViewBuilder
	private func exportContent(inventory: BackupInventory) -> some View {
		kpiStrip(inventory: inventory)
		
		playersSection(inventory: inventory)
		
		presetsBar
		
		ForEach(BackupModuleGroup.allCases) { group in
			moduleGroupSection(group: group)
		}
		
		if selectedModules.contains(.matchDetails),
		   !(cachedModuleStats[.matchDetails]?.isEmpty ?? true) {
			let selectedPeriods = activeSelectedBuckets
			let hasOtherActive = selectedModules.contains { $0 != .matchDetails && effectiveItemCount(for: $0) > 0 }
			BackupMatchSplittingSection(
				splitMode: $splitMode,
				isPeriodListExpanded: $isPeriodListExpanded,
				totalMatchesRaw: cachedModuleStats[.matchDetails]?.bytes ?? 0,
				maxMonthlyEstBytes: maxMonthlyEstBytes,
				maxWeeklyEstBytes: maxWeeklyEstBytes,
				monthlyCount: cachedMonthlyBuckets.count,
				weeklyCount: cachedWeeklyBuckets.count,
				activeBuckets: activeBuckets,
				activeSelectedPeriodIDs: activeSelectedPeriodIDs,
				selectedPeriodCount: selectedPeriods.count,
				selectedPeriodEstBytes: selectedPeriods.reduce(Int64(0)) { $0 + $1.estimatedArchiveBytes },
				hasOtherActiveModules: hasOtherActive,
				recommendation: cachedRecommendation,
				onTogglePeriod: togglePeriodSelection,
				onSetAllPeriods: setAllPeriodsSelected
			)
		}
		
		BackupSecuritySection(
			encryptWithPassword: $encryptWithPassword,
			password: $password,
			confirmPassword: $confirmPassword,
			passwordValidationError: passwordValidationError
		)
	}
	
	private func kpiStrip(inventory: BackupInventory) -> some View {
		let sizeText = estimatedArchiveBytes > 0
			? "~\(estimatedArchiveBytes.formatted(.byteCount(style: .file)))"
			: "—"
		let playerText: String = {
			if inventory.players.isEmpty { return "0" }
			if selectedPlayerIDs.count == inventory.players.count {
				return String(localized: "All (\(inventory.players.count))")
			}
			return "\(selectedPlayerIDs.count)/\(inventory.players.count)"
		}()
		return HStack(spacing: 10) {
			ReconMetricTile(
				icon: "square.grid.2x2.fill",
				title: "Categories",
				value: "\(cachedEffectiveSelectedModulesCount)",
				iconColor: appAccent
			)
			ReconMetricTile(
				icon: "person.2.fill",
				title: "Players",
				value: playerText,
				iconColor: appAccent
			)
			ReconMetricTile(
				icon: "externaldrive.fill",
				title: "Est. Size",
				value: sizeText,
				iconColor: appAccent
			)
		}
	}
	
	private func playersSection(inventory: BackupInventory) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("Players", systemImage: "person.2.fill")
			
			NavigationLink {
				BackupPlayerPickerView(
					players: inventory.players,
					initialSelectedPlayerIDs: selectedPlayerIDs,
					allPlayerIDs: inventory.allPlayerIDs,
					persistenceMode: .exportSaved
				) { savedSelection in
					selectedPlayerIDs = savedSelection
					let isAll = savedSelection.count == inventory.allPlayerIDs.count && savedSelection == inventory.allPlayerIDs
					BackupPlayerSelectionStore.save(isAll ? .all : .specific(savedSelection))
					isUsingSavedSelection = !isAll
					playerSelectionRevision &+= 1
				}
			} label: {
				HStack(spacing: 14) {
					Image(systemName: "person.2")
						.font(.system(size: 18))
						.foregroundStyle(appAccent)
						.frame(width: 24)
					
					VStack(alignment: .leading, spacing: 2) {
						Text("Included Players")
							.font(.body)
							.foregroundStyle(.primary)
						if isUsingSavedSelection {
							Text("Saved selection")
								.font(.caption)
								.foregroundStyle(appAccent)
						}
					}
					
					Spacer()
					
					if isRecomputingStats {
						ProgressView().controlSize(.small)
					} else {
						Text(playerSummaryLabel(inventory: inventory))
							.font(.body.monospacedDigit())
							.foregroundStyle(.secondary)
					}
					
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
			.disabled(inventory.players.isEmpty)
			
			SettingsFooter(
				"Riot login tokens and downloadable assets are never included. Match details keep teammate names so scoreboards work offline."
			)
		}
	}
	
	private var presetsBar: some View {
		ScrollView(.horizontal, showsIndicators: false) {
			HStack(spacing: 8) {
				presetChip(title: "All Data", isActive: selectedModules == Set(BackupModuleKind.allCases)) {
					selectedModules = Set(BackupModuleKind.allCases)
				}
				presetChip(title: "Essential", isActive: selectedModules == BackupModuleKind.essentialSelection) {
					selectedModules = BackupModuleKind.essentialSelection
				}
				presetChip(title: "Matches Only", isActive: selectedModules == Self.matchesOnlySelection) {
					selectedModules = Self.matchesOnlySelection
				}
				presetChip(title: "Clear", isActive: selectedModules.isEmpty) {
					selectedModules.removeAll()
				}
			}
		}
	}
	
	private func presetChip(title: LocalizedStringKey, isActive: Bool, action: @escaping () -> Void) -> some View {
		Button {
			withAnimation(.easeInOut(duration: Double(0.15))) { action() }
		} label: {
			Text(title)
				.font(.caption.weight(.semibold))
				.foregroundStyle(isActive ? Color.white : appAccent)
				.padding(.horizontal, 12)
				.padding(.vertical, 7)
				.background(
					isActive ? appAccent : Color.secondaryGroupedBackground,
					in: Capsule()
				)
				.overlay {
					Capsule().strokeBorder(isActive ? Color.clear : Color.cardBorder(for: colorScheme), lineWidth: 0.75)
				}
		}
		.buttonStyle(.reconCardPress)
	}
	
	private func moduleGroupSection(group: BackupModuleGroup) -> some View {
		let kinds = group.kinds
		return VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader(LocalizedStringKey(group.title))
			
			VStack(spacing: 0) {
				ForEach(Array(kinds.enumerated()), id: \.element.id) { index, kind in
					moduleRow(kind: kind, position: .forIndex(index, count: kinds.count))
				}
			}
		}
	}
	
	private func moduleRow(kind: BackupModuleKind, position: ReconGroupedRowPosition) -> some View {
		let stat = cachedModuleStats[kind]
		let count = stat?.count ?? 0
		let bytes = stat?.bytes
		let isEmpty = stat?.isEmpty ?? true
		
		return Toggle(isOn: Binding(
			get: { !isEmpty && selectedModules.contains(kind) },
			set: { isOn in
				if isOn { selectedModules.insert(kind) } else { selectedModules.remove(kind) }
			}
		)) {
			HStack(spacing: 14) {
				Image(systemName: kind.icon)
					.font(.system(size: 18))
					.foregroundStyle(isEmpty ? AnyShapeStyle(.tertiary) : AnyShapeStyle(appAccent))
					.frame(width: 24)
				
				VStack(alignment: .leading, spacing: 2) {
					HStack(spacing: 6) {
						Text(kind.displayName)
							.font(.body)
							.foregroundStyle(isEmpty ? .secondary : .primary)
						if kind.isSensitivePrivate {
							Text("Private")
								.font(.caption2.weight(.semibold))
								.foregroundStyle(.orange)
								.padding(.horizontal, 6)
								.padding(.vertical, 2)
								.background(Color.orange.opacity(Double(0.14)), in: Capsule())
						}
					}
					HStack(spacing: 6) {
						if count == 1 {
							Text("1 item")
						} else {
							Text("\(count) items")
						}
						if let bytes, bytes > 0 {
							Text("•")
							Text(bytes, format: .byteCount(style: .file))
						}
					}
					.font(.caption.monospacedDigit())
					.foregroundStyle(.secondary)
				}
			}
		}
		.tint(appAccent)
		.disabled(isEmpty)
		.padding(.horizontal, 16)
		.padding(.vertical, 12)
		.reconGroupedRow(
			position: position,
			radius: AppRadius.largeCard,
			colorScheme: colorScheme,
			dividerLeadingInset: 54
		)
	}
	
	private var bottomExportBar: some View {
		VStack(spacing: 0) {
			Divider().opacity(Double(0.3))
			HStack(spacing: 12) {
				VStack(alignment: .leading, spacing: 2) {
					Text(archiveCountLabel)
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.primary)
					Text(bottomSubtitle)
						.font(.caption.monospacedDigit())
						.foregroundStyle(.secondary)
				}
				
				Spacer(minLength: 8)
				
				Button(action: runExport) {
					HStack(spacing: 6) {
						if isExporting {
							ProgressView().tint(.white).controlSize(.small)
						} else {
							Image(systemName: "arrow.up.doc.fill")
								.font(.subheadline.weight(.semibold))
						}
						Text(isExporting ? String(localized: "Exporting…") : String(localized: "Export"))
							.font(.subheadline.weight(.bold))
					}
					.foregroundStyle(.white)
					.padding(.horizontal, 18)
					.padding(.vertical, 11)
					.background(
						canExport ? appAccent : Color.secondary.opacity(Double(0.35)),
						in: Capsule()
					)
				}
				.buttonStyle(.reconCardPress)
				.disabled(!canExport)
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
			.background(.ultraThinMaterial)
		}
	}
}

private extension BackupExportView {
	var plannedArchiveCount: Int {
		guard splitMode != .none,
		      selectedModules.contains(.matchDetails),
		      !activeSelectedBuckets.isEmpty else {
			return 1
		}
		let coreCount = selectedModules.contains { $0 != .matchDetails && effectiveItemCount(for: $0) > 0 } ? 1 : 0
		return coreCount + activeSelectedBuckets.count
	}
	
	var archiveCountLabel: String {
		if isExporting {
			return exportProgressText ?? String(localized: "Building Backup…")
		}
		return plannedArchiveCount > 1
			? String(localized: "\(plannedArchiveCount) .rbbackup files")
			: String(localized: "1 .rbbackup file")
	}
	
	var bottomSubtitle: String {
		if isRecomputingStats {
			return String(localized: "Updating selection…")
		}
		if estimatedArchiveBytes > 0 {
			return String(localized: "~\(estimatedArchiveBytes.formatted(.byteCount(style: .file))) compressed")
		}
		return String(localized: "Select at least one category")
	}
	
	func playerSummaryLabel(inventory: BackupInventory) -> String {
		if inventory.players.isEmpty { return String(localized: "None") }
		if selectedPlayerIDs.count == inventory.players.count {
			return String(localized: "All (\(inventory.players.count))")
		}
		return String(localized: "\(selectedPlayerIDs.count) of \(inventory.players.count)")
	}
	
	func effectiveItemCount(for kind: BackupModuleKind) -> Int {
		if kind == .matchDetails && splitMode != .none {
			return activeSelectedBuckets.reduce(0) { $0 + $1.matchCount }
		}
		return cachedModuleStats[kind]?.count ?? 0
	}
	
	func recomputeSelectionTotals() {
		guard inventory != nil else {
			cachedEffectiveSelectedModulesCount = 0
			cachedEstimatedSelectedDiskBytes = 0
			return
		}
		var count = 0
		var totalBytes: Int64 = 0
		for kind in selectedModules {
			if kind == .matchDetails && splitMode != .none {
				let selectedPeriods = activeSelectedBuckets
				if selectedPeriods.contains(where: { $0.matchCount > 0 }) { count += 1 }
				totalBytes += selectedPeriods.reduce(Int64(0)) { $0 + $1.rawBytes }
			} else if let stat = cachedModuleStats[kind] {
				if !stat.isEmpty { count += 1 }
				totalBytes += stat.bytes ?? 0
			}
		}
		cachedEffectiveSelectedModulesCount = count
		cachedEstimatedSelectedDiskBytes = totalBytes
	}
	
	func togglePeriodSelection(_ id: String) {
		switch splitMode {
		case .none: break
		case .monthly:
			if selectedMonthIDs.contains(id) { selectedMonthIDs.remove(id) } else { selectedMonthIDs.insert(id) }
		case .weekly:
			if selectedWeekIDs.contains(id) { selectedWeekIDs.remove(id) } else { selectedWeekIDs.insert(id) }
		}
	}
	
	func setAllPeriodsSelected(_ selected: Bool) {
		switch splitMode {
		case .none: break
		case .monthly:
			selectedMonthIDs = selected ? Set(cachedMonthlyBuckets.map(\.id)) : []
		case .weekly:
			selectedWeekIDs = selected ? Set(cachedWeeklyBuckets.map(\.id)) : []
		}
	}
	
	func applyPeriodMetadata(
		monthly: [BackupMatchPeriodBucket],
		weekly: [BackupMatchPeriodBucket],
		maxMonthly: Int64,
		maxWeekly: Int64,
		recommendation: BackupSplitRecommendation
	) {
		let monthlyIDs = Set(monthly.map(\.id))
		let weeklyIDs = Set(weekly.map(\.id))
		cachedMonthlyBuckets = monthly
		cachedWeeklyBuckets = weekly
		maxMonthlyEstBytes = maxMonthly
		maxWeeklyEstBytes = maxWeekly
		cachedRecommendation = recommendation
		if !hasInitializedPeriodSelection {
			selectedMonthIDs = monthlyIDs
			selectedWeekIDs = weeklyIDs
			hasInitializedPeriodSelection = true
		} else {
			selectedMonthIDs.formIntersection(monthlyIDs)
			selectedWeekIDs.formIntersection(weeklyIDs)
		}
	}
	
	struct ComputedInventoryStats: Sendable {
		let moduleStats: [BackupModuleKind: BackupModuleStats]
		let monthly: [BackupMatchPeriodBucket]
		let weekly: [BackupMatchPeriodBucket]
		let maxMonthlyEst: Int64
		let maxWeeklyEst: Int64
		let recommendation: BackupSplitRecommendation
	}
	
	nonisolated static func computeStats(
		inventory: BackupInventory,
		selectedPlayers: Set<User.ID>
	) -> ComputedInventoryStats {
		let stats = inventory.computeModuleStats(selectedPlayers: selectedPlayers)
		let monthly = inventory.computePeriodBuckets(mode: .monthly, selectedPlayers: selectedPlayers)
		let weekly = inventory.computePeriodBuckets(mode: .weekly, selectedPlayers: selectedPlayers)
		let rec = inventory.computeSplitRecommendation(monthly: monthly, weekly: weekly)
		return ComputedInventoryStats(
			moduleStats: stats,
			monthly: monthly,
			weekly: weekly,
			maxMonthlyEst: monthly.map(\.estimatedArchiveBytes).max() ?? 0,
			maxWeeklyEst: weekly.map(\.estimatedArchiveBytes).max() ?? 0,
			recommendation: rec
		)
	}
	
	func loadInventory() async {
		guard inventory == nil else { return }
		isLoadingInventory = true
		let built = await BackupService.buildInventory(stores: stores)
		guard !Task.isCancelled else { return }
		let initialSelection: Set<User.ID>
		let usingSaved: Bool
		if case .specific = BackupPlayerSelectionStore.load(),
		   let restored = BackupPlayerSelectionStore.resolvedSelection(within: built.allPlayerIDs) {
			initialSelection = restored
			usingSaved = restored.count != built.allPlayerIDs.count || restored != built.allPlayerIDs
		} else {
			initialSelection = built.allPlayerIDs
			usingSaved = false
		}
		let computed = await Task.detached(priority: .userInitiated) {
			Self.computeStats(inventory: built, selectedPlayers: initialSelection)
		}.value
		guard !Task.isCancelled else { return }
		inventory = built
		selectedPlayerIDs = initialSelection
		isUsingSavedSelection = usingSaved
		cachedModuleStats = computed.moduleStats
		applyPeriodMetadata(
			monthly: computed.monthly,
			weekly: computed.weekly,
			maxMonthly: computed.maxMonthlyEst,
			maxWeekly: computed.maxWeeklyEst,
			recommendation: computed.recommendation
		)
		recomputeSelectionTotals()
		isLoadingInventory = false
	}
	
	func recomputeForPlayerSelection() async {
		guard let inventory, playerSelectionRevision > 0 else { return }
		isRecomputingStats = true
		defer { isRecomputingStats = false }
		let selectedSnapshot = selectedPlayerIDs
		let computed = await Task.detached(priority: .userInitiated) {
			Self.computeStats(inventory: inventory, selectedPlayers: selectedSnapshot)
		}.value
		guard !Task.isCancelled else { return }
		cachedModuleStats = computed.moduleStats
		applyPeriodMetadata(
			monthly: computed.monthly,
			weekly: computed.weekly,
			maxMonthly: computed.maxMonthlyEst,
			maxWeekly: computed.maxWeeklyEst,
			recommendation: computed.recommendation
		)
		recomputeSelectionTotals()
	}
	
	func runExport() {
		guard let inventory else { return }
		exportTask?.cancel()
		cleanupTemporaryExport()
		isExporting = true
		exportProgressText = nil
		var activeModules = Set(selectedModules.filter { effectiveItemCount(for: $0) > 0 })
		let activeSplitMode: BackupMatchSplitMode = (splitMode != .none && activeModules.contains(.matchDetails)) ? splitMode : .none
		if activeSplitMode != .none && activeSelectedPeriodIDs.isEmpty {
			activeModules.remove(.matchDetails)
		}
		let allPlayersSelected = selectedPlayerIDs.count == inventory.allPlayerIDs.count
			&& selectedPlayerIDs == inventory.allPlayerIDs
		let options = BackupExportOptions(
			selectedModules: activeModules,
			selectedPlayerIDs: selectedPlayerIDs,
			allPlayersSelected: allPlayersSelected,
			password: encryptWithPassword ? password : nil,
			splitMode: activeSplitMode,
			selectedPeriodIDs: activeSplitMode == .none ? nil : activeSelectedPeriodIDs
		)
		exportTask = Task {
			defer {
				isExporting = false
				exportProgressText = nil
				exportTask = nil
			}
			do {
				let result = try await BackupService.exportBackup(
					options: options,
					inventory: inventory,
					stores: stores,
					onProgress: { status in exportProgressText = status }
				)
				if Task.isCancelled {
					for url in result.fileURLs { try? FileManager.default.removeItem(at: url) }
					return
				}
				pendingTemporaryURLs.append(contentsOf: result.fileURLs)
				exportResult = result
			} catch is CancellationError {
				return
			} catch {
				exportError = error.localizedDescription
			}
		}
	}
	
	func cleanupTemporaryExport() {
		documentExportURLs = []
		var urlsToRemove = Set(pendingTemporaryURLs)
		if let resultURLs = exportResult?.fileURLs {
			urlsToRemove.formUnion(resultURLs)
		}
		for url in urlsToRemove {
			try? FileManager.default.removeItem(at: url)
		}
		pendingTemporaryURLs.removeAll()
		exportResult = nil
	}
}
