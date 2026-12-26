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
	
	var statistics: Statistics
	
	@State var timeGrouping = DateBinSize.day
	@State private var expandedSections: Set<CollapsibleSection> = [.queue]
	@Environment(\.colorScheme) private var colorScheme
	
	private var playtime: Playtime { statistics.playtime }
	
	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 18) {
				cardSection(title: String(localized: "Over Time", comment: "Playtime Stats: section")) {
					VStack(spacing: 12) {
						ChartOverTime(statistics: statistics, timeGrouping: timeGrouping)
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
				}
				
				cardSection(title: String(localized: "Overall", comment: "Playtime Stats: section")) {
					Row(entry: playtime.total) {
						Text("Total Playtime")
					}
					.padding(14)
				}
				
				let byQueue = playtime.byQueue.sorted()
				if !byQueue.isEmpty {
					collapsibleCardSection(
						section: .queue,
						title: String(localized: "By Queue", comment: "Playtime Stats: section"),
						count: byQueue.count
					) {
						ForEach(byQueue.indexed(), id: \.element.key) { index, item in
							Row(entry: item.value) {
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
							
							if index < byQueue.endIndex - 1 {
								Divider().opacity(Double(0.22)).padding(.leading, 14)
							}
						}
					}
				}
				
				let byMap = playtime.byMap.sorted()
				if !byMap.isEmpty {
					collapsibleCardSection(
						section: .map,
						title: String(localized: "By Map", comment: "Playtime Stats: section"),
						count: byMap.count
					) {
						ForEach(byMap.indexed(), id: \.element.key) { index, item in
							Row(entry: item.value) {
								HStack(spacing: 10) {
									MapImage.splash(item.key, bucket: .icon)
										.aspectRatio(contentMode: .fill)
										.frame(width: 40, height: 26)
										.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
									MapImage.LabelText(mapID: item.key)
								}
							}
							.padding(14)
							
							if index < byMap.endIndex - 1 {
								Divider().opacity(Double(0.22)).padding(.leading, 64)
							}
						}
					}
				}
				
				let byAgent = playtime.byAgent.sorted()
				if !byAgent.isEmpty {
					collapsibleCardSection(
						section: .agent,
						title: String(localized: "By Agent", comment: "Playtime Stats: section"),
						count: byAgent.count
					) {
						ForEach(byAgent.indexed(), id: \.element.key) { index, item in
							Row(entry: item.value) {
								HStack(spacing: 10) {
									AgentImage.icon(item.key, teamID: nil)
										.frame(width: 28, height: 28)
										.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
									AgentLabel(agent: item.key)
								}
							}
							.padding(14)
							
							if index < byAgent.endIndex - 1 {
								Divider().opacity(Double(0.22)).padding(.leading, 52)
							}
						}
					}
				}
				
				ExpandableCard(
					title: String(localized: "By Premade Teammate", comment: "Playtime Stats: section/title"),
					entries: playtime.byPremade.sorted(),
					maxCount: 5,
					emptyPlaceholder: "No games played with premade teammates."
				) { teammate, entry in
					NavigationLink {
						FilteredMatchListView(userID: statistics.userID, otherID: teammate, matches: entry.games)
					} label: {
						HStack(spacing: 8) {
							Row(entry: entry) {
								UserLabel(userID: teammate)
							}
							Image(systemName: "chevron.right")
								.font(.caption2.weight(.semibold))
								.foregroundStyle(.tertiary)
						}
						.padding(14)
						.contentShape(Rectangle())
					}
					.buttonStyle(.tactileRow)
				}
				
				ExpandableCard(
					title: String(localized: "By Non-Premade Player", comment: "Playtime Stats: section/title"),
					entries: playtime.byNonPremade.sorted(),
					maxCount: 3,
					emptyPlaceholder: "No non-premade players encountered repeatedly. (Un)lucky you!"
				) { player, entry in
					NavigationLink {
						FilteredMatchListView(userID: statistics.userID, otherID: player, matches: entry.games)
					} label: {
						HStack(spacing: 8) {
							Row(entry: entry) {
								UserLabel(userID: player)
							}
							Image(systemName: "chevron.right")
								.font(.caption2.weight(.semibold))
								.foregroundStyle(.tertiary)
						}
						.padding(14)
						.contentShape(Rectangle())
					}
					.buttonStyle(.tactileRow)
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Playtime")
		.navigationBarTitleDisplayMode(.inline)
	}
	
	private func cardSection<Content: View>(
		title: String,
		@ViewBuilder content: () -> Content
	) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader(LocalizedStringKey(title), systemImage: "clock.fill")
			
			VStack(spacing: 0) {
				content()
			}
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
	
	private func collapsibleCardSection<Content: View>(
		section: CollapsibleSection,
		title: String,
		count: Int,
		@ViewBuilder content: () -> Content
	) -> some View {
		let isExpanded = expandedSections.contains(section)
		return VStack(spacing: 0) {
			Button {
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
			
			if isExpanded {
				Divider().opacity(Double(0.25))
				content()
			}
		}
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	private struct ExpandableCard<Key: Hashable, RowContent: View>: View {
		var title: String
		var entries: [(key: Key, value: Playtime.Entry)]
		var maxCount: Int
		var emptyPlaceholder: LocalizedStringKey
		@ViewBuilder var row: (Key, Playtime.Entry) -> RowContent
		@Environment(\.colorScheme) private var colorScheme
		
		var body: some View {
			VStack(alignment: .leading, spacing: 8) {
				ReconSectionHeader(LocalizedStringKey(title), systemImage: "person.2.fill")
				
				VStack(spacing: 0) {
					if entries.isEmpty {
						Text(emptyPlaceholder)
							.font(.subheadline)
							.foregroundStyle(.secondary)
							.frame(maxWidth: .infinity, alignment: .leading)
							.padding(14)
					} else {
						let visible = entries.prefix(maxCount)
						ForEach(visible.indexed(), id: \.element.key) { index, item in
							row(item.key, item.value)
							if index < visible.endIndex - 1 || entries.count > maxCount {
								Divider().opacity(Double(0.22)).padding(.leading, 14)
							}
						}
						if entries.count > maxCount {
							NavigationLink {
								ScrollView {
									LazyVStack(spacing: 0) {
										ForEach(entries.indexed(), id: \.element.key) { index, item in
											row(item.key, item.value)
											if index < entries.endIndex - 1 {
												Divider().opacity(Double(0.22)).padding(.leading, 14)
											}
										}
									}
									.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
									.padding(.horizontal, 16)
									.padding(.vertical, 12)
								}
								.background(Color.groupedBackground.ignoresSafeArea())
								.navigationTitle(title)
								.navigationBarTitleDisplayMode(.inline)
							} label: {
								let missingPlaytime: Playtime.Entry = entries
									.dropFirst(maxCount)
									.lazy
									.map(\.value)
									.reduce(.init(), +)
								HStack(spacing: 8) {
									Row(entry: missingPlaytime) {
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
						}
					}
				}
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
		}
	}
	
	private struct Row<Label: View>: View {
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
	
	struct ChartOverTime: View {
		var statistics: Statistics
		var timeGrouping: DateBinSize
		
		var body: some View {
			Chart(statistics.matches) { match in
				BarMark(
					x: .value("Day", match.matchInfo.gameStart, unit: timeGrouping.component),
					y: .value("Playtime", match.matchInfo.gameLength / Double(3600))
				)
				.foregroundStyle(Color.valorantRed)
			}
			.chartYAxis {
				// .stride(by: .hour) just left me with empty content for some reason, so now i'm just quantizing to hours first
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
							UserLabel(userID: otherID)
								.font(.subheadline.weight(.semibold))
							Capsule()
								.fill(Color.secondary.opacity(Double(0.25)))
								.frame(height: 1)
								.frame(minWidth: 20)
								.layoutPriority(-1)
							UserLabel(userID: userID)
								.font(.subheadline.weight(.semibold))
						}
						
						VStack(spacing: 4) {
							UserLabel(userID: otherID)
								.font(.subheadline.weight(.semibold))
								.frame(maxWidth: .infinity, alignment: .leading)
							UserLabel(userID: userID)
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
	
	static func overview(statistics: Statistics) -> ChartOverTime? {
		.init(
			statistics: statistics,
			timeGrouping: .smallestThatFits(statistics.matches.lazy.map(\.matchInfo.gameStart))
		)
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
