import ReconBoltWidgetCore
import SwiftUI
import AVKit
import WebKit
import ValorantAPI

struct LineupsView: View {
	@EnvironmentObject private var lineupsManager: LineupsManager
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.verticalSizeClass) private var verticalSizeClass
	
	@State private var selectedMapName: String?
	@State private var selectedAgentName: String?
	@State private var side: LineupSide
	@State private var sort: LineupSort = .top
	@State private var displayMode: LineupsDisplayMode
	@State private var favoritesOnly = false
	@State private var search = ""
	@State private var debouncedSearch = ""
	@State private var reloadToken = 0
	@State private var mapSelectedGuide: LineupGuide?

	init(
		initialMapName: String? = nil,
		initialAgentName: String? = nil,
		initialSide: LineupSide = .all,
		initialViewMode: LineupsDisplayMode = .list
	) {
		let normalizedMap = LineupsManager.canonicalTricksMapName(for: initialMapName) ?? initialMapName
		let startMode = initialViewMode
		let effectiveMap = startMode == .map && normalizedMap == nil ? "Ascent" : normalizedMap
		self._selectedMapName = State(initialValue: effectiveMap)
		self._selectedAgentName = State(initialValue: initialAgentName)
		self._side = State(initialValue: initialSide)
		self._displayMode = State(initialValue: startMode)
	}
	
	private struct FilterKey: Equatable {
		let map: String?
		let agent: String?
		let side: LineupSide
		let favoritesOnly: Bool
		let fetchFullMap: Bool
		let reloadToken: Int
	}
	
	private var filterKey: FilterKey {
		FilterKey(
			map: selectedMapName,
			agent: selectedAgentName,
			side: side,
			favoritesOnly: favoritesOnly,
			fetchFullMap: displayMode == .map || selectedMapName != nil,
			reloadToken: reloadToken
		)
	}
	
	var body: some View {
		let isLandscapeMap = displayMode == .map && verticalSizeClass == .compact

		Group {
			if isLandscapeMap {
				HStack(alignment: .top, spacing: 12) {
					ScrollView(showsIndicators: false) {
						VStack(alignment: .leading, spacing: 10) {
							ReconSegmentedBar(
								options: LineupsDisplayMode.allCases,
								selection: $displayMode,
								label: \.localizedTitle,
								icon: \.icon
							)

							LineupFilterBar(
								displayMode: displayMode,
								selectedMapName: $selectedMapName,
								selectedAgentName: $selectedAgentName,
								side: $side,
								sort: $sort,
								isCompactVertical: true
							)

							HStack(spacing: 6) {
								Image(systemName: "magnifyingglass")
									.font(.caption)
									.foregroundStyle(.secondary)
								TextField("Search line-ups", text: $search)
									.font(.caption)
							}
							.padding(.horizontal, 10)
							.padding(.vertical, 8)
							.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
						}
					}
					.frame(width: 248)

					mapModeContent
				}
				.padding(.horizontal, 12)
				.padding(.vertical, 8)
			} else if displayMode == .map {
				VStack(spacing: 12) {
					modeAndFilterHeader
					mapModeContent
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 12)
			} else {
				ScrollView {
					LazyVStack(alignment: .leading, spacing: 16) {
						modeAndFilterHeader
						listModeContent
					}
					.padding(16)
				}
			}
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.background {
			TransparentNavigationLink(
				isActive: Binding(
					get: { mapSelectedGuide != nil },
					set: { if !$0 { mapSelectedGuide = nil } }
				)
			) {
				if let mapSelectedGuide {
					LineupPlayerView(guide: mapSelectedGuide)
				}
			} label: {
				EmptyView()
			}
		}
		.modifier(LineupsSearchableModifier(isEnabled: !isLandscapeMap, search: $search))
		.task(id: search) {
			if search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
				debouncedSearch = ""
				return
			}
			try? await Task.sleep(nanoseconds: 120_000_000)
			guard !Task.isCancelled else { return }
			debouncedSearch = search
		}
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
		.onChange(of: displayMode) { newMode in
			if newMode == .map && selectedMapName == nil {
				selectedMapName = "Ascent"
			}
		}
		.onChange(of: selectedMapName) { newMap in
			if newMap == nil && displayMode == .map {
				displayMode = .list
			}
		}
	}

	@ViewBuilder
	private var modeAndFilterHeader: some View {
		VStack(alignment: .leading, spacing: 10) {
			ReconSegmentedBar(
				options: LineupsDisplayMode.allCases,
				selection: $displayMode,
				label: \.localizedTitle,
				icon: \.icon
			)

			LineupFilterBar(
				displayMode: displayMode,
				selectedMapName: $selectedMapName,
				selectedAgentName: $selectedAgentName,
				side: $side,
				sort: $sort
			)
		}
	}

	@ViewBuilder
	private var mapModeContent: some View {
		let activeMap = LineupsManager.canonicalTricksMapName(for: selectedMapName) ?? selectedMapName ?? "Ascent"
		let source = favoritesOnly
			? lineupsManager.favorites.filter { ($0.map ?? "").localizedCaseInsensitiveCompare(activeMap) == .orderedSame }
			: lineupsManager.guides

		if let errorMessage = lineupsManager.errorMessage, !favoritesOnly, source.isEmpty {
			LineupsErrorStateCard(errorMessage: errorMessage) {
				reloadToken &+= 1
			}
		} else {
			LineupsMapView(
				mapName: activeMap,
				guides: filtered(source),
				isLoading: lineupsManager.isLoading && !favoritesOnly,
				onSelectGuide: { guide in
					mapSelectedGuide = guide
				}
			)
			.frame(maxWidth: .infinity, maxHeight: .infinity)
		}
	}

	@ViewBuilder
	private var listModeContent: some View {
		let showSkeleton = !favoritesOnly && lineupsManager.isLoading && lineupsManager.guides.isEmpty
		Group {
			if favoritesOnly {
				guidesListSection(items: filtered(lineupsManager.favorites), header: "Saved Favorites")
					.transition(.opacity)
			} else if showSkeleton {
				VStack(alignment: .leading, spacing: 10) {
					ReconSectionHeader("Line-Ups", systemImage: "location.north.line") {
						Text("00")
							.font(.caption.weight(.bold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
					
					VStack(spacing: 10) {
						ForEach(0..<5, id: \.self) { _ in
							HStack(spacing: 12) {
								RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
									.fill(Color.tertiaryGroupedBackground)
									.frame(width: 96, height: 60)
								
								VStack(alignment: .leading, spacing: 5) {
									Text("Line-up Guide Title Example")
										.font(.subheadline.weight(.bold))
										.lineLimit(2)
									
									HStack(spacing: 6) {
										Text("Agent")
											.font(.caption2.weight(.semibold))
											.padding(.horizontal, 6)
											.padding(.vertical, 2)
											.background(Color.tertiaryGroupedBackground, in: Capsule())
										Text("Attack")
											.font(.caption2.weight(.bold))
											.padding(.horizontal, 6)
											.padding(.vertical, 2)
											.background(Color.secondary.opacity(Double(0.14)), in: Capsule())
										Text("Ability")
											.font(.caption2)
											.foregroundStyle(.secondary)
									}
								}
								Spacer(minLength: 0)
							}
							.padding(10)
							.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
						}
					}
				}
				.redacted(reason: .placeholder)
				.accessibilityLabel("Loading line-ups")
				.transition(.opacity)
			} else if let errorMessage = lineupsManager.errorMessage {
				LineupsErrorStateCard(errorMessage: errorMessage) {
					reloadToken &+= 1
				}
				.transition(.opacity)
			} else {
				guidesListSection(items: filtered(lineupsManager.guides), header: "Line-Ups")
					.transition(.opacity)
			}
		}
		.skeletonCrossfade(value: showSkeleton)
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
					Text(favoritesOnly
						? LocalizedStringKey("No saved favorite line-ups yet.")
						: LocalizedStringKey("No line-ups matched your current filter."))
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
							LineupGuideRowCard(guide: guide, isFavorite: lineupsManager.isFavorite(guide))
						}
						.buttonStyle(.reconCardPress)
					}
				}
			}
		}
	}
	
	private func filtered(_ list: [LineupGuide]) -> [LineupGuide] {
		let query = debouncedSearch.trimmingCharacters(in: .whitespacesAndNewlines)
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
		let shouldFetchFullMap = displayMode == .map || selectedMapName != nil
		await lineupsManager.fetchGuides(
			mapKey: selectedMapName,
			agentKey: selectedAgentName,
			side: side,
			sort: sort,
			limit: shouldFetchFullMap ? 500 : nil
		)
	}
}

