import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct BackupPlayerPickerView: View {
	enum PersistenceMode {
		case exportSaved
		case importSession
	}
	
	let players: [BackupSelectablePlayer]
	let initialSelectedPlayerIDs: Set<User.ID>
	let allPlayerIDs: Set<User.ID>
	let persistenceMode: PersistenceMode
	let onSave: (Set<User.ID>) -> Void
	
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	@State private var draftSelection: Set<User.ID>
	@State private var hasUnsavedChanges = false
	@State private var searchText = ""
	@State private var filterMode: BackupPlayerPickerFilterMode = .all
	@State private var filterSnapshotRevision = 0
	@State private var hasBuiltIndex: Bool
	@State private var unfilteredSections: [BackupPlayerSection]
	@State private var visibleSections: [BackupPlayerSection]
	@State private var appliedFilterIsActive = false
	@State private var selectedCountByGroup: [BackupPlayerDisplayGroup: Int]
	@State private var filteredSelectedCountByGroup: [BackupPlayerDisplayGroup: Int] = [:]
	@State private var ownAndBookmarkedIDs: Set<User.ID>
	@State private var coreWithFriendsIDs: Set<User.ID>
	@State private var savedSelectionIDs: Set<User.ID>?
	@State private var hasFriends: Bool
	@State private var expandedGroups: Set<BackupPlayerDisplayGroup>
	
	private struct SearchFilterKey: Equatable {
		let hasBuiltIndex: Bool
		let query: String
		let showSelectedOnly: Bool
		let snapshotRevision: Int
	}
	
	init(
		players: [BackupSelectablePlayer],
		initialSelectedPlayerIDs: Set<User.ID>,
		allPlayerIDs: Set<User.ID>,
		persistenceMode: PersistenceMode,
		onSave: @escaping (Set<User.ID>) -> Void
	) {
		self.players = players
		self.initialSelectedPlayerIDs = initialSelectedPlayerIDs
		self.allPlayerIDs = allPlayerIDs
		self.persistenceMode = persistenceMode
		self.onSave = onSave
		self._draftSelection = State(initialValue: initialSelectedPlayerIDs)
		
		if players.count <= 200 {
			let result = BackupPlayerIndexing.computeInitialIndex(
				players: players,
				initialSelection: initialSelectedPlayerIDs,
				availableIDs: allPlayerIDs,
				savedSelection: BackupPlayerSelectionStore.load()
			)
			self._hasBuiltIndex = State(initialValue: true)
			self._unfilteredSections = State(initialValue: result.unfilteredSections)
			self._visibleSections = State(initialValue: result.unfilteredSections)
			self._selectedCountByGroup = State(initialValue: result.selectedCountByGroup)
			self._ownAndBookmarkedIDs = State(initialValue: result.ownAndBookmarkedIDs)
			self._coreWithFriendsIDs = State(initialValue: result.coreWithFriendsIDs)
			self._savedSelectionIDs = State(initialValue: result.savedSelectionIDs)
			self._hasFriends = State(initialValue: result.hasFriends)
			self._expandedGroups = State(initialValue: result.expandedGroups)
		} else {
			self._hasBuiltIndex = State(initialValue: false)
			self._unfilteredSections = State(initialValue: [])
			self._visibleSections = State(initialValue: [])
			self._selectedCountByGroup = State(initialValue: [:])
			self._ownAndBookmarkedIDs = State(initialValue: [])
			self._coreWithFriendsIDs = State(initialValue: [])
			self._savedSelectionIDs = State(initialValue: nil)
			self._hasFriends = State(initialValue: false)
			self._expandedGroups = State(initialValue: [.account, .bookmark])
		}
	}
	
	private var showSelectedOnly: Bool { filterMode == .selected }
	private var trimmedSearch: String { searchText.trimmingCharacters(in: .whitespacesAndNewlines) }
	
	private var selectionSummaryText: String {
		if draftSelection.count == allPlayerIDs.count && !players.isEmpty {
			return String(localized: "All \(players.count) selected")
		}
		return String(localized: "\(draftSelection.count) of \(players.count) selected")
	}
	
	var body: some View {
		ScrollView {
			LazyVStack(spacing: 14) {
				quickControlsSection
				
				if !hasBuiltIndex {
					BackupPlayerPickerSkeletonView()
						.transition(.opacity)
				} else if visibleSections.isEmpty {
					emptyStateCard
						.transition(.opacity)
				} else {
					ForEach(visibleSections) { section in
						playerSection(section)
					}
					.transition(.opacity)
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
			.skeletonCrossfade(value: hasBuiltIndex)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Select Players")
		.navigationBarTitleDisplayMode(.inline)
		.navigationBarBackButtonHidden(hasUnsavedChanges)
		.toolbar {
			if hasUnsavedChanges {
				ToolbarItem(placement: .cancellationAction) {
					Button("Cancel") { dismiss() }
				}
			}
		}
		.safeAreaInset(edge: .bottom, spacing: 0) {
			bottomSaveBar
		}
		.task { await buildInitialIndexIfNeeded() }
		.task(id: SearchFilterKey(
			hasBuiltIndex: hasBuiltIndex,
			query: searchText,
			showSelectedOnly: showSelectedOnly,
			snapshotRevision: filterSnapshotRevision
		)) {
			await runFilter()
		}
	}
	
	private var quickControlsSection: some View {
		VStack(spacing: 10) {
			LoadoutPickerSearchField(prompt: "Search player name or tag", text: $searchText)
			
			ScrollView(.horizontal, showsIndicators: false) {
				HStack(spacing: 8) {
					quickButton(title: "All (\(players.count))") {
						applySelection(allPlayerIDs)
					}
					if hasFriends && coreWithFriendsIDs.count < players.count {
						quickButton(title: "Mine & Friends (\(coreWithFriendsIDs.count))") {
							applySelection(coreWithFriendsIDs)
						}
					}
					if !ownAndBookmarkedIDs.isEmpty
						&& ownAndBookmarkedIDs.count < players.count
						&& ownAndBookmarkedIDs.count != coreWithFriendsIDs.count {
						quickButton(title: "Mine & Bookmarks (\(ownAndBookmarkedIDs.count))") {
							applySelection(ownAndBookmarkedIDs)
						}
					}
					if let savedIDs = savedSelectionIDs,
					   !savedIDs.isEmpty,
					   savedIDs.count < players.count {
						quickButton(title: "Saved (\(savedIDs.count))") {
							applySelection(savedIDs)
						}
					}
					quickButton(title: "None") {
						applySelection([])
					}
				}
			}
			
			ReconSegmentedBar(
				options: BackupPlayerPickerFilterMode.allCases,
				selection: $filterMode,
				label: { mode in
					switch mode {
					case .all: return String(localized: "All (\(players.count))")
					case .selected: return String(localized: "Selected (\(draftSelection.count))")
					}
				}
			)
		}
	}
	
	private var emptyStateCard: some View {
		HStack(spacing: 10) {
			Image(systemName: showSelectedOnly && trimmedSearch.isEmpty ? "person.crop.circle.badge.xmark" : "magnifyingglass")
				.foregroundStyle(.secondary)
			Group {
				if showSelectedOnly && trimmedSearch.isEmpty {
					Text("No players selected.")
				} else {
					Text("No players match your search.")
				}
			}
			.font(.subheadline)
			.foregroundStyle(.secondary)
			Spacer()
		}
		.padding(16)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	private func playerSection(_ section: BackupPlayerSection) -> some View {
		let selectedInSection = selectedCountInSection(section)
		let allSectionSelected = !section.players.isEmpty && selectedInSection == section.players.count
		let collapsible = isCollapsible(section)
		let isExpanded = appliedFilterIsActive || !collapsible || expandedGroups.contains(section.group)
		
		return LazyVStack(alignment: .leading, spacing: 0) {
			HStack(spacing: 8) {
				Text("\(section.group.sectionTitle) · \(selectedInSection)/\(section.players.count)")
					.font(.system(size: 11.5, weight: .bold))
					.tracking(1.1)
					.textCase(.uppercase)
					.monospacedDigit()
					.foregroundStyle(.secondary)
				
				Spacer()
				
				if collapsible && isExpanded && !appliedFilterIsActive {
					Button("Hide") { expandedGroups.remove(section.group) }
						.font(.caption.weight(.semibold))
						.foregroundStyle(appAccent)
				}
				
				Button(allSectionSelected ? String(localized: "Deselect") : String(localized: "Select All")) {
					toggleSection(section, selectAll: !allSectionSelected)
				}
				.font(.caption.weight(.semibold))
				.foregroundStyle(appAccent)
			}
			.padding(.horizontal, 4)
			.padding(.bottom, 8)
			
			if isExpanded {
				ForEach(Array(section.players.enumerated()), id: \.element.id) { index, player in
					BackupPlayerRow(
						player: player,
						isSelected: draftSelection.contains(player.id),
						position: .forIndex(index, count: section.players.count),
						colorScheme: colorScheme,
						appAccent: appAccent
					) {
						togglePlayer(player)
					}
					.equatable()
				}
			} else {
				Button {
					expandedGroups.insert(section.group)
				} label: {
					HStack(spacing: 12) {
						Image(systemName: section.group.icon)
							.font(.system(size: 16))
							.foregroundStyle(appAccent)
							.frame(width: 22)
						VStack(alignment: .leading, spacing: 2) {
							Text(section.group.showMoreLabel(count: section.players.count))
								.font(.body.weight(.medium))
								.foregroundStyle(.primary)
							Text("Tap to browse or use search above")
								.font(.caption)
								.foregroundStyle(.secondary)
						}
						Spacer(minLength: 8)
						Image(systemName: "chevron.down")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.secondary)
					}
					.padding(.horizontal, 16)
					.padding(.vertical, 12)
					.contentShape(Rectangle())
					.reconGroupedRow(position: .single, radius: AppRadius.largeCard, colorScheme: colorScheme)
				}
				.buttonStyle(.plain)
			}
		}
	}
	
	private var bottomSaveBar: some View {
		VStack(spacing: 0) {
			Divider().opacity(Double(0.35))
			HStack(spacing: 12) {
				VStack(alignment: .leading, spacing: 2) {
					Text(selectionSummaryText)
						.font(.subheadline.weight(.semibold).monospacedDigit())
						.foregroundStyle(.primary)
					Text(persistenceMode == .exportSaved ? String(localized: "Saved for future exports") : String(localized: "Applied to this import"))
						.font(.caption)
						.foregroundStyle(.secondary)
				}
				Spacer(minLength: 8)
				Button {
					onSave(draftSelection)
					dismiss()
				} label: {
					Text("Save")
						.font(.subheadline.weight(.bold))
						.foregroundStyle(.white)
						.padding(.horizontal, 22)
						.padding(.vertical, 10)
						.background(appAccent, in: Capsule())
				}
				.buttonStyle(.reconCardPress)
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
			.background(.ultraThinMaterial)
		}
	}
	
	private func quickButton(title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
		Button(action: action) {
			Text(title)
				.font(.caption.weight(.semibold))
				.foregroundStyle(appAccent)
				.padding(.horizontal, 12)
				.padding(.vertical, 7)
				.background(appAccent.opacity(Double(0.14)), in: Capsule())
		}
		.buttonStyle(.reconCardPress)
	}
}

private extension BackupPlayerPickerView {
	func isCollapsible(_ section: BackupPlayerSection) -> Bool {
		switch section.group {
		case .cached: return section.players.count > BackupPlayerIndexing.cachedCollapseThreshold
		case .friend: return section.players.count > BackupPlayerIndexing.friendsCollapseThreshold
		case .account, .bookmark: return false
		}
	}
	
	func selectedCountInSection(_ section: BackupPlayerSection) -> Int {
		appliedFilterIsActive
			? filteredSelectedCountByGroup[section.group, default: 0]
			: selectedCountByGroup[section.group, default: 0]
	}
	
	func togglePlayer(_ player: BackupSelectablePlayer) {
		let group = player.displayGroup
		let delta: Int
		if draftSelection.contains(player.id) {
			draftSelection.remove(player.id)
			delta = -1
		} else {
			draftSelection.insert(player.id)
			delta = 1
		}
		selectedCountByGroup[group] = max(0, selectedCountByGroup[group, default: 0] + delta)
		if appliedFilterIsActive {
			filteredSelectedCountByGroup[group] = max(0, filteredSelectedCountByGroup[group, default: 0] + delta)
		}
		hasUnsavedChanges = (draftSelection != initialSelectedPlayerIDs)
	}
	
	func toggleSection(_ section: BackupPlayerSection, selectAll: Bool) {
		var delta = 0
		if selectAll {
			for id in section.playerIDs where draftSelection.insert(id).inserted { delta += 1 }
			selectedCountByGroup[section.group, default: 0] += delta
			if appliedFilterIsActive { filteredSelectedCountByGroup[section.group, default: 0] += delta }
		} else {
			for id in section.playerIDs where draftSelection.remove(id) != nil { delta += 1 }
			selectedCountByGroup[section.group] = max(0, selectedCountByGroup[section.group, default: 0] - delta)
			if appliedFilterIsActive {
				filteredSelectedCountByGroup[section.group] = max(0, filteredSelectedCountByGroup[section.group, default: 0] - delta)
			}
		}
		hasUnsavedChanges = (draftSelection != initialSelectedPlayerIDs)
	}
	
	func applySelection(_ newSelection: Set<User.ID>) {
		draftSelection = newSelection
		var counts: [BackupPlayerDisplayGroup: Int] = [:]
		if newSelection.count == allPlayerIDs.count && newSelection == allPlayerIDs {
			for section in unfilteredSections { counts[section.group] = section.players.count }
		} else if !newSelection.isEmpty {
			for section in unfilteredSections {
				let count = section.playerIDs.intersection(newSelection).count
				if count > 0 { counts[section.group] = count }
			}
		}
		selectedCountByGroup = counts
		if appliedFilterIsActive {
			var filteredCounts: [BackupPlayerDisplayGroup: Int] = [:]
			for section in visibleSections {
				let count = section.playerIDs.intersection(newSelection).count
				if count > 0 { filteredCounts[section.group] = count }
			}
			filteredSelectedCountByGroup = filteredCounts
		}
		hasUnsavedChanges = (draftSelection != initialSelectedPlayerIDs)
		if showSelectedOnly { filterSnapshotRevision &+= 1 }
	}
	
	func buildInitialIndexIfNeeded() async {
		guard !hasBuiltIndex else { return }
		let allPlayers = players
		let initialSelection = draftSelection
		let availableIDs = allPlayerIDs
		let savedSelection = BackupPlayerSelectionStore.load()
		let result = await Task.detached(priority: .userInitiated) {
			BackupPlayerIndexing.computeInitialIndex(
				players: allPlayers,
				initialSelection: initialSelection,
				availableIDs: availableIDs,
				savedSelection: savedSelection
			)
		}.value
		guard !Task.isCancelled else { return }
		unfilteredSections = result.unfilteredSections
		visibleSections = result.unfilteredSections
		selectedCountByGroup = result.selectedCountByGroup
		ownAndBookmarkedIDs = result.ownAndBookmarkedIDs
		coreWithFriendsIDs = result.coreWithFriendsIDs
		savedSelectionIDs = result.savedSelectionIDs
		hasFriends = result.hasFriends
		expandedGroups = result.expandedGroups
		hasBuiltIndex = true
	}
	
	func runFilter() async {
		guard hasBuiltIndex else { return }
		let trimmed = trimmedSearch
		if trimmed.isEmpty && !showSelectedOnly {
			appliedFilterIsActive = false
			filteredSelectedCountByGroup = [:]
			visibleSections = unfilteredSections
			return
		}
		if !trimmed.isEmpty {
			try? await Task.sleep(nanoseconds: 120_000_000)
			if Task.isCancelled { return }
		}
		let foldedQuery = trimmed.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
		let selectionSnapshot = draftSelection
		let selectedFilter: Set<User.ID>? = showSelectedOnly ? selectionSnapshot : nil
		let sectionsSnapshot = unfilteredSections
		let filtered = await Task.detached(priority: .userInitiated) {
			let res = BackupPlayerIndexing.filterSections(
				sectionsSnapshot,
				foldedQuery: foldedQuery,
				selectedFilter: selectedFilter
			)
			var counts = res.selectedCountByGroup
			if selectedFilter == nil {
				for section in res.sections {
					counts[section.group] = section.playerIDs.intersection(selectionSnapshot).count
				}
			}
			return (res.sections, counts)
		}.value
		guard !Task.isCancelled else { return }
		appliedFilterIsActive = true
		visibleSections = filtered.0
		filteredSelectedCountByGroup = filtered.1
	}
}
