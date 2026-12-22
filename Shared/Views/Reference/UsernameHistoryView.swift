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
	
	@EnvironmentObject private var historyStore: UsernameHistoryStore
	@EnvironmentObject private var socialManager: SocialManager
	@EnvironmentObject private var settings: AppSettings
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.valorantLoad) private var load
	
	@State private var search = ""
	@State private var debouncedSearch = ""
	@State private var filterMode: FilterMode = .all
	@State private var isEditing = false
	@State private var isRefreshing = false
	@State private var showScopeSheet = false
	@State private var prunedFeedback: String? = nil
	
	var body: some View {
		let allTimelines = historyStore.cachedTimelines
		let renamedCount = historyStore.renamedCount
		let timelines = filteredTimelines(from: allTimelines)
		
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 16) {
				HStack(spacing: 10) {
					ReconMetricTile(
						icon: "person.2.fill",
						title: "Tracked",
						value: "\(allTimelines.count)"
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
							let latest = timeline.records.first
							let previousRecords = Array(timeline.records.dropFirst())
							let hasRenames = timeline.records.count > 1
							let category = historyStore.category(for: timeline.id)
							
							HStack(spacing: 10) {
								if isEditing {
									Button(role: .destructive) {
										withAnimation {
											historyStore.clearHistory(for: timeline.id)
										}
									} label: {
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
												Text("Last seen \(latest.lastSeen.formatted(date: .abbreviated, time: .shortened))")
													.font(.caption.monospacedDigit())
													.foregroundStyle(.secondary)
											} else {
												HStack {
													Text("Current")
														.font(.caption.weight(.semibold))
														.foregroundStyle(Color.valorantPositive)
													Spacer()
													Text(latest.lastSeen.formatted(date: .abbreviated, time: .shortened))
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
												Text(record.lastSeen.formatted(date: .abbreviated, time: .shortened))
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
									Button(role: .destructive) {
										withAnimation {
											historyStore.clearHistory(for: timeline.id)
										}
									} label: {
										Label("Delete", systemImage: "trash")
									}
								}
							}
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
		.navigationTitle("Name History")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItemGroup(placement: .navigationBarTrailing) {
				Button {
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
				
				if !allTimelines.isEmpty {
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
					.foregroundStyle(Color.accentColor)
				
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
	
	private func categoryBadge(for category: NameHistoryCategory) -> some View {
		let tint: Color = {
			switch category {
			case .own: return Color.valorantSelf
			case .friend: return Color.valorantBlue
			case .party: return .indigo
			case .other: return .secondary
			}
		}()
		return Text(category.label)
			.font(.system(size: 9.5, weight: .bold))
			.foregroundStyle(tint)
			.padding(.horizontal, 6)
			.padding(.vertical, 2)
			.background(tint.opacity(Double(0.14)), in: Capsule())
	}
	
	private var scopeSettingsSheet: some View {
		NavigationStack {
			Form {
				Section {
					Toggle("Friends", isOn: $settings.trackFriendNameHistory)
					Toggle("Party Members", isOn: $settings.trackPartyNameHistory)
					Toggle("Other Players", isOn: $settings.trackOtherNameHistory)
				} header: {
					Text("Tracked Players")
				} footer: {
					Text("Choose which player categories are recorded and checked during refresh. Disabling Other Players keeps local lookups and Riot refreshes fast.")
				}
				
				Section {
					Button(role: .destructive) {
						let removed = historyStore.pruneOutsideCurrentScope()
						if removed == 0 {
							prunedFeedback = String(localized: "No out-of-scope entries found.")
						} else if removed == 1 {
							prunedFeedback = String(localized: "Removed 1 out-of-scope player.")
						} else {
							prunedFeedback = String(localized: "Removed \(removed) out-of-scope players.")
						}
					} label: {
						Label("Remove Out-of-Scope Players", systemImage: "trash")
					}
					
					if let prunedFeedback {
						Text(prunedFeedback)
							.font(.caption)
							.foregroundStyle(.secondary)
					}
				} footer: {
					Text("Removes stored players who no longer match your selected tracking scope.")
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
	
	private func filteredTimelines(from allTimelines: [PlayerNameTimeline]) -> [PlayerNameTimeline] {
		let query = debouncedSearch.trimmingCharacters(in: .whitespacesAndNewlines)
		return allTimelines
			.filter { filterMode == .all || $0.records.count > 1 }
			.filter { timeline in
				guard !query.isEmpty else { return true }
				return timeline.records.contains {
					$0.displayName.localizedCaseInsensitiveContains(query)
				} || timeline.id.description.localizedCaseInsensitiveContains(query)
			}
	}
	
	private func reconcileLocalCaches(force: Bool = false) async {
		await historyStore.reconcileFromLocalCaches(
			socialFriends: socialManager.friends,
			socialSyncedAt: socialManager.lastSyncedAt,
			socialIsConnected: socialManager.connectionState == .connected,
			force: force
		)
	}
	
	private func reconcileAndSyncInitialNames() async {
		await reconcileLocalCaches(force: false)
		guard !Task.isCancelled else { return }
		let candidateIDs = historyStore.scopedRefreshTargetIDs(
			socialFriends: socialManager.friends,
			filteredIDs: nil,
			limit: 80
		)
		guard !candidateIDs.isEmpty else { return }
		await load { try await $0.fetchUsers(for: candidateIDs) }
	}
	
	private func refreshNamesFromRiot() async {
		guard !isRefreshing else { return }
		isRefreshing = true
		defer { isRefreshing = false }
		
		await reconcileLocalCaches(force: true)
		guard !Task.isCancelled else { return }
		
		let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
		let filteredIDs = query.isEmpty ? nil : filteredTimelines(from: historyStore.cachedTimelines).map(\.id)
		let targetIDs = historyStore.scopedRefreshTargetIDs(
			socialFriends: socialManager.friends,
			filteredIDs: filteredIDs,
			limit: 200
		)
		guard !targetIDs.isEmpty else { return }
		await load { try await $0.fetchUsers(for: targetIDs, forceFetch: true) }
	}
}
