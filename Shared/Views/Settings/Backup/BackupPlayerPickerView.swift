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
	
	@State private var draftSelection: Set<User.ID>
	@State private var hasUnsavedChanges = false
	@State private var searchText = ""
	@State private var showSelectedOnly = false
	@State private var filterSnapshotRevision = 0
	@State private var hasBuiltIndex = false
	@State private var unfilteredSections: [PlayerSection] = []
	@State private var visibleSections: [PlayerSection] = []
	@State private var appliedFilterIsActive = false
	@State private var selectedCountByGroup: [BackupPlayerDisplayGroup: Int] = [:]
	@State private var ownAndBookmarkedIDs: Set<User.ID> = []
	@State private var coreWithFriendsIDs: Set<User.ID> = []
	@State private var savedSelectionIDs: Set<User.ID>? = nil
	@State private var hasFriends = false
	@State private var expandedGroups: Set<BackupPlayerDisplayGroup> = [.account, .bookmark]
	
	private nonisolated static let cachedCollapseThreshold = 25
	private nonisolated static let friendsCollapseThreshold = 60
	
	private struct PlayerSection: Identifiable {
		let group: BackupPlayerDisplayGroup
		let players: [BackupSelectablePlayer]
		let playerIDs: Set<User.ID>
		var id: BackupPlayerDisplayGroup { group }
	}
	
	private struct SearchFilterKey: Equatable {
		let hasBuiltIndex: Bool
		let query: String
		let showSelectedOnly: Bool
		let snapshotRevision: Int
	}
	
	private struct InitialIndexResult {
		let unfilteredSections: [PlayerSection]
		let selectedCountByGroup: [BackupPlayerDisplayGroup: Int]
		let ownAndBookmarkedIDs: Set<User.ID>
		let coreWithFriendsIDs: Set<User.ID>
		let savedSelectionIDs: Set<User.ID>?
		let hasFriends: Bool
		let expandedGroups: Set<BackupPlayerDisplayGroup>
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
	}
	
	private var trimmedSearch: String {
		searchText.trimmingCharacters(in: .whitespacesAndNewlines)
	}
	
	private var selectionSummaryText: String {
		if draftSelection.count == allPlayerIDs.count && !players.isEmpty {
			return String(localized: "All \(players.count) selected")
		}
		return String(localized: "\(draftSelection.count) of \(players.count) selected")
	}
	
	var body: some View {
		List {
			quickControlsSection
			
			if !hasBuiltIndex {
				Section {
					HStack(spacing: 12) {
						ProgressView()
						Text("Preparing player list…")
							.font(.subheadline)
							.foregroundStyle(.secondary)
						Spacer()
					}
					.padding(.vertical, 6)
					.listRowBackground(Color.secondaryGroupedBackground)
				}
			} else if visibleSections.isEmpty {
				Section {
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
					.padding(.vertical, 6)
					.listRowBackground(Color.secondaryGroupedBackground)
				}
			} else {
				ForEach(visibleSections) { section in
					playerSection(section)
				}
			}
		}
		.listStyle(.insetGrouped)
		.scrollContentBackground(.hidden)
		.background(Color.groupedBackground.ignoresSafeArea())
		.searchable(
			text: $searchText,
			placement: .navigationBarDrawer(displayMode: .always),
			prompt: "Search player name or UUID"
		)
		.navigationTitle("Select Players")
		.navigationBarTitleDisplayMode(.inline)
		.navigationBarBackButtonHidden(hasUnsavedChanges)
		.toolbar {
			if hasUnsavedChanges {
				ToolbarItem(placement: .cancellationAction) {
					Button("Cancel") {
						dismiss()
					}
				}
			}
			ToolbarItem(placement: .confirmationAction) {
				Button("Save") {
					commitAndDismiss()
				}
				.fontWeight(.semibold)
			}
		}
		.safeAreaInset(edge: .bottom, spacing: 0) {
			bottomSaveBar
		}
		.task {
			await buildInitialIndex()
		}
		.task(id: SearchFilterKey(
			hasBuiltIndex: hasBuiltIndex,
			query: searchText,
			showSelectedOnly: showSelectedOnly,
			snapshotRevision: filterSnapshotRevision
		)) {
			await runFilter(for: SearchFilterKey(
				hasBuiltIndex: hasBuiltIndex,
				query: searchText,
				showSelectedOnly: showSelectedOnly,
				snapshotRevision: filterSnapshotRevision
			))
		}
	}
	
	private var quickControlsSection: some View {
		Section {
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
				.padding(.horizontal, 16)
				.padding(.vertical, 10)
			}
			.listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
			.listRowBackground(Color.secondaryGroupedBackground)
			
			Picker("Show", selection: $showSelectedOnly) {
				Text("All (\(players.count))").tag(false)
				Text("Selected (\(draftSelection.count))").tag(true)
			}
			.pickerStyle(.segmented)
			.listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
			.listRowBackground(Color.secondaryGroupedBackground)
		}
	}
	
	@ViewBuilder
	private func playerSection(_ section: PlayerSection) -> some View {
		let selectedInSection = selectedCountInSection(section)
		let allSectionSelected = !section.players.isEmpty && selectedInSection == section.players.count
		let collapsible = isCollapsible(section)
		let isExpanded = appliedFilterIsActive || !collapsible || expandedGroups.contains(section.group)
		
		Section {
			if isExpanded {
				ForEach(section.players) { player in
					BackupPlayerRow(
						player: player,
						isSelected: draftSelection.contains(player.id)
					) {
						togglePlayer(player)
					}
					.equatable()
					.listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
					.listRowBackground(Color.secondaryGroupedBackground)
					.alignmentGuide(.listRowSeparatorLeading) { _ in 50 }
				}
			} else {
				Button {
					expandedGroups.insert(section.group)
				} label: {
					HStack(spacing: 12) {
						Image(systemName: section.group.icon)
							.font(.system(size: 16))
							.foregroundStyle(.tint)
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
					.padding(.vertical, 10)
					.contentShape(Rectangle())
				}
				.buttonStyle(.plain)
				.listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
				.listRowBackground(Color.secondaryGroupedBackground)
			}
		} header: {
			HStack(spacing: 8) {
				Text("\(section.group.sectionTitle) · \(selectedInSection)/\(section.players.count)")
					.font(.system(size: 11.5, weight: .bold))
					.tracking(1.1)
					.textCase(.uppercase)
					.monospacedDigit()
					.foregroundStyle(.secondary)
				
				Spacer()
				
				if collapsible && isExpanded && !appliedFilterIsActive {
					Button("Hide") {
						expandedGroups.remove(section.group)
					}
					.font(.caption.weight(.semibold))
					.buttonStyle(.borderless)
				}
				
				Button(allSectionSelected ? String(localized: "Deselect") : String(localized: "Select All")) {
					toggleSection(section, selectAll: !allSectionSelected)
				}
				.font(.caption.weight(.semibold))
				.buttonStyle(.borderless)
			}
			.textCase(nil)
		}
	}
	
	private var bottomSaveBar: some View {
		VStack(spacing: 0) {
			Divider()
				.opacity(Double(0.35))
			
			HStack(spacing: 12) {
				VStack(alignment: .leading, spacing: 2) {
					Text(selectionSummaryText)
						.font(.subheadline.weight(.semibold).monospacedDigit())
						.foregroundStyle(.primary)
					
					Group {
						if persistenceMode == .exportSaved {
							Text("Saved for future exports")
						} else {
							Text("Applied to this import")
						}
					}
					.font(.caption)
					.foregroundStyle(.secondary)
				}
				
				Spacer(minLength: 8)
				
				Button {
					commitAndDismiss()
				} label: {
					Text("Save")
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.white)
						.padding(.horizontal, 20)
						.padding(.vertical, 10)
						.background(Color.accentColor, in: Capsule())
				}
				.buttonStyle(.plain)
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
				.foregroundStyle(.tint)
				.padding(.horizontal, 12)
				.padding(.vertical, 7)
				.background(Color.accentColor.opacity(Double(0.14)), in: Capsule())
		}
		.buttonStyle(.borderless)
	}
	
	private func isCollapsible(_ section: PlayerSection) -> Bool {
		switch section.group {
		case .cached:
			return section.players.count > Self.cachedCollapseThreshold
		case .friend:
			return section.players.count > Self.friendsCollapseThreshold
		case .account, .bookmark:
			return false
		}
	}
	
	private func selectedCountInSection(_ section: PlayerSection) -> Int {
		if !appliedFilterIsActive {
			return selectedCountByGroup[section.group, default: 0]
		}
		var count = 0
		for player in section.players where draftSelection.contains(player.id) {
			count += 1
		}
		return count
	}
	
	private func togglePlayer(_ player: BackupSelectablePlayer) {
		let group = player.displayGroup
		if draftSelection.contains(player.id) {
			draftSelection.remove(player.id)
			selectedCountByGroup[group] = max(0, selectedCountByGroup[group, default: 0] - 1)
		} else {
			draftSelection.insert(player.id)
			selectedCountByGroup[group, default: 0] += 1
		}
		hasUnsavedChanges = (draftSelection != initialSelectedPlayerIDs)
	}
	
	private func toggleSection(_ section: PlayerSection, selectAll: Bool) {
		var delta = 0
		if selectAll {
			for id in section.playerIDs where draftSelection.insert(id).inserted {
				delta += 1
			}
			selectedCountByGroup[section.group, default: 0] += delta
		} else {
			for id in section.playerIDs where draftSelection.remove(id) != nil {
				delta += 1
			}
			selectedCountByGroup[section.group] = max(0, selectedCountByGroup[section.group, default: 0] - delta)
		}
		hasUnsavedChanges = (draftSelection != initialSelectedPlayerIDs)
	}
	
	private func applySelection(_ newSelection: Set<User.ID>) {
		draftSelection = newSelection
		if newSelection.isEmpty {
			selectedCountByGroup = [:]
		} else if newSelection.count == allPlayerIDs.count && newSelection == allPlayerIDs {
			var counts: [BackupPlayerDisplayGroup: Int] = [:]
			for section in unfilteredSections {
				counts[section.group] = section.players.count
			}
			selectedCountByGroup = counts
		} else {
			var counts: [BackupPlayerDisplayGroup: Int] = [:]
			for section in unfilteredSections {
				if section.playerIDs.isSubset(of: newSelection) {
					counts[section.group] = section.players.count
				} else if newSelection.count < section.playerIDs.count {
					var count = 0
					for id in newSelection where section.playerIDs.contains(id) {
						count += 1
					}
					if count > 0 { counts[section.group] = count }
				} else {
					var count = 0
					for id in section.playerIDs where newSelection.contains(id) {
						count += 1
					}
					if count > 0 { counts[section.group] = count }
				}
			}
			selectedCountByGroup = counts
		}
		hasUnsavedChanges = (draftSelection != initialSelectedPlayerIDs)
		if showSelectedOnly {
			filterSnapshotRevision &+= 1
		}
	}
	
	private func commitAndDismiss() {
		onSave(draftSelection)
		dismiss()
	}
	
	private func buildInitialIndex() async {
		guard !hasBuiltIndex else { return }
		let allPlayers = players
		let initialSelection = draftSelection
		let availableIDs = allPlayerIDs
		let savedSelection = BackupPlayerSelectionStore.load()
		
		let result: InitialIndexResult
		if allPlayers.count > 200 {
			result = await Task.detached(priority: .userInitiated) {
				Self.computeInitialIndex(
					players: allPlayers,
					initialSelection: initialSelection,
					availableIDs: availableIDs,
					savedSelection: savedSelection
				)
			}.value
		} else {
			result = Self.computeInitialIndex(
				players: allPlayers,
				initialSelection: initialSelection,
				availableIDs: availableIDs,
				savedSelection: savedSelection
			)
		}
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
	
	private func runFilter(for key: SearchFilterKey) async {
		guard key.hasBuiltIndex else { return }
		let trimmed = key.query.trimmingCharacters(in: .whitespacesAndNewlines)
		if trimmed.isEmpty && !key.showSelectedOnly {
			appliedFilterIsActive = false
			visibleSections = unfilteredSections
			return
		}
		if !trimmed.isEmpty {
			try? await Task.sleep(for: .milliseconds(120))
			if Task.isCancelled { return }
		}
		
		let foldedQuery = trimmed.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
		let selectedFilter: Set<User.ID>? = key.showSelectedOnly ? draftSelection : nil
		let sectionsSnapshot = unfilteredSections
		
		let filtered = await Task.detached(priority: .userInitiated) {
			Self.filterSections(
				sectionsSnapshot,
				foldedQuery: foldedQuery,
				selectedFilter: selectedFilter
			)
		}.value
		guard !Task.isCancelled else { return }
		appliedFilterIsActive = true
		visibleSections = filtered
	}
	
	private nonisolated static func computeInitialIndex(
		players: [BackupSelectablePlayer],
		initialSelection: Set<User.ID>,
		availableIDs: Set<User.ID>,
		savedSelection: BackupSavedPlayerSelection?
	) -> InitialIndexResult {
		var grouped: [BackupPlayerDisplayGroup: [BackupSelectablePlayer]] = [:]
		var idsByGroup: [BackupPlayerDisplayGroup: Set<User.ID>] = [:]
		var selectedCounts: [BackupPlayerDisplayGroup: Int] = [:]
		var ownAndBookmarked: Set<User.ID> = []
		var coreWithFriends: Set<User.ID> = []
		var friendCount = 0
		
		for player in players {
			let group = player.displayGroup
			grouped[group, default: []].append(player)
			idsByGroup[group, default: []].insert(player.id)
			if initialSelection.contains(player.id) {
				selectedCounts[group, default: 0] += 1
			}
			switch group {
			case .account, .bookmark:
				ownAndBookmarked.insert(player.id)
				coreWithFriends.insert(player.id)
			case .friend:
				coreWithFriends.insert(player.id)
				friendCount += 1
			case .cached:
				break
			}
		}
		
		let sections: [PlayerSection] = BackupPlayerDisplayGroup.allCases.compactMap { group in
			guard let list = grouped[group], !list.isEmpty else { return nil }
			return PlayerSection(
				group: group,
				players: list,
				playerIDs: idsByGroup[group] ?? []
			)
		}
		
		var expanded: Set<BackupPlayerDisplayGroup> = [.account, .bookmark]
		let cachedCount = grouped[.cached]?.count ?? 0
		if friendCount > 0 && friendCount <= friendsCollapseThreshold {
			expanded.insert(.friend)
		}
		if cachedCount > 0 && cachedCount <= cachedCollapseThreshold {
			expanded.insert(.cached)
		}
		
		let resolvedSaved: Set<User.ID>?
		if case .specific(let savedIDs) = savedSelection {
			let matched = savedIDs.intersection(availableIDs)
			resolvedSaved = (!matched.isEmpty && matched.count < availableIDs.count) ? matched : nil
		} else {
			resolvedSaved = nil
		}
		
		return InitialIndexResult(
			unfilteredSections: sections,
			selectedCountByGroup: selectedCounts,
			ownAndBookmarkedIDs: ownAndBookmarked,
			coreWithFriendsIDs: coreWithFriends,
			savedSelectionIDs: resolvedSaved,
			hasFriends: friendCount > 0,
			expandedGroups: expanded
		)
	}
	
	private nonisolated static func filterSections(
		_ sections: [PlayerSection],
		foldedQuery: String,
		selectedFilter: Set<User.ID>?
	) -> [PlayerSection] {
		let hasQuery = !foldedQuery.isEmpty
		return sections.compactMap { section in
			var matchedPlayers: [BackupSelectablePlayer] = []
			var matchedIDs: Set<User.ID> = []
			for player in section.players {
				if let selectedFilter, !selectedFilter.contains(player.id) {
					continue
				}
				if hasQuery && !player.searchText.contains(foldedQuery) {
					continue
				}
				matchedPlayers.append(player)
				matchedIDs.insert(player.id)
			}
			guard !matchedPlayers.isEmpty else { return nil }
			return PlayerSection(
				group: section.group,
				players: matchedPlayers,
				playerIDs: matchedIDs
			)
		}
	}
}

private struct BackupPlayerRow: View, Equatable {
	let player: BackupSelectablePlayer
	let isSelected: Bool
	let onToggle: () -> Void
	
	static func == (lhs: BackupPlayerRow, rhs: BackupPlayerRow) -> Bool {
		lhs.isSelected == rhs.isSelected
			&& lhs.player.id == rhs.player.id
			&& lhs.player.displayName == rhs.player.displayName
			&& lhs.player.formattedSubtitle == rhs.player.formattedSubtitle
			&& lhs.player.displayGroup == rhs.player.displayGroup
	}
	
	var body: some View {
		Button(action: onToggle) {
			HStack(spacing: 12) {
				Image(systemName: player.displayGroup.icon)
					.font(.system(size: 16))
					.foregroundStyle(.tint)
					.frame(width: 22)
				
				VStack(alignment: .leading, spacing: 2) {
					Text(player.displayName)
						.font(.body)
						.foregroundStyle(.primary)
						.lineLimit(1)
					
					Text(player.formattedSubtitle)
						.font(.caption.monospacedDigit())
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
				
				Spacer(minLength: 8)
				
				Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
					.font(.system(size: 20))
					.foregroundStyle(isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 10)
			.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
	}
}