struct LineupPlayerView: View {
	var guide: LineupGuide
	
	@EnvironmentObject private var lineupsManager: LineupsManager
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.verticalSizeClass) private var verticalSizeClass
	@State private var showingFullscreenImage = false
	@State private var imageRetryID = 0
	
	var body: some View {
		Group {
			if verticalSizeClass == .compact {
				HStack(alignment: .top, spacing: 14) {
					VStack {
						primaryMediaView
						Spacer(minLength: 0)
					}
					.frame(maxWidth: .infinity)

					ScrollView {
						VStack(alignment: .leading, spacing: 12) {
							infoSummaryCard
							if let imageURL = guide.imageURL {
								lineupImageSection(url: imageURL)
							}
							LineupTrajectoryMiniMapCard(guide: guide)
							openOnSiteLink
						}
						.padding(.bottom, 12)
					}
					.frame(maxWidth: .infinity)
				}
				.padding(.horizontal, 14)
				.padding(.vertical, 8)
			} else {
				ScrollView {
					VStack(alignment: .leading, spacing: 16) {
						primaryMediaView
						infoSummaryCard
						if let imageURL = guide.imageURL {
							lineupImageSection(url: imageURL)
						}
						LineupTrajectoryMiniMapCard(guide: guide)
						openOnSiteLink
					}
					.padding(16)
				}
			}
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
		.fullScreenCover(isPresented: $showingFullscreenImage) {
			if let imageURL = guide.imageURL {
				ZoomableLineupImageSheet(url: imageURL, title: guide.title)
			}
		}
	}

	@ViewBuilder
	private var primaryMediaView: some View {
		if let youtubeID = guide.youtubeVideoID {
			LineupYouTubePlayerView(videoID: youtubeID)
				.aspectRatio(16/9, contentMode: .fit)
				.clipShape(RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
				.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
		} else if let videoURL = guide.videoURL {
			LineupMP4PlayerView(url: videoURL)
				.aspectRatio(16/9, contentMode: .fit)
				.clipShape(RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
				.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
		} else if guide.imageURL == nil {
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
	}

	private var infoSummaryCard: some View {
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
						badge(LineupGuideRowCard.localizedSideName(side), tint: isAtk ? .valorantRed : .valorantPositive)
					}
					if let ability = guide.ability { badge(ability.capitalized) }
					if let difficulty = guide.difficulty { badge(difficulty.capitalized) }
				}
			}
		}
		.padding(14)
		.frame(maxWidth: .infinity, alignment: .leading)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}

	private var openOnSiteLink: some View {
		Link(destination: guide.pageURL) {
			HStack {
				Label("Open on Tricks.gg", systemImage: "safari")
					.font(.body.weight(.semibold))
					.foregroundStyle(.tint)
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
	
	@ViewBuilder
	private func lineupImageSection(url: URL) -> some View {
		VStack(alignment: .leading, spacing: 10) {
			ReconSectionHeader("Lineup Image", systemImage: "scope") {
				Text("Tap to zoom")
					.font(.caption)
					.foregroundStyle(.tertiary)
			}
			
			ZStack {
				Color.black
				
				AsyncImage(url: url) { phase in
					switch phase {
					case .success(let image):
						Button {
							showingFullscreenImage = true
						} label: {
							ZStack(alignment: .bottomTrailing) {
								Color.black
								
								image
									.resizable()
									.scaledToFit()
									.frame(maxWidth: .infinity, maxHeight: .infinity)
								
								Image(systemName: "arrow.up.left.and.arrow.down.right")
									.font(.caption.weight(.bold))
									.foregroundStyle(.white)
									.frame(width: 28, height: 28)
									.background(Color.black.opacity(Double(0.6)), in: Circle())
									.overlay {
										Circle().strokeBorder(.white.opacity(Double(0.22)), lineWidth: 0.75)
									}
									.padding(10)
							}
						}
						.buttonStyle(.reconCardPress)
					case .empty:
						ProgressView()
							.tint(.white)
					case .failure:
						VStack(spacing: 10) {
							Image(systemName: "photo.badge.exclamationmark")
								.font(.title2)
								.foregroundStyle(.secondary)
							Text("Failed to load lineup image")
								.font(.caption)
								.foregroundStyle(.secondary)
							Button {
								imageRetryID &+= 1
							} label: {
								Text("Retry")
									.font(.caption.weight(.semibold))
									.foregroundStyle(.white)
									.padding(.horizontal, 12)
									.padding(.vertical, 6)
									.background(.tint, in: Capsule())
							}
							.buttonStyle(.reconCardPress)
						}
						.padding()
					@unknown default:
						EmptyView()
					}
				}
				.id(imageRetryID)
			}
			.aspectRatio(16/9, contentMode: .fit)
			.clipShape(RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
			.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
	
	private func badge(_ text: String, tint: Color? = nil) -> some View {
		Text(text)
			.font(.caption.weight(.semibold))
			.foregroundStyle(tint ?? .primary)
			.padding(.horizontal, 10)
			.padding(.vertical, 5)
			.background((tint ?? Color.tertiaryGroupedBackground).opacity(tint != nil ? Double(0.14) : Double(1.0)), in: Capsule())
	}
}

private struct LineupYouTubePlayerView: View {
	var videoID: String
	@State private var isLoading = true
	@State private var loadError: String?
	@State private var reloadToken = 0
	
	var body: some View {
		ZStack {
			Color.black
			
			#if os(iOS)
			YouTubeWebViewRepresentable(
				videoID: videoID,
				reloadToken: reloadToken,
				isLoading: $isLoading,
				loadError: $loadError
			)
			#endif
			
			if let loadError {
				VStack(spacing: 10) {
					Image(systemName: "video.slash")
						.font(.title2)
						.foregroundStyle(.secondary)
					Text(loadError)
						.font(.caption)
						.foregroundStyle(.secondary)
						.multilineTextAlignment(.center)
					Button {
						self.loadError = nil
						isLoading = true
						reloadToken &+= 1
					} label: {
						Text("Retry")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.white)
							.padding(.horizontal, 12)
							.padding(.vertical, 6)
							.background(.tint, in: Capsule())
					}
					.buttonStyle(.reconCardPress)
				}
				.padding()
			} else if isLoading {
				ProgressView()
					.tint(.white)
			}
		}
	}
}

#if os(iOS)
private struct YouTubeWebViewRepresentable: UIViewRepresentable {
	var videoID: String
	var reloadToken: Int
	@Binding var isLoading: Bool
	@Binding var loadError: String?
	
	func makeCoordinator() -> Coordinator {
		Coordinator(isLoading: $isLoading, loadError: $loadError)
	}
	
	func makeUIView(context: Context) -> WKWebView {
		let config = WKWebViewConfiguration()
		config.allowsInlineMediaPlayback = true
		config.mediaTypesRequiringUserActionForPlayback = []
		config.allowsPictureInPictureMediaPlayback = true
		config.defaultWebpagePreferences.allowsContentJavaScript = true
		
		let webView = WKWebView(frame: .zero, configuration: config)
		webView.isOpaque = false
		webView.backgroundColor = .black
		webView.scrollView.backgroundColor = .black
		webView.scrollView.isScrollEnabled = false
		webView.scrollView.bounces = false
		webView.scrollView.contentInsetAdjustmentBehavior = .never
		webView.navigationDelegate = context.coordinator
		webView.uiDelegate = context.coordinator
		return webView
	}
	
	func updateUIView(_ uiView: WKWebView, context: Context) {
		guard context.coordinator.loadedVideoID != videoID
				|| context.coordinator.loadedReloadToken != reloadToken
		else { return }
		
		context.coordinator.loadedVideoID = videoID
		context.coordinator.loadedReloadToken = reloadToken
		
		let html = """
		<!DOCTYPE html>
		<html>
		<head>
		<meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
		<style>
		html, body {
			margin: 0;
			padding: 0;
			width: 100%;
			height: 100%;
			background: #000000;
			overflow: hidden;
		}
		iframe {
			position: fixed;
			inset: 0;
			width: 100%;
			height: 100%;
			border: 0;
			background: #000000;
		}
		</style>
		</head>
		<body>
		<iframe
			src="https://www.youtube.com/embed/\(videoID)?autoplay=1&mute=1&loop=1&playlist=\(videoID)&playsinline=1&rel=0&modestbranding=1&fs=1&origin=https%3A%2F%2Ftricks.gg"
			referrerpolicy="strict-origin-when-cross-origin"
			allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share; fullscreen"
			allowfullscreen>
		</iframe>
		</body>
		</html>
		"""
		uiView.loadHTMLString(html, baseURL: URL(string: "https://tricks.gg")!)
	}
	
	static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
		uiView.stopLoading()
		uiView.navigationDelegate = nil
		uiView.uiDelegate = nil
		uiView.loadHTMLString("", baseURL: nil)
	}
	
	@MainActor
	final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate {
		var loadedVideoID: String?
		var loadedReloadToken = -1
		var isLoading: Binding<Bool>
		var loadError: Binding<String?>
		
		init(isLoading: Binding<Bool>, loadError: Binding<String?>) {
			self.isLoading = isLoading
			self.loadError = loadError
		}
		
		nonisolated func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
			Task { @MainActor [weak self] in
				self?.isLoading.wrappedValue = false
			}
		}
		
		nonisolated func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
			let nsError = error as NSError
			if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled { return }
			let message = error.localizedDescription
			Task { @MainActor [weak self] in
				self?.isLoading.wrappedValue = false
				self?.loadError.wrappedValue = message
			}
		}
		
		nonisolated func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
			let nsError = error as NSError
			if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled { return }
			let message = error.localizedDescription
			Task { @MainActor [weak self] in
				self?.isLoading.wrappedValue = false
				self?.loadError.wrappedValue = message
			}
		}
		
		nonisolated func webView(
			_ webView: WKWebView,
			decidePolicyFor navigationAction: WKNavigationAction,
			decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
		) {
			let externalURL: URL? = MainActor.assumeIsolated {
				guard navigationAction.navigationType == .linkActivated,
					  let url = navigationAction.request.url,
					  !url.path.hasPrefix("/embed/")
				else {
					return nil
				}
				return url
			}
			if let externalURL {
				Task { @MainActor in
					UIApplication.shared.open(externalURL)
				}
				decisionHandler(.cancel)
			} else {
				decisionHandler(.allow)
			}
		}
		
		nonisolated func webView(
			_ webView: WKWebView,
			createWebViewWith configuration: WKWebViewConfiguration,
			for navigationAction: WKNavigationAction,
			windowFeatures: WKWindowFeatures
		) -> WKWebView? {
			MainActor.assumeIsolated {
				if let url = navigationAction.request.url {
					UIApplication.shared.open(url)
				}
				return nil
			}
		}
	}
}
#endif

