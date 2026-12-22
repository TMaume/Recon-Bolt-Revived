import ReconBoltWidgetCore
import Foundation
import Combine

enum LineupSide: String, CaseIterable, Identifiable {
	case all = ""
	case attack
	case defense
	
	var id: String { rawValue }
	
	var displayName: String {
		switch self {
		case .all: return String(localized: "All Sides")
		case .attack: return String(localized: "Attack")
		case .defense: return String(localized: "Defense")
		}
	}
	
	var queryValue: String? {
		switch self {
		case .all: return nil
		case .attack: return "Attack"
		case .defense: return "Defense"
		}
	}
}

enum LineupSort: String, CaseIterable, Identifiable {
	case top
	case trending
	case views
	
	var id: String { rawValue }
	
	var displayName: String {
		switch self {
		case .top: return String(localized: "Top Rated")
		case .trending: return String(localized: "Newest")
		case .views: return String(localized: "Most Viewed")
		}
	}
}

struct LineupPoint: Codable, Equatable, Hashable, Sendable {
	var x: Double
	var y: Double
}

struct LineupGuide: Identifiable, Codable, Equatable {
	var id: String
	var title: String
	var map: String?
	var agent: String?
	var ability: String?
	var side: String?
	var difficulty: String?
	var videoURL: URL?
	var imageURL: URL?
	var views: Int?
	var votes: Int?
	var createdAt: Date?
	var startPosition: LineupPoint?
	var endPosition: LineupPoint?
	var pathPoints: [LineupPoint] = []
	var lineupType: String?
	
	static let siteURL = URL(string: "https://tricks.gg/lineups")!
	
	var pageURL: URL {
		let encodedID = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
		return URL(string: "https://tricks.gg/lineups/\(encodedID)") ?? Self.siteURL
	}
	
