import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct UsernameHistoryView: View {
	private enum FilterMode: String, CaseIterable, Identifiable {
		case all = "All Players"
		case renamed = "Renamed Only"
		var id: String { rawValue }
		
		var localizedTitle: String {
			switch self {
			case .all: return String(localized: "All Players")
			case .renamed: return String(localized: "Renamed Only")
			}
		}
	}
	
	private struct SearchQueryKey: Equatable {
		let revision: Int
		let filterMode: FilterMode
		let query: String
	}
	
	@EnvironmentObject private var historyStore: UsernameHistoryStore
	@EnvironmentObject private var settings: AppSettings
	@Environment(\.socialManagerRef) private var socialManager
	@Environment(\.accountManagerRef) private var accountManager
	@Environment(\.location) private var location
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.valorantLoad) private var load
	
	@State private var search = ""
	@State private var debouncedSearch = ""
	@State private var searchResults: [PlayerNameTimeline] = []
	@State private var filterMode: FilterMode = .all
	@State private var isEditing = false
	@State private var isRefreshing = false
	@State private var isPruning = false
	@State private var showScopeSheet = false
	@State private var prunedFeedback: String? = nil
	@State private var lastInitialSyncAt: Date?
	@State private var lastInitialSyncAccountID: User.ID?
	
	private var activeTimelines: [PlayerNameTimeline] {
		let trimmed = debouncedSearch.trimmingCharacters(in: .whitespacesAndNewlines)
		if trimmed.isEmpty {
			return filterMode == .all ? historyStore.cachedTimelines : historyStore.renamedTimelines
		}
		return searchResults
	}
	
	var body: some View {
		let totalCount = historyStore.cachedTimelines.count
		let renamedCount = historyStore.renamedCount
		let timelines = activeTimelines
		
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 16) {
				HStack(spacing: 10) {
					ReconMetricTile(
						icon: "person.2.fill",
						title: "Tracked",
						value: "\(totalCount)"
					)
					
					ReconMetricTile(
						icon: "person.text.rectangle",
						title: "Renamed",
						value: "\(renamedCount)",
						iconColor: .indigo,
						ambientTint: .indigo
					)
				}
				
				scopeSummaryStrip
				
				ReconSegmentedBar(
					options: FilterMode.allCases,
					selection: $filterMode,
					label: \.localizedTitle
				)
				
				if timelines.isEmpty {
					VStack(spacing: 8) {
						Image(systemName: "person.text.rectangle")
							.font(.system(size: 32, weight: .light))
							.foregroundStyle(.secondary)
						Text(filterMode == .renamed
							? LocalizedStringKey("No tracked Riot ID renames observed yet. Open player profiles and matches to record name changes over time.")
							: LocalizedStringKey("No tracked players recorded yet."))
							.font(.subheadline)
							.foregroundStyle(.secondary)
							.multilineTextAlignment(.center)
					}
					.frame(maxWidth: .infinity)
					.padding(24)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				} else {
					LazyVStack(spacing: 10) {
						ForEach(timelines) { timeline in
							let playerID = timeline.id
							UsernameHistoryRowView(
								timeline: timeline,
								isEditing: isEditing,
								colorScheme: colorScheme,
								onDelete: {
									withAnimation {
										historyStore.clearHistory(for: playerID)
									}
								}
							)
							.equatable()
						}
					}
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.refreshable { await refreshNamesFromRiot() }
		.task {
			await reconcileAndSyncInitialNames()
		}
		.searchable(text: $search, prompt: Text("Search Riot IDs"))
		.task(id: search) {
			if search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
				debouncedSearch = ""
				return
			}
			try? await Task.sleep(nanoseconds: 120_000_000)
			guard !Task.isCancelled else { return }
			debouncedSearch = search
		}
		.task(id: SearchQueryKey(revision: historyStore.timelinesRevision, filterMode: filterMode, query: debouncedSearch)) {
			let trimmed = debouncedSearch.trimmingCharacters(in: .whitespacesAndNewlines)
			guard !trimmed.isEmpty else {
				if !searchResults.isEmpty {
					searchResults = []
				}
				return
			}
			let source = filterMode == .all ? historyStore.cachedTimelines : historyStore.renamedTimelines
			let needle = trimmed.lowercased()
			let matched = await Task.detached(priority: .userInitiated) {
				source.filter { $0.searchableText.contains(needle) }
			}.value
			guard !Task.isCancelled else { return }
			searchResults = matched
		}
		.navigationTitle("Name History")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItemGroup(placement: .navigationBarTrailing) {
				Button {
					prunedFeedback = nil
					showScopeSheet = true
				} label: {
					Label("Tracking Scope", systemImage: "slider.horizontal.3")
				}
				
				Button {
					Task { await refreshNamesFromRiot() }
				} label: {
					if isRefreshing {
						ProgressView()
							.controlSize(.small)
					} else {
						Label("Refresh", systemImage: "arrow.clockwise")
					}
				}
				.disabled(isRefreshing)
				
				if totalCount > 0 {
					Button(isEditing ? String(localized: "Done") : String(localized: "Edit")) {
						withAnimation(.easeInOut(duration: Double(0.2))) {
							isEditing.toggle()
						}
					}
				}
			}
		}
		.sheet(isPresented: $showScopeSheet) {
			scopeSettingsSheet
		}
	}
	
	private var scopeSummaryStrip: some View {
		Button {
			prunedFeedback = nil
			showScopeSheet = true
		} label: {
			HStack(spacing: 8) {
				Image(systemName: "line.3.horizontal.decrease.circle")
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.tint)
				
				Text("Scope:")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
				
				HStack(spacing: 5) {
					if settings.trackFriendNameHistory {
						scopePill("Friends", tint: .valorantBlue)
					}
					if settings.trackPartyNameHistory {
						scopePill("Party", tint: .indigo)
					}
					if settings.trackOtherNameHistory {
						scopePill("Others", tint: .orange)
					}
					if !settings.trackFriendNameHistory && !settings.trackPartyNameHistory && !settings.trackOtherNameHistory {
						scopePill("Only You", tint: .secondary)
					}
				}
				
				Spacer()
				
				Image(systemName: "chevron.right")
					.font(.caption2.weight(.semibold))
					.foregroundStyle(.tertiary)
			}
			.padding(.horizontal, 12)
			.padding(.vertical, 9)
			.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme)
		}
		.buttonStyle(.plain)
	}
	
	private func scopePill(_ label: LocalizedStringKey, tint: Color) -> some View {
		Text(label)
			.font(.system(size: 10, weight: .bold))
			.foregroundStyle(tint)
			.padding(.horizontal, 7)
			.padding(.vertical, 3)
			.background(tint.opacity(Double(0.14)), in: Capsule())
	}
	
	private var scopeSettingsSheet: some View {
		let outOfScope = historyStore.outOfScopeCount(
			tracksFriends: settings.trackFriendNameHistory,
			tracksParty: settings.trackPartyNameHistory,
			tracksOthers: settings.trackOtherNameHistory
		)
		let isBusy = historyStore.isPreparingMultiAccountScope || isPruning
		
		return NavigationStack {
			Form {
				Section {
					Toggle("Friends", isOn: $settings.trackFriendNameHistory)
					Toggle("Party Members", isOn: $settings.trackPartyNameHistory)
					Toggle("Other Players", isOn: $settings.trackOtherNameHistory)
				} header: {
					Text("Tracked Players")
				} footer: {
					Text("Choose which player categories are recorded and checked during refresh across all connected accounts. Disabling Other Players keeps local lookups and Riot refreshes fast.")
				}
				
				Section {
					Button(role: .destructive) {
						Task {
							isPruning = true
							defer { isPruning = false }
							let removed = await historyStore.pruneOutsideCurrentScope(
								socialManager: socialManager,
								accountManager: accountManager
							)
							if removed == 0 {
								prunedFeedback = String(localized: "No out-of-scope entries found.")
							} else if removed == 1 {
								prunedFeedback = String(localized: "Removed 1 out-of-scope player.")
							} else {
								prunedFeedback = String(localized: "Removed \(removed) out-of-scope players.")
							}
						}
					} label: {
						if isBusy {
							HStack(spacing: 8) {
								ProgressView()
									.controlSize(.small)
								Text("Preparing multi-account scope…")
							}
						} else if outOfScope == 1 {
							Label("Remove 1 Out-of-Scope Player", systemImage: "trash")
						} else if outOfScope > 1 {
							Label("Remove \(outOfScope) Out-of-Scope Players", systemImage: "trash")
						} else {
							Label("Remove Out-of-Scope Players", systemImage: "trash")
						}
					}
					.disabled(isBusy || outOfScope == 0)
					
					if let prunedFeedback {
						Text(prunedFeedback)
							.font(.caption)
							.foregroundStyle(.secondary)
					} else if !isBusy && outOfScope == 0 {
						Text("All tracked players match your current scope.")
							.font(.caption)
							.foregroundStyle(.secondary)
					}
				} footer: {
					Text("Removes stored players who are not friends or party members of any connected account under your current tracking scope.")
				}
			}
			.navigationTitle("Tracking Scope")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .confirmationAction) {
					Button("Done") {
						showScopeSheet = false
					}
				}
			}
		}
	}
	
	private func reconcileLocalCaches(force: Bool = false) async {
		await historyStore.reconcileFromLocalCaches(
			socialManager: socialManager,
			accountManager: accountManager,
			force: force
		)
	}
	
	private func reconcileAndSyncInitialNames() async {
		let activeID = accountManager?.activeAccount?.id
		if let last = lastInitialSyncAt,
		   lastInitialSyncAccountID == activeID,
		   Date().timeIntervalSince(last) < Double(300) {
			return
		}
		
		await reconcileLocalCaches(force: false)
		guard !Task.isCancelled else { return }
		
		let candidateIDs = historyStore.scopedRefreshTargetIDs(
			socialFriends: socialManager?.friends ?? [],
			filteredIDs: nil,
			limit: 80
		)
		if !candidateIDs.isEmpty, let client = accountManager?.activeAccount?.client {
			do {
				try await client.in(location).fetchUsers(for: candidateIDs)
			} catch is CancellationError {
				return
			} catch let urlError as URLError where urlError.code == .cancelled {
				return
			} catch {
				AppLogger.network.debug("silent initial name history sync failed: \(error.localizedDescription, privacy: .private)")
			}
		}
		guard !Task.isCancelled else { return }
		lastInitialSyncAt = .now
		lastInitialSyncAccountID = activeID
	}
	
	private func refreshNamesFromRiot() async {
		guard !isRefreshing else { return }
		isRefreshing = true
		defer { isRefreshing = false }
		
		await reconcileLocalCaches(force: true)
		guard !Task.isCancelled else { return }
		
		let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
		let filteredIDs = query.isEmpty ? nil : activeTimelines.map(\.id)
		let targetIDs = historyStore.scopedRefreshTargetIDs(
			socialFriends: socialManager?.friends ?? [],
			filteredIDs: filteredIDs,
			limit: 200
		)
		guard !targetIDs.isEmpty else { return }
		await load { try await $0.fetchUsers(for: targetIDs, forceFetch: true) }
	}
}