private struct LineupMP4PlayerView: View {
	var url: URL
	
	@State private var player: AVPlayer?
	@State private var isLoading = true
	@State private var loadError: String?
	@State private var retryToken = 0
	@State private var statusObservation: NSKeyValueObservation?
	@State private var loopObserver: NSObjectProtocol?
	
	var body: some View {
		ZStack {
			Color.black
			
			if let player {
				VideoPlayer(player: player)
			}
			
			if let loadError {
				VStack(spacing: 10) {
					Image(systemName: "video.slash")
						.font(.title2)
						.foregroundStyle(.secondary)
					Text(loadError)
						.font(.caption)
						.foregroundStyle(.secondary)
						.multilineTextAlignment(.center)
					Button {
						retryToken &+= 1
					} label: {
						Text("Retry")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.white)
							.padding(.horizontal, 12)
							.padding(.vertical, 6)
							.background(.tint, in: Capsule())
					}
					.buttonStyle(.reconCardPress)
				}
				.padding()
			} else if isLoading {
				ProgressView()
					.tint(.white)
			}
		}
		.task(id: retryToken) {
			await preparePlayer()
		}
		.onDisappear {
			teardown()
		}
	}
	
	@MainActor
	private func preparePlayer() async {
		teardown()
		isLoading = true
		loadError = nil
		
		do {
			let playableURL = try await Self.resolvePlayableURL(for: url)
			guard !Task.isCancelled else { return }
			
			let item = AVPlayerItem(asset: AVURLAsset(url: playableURL))
			let avPlayer = AVPlayer(playerItem: item)
			player = avPlayer
			
			statusObservation = item.observe(\.status, options: [.initial, .new]) { observedItem, _ in
				let status = observedItem.status
				let errorMessage = observedItem.error?.localizedDescription
				Task { @MainActor in
					switch status {
					case .readyToPlay:
						isLoading = false
						loadError = nil
					case .failed:
						isLoading = false
						loadError = errorMessage ?? String(localized: "Unable to play this video.")
					case .unknown:
						break
					@unknown default:
						break
					}
				}
			}
			
			loopObserver = NotificationCenter.default.addObserver(
				forName: .AVPlayerItemDidPlayToEndTime,
				object: item,
				queue: .main
			) { _ in
				avPlayer.seek(to: .zero)
				avPlayer.play()
			}
			
			avPlayer.play()
		} catch {
			guard !Task.isCancelled,
				  !(error is CancellationError),
				  (error as? URLError)?.code != .cancelled
			else { return }
			isLoading = false
			loadError = error.localizedDescription
		}
	}
	
	@MainActor
	private func teardown() {
		statusObservation?.invalidate()
		statusObservation = nil
		if let loopObserver {
			NotificationCenter.default.removeObserver(loopObserver)
			self.loopObserver = nil
		}
		player?.pause()
		player = nil
	}
	
	private nonisolated static func resolvePlayableURL(for url: URL) async throws -> URL {
		var request = URLRequest(url: url, timeoutInterval: Double(15))
		request.httpMethod = "GET"
		request.setValue("bytes=0-1", forHTTPHeaderField: "Range")
		
		let (_, response) = try await URLSession.shared.data(for: request)
		guard let http = response as? HTTPURLResponse else {
			return url
		}
		guard (200..<300).contains(http.statusCode) else {
			throw LineupMediaError.httpError(http.statusCode)
		}
		if let contentType = http.value(forHTTPHeaderField: "Content-Type")?.lowercased(),
		   contentType.contains("text/html") {
			throw LineupMediaError.unsupportedStream
		}
		return http.url ?? url
	}
}

