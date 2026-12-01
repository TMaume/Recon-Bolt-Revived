import SwiftUI
import ValorantAPI

struct UsernameHistoryView: View {
	private enum FilterMode: String, CaseIterable, Identifiable {
		case all = "All Players"
		case renamed = "Renamed Only"
		var id: String { rawValue }
	}
	
	@EnvironmentObject private var historyStore: UsernameHistoryStore
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var search = ""
	@State private var filterMode: FilterMode = .all
	@State private var isEditing = false
	
	var body: some View {
		let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
		let allTimelines = historyStore.allTimelines()
		let renamedCount = allTimelines.count { $0.records.count > 1 }
		let timelines = allTimelines
			.filter { filterMode == .all || $0.records.count > 1 }
			.filter { timeline in
				guard !query.isEmpty else { return true }
				return timeline.records.contains {
					$0.displayName.localizedCaseInsensitiveContains(query)
				} || timeline.id.description.localizedCaseInsensitiveContains(query)
			}
		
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
				
				ReconSegmentedBar(
					options: FilterMode.allCases,
					selection: $filterMode,
					label: \.rawValue
				)
				
				if timelines.isEmpty {
					VStack(spacing: 8) {
						Image(systemName: "person.text.rectangle")
							.font(.system(size: 32, weight: .light))
							.foregroundStyle(.secondary)
						Text(filterMode == .renamed
							? "No tracked Riot ID renames observed yet. Open player profiles and matches to record name changes over time."
							: "No tracked players recorded yet.")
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
							let sortedRecords = timeline.records.sorted { $0.lastSeen > $1.lastSeen }
							let latest = timeline.latest ?? sortedRecords.first
							let previousRecords = sortedRecords.filter { $0.id != latest?.id }
							let hasRenames = timeline.records.count > 1
							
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
											
											Spacer()
											
											if hasRenames {
												Text("\(timeline.records.count) names")
													.font(.caption2.weight(.bold).monospacedDigit())
													.padding(.horizontal, 8)
													.padding(.vertical, 3)
													.background(Color.indigo.opacity(0.16), in: Capsule())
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
													.fill(Color.secondary.opacity(0.4))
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
		.searchable(text: $search, prompt: Text("Search Riot IDs"))
		.navigationTitle("Name History")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			if !allTimelines.isEmpty {
				ToolbarItem(placement: .navigationBarTrailing) {
					Button(isEditing ? "Done" : "Edit") {
						withAnimation(.easeInOut(duration: Double(0.2))) {
							isEditing.toggle()
						}
					}
				}
			}
		}
	}
}