	var youtubeVideoID: String? {
		guard let videoURL,
			  let components = URLComponents(url: videoURL, resolvingAgainstBaseURL: false),
			  let host = components.host?.lowercased()
		else { return nil }
		
		let candidate: String?
		if host == "youtu.be" || host.hasSuffix(".youtu.be") {
			candidate = videoURL.pathComponents.first { $0 != "/" }
		} else if host.contains("youtube.com") || host.contains("youtube-nocookie.com") {
			if let v = components.queryItems?.first(where: { $0.name == "v" })?.value, !v.isEmpty {
				candidate = v
			} else {
				let parts = videoURL.pathComponents
				if let idx = parts.firstIndex(where: { $0 == "embed" || $0 == "shorts" }),
				   idx + 1 < parts.count {
					candidate = parts[idx + 1]
				} else {
					candidate = nil
				}
			}
		} else {
			candidate = nil
		}
		
		guard let raw = candidate?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
			return nil
		}
		let isValid = raw.unicodeScalars.allSatisfy { scalar in
			(scalar.value >= 48 && scalar.value <= 57)
				|| (scalar.value >= 65 && scalar.value <= 90)
				|| (scalar.value >= 97 && scalar.value <= 122)
				|| scalar == "-"
				|| scalar == "_"
		}
		return isValid ? raw : nil
	}
	
	var youtubeThumbnailURL: URL? {
		guard let ytID = youtubeVideoID else { return nil }
		return URL(string: "https://i.ytimg.com/vi/\(ytID)/hqdefault.jpg")
	}
	
	var listThumbnailURL: URL? {
		imageURL ?? youtubeThumbnailURL
	}
	
	private enum CodingKeys: String, CodingKey {
		case id
		case title
		case map
		case agent
		case ability
		case side
		case difficulty
		case videoUrl
		case imageUrl
		case views
		case voteCount
		case createdAt
		case startPosition
		case endPosition
		case pathPoints
		case type
	}
	
	private struct RawPathNode: Decodable {
		var position: LineupPoint?
	}
	
	init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		if let str = try? container.decode(String.self, forKey: .id) {
			id = str
		} else if let intID = try? container.decode(Int.self, forKey: .id) {
			id = String(intID)
		} else {
			id = UUID().uuidString
		}
		title = try container.decodeIfPresent(String.self, forKey: .title) ?? String(localized: "Untitled Line-Up")
		map = try container.decodeIfPresent(String.self, forKey: .map)
		agent = try container.decodeIfPresent(String.self, forKey: .agent)
		ability = try container.decodeIfPresent(String.self, forKey: .ability)
		side = try container.decodeIfPresent(String.self, forKey: .side)
		difficulty = try container.decodeIfPresent(String.self, forKey: .difficulty)
		videoURL = try container.decodeIfPresent(String.self, forKey: .videoUrl).flatMap(Self.absoluteURL)
		imageURL = try container.decodeIfPresent(String.self, forKey: .imageUrl).flatMap(Self.absoluteURL)
		views = try container.decodeIfPresent(Int.self, forKey: .views)
		votes = try container.decodeIfPresent(Int.self, forKey: .voteCount)
		createdAt = try container.decodeIfPresent(String.self, forKey: .createdAt).flatMap(Self.date(from:))
		startPosition = Self.decodePoint(from: container, forKey: .startPosition)
		endPosition = Self.decodePoint(from: container, forKey: .endPosition)
		pathPoints = Self.decodePathPoints(from: container, forKey: .pathPoints)
		lineupType = try container.decodeIfPresent(String.self, forKey: .type)
	}
	
	func encode(to encoder: Encoder) throws {
		var container = encoder.container(keyedBy: CodingKeys.self)
		try container.encode(id, forKey: .id)
		try container.encode(title, forKey: .title)
		try container.encodeIfPresent(map, forKey: .map)
		try container.encodeIfPresent(agent, forKey: .agent)
		try container.encodeIfPresent(ability, forKey: .ability)
		try container.encodeIfPresent(side, forKey: .side)
		try container.encodeIfPresent(difficulty, forKey: .difficulty)
		try container.encodeIfPresent(videoURL?.absoluteString, forKey: .videoUrl)
		try container.encodeIfPresent(imageURL?.absoluteString, forKey: .imageUrl)
		try container.encodeIfPresent(views, forKey: .views)
		try container.encodeIfPresent(votes, forKey: .voteCount)
		try container.encodeIfPresent(createdAt?.formatted(.iso8601), forKey: .createdAt)
		try container.encodeIfPresent(startPosition, forKey: .startPosition)
		try container.encodeIfPresent(endPosition, forKey: .endPosition)
		if !pathPoints.isEmpty {
			try container.encode(pathPoints, forKey: .pathPoints)
		}
		try container.encodeIfPresent(lineupType, forKey: .type)
	}
	
	private static func decodePoint(
		from container: KeyedDecodingContainer<CodingKeys>,
		forKey key: CodingKeys
	) -> LineupPoint? {
		if let direct = try? container.decodeIfPresent(LineupPoint.self, forKey: key),
		   direct.x.isFinite, direct.y.isFinite {
			return direct
		}
		if let rawJSON = try? container.decodeIfPresent(String.self, forKey: key),
		   let data = rawJSON.data(using: .utf8),
		   let parsed = try? JSONDecoder().decode(LineupPoint.self, from: data),
		   parsed.x.isFinite, parsed.y.isFinite {
			return parsed
		}
		return nil
	}
	
	private static func decodePathPoints(
		from container: KeyedDecodingContainer<CodingKeys>,
		forKey key: CodingKeys
	) -> [LineupPoint] {
		if let direct = try? container.decodeIfPresent([LineupPoint].self, forKey: key) {
			return direct.filter { $0.x.isFinite && $0.y.isFinite }
		}
		if let rawJSON = try? container.decodeIfPresent(String.self, forKey: key),
		   let data = rawJSON.data(using: .utf8) {
			if let wrapped = try? JSONDecoder().decode([RawPathNode].self, from: data) {
				return wrapped.compactMap(\.position).filter { $0.x.isFinite && $0.y.isFinite }
			}
			if let flat = try? JSONDecoder().decode([LineupPoint].self, from: data) {
				return flat.filter { $0.x.isFinite && $0.y.isFinite }
			}
		}
		return []
	}
	
	private static func absoluteURL(_ string: String) -> URL? {
		let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !trimmed.isEmpty else { return nil }
		
		let normalized: String
		if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
			normalized = trimmed
		} else if trimmed.hasPrefix("/") {
			normalized = "https://tricks.gg\(trimmed)"
		} else {
			normalized = "https://tricks.gg/\(trimmed)"
		}
		
		let beforeHash: String
		let fragmentPart: String
		if let hashIndex = normalized.firstIndex(of: "#") {
			beforeHash = String(normalized[..<hashIndex])
			fragmentPart = String(normalized[hashIndex...])
		} else {
			beforeHash = normalized
			fragmentPart = ""
		}
		
		let baseAndPath: String
		let queryPart: String
		if let queryIndex = beforeHash.firstIndex(of: "?") {
			baseAndPath = String(beforeHash[..<queryIndex])
			queryPart = String(beforeHash[queryIndex...])
		} else {
			baseAndPath = beforeHash
			queryPart = ""
		}
		
		guard let schemeRange = baseAndPath.range(of: "://"),
			  let pathStart = baseAndPath[schemeRange.upperBound...].firstIndex(of: "/")
		else {
			return URL(string: normalized)
		}
		
		let origin = String(baseAndPath[..<pathStart])
		let rawPath = String(baseAndPath[pathStart...])
		let decodedPath = rawPath.removingPercentEncoding ?? rawPath
		var allowed = CharacterSet.urlPathAllowed
		allowed.remove(charactersIn: "{} ")
		let encodedPath = decodedPath.addingPercentEncoding(withAllowedCharacters: allowed) ?? decodedPath
		return URL(string: origin + encodedPath + queryPart + fragmentPart)
	}
	
	private static let isoFractional = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
	private static let isoStandard = Date.ISO8601FormatStyle(includingFractionalSeconds: false)
	
	private static func date(from string: String) -> Date? {
		(try? Date(string, strategy: isoFractional))
			?? (try? Date(string, strategy: isoStandard))
	}
}

