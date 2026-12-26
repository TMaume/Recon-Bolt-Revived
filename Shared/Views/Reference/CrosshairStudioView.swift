import Combine
import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

// MARK: - VALORANT Running Warning Banner

struct ValorantRunningSettingsWarning: View {
	let message: LocalizedStringKey
	
	var body: some View {
		HStack(alignment: .top, spacing: 6) {
			Image(systemName: "exclamationmark.triangle.fill")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.orange)
				.padding(.top, 1)
			Text(message)
				.font(.caption)
				.foregroundStyle(.secondary)
				.fixedSize(horizontal: false, vertical: true)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}

// MARK: - Crosshairs Hub View (Selector + Studio)

struct CrosshairStudioView: View {
	@EnvironmentObject private var accountManager: AccountManager
	@EnvironmentObject private var savedStore: SavedCrosshairStore
	@StateObject private var databaseStore = CrosshairDatabaseStore.shared
	@StateObject private var cloudCache = CloudCrosshairCacheStore.shared
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.socialManagerRef) private var socialManager
	
	@State private var cloudSettings: PlayerSettings?
	@State private var parsedCloud: ParsedPlayerSettings?
	@State private var isLoadingCloud = false
	@State private var cloudError: String?
	
	@State private var selectedCrosshair: CrosshairProfile = CrosshairProfile.presets.first ?? CrosshairProfile(name: "Default")
	@State private var selectedTileID: String?
	@State private var isValorantRunning = false
	@State private var previewBackground: CrosshairPreviewBackground = .dark
	@State private var isShowingBackgroundPicker = false
	@State private var simulateMovementError = false
	@State private var simulateFiringError = false
	@State private var copiedCode = false
	@State private var statusBanner: String?
	@State private var errorBanner: String?
	
	@State private var isCloudExpanded = true
	@State private var isSavedExpanded = true
	@State private var isDatabaseExpanded = true
	
	@State private var creatorProfile: CrosshairProfile?
	@State private var compareTargetProfile: CrosshairProfile?
	@State private var isShowingImportAlert = false
	@State private var importCodeText = ""
	@State private var slotPickerTarget: CrosshairProfile?
	@State private var pendingCloudDelete: (index: Int, profile: CrosshairProfile)?
	@State private var isUploadingToCloud = false
	@State private var copiedTileID: String?
	
	@State private var searchQuery = ""
	@State private var databaseFilter: CrosshairDatabaseFilter = .all
	@State private var selectedTraits: Set<CrosshairTraitFilter> = []
	@State private var loadedDatabaseEntries: [CrosshairDatabaseEntry] = []
	@State private var totalMatchingCount = 0
	@State private var isLoadingMoreEntries = false
	private let databasePageSize = 60
	
