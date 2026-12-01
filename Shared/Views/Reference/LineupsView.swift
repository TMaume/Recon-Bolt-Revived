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
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 16) {
				filterSection
				
				if favoritesOnly {
					guidesListSection(items: filtered(lineupsManager.favorites), header: "Saved Favorites")
				} else if lineupsManager.isLoading && lineupsManager.guides.isEmpty {
					VStack(spacing: 10) {
						ProgressView()
						Text("Loading line-ups...")
							.font(.subheadline)
							.foregroundStyle(.secondary)
					}
					.frame(maxWidth: .infinity)
					.padding(.vertical, 32)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				} else if let errorMessage = lineupsManager.errorMessage {
					VStack(alignment: .leading, spacing: 12) {
						HStack(spacing: 10) {
							Image(systemName: "exclamationmark.triangle.fill")
								.foregroundStyle(.orange)
							Text("Unable to Load Guides")
								.font(.headline)
						}
						
						Text(errorMessage)
							.font(.caption)
							.foregroundStyle(.secondary)
						
						HStack(spacing: 10) {
							Button {
								reloadToken &+= 1
							} label: {
								Text("Retry")
									.font(.subheadline.weight(.semibold))
									.foregroundStyle(.white)
									.padding(.horizontal, 14)
									.padding(.vertical, 8)
									.background(Color.accentColor, in: Capsule())
							}
							.buttonStyle(.reconCardPress)
							
							Link(destination: LineupGuide.siteURL) {
								Text("Open on Tricks.gg")
									.font(.subheadline.weight(.semibold))
									.foregroundStyle(Color.accentColor)
									.padding(.horizontal, 14)
									.padding(.vertical, 8)
									.background(Color.accentColor.opacity(0.14), in: Capsule())
							}
							.buttonStyle(.reconCardPress)
						}
					}
					.frame(maxWidth: .infinity, alignment: .leading)
					.padding(16)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: .orange)
				} else {
					guidesListSection(items: filtered(lineupsManager.guides), header: "Line-Ups")
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.searchable(text: $search, prompt: Text("Search line-ups, agents, or abilities"))
		.navigationTitle("Line-Ups")
		.navigationBarTitleDisplayMode(.inline)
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
							.overlay {
								Capsule()
									.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.75)
							}
					}
					.buttonStyle(.reconCardPress)
				}
			}
			.padding(.vertical, 2)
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
					lineWidth: 0.75
				)
		}
	}
	
	@ViewBuilder
	private func guidesListSection(items: [LineupGuide], header: LocalizedStringKey) -> some View {
		VStack(alignment: .leading, spacing: 10) {
			ReconSectionHeader(header, systemImage: "location.north.line") {
				Text("\(items.count)")
					.font(.caption.weight(.bold).monospacedDigit())
					.foregroundStyle(.secondary)
			}
			
			if items.isEmpty {
				VStack(spacing: 6) {
					Text(favoritesOnly ? "No saved favorite line-ups yet." : "No line-ups matched your current filter.")
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.multilineTextAlignment(.center)
				}
				.frame(maxWidth: .infinity)
				.padding(24)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			} else {
				LazyVStack(spacing: 10) {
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
									.frame(width: 96, height: 60)
									.clipShape(RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
									.overlay {
										Image(systemName: "play.circle.fill")
											.font(.title3)
											.foregroundStyle(.white)
											.shadow(color: .black.opacity(0.5), radius: 4, y: 1)
									}
								}
								
								VStack(alignment: .leading, spacing: 5) {
									Text(guide.title)
										.font(.subheadline.weight(.bold))
										.foregroundStyle(.primary)
										.lineLimit(2)
										.multilineTextAlignment(.leading)
									
									HStack(spacing: 6) {
										if let agent = guide.agent {
											Text(agent.capitalized)
												.font(.caption2.weight(.semibold))
												.padding(.horizontal, 6)
												.padding(.vertical, 2)
												.background(Color.tertiaryGroupedBackground, in: Capsule())
										}
										if let side = guide.side {
											let isAtk = side.localizedCaseInsensitiveContains("attack")
											Text(side.capitalized)
												.font(.caption2.weight(.bold))
												.foregroundStyle(isAtk ? Color.valorantRed : Color.valorantPositive)
												.padding(.horizontal, 6)
												.padding(.vertical, 2)
												.background((isAtk ? Color.valorantRed : Color.valorantPositive).opacity(0.14), in: Capsule())
										}
										if let ability = guide.ability {
											Text(ability.capitalized)
												.font(.caption2)
												.foregroundStyle(.secondary)
												.lineLimit(1)
										}
									}
									
									HStack(spacing: 8) {
										if let views = guide.views {
											Text("\(views.formatted()) views")
										}
										if let votes = guide.votes {
											Text("· \(votes.formatted()) votes")
										}
									}
									.font(.caption2.monospacedDigit())
									.foregroundStyle(.tertiary)
								}
								
								Spacer(minLength: 4)
								
								VStack(alignment: .trailing, spacing: 8) {
									if lineupsManager.isFavorite(guide) {
										Image(systemName: "heart.fill")
											.font(.caption)
											.foregroundStyle(Color.accentColor)
									}
									Image(systemName: "chevron.right")
										.font(.caption2.weight(.semibold))
										.foregroundStyle(.tertiary)
								}
							}
							.padding(12)
							.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
						}
						.buttonStyle(.reconCardPress)
					}
				}
			}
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
			VStack(alignment: .leading, spacing: 16) {
				if let videoURL = guide.videoURL {
					VideoPlayer(player: player)
						.aspectRatio(16/9, contentMode: .fit)
						.clipShape(RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
						.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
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
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				}
				
				VStack(alignment: .leading, spacing: 10) {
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
							if let side = guide.side {
								let isAtk = side.localizedCaseInsensitiveContains("attack")
								badge(side.capitalized, tint: isAtk ? .valorantRed : .valorantPositive)
							}
							if let ability = guide.ability { badge(ability.capitalized) }
							if let difficulty = guide.difficulty { badge(difficulty.capitalized) }
						}
					}
				}
				.padding(14)
				.frame(maxWidth: .infinity, alignment: .leading)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				
				Link(destination: LineupGuide.siteURL) {
					HStack {
						Label("Open on Tricks.gg", systemImage: "safari")
							.font(.body.weight(.semibold))
							.foregroundStyle(Color.accentColor)
						Spacer()
						Image(systemName: "arrow.up.right")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.secondary)
					}
					.padding(14)
					.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
				}
				.buttonStyle(.reconCardPress)
			}
			.padding(16)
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
	
	private func badge(_ text: String, tint: Color? = nil) -> some View {
		Text(text)
			.font(.caption.weight(.semibold))
			.foregroundStyle(tint ?? .primary)
			.padding(.horizontal, 10)
			.padding(.vertical, 5)
			.background((tint ?? Color.tertiaryGroupedBackground).opacity(tint != nil ? 0.14 : 1.0), in: Capsule())
	}
}

private extension Array where Element: Hashable {
	func uniqued() -> [Element] {
		var seen = Set<Element>()
		return filter { seen.insert($0).inserted }
	}
}