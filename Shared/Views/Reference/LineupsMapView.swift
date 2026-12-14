import SwiftUI
import ValorantAPI

struct LineupsMapView: View {
	let mapName: String
	let guides: [LineupGuide]
	let isLoading: Bool
	let onSelectGuide: (LineupGuide) -> Void

	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme

	@State private var mapImage: UIImage?
	@State private var isLoadingMap = true
	@State private var zoomScale: CGFloat = 1
	@State private var gestureScale: CGFloat = 1
	@State private var panOffset: CGSize = .zero
	@State private var gesturePan: CGSize = .zero
	@State private var selectedClusterID: String?
	@State private var sheetCluster: LineupMapCluster?
	@State private var canvasSide: CGFloat = 340
	@State private var cachedClusters: [LineupMapCluster] = []

	private struct ClusterKey: Equatable {
		let guideIDs: [String]
		let quantizedZoom: CGFloat
		let bucketSide: Int
	}

	private var currentZoom: CGFloat {
		min(max(zoomScale * gestureScale, 1), 5.5)
	}

	private var clusterKey: ClusterKey {
		ClusterKey(
			guideIDs: guides.map(\.id),
			quantizedZoom: LineupsClusterEngine.quantizedZoomBucket(for: currentZoom),
			bucketSide: Int(canvasSide.rounded())
		)
	}

	private var mappableCount: Int {
		guides.count(where: { $0.endPosition != nil })
	}

	private var selectedCluster: LineupMapCluster? {
		guard let selectedClusterID else { return nil }
		return cachedClusters.first(where: { $0.id == selectedClusterID })
			?? (sheetCluster?.id == selectedClusterID ? sheetCluster : nil)
	}

	private var fallbackMapID: MapID? {
		assets?.maps.values.first {
			$0.displayName.localizedCaseInsensitiveCompare(mapName) == .orderedSame
		}?.id
	}

	var body: some View {
		GeometryReader { proxy in
			let side = min(proxy.size.width, proxy.size.height)
			let clampedOffset = clampOffset(
				CGSize(width: panOffset.width + gesturePan.width, height: panOffset.height + gesturePan.height),
				side: side,
				scale: currentZoom
			)

			ZStack {
				Color(red: 0.05, green: 0.07, blue: 0.10)

				mapStage(side: side)
					.scaleEffect(currentZoom, anchor: .center)
					.offset(clampedOffset)
					.frame(width: proxy.size.width, height: proxy.size.height)
					.clipped()
					.contentShape(Rectangle())
					.gesture(combinedMapGesture(side: side))
					.onTapGesture(count: 2) {
						handleDoubleTap(side: side)
					}
					.onTapGesture {
						selectedClusterID = nil
					}

				LineupsMapHUD(
					clusterCount: cachedClusters.count,
					mappableCount: mappableCount,
					currentZoom: currentZoom,
					isLoading: isLoading,
					selectedCluster: selectedCluster,
					pinColor: pinColor(for:),
					onOpenCluster: { sheetCluster = $0 },
					onResetZoom: resetViewport,
					onZoomIn: { adjustZoom(by: 1.5, side: side) },
					onZoomOut: { adjustZoom(by: 1 / 1.5, side: side) }
				)
			}
			.clipShape(RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
			.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
			.onAppear { canvasSide = max(side, 120) }
			.onChange(of: side) { newSide in
				canvasSide = max(newSide, 120)
			}
		}
		.task(id: mapName) {
			await loadMap(for: mapName)
		}
		.task(id: clusterKey) {
			recomputeClusters()
		}
		.sheet(item: $sheetCluster) { cluster in
			LineupsClusterSheet(
				mapName: mapName,
				cluster: cluster,
				onSelectGuide: { guide in
					sheetCluster = nil
					onSelectGuide(guide)
				}
			)
		}
	}

	@ViewBuilder
	private func mapStage(side: CGFloat) -> some View {
		ZStack {
			if let mapImage {
				Image(uiImage: mapImage)
					.resizable()
					.scaledToFit()
			} else if !isLoadingMap, let fallbackMapID {
				MapImage.minimap(fallbackMapID)
					.scaledToFit()
					.opacity(Double(0.85))
			} else {
				VStack(spacing: 8) {
					ProgressView()
						.tint(.white)
					Text("Loading \(mapName) map...")
						.font(.caption)
						.foregroundStyle(.white.opacity(Double(0.7)))
				}
			}

			if let activeCluster = selectedCluster {
				trajectoryOverlay(for: activeCluster, side: side)
			}

			ForEach(cachedClusters) { cluster in
				let pos = canvasPoint(for: cluster.targetPosition, side: side)
				let isSelected = cluster.id == selectedClusterID
				clusterPinView(cluster: cluster, isSelected: isSelected)
					.scaleEffect(1 / currentZoom)
					.position(x: pos.x, y: pos.y)
			}
		}
		.frame(width: side, height: side)
	}

	private func trajectoryOverlay(for cluster: LineupMapCluster, side: CGFloat) -> some View {
		let displayed = Array(cluster.lineups.prefix(8))
		let activeScale = currentZoom
		return ZStack {
			Canvas { context, size in
				let canvasLength = min(size.width, size.height)
				for guide in displayed {
					guard let start = guide.startPosition, let end = guide.endPosition else { continue }
					var path = Path()
					path.move(to: canvasPoint(for: start, side: canvasLength))
					for waypoint in guide.pathPoints {
						path.addLine(to: canvasPoint(for: waypoint, side: canvasLength))
					}
					path.addLine(to: canvasPoint(for: end, side: canvasLength))
					context.stroke(
						path,
						with: .color(Color.valorantGold.opacity(Double(0.85))),
						style: StrokeStyle(
							lineWidth: max(1.2, 2.4 / activeScale),
							lineCap: .round,
							lineJoin: .round,
							dash: [5 / activeScale, 4 / activeScale]
						)
					)
				}
			}
			.allowsHitTesting(false)

			ForEach(displayed) { guide in
				if let start = guide.startPosition {
					let pt = canvasPoint(for: start, side: side)
					Circle()
						.fill(Color(red: 0.13, green: 0.99, blue: 0.78))
						.frame(width: 11, height: 11)
						.overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
						.shadow(color: .black.opacity(Double(0.5)), radius: 2)
						.scaleEffect(1 / activeScale)
						.position(x: pt.x, y: pt.y)
						.allowsHitTesting(false)
				}
			}
		}
	}

	private func clusterPinView(cluster: LineupMapCluster, isSelected: Bool) -> some View {
		let tint = pinColor(for: cluster.dominantSide)
		return Button {
			handlePinTap(cluster)
		} label: {
			if cluster.count > 1 {
				HStack(spacing: 3) {
					if !cluster.isCompactTargetSpot {
						Image(systemName: "circle.grid.2x2.fill")
							.font(.system(size: 8, weight: .bold))
					}
					Text("\(cluster.count)")
						.font(.system(size: 11.5, weight: .black, design: .rounded))
						.monospacedDigit()
				}
				.foregroundStyle(.white)
				.padding(.horizontal, cluster.count >= 10 ? 8 : 7)
				.padding(.vertical, 5)
				.background(tint, in: Capsule())
				.overlay {
					Capsule()
						.strokeBorder(
							isSelected ? Color.valorantGold : Color.white.opacity(Double(0.9)),
							lineWidth: isSelected ? 2.2 : 1.4
						)
				}
				.shadow(color: .black.opacity(Double(0.45)), radius: 4, y: 2)
			} else {
				ZStack {
					Circle()
						.fill(tint.opacity(Double(0.28)))
						.frame(width: isSelected ? 28 : 22, height: isSelected ? 28 : 22)
					Circle()
						.fill(tint)
						.frame(width: 15, height: 15)
						.overlay {
							Circle().strokeBorder(isSelected ? Color.valorantGold : .white, lineWidth: 2)
						}
				}
				.shadow(color: .black.opacity(Double(0.45)), radius: 3, y: 1)
			}
		}
		.buttonStyle(.plain)
		.accessibilityLabel("\(cluster.count) line-ups")
	}

	private func combinedMapGesture(side: CGFloat) -> some Gesture {
		let drag = DragGesture(minimumDistance: 4)
			.onChanged { value in
				gesturePan = value.translation
			}
			.onEnded { value in
				let proposed = CGSize(
					width: panOffset.width + value.translation.width,
					height: panOffset.height + value.translation.height
				)
				panOffset = clampOffset(proposed, side: side, scale: zoomScale)
				gesturePan = .zero
			}

		let pinch = MagnificationGesture()
			.onChanged { value in
				gestureScale = value
			}
			.onEnded { value in
				let nextScale = min(max(zoomScale * value, 1), 5.5)
				zoomScale = nextScale
				gestureScale = 1
				panOffset = clampOffset(panOffset, side: side, scale: nextScale)
			}

		return drag.simultaneously(with: pinch)
	}

	private func handleDoubleTap(side: CGFloat) {
		withAnimation(.spring(response: Double(0.32), dampingFraction: Double(0.84))) {
			if zoomScale > 1.25 {
				zoomScale = 1
				panOffset = .zero
			} else {
				zoomScale = 2.6
				panOffset = clampOffset(panOffset, side: side, scale: 2.6)
			}
			gestureScale = 1
			gesturePan = .zero
		}
	}

	private func adjustZoom(by factor: CGFloat, side: CGFloat) {
		withAnimation(.easeInOut(duration: Double(0.22))) {
			let next = min(max(zoomScale * factor, 1), 5.5)
			zoomScale = next
			panOffset = next <= 1.01 ? .zero : clampOffset(panOffset, side: side, scale: next)
		}
	}

	private func resetViewport() {
		withAnimation(.easeInOut(duration: Double(0.24))) {
			zoomScale = 1
			gestureScale = 1
			panOffset = .zero
			gesturePan = .zero
		}
	}

	private func handlePinTap(_ cluster: LineupMapCluster) {
		if !cluster.isCompactTargetSpot && zoomScale < 4.0 {
			selectedClusterID = nil
			let nextScale = min(5.0, max(zoomScale * 1.9, 2.5))
			let dx = (CGFloat(cluster.targetPosition.x) / 100 - 0.5) * canvasSide
			let dy = (CGFloat(cluster.targetPosition.y) / 100 - 0.5) * canvasSide
			let targetOffset = clampOffset(
				CGSize(width: -dx * nextScale, height: -dy * nextScale),
				side: canvasSide,
				scale: nextScale
			)
			withAnimation(.spring(response: Double(0.35), dampingFraction: Double(0.84))) {
				zoomScale = nextScale
				panOffset = targetOffset
				gestureScale = 1
				gesturePan = .zero
			}
			return
		}
		selectedClusterID = cluster.id
		sheetCluster = cluster
	}

	private func loadMap(for name: String) async {
		resetViewport()
		selectedClusterID = nil
		sheetCluster = nil
		if let cached = TricksMapImageLoader.shared.cachedImage(for: name) {
			mapImage = cached
			isLoadingMap = false
			return
		}
		isLoadingMap = true
		mapImage = nil
		let loaded = await TricksMapImageLoader.shared.loadMapImage(for: name)
		guard !Task.isCancelled else { return }
		mapImage = loaded
		isLoadingMap = false
	}

	private func recomputeClusters() {
		cachedClusters = LineupsClusterEngine.buildClusters(
			from: guides,
			canvasSide: canvasSide,
			zoomScale: LineupsClusterEngine.quantizedZoomBucket(for: currentZoom)
		)
	}

	private func canvasPoint(for point: LineupPoint, side: CGFloat) -> CGPoint {
		CGPoint(x: CGFloat(point.x) / 100 * side, y: CGFloat(point.y) / 100 * side)
	}

	private func clampOffset(_ raw: CGSize, side: CGFloat, scale: CGFloat) -> CGSize {
		let maxShift = max(0, side * (scale - 1) / 2)
		return CGSize(
			width: min(max(raw.width, -maxShift), maxShift),
			height: min(max(raw.height, -maxShift), maxShift)
		)
	}

	private func pinColor(for side: LineupSide) -> Color {
		switch side {
		case .attack: return .valorantRed
		case .defense: return .valorantPositive
		case .all: return .valorantGold
		}
	}
}