	private let gridColumns = [
		GridItem(.flexible(), spacing: 8),
		GridItem(.flexible(), spacing: 8),
		GridItem(.flexible(), spacing: 8),
	]
	
	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 20) {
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
				
				selectedCrosshairHero
				
				quickActionsRow
				
				cloudCrosshairsSection
				
				if !savedStore.savedCrosshairs.isEmpty {
					savedCrosshairsSection
				}
				
				presetsSection
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Crosshairs")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItemGroup(placement: .navigationBarTrailing) {
				Button {
					openComparison(with: defaultComparisonPartner)
				} label: {
					Image(systemName: "square.split.2x1")
						.font(.subheadline.weight(.semibold))
				}
				.accessibilityLabel("Compare Crosshairs")
				
				Button {
					isShowingBackgroundPicker = true
				} label: {
					Image(systemName: "photo.on.rectangle")
						.font(.subheadline.weight(.semibold))
				}
				.accessibilityLabel("Change Preview Background")
			}
		}
		.refreshable {
			await fetchCloudCrosshairs(force: true)
		}
		.task {
			await databaseStore.loadIfNeeded()
			loadCachedCloudOrFetch()
			refreshValorantRunningState()
			await socialManager?.connectIfNeeded(using: accountManager.activeAccount?.client)
			refreshValorantRunningState()
		}
		.onAppear {
			refreshValorantRunningState()
		}
		.onChange(of: accountManager.activeAccount?.id) { _ in
			refreshValorantRunningState()
		}
		.onReceive(
			socialManager?.$myPresence.eraseToAnyPublisher()
				?? Empty(completeImmediately: false).eraseToAnyPublisher()
		) { _ in
			refreshValorantRunningState()
		}
		.task(id: "\(searchQuery)|\(databaseFilter.rawValue)|\(selectedTraits.map(\.rawValue).sorted().joined(separator: ","))|\(databaseStore.isLoaded)") {
			guard databaseStore.isLoaded else { return }
			if !searchQuery.isEmpty {
				try? await Task.sleep(nanoseconds: 120_000_000)
				if Task.isCancelled { return }
			}
			let page = await databaseStore.queryPage(
				query: searchQuery,
				filter: databaseFilter,
				traits: selectedTraits,
				limit: databasePageSize,
				offset: 0
			)
			if !Task.isCancelled {
				loadedDatabaseEntries = page.entries
				totalMatchingCount = page.totalCount
				isLoadingMoreEntries = false
			}
		}
		.sheet(item: $compareTargetProfile) { rightProfile in
			NavigationStack {
				CrosshairCompareView(
					initialLeft: selectedCrosshair,
					initialRight: rightProfile,
					availableProfiles: availableComparisonProfiles,
					initialBackground: previewBackground
				) { winner in
					selectedCrosshair = winner
					selectedTileID = nil
					copiedCode = false
				}
			}
		}
		.sheet(item: $creatorProfile) { profile in
			NavigationStack {
				CrosshairCreatorView(
					initialProfile: profile,
					onSavedLocally: { saved in
						selectedCrosshair = saved
						selectedTileID = "saved-\(saved.id)"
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
		.sheet(isPresented: $isShowingBackgroundPicker) {
			NavigationStack {
				CrosshairBackgroundPickerSheet(
					selectedBackground: $previewBackground,
					previewLayer: selectedCrosshair.primary
				)
			}
		}
		.sheet(item: $slotPickerTarget) { profile in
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
			Button("Cancel", role: .cancel) {
				pendingCloudDelete = nil
			}
		} message: { target in
			Text("Remove \"\(target.profile.name)\" (Slot \(target.index + 1)) from Riot Cloud. Close VALORANT on PC first so the game doesn't overwrite it.")
		}
		.alert("Import Crosshair Code", isPresented: $isShowingImportAlert) {
			TextField("0;P;c;5;...", text: $importCodeText)
			Button("Import") {
				if var parsed = CrosshairCodeCodec.parse(importCodeText) {
					parsed.name = String(localized: "Imported")
					savedStore.save(parsed)
					selectedCrosshair = parsed
					selectedTileID = "saved-\(parsed.id)"
					copiedCode = false
					statusBanner = String(localized: "Imported crosshair code.")
				} else {
					errorBanner = String(localized: "Invalid crosshair code format.")
				}
				importCodeText = ""
			}
			Button("Cancel", role: .cancel) {
				importCodeText = ""
			}
		} message: {
			Text("Paste a VALORANT crosshair code (e.g. 0;P;c;5;...).")
		}
	}
	
	// MARK: - Hero Selected Crosshair
	
	private var selectedCrosshairHero: some View {
		let code = selectedCrosshair.shareCode
		return VStack(spacing: 14) {
			ZStack(alignment: .topTrailing) {
				CrosshairStageBackground(style: previewBackground)
					.zIndex(0)
				CrosshairCanvasView(
					layer: selectedCrosshair.primary,
					scale: 3.2,
					simulateMovementError: simulateMovementError,
					simulateFiringError: simulateFiringError
				)
					.frame(maxWidth: .infinity, maxHeight: .infinity)
					.zIndex(1)
				
				Button {
					isShowingBackgroundPicker = true
				} label: {
					HStack(spacing: 5) {
						Image(systemName: "photo.fill")
						Text(previewBackground.localizedTitle)
					}
					.font(.caption2.weight(.semibold))
					.foregroundStyle(.white)
					.padding(.horizontal, 10)
					.padding(.vertical, 6)
					.background(.black.opacity(Double(0.5)), in: Capsule())
				}
				.padding(10)
				.zIndex(2)
			}
			.frame(width: 220, height: 220)
			.clipShape(RoundedRectangle(cornerRadius: AppRadius.hero, style: .continuous))
			.overlay(
				RoundedRectangle(cornerRadius: AppRadius.hero, style: .continuous)
					.strokeBorder(Color.white.opacity(Double(0.08)), lineWidth: 1)
			)
			
			CrosshairQuickBackgroundStrip(selectedBackground: $previewBackground) {
				isShowingBackgroundPicker = true
			}
			
			HStack(spacing: 8) {
				errorPreviewPill(
					title: "Move Error",
					icon: "figure.walk",
					isActive: $simulateMovementError
				)
				errorPreviewPill(
					title: "Fire Error",
					icon: "flame.fill",
					isActive: $simulateFiringError
				)
			}
			
			HStack {
				VStack(alignment: .leading, spacing: 2) {
					Text(selectedCrosshair.name)
						.font(.headline.weight(.bold))
					Text(code)
						.font(.system(.caption2, design: .monospaced))
						.foregroundStyle(.secondary)
						.lineLimit(2)
				}
				Spacer()
				ShareLink(item: code, subject: Text(selectedCrosshair.name)) {
					Image(systemName: "square.and.arrow.up")
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.tint)
						.frame(width: 32, height: 32)
						.background { Circle().fill(.tint).opacity(Double(0.14)) }
				}
				.accessibilityLabel("Share Crosshair Code")
			}
			
			HStack(spacing: 10) {
				Button {
					copyCode(code, tileID: nil)
				} label: {
					Label(
						copiedCode ? String(localized: "Copied") : String(localized: "Copy"),
						systemImage: copiedCode ? "checkmark" : "doc.on.doc"
					)
						.font(.subheadline.weight(.semibold))
						.lineLimit(1)
						.minimumScaleFactor(0.9)
						.foregroundStyle(copiedCode ? Color.valorantPositive : Color.accentColor)
						.frame(maxWidth: .infinity)
						.padding(.horizontal, 10)
						.padding(.vertical, 10)
						.background(
							(copiedCode ? Color.valorantPositive : Color.accentColor).opacity(Double(0.15)),
							in: Capsule()
						)
				}
				.buttonStyle(.reconCardPress)
				
				Button {
					creatorProfile = selectedCrosshair
				} label: {
					Label("Edit", systemImage: "slider.horizontal.3")
						.font(.subheadline.weight(.semibold))
						.lineLimit(1)
						.minimumScaleFactor(0.9)
						.foregroundStyle(.tint)
						.frame(maxWidth: .infinity)
						.padding(.horizontal, 10)
						.padding(.vertical, 10)
						.background { Capsule().fill(.tint).opacity(Double(0.15)) }
				}
				.buttonStyle(.reconCardPress)
				
				if accountManager.activeAccount != nil {
					Button {
						slotPickerTarget = selectedCrosshair
					} label: {
						Label("In-Game", systemImage: "icloud.and.arrow.up")
							.font(.subheadline.weight(.semibold))
							.lineLimit(1)
							.minimumScaleFactor(0.9)
							.foregroundStyle(isValorantRunning ? Color.secondary : Color.white)
							.frame(maxWidth: .infinity)
							.padding(.horizontal, 10)
							.padding(.vertical, 10)
							.background(
								isValorantRunning ? Color.secondary.opacity(Double(0.22)) : Color.accentColor,
								in: Capsule()
							)
					}
					.buttonStyle(.reconCardPress)
					.disabled(isValorantRunning)
				}
			}
			
			if isValorantRunning && accountManager.activeAccount != nil {
				ValorantRunningSettingsWarning(
					message: "VALORANT is currently running. Close the game on PC before uploading or editing in-game crosshairs so your changes aren't overwritten."
				)
			}
		}
		.padding(14)
		.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme)
	}
	
	private func errorPreviewPill(title: LocalizedStringKey, icon: String, isActive: Binding<Bool>) -> some View {
		Button {
			withAnimation(.easeInOut(duration: Double(0.15))) {
				isActive.wrappedValue.toggle()
			}
		} label: {
			HStack(spacing: 5) {
				Image(systemName: icon)
				Text(title)
			}
			.font(.caption2.weight(.semibold))
			.foregroundStyle(isActive.wrappedValue ? .white : .secondary)
			.padding(.horizontal, 10)
			.padding(.vertical, 6)
			.background(
				isActive.wrappedValue ? Color.accentColor : Color.secondary.opacity(Double(0.14)),
				in: Capsule()
			)
		}
		.buttonStyle(.plain)
	}
	
	// MARK: - Quick Actions
	
	private var quickActionsRow: some View {
		HStack(spacing: 8) {
			Button {
				creatorProfile = CrosshairProfile(name: "Custom Crosshair")
			} label: {
				HStack(spacing: 6) {
					Image(systemName: "plus.circle.fill")
						.font(.subheadline.weight(.bold))
					Text("Create")
						.font(.subheadline.weight(.semibold))
						.lineLimit(1)
				}
				.foregroundStyle(.white)
				.frame(maxWidth: .infinity)
				.padding(.vertical, 12)
				.background(.tint, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
			}
			.buttonStyle(.reconCardPress)
			
			Button {
				isShowingImportAlert = true
			} label: {
				HStack(spacing: 6) {
					Image(systemName: "square.and.arrow.down")
						.font(.subheadline.weight(.bold))
					Text("Import")
						.font(.subheadline.weight(.semibold))
						.lineLimit(1)
				}
				.foregroundStyle(.tint)
				.frame(maxWidth: .infinity)
				.padding(.vertical, 12)
				.background { RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous).fill(.tint).opacity(Double(0.14)) }
			}
			.buttonStyle(.reconCardPress)
			
			Button {
				pasteFromClipboard()
			} label: {
				HStack(spacing: 6) {
					Image(systemName: "doc.on.clipboard")
						.font(.subheadline.weight(.bold))
					Text("Paste")
						.font(.subheadline.weight(.semibold))
						.lineLimit(1)
				}
				.foregroundStyle(.tint)
				.frame(maxWidth: .infinity)
				.padding(.vertical, 12)
				.background { RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous).fill(.tint).opacity(Double(0.14)) }
			}
			.buttonStyle(.reconCardPress)
		}
	}
	
	// MARK: - Cloud Crosshairs
	
	private var cloudCrosshairsSection: some View {
		VStack(alignment: .leading, spacing: 10) {
			collapsibleHeader(
				title: "In-Game Crosshairs",
				systemImage: "icloud.fill",
				isExpanded: $isCloudExpanded,
				trailing: parsedCloud.map { "\($0.crosshairProfiles.count)/\($0.maxCrosshairSlots) slots" }
			)
			
			if isCloudExpanded {
				if isLoadingCloud {
					HStack(spacing: 10) {
						ProgressView()
						Text("Loading in-game crosshair slots...")
							.font(.subheadline)
							.foregroundStyle(.secondary)
					}
					.frame(maxWidth: .infinity, alignment: .leading)
					.padding(14)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				} else if let parsedCloud {
					LazyVGrid(columns: gridColumns, spacing: 8) {
						ForEach(Array(parsedCloud.crosshairProfiles.enumerated()), id: \.offset) { index, profile in
							let isActive = index == parsedCloud.activeCrosshairIndex
							crosshairTile(
								profile: profile,
								badge: isActive ? String(localized: "Active") : String(localized: "Slot \(index + 1)"),
								isActive: isActive,
								tileID: "cloud-\(index)",
								isSelected: selectedTileID != nil ? selectedTileID == "cloud-\(index)" : selectedCrosshair.shareCode == profile.shareCode
							)
							.contextMenu {
								Button {
									copyCode(profile.shareCode, tileID: "cloud-\(index)")
								} label: {
									Label("Copy Code", systemImage: "doc.on.doc")
								}
								Button {
									openComparison(with: profile)
								} label: {
									Label("Compare with Selected", systemImage: "square.split.2x1")
								}
								if parsedCloud.crosshairProfiles.count > 1 {
									Button(role: .destructive) {
										pendingCloudDelete = (index: index, profile: profile)
									} label: {
										Label("Delete from In-Game", systemImage: "trash")
									}
									.disabled(isValorantRunning)
								}
							}
						}
					}
					
					if isValorantRunning {
						ValorantRunningSettingsWarning(
							message: "VALORANT is currently running. Close the game on PC before deleting or modifying in-game crosshairs."
						)
					}
				} else if let cloudError {
					VStack(alignment: .leading, spacing: 8) {
						Text(cloudError)
							.font(.caption)
							.foregroundStyle(.secondary)
						Button {
							Task { await fetchCloudCrosshairs(force: true) }
						} label: {
							Label("Retry", systemImage: "arrow.clockwise")
								.font(.caption.weight(.semibold))
						}
					}
					.frame(maxWidth: .infinity, alignment: .leading)
					.padding(14)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				}
			}
		}
	}
	
	// MARK: - Saved Crosshairs
	
	private var savedCrosshairsSection: some View {
		VStack(alignment: .leading, spacing: 10) {
			collapsibleHeader(
				title: "Your Custom Crosshairs",
				systemImage: "bookmark.fill",
				isExpanded: $isSavedExpanded,
				trailing: "\(savedStore.savedCrosshairs.count)"
			)
			
			if isSavedExpanded {
				LazyVGrid(columns: gridColumns, spacing: 8) {
					ForEach(savedStore.savedCrosshairs) { profile in
						crosshairTile(
							profile: profile,
							badge: String(localized: "Saved"),
							tileID: "saved-\(profile.id)",
							isSelected: selectedTileID != nil ? selectedTileID == "saved-\(profile.id)" : selectedCrosshair.id == profile.id
						)
						.contextMenu {
							Button {
								copyCode(profile.shareCode, tileID: "saved-\(profile.id)")
							} label: {
								Label("Copy Code", systemImage: "doc.on.doc")
							}
							Button {
								openComparison(with: profile)
							} label: {
								Label("Compare with Selected", systemImage: "square.split.2x1")
							}
							Button {
								creatorProfile = profile
							} label: {
								Label("Edit", systemImage: "slider.horizontal.3")
							}
							Button(role: .destructive) {
								savedStore.delete(id: profile.id)
							} label: {
								Label("Delete", systemImage: "trash")
							}
						}
					}
				}
			}
		}
	}
	
	// MARK: - Presets & VCRDB Database
	
	private var presetsSection: some View {
		let visibleSlice = loadedDatabaseEntries
		let selectedCode = selectedCrosshair.shareCode
		
		return VStack(alignment: .leading, spacing: 12) {
			collapsibleHeader(
				title: "Top All Time Crosshairs",
				systemImage: "flame.fill",
				isExpanded: $isDatabaseExpanded,
				trailing: databaseStore.isLoaded ? "\(totalMatchingCount)" : nil
			)
			
			if isDatabaseExpanded {
			
			// Search Bar
			HStack(spacing: 8) {
				Image(systemName: "magnifyingglass")
					.foregroundStyle(.secondary)
				TextField("Search \(databaseStore.totalCount) crosshairs...", text: $searchQuery)
					.textFieldStyle(.plain)
					.autocorrectionDisabled()
				if !searchQuery.isEmpty {
					Button {
						searchQuery = ""
					} label: {
						Image(systemName: "xmark.circle.fill")
							.foregroundStyle(.secondary)
					}
					.buttonStyle(.plain)
				}
			}
			.padding(.horizontal, 12)
			.padding(.vertical, 10)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
			
			// Category Filter Pills
			HStack(spacing: 8) {
				ForEach(CrosshairDatabaseFilter.allCases) { filter in
					let isActive = databaseFilter == filter
					Button {
						withAnimation(.easeInOut(duration: Double(0.15))) {
							databaseFilter = filter
						}
					} label: {
						Text(filter.localizedTitle)
							.font(.caption.weight(.semibold))
							.foregroundStyle(isActive ? .white : Color.accentColor)
							.padding(.horizontal, 12)
							.padding(.vertical, 7)
							.background(
								isActive ? Color.accentColor : Color.accentColor.opacity(Double(0.14)),
								in: Capsule()
							)
					}
					.buttonStyle(.reconCardPress)
				}
			}
			
			ScrollView(.horizontal, showsIndicators: false) {
				HStack(spacing: 6) {
					ForEach(CrosshairTraitFilter.allCases) { trait in
						let isActive = selectedTraits.contains(trait)
						Button {
							withAnimation(.easeInOut(duration: Double(0.15))) {
								if isActive {
									selectedTraits.remove(trait)
								} else {
									selectedTraits.insert(trait)
								}
							}
						} label: {
							Text(trait.localizedTitle)
								.font(.caption2.weight(.semibold))
								.foregroundStyle(isActive ? .white : .secondary)
								.padding(.horizontal, 10)
								.padding(.vertical, 5)
								.background(
									isActive ? Color.accentColor : Color.secondary.opacity(Double(0.14)),
									in: Capsule()
								)
						}
						.buttonStyle(.plain)
					}
				}
			}
			
			Group {
				if !databaseStore.isLoaded {
					LazyVGrid(columns: gridColumns, spacing: 8) {
						ForEach(0..<6, id: \.self) { _ in
							VStack(alignment: .leading, spacing: 6) {
								RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
									.fill(Color(white: 0.14))
									.frame(height: 66)
								VStack(alignment: .leading, spacing: 1) {
									Text("Crosshair Name")
										.font(.caption.weight(.semibold))
										.lineLimit(1)
									Text("000 copies")
										.font(.caption2)
										.foregroundStyle(.secondary)
										.lineLimit(1)
								}
							}
							.padding(8)
							.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
						}
					}
					.redacted(reason: .placeholder)
					.accessibilityLabel("Loading crosshair database")
					.transition(.opacity)
				} else if visibleSlice.isEmpty {
					Text("No crosshairs match \"\(searchQuery)\".")
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.frame(maxWidth: .infinity, alignment: .leading)
						.padding(14)
						.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
						.transition(.opacity)
				} else {
					Group {
						LazyVGrid(columns: gridColumns, spacing: 8) {
							ForEach(Array(visibleSlice.enumerated()), id: \.element.id) { index, entry in
								if let profile = databaseStore.profile(for: entry) {
									crosshairTile(
										profile: profile,
										badge: String(localized: "\(entry.formattedCopies) copies"),
										tileID: "vcrdb-\(entry.id)",
										isSelected: selectedTileID != nil ? selectedTileID == "vcrdb-\(entry.id)" : (selectedCrosshair.id == profile.id || selectedCode == profile.shareCode)
									)
									.contextMenu {
										Button {
											copyCode(entry.code, tileID: "vcrdb-\(entry.id)")
										} label: {
											Label("Copy Code", systemImage: "doc.on.doc")
										}
										Button {
											openComparison(with: profile)
										} label: {
											Label("Compare with Selected", systemImage: "square.split.2x1")
										}
									}
									.onAppear {
										if index >= visibleSlice.count - 6, loadedDatabaseEntries.count < totalMatchingCount {
											Task { await loadNextDatabasePage() }
										}
									}
								}
							}
						}
						
						if loadedDatabaseEntries.count < totalMatchingCount {
							Button {
								Task { await loadNextDatabasePage() }
							} label: {
								Text("Load More (\(totalMatchingCount - loadedDatabaseEntries.count) remaining)")
									.font(.subheadline.weight(.semibold))
									.foregroundStyle(.tint)
									.frame(maxWidth: .infinity)
									.padding(.vertical, 11)
									.background { RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous).fill(.tint).opacity(Double(0.14)) }
							}
							.buttonStyle(.reconCardPress)
							.disabled(isLoadingMoreEntries)
						}
					}
					.transition(.opacity)
				}
			}
			.skeletonCrossfade(value: databaseStore.isLoaded)
			}
		}
	}
	
	private func collapsibleHeader(
		title: LocalizedStringKey,
		systemImage: String,
		isExpanded: Binding<Bool>,
		trailing: String?
	) -> some View {
		Button {
			withAnimation(.easeInOut(duration: Double(0.2))) {
				isExpanded.wrappedValue.toggle()
			}
		} label: {
			ReconSectionHeader(title, systemImage: systemImage) {
				HStack(spacing: 6) {
					if let trailing {
						Text(trailing)
							.font(.caption.weight(.semibold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
					Image(systemName: isExpanded.wrappedValue ? "chevron.up" : "chevron.down")
						.font(.caption.weight(.bold))
						.foregroundStyle(.secondary)
				}
			}
		}
		.buttonStyle(.plain)
	}
	
	private func crosshairTile(
		profile: CrosshairProfile,
		badge: String,
		isActive: Bool = false,
		tileID: String,
		isSelected: Bool
	) -> some View {
		let isCopied = copiedTileID == tileID
		return Button {
			withAnimation(.easeInOut(duration: Double(0.15))) {
				selectedCrosshair = profile
				selectedTileID = tileID
				copiedCode = false
			}
		} label: {
			VStack(alignment: .leading, spacing: 6) {
				ZStack {
					RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
						.fill(Color(white: 0.14))
					CrosshairCanvasView(layer: profile.primary, scale: 1.15)
				}
				.frame(height: 66)
				.clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
				
				VStack(alignment: .leading, spacing: 1) {
					Text(profile.name)
						.font(.caption.weight(.semibold))
						.foregroundStyle(.primary)
						.lineLimit(1)
					Text(badge)
						.font(.caption2.weight(isActive ? .semibold : .regular))
						.foregroundStyle(isActive ? Color.accentColor : .secondary)
						.lineLimit(1)
				}
			}
			.padding(8)
			.reconSurface(
				radius: AppRadius.largeCard,
				colorScheme: colorScheme,
				accentTint: isSelected ? .accentColor : nil
			)
			.overlay(
				RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
					.strokeBorder(isSelected ? Color.accentColor : Color.clear, lineWidth: 1.5)
			)
		}
		.buttonStyle(.reconCardPress)
		.overlay(alignment: .topTrailing) {
			Button {
				copyCode(profile.shareCode, tileID: tileID)
			} label: {
				Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
					.font(.system(size: 10, weight: .bold))
					.foregroundStyle(isCopied ? Color.valorantPositive : Color.white.opacity(Double(0.85)))
					.frame(width: 24, height: 24)
					.background(.black.opacity(Double(0.45)), in: Circle())
			}
			.buttonStyle(.plain)
			.padding(12)
			.accessibilityLabel("Copy \(profile.name) Code")
		}
	}
	
	private var defaultComparisonPartner: CrosshairProfile {
		if let activeIdx = parsedCloud?.activeCrosshairIndex,
		   let profiles = parsedCloud?.crosshairProfiles,
		   profiles.indices.contains(activeIdx),
		   profiles[activeIdx].shareCode != selectedCrosshair.shareCode {
			return profiles[activeIdx]
		}
		let selectedCode = selectedCrosshair.shareCode
		return CrosshairProfile.presets.first { $0.shareCode != selectedCode }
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
		if let tileID {
			copiedTileID = tileID
		} else {
			copiedCode = true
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
		selectedCrosshair = parsed
		selectedTileID = "saved-\(parsed.id)"
		copiedCode = false
		errorBanner = nil
		statusBanner = String(localized: "Imported crosshair from clipboard.")
	}
	
	private func loadNextDatabasePage() async {
		guard !isLoadingMoreEntries, loadedDatabaseEntries.count < totalMatchingCount else { return }
		isLoadingMoreEntries = true
		defer { isLoadingMoreEntries = false }
		let offset = loadedDatabaseEntries.count
		let page = await databaseStore.queryPage(
			query: searchQuery,
			filter: databaseFilter,
			traits: selectedTraits,
			limit: databasePageSize,
			offset: offset
		)
		let existingIDs = Set(loadedDatabaseEntries.map(\.id))
		let appended = page.entries.filter { !existingIDs.contains($0.id) }
		loadedDatabaseEntries.append(contentsOf: appended)
		totalMatchingCount = page.totalCount
	}
	
	private func bannerView(text: String, tint: Color, icon: String, onDismiss: @escaping () -> Void) -> some View {
		HStack(spacing: 10) {
			Image(systemName: icon)
				.foregroundStyle(tint)
			Text(text)
				.font(.subheadline.weight(.medium))
			Spacer()
			Button(action: onDismiss) {
				Image(systemName: "xmark.circle.fill")
					.foregroundStyle(.secondary)
			}
			.buttonStyle(.plain)
		}
		.padding(14)
		.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme, accentTint: tint)
	}
	
	private func loadCachedCloudOrFetch() {
		let accountID = accountManager.activeAccount?.id
		if let cached = cloudCache.cachedSettings(for: accountID) {
			cloudSettings = cached
			parsedCloud = try? PlayerSettingsPayloadCodec.parse(cached.data)
			return
		}
		Task {
			await fetchCloudCrosshairs(force: false)
		}
	}
	
	private func fetchCloudCrosshairs(force: Bool) async {
		guard let account = accountManager.activeAccount else {
			cloudError = String(localized: "Sign in to load your in-game crosshair slots.")
			return
		}
		if !force, let cached = cloudCache.cachedSettings(for: account.id) {
			cloudSettings = cached
			parsedCloud = try? PlayerSettingsPayloadCodec.parse(cached.data)
			return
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
	
	private func refreshValorantRunningState() {
		isValorantRunning = socialManager?.isValorantRunning(for: accountManager.activeAccount?.id) ?? false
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

// MARK: - In-Game Crosshair Creator

struct CrosshairCreatorView: View {
	@EnvironmentObject private var accountManager: AccountManager
	@EnvironmentObject private var savedStore: SavedCrosshairStore
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.socialManagerRef) private var socialManager
	
	@State private var profile: CrosshairProfile
	@State private var previewBackground: CrosshairPreviewBackground = .grid
	@State private var customColor: Color
	@State private var copiedCode = false
	@State private var isShowingImportAlert = false
	@State private var importCodeText = ""
	@State private var isShowingAddToGame = false
	@State private var isShowingBackgroundPicker = false
	@State private var simulateMovementError = false
	@State private var simulateFiringError = false
	@State private var cloudSettings: PlayerSettings?
	@State private var parsedCloud: ParsedPlayerSettings?
	@State private var statusMessage: String?
	@State private var isValorantRunning = false
	
	var onSavedLocally: ((CrosshairProfile) -> Void)?
	var onAddedToGame: ((PlayerSettings, String) -> Void)?
	
	init(
		initialProfile: CrosshairProfile = CrosshairProfile(name: "Custom Crosshair"),
		onSavedLocally: ((CrosshairProfile) -> Void)? = nil,
		onAddedToGame: ((PlayerSettings, String) -> Void)? = nil
	) {
		self._profile = State(initialValue: initialProfile)
		self._customColor = State(initialValue: initialProfile.primary.resolvedColor)
		self.onSavedLocally = onSavedLocally
		self.onAddedToGame = onAddedToGame
	}
	
	var body: some View {
		VStack(spacing: 0) {
			// Sticky Live Preview Stage (like in-game Crosshair settings)
			previewStage
			
			Form {
				if let statusMessage {
					Section {
						Label(statusMessage, systemImage: "checkmark.circle.fill")
							.foregroundStyle(Color.valorantPositive)
					}
				}
				
				Section("Profile") {
					TextField("Profile Name", text: $profile.name)
					
					VStack(alignment: .leading, spacing: 6) {
						Text("Share Code")
							.font(.caption)
							.foregroundStyle(.secondary)
						Text(profile.shareCode)
							.font(.system(.caption, design: .monospaced))
							.textSelection(.enabled)
					}
					
					HStack(spacing: 12) {
						Button {
							UIPasteboard.general.string = profile.shareCode
							copiedCode = true
						} label: {
							Label(
								copiedCode ? String(localized: "Copied") : String(localized: "Copy Code"),
								systemImage: copiedCode ? "checkmark" : "doc.on.doc"
							)
						}
						
						Spacer()
						
						Button("Import Code") {
							isShowingImportAlert = true
						}
					}
				}
				
				Section("Crosshair") {
					Picker("Color", selection: $profile.primary.colorPreset) {
						ForEach(CrosshairColorPreset.allCases) { preset in
							HStack {
								Circle()
									.fill(preset.color)
									.frame(width: 12, height: 12)
								Text(preset.displayName)
							}
							.tag(preset)
						}
					}
					
					if profile.primary.colorPreset == .custom {
						ColorPicker("Custom Color", selection: $customColor, supportsOpacity: false)
							.onChange(of: customColor) { newColor in
								profile.primary.customColorHex = newColor.rgbaHexString
							}
					}
					
					Toggle("Outlines", isOn: $profile.primary.outlinesEnabled)
					if profile.primary.outlinesEnabled {
						sliderRow("Outline Opacity", value: $profile.primary.outlineOpacity, range: Double(0)...Double(1), step: Double(0.05))
						sliderRow("Outline Thickness", value: $profile.primary.outlineThickness, range: Double(1)...Double(6), step: Double(1))
					}
					
					Toggle("Center Dot", isOn: $profile.primary.centerDotEnabled)
					if profile.primary.centerDotEnabled {
						sliderRow("Center Dot Opacity", value: $profile.primary.centerDotOpacity, range: Double(0)...Double(1), step: Double(0.05))
						sliderRow("Center Dot Thickness", value: $profile.primary.centerDotThickness, range: Double(1)...Double(6), step: Double(1))
					}
					
					Toggle("Fade Crosshair with Firing Error", isOn: $profile.primary.fadeWithFiringError)
					Toggle("Show Spectated Player's Crosshair", isOn: $profile.primary.showSpectatedCrosshair)
				}
				
				lineSection(
					title: "Inner Lines",
					toggleTitle: "Show Inner Lines",
					lines: $profile.primary.innerLines,
					maxOffset: Double(20)
				)
				lineSection(
					title: "Outer Lines",
					toggleTitle: "Show Outer Lines",
					lines: $profile.primary.outerLines,
					maxOffset: Double(40)
				)
				
				Section {
					Button {
						savedStore.save(profile)
						onSavedLocally?(profile)
						statusMessage = String(localized: "Saved \"\(profile.name)\" locally.")
					} label: {
						Label("Save to Crosshair Library", systemImage: "bookmark.fill")
							.font(.subheadline.weight(.semibold))
					}
					
					if accountManager.activeAccount != nil {
						Button {
							isShowingAddToGame = true
						} label: {
							Label("Add to In-Game Crosshair Slot", systemImage: "icloud.and.arrow.up.fill")
								.font(.subheadline.weight(.semibold))
								.foregroundStyle(isValorantRunning ? Color.secondary : Color.valorantBlue)
						}
						.disabled(isValorantRunning)
					}
				} footer: {
					if isValorantRunning && accountManager.activeAccount != nil {
						ValorantRunningSettingsWarning(
							message: "VALORANT is currently running. Close the game on PC before uploading a crosshair — you can still save it locally."
						)
					}
				}
			}
		}
		.navigationTitle("Crosshair Creator")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .cancellationAction) {
				Button("Close") { dismiss() }
			}
			ToolbarItem(placement: .confirmationAction) {
				Button("Save") {
					savedStore.save(profile)
					onSavedLocally?(profile)
					dismiss()
				}
			}
		}
		.alert("Import Crosshair Code", isPresented: $isShowingImportAlert) {
			TextField("0;P;c;5;...", text: $importCodeText)
			Button("Apply") {
				if let parsed = CrosshairCodeCodec.parse(importCodeText) {
					let existingName = profile.name
					profile = parsed
					if !existingName.isEmpty { profile.name = existingName }
					customColor = profile.primary.resolvedColor
					copiedCode = false
				}
				importCodeText = ""
			}
			Button("Cancel", role: .cancel) {
				importCodeText = ""
			}
		}
		.sheet(isPresented: $isShowingBackgroundPicker) {
			NavigationStack {
				CrosshairBackgroundPickerSheet(
					selectedBackground: $previewBackground,
					previewLayer: profile.primary
				)
			}
		}
		.sheet(isPresented: $isShowingAddToGame) {
			NavigationStack {
				AddCrosshairToGameSheet(
					profile: profile,
					cloudSettings: cloudSettings,
					parsedCloud: parsedCloud
				) { updated, message in
					cloudSettings = updated
					parsedCloud = try? PlayerSettingsPayloadCodec.parse(updated.data)
					statusMessage = message
					onAddedToGame?(updated, message)
				}
			}
		}
		.task {
			isValorantRunning = socialManager?.isValorantRunning(for: accountManager.activeAccount?.id) ?? false
			if cloudSettings == nil, let client = accountManager.activeAccount?.client {
				if let settings = try? await client.getPlayerSettings() {
					cloudSettings = settings
					parsedCloud = try? PlayerSettingsPayloadCodec.parse(settings.data)
				}
			}
		}
		.onAppear {
			isValorantRunning = socialManager?.isValorantRunning(for: accountManager.activeAccount?.id) ?? false
		}
		.onChange(of: accountManager.activeAccount?.id) { _ in
			isValorantRunning = socialManager?.isValorantRunning(for: accountManager.activeAccount?.id) ?? false
		}
		.onReceive(
			socialManager?.$myPresence.eraseToAnyPublisher()
				?? Empty(completeImmediately: false).eraseToAnyPublisher()
		) { _ in
			isValorantRunning = socialManager?.isValorantRunning(for: accountManager.activeAccount?.id) ?? false
		}
	}
	
	private var previewStage: some View {
		VStack(spacing: 8) {
			ZStack(alignment: .topTrailing) {
				CrosshairStageBackground(style: previewBackground)
					.zIndex(0)
				CrosshairCanvasView(
					layer: profile.primary,
					scale: 3.0,
					simulateMovementError: simulateMovementError,
					simulateFiringError: simulateFiringError
				)
					.frame(maxWidth: .infinity, maxHeight: .infinity)
					.zIndex(1)
				
				Button {
					isShowingBackgroundPicker = true
				} label: {
					HStack(spacing: 5) {
						Image(systemName: "photo.fill")
						Text(previewBackground.localizedTitle)
					}
					.font(.caption2.weight(.semibold))
					.foregroundStyle(.white)
					.padding(.horizontal, 10)
					.padding(.vertical, 6)
					.background(.black.opacity(Double(0.5)), in: Capsule())
				}
				.padding(10)
				.zIndex(2)
			}
			.frame(width: 190, height: 190)
			.clipShape(RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
			.padding(.top, 10)
			
			HStack(spacing: 8) {
				Button {
					withAnimation(.easeInOut(duration: Double(0.15))) {
						simulateMovementError.toggle()
					}
				} label: {
					Label("Move Error", systemImage: "figure.walk")
						.font(.caption2.weight(.semibold))
						.foregroundStyle(simulateMovementError ? .white : .secondary)
						.padding(.horizontal, 10)
						.padding(.vertical, 6)
						.background(
							simulateMovementError ? Color.accentColor : Color.secondary.opacity(Double(0.14)),
							in: Capsule()
						)
				}
				.buttonStyle(.plain)
				
				Button {
					withAnimation(.easeInOut(duration: Double(0.15))) {
						simulateFiringError.toggle()
					}
				} label: {
					Label("Fire Error", systemImage: "flame.fill")
						.font(.caption2.weight(.semibold))
						.foregroundStyle(simulateFiringError ? .white : .secondary)
						.padding(.horizontal, 10)
						.padding(.vertical, 6)
						.background(
							simulateFiringError ? Color.accentColor : Color.secondary.opacity(Double(0.14)),
							in: Capsule()
						)
				}
				.buttonStyle(.plain)
			}
			.padding(.bottom, 8)
		}
		.frame(maxWidth: .infinity)
		.background(Color.groupedBackground)
	}
	
	private func lineSection(
		title: LocalizedStringKey,
		toggleTitle: LocalizedStringKey,
		lines: Binding<CrosshairLineSettings>,
		maxOffset: Double
	) -> some View {
		Section(title) {
			Toggle(toggleTitle, isOn: lines.isShown)
			if lines.wrappedValue.isShown {
				sliderRow("Opacity", value: lines.opacity, range: Double(0)...Double(1), step: Double(0.05))
				sliderRow("Length", value: lines.length, range: Double(0)...Double(20), step: Double(1))
				Toggle("Independent Vertical Length", isOn: lines.independentLength)
				if lines.wrappedValue.independentLength {
					sliderRow("Vertical Length", value: lines.verticalLength, range: Double(0)...Double(20), step: Double(1))
				}
				sliderRow("Thickness", value: lines.thickness, range: Double(1)...Double(10), step: Double(1))
				sliderRow("Offset", value: lines.offset, range: Double(0)...maxOffset, step: Double(1))
				Toggle("Movement Error", isOn: lines.movementError)
				Toggle("Firing Error", isOn: lines.firingError)
			}
		}
	}
	
	private func sliderRow(
		_ label: LocalizedStringKey,
		value: Binding<Double>,
		range: ClosedRange<Double>,
		step: Double
	) -> some View {
		VStack(alignment: .leading, spacing: 4) {
			HStack {
				Text(label)
				Spacer()
				Text(CrosshairCodeCodec.formatNumber(value.wrappedValue))
					.font(.subheadline.monospacedDigit())
					.foregroundStyle(.secondary)
			}
			Slider(value: value, in: range, step: step)
		}
	}
}

// MARK: - Add Crosshair to In-Game Slot Sheet

struct AddCrosshairToGameSheet: View {
	let profile: CrosshairProfile
	@State var cloudSettings: PlayerSettings?
	@State var parsedCloud: ParsedPlayerSettings?
	var onCompleted: (PlayerSettings, String) -> Void
	
	@EnvironmentObject private var accountManager: AccountManager
	@Environment(\.dismiss) private var dismiss
	@Environment(\.socialManagerRef) private var socialManager
	
	@State private var setAsActive = true
	@State private var isLoading = false
	@State private var isSaving = false
	@State private var errorText: String?
	@State private var isValorantRunning = false
	
	var body: some View {
		Form {
			Section {
				HStack(spacing: 12) {
					ZStack {
						RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
							.fill(Color(white: 0.14))
						CrosshairCanvasView(layer: profile.primary, scale: 1.3)
					}
					.frame(width: 56, height: 56)
					
					VStack(alignment: .leading, spacing: 2) {
						Text(profile.name)
							.font(.headline)
						Text(profile.shareCode)
							.font(.system(.caption2, design: .monospaced))
							.foregroundStyle(.secondary)
							.lineLimit(2)
					}
				}
				
				Toggle("Set as Active In-Game Crosshair", isOn: $setAsActive)
			} header: {
				Text("Crosshair to Add")
			} footer: {
				if isValorantRunning {
					ValorantRunningSettingsWarning(
						message: "VALORANT is currently running. Close the game on PC before uploading a crosshair so your changes aren't overwritten."
					)
				} else {
					Text("Close VALORANT on PC before pushing — if the game is running, it will overwrite Riot Cloud when you exit.")
				}
			}
			
			if isLoading {
				Section {
					HStack(spacing: 10) {
						ProgressView()
						Text("Checking available in-game crosshair slots...")
					}
				}
			} else if let parsedCloud {
				let freeSlots = parsedCloud.availableCrosshairSlots
				Section("In-Game Slots (\(parsedCloud.crosshairProfiles.count)/\(parsedCloud.maxCrosshairSlots) used)") {
					if freeSlots > 0 {
						Button {
							Task { await pushCrosshair(replacingSlot: nil) }
						} label: {
							HStack {
								Label("Add to Next Free Slot (Slot \(parsedCloud.crosshairProfiles.count + 1))", systemImage: "plus.circle.fill")
									.font(.subheadline.weight(.semibold))
									.foregroundStyle(isValorantRunning ? Color.secondary : Color.accentColor)
								Spacer()
								if isSaving { ProgressView() }
							}
						}
						.disabled(isSaving || isValorantRunning)
					} else {
						Text("All \(parsedCloud.maxCrosshairSlots) in-game slots are currently used. Tap a slot below to replace it.")
							.font(.caption)
							.foregroundStyle(.secondary)
					}
				}
				
				Section("Or Replace an Existing Slot") {
					ForEach(Array(parsedCloud.crosshairProfiles.enumerated()), id: \.offset) { index, existing in
						Button {
							Task { await pushCrosshair(replacingSlot: index) }
						} label: {
							HStack(spacing: 12) {
								ZStack {
									RoundedRectangle(cornerRadius: 8, style: .continuous)
										.fill(Color(white: 0.14))
									CrosshairCanvasView(layer: existing.primary, scale: 1.0)
								}
								.frame(width: 40, height: 40)
								
								VStack(alignment: .leading, spacing: 2) {
									Text(existing.name)
										.font(.subheadline.weight(.semibold))
										.foregroundStyle(isValorantRunning ? .secondary : .primary)
									Text(index == parsedCloud.activeCrosshairIndex
										? LocalizedStringKey("Slot \(index + 1) • Active")
										: LocalizedStringKey("Slot \(index + 1)"))
										.font(.caption)
										.foregroundStyle(.secondary)
								}
								Spacer()
								Text("Replace")
									.font(.caption.weight(.semibold))
									.foregroundStyle(isValorantRunning ? Color.secondary : Color.valorantRed)
							}
						}
						.disabled(isSaving || isValorantRunning)
					}
				}
			}
			
			if let errorText {
				Section {
					Text(errorText)
						.font(.caption)
						.foregroundStyle(Color.valorantRed)
				}
			}
		}
		.navigationTitle("Add to In-Game")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .cancellationAction) {
				Button("Cancel") { dismiss() }
			}
		}
		.task {
			isValorantRunning = socialManager?.isValorantRunning(for: accountManager.activeAccount?.id) ?? false
			if cloudSettings == nil || parsedCloud == nil {
				await loadCloud()
			}
		}
		.onAppear {
			isValorantRunning = socialManager?.isValorantRunning(for: accountManager.activeAccount?.id) ?? false
		}
		.onChange(of: accountManager.activeAccount?.id) { _ in
			isValorantRunning = socialManager?.isValorantRunning(for: accountManager.activeAccount?.id) ?? false
		}
		.onReceive(
			socialManager?.$myPresence.eraseToAnyPublisher()
				?? Empty(completeImmediately: false).eraseToAnyPublisher()
		) { _ in
			isValorantRunning = socialManager?.isValorantRunning(for: accountManager.activeAccount?.id) ?? false
		}
	}
	
	private func loadCloud() async {
		guard let client = accountManager.activeAccount?.client else {
			errorText = String(localized: "Sign in to access your Riot cloud settings.")
			return
		}
		isLoading = true
		errorText = nil
		defer { isLoading = false }
		
		do {
			let settings = try await client.getPlayerSettings()
			cloudSettings = settings
			parsedCloud = try PlayerSettingsPayloadCodec.parse(settings.data)
		} catch {
			errorText = error.localizedDescription
		}
	}
	
	private func pushCrosshair(replacingSlot slotIndex: Int?) async {
		guard !isValorantRunning else {
			errorText = String(localized: "VALORANT is currently running. Close the game on PC before uploading a crosshair.")
			return
		}
		guard let client = accountManager.activeAccount?.client,
			  let rawData = cloudSettings?.data else {
			errorText = String(localized: "Cloud settings not loaded.")
			return
		}
		isSaving = true
		errorText = nil
		defer { isSaving = false }
		
		do {
			let result = try PlayerSettingsPayloadCodec.addingCrosshairWithFormat(
				profile,
				into: rawData,
				replacingSlot: slotIndex,
				setActive: setAsActive
			)
			AppLogger.crosshair.debug("[CrosshairPush] format=\(result.wireFormat.rawValue, privacy: .public) inBytes=\(rawData.utf8.count) outBytes=\(result.encodedData.utf8.count) targetSlot=\(result.targetIndex) name=\(profile.name, privacy: .private)")
			try await client.savePlayerSettings(result.encodedData)
			
			var finalSettings = PlayerSettings(data: result.encodedData)
			var isVerified = false
			if let readBack = try? await client.getPlayerSettings(),
			   let parsedBack = try? PlayerSettingsPayloadCodec.parse(readBack.data) {
				let matchesSlot = parsedBack.crosshairProfiles.indices.contains(result.targetIndex)
					&& parsedBack.crosshairProfiles[result.targetIndex].name == profile.name
				AppLogger.crosshair.debug("[CrosshairPush] readBack bytes=\(readBack.data.utf8.count) slotCount=\(parsedBack.crosshairProfiles.count) active=\(parsedBack.activeCrosshairIndex) verified=\(matchesSlot)")
				if matchesSlot {
					finalSettings = readBack
					isVerified = true
				} else {
					let fallbackName = parsedBack.crosshairProfiles.elementIfValid(at: result.targetIndex)?.name ?? String(localized: "previous settings")
					errorText = String(localized: "Upload succeeded, but Riot Cloud still shows \"\(fallbackName)\". Close VALORANT on PC and try again.")
					return
				}
			} else {
				AppLogger.crosshair.notice("[CrosshairPush] readBack skipped or failed; trusting HTTP 2xx")
			}
			
			let msg: String
			if let slotIndex {
				msg = isVerified
					? String(localized: "Replaced Slot \(slotIndex + 1) with \"\(profile.name)\" (Verified in Riot Cloud).")
					: String(localized: "Replaced Slot \(slotIndex + 1) with \"\(profile.name)\".")
			} else {
				msg = isVerified
					? String(localized: "Added \"\(profile.name)\" to Slot \(result.targetIndex + 1) (Verified in Riot Cloud).")
					: String(localized: "Added \"\(profile.name)\" to Slot \(result.targetIndex + 1).")
			}
			onCompleted(finalSettings, msg)
			dismiss()
		} catch {
			AppLogger.crosshair.error("[CrosshairPush] error=\(error.localizedDescription, privacy: .private)")
			errorText = error.localizedDescription
		}
	}
}