private enum LineupMediaError: LocalizedError {
	case httpError(Int)
	case unsupportedStream
	
	var errorDescription: String? {
		switch self {
		case .httpError(let code):
			return String(localized: "Video server returned HTTP \(code).")
		case .unsupportedStream:
			return String(localized: "Unsupported video stream format.")
		}
	}
}

private struct ZoomableLineupImageSheet: View {
	var url: URL
	var title: String
	
	@State private var scale: CGFloat = 1
	@GestureState private var pinchScale: CGFloat = 1
	@State private var offset: CGSize = .zero
	@GestureState private var dragTranslation: CGSize = .zero
	@State private var retryID = 0
	
	var body: some View {
		GeometryReader { geo in
			let effectiveScale = max(1, min(5, scale * pinchScale))
			let rawOffset = CGSize(
				width: offset.width + dragTranslation.width,
				height: offset.height + dragTranslation.height
			)
			let clampedOffset = Self.clampOffset(rawOffset, in: geo.size, scale: effectiveScale)
			
			ZStack {
				Color.black.ignoresSafeArea()
				
				AsyncImage(url: url) { phase in
					switch phase {
					case .success(let image):
						image
							.resizable()
							.scaledToFit()
							.scaleEffect(effectiveScale)
							.offset(clampedOffset)
							.frame(maxWidth: .infinity, maxHeight: .infinity)
							.contentShape(Rectangle())
							.gesture(
								SimultaneousGesture(
									MagnificationGesture()
										.updating($pinchScale) { value, state, _ in
											state = value
										}
										.onEnded { value in
											withAnimation(.easeOut(duration: Double(0.18))) {
												let next = scale * value
												if next < 1.1 {
													scale = 1
													offset = .zero
												} else {
													scale = min(5, next)
													offset = Self.clampOffset(offset, in: geo.size, scale: scale)
												}
											}
										},
									DragGesture()
										.updating($dragTranslation) { value, state, _ in
											if scale > 1.01 {
												state = value.translation
											}
										}
										.onEnded { value in
											guard scale > 1.01 else { return }
											let combined = CGSize(
												width: offset.width + value.translation.width,
												height: offset.height + value.translation.height
											)
											withAnimation(.easeOut(duration: Double(0.18))) {
												offset = Self.clampOffset(combined, in: geo.size, scale: scale)
											}
										}
								)
							)
							.onTapGesture(count: 2) {
								withAnimation(.easeInOut(duration: Double(0.2))) {
									if scale > 1.2 {
										scale = 1
										offset = .zero
									} else {
										scale = 2.5
									}
								}
							}
					case .empty:
						ProgressView()
							.tint(.white)
					case .failure:
						VStack(spacing: 12) {
							Image(systemName: "photo.badge.exclamationmark")
								.font(.largeTitle)
								.foregroundStyle(.secondary)
							Text("Failed to load lineup image")
								.font(.subheadline)
								.foregroundStyle(.secondary)
							Button {
								retryID &+= 1
							} label: {
								Text("Retry")
									.font(.subheadline.weight(.semibold))
									.foregroundStyle(.white)
									.padding(.horizontal, 14)
									.padding(.vertical, 8)
									.background(.tint, in: Capsule())
							}
						}
					@unknown default:
						EmptyView()
					}
				}
				.id(retryID)
			}
			.overlay(alignment: .topLeading) {
				SheetCloseButton()
			}
			.overlay(alignment: .bottom) {
				if scale <= 1.01 {
					Text("Pinch or double-tap to zoom")
						.font(.caption.weight(.medium))
						.foregroundStyle(.white.opacity(Double(0.85)))
						.padding(.horizontal, 12)
						.padding(.vertical, 6)
						.background(Color.black.opacity(Double(0.55)), in: Capsule())
						.padding(.bottom, 20)
						.allowsHitTesting(false)
				}
			}
		}
		.accessibilityLabel(title)
	}
	
	private static func clampOffset(_ raw: CGSize, in size: CGSize, scale: CGFloat) -> CGSize {
		guard scale > 1.01 else { return .zero }
		let maxX = (size.width * (scale - 1)) / 2
		let maxY = (size.height * (scale - 1)) / 2
		return CGSize(
			width: min(max(raw.width, -maxX), maxX),
			height: min(max(raw.height, -maxY), maxY)
		)
	}
}

private struct LineupsSearchableModifier: ViewModifier {
	let isEnabled: Bool
	@Binding var search: String

	func body(content: Content) -> some View {
		if isEnabled {
			content.searchable(text: $search, prompt: Text("Search line-ups, agents, or abilities"))
		} else {
			content
		}
	}
}