@MainActor
final class LineupsManager: ObservableObject {
	@Published var guides: [LineupGuide] = []
	@Published var favorites: [LineupGuide] = []
	@Published var isLoading = false
	@Published var errorMessage: String?
	
	private let favoritesFilename = "LineupFavorites.v2.json"
	private let endpoint = URL(string: "https://tricks.gg/api/lineups")!
	private var fetchGeneration = 0
	private var activeFetchTask: Task<(Data, URLResponse), Error>?
	private var favoriteIDs: Set<String> = []
	private var hasLoadedFromDisk = false
	private var initialLoadTask: Task<Void, Never>?
	private var pendingRemovedIDs: Set<String> = []
	private var pendingSaveTask: Task<Void, Never>?
	
	init() {
		initialLoadTask = Task { @MainActor [weak self] in
			guard let self else { return }
			let loaded = await LocalJSONStore.loadAsync([LineupGuide].self, from: self.favoritesFilename) ?? []
			self.mergeDiskFavorites(loaded)
		}
	}
	
	func waitUntilLoaded() async {
		if let initialLoadTask, !hasLoadedFromDisk {
			await initialLoadTask.value
		}
	}
	
	private func mergeDiskFavorites(_ diskFavorites: [LineupGuide]) {
		hasLoadedFromDisk = true
		guard !diskFavorites.isEmpty else {
			pendingRemovedIDs.removeAll()
			return
		}
		if favorites.isEmpty && pendingRemovedIDs.isEmpty {
			applyFavorites(diskFavorites)
			return
		}
		var working = favorites
		var seenIDs = Set(working.map(\.id))
		for item in diskFavorites {
			guard !pendingRemovedIDs.contains(item.id), seenIDs.insert(item.id).inserted else { continue }
			working.append(item)
		}
		pendingRemovedIDs.removeAll()
		applyFavorites(working)
	}
	
	private func applyFavorites(_ newFavorites: [LineupGuide]) {
		favorites = newFavorites
		favoriteIDs = Set(newFavorites.map(\.id))
	}
	
	func isFavorite(_ guide: LineupGuide) -> Bool {
		favoriteIDs.contains(guide.id)
	}
	
	func toggleFavorite(_ guide: LineupGuide) {
		var working = favorites
		if favoriteIDs.contains(guide.id) {
			if !hasLoadedFromDisk {
				pendingRemovedIDs.insert(guide.id)
			}
			working.removeAll { $0.id == guide.id }
		} else {
			pendingRemovedIDs.remove(guide.id)
			working.insert(guide, at: 0)
		}
		applyFavorites(working)
		persistFavorites()
	}
	
	@discardableResult
	func importFavorites(_ incoming: [LineupGuide], replaceAll: Bool) async -> Int {
		await waitUntilLoaded()
		pendingSaveTask?.cancel()
		var working = replaceAll ? [] : favorites
		var indexByID = Dictionary(working.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { first, _ in first })
		var changedCount = 0
		
		for guide in incoming {
			if let idx = indexByID[guide.id] {
				if working[idx] != guide {
					working[idx] = guide
					changedCount += 1
				}
			} else {
				indexByID[guide.id] = working.count
				working.append(guide)
				changedCount += 1
			}
		}
		
		applyFavorites(working)
		await LocalJSONStore.saveAndWait(favorites, to: favoritesFilename)
		return replaceAll ? working.count : changedCount
	}
	
	private func persistFavorites() {
		if hasLoadedFromDisk {
			LocalJSONStore.save(favorites, to: favoritesFilename)
		} else {
			pendingSaveTask?.cancel()
			pendingSaveTask = Task { @MainActor [weak self] in
				await self?.waitUntilLoaded()
				guard let self, !Task.isCancelled else { return }
				LocalJSONStore.save(self.favorites, to: self.favoritesFilename)
			}
		}
	}
	
	static let supportedTricksMaps: [String] = [
		"Abyss", "Ascent", "Bind", "Breeze", "Corrode", "Fracture",
		"Haven", "Icebox", "Lotus", "Pearl", "Split", "Summit", "Sunset",
	]
	
