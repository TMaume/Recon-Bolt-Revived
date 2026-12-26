import ReconBoltWidgetCore
import SwiftUI
import Algorithms
import Charts
import ValorantAPI

private typealias Playtime = Statistics.Playtime

@available(iOS 16.0, *)
struct PlaytimeView: View {
	private enum CollapsibleSection: Hashable {
		case queue
		case map
		case agent
	}
	
	private struct CacheKey: Equatable {
		let matchCount: Int
		let timeGrouping: DateBinSize
	}
	
	var statistics: Statistics
	
	@State var timeGrouping = DateBinSize.day
	@State private var expandedSections: Set<CollapsibleSection> = [.queue]
	@State private var cached = CachedPlaytimeData()
	@Environment(\.colorScheme) private var colorScheme
	
	private var playtime: Playtime { statistics.playtime }
	
	private var cacheKey: CacheKey {
		CacheKey(matchCount: statistics.matches.count, timeGrouping: timeGrouping)
	}
	
	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 0) {
				ReconSectionHeader("Over Time", systemImage: "clock.fill")
					.padding(.bottom, 8)
				
				VStack(spacing: 12) {
					PlaytimeChartCard(bins: cached.chartBins, timeGrouping: timeGrouping)
						.equatable()
						.frame(height: 190)
					
					Divider().opacity(Double(0.25))
					
					HStack {
						Text("Group by", comment: "Stats: date grouping size picker")
							.font(.subheadline.weight(.medium))
						Spacer()
						Picker(
							String(localized: "Group by", comment: "Stats: date grouping size picker"),
							selection: $timeGrouping
						) {
							ForEach(DateBinSize.allCases) { size in
								Text(size.name).tag(size)
							}
						}
						.pickerStyle(.menu)
					}
				}
				.padding(14)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				.padding(.bottom, 18)
				
				ReconSectionHeader("Overall", systemImage: "clock.fill")
					.padding(.bottom, 8)
				
				PlaytimeEntryRow(entry: playtime.total) {
					Text("Total Playtime")
				}
				.padding(14)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				.padding(.bottom, 18)
				
				if !cached.byQueue.isEmpty {
					collapsibleHeader(
						section: .queue,
						title: String(localized: "By Queue", comment: "Playtime Stats: section"),
						count: cached.byQueue.count
					)
					if expandedSections.contains(.queue) {
						let rows = cached.byQueue
						ForEach(rows.indexed(), id: \.element.key) { index, item in
							PlaytimeEntryRow(entry: item.value) {
								HStack(spacing: 12) {
									if let modeID = statistics.modeByQueue[item.key] {
										GameModeImage(id: modeID)
											.frame(width: 28, height: 28)
											.foregroundColor(.valorantRed)
									}
									QueueLabel(queue: item.key ?? .custom)
								}
							}
							.padding(14)
							.reconGroupedRow(
								position: index == rows.endIndex - 1 ? .bottom : .middle,
								radius: AppRadius.largeCard,
								colorScheme: colorScheme,
								dividerLeadingInset: 14
							)
						}
					}
					Spacer().frame(height: 18)
				}
				
				if !cached.byMap.isEmpty {
					collapsibleHeader(
						section: .map,
						title: String(localized: "By Map", comment: "Playtime Stats: section"),
						count: cached.byMap.count
					)
					if expandedSections.contains(.map) {
						let rows = cached.byMap
						ForEach(rows.indexed(), id: \.element.key) { index, item in
							PlaytimeEntryRow(entry: item.value) {
								HStack(spacing: 10) {
									MapImage.splash(item.key, bucket: .icon)
										.aspectRatio(contentMode: .fill)
										.frame(width: 40, height: 26)
										.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
									MapImage.LabelText(mapID: item.key)
								}
							}
							.padding(14)
							.reconGroupedRow(
								position: index == rows.endIndex - 1 ? .bottom : .middle,
								radius: AppRadius.largeCard,
								colorScheme: colorScheme,
								dividerLeadingInset: 64
							)
						}
					}
					Spacer().frame(height: 18)
				}
				
				if !cached.byAgent.isEmpty {
					collapsibleHeader(
						section: .agent,
						title: String(localized: "By Agent", comment: "Playtime Stats: section"),
						count: cached.byAgent.count
					)
					if expandedSections.contains(.agent) {
						let rows = cached.byAgent
						ForEach(rows.indexed(), id: \.element.key) { index, item in
							PlaytimeEntryRow(entry: item.value) {
								HStack(spacing: 10) {
									AgentImage.icon(item.key, teamID: nil)
										.frame(width: 28, height: 28)
										.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
									AgentLabel(agent: item.key)
								}
							}
							.padding(14)
							.reconGroupedRow(
								position: index == rows.endIndex - 1 ? .bottom : .middle,
								radius: AppRadius.largeCard,
								colorScheme: colorScheme,
								dividerLeadingInset: 52
							)
						}
					}
					Spacer().frame(height: 18)
				}
				
				playerExpandableSection(
					title: String(localized: "By Premade Teammate", comment: "Playtime Stats: section/title"),
					entries: cached.byPremade,
					maxCount: 5,
					emptyPlaceholder: "No games played with premade teammates."
				)
				
				Spacer().frame(height: 18)
				
				playerExpandableSection(
					title: String(localized: "By Non-Premade Player", comment: "Playtime Stats: section/title"),
					entries: cached.byNonPremade,
					maxCount: 3,
					emptyPlaceholder: "No non-premade players encountered repeatedly. (Un)lucky you!"
				)
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Playtime")
		.navigationBarTitleDisplayMode(.inline)
		.task(id: cacheKey) {
			await recomputeCache()
		}
	}
	
	private func recomputeCache() async {
		let statsSnapshot = statistics
		let grouping = timeGrouping
		let worker = Task.detached(priority: .userInitiated) {
			CachedPlaytimeData.build(from: statsSnapshot, grouping: grouping)
		}
		let built = await withTaskCancellationHandler {
			await worker.value
		} onCancel: {
			worker.cancel()
		}
		guard !Task.isCancelled else { return }
		cached = built
		
		let playerIDs = built.byPremade.prefix(20).map(\.key) + built.byNonPremade.prefix(20).map(\.key)
		if !playerIDs.isEmpty {
			_ = await LocalDataProvider.shared.userManager.cachedObjects(for: playerIDs)
		}
	}
	
	private func collapsibleHeader(
		section: CollapsibleSection,
		title: String,
		count: Int
	) -> some View {
		let isExpanded = expandedSections.contains(section)
		return Button {
			withAnimation(.easeInOut(duration: Double(0.2))) {
				if isExpanded {
					expandedSections.remove(section)
				} else {
					expandedSections.insert(section)
				}
			}
		} label: {
			HStack(spacing: 10) {
				Text(title)
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.primary)
				
				Spacer()
				
				Text("\(count)")
					.font(.caption.weight(.semibold).monospacedDigit())
					.foregroundStyle(.secondary)
					.padding(.horizontal, 8)
					.padding(.vertical, 3)
					.background(Color.tertiaryGroupedBackground, in: Capsule())
				
				Image(systemName: "chevron.down")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.tertiary)
					.rotationEffect(.degrees(Double(isExpanded ? 180 : 0)))
			}
			.padding(14)
			.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
		.reconGroupedRow(
			position: isExpanded ? .top : .single,
			radius: AppRadius.largeCard,
			colorScheme: colorScheme,
			dividerLeadingInset: 14,
			showsDivider: isExpanded
		)
	}
	
	@ViewBuilder
	private func playerExpandableSection(
		title: String,
		entries: [(key: User.ID, value: Playtime.Entry)],
		maxCount: Int,
		emptyPlaceholder: LocalizedStringKey
	) -> some View {
		ReconSectionHeader(LocalizedStringKey(title), systemImage: "person.2.fill")
			.padding(.bottom, 8)
		
		if entries.isEmpty {
			Text(emptyPlaceholder)
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.frame(maxWidth: .infinity, alignment: .leading)
				.padding(14)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		} else {
			let visible = Array(entries.prefix(maxCount))
			let hasMore = entries.count > maxCount
			let totalRows = visible.count + (hasMore ? 1 : 0)
			
			ForEach(visible.indexed(), id: \.element.key) { index, item in
				NavigationLink {
					FilteredMatchListView(userID: statistics.userID, otherID: item.key, matches: item.value.games)
				} label: {
					HStack(spacing: 8) {
						PlaytimeEntryRow(entry: item.value) {
							UserLabel(userID: item.key, shouldAutoUpdate: false)
						}
						Image(systemName: "chevron.right")
							.font(.caption2.weight(.semibold))
							.foregroundStyle(.tertiary)
					}
					.padding(14)
					.contentShape(Rectangle())
				}
				.buttonStyle(.tactileRow)
				.reconGroupedRow(
					position: .forIndex(index, count: totalRows),
					radius: AppRadius.largeCard,
					colorScheme: colorScheme,
					dividerLeadingInset: 14
				)
			}
			
			if hasMore {
				let missingPlaytime: Playtime.Entry = entries
					.dropFirst(maxCount)
					.lazy
					.map(\.value)
					.reduce(.init(), +)
				NavigationLink {
					PlaytimeFullPlayerListView(
						title: title,
						userID: statistics.userID,
						entries: entries
					)
				} label: {
					HStack(spacing: 8) {
						PlaytimeEntryRow(entry: missingPlaytime) {
							Text("\(entries.count - maxCount) more", comment: "Shown at the bottom of the expandable playtime list when there are more entries available.")
								.foregroundStyle(.tint)
						}
						Image(systemName: "chevron.right")
							.font(.caption2.weight(.semibold))
							.foregroundStyle(.tertiary)
					}
					.padding(14)
					.contentShape(Rectangle())
				}
				.buttonStyle(.tactileRow)
				.reconGroupedRow(
					position: .bottom,
					radius: AppRadius.largeCard,
					colorScheme: colorScheme,
					dividerLeadingInset: 14,
					showsDivider: false
				)
			}
		}
	}
}

