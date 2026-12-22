import ReconBoltWidgetCore
import SwiftUI

enum LineupsDisplayMode: String, CaseIterable, Identifiable {
	case list = "List"
	case map = "Map"

	var id: String { rawValue }

	var localizedTitle: String {
		switch self {
		case .list: return String(localized: "List")
		case .map: return String(localized: "Map")
		}
	}

	var icon: String {
		switch self {
		case .list: return "list.bullet"
		case .map: return "map.fill"
		}
	}
}

struct LineupsErrorStateCard: View {
	let errorMessage: String
	let onRetry: () -> Void

	@Environment(\.colorScheme) private var colorScheme

	var body: some View {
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
				Button(action: onRetry) {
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
						.background(Color.accentColor.opacity(Double(0.14)), in: Capsule())
				}
				.buttonStyle(.reconCardPress)
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(16)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: .orange)
	}
}

struct LineupsMapHUD: View {
	let clusterCount: Int
	let mappableCount: Int
	let currentZoom: CGFloat
	let isLoading: Bool
	let selectedCluster: LineupMapCluster?
	let pinColor: (LineupSide) -> Color
	let onOpenCluster: (LineupMapCluster) -> Void
	let onResetZoom: () -> Void
	let onZoomIn: () -> Void
	let onZoomOut: () -> Void

	var body: some View {
		VStack {
			HStack(spacing: 8) {
				HStack(spacing: 6) {
					if isLoading {
						ProgressView()
							.controlSize(.mini)
							.tint(.white)
					} else {
						Image(systemName: "mappin.and.ellipse")
							.font(.caption2.weight(.bold))
							.foregroundStyle(Color.accentColor)
					}
					Text("\(clusterCount) spots · \(mappableCount) line-ups")
						.font(.caption2.weight(.semibold).monospacedDigit())
						.foregroundStyle(.white)
				}
				.padding(.horizontal, 10)
				.padding(.vertical, 6)
				.background(.black.opacity(Double(0.68)), in: Capsule())
				.overlay(Capsule().strokeBorder(.white.opacity(Double(0.14)), lineWidth: 0.75))

				Spacer()

				if currentZoom > 1.05 {
					Button(action: onResetZoom) {
						Text("\(String(format: "%.1f", currentZoom))× Reset")
							.font(.caption2.weight(.bold).monospacedDigit())
							.foregroundStyle(.white)
							.padding(.horizontal, 9)
							.padding(.vertical, 5)
							.background(.black.opacity(Double(0.68)), in: Capsule())
							.overlay(Capsule().strokeBorder(.white.opacity(Double(0.18)), lineWidth: 0.75))
					}
					.buttonStyle(.plain)
				}
			}
			.padding(10)

			Spacer()

			HStack(alignment: .bottom) {
				if let activeCluster = selectedCluster {
					Button {
						onOpenCluster(activeCluster)
					} label: {
						HStack(spacing: 8) {
							Circle()
								.fill(pinColor(activeCluster.dominantSide))
								.frame(width: 9, height: 9)
							Text(
								activeCluster.count == 1
									? (activeCluster.lineups.first?.title ?? String(localized: "Open Line-Up"))
									: String(localized: "Open \(activeCluster.count) Line-Ups")
							)
							.font(.caption.weight(.bold))
							.foregroundStyle(.white)
							.lineLimit(1)
							Image(systemName: "chevron.up")
								.font(.caption2.weight(.bold))
								.foregroundStyle(.white.opacity(Double(0.7)))
						}
						.padding(.horizontal, 12)
						.padding(.vertical, 9)
						.background(.ultraThinMaterial, in: Capsule())
						.overlay(Capsule().strokeBorder(.white.opacity(Double(0.2)), lineWidth: 0.75))
					}
					.buttonStyle(.plain)
				}

				Spacer()

				VStack(spacing: 6) {
					zoomControlButton(systemName: "plus", action: onZoomIn)
					zoomControlButton(systemName: "minus", action: onZoomOut)
				}
			}
			.padding(10)
		}
	}

	private func zoomControlButton(systemName: String, action: @escaping () -> Void) -> some View {
		Button(action: action) {
			Image(systemName: systemName)
				.font(.system(size: 13, weight: .bold))
				.foregroundStyle(.white)
				.frame(width: 34, height: 34)
				.background(.black.opacity(Double(0.68)), in: Circle())
				.overlay(Circle().strokeBorder(.white.opacity(Double(0.18)), lineWidth: 0.75))
		}
		.buttonStyle(.plain)
	}
}

