import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

enum BackupPlayerPickerFilterMode: String, CaseIterable, Identifiable {
	case all
	case selected
	
	var id: String { rawValue }
}

struct BackupPlayerSection: Identifiable {
	let group: BackupPlayerDisplayGroup
	let players: [BackupSelectablePlayer]
	let playerIDs: Set<User.ID>
	var id: BackupPlayerDisplayGroup { group }
}

struct BackupPlayerIndexResult {
	let unfilteredSections: [BackupPlayerSection]
	let selectedCountByGroup: [BackupPlayerDisplayGroup: Int]
	let ownAndBookmarkedIDs: Set<User.ID>
	let coreWithFriendsIDs: Set<User.ID>
	let savedSelectionIDs: Set<User.ID>?
	let hasFriends: Bool
	let expandedGroups: Set<BackupPlayerDisplayGroup>
}

enum BackupPlayerIndexing {
	static let cachedCollapseThreshold = 25
	static let friendsCollapseThreshold = 60
	
	nonisolated static func computeInitialIndex(
		players: [BackupSelectablePlayer],
		initialSelection: Set<User.ID>,
		availableIDs: Set<User.ID>,
		savedSelection: BackupSavedPlayerSelection?
	) -> BackupPlayerIndexResult {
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
		
		let sections: [BackupPlayerSection] = BackupPlayerDisplayGroup.allCases.compactMap { group in
			guard let list = grouped[group], !list.isEmpty else { return nil }
			return BackupPlayerSection(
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
		
		return BackupPlayerIndexResult(
			unfilteredSections: sections,
			selectedCountByGroup: selectedCounts,
			ownAndBookmarkedIDs: ownAndBookmarked,
			coreWithFriendsIDs: coreWithFriends,
			savedSelectionIDs: resolvedSaved,
			hasFriends: friendCount > 0,
			expandedGroups: expanded
		)
	}
	
	nonisolated static func filterSections(
		_ sections: [BackupPlayerSection],
		foldedQuery: String,
		selectedFilter: Set<User.ID>?
	) -> (sections: [BackupPlayerSection], selectedCountByGroup: [BackupPlayerDisplayGroup: Int]) {
		let hasQuery = !foldedQuery.isEmpty
		var matchedSections: [BackupPlayerSection] = []
		var selectedCounts: [BackupPlayerDisplayGroup: Int] = [:]
		for section in sections {
			var matchedPlayers: [BackupSelectablePlayer] = []
			var matchedIDs: Set<User.ID> = []
			var selectedInSection = 0
			for player in section.players {
				if let selectedFilter, !selectedFilter.contains(player.id) { continue }
				if hasQuery && !player.searchText.contains(foldedQuery) { continue }
				matchedPlayers.append(player)
				matchedIDs.insert(player.id)
				if selectedFilter != nil {
					selectedInSection += 1
				}
			}
			guard !matchedPlayers.isEmpty else { continue }
			matchedSections.append(BackupPlayerSection(
				group: section.group,
				players: matchedPlayers,
				playerIDs: matchedIDs
			))
			if selectedFilter != nil {
				selectedCounts[section.group] = selectedInSection
			}
		}
		return (matchedSections, selectedCounts)
	}
}

struct BackupPlayerRow: View, Equatable {
	let player: BackupSelectablePlayer
	let isSelected: Bool
	let position: ReconGroupedRowPosition
	let colorScheme: ColorScheme
	let appAccent: Color
	let onToggle: () -> Void
	
	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.isSelected == rhs.isSelected
			&& lhs.position == rhs.position
			&& lhs.colorScheme == rhs.colorScheme
			&& lhs.appAccent == rhs.appAccent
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
					.foregroundStyle(appAccent)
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
					.foregroundStyle(isSelected ? appAccent : Color.secondary.opacity(Double(0.45)))
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 10)
			.contentShape(Rectangle())
			.reconGroupedRow(
				position: position,
				radius: AppRadius.largeCard,
				colorScheme: colorScheme,
				dividerLeadingInset: 50
			)
		}
		.buttonStyle(.plain)
	}
}

struct BackupPlayerPickerSkeletonView: View {
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		VStack(spacing: 14) {
			skeletonGroup(count: 2)
			skeletonGroup(count: 5)
		}
		.redacted(reason: .placeholder)
		.accessibilityLabel("Loading players")
	}
	
	private func skeletonGroup(count: Int) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			RoundedRectangle(cornerRadius: 4, style: .continuous)
				.fill(Color.tertiaryGroupedBackground)
				.frame(width: 120, height: 12)
				.padding(.leading, 4)
			
			VStack(spacing: 0) {
				ForEach(0..<count, id: \.self) { idx in
					HStack(spacing: 12) {
						Circle()
							.fill(Color.tertiaryGroupedBackground)
							.frame(width: 22, height: 22)
						VStack(alignment: .leading, spacing: 4) {
							Text("Player Name #TAG").font(.body)
							Text("12 matches • 4 MB").font(.caption)
						}
						Spacer()
						Circle()
							.fill(Color.tertiaryGroupedBackground)
							.frame(width: 20, height: 20)
					}
					.padding(.horizontal, 16)
					.padding(.vertical, 10)
					.reconGroupedRow(
						position: .forIndex(idx, count: count),
						radius: AppRadius.largeCard,
						colorScheme: colorScheme,
						dividerLeadingInset: 50
					)
				}
			}
		}
	}
}