private struct UsernameHistoryRowView: View, Equatable {
	let timeline: PlayerNameTimeline
	let isEditing: Bool
	let colorScheme: ColorScheme
	let onDelete: () -> Void
	
	@MainActor private static let timestampFormatter: DateFormatter = {
		let formatter = DateFormatter()
		formatter.dateStyle = .medium
		formatter.timeStyle = .short
		return formatter
	}()
	
	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.timeline == rhs.timeline
			&& lhs.isEditing == rhs.isEditing
			&& lhs.colorScheme == rhs.colorScheme
	}
	
	var body: some View {
		let latest = timeline.latest
		let previousRecords = timeline.previousRecords
		let hasRenames = timeline.hasRenames
		let category = timeline.category
		
		HStack(spacing: 10) {
			if isEditing {
				Button(role: .destructive, action: onDelete) {
					Image(systemName: "minus.circle.fill")
						.font(.title3)
						.foregroundStyle(Color.valorantRed)
				}
				.buttonStyle(.reconCardPress)
			}
			
			NavigationLink {
				MatchListView(userID: timeline.id)
			} label: {
				VStack(alignment: .leading, spacing: 8) {
					HStack(spacing: 8) {
						Text(latest?.displayName ?? timeline.id.description)
							.font(.headline.weight(.bold))
							.foregroundStyle(.primary)
							.lineLimit(1)
						
						if category != .other {
							categoryBadge(for: category)
						}
						
						Spacer()
						
						if hasRenames {
							Text("\(timeline.records.count) names")
								.font(.caption2.weight(.bold).monospacedDigit())
								.padding(.horizontal, 8)
								.padding(.vertical, 3)
								.background(Color.indigo.opacity(Double(0.16)), in: Capsule())
								.foregroundStyle(.indigo)
						}
						
						Image(systemName: "chevron.right")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.tertiary)
					}
					
					if let latest {
						if previousRecords.isEmpty {
							Text("Last seen \(Self.timestampFormatter.string(from: latest.lastSeen))")
								.font(.caption.monospacedDigit())
								.foregroundStyle(.secondary)
						} else {
							HStack {
								Text("Current")
									.font(.caption.weight(.semibold))
									.foregroundStyle(Color.valorantPositive)
								Spacer()
								Text(Self.timestampFormatter.string(from: latest.lastSeen))
									.font(.caption2.monospacedDigit())
									.foregroundStyle(.secondary)
							}
						}
					}
					
					ForEach(previousRecords) { record in
						HStack(spacing: 8) {
							Circle()
								.fill(Color.secondary.opacity(Double(0.4)))
								.frame(width: 5, height: 5)
							Text(record.displayName)
								.font(.subheadline)
								.foregroundStyle(.secondary)
							Spacer()
							Text(Self.timestampFormatter.string(from: record.lastSeen))
								.font(.caption2.monospacedDigit())
								.foregroundStyle(.tertiary)
						}
					}
				}
				.padding(14)
				.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: hasRenames ? .indigo : nil)
			}
			.buttonStyle(.reconCardPress)
			.contextMenu {
				Button(role: .destructive, action: onDelete) {
					Label("Delete", systemImage: "trash")
				}
			}
		}
	}
	
	private func categoryBadge(for category: NameHistoryCategory) -> some View {
		let tint: Color = {
			switch category {
			case .own: return Color.valorantSelf
			case .friend: return Color.valorantBlue
			case .party: return .indigo
			case .otherAccountFriend: return .teal
			case .otherAccountParty: return .purple
			case .other: return .secondary
			}
		}()
		return Text(category.label)
			.font(.system(size: 9.5, weight: .bold))
			.foregroundStyle(tint)
			.lineLimit(1)
			.fixedSize(horizontal: true, vertical: false)
			.padding(.horizontal, 6)
			.padding(.vertical, 2)
			.background(tint.opacity(Double(0.14)), in: Capsule())
	}
}