struct LineupsClusterSheet: View {
	let mapName: String
	let cluster: LineupMapCluster

	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.verticalSizeClass) private var verticalSizeClass
	@EnvironmentObject private var lineupsManager: LineupsManager

	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(alignment: .leading, spacing: 10) {
					summaryBanner

					if verticalSizeClass == .compact {
						LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
							ForEach(cluster.lineups) { guide in
								NavigationLink {
									LineupPlayerView(guide: guide)
								} label: {
									LineupGuideRowCard(guide: guide, isFavorite: lineupsManager.isFavorite(guide))
								}
								.buttonStyle(.reconCardPress)
							}
						}
					} else {
						LazyVStack(alignment: .leading, spacing: 10) {
							ForEach(cluster.lineups) { guide in
								NavigationLink {
									LineupPlayerView(guide: guide)
								} label: {
									LineupGuideRowCard(guide: guide, isFavorite: lineupsManager.isFavorite(guide))
								}
								.buttonStyle(.reconCardPress)
							}
						}
					}
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle("\(cluster.count) Line-Ups")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .topBarLeading) {
					Button("Done") { dismiss() }
						.fontWeight(.semibold)
				}
			}
		}
	}

	private var summaryBanner: some View {
		HStack(spacing: 8) {
			Image(systemName: "scope")
				.font(.subheadline.weight(.bold))
				.foregroundStyle(Color.accentColor)
			VStack(alignment: .leading, spacing: 2) {
				Text("\(mapName) Target")
					.font(.subheadline.weight(.bold))
				if !cluster.distinctAgents.isEmpty {
					Text(cluster.distinctAgents.joined(separator: " · "))
						.font(.caption)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
			}
			Spacer()
		}
		.padding(12)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
	}

	static func localizedSideName(_ rawSide: String) -> String {
		if rawSide.localizedCaseInsensitiveCompare("attack") == .orderedSame {
			return String(localized: "Attack")
		}
		if rawSide.localizedCaseInsensitiveCompare("defense") == .orderedSame {
			return String(localized: "Defense")
		}
		return rawSide.capitalized
	}
}

struct LineupGuideRowCard: View {
	let guide: LineupGuide
	let isFavorite: Bool

	@Environment(\.colorScheme) private var colorScheme

