import ReconBoltWidgetCore
import Foundation
import CoreGraphics

/// Screen-space cluster of line-ups sharing nearby landing targets at the current map zoom level.
struct LineupMapCluster: Identifiable, Equatable {
	let id: String
	let targetPosition: LineupPoint
	let lineups: [LineupGuide]
	let spreadRadiusNormalized: Double
	let distinctAgents: [String]
	let dominantSide: LineupSide

	var count: Int { lineups.count }

	/// True when the cluster represents a single target spot (or identical overlapping targets) rather than distant spots merged by zoom-out.
	var isCompactTargetSpot: Bool {
		count == 1 || spreadRadiusNormalized < Double(2.2)
	}
}

/// Deterministic screen-space clustering for interactive lineup map pins.
enum LineupsClusterEngine {
	static func quantizedZoomBucket(for scale: CGFloat) -> CGFloat {
		let clamped = min(max(scale, 1), 6)
		return (clamped * 5).rounded() / 5
	}

	static func buildClusters(
		from guides: [LineupGuide],
		canvasSide: CGFloat,
		zoomScale: CGFloat,
		mergeThresholdPoints: CGFloat = 34
	) -> [LineupMapCluster] {
		let validGuides = guides.compactMap { guide -> (guide: LineupGuide, target: LineupPoint)? in
			guard let target = guide.endPosition,
				  target.x >= Double(0), target.x <= Double(100),
				  target.y >= Double(0), target.y <= Double(100) else {
				return nil
			}
			return (guide, target)
		}
		guard !validGuides.isEmpty else { return [] }

		let effectiveSide = max(canvasSide * max(zoomScale, 1), 120)
		let normalizedThreshold = Double(mergeThresholdPoints / effectiveSide) * Double(100)
		let thresholdSquared = normalizedThreshold * normalizedThreshold

		var buckets: [WorkingCluster] = []
		for item in validGuides {
			if let bestIndex = nearestClusterIndex(to: item.target, in: buckets, maxDistSquared: thresholdSquared) {
				buckets[bestIndex].append(item.guide, at: item.target)
			} else {
				buckets.append(WorkingCluster(firstGuide: item.guide, target: item.target))
			}
		}

		return buckets.map { $0.finalize() }
	}

	private static func nearestClusterIndex(
		to target: LineupPoint,
		in clusters: [WorkingCluster],
		maxDistSquared: Double
	) -> Int? {
		var bestIndex: Int?
		var bestDistSquared = maxDistSquared
		for idx in clusters.indices {
			let centroid = clusters[idx].centroid
			let dx = target.x - centroid.x
			let dy = target.y - centroid.y
			let distSq = dx * dx + dy * dy
			if distSq <= bestDistSquared {
				bestDistSquared = distSq
				bestIndex = idx
			}
		}
		return bestIndex
	}

	private struct WorkingCluster {
		var sumX: Double
		var sumY: Double
		var lineups: [LineupGuide]
		var points: [LineupPoint]

		init(firstGuide: LineupGuide, target: LineupPoint) {
			self.sumX = target.x
			self.sumY = target.y
			self.lineups = [firstGuide]
			self.points = [target]
		}

		var centroid: LineupPoint {
			let denom = Double(max(1, lineups.count))
			return LineupPoint(x: sumX / denom, y: sumY / denom)
		}

		mutating func append(_ guide: LineupGuide, at target: LineupPoint) {
			sumX += target.x
			sumY += target.y
			lineups.append(guide)
			points.append(target)
		}

		func finalize() -> LineupMapCluster {
			let center = centroid
			var maxDistSq = Double(0)
			for point in points {
				let dx = point.x - center.x
				let dy = point.y - center.y
				let distSq = dx * dx + dy * dy
				if distSq > maxDistSq {
					maxDistSq = distSq
				}
			}

			var seenAgents: Set<String> = []
			var orderedAgents: [String] = []
			var hasAttack = false
			var hasDefense = false

			for lineup in lineups {
				if let agent = lineup.agent?.trimmingCharacters(in: .whitespacesAndNewlines),
				   !agent.isEmpty {
					let canonical = agent.capitalized
					if seenAgents.insert(canonical).inserted {
						orderedAgents.append(canonical)
					}
				}
				if let side = lineup.side {
					if side.localizedCaseInsensitiveContains("attack") {
						hasAttack = true
					} else if side.localizedCaseInsensitiveContains("defense") {
						hasDefense = true
					}
				}
			}

			let side: LineupSide
			if hasAttack && !hasDefense {
				side = .attack
			} else if hasDefense && !hasAttack {
				side = .defense
			} else {
				side = .all
			}

			let firstID = lineups.first?.id ?? "cluster"
			return LineupMapCluster(
				id: "\(firstID)_\(lineups.count)",
				targetPosition: center,
				lineups: lineups,
				spreadRadiusNormalized: maxDistSq.squareRoot(),
				distinctAgents: orderedAgents,
				dominantSide: side
			)
		}
	}
}
