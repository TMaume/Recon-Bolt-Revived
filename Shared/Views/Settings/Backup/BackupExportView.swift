import ReconBoltWidgetCore
import SwiftUI
import UIKit
import ValorantAPI

struct BackupExportView: View {
	let stores: BackupStores
	
	@Environment(\.colorScheme) private var colorScheme
	@State private var inventory: BackupInventory?
	@State private var isLoadingInventory = true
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
	@State private var documentExportURLs: [URL] = []
	@State private var exportTask: Task<Void, Never>?
	
	@State private var splitMode: BackupMatchSplitMode = .none
	@State private var cachedMonthlyBuckets: [BackupMatchPeriodBucket] = []
	@State private var cachedWeeklyBuckets: [BackupMatchPeriodBucket] = []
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
			return String(localized: "Enter a password to encrypt the backup.")
		}
		if password != confirmPassword {
			return String(localized: "Passwords do not match.")
		}
		return nil
	}
	
	private func effectiveItemCount(for kind: BackupModuleKind) -> Int {
		if kind == .matchDetails && splitMode != .none {
			return activeSelectedBuckets.reduce(0) { $0 + $1.matchCount }
		}
		return cachedModuleStats[kind]?.count ?? 0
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
	
	private func recomputeSelectionTotals() {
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
				let periodMatches = selectedPeriods.reduce(0) { $0 + $1.matchCount }
				if periodMatches > 0 {
					count += 1
				}
				totalBytes += selectedPeriods.reduce(Int64(0)) { $0 + $1.rawBytes }
			} else if let stat = cachedModuleStats[kind] {
				if stat.count > 0 {
					count += 1
				}
				totalBytes += stat.bytes ?? 0
			}
		}
		cachedEffectiveSelectedModulesCount = count
		cachedEstimatedSelectedDiskBytes = totalBytes
	}
	
	private var canExport: Bool {
		!isLoadingInventory
			&& !isExporting
			&& cachedEffectiveSelectedModulesCount > 0
			&& passwordValidationError == nil
	}
	
	var body: some View {
		ScrollView {
			VStack(spacing: 16) {
				SettingsHeroCard(
					icon: "square.and.arrow.up",
					title: "Export Cached Data",
					subtitle: "Create a signed .rbbackup archive to preserve your matches, profiles, and personal data across app updates or reinstalls. Riot login tokens and downloadable assets are never included."
				)
				
				if isLoadingInventory {
					SettingsCard {
						HStack(spacing: 12) {
							ProgressView()
							Text("Scanning cached data…")
								.font(.subheadline)
								.foregroundStyle(.secondary)
							Spacer()
						}
						.padding(16)
					}
				} else if let inventory {
					playersSection(inventory: inventory)
					
					presetsBar(inventory: inventory)
					
					ForEach(BackupModuleGroup.allCases) { group in
						moduleGroupSection(group: group)
					}
					
					if selectedModules.contains(.matchDetails),
					   (cachedModuleStats[.matchDetails]?.count ?? 0) > 0 {
						matchSplittingSection
					}
					
					securitySection
					
					exportActionSection
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.interactiveDismissDisabled(isExporting)
		.navigationTitle("Export Backup")
		.navigationBarTitleDisplayMode(.inline)
		.task {
			await loadInventory()
		}
		.task(id: playerSelectionRevision) {
			guard let inventory, playerSelectionRevision > 0 else { return }
			let selectedSnapshot = selectedPlayerIDs
			let computed = await Task.detached(priority: .userInitiated) {
				let stats = inventory.computeModuleStats(selectedPlayers: selectedSnapshot)
				let monthly = inventory.computePeriodBuckets(mode: .monthly, selectedPlayers: selectedSnapshot)
				let weekly = inventory.computePeriodBuckets(mode: .weekly, selectedPlayers: selectedSnapshot)
				let recommendation = inventory.computeSplitRecommendation(selectedPlayers: selectedSnapshot)
				return (stats, monthly, weekly, recommendation)
			}.value
			guard !Task.isCancelled else { return }
			cachedModuleStats = computed.0
			applyPeriodMetadata(monthly: computed.1, weekly: computed.2, recommendation: computed.3)
			recomputeSelectionTotals()
		}
		.onChange(of: selectedModules) { _ in
			recomputeSelectionTotals()
		}
		.onChange(of: splitMode) { _ in
			recomputeSelectionTotals()
		}
		.onChange(of: selectedMonthIDs) { _ in
			recomputeSelectionTotals()
		}
		.onChange(of: selectedWeekIDs) { _ in
			recomputeSelectionTotals()
		}
		.onDisappear {
			exportTask?.cancel()
			exportTask = nil
			cleanupTemporaryExport()
		}
		.sheet(item: $exportResult) { result in
			NavigationStack {
				exportReadySheet(result: result)
			}
		}
		.alert("Export Failed", isPresented: Binding(
			get: { exportError != nil },
			set: { if !$0 { exportError = nil } }
		)) {
			Button("OK", role: .cancel) {}
		} message: {
			if let exportError {
				Text(exportError)
			}
		}
	}
	
	private func playersSection(inventory: BackupInventory) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			SettingsSectionHeader("Players")
			
			SettingsCard {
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
							.foregroundStyle(.tint)
							.frame(width: 24)
						
						VStack(alignment: .leading, spacing: 2) {
							Text("Included Players")
								.font(.body)
								.foregroundStyle(.primary)
							
							if isUsingSavedSelection {
								Text("Saved selection")
									.font(.caption)
									.foregroundStyle(.tint)
							}
						}
						
						Spacer()
						
						Text(playerSummaryLabel(inventory: inventory))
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
				.disabled(inventory.players.isEmpty)
			}
			
			SettingsFooter("Filter which accounts, bookmarked players, or cached players are included. Full match details automatically carry co-player identities so scoreboards work offline.")
		}
	}
	
	private func playerSummaryLabel(inventory: BackupInventory) -> String {
		if inventory.players.isEmpty {
			return String(localized: "None")
		}
		if selectedPlayerIDs.count == inventory.players.count {
			return String(localized: "All (\(inventory.players.count))")
		}
		return String(localized: "\(selectedPlayerIDs.count) of \(inventory.players.count)")
	}
	
	private func presetsBar(inventory: BackupInventory) -> some View {
		HStack(spacing: 8) {
			presetChip(title: "All Data") {
				selectedModules = Set(BackupModuleKind.allCases)
			}
			presetChip(title: "Essential") {
				selectedModules = BackupModuleKind.essentialSelection
			}
			presetChip(title: "Matches Only") {
				selectedModules = [.matchLists, .matchDetails, .users, .playerIdentities]
			}
			presetChip(title: "Clear") {
				selectedModules.removeAll()
			}
			Spacer()
		}
	}
	
	private func presetChip(title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
		Button(action: action) {
			Text(title)
				.font(.caption.weight(.medium))
				.foregroundStyle(.tint)
				.padding(.horizontal, 10)
				.padding(.vertical, 6)
				.background(Color.secondaryGroupedBackground, in: Capsule())
				.overlay {
					Capsule()
						.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.5)
				}
		}
		.buttonStyle(.plain)
	}
	
	private func moduleGroupSection(group: BackupModuleGroup) -> some View {
		let kinds = group.kinds
		return VStack(alignment: .leading, spacing: 8) {
			SettingsSectionHeader(LocalizedStringKey(group.title))
			
			SettingsCard {
				ForEach(Array(kinds.enumerated()), id: \.element.id) { index, kind in
					moduleRow(kind: kind)
					if index < kinds.count - 1 {
						SettingsRowDivider()
					}
				}
			}
		}
	}
	
	private func moduleRow(kind: BackupModuleKind) -> some View {
		let stat = cachedModuleStats[kind]
		let count = stat?.count ?? 0
		let bytes = stat?.bytes
		let isEmpty = count == 0
		
		return Toggle(isOn: Binding(
			get: { !isEmpty && selectedModules.contains(kind) },
			set: { isOn in
				if isOn {
					selectedModules.insert(kind)
				} else {
					selectedModules.remove(kind)
				}
			}
		)) {
			HStack(spacing: 14) {
				Image(systemName: kind.icon)
					.font(.system(size: 18))
					.foregroundStyle(isEmpty ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.tint))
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
		.disabled(isEmpty)
		.padding(.horizontal, 16)
		.padding(.vertical, 12)
	}
	
	@ViewBuilder
	private var matchSplittingSection: some View {
		let totalMatchesRaw = cachedModuleStats[.matchDetails]?.bytes ?? 0
		let totalMatchesEst = max(Int64(1024), Int64((Double(totalMatchesRaw) * Double(0.22)).rounded()))
		let maxMonthlyEst = cachedMonthlyBuckets.map(\.estimatedArchiveBytes).max() ?? 0
		let maxWeeklyEst = cachedWeeklyBuckets.map(\.estimatedArchiveBytes).max() ?? 0
		let hasOtherActiveModules = selectedModules.contains { $0 != .matchDetails && effectiveItemCount(for: $0) > 0 }
		
		VStack(alignment: .leading, spacing: 8) {
			SettingsSectionHeader("Match History Splitting")
			
			SettingsCard {
				let totalEstStr = totalMatchesEst.formatted(.byteCount(style: .file))
				let totalRawStr = totalMatchesRaw.formatted(.byteCount(style: .file))
				splitModeRow(
					mode: .none,
					subtitle: String(localized: "1 archive • ~\(totalEstStr) est. (\(totalRawStr) raw)")
				)
				
				SettingsRowDivider(leadingInset: 54)
				
				let monthlyCount = cachedMonthlyBuckets.count
				let maxMonthlyStr = maxMonthlyEst.formatted(.byteCount(style: .file))
				splitModeRow(
					mode: .monthly,
					subtitle: monthlyCount == 1
						? String(localized: "1 period • up to ~\(maxMonthlyStr)/file")
						: String(localized: "\(monthlyCount) periods • up to ~\(maxMonthlyStr)/file")
				)
				
				SettingsRowDivider(leadingInset: 54)
				
				let weeklyCount = cachedWeeklyBuckets.count
				let maxWeeklyStr = maxWeeklyEst.formatted(.byteCount(style: .file))
				splitModeRow(
					mode: .weekly,
					subtitle: weeklyCount == 1
						? String(localized: "1 week • up to ~\(maxWeeklyStr)/file")
						: String(localized: "\(weeklyCount) weeks • up to ~\(maxWeeklyStr)/file")
				)
				
				if splitMode != .none && !activeBuckets.isEmpty {
					SettingsRowDivider()
					
					Button {
						withAnimation(.easeInOut(duration: Double(0.2))) {
							isPeriodListExpanded.toggle()
						}
					} label: {
						HStack(spacing: 12) {
							Image(systemName: "calendar.badge.checkmark")
								.font(.system(size: 16))
								.foregroundStyle(.tint)
								.frame(width: 24)
							
							VStack(alignment: .leading, spacing: 2) {
								Text("Select Periods")
									.font(.body)
									.foregroundStyle(.primary)
								
								let selectedCount = activeSelectedBuckets.count
								let estSelected = activeSelectedBuckets.reduce(Int64(0)) { $0 + $1.estimatedArchiveBytes }
								Text("\(selectedCount) of \(activeBuckets.count) selected • ~\(estSelected.formatted(.byteCount(style: .file))) matches est.")
									.font(.caption.monospacedDigit())
									.foregroundStyle(.secondary)
							}
							
							Spacer()
							
							Image(systemName: isPeriodListExpanded ? "chevron.up" : "chevron.down")
								.font(.caption.weight(.semibold))
								.foregroundStyle(.secondary)
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 12)
						.contentShape(Rectangle())
					}
					.buttonStyle(.plain)
					
					if isPeriodListExpanded {
						SettingsRowDivider(leadingInset: 16)
						
						HStack(spacing: 10) {
							if hasOtherActiveModules {
								Label("Core data exported in separate archive", systemImage: "doc.fill")
									.font(.caption2)
									.foregroundStyle(.secondary)
							}
							Spacer()
							Button("All") {
								setAllPeriodsSelected(true)
							}
							.font(.caption.weight(.semibold))
							
							Button("Clear") {
								setAllPeriodsSelected(false)
							}
							.font(.caption.weight(.semibold))
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 8)
						
						if activeBuckets.count > 6 {
							ScrollView {
								periodListRows
							}
							.frame(maxHeight: 340)
						} else {
							periodListRows
						}
					}
				}
			}
			
			if let reason = cachedRecommendation?.reason {
				SettingsFooter("\(reason) Split exports produce independent .rbbackup files that can be batch-imported together.")
			}
		}
	}
	
	private func splitModeRow(mode: BackupMatchSplitMode, subtitle: String) -> some View {
		let isSelected = splitMode == mode
		let isRecommended = cachedRecommendation?.recommendedMode == mode
		
		return Button {
			splitMode = mode
			if mode != .none {
				isPeriodListExpanded = true
			}
		} label: {
			HStack(spacing: 14) {
				Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
					.font(.system(size: 20))
					.foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
					.frame(width: 24)
				
				VStack(alignment: .leading, spacing: 2) {
					HStack(spacing: 6) {
						Text(mode.localizedTitle)
							.font(.body)
							.foregroundStyle(.primary)
						
						if isRecommended {
							Text("Recommended")
								.font(.caption2.weight(.semibold))
								.foregroundStyle(Color.valorantPositive)
								.padding(.horizontal, 6)
								.padding(.vertical, 2)
								.background(Color.valorantPositive.opacity(Double(0.14)), in: Capsule())
						}
					}
					
					Text(subtitle)
						.font(.caption.monospacedDigit())
						.foregroundStyle(.secondary)
				}
				
				Spacer()
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
			.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
	}
	
	private var periodListRows: some View {
		LazyVStack(spacing: 0) {
			ForEach(activeBuckets) { bucket in
				SettingsRowDivider(leadingInset: 54)
				periodSelectionRow(bucket: bucket)
			}
		}
	}
	
	private func periodSelectionRow(bucket: BackupMatchPeriodBucket) -> some View {
		let isSelected = activeSelectedPeriodIDs.contains(bucket.id)
		return Button {
			togglePeriodSelection(bucket.id)
		} label: {
			HStack(spacing: 14) {
				Image(systemName: isSelected ? "checkmark.square.fill" : "square")
					.font(.system(size: 18))
					.foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
					.frame(width: 24)
				
				VStack(alignment: .leading, spacing: 2) {
					Text(bucket.displayTitle)
						.font(.subheadline.weight(.medium))
						.foregroundStyle(isSelected ? .primary : .secondary)
					
					Text(bucket.subtitleText)
						.font(.caption.monospacedDigit())
						.foregroundStyle(.secondary)
				}
				
				Spacer()
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 10)
			.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
	}
	
	private func togglePeriodSelection(_ id: String) {
		switch splitMode {
		case .none: break
		case .monthly:
			if selectedMonthIDs.contains(id) {
				selectedMonthIDs.remove(id)
			} else {
				selectedMonthIDs.insert(id)
			}
		case .weekly:
			if selectedWeekIDs.contains(id) {
				selectedWeekIDs.remove(id)
			} else {
				selectedWeekIDs.insert(id)
			}
		}
	}
	
	private func setAllPeriodsSelected(_ selected: Bool) {
		switch splitMode {
		case .none: break
		case .monthly:
			selectedMonthIDs = selected ? Set(cachedMonthlyBuckets.map(\.id)) : []
		case .weekly:
			selectedWeekIDs = selected ? Set(cachedWeeklyBuckets.map(\.id)) : []
		}
	}
	
	private func applyPeriodMetadata(
		monthly: [BackupMatchPeriodBucket],
		weekly: [BackupMatchPeriodBucket],
		recommendation: BackupSplitRecommendation
	) {
		let monthlyIDs = Set(monthly.map(\.id))
		let weeklyIDs = Set(weekly.map(\.id))
		
		cachedMonthlyBuckets = monthly
		cachedWeeklyBuckets = weekly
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
	
	private var securitySection: some View {
		VStack(alignment: .leading, spacing: 8) {
			SettingsSectionHeader("Security & Tamper Protection")
			
			SettingsCard {
				HStack(alignment: .top, spacing: 14) {
					Image(systemName: "checkmark.shield")
						.font(.system(size: 18))
						.foregroundStyle(Color.valorantPositive)
						.frame(width: 24)
					
					VStack(alignment: .leading, spacing: 2) {
						Text("Signed & Integrity-Protected")
							.font(.body)
						Text("Every export is LZFSE-compressed and sealed with SHA-256 hashes, HMAC-SHA256, and your device's Keychain ECDSA signature.")
							.font(.caption)
							.foregroundStyle(.secondary)
					}
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 12)
				
				SettingsRowDivider()
				
				Toggle(isOn: $encryptWithPassword) {
					HStack(spacing: 14) {
						Image(systemName: "lock")
							.font(.system(size: 18))
							.foregroundStyle(.tint)
							.frame(width: 24)
						
						Text("Encrypt with Password (AES-256)")
							.font(.body)
					}
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 12)
				
				if encryptWithPassword {
					SettingsRowDivider(leadingInset: 16)
					
					VStack(spacing: 10) {
						SecureField("Backup Password", text: $password)
							.textContentType(.newPassword)
							.padding(.horizontal, 12)
							.padding(.vertical, 10)
							.background(Color.groupedBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
						
						SecureField("Confirm Password", text: $confirmPassword)
							.textContentType(.newPassword)
							.padding(.horizontal, 12)
							.padding(.vertical, 10)
							.background(Color.groupedBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
						
						if let validation = passwordValidationError {
							HStack(spacing: 6) {
								Image(systemName: "exclamationmark.triangle.fill")
									.font(.caption)
								Text(validation)
									.font(.caption)
								Spacer()
							}
							.foregroundStyle(.orange)
						}
					}
					.padding(16)
				}
			}
			
			SettingsFooter("Optional password encryption uses PBKDF2-HMAC-SHA256 + AES-256-GCM. If you forget your password, the archive cannot be decrypted.")
		}
	}
	
	private var exportButtonTitle: String {
		if isExporting {
			return exportProgressText ?? String(localized: "Building Verified Archive…")
		}
		guard splitMode != .none,
		      selectedModules.contains(.matchDetails),
		      !activeSelectedBuckets.isEmpty else {
			return String(localized: "Create .rbbackup Archive")
		}
		let coreCount = selectedModules.contains { $0 != .matchDetails && effectiveItemCount(for: $0) > 0 } ? 1 : 0
		let totalFiles = coreCount + activeSelectedBuckets.count
		return totalFiles > 1
			? String(localized: "Create \(totalFiles) .rbbackup Archives")
			: String(localized: "Create .rbbackup Archive")
	}
	
	private var exportActionSection: some View {
		VStack(spacing: 8) {
			Button {
				runExport()
			} label: {
				HStack(spacing: 10) {
					if isExporting {
						ProgressView()
							.tint(.white)
					} else {
						Image(systemName: "arrow.up.doc.fill")
					}
					Text(exportButtonTitle)
						.font(.headline)
				}
				.foregroundStyle(.white)
				.frame(maxWidth: .infinity)
				.padding(.vertical, 15)
				.background(
					canExport ? Color.accentColor : Color.secondary.opacity(Double(0.35)),
					in: RoundedRectangle(cornerRadius: 16, style: .continuous)
				)
			}
			.buttonStyle(.plain)
			.disabled(!canExport)
			
			if cachedEstimatedSelectedDiskBytes > 0 {
				Text("Raw JSON on disk: \(cachedEstimatedSelectedDiskBytes, format: .byteCount(style: .file)) (compressed in archive)")
					.font(.caption.monospacedDigit())
					.foregroundStyle(.secondary)
			}
		}
		.padding(.top, 4)
	}
	
	private func generatedArchivesRows(parts: [BackupExportPart]) -> some View {
		LazyVStack(spacing: 0) {
			ForEach(Array(parts.enumerated()), id: \.element.id) { index, part in
				HStack(spacing: 12) {
					Image(systemName: "lock.doc.fill")
						.font(.system(size: 16))
						.foregroundStyle(.tint)
						.frame(width: 22)
					
					VStack(alignment: .leading, spacing: 2) {
						Text(part.label)
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(.primary)
						Text(part.fileURL.lastPathComponent)
							.font(.caption2.monospaced())
							.foregroundStyle(.secondary)
							.lineLimit(1)
							.truncationMode(.middle)
						let formattedBytes = part.byteCount.formatted(.byteCount(style: .file))
						Group {
							if part.itemCount == 1 {
								Text("1 item • \(formattedBytes)")
							} else {
								Text("\(part.itemCount) items • \(formattedBytes)")
							}
						}
						.font(.caption.monospacedDigit())
						.foregroundStyle(.secondary)
					}
					
					Spacer()
					
					Button {
						documentExportURLs = [part.fileURL]
					} label: {
						Image(systemName: "folder.badge.plus")
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(.tint)
							.padding(8)
							.background(Color.accentColor.opacity(Double(0.12)), in: Circle())
					}
					.buttonStyle(.plain)
					
					ShareLink(
						item: part.fileURL,
						preview: SharePreview(part.fileURL.lastPathComponent, icon: Image(systemName: "lock.doc"))
					) {
						Image(systemName: "square.and.arrow.up")
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(.tint)
							.padding(8)
							.background(Color.groupedBackground, in: Circle())
					}
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 10)
				
				if index < parts.count - 1 {
					SettingsRowDivider(leadingInset: 50)
				}
			}
		}
	}
	
	private func exportReadySheet(result: BackupExportResult) -> some View {
		ScrollView {
			VStack(spacing: 16) {
				if result.isMultiFile {
					SettingsHeroCard(
						icon: "checkmark.seal.fill",
						title: "Backups Ready",
						subtitle: "\(result.parts.count) signed .rbbackup archives have been created and sealed against tampering."
					)
				} else {
					SettingsHeroCard(
						icon: "checkmark.seal.fill",
						title: "Backup Ready",
						subtitle: "Your verified .rbbackup archive has been created and sealed against tampering."
					)
				}
				
				SettingsCard {
					if result.isMultiFile {
						summaryRow(title: "Files", value: "\(result.parts.count)")
						SettingsRowDivider(leadingInset: 16)
						summaryRow(title: "Total Size", value: result.byteCount.formatted(.byteCount(style: .file)))
					} else {
						summaryRow(title: "File Name", value: result.fileURL.lastPathComponent)
						SettingsRowDivider(leadingInset: 16)
						summaryRow(title: "Archive Size", value: result.byteCount.formatted(.byteCount(style: .file)))
					}
					SettingsRowDivider(leadingInset: 16)
					summaryRow(title: "Categories", value: "\(result.moduleCount)")
					SettingsRowDivider(leadingInset: 16)
					summaryRow(title: "Items", value: "\(result.totalItems)")
					SettingsRowDivider(leadingInset: 16)
					summaryRow(title: "Players", value: "\(result.playerCount)")
					SettingsRowDivider(leadingInset: 16)
					summaryRow(
						title: "Protection",
						value: result.isEncrypted ? String(localized: "AES-256-GCM + ECDSA") : String(localized: "SHA-256 + ECDSA")
					)
					SettingsRowDivider(leadingInset: 16)
					summaryRow(title: "Device Key ID", value: result.fingerprint, monospaced: true)
				}
				
				if result.isMultiFile {
					VStack(alignment: .leading, spacing: 8) {
						SettingsSectionHeader("Generated Archives")
						
						SettingsCard {
							if result.parts.count > 6 {
								ScrollView {
									generatedArchivesRows(parts: result.parts)
								}
								.frame(maxHeight: 320)
							} else {
								generatedArchivesRows(parts: result.parts)
							}
						}
					}
				}
				
				VStack(spacing: 12) {
					Button {
						documentExportURLs = result.fileURLs
					} label: {
						Label(
							result.isMultiFile
								? String(localized: "Save All \(result.parts.count) Files to Files…")
								: String(localized: "Save to Files…"),
							systemImage: "folder.badge.plus"
						)
						.font(.headline)
						.foregroundStyle(.white)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 14)
						.background(Color.accentColor, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
					}
					.buttonStyle(.plain)
					
					if result.isMultiFile {
						ShareLink(
							items: result.fileURLs,
							preview: { url in
								SharePreview(url.lastPathComponent, icon: Image(systemName: "lock.doc"))
							}
						) {
							Label("Share All via AirDrop / Apps…", systemImage: "square.and.arrow.up")
								.font(.headline)
								.foregroundStyle(.tint)
								.frame(maxWidth: .infinity)
								.padding(.vertical, 14)
								.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
								.cardStroke(AppRadius.compactCard, colorScheme: colorScheme)
						}
					} else {
						ShareLink(
							item: result.fileURL,
							preview: SharePreview(result.fileURL.lastPathComponent, icon: Image(systemName: "lock.doc"))
						) {
							Label("Share via AirDrop / Apps…", systemImage: "square.and.arrow.up")
								.font(.headline)
								.foregroundStyle(.tint)
								.frame(maxWidth: .infinity)
								.padding(.vertical, 14)
								.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
								.cardStroke(AppRadius.compactCard, colorScheme: colorScheme)
						}
					}
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Export Complete")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .confirmationAction) {
				Button("Done") {
					cleanupTemporaryExport()
				}
			}
		}
		.background(
			DocumentExporterPresenter(urls: $documentExportURLs)
				.frame(width: 0, height: 0)
		)
	}
	
	private func summaryRow(title: LocalizedStringKey, value: String, monospaced: Bool = false) -> some View {
		HStack {
			Text(title)
				.font(.body)
				.foregroundStyle(.secondary)
			Spacer()
			Text(value)
				.font(monospaced ? .footnote.monospaced() : .body.monospacedDigit())
				.foregroundStyle(.primary)
				.lineLimit(1)
				.truncationMode(.middle)
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 12)
	}
	
	private func loadInventory() async {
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
			let stats = built.computeModuleStats(selectedPlayers: initialSelection)
			let monthly = built.computePeriodBuckets(mode: .monthly, selectedPlayers: initialSelection)
			let weekly = built.computePeriodBuckets(mode: .weekly, selectedPlayers: initialSelection)
			let recommendation = built.computeSplitRecommendation(selectedPlayers: initialSelection)
			return (stats, monthly, weekly, recommendation)
		}.value
		guard !Task.isCancelled else { return }
		
		inventory = built
		selectedPlayerIDs = initialSelection
		isUsingSavedSelection = usingSaved
		cachedModuleStats = computed.0
		applyPeriodMetadata(monthly: computed.1, weekly: computed.2, recommendation: computed.3)
		recomputeSelectionTotals()
		isLoadingInventory = false
	}
	
	private func runExport() {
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
					onProgress: { status in
						exportProgressText = status
					}
				)
				if Task.isCancelled {
					for url in result.fileURLs {
						try? FileManager.default.removeItem(at: url)
					}
					return
				}
				exportResult = result
			} catch is CancellationError {
				return
			} catch {
				exportError = error.localizedDescription
			}
		}
	}
	
	private func cleanupTemporaryExport() {
		documentExportURLs = []
		if let urls = exportResult?.fileURLs {
			for url in urls {
				try? FileManager.default.removeItem(at: url)
			}
		}
		exportResult = nil
	}
}

private struct DocumentExporterPresenter: UIViewControllerRepresentable {
	@Binding var urls: [URL]
	
	func makeCoordinator() -> Coordinator {
		Coordinator(parent: self)
	}
	
	func makeUIViewController(context: Context) -> UIViewController {
		UIViewController()
	}
	
	func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
		context.coordinator.parent = self
		guard !urls.isEmpty, context.coordinator.presentedPicker == nil else { return }
		
		let picker = UIDocumentPickerViewController(forExporting: urls, asCopy: true)
		picker.delegate = context.coordinator
		context.coordinator.presentedPicker = picker
		
		DispatchQueue.main.async {
			let host: UIViewController?
			if uiViewController.viewIfLoaded?.window != nil, uiViewController.presentedViewController == nil {
				host = uiViewController
			} else {
				host = Self.topViewController()
			}
			guard let host, host.presentedViewController == nil else {
				context.coordinator.presentedPicker = nil
				self.urls = []
				return
			}
			host.present(picker, animated: true)
		}
	}
	
	private static func topViewController() -> UIViewController? {
		let keyWindow = UIApplication.shared.connectedScenes
			.compactMap { $0 as? UIWindowScene }
			.flatMap(\.windows)
			.first(where: \.isKeyWindow)
			?? UIApplication.shared.connectedScenes
			.compactMap { $0 as? UIWindowScene }
			.flatMap(\.windows)
			.first
		var current = keyWindow?.rootViewController
		while let presented = current?.presentedViewController {
			current = presented
		}
		return current
	}
	
	final class Coordinator: NSObject, UIDocumentPickerDelegate {
		var parent: DocumentExporterPresenter
		weak var presentedPicker: UIDocumentPickerViewController?
		
		init(parent: DocumentExporterPresenter) {
			self.parent = parent
		}
		
		func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
			finish()
		}
		
		func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
			finish()
		}
		
		private func finish() {
			presentedPicker = nil
			Task { @MainActor [weak self] in
				self?.parent.urls = []
			}
		}
	}
}