	var body: some View {
		HStack(spacing: 12) {
			if let url = guide.listThumbnailURL {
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
						.shadow(color: .black.opacity(Double(0.5)), radius: 4, y: 1)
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
						Text(Self.localizedSideName(side))
							.font(.caption2.weight(.bold))
							.foregroundStyle(isAtk ? Color.valorantRed : Color.valorantPositive)
							.padding(.horizontal, 6)
							.padding(.vertical, 2)
							.background((isAtk ? Color.valorantRed : Color.valorantPositive).opacity(Double(0.14)), in: Capsule())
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
				if isFavorite {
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

	static func localizedSideName(_ rawSide: String) -> String {
		if rawSide.localizedCaseInsensitiveCompare("attack") == .orderedSame {
			return String(localized: "Attack")
		}
		if rawSide.localizedCaseInsensitiveCompare("defense") == .orderedSame {
			return String(localized: "Defense")
		}
		return rawSide.capitalized
	}
}

struct LineupTrajectoryMiniMapCard: View {
	let guide: LineupGuide

	@State private var mapImage: UIImage?
	@Environment(\.colorScheme) private var colorScheme

	var body: some View {
		if let mapName = LineupsManager.canonicalTricksMapName(for: guide.map),
		   let start = guide.startPosition,
		   let end = guide.endPosition {
			VStack(alignment: .leading, spacing: 10) {
				ReconSectionHeader("Lineup Position", systemImage: "map.fill") {
					HStack(spacing: 10) {
						legendDot(color: Color(red: 0.13, green: 0.99, blue: 0.78), label: "Stand")
						legendDot(color: .valorantRed, label: "Land")
					}
				}

				GeometryReader { proxy in
					let side = min(proxy.size.width, proxy.size.height)
					ZStack {
						Color(red: 0.05, green: 0.07, blue: 0.10)
						if let mapImage {
							Image(uiImage: mapImage)
								.resizable()
								.scaledToFit()
						} else {
							ProgressView()
								.tint(.white)
						}

						Canvas { context, size in
							let len = min(size.width, size.height)
							var path = Path()
							path.move(to: CGPoint(x: CGFloat(start.x) / 100 * len, y: CGFloat(start.y) / 100 * len))
							for waypoint in guide.pathPoints {
								path.addLine(to: CGPoint(x: CGFloat(waypoint.x) / 100 * len, y: CGFloat(waypoint.y) / 100 * len))
							}
							path.addLine(to: CGPoint(x: CGFloat(end.x) / 100 * len, y: CGFloat(end.y) / 100 * len))
							context.stroke(
								path,
								with: .color(Color.valorantGold),
								style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round, dash: [6, 4])
							)
						}

						Circle()
							.fill(Color(red: 0.13, green: 0.99, blue: 0.78))
							.frame(width: 13, height: 13)
							.overlay(Circle().strokeBorder(.white, lineWidth: 2))
							.position(x: CGFloat(start.x) / 100 * side, y: CGFloat(start.y) / 100 * side)

						Circle()
							.fill(Color.valorantRed)
							.frame(width: 14, height: 14)
							.overlay(Circle().strokeBorder(.white, lineWidth: 2))
							.position(x: CGFloat(end.x) / 100 * side, y: CGFloat(end.y) / 100 * side)
					}
					.frame(width: side, height: side)
				}
				.aspectRatio(1, contentMode: .fit)
				.clipShape(RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
				.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
			}
			.task(id: mapName) {
				mapImage = await TricksMapImageLoader.shared.loadMapImage(for: mapName)
			}
		}
	}

	private func legendDot(color: Color, label: LocalizedStringKey) -> some View {
		HStack(spacing: 4) {
			Circle()
				.fill(color)
				.frame(width: 7, height: 7)
			Text(label)
				.font(.caption2.weight(.semibold))
				.foregroundStyle(.secondary)
		}
	}
}

struct LineupFilterBar: View {
	let displayMode: LineupsDisplayMode
	@Binding var selectedMapName: String?
	@Binding var selectedAgentName: String?
	@Binding var side: LineupSide
	@Binding var sort: LineupSort
	var isCompactVertical: Bool = false

	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme

	var body: some View {
		let assetMaps = assets?.maps.values.compactMap { LineupsManager.canonicalTricksMapName(for: $0.displayName) } ?? []
		let maps = Array(Set(LineupsManager.supportedTricksMaps + assetMaps)).sorted()
		let agents = Array(Set(assets?.agents.values.map(\.displayName) ?? [])).sorted()

		if isCompactVertical {
			LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)], spacing: 6) {
				filterMenus(maps: maps, agents: agents, expandWidth: true)
			}
		} else {
			ScrollView(.horizontal, showsIndicators: false) {
				HStack(spacing: 8) {
					filterMenus(maps: maps, agents: agents, expandWidth: false)
				}
				.padding(.vertical, 2)
			}
		}
	}

	@ViewBuilder
	private func filterMenus(maps: [String], agents: [String], expandWidth: Bool) -> some View {
		Menu {
			Picker("Map", selection: $selectedMapName) {
				if displayMode == .list {
					Text("All Maps").tag(String?.none)
				}
				ForEach(maps, id: \.self) { name in
					Text(name).tag(Optional(name))
				}
			}
		} label: {
			filterPill(
				title: selectedMapName ?? String(localized: "All Maps"),
				systemImage: "map",
				isActive: selectedMapName != nil,
				expandWidth: expandWidth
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
				isActive: selectedAgentName != nil,
				expandWidth: expandWidth
			)
		}

		Menu {
			Picker("Side", selection: $side) {
				ForEach(LineupSide.allCases) { sideOption in
					Text(sideOption.displayName).tag(sideOption)
				}
			}
		} label: {
			filterPill(
				title: side.displayName,
				systemImage: "arrow.left.arrow.right",
				isActive: side != .all,
				expandWidth: expandWidth
			)
		}

		Menu {
			Picker("Sort", selection: $sort) {
				ForEach(LineupSort.allCases) { sortOption in
					Text(sortOption.displayName).tag(sortOption)
				}
			}
		} label: {
			filterPill(
				title: sort.displayName,
				systemImage: "arrow.up.arrow.down",
				isActive: false,
				expandWidth: expandWidth
			)
		}

		if (displayMode == .list && selectedMapName != nil) || selectedAgentName != nil || side != .all {
			Button {
				if displayMode == .list {
					selectedMapName = nil
				}
				selectedAgentName = nil
				side = .all
			} label: {
				Label("Reset", systemImage: "xmark.circle.fill")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
					.frame(maxWidth: expandWidth ? .infinity : nil)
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

	private func filterPill(title: String, systemImage: String, isActive: Bool, expandWidth: Bool) -> some View {
		HStack(spacing: expandWidth ? 3 : 5) {
			Image(systemName: systemImage)
				.font(.caption2)
			Text(title)
				.lineLimit(1)
				.minimumScaleFactor(0.75)
			if expandWidth {
				Spacer(minLength: 2)
			}
			Image(systemName: "chevron.down")
				.font(.caption2.weight(.semibold))
				.foregroundStyle(isActive ? Color.accentColor.opacity(Double(0.8)) : .secondary)
		}
		.font(.caption.weight(.semibold))
		.foregroundStyle(isActive ? Color.accentColor : Color.primary)
		.frame(maxWidth: expandWidth ? .infinity : nil)
		.padding(.horizontal, expandWidth ? 8 : 10)
		.padding(.vertical, 7)
		.background(
			isActive ? Color.accentColor.opacity(Double(0.14)) : Color.secondaryGroupedBackground,
			in: Capsule()
		)
		.overlay {
			Capsule()
				.strokeBorder(
					isActive ? Color.accentColor.opacity(Double(0.35)) : Color.cardBorder(for: colorScheme),
					lineWidth: 0.75
				)
		}
	}
}