	static func canonicalTricksMapName(for rawName: String?) -> String? {
		guard let rawName else { return nil }
		let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !trimmed.isEmpty else { return nil }
		if let exact = supportedTricksMaps.first(where: { $0.localizedCaseInsensitiveCompare(trimmed) == .orderedSame }) {
			return exact
		}
		return supportedTricksMaps.first { trimmed.localizedCaseInsensitiveContains($0) }
	}
	
	static func tricksMapSVGURL(for mapKey: String) -> URL? {
		let canonical = canonicalTricksMapName(for: mapKey) ?? mapKey
		let encoded = canonical.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? canonical
		return URL(string: "https://tricks.gg/maps/\(encoded).svg")
	}
	
	static func tricksMapPNGFallbackURL(for mapKey: String) -> URL? {
		let canonical = canonicalTricksMapName(for: mapKey) ?? mapKey
		let encoded = canonical.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? canonical
		return URL(string: "https://tricks.gg/maps/\(encoded).png")
	}
	
	func sortGuides(by sort: LineupSort) {
		guides = Self.sorted(guides, by: sort)
	}
	
	func fetchGuides(
		mapKey: String?,
		agentKey: String?,
		side: LineupSide,
		sort: LineupSort,
		limit: Int? = nil
	) async {
		activeFetchTask?.cancel()
		fetchGeneration += 1
		let gen = fetchGeneration
		isLoading = true
		errorMessage = nil
		defer {
			if gen == fetchGeneration {
				isLoading = false
			}
		}
		
		guard var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false) else {
			errorMessage = String(localized: "Invalid endpoint URL.")
			return
		}
		
		var queryItems: [URLQueryItem] = []
		if let mapKey, !mapKey.isEmpty {
			let resolvedMap = Self.canonicalTricksMapName(for: mapKey) ?? mapKey
			queryItems.append(.init(name: "map", value: resolvedMap))
		}
		if let agent = agentKey.flatMap(Self.queryAgentName) {
			queryItems.append(.init(name: "agent", value: agent))
		}
		if let sideValue = side.queryValue {
			queryItems.append(.init(name: "side", value: sideValue))
		}
		if let limit, limit > 0 {
			queryItems.append(.init(name: "limit", value: String(limit)))
		}
		components.queryItems = queryItems.isEmpty ? nil : queryItems
		
		guard let url = components.url else {
			errorMessage = String(localized: "Failed to build request URL.")
			return
		}
		
		var request = URLRequest(url: url, timeoutInterval: 20)
		request.setValue("application/json", forHTTPHeaderField: "Accept")
		
		let fetchTask = Task<(Data, URLResponse), Error> {
			try await URLSession.shared.data(for: request)
		}
		activeFetchTask = fetchTask
		
		do {
			let (data, response) = try await fetchTask.value
			guard !Task.isCancelled, gen == fetchGeneration else { return }
			if let http = response as? HTTPURLResponse {
				if http.statusCode == 403 {
					errorMessage = String(localized: "Tricks.gg is blocking this network right now. You can still browse line-ups in Safari.")
					return
				}
				if !(200..<300).contains(http.statusCode) {
					errorMessage = String(localized: "Tricks.gg returned HTTP \(http.statusCode).")
					return
				}
			}
			let sortedGuides = try await Task.detached(priority: .userInitiated) {
				let decoded = try JSONDecoder().decode(LineupResponse.self, from: data)
				return Self.sorted(decoded.lineups, by: sort)
			}.value
			guard !Task.isCancelled, gen == fetchGeneration else { return }
			guides = sortedGuides
		} catch {
			guard !Task.isCancelled, gen == fetchGeneration else { return }
			if error is CancellationError || (error as? URLError)?.code == .cancelled {
				return
			}
			errorMessage = error.localizedDescription
		}
	}
	
	private nonisolated static func sorted(_ lineups: [LineupGuide], by sort: LineupSort) -> [LineupGuide] {
		switch sort {
		case .top:
			return lineups.sorted {
				if ($0.votes ?? 0) != ($1.votes ?? 0) {
					return ($0.votes ?? 0) > ($1.votes ?? 0)
				}
				return ($0.views ?? 0) > ($1.views ?? 0)
			}
		case .trending:
			return lineups.sorted { ($0.createdAt ?? .distantPast) > ($1.createdAt ?? .distantPast) }
		case .views:
			return lineups.sorted { ($0.views ?? 0) > ($1.views ?? 0) }
		}
	}
	
	private static func queryAgentName(_ name: String) -> String? {
		let stripped = name.filter { $0.isLetter || $0.isNumber }
		return stripped.isEmpty ? nil : stripped
	}
}

private struct LineupResponse: Decodable {
	var lineups: [LineupGuide]
}
