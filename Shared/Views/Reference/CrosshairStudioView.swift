import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct CrosshairStudioView: View {
	private enum StudioTab: String, CaseIterable, Identifiable {
		case cloud = "In-Game"
		case library = "Library"
		case explore = "Explore"
		
		var id: String { rawValue }
		var localizedTitle: String {
			switch self {
			case .cloud: return String(localized: "In-Game")
			case .library: return String(localized: "Library")
			case .explore: return String(localized: "Explore")
			}
		}
	}
	
	@EnvironmentObject private var accountManager: AccountManager
	@EnvironmentObject private var savedStore: SavedCrosshairStore
	@StateObject private var databaseStore = CrosshairDatabaseStore.shared
	@StateObject private var cloudCache = CloudCrosshairCacheStore.shared
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	@Environment(\.socialManagerRef) private var socialManager
	
	@State private var activeTab: StudioTab = .explore
	@State private var cloudSettings: PlayerSettings?
	@State private var parsedCloud: ParsedPlayerSettings?
	@State private var isLoadingCloud = false
	@State private var cloudError: String?
	
	@State private var selectedCrosshair: CrosshairProfile = CrosshairProfile.presets.first ?? CrosshairProfile(name: "Default")
	@State private var cachedSelectedCode: String = (CrosshairProfile.presets.first ?? CrosshairProfile(name: "Default")).shareCode
	@State private var selectedTileID: String?
	@State private var isValorantRunning = false
	@State private var previewBackground: CrosshairPreviewBackground = .dark
	@State private var isShowingBackgroundPicker = false
	@State private var simulateMovementError = false
	@State private var simulateFiringError = false
	@State private var copiedCode = false
	@State private var copiedTileID: String?
	@State private var copyResetTask: Task<Void, Never>?
	@State private var statusBanner: String?
	@State private var errorBanner: String?
	
	@State private var creatorProfile: CrosshairProfile?
	@State private var compareTargetProfile: CrosshairProfile?
	@State private var isShowingImportAlert = false
	@State private var importCodeText = ""
	@State private var slotPickerTarget: CrosshairProfile?
	@State private var pendingCloudDelete: (index: Int, profile: CrosshairProfile)?
	@State private var isUploadingToCloud = false
	
	@State private var searchQuery = ""
	@State private var databaseFilter: CrosshairDatabaseFilter = .all
	@State private var selectedTraits: Set<CrosshairTraitFilter> = []
	@State private var loadedDatabaseItems: [CrosshairDatabasePageItem] = []
	@State private var totalMatchingCount = 0
	@State private var isLoadingMoreEntries = false
	@State private var hasCompletedInitialQuery = false
	private let databasePageSize = 60
	
	var body: some View {
		studioMainContent
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle("Crosshairs")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar { studioToolbar }
			.observingValorantRunning($isValorantRunning)
			.task {
				async let dbTask: Void = databaseStore.loadIfNeeded()
				async let cloudTask: Void = loadCachedCloudOrFetch()
				async let socialTask: Void = {
					await socialManager?.connectIfNeeded(using: accountManager.activeAccount?.client)
				}()
				_ = await (dbTask, cloudTask, socialTask)
				isValorantRunning = socialManager?.isValorantRunning(for: accountManager.activeAccount?.id) ?? false
			}
			.task(id: databaseQueryKey) {
				await runInitialDatabaseQuery()
			}
			.sheet(item: $compareTargetProfile) { rightProfile in
				compareSheetContent(rightProfile: rightProfile)
			}
			.sheet(item: $creatorProfile) { profile in
				creatorSheetContent(profile: profile)
			}
			.sheet(isPresented: $isShowingBackgroundPicker) {
				NavigationStack {
					CrosshairBackgroundPickerSheet(
						selectedBackground: $previewBackground,
						previewLayer: selectedCrosshair.primary
					)
				}
			}
			.sheet(item: $slotPickerTarget) { profile in
				slotPickerSheetContent(profile: profile)
			}
			.alert(
				"Delete In-Game Crosshair?",
				isPresented: Binding(
					get: { pendingCloudDelete != nil },
					set: { if !$0 { pendingCloudDelete = nil } }
				),
				presenting: pendingCloudDelete
			) { target in
				Button("Delete", role: .destructive) {
					pendingCloudDelete = nil
					Task { await deleteCloudCrosshair(at: target.index, name: target.profile.name) }
				}
				Button("Cancel", role: .cancel) { pendingCloudDelete = nil }
			} message: { target in
				Text("Remove \"\(target.profile.name)\" (Slot \(target.index + 1)) from Riot Cloud.")
			}
			.alert("Import Crosshair Code", isPresented: $isShowingImportAlert) {
				TextField("0;P;c;5;...", text: $importCodeText)
				Button("Import") {
					if var parsed = CrosshairCodeCodec.parse(importCodeText) {
						parsed.name = String(localized: "Imported")
						savedStore.save(parsed)
						selectCrosshair(parsed, tileID: "saved-\(parsed.id)")
						activeTab = .library
						statusBanner = String(localized: "Imported crosshair code.")
					} else {
						errorBanner = String(localized: "Invalid crosshair code format.")
					}
					importCodeText = ""
				}
				Button("Cancel", role: .cancel) { importCodeText = "" }
			} message: {
				Text("Paste a VALORANT crosshair code (e.g. 0;P;c;5;...).")
			}
	}
	
	private var studioMainContent: some View {
		VStack(spacing: 0) {
			pinnedPreviewStage
			
			Divider().opacity(Double(0.28))
			
			ReconSegmentedBar(
				options: StudioTab.allCases,
				selection: $activeTab,
				label: \.localizedTitle
			)
			.padding(.horizontal, 16)
			.padding(.vertical, 10)
			.background(Color.groupedBackground)
			
			ScrollView {
				LazyVStack(alignment: .leading, spacing: 14) {
					if let statusBanner {
						bannerView(text: statusBanner, tint: .valorantPositive, icon: "checkmark.circle.fill") {
							self.statusBanner = nil
						}
					}
					if let errorBanner {
						bannerView(text: errorBanner, tint: .valorantRed, icon: "exclamationmark.triangle.fill") {
							self.errorBanner = nil
						}
					}
					
					activeTabContent
				}
				.padding(.horizontal, 16)
				.padding(.top, 2)
				.padding(.bottom, 20)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.refreshable {
				await fetchCloudCrosshairs(force: true)
			}
		}
	}
	
	@ViewBuilder
	private var activeTabContent: some View {
		switch activeTab {
		case .cloud:
			CrosshairCloudSectionView(
				parsedCloud: parsedCloud,
				isLoading: isLoadingCloud,
				cloudError: cloudError,
				isValorantRunning: isValorantRunning,
				hasAccount: accountManager.activeAccount != nil,
				isUploadingToCloud: isUploadingToCloud,
				selectedTileID: selectedTileID,
				copiedTileID: copiedTileID,
				onSelect: { selectCrosshair($0, tileID: $1) },
				onCopy: { copyCode($0, tileID: $1) },
				onEdit: { creatorProfile = $0 },
				onCompare: { openComparison(with: $0) },
				onDelete: { pendingCloudDelete = ($0, $1) }
			)
		case .library:
			CrosshairLibrarySectionView(
				savedCrosshairs: savedStore.savedCrosshairs,
				isValorantRunning: isValorantRunning,
				selectedTileID: selectedTileID,
				copiedTileID: copiedTileID,
				onSelect: { selectCrosshair($0, tileID: $1) },
				onCopy: { copyCode($0, tileID: $1) },
				onEdit: { creatorProfile = $0 },
				onAddToGame: { slotPickerTarget = $0 },
				onDelete: { savedStore.delete(id: $0.id) }
			)
		case .explore:
			CrosshairDatabaseSectionView(
				databaseStore: databaseStore,
				searchQuery: $searchQuery,
				databaseFilter: $databaseFilter,
				selectedTraits: $selectedTraits,
				loadedItems: $loadedDatabaseItems,
				totalMatchingCount: $totalMatchingCount,
				isLoadingMore: $isLoadingMoreEntries,
				hasCompletedInitialQuery: $hasCompletedInitialQuery,
				selectedCrosshairID: selectedCrosshair.id,
				selectedCode: cachedSelectedCode,
				selectedTileID: selectedTileID,
				copiedTileID: copiedTileID,
				onSelect: { item in
					selectCrosshair(item.profile, tileID: "vcrdb-\(item.entry.id)", code: item.entry.code)
				},
				onCopy: { code, tileID in
					copyCode(code, tileID: tileID)
				},
				onCompare: { openComparison(with: $0) },
				onLoadMore: { Task { await loadNextDatabasePage() } }
			)
		}
	}
	
	private func compareSheetContent(rightProfile: CrosshairProfile) -> some View {
		NavigationStack {
			CrosshairCompareView(
				initialLeft: selectedCrosshair,
				initialRight: rightProfile,
				availableProfiles: availableComparisonProfiles,
				initialBackground: previewBackground
			) { winner in
				selectCrosshair(winner, tileID: nil)
			}
		}
	}
	
	private func creatorSheetContent(profile: CrosshairProfile) -> some View {
		NavigationStack {
			CrosshairCreatorView(
				initialProfile: profile,
				cloudSettings: cloudSettings,
				parsedCloud: parsedCloud,
				onSavedLocally: { saved in
					selectCrosshair(saved, tileID: "saved-\(saved.id)")
					statusBanner = String(localized: "Saved \"\(saved.name)\" to your Crosshair Library.")
				},
				onAddedToGame: { updatedSettings, message in
					cloudSettings = updatedSettings
					parsedCloud = try? PlayerSettingsPayloadCodec.parse(updatedSettings.data)
					cloudCache.save(updatedSettings, for: accountManager.activeAccount?.id)
					statusBanner = message
				}
			)
		}
	}
	
	private func slotPickerSheetContent(profile: CrosshairProfile) -> some View {
		NavigationStack {
			AddCrosshairToGameSheet(
				profile: profile,
				cloudSettings: cloudSettings,
				parsedCloud: parsedCloud
			) { updatedSettings, message in
				cloudSettings = updatedSettings
				parsedCloud = try? PlayerSettingsPayloadCodec.parse(updatedSettings.data)
				cloudCache.save(updatedSettings, for: accountManager.activeAccount?.id)
				statusBanner = message
			}
		}
	}
	
	private func runInitialDatabaseQuery() async {
		guard databaseStore.isLoaded else { return }
		if !searchQuery.isEmpty {
			try? await Task.sleep(nanoseconds: 120_000_000)
			guard !Task.isCancelled else { return }
		}
		let page = await databaseStore.queryPageItems(
			query: searchQuery,
			filter: databaseFilter,
			traits: selectedTraits,
			limit: databasePageSize,
			offset: 0,
			includeCount: true
		)
		guard !Task.isCancelled else { return }
		loadedDatabaseItems = page.items
		totalMatchingCount = page.totalCount ?? page.items.count
		isLoadingMoreEntries = false
		hasCompletedInitialQuery = true
	}
	
	private var databaseQueryKey: String {
		let traitKey = selectedTraits.map(\.rawValue).sorted().joined(separator: ",")
		return "\(searchQuery)|\(databaseFilter.rawValue)|\(traitKey)|\(databaseStore.isLoaded)"
	}
	
	private var studioToolbar: some ToolbarContent {
		ToolbarItemGroup(placement: .navigationBarTrailing) {
			Button {
				openComparison(with: defaultComparisonPartner)
			} label: {
				Image(systemName: "square.split.2x1")
			}
			.accessibilityLabel("Compare Crosshairs")
			
			Button {
				creatorProfile = CrosshairProfile(name: "Custom")
			} label: {
				Image(systemName: "plus")
			}
			.accessibilityLabel("Create Crosshair")
			
			Menu {
				Button {
					pasteFromClipboard()
				} label: {
					Label("Paste Code", systemImage: "doc.on.clipboard")
				}
				Button {
					isShowingImportAlert = true
				} label: {
					Label("Import Code…", systemImage: "square.and.arrow.down")
				}
				Button {
					isShowingBackgroundPicker = true
				} label: {
					Label("Change Preview Background", systemImage: "photo.on.rectangle")
				}
			} label: {
				Image(systemName: "ellipsis.circle")
			}
		}
	}
	
	private var pinnedPreviewStage: some View {
		VStack(spacing: 10) {
			ZStack(alignment: .bottomLeading) {
				CrosshairStageBackground(style: previewBackground)
				CrosshairCanvasView(
					layer: selectedCrosshair.primary,
					scale: 3.1,
					simulateMovementError: simulateMovementError,
					simulateFiringError: simulateFiringError
				)
				.frame(maxWidth: .infinity, maxHeight: .infinity)
				
				HStack {
					Text(selectedCrosshair.name)
						.font(.caption.weight(.bold))
						.foregroundStyle(.white)
						.lineLimit(1)
						.padding(.horizontal, 10)
						.padding(.vertical, 5)
						.background(.black.opacity(Double(0.55)), in: Capsule())
					Spacer()
					Button {
						isShowingBackgroundPicker = true
					} label: {
						HStack(spacing: 4) {
							Image(systemName: "photo.fill")
							Text(previewBackground.localizedTitle)
						}
						.font(.caption2.weight(.semibold))
						.foregroundStyle(.white)
						.padding(.horizontal, 9)
						.padding(.vertical, 5)
						.background(.black.opacity(Double(0.55)), in: Capsule())
					}
				}
				.padding(8)
			}
			.frame(height: 148)
			.frame(maxWidth: .infinity)
			.clipShape(RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
			.overlay {
				RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
					.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.75)
			}
			
			HStack(spacing: 8) {
				compactActionPill(
					title: copiedCode ? "Copied" : "Copy",
					icon: copiedCode ? "checkmark" : "doc.on.doc",
					tint: copiedCode ? .valorantPositive : appAccent,
					filled: false
				) {
					copyCode(cachedSelectedCode, tileID: nil)
				}
				
				compactActionPill(title: "Edit", icon: "slider.horizontal.3", tint: appAccent, filled: false) {
					creatorProfile = selectedCrosshair
				}
				
				if accountManager.activeAccount != nil {
					compactActionPill(
						title: "In-Game",
						icon: "icloud.and.arrow.up",
						tint: isValorantRunning ? .secondary : appAccent,
						filled: !isValorantRunning
					) {
						slotPickerTarget = selectedCrosshair
					}
					.disabled(isValorantRunning)
				}
				
				Button {
					simulateMovementError.toggle()
				} label: {
					Image(systemName: "figure.walk")
						.font(.caption.weight(.bold))
						.foregroundStyle(simulateMovementError ? Color.white : Color.secondary)
						.frame(width: 34, height: 34)
						.background(
							simulateMovementError ? appAccent : Color.secondaryGroupedBackground,
							in: Circle()
						)
				}
				.buttonStyle(.reconCardPress)
				.accessibilityLabel("Simulate Movement Error")
				
				Button {
					simulateFiringError.toggle()
				} label: {
					Image(systemName: "flame.fill")
						.font(.caption.weight(.bold))
						.foregroundStyle(simulateFiringError ? Color.white : Color.secondary)
						.frame(width: 34, height: 34)
						.background(
							simulateFiringError ? appAccent : Color.secondaryGroupedBackground,
							in: Circle()
						)
				}
				.buttonStyle(.reconCardPress)
				.accessibilityLabel("Simulate Firing Error")
			}
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 10)
		.background(Color.groupedBackground)
	}
	
	private func compactActionPill(
		title: LocalizedStringKey,
		icon: String,
		tint: Color,
		filled: Bool,
		action: @escaping () -> Void
	) -> some View {
		Button(action: action) {
			HStack(spacing: 4) {
				Image(systemName: icon)
					.font(.system(size: 11, weight: .bold))
				Text(title)
					.font(.caption.weight(.bold))
					.lineLimit(1)
					.minimumScaleFactor(0.85)
			}
			.foregroundStyle(filled ? Color.white : tint)
			.frame(maxWidth: .infinity)
			.frame(height: 34)
			.background(
				filled ? tint : tint.opacity(Double(0.14)),
				in: Capsule()
			)
		}
		.buttonStyle(.reconCardPress)
	}
}

private extension CrosshairStudioView {
	// MARK: - Actions
	
	private func selectCrosshair(_ profile: CrosshairProfile, tileID: String?, code: String? = nil) {
		withAnimation(.easeInOut(duration: Double(0.15))) {
			selectedCrosshair = profile
			cachedSelectedCode = code ?? profile.shareCode
			selectedTileID = tileID
			copiedCode = false
		}
	}
	
	private var defaultComparisonPartner: CrosshairProfile {
		if let activeIdx = parsedCloud?.activeCrosshairIndex,
		   let profiles = parsedCloud?.crosshairProfiles,
		   profiles.indices.contains(activeIdx),
		   profiles[activeIdx].shareCode != cachedSelectedCode {
			return profiles[activeIdx]
		}
		return CrosshairProfile.presets.first { $0.shareCode != cachedSelectedCode }
			?? CrosshairProfile(name: "Default")
	}
	
	private var availableComparisonProfiles: [CrosshairProfile] {
		var seen: Set<String> = []
		var result: [CrosshairProfile] = []
		let combined = (parsedCloud?.crosshairProfiles ?? []) + savedStore.savedCrosshairs + CrosshairProfile.presets
		for item in combined where seen.insert(item.shareCode).inserted {
			result.append(item)
		}
		return result
	}
	
	private func openComparison(with rightProfile: CrosshairProfile) {
		compareTargetProfile = rightProfile
	}
	
	private func copyCode(_ code: String, tileID: String?) {
		UIPasteboard.general.string = code
		AppHaptics.impact(.light)
		copyResetTask?.cancel()
		if let tileID {
			copiedTileID = tileID
		} else {
			copiedCode = true
		}
		copyResetTask = Task { @MainActor in
			try? await Task.sleep(nanoseconds: 1_800_000_000)
			guard !Task.isCancelled else { return }
			if let tileID {
				if copiedTileID == tileID { copiedTileID = nil }
			} else {
				copiedCode = false
			}
		}
	}
	
	private func pasteFromClipboard() {
		guard let raw = UIPasteboard.general.string,
			  var parsed = CrosshairCodeCodec.parse(raw) else {
			errorBanner = String(localized: "Clipboard does not contain a valid crosshair code.")
			return
		}
		parsed.name = String(localized: "Clipboard Import")
		savedStore.save(parsed)
		selectCrosshair(parsed, tileID: "saved-\(parsed.id)")
		activeTab = .library
		errorBanner = nil
		statusBanner = String(localized: "Imported crosshair from clipboard.")
	}
	
	private func loadNextDatabasePage() async {
		guard !isLoadingMoreEntries, loadedDatabaseItems.count < totalMatchingCount else { return }
		isLoadingMoreEntries = true
		defer { isLoadingMoreEntries = false }
		let offset = loadedDatabaseItems.count
		let page = await databaseStore.queryPageItems(
			query: searchQuery,
			filter: databaseFilter,
			traits: selectedTraits,
			limit: databasePageSize,
			offset: offset,
			includeCount: false
		)
		let existingIDs = Set(loadedDatabaseItems.map(\.id))
		let appended = page.items.filter { !existingIDs.contains($0.id) }
		loadedDatabaseItems.append(contentsOf: appended)
		if let updatedTotal = page.totalCount {
			totalMatchingCount = updatedTotal
		}
	}
	
	private func bannerView(text: String, tint: Color, icon: String, onDismiss: @escaping () -> Void) -> some View {
		HStack(spacing: 10) {
			Image(systemName: icon).foregroundStyle(tint)
			Text(text).font(.subheadline.weight(.medium))
			Spacer()
			Button(action: onDismiss) {
				Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
			}
			.buttonStyle(.plain)
		}
		.padding(14)
		.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme, accentTint: tint)
	}
	
	private func loadCachedCloudOrFetch() async {
		await cloudCache.awaitLoaded()
		let accountID = accountManager.activeAccount?.id
		if let cached = cloudCache.cachedSettings(for: accountID) {
			cloudSettings = cached
			parsedCloud = try? PlayerSettingsPayloadCodec.parse(cached.data)
			return
		}
		await fetchCloudCrosshairs(force: false)
	}
	
	private func fetchCloudCrosshairs(force: Bool) async {
		guard let account = accountManager.activeAccount else {
			cloudError = String(localized: "Sign in to load your in-game crosshair slots.")
			return
		}
		if !force {
			await cloudCache.awaitLoaded()
			if let cached = cloudCache.cachedSettings(for: account.id) {
				cloudSettings = cached
				parsedCloud = try? PlayerSettingsPayloadCodec.parse(cached.data)
				return
			}
		}
		isLoadingCloud = true
		cloudError = nil
		defer { isLoadingCloud = false }
		
		do {
			let settings = try await account.client.getPlayerSettings()
			cloudSettings = settings
			parsedCloud = try PlayerSettingsPayloadCodec.parse(settings.data)
			cloudCache.save(settings, for: account.id)
		} catch {
			if cloudSettings == nil {
				cloudError = error.localizedDescription
			}
		}
	}
	
	private func deleteCloudCrosshair(at slotIndex: Int, name: String) async {
		guard !isValorantRunning else {
			errorBanner = String(localized: "Close VALORANT on PC before modifying in-game crosshairs.")
			return
		}
		guard let account = accountManager.activeAccount,
			  let rawData = cloudSettings?.data else {
			errorBanner = String(localized: "Cloud settings not loaded.")
			return
		}
		isUploadingToCloud = true
		errorBanner = nil
		defer { isUploadingToCloud = false }
		
		do {
			let updatedData = try PlayerSettingsPayloadCodec.removingCrosshair(at: slotIndex, from: rawData)
			try await account.client.savePlayerSettings(updatedData)
			let updatedSettings = PlayerSettings(data: updatedData)
			cloudSettings = updatedSettings
			parsedCloud = try PlayerSettingsPayloadCodec.parse(updatedData)
			cloudCache.save(updatedSettings, for: account.id)
			statusBanner = String(localized: "Deleted \"\(name)\" (Slot \(slotIndex + 1)) from Riot Cloud.")
		} catch {
			errorBanner = error.localizedDescription
		}
	}
}
