import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct StatsMapHeatmapEntry: Identifiable, Equatable {
	var id: MapID { mapID }
	let mapID: MapID
	let mapName: String
	let matchesCount: Int
	let killPoints: [CGPoint]
	let deathPoints: [CGPoint]
	let topKillCallout: String?
	let cemeteryCallout: String?
}

@available(iOS 16.0, *)
struct StatsHeatmapsView: View {
	let matches: [MatchDetails]
	let targetUserIDs: Set<User.ID>

	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme

	@State private var entries: [StatsMapHeatmapEntry] = []
	@State private var isLoading = true
	@State private var showKills = true
	@State private var showDeaths = true

	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 14) {
				layerToggleBar

				if isLoading && entries.isEmpty {
					ProgressView("Building Heat Maps...")
						.frame(maxWidth: .infinity)
						.padding(.vertical, 48)
				} else if entries.isEmpty {
					VStack(spacing: 8) {
						Image(systemName: "map")
							.font(.largeTitle)
							.foregroundStyle(.secondary)
						Text("No Heatmap Data Yet")
							.font(.headline)
						Text("Download match details to visualize your kill and death zones per map.")
							.font(.subheadline)
							.foregroundStyle(.secondary)
							.multilineTextAlignment(.center)
					}
					.frame(maxWidth: .infinity)
					.padding(32)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				} else {
					ForEach(entries) { entry in
						MapHeatmapCardView(
							entry: entry,
							showKills: showKills,
							showDeaths: showDeaths,
							colorScheme: colorScheme
						)
						.equatable()
					}
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Heat Maps")
		.navigationBarTitleDisplayMode(.inline)
		.task(id: matches.count) {
			await computeHeatmaps()
		}
	}

	private var layerToggleBar: some View {
		HStack(spacing: 10) {
			Button {
				showKills.toggle()
			} label: {
				Label("Kills", systemImage: "scope")
					.font(.caption.weight(.bold))
					.foregroundStyle(showKills ? Color.valorantPositive : .secondary)
					.padding(.horizontal, 12)
					.padding(.vertical, 7)
					.background(
						(showKills ? Color.valorantPositive.opacity(Double(0.16)) : Color.secondary.opacity(Double(0.1))),
						in: Capsule()
					)
			}
			.buttonStyle(.plain)

			Button {
				showDeaths.toggle()
			} label: {
				Label("Deaths (Cemetery)", systemImage: "xmark.circle")
					.font(.caption.weight(.bold))
					.foregroundStyle(showDeaths ? Color.valorantRed : .secondary)
					.padding(.horizontal, 12)
					.padding(.vertical, 7)
					.background(
						(showDeaths ? Color.valorantRed.opacity(Double(0.16)) : Color.secondary.opacity(Double(0.1))),
						in: Capsule()
					)
			}
			.buttonStyle(.plain)

			Spacer()

			if entries.count == 1 {
				Text("1 map")
					.font(.caption.weight(.semibold).monospacedDigit())
					.foregroundStyle(.secondary)
			} else {
				Text("\(entries.count) maps")
					.font(.caption.weight(.semibold).monospacedDigit())
					.foregroundStyle(.secondary)
			}
		}
	}

	private struct MapHeatmapCardView: View, Equatable {
		let entry: StatsMapHeatmapEntry
		let showKills: Bool
		let showDeaths: Bool
		let colorScheme: ColorScheme
		
		var body: some View {
			VStack(alignment: .leading, spacing: 10) {
				HStack {
					VStack(alignment: .leading, spacing: 2) {
						Text(entry.mapName)
							.font(.headline.weight(.bold))
						if entry.matchesCount == 1 {
							Text("1 match · \(entry.killPoints.count) kills · \(entry.deathPoints.count) deaths")
								.font(.caption)
								.foregroundStyle(.secondary)
						} else {
							Text("\(entry.matchesCount) matches · \(entry.killPoints.count) kills · \(entry.deathPoints.count) deaths")
								.font(.caption)
								.foregroundStyle(.secondary)
						}
					}
					Spacer()
				}

				ActWrappedHeatmapCanvas(
					mapID: entry.mapID,
					killPoints: Array(entry.killPoints.prefix(240)),
					deathPoints: Array(entry.deathPoints.prefix(240)),
					showKills: showKills,
					showDeaths: showDeaths,
					minimapBucket: .banner
				)
				.aspectRatio(1, contentMode: .fit)
				.frame(maxHeight: 280)
				.frame(maxWidth: .infinity)

				if entry.topKillCallout != nil || entry.cemeteryCallout != nil {
					HStack(spacing: 12) {
						if let hunt = entry.topKillCallout {
							Label("Hotspot: \(hunt)", systemImage: "scope")
								.font(.caption2.weight(.semibold))
								.foregroundStyle(Color.valorantPositive)
								.lineLimit(1)
						}
						Spacer()
						if let cem = entry.cemeteryCallout {
							Label("Cemetery: \(cem)", systemImage: "xmark.circle")
								.font(.caption2.weight(.semibold))
								.foregroundStyle(Color.valorantRed)
								.lineLimit(1)
						}
					}
				}
			}
			.padding(14)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		}
	}

	@MainActor
	private func computeHeatmaps() async {
		let matchesSnapshot = matches
		let targetIDs = targetUserIDs
		let mapsDict = assets?.maps ?? [:]

		var mapNames: [MapID: String] = [:]
		var calloutsByMap: [MapID: [ActWrappedMapCalloutRef]] = [:]
		for (mID, info) in mapsDict {
			mapNames[mID] = info.displayName
			if let callouts = info.callouts {
				calloutsByMap[mID] = callouts.map {
					ActWrappedMapCalloutRef(name: $0.fullName, normalizedPoint: info.convert($0.point))
				}
			}
		}
		let converter: @Sendable (MapID, Position) -> CGPoint? = { mapID, pos in
			mapsDict[mapID]?.convert(CGPoint(x: pos.x, y: pos.y))
		}

		let computed = await Task.detached(priority: .userInitiated) {
			Self.buildEntries(
				matches: matchesSnapshot,
				targetIDs: targetIDs,
				mapNames: mapNames,
				calloutsByMap: calloutsByMap,
				converter: converter
			)
		}.value

		guard !Task.isCancelled else { return }
		entries = computed
		isLoading = false
	}

	private nonisolated static func buildEntries(
		matches: [MatchDetails],
		targetIDs: Set<User.ID>,
		mapNames: [MapID: String],
		calloutsByMap: [MapID: [ActWrappedMapCalloutRef]],
		converter: @Sendable (MapID, Position) -> CGPoint?
	) -> [StatsMapHeatmapEntry] {
		struct Accum {
			var matches = 0
			var kills: [CGPoint] = []
			var deaths: [CGPoint] = []
		}
		var byMap: [MapID: Accum] = [:]

		for match in matches {
			let rawMap = match.matchInfo.mapID.rawValue.lowercased()
			let rawQueue = match.matchInfo.queueID?.rawValue.lowercased() ?? ""
			if rawMap.contains("skirmish") || rawMap.contains("/duel/") || rawQueue.contains("skirmish") {
				continue
			}
			guard let me = match.players.first(where: { targetIDs.contains($0.id) }) else { continue }
			var acc = byMap[match.matchInfo.mapID] ?? Accum()
			acc.matches += 1
			for kill in match.kills {
				if kill.killer == me.id && kill.victim != me.id {
					if let pt = converter(match.matchInfo.mapID, kill.victimPosition) {
						acc.kills.append(pt)
					}
				} else if kill.victim == me.id {
					if let pt = converter(match.matchInfo.mapID, kill.victimPosition) {
						acc.deaths.append(pt)
					}
				}
			}
			byMap[match.matchInfo.mapID] = acc
		}

		return byMap.compactMap { mapID, acc in
			guard !acc.kills.isEmpty || !acc.deaths.isEmpty else { return nil }
			let callouts = calloutsByMap[mapID] ?? []
			return StatsMapHeatmapEntry(
				mapID: mapID,
				mapName: mapNames[mapID] ?? mapID.rawValue,
				matchesCount: acc.matches,
				killPoints: acc.kills,
				deathPoints: acc.deaths,
				topKillCallout: nearestCallout(for: acc.kills, callouts: callouts),
				cemeteryCallout: nearestCallout(for: acc.deaths, callouts: callouts)
			)
		}
		.sorted {
			if $0.matchesCount != $1.matchesCount { return $0.matchesCount > $1.matchesCount }
			return ($0.killPoints.count + $0.deathPoints.count) > ($1.killPoints.count + $1.deathPoints.count)
		}
	}

	private nonisolated static func nearestCallout(for points: [CGPoint], callouts: [ActWrappedMapCalloutRef]) -> String? {
		guard !points.isEmpty, !callouts.isEmpty else { return nil }
		var counts: [String: Int] = [:]
		for pt in points {
			var bestName: String?
			var bestDist = Double.greatestFiniteMagnitude
			for callout in callouts {
				let dx = Double(pt.x - callout.normalizedPoint.x)
				let dy = Double(pt.y - callout.normalizedPoint.y)
				let dist = dx * dx + dy * dy
				if dist < bestDist {
					bestDist = dist
					bestName = callout.name
				}
			}
			if let bestName {
				counts[bestName, default: 0] += 1
			}
		}
		return counts.max { $0.value < $1.value }?.key
	}
}