// MARK: - Full Player List (Flattened, Lazy)

@available(iOS 16.0, *)
private struct PlaytimeFullPlayerListView: View {
	let title: String
	let userID: User.ID
	let entries: [(key: User.ID, value: Playtime.Entry)]
	
	@State private var selectedPlayer: SelectedPlayer?
	@Environment(\.colorScheme) private var colorScheme
	
	private struct SelectedPlayer: Identifiable {
		let id: User.ID
		let matches: [CompetitiveUpdate]
	}
	
	var body: some View {
		ScrollView {
			LazyVStack(spacing: 0) {
				let count = entries.count
				ForEach(entries.indexed(), id: \.element.key) { index, item in
					Button {
						selectedPlayer = SelectedPlayer(id: item.key, matches: item.value.games)
					} label: {
						HStack(spacing: 8) {
							PlaytimeEntryRow(entry: item.value) {
								UserLabel(userID: item.key, shouldAutoUpdate: false)
							}
							Image(systemName: "chevron.right")
								.font(.caption2.weight(.semibold))
								.foregroundStyle(.tertiary)
						}
						.padding(14)
						.contentShape(Rectangle())
					}
					.buttonStyle(.tactileRow)
					.reconGroupedRow(
						position: .forIndex(index, count: count),
						radius: AppRadius.largeCard,
						colorScheme: colorScheme,
						dividerLeadingInset: 14
					)
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle(title)
		.navigationBarTitleDisplayMode(.inline)
		.navigationDestination(
			isPresented: Binding(
				get: { selectedPlayer != nil },
				set: { if !$0 { selectedPlayer = nil } }
			)
		) {
			if let selectedPlayer {
				FilteredMatchListView(userID: userID, otherID: selectedPlayer.id, matches: selectedPlayer.matches)
			}
		}
		.task {
			let ids = entries.map(\.key)
			if !ids.isEmpty {
				_ = await LocalDataProvider.shared.userManager.cachedObjects(for: ids)
			}
		}
	}
}

// MARK: - Precomputed Models & Isolated Chart

private struct PlaytimeChartBin: Identifiable, Equatable {
	var id: Date { date }
	let date: Date
	let hours: Double
}

private struct CachedPlaytimeData {
	var chartBins: [PlaytimeChartBin] = []
	var byQueue: [(key: QueueID?, value: Playtime.Entry)] = []
	var byMap: [(key: MapID, value: Playtime.Entry)] = []
	var byAgent: [(key: Agent.ID, value: Playtime.Entry)] = []
	var byPremade: [(key: User.ID, value: Playtime.Entry)] = []
	var byNonPremade: [(key: User.ID, value: Playtime.Entry)] = []
	
	static func buildBins(from matches: [MatchDetails], grouping: DateBinSize) -> [PlaytimeChartBin] {
		let calendar = Calendar.current
		var buckets: [Date: TimeInterval] = [:]
		for match in matches {
			let start = calendar.dateInterval(of: grouping.component, for: match.matchInfo.gameStart)?.start
				?? match.matchInfo.gameStart
			buckets[start, default: 0] += match.matchInfo.gameLength
		}
		return buckets
			.sorted { $0.key < $1.key }
			.map { PlaytimeChartBin(date: $0.key, hours: $0.value / Double(3600)) }
	}
	
	static func build(from statistics: Statistics, grouping: DateBinSize) -> Self {
		let playtime = statistics.playtime
		return Self(
			chartBins: buildBins(from: statistics.matches, grouping: grouping),
			byQueue: playtime.byQueue.sorted(),
			byMap: playtime.byMap.sorted(),
			byAgent: playtime.byAgent.sorted(),
			byPremade: playtime.byPremade.sorted(),
			byNonPremade: playtime.byNonPremade.sorted()
		)
	}
}

private struct PlaytimeEntryRow<Label: View>: View {
	var entry: Playtime.Entry
	@ViewBuilder var label: Label
	
	var body: some View {
		HStack {
			label.fontWeight(.medium)
			
			Spacer()
			
			VStack(alignment: .trailing, spacing: 4) {
				Stats.DurationLabel(duration: entry.time)
					.fontWeight(.medium)
				Text("\(entry.games.count) match(es)", comment: "Playtime Stats")
					.font(.caption)
					.foregroundStyle(.secondary)
			}
			.monospacedDigit()
			.fixedSize()
		}
	}
}

@available(iOS 16.0, *)
private struct PlaytimeChartCard: View, Equatable {
	let bins: [PlaytimeChartBin]
	let timeGrouping: DateBinSize
	
	var body: some View {
		Chart(bins) { bin in
			BarMark(
				x: .value("Day", bin.date, unit: timeGrouping.component),
				y: .value("Playtime", bin.hours)
			)
			.foregroundStyle(Color.valorantRed)
		}
		.chartYAxis {
			AxisMarks { value in
				if let hours = value.as(TimeInterval.self) {
					AxisValueLabel {
						let duration = Duration.seconds(Double(3600) * hours)
						Text(duration, format: .units(allowed: [.hours, .minutes], width: .narrow))
							.monospacedDigit()
					}
				}
				AxisTick()
				AxisGridLine()
			}
		}
	}
}

@available(iOS 16.0, *)
struct FilteredMatchListView: View {
	var userID: User.ID
	var otherID: User.ID
	var matches: [CompetitiveUpdate]
	let filter = MatchListFilter()
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 16) {
				VStack(spacing: 12) {
					ViewThatFits {
						HStack {
							UserLabel(userID: otherID, shouldAutoUpdate: false)
								.font(.subheadline.weight(.semibold))
							Capsule()
								.fill(Color.secondary.opacity(Double(0.25)))
								.frame(height: 1)
								.frame(minWidth: 20)
								.layoutPriority(-1)
							UserLabel(userID: userID, shouldAutoUpdate: false)
								.font(.subheadline.weight(.semibold))
						}
						
						VStack(spacing: 4) {
							UserLabel(userID: otherID, shouldAutoUpdate: false)
								.font(.subheadline.weight(.semibold))
								.frame(maxWidth: .infinity, alignment: .leading)
							UserLabel(userID: userID, shouldAutoUpdate: false)
								.font(.subheadline.weight(.semibold))
								.frame(maxWidth: .infinity, alignment: .trailing)
						}
					}
					
					Divider()
						.opacity(Double(0.25))
					
					NavigationLink {
						MatchListView(userID: otherID)
					} label: {
						HStack(spacing: 10) {
							Image(systemName: "person.fill")
								.font(.caption.weight(.bold))
								.foregroundStyle(.tint)
								.frame(width: 26, height: 26)
								.background {
									RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
										.fill(.tint)
										.opacity(Double(0.14))
								}
							
							Text("View Full Profile")
								.font(.subheadline.weight(.semibold))
								.foregroundStyle(.primary)
							
							Spacer()
							
							Image(systemName: "chevron.right")
								.font(.caption.weight(.semibold))
								.foregroundStyle(.tertiary)
						}
						.contentShape(Rectangle())
					}
					.buttonStyle(.reconCardPress)
				}
				.padding(14)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				
				VStack(alignment: .leading, spacing: 10) {
					ReconSectionHeader("Shared Matches", systemImage: "person.2.fill") {
						Text("\(matches.count)")
							.font(.caption.weight(.semibold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
					
					LazyVStack(spacing: 10) {
						ForEach(matches) { match in
							MatchCell(match: match, userID: userID, filter: filter, inList: false)
						}
					}
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle(Text("Shared Matches", comment: "Playtime Stats: title for view of matches in common with another player"))
		.navigationBarTitleDisplayMode(.inline)
	}
}

private extension Dictionary where Value == Playtime.Entry {
	func sorted() -> [(key: Key, value: Value)] {
		sorted { -$0.value.time } // descending
	}
}

@available(iOS 16.0, *)
extension PlaytimeView {
	init(statistics: Statistics) {
		self.init(
			statistics: statistics,
			timeGrouping: .smallestThatFits(statistics.matches.lazy.map(\.matchInfo.gameStart))
		)
	}
	
	static func overview(statistics: Statistics) -> some View {
		let grouping = DateBinSize.smallestThatFits(statistics.matches.lazy.map(\.matchInfo.gameStart))
		let bins = CachedPlaytimeData.buildBins(from: statistics.matches, grouping: grouping)
		return PlaytimeChartCard(bins: bins, timeGrouping: grouping)
			.equatable()
	}
}

#if DEBUG
@available(iOS 16.0, *)
struct PlaytimeView_Previews: PreviewProvider {
	static var previews: some View {
		PlaytimeView(statistics: PreviewData.statistics)
			.withToolbar()
		
		FilteredMatchListView(
			userID: PreviewData.pregameInfo.team.players[1].id,
			otherID: PreviewData.pregameInfo.team.players[0].id,
			matches: PreviewData.matchList.matches
		)
		.withToolbar()
		.previewDisplayName("Filtered Match List")
		.environmentObject(BookmarkList())
	}
}
#endif
