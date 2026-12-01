import SwiftUI
import AVKit
import ValorantAPI

struct LineupsView: View {
	@EnvironmentObject private var lineupsManager: LineupsManager
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var selectedMapName: String? = nil
	@State private var selectedAgentName: String? = nil
	@State private var side: LineupSide = .all
	@State private var sort: LineupSort = .top
	@State private var favoritesOnly = false
	@State private var search = ""
	@State private var reloadToken = 0
	
	private struct FilterKey: Equatable {
		let map: String?
		let agent: String?
		let side: LineupSide
		let favoritesOnly: Bool
		let reloadToken: Int
	}
	
	private var filterKey: FilterKey {
		FilterKey(
			map: selectedMapName,
			agent: selectedAgentName,
			side: side,
			favoritesOnly: favoritesOnly,
			reloadToken: reloadToken
		)
	}
	
	var body: some View {
		List {
			filterSection
			
			if favoritesOnly {
				guidesListSection(items: filtered(lineupsManager.favorites), header: "Saved Favorites")
			} else if lineupsManager.isLoading && lineupsManager.guides.isEmpty {
				Section {
					HStack {
						Spacer()
						ProgressView("Loading line-ups...")
						Spacer()
					}
					.padding(.vertical, 16)
				}
			} else if let errorMessage = lineupsManager.errorMessage {
				Section {
					VStack(alignment: .leading, spacing: 10) {
						Text("Unable to Load Guides")
							.font(.headline)
							.foregroundStyle(.orange)
						Text(errorMessage)
							.font(.caption)
							.foregroundStyle(.secondary)
						HStack(spacing: 12) {
							Button("Retry") {
								reloadToken &+= 1
							}
							Link("Open on Tricks.gg", destination: LineupGuide.siteURL)
						}
					}
					.padding(.vertical, 4)
				}
			} else {
				guidesListSection(items: filtered(lineupsManager.guides), header: "Line-Ups")
			}
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.searchable(text: $search, prompt: Text("Search line-ups, agents, or abilities"))
		.navigationTitle("Line-Ups")
		.toolbar {
			ToolbarItem(placement: .primaryAction) {
				Button {
					favoritesOnly.toggle()
				} label: {
					Image(systemName: favoritesOnly ? "heart.fill" : "heart")
						.foregroundStyle(favoritesOnly ? Color.accentColor : .primary)
				}
			}
		}
		.refreshable {
			await reload()
		}
		.task(id: filterKey) {
			guard !favoritesOnly else { return }
			await reload()
		}
		.onChange(of: sort) { newSort in
			lineupsManager.sortGuides(by: newSort)
		}
	}
	
	@ViewBuilder
	private var filterSection: some View {
		let maps = (assets?.maps.values.map(\.displayName) ?? []).uniqued().sorted()
		let agents = (assets?.agents.values.map(\.displayName) ?? []).uniqued().sorted()
		
		Section {
			ScrollView(.horizontal, showsIndicators: false) {
				HStack(spacing: 8) {
					Menu {
						Picker("Map", selection: $selectedMapName) {
							Text("All Maps").tag(String?.none)
							ForEach(maps, id: \.self) { name in
								Text(name).tag(Optional(name))
							}
						}
					} label: {
						filterPill(
							title: selectedMapName ?? String(localized: "All Maps"),
							systemImage: "map",
							isActive: selectedMapName != nil
						)
					}
					
					Menu {
						Picker("Agent", selection: $selectedAgentName) {
							Text("All Agents").tag(String?.none)
							ForEach(agents, id: \.self) { name in
								Text(name).tag(Optional(name))
							}
						}
					} label: {
						filterPill(
							title: selectedAgentName ?? String(localized: "All Agents"),
							systemImage: "person.fill",
							isActive: selectedAgentName != nil
						)
					}
					
					Menu {
						Picker("Side", selection: $side) {
							ForEach(LineupSide.allCases) { s in
								Text(s.displayName).tag(s)
							}
						}
					} label: {
						filterPill(
							title: side.displayName,
							systemImage: "arrow.left.arrow.right",
							isActive: side != .all
						)
					}
					
					Menu {
						Picker("Sort", selection: $sort) {
							ForEach(LineupSort.allCases) { s in
								Text(s.displayName).tag(s)
							}
						}
					} label: {
						filterPill(
							title: sort.displayName,
							systemImage: "arrow.up.arrow.down",
							isActive: false
						)
					}
					
					if selectedMapName != nil || selectedAgentName != nil || side != .all {
						Button {
							selectedMapName = nil
							selectedAgentName = nil
							side = .all
						} label: {
							Label("Reset", systemImage: "xmark.circle.fill")
								.font(.caption.weight(.semibold))
								.foregroundStyle(.secondary)
								.padding(.horizontal, 10)
								.padding(.vertical, 7)
								.background(Color.secondaryGroupedBackground, in: Capsule())
						}
						.buttonStyle(.plain)
					}
				}
				.padding(.vertical, 2)
			}
			.listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
			.listRowBackground(Color.clear)
		}
	}
	
	private func filterPill(title: String, systemImage: String, isActive: Bool) -> some View {
		HStack(spacing: 5) {
			Image(systemName: systemImage)
				.font(.caption2)
			Text(title)
				.lineLimit(1)
			Image(systemName: "chevron.down")
				.font(.caption2.weight(.semibold))
				.foregroundStyle(isActive ? Color.accentColor.opacity(0.8) : .secondary)
		}
		.font(.caption.weight(.semibold))
		.foregroundStyle(isActive ? Color.accentColor : Color.primary)
		.padding(.horizontal, 11)
		.padding(.vertical, 7)
		.background(
			isActive ? Color.accentColor.opacity(0.14) : Color.secondaryGroupedBackground,
			in: Capsule()
		)
		.overlay {
			Capsule()
				.strokeBorder(
					isActive ? Color.accentColor.opacity(0.35) : Color.cardBorder(for: colorScheme),
					lineWidth: 0.5
				)
		}
	}
	
	@ViewBuilder
	private func guidesListSection(items: [LineupGuide], header: String) -> some View {
		Section {
			if items.isEmpty {
				Text(favoritesOnly ? "No saved favorite line-ups yet." : "No line-ups matched your current filter.")
					.foregroundStyle(.secondary)
			} else {
				ForEach(items) { guide in
					NavigationLink {
						LineupPlayerView(guide: guide)
					} label: {
						HStack(spacing: 12) {
							if let url = guide.imageURL {
								AsyncImage(url: url) { phase in
									switch phase {
									case .success(let image):
										image.resizable().scaledToFill()
									default:
										Color.tertiaryGroupedBackground
									}
								}
								.frame(width: 84, height: 50)
								.clipShape(RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
							}
							
							VStack(alignment: .leading, spacing: 4) {
								Text(guide.title)
									.font(.subheadline.weight(.semibold))
									.lineLimit(2)
								
								HStack(spacing: 6) {
									if let agent = guide.agent {
										Text(agent.capitalized)
									}
									if let side = guide.side {
										Text("• \(side.capitalized)")
									}
									if let ability = guide.ability {
										Text("• \(ability.capitalized)")
									}
								}
								.font(.caption2)
								.foregroundStyle(.secondary)
								.lineLimit(1)
								
								HStack(spacing: 8) {
									if let views = guide.views {
										Text("\(views.formatted()) views")
									}
									if let votes = guide.votes {
										Text("• \(votes.formatted()) votes")
									}
								}
								.font(.caption2)
								.foregroundStyle(.tertiary)
								.monospacedDigit()
							}
							
							Spacer()
							
							if lineupsManager.isFavorite(guide) {
								Image(systemName: "heart.fill")
									.font(.caption)
									.foregroundStyle(Color.accentColor)
							}
						}
						.padding(.vertical, 3)
					}
				}
			}
		} header: {
			Text("\(header) (\(items.count))")
				.monospacedDigit()
		}
	}
	
	private func filtered(_ list: [LineupGuide]) -> [LineupGuide] {
		let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !query.isEmpty else { return list }
		return list.filter {
			$0.title.localizedCaseInsensitiveContains(query)
				|| ($0.agent?.localizedCaseInsensitiveContains(query) == true)
				|| ($0.map?.localizedCaseInsensitiveContains(query) == true)
				|| ($0.ability?.localizedCaseInsensitiveContains(query) == true)
				|| ($0.difficulty?.localizedCaseInsensitiveContains(query) == true)
		}
	}
	
	private func reload() async {
		await lineupsManager.fetchGuides(
			mapKey: selectedMapName,
			agentKey: selectedAgentName,
			side: side,
			sort: sort
		)
	}
}

struct LineupPlayerView: View {
	var guide: LineupGuide
	
	@EnvironmentObject private var lineupsManager: LineupsManager
	@Environment(\.colorScheme) private var colorScheme
	@State private var player: AVPlayer?
	
	var body: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 14) {
				if let videoURL = guide.videoURL {
					VideoPlayer(player: player)
						.aspectRatio(16/9, contentMode: .fit)
						.clipShape(RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
						.onAppear {
							let avPlayer = AVPlayer(url: videoURL)
							self.player = avPlayer
							avPlayer.play()
						}
						.onDisappear {
							player?.pause()
							player = nil
						}
				} else {
					VStack(spacing: 8) {
						Image(systemName: "video.slash")
							.font(.largeTitle)
							.foregroundStyle(.secondary)
						Text("Stream URL unavailable")
							.font(.subheadline)
							.foregroundStyle(.secondary)
					}
					.frame(maxWidth: .infinity)
					.frame(height: 200)
					.background(
						Color.secondaryGroupedBackground,
						in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
					)
					.cardStroke(AppRadius.nested, colorScheme: colorScheme)
				}
				
				VStack(alignment: .leading, spacing: 6) {
					Text(guide.title)
						.font(.title3.bold())
					
					if guide.views != nil || guide.votes != nil {
						HStack(spacing: 8) {
							if let views = guide.views {
								Text("\(views.formatted()) views")
							}
							if let votes = guide.votes {
								Text("• \(votes.formatted()) votes")
							}
						}
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.monospacedDigit()
					}
					
					ScrollView(.horizontal, showsIndicators: false) {
						HStack(spacing: 8) {
							if let map = guide.map { badge(map.capitalized) }
							if let agent = guide.agent { badge(agent.capitalized) }
							if let side = guide.side { badge(side.capitalized) }
							if let ability = guide.ability { badge(ability.capitalized) }
							if let difficulty = guide.difficulty { badge(difficulty.capitalized) }
						}
					}
				}
				.padding(.horizontal, 4)
				
				Link(destination: LineupGuide.siteURL) {
					Label("Open on Tricks.gg", systemImage: "safari")
						.frame(maxWidth: .infinity)
						.padding()
						.background(
							Color.secondaryGroupedBackground,
							in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
						)
						.cardStroke(AppRadius.nested, colorScheme: colorScheme)
				}
			}
			.padding()
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Line-Up")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .primaryAction) {
				Button {
					lineupsManager.toggleFavorite(guide)
				} label: {
					Image(systemName: lineupsManager.isFavorite(guide) ? "heart.fill" : "heart")
						.foregroundStyle(lineupsManager.isFavorite(guide) ? Color.accentColor : .primary)
				}
			}
		}
	}
	
	private func badge(_ text: String) -> some View {
		Text(text)
			.font(.caption.weight(.semibold))
			.padding(.horizontal, 10)
			.padding(.vertical, 4)
			.background(Color.secondaryGroupedBackground, in: Capsule())
			.overlay {
				Capsule()
					.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.5)
			}
	}
}

private extension Array where Element: Hashable {
	func uniqued() -> [Element] {
		var seen = Set<Element>()
		return filter { seen.insert($0).inserted }
	}
}