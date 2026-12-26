import SwiftUI
import ReconBoltWidgetCore

// MARK: - Bundled VCRDB Crosshair Database

struct CrosshairDatabaseEntry: Codable, Identifiable, Hashable, Sendable {
	let id: Int
	let name: String
	let code: String
	let tags: [String]
	let copied: Int
	
	let searchableText: String
	let formattedCopies: String
	
	private enum CodingKeys: String, CodingKey {
		case id, name, code, tags, copied
	}
	
	init(id: Int, name: String, code: String, tags: [String], copied: Int) {
		self.id = id
		self.name = name
		self.code = code
		self.tags = tags
		self.copied = copied
		let tagString = tags.joined(separator: " ")
		self.searchableText = "\(name) \(tagString) \(code)".lowercased()
		self.formattedCopies = Self.formatCopies(copied)
	}
	
	init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		let decodedID = try container.decode(Int.self, forKey: .id)
		let decodedName = try container.decode(String.self, forKey: .name)
		let decodedCode = try container.decode(String.self, forKey: .code)
		let decodedTags = try container.decode([String].self, forKey: .tags)
		let decodedCopied = try container.decode(Int.self, forKey: .copied)
		self.init(id: decodedID, name: decodedName, code: decodedCode, tags: decodedTags, copied: decodedCopied)
	}
	
	private static func formatCopies(_ copied: Int) -> String {
		if copied >= 1_000_000 {
			return String(format: "%.1fM", Double(copied) / Double(1_000_000))
		} else if copied >= 1_000 {
			return "\(copied / 1_000)K"
		} else {
			return "\(copied)"
		}
	}
	
	func toProfile() -> CrosshairProfile? {
		guard var profile = CrosshairCodeCodec.parse(code) else { return nil }
		profile.name = name
		return profile
	}
}

enum CrosshairDatabaseFilter: String, CaseIterable, Identifiable {
	case all = "All Time"
	case team = "Pro / Team"
	case fun = "Fun"
	
	var id: String { rawValue }
	var localizedTitle: LocalizedStringKey { LocalizedStringKey(rawValue) }
}

@MainActor
final class CrosshairDatabaseStore: ObservableObject {
	static let shared = CrosshairDatabaseStore()
	
	@Published private(set) var totalCount = 0
	@Published private(set) var teamCount = 0
	@Published private(set) var funCount = 0
	@Published private(set) var isLoaded = false
	
	private var sqliteReader: CrosshairSQLiteReader?
	private var fallbackEntries: [CrosshairDatabaseEntry] = []
	private var fallbackTeamEntries: [CrosshairDatabaseEntry] = []
	private var fallbackFunEntries: [CrosshairDatabaseEntry] = []
	private var profileCache: [Int: CrosshairProfile] = [:]
	private var loadTask: Task<Void, Never>?
	
	func loadIfNeeded() async {
		guard !isLoaded else { return }
		if let loadTask {
			await loadTask.value
			return
		}
		let task = Task {
			enum LoadOutcome {
				case sqlite(CrosshairSQLiteReader, CrosshairSQLiteReader.Counts)
				case json([CrosshairDatabaseEntry], [CrosshairDatabaseEntry], [CrosshairDatabaseEntry])
				case empty
			}
			let outcome: LoadOutcome = await Task.detached(priority: .userInitiated) {
				guard let baseURL = BundledAssetsLocator.baseURL else {
					return .empty
				}
				let sqliteURL = baseURL.appendingPathComponent("vcrdb_crosshairs.sqlite")
				if let reader = CrosshairSQLiteReader(url: sqliteURL) {
					return .sqlite(reader, reader.counts())
				}
				let jsonURL = baseURL.appendingPathComponent("vcrdb_crosshairs.json")
				if let data = try? Data(contentsOf: jsonURL),
				   let decoded = try? JSONDecoder().decode([CrosshairDatabaseEntry].self, from: data) {
					let team = decoded.filter { $0.tags.contains("team") }
					let fun = decoded.filter { $0.tags.contains("fun") }
					return .json(decoded, team, fun)
				}
				return .empty
			}.value
			
			switch outcome {
			case .sqlite(let reader, let counts):
				self.sqliteReader = reader
				self.totalCount = counts.all
				self.teamCount = counts.team
				self.funCount = counts.fun
			case .json(let all, let team, let fun):
				self.fallbackEntries = all
				self.fallbackTeamEntries = team
				self.fallbackFunEntries = fun
				self.totalCount = all.count
				self.teamCount = team.count
				self.funCount = fun.count
			case .empty:
				break
			}
			self.isLoaded = true
			self.loadTask = nil
		}
		loadTask = task
		await task.value
	}
	
	func count(for filter: CrosshairDatabaseFilter) -> Int {
		switch filter {
		case .all: return totalCount
		case .team: return teamCount
		case .fun: return funCount
		}
	}
	
	private var profileCacheOrder: [Int] = []
	
	fileprivate func storeProfile(_ profile: CrosshairProfile, for id: Int) {
		if profileCache[id] == nil {
			if profileCache.count >= 300 {
				let dropCount = min(60, profileCacheOrder.count)
				for evictedID in profileCacheOrder.prefix(dropCount) {
					profileCache.removeValue(forKey: evictedID)
				}
				profileCacheOrder.removeFirst(dropCount)
			}
			profileCacheOrder.append(id)
		}
		profileCache[id] = profile
	}
	
	func profile(for entry: CrosshairDatabaseEntry) -> CrosshairProfile? {
		if let cached = profileCache[entry.id] {
			return cached
		}
		guard let parsed = entry.toProfile() else { return nil }
		storeProfile(parsed, for: entry.id)
		return parsed
	}
}

struct CrosshairDatabasePageItem: Identifiable, Equatable {
	var id: Int { entry.id }
	let entry: CrosshairDatabaseEntry
	let profile: CrosshairProfile
	
	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.entry.id == rhs.entry.id && lhs.profile.shareCode == rhs.profile.shareCode
	}
}

extension CrosshairDatabaseStore {
	func queryPageItems(
		query: String,
		filter: CrosshairDatabaseFilter,
		traits: Set<CrosshairTraitFilter> = [],
		limit: Int,
		offset: Int,
		includeCount: Bool = true
	) async -> (items: [CrosshairDatabasePageItem], totalCount: Int?) {
		if let reader = sqliteReader {
			let result = await Task.detached(priority: .userInitiated) {
				let page = reader.queryPage(
					query: query,
					filter: filter,
					traits: traits,
					limit: limit,
					offset: offset,
					includeCount: includeCount
				)
				let items = page.entries.compactMap { entry in
					entry.toProfile().map { CrosshairDatabasePageItem(entry: entry, profile: $0) }
				}
				return (items, page.totalCount)
			}.value
			for item in result.0 {
				storeProfile(item.profile, for: item.entry.id)
			}
			return result
		}
		let source: [CrosshairDatabaseEntry] = switch filter {
		case .all: fallbackEntries
		case .team: fallbackTeamEntries
		case .fun: fallbackFunEntries
		}
		let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
		let result = await Task.detached(priority: .userInitiated) {
			let filtered = source.filter { entry in
				(trimmed.isEmpty || entry.searchableText.contains(trimmed))
					&& traits.allSatisfy { $0.matches(code: entry.code) }
			}
			let total: Int? = includeCount ? filtered.count : nil
			guard offset < filtered.count else { return ([CrosshairDatabasePageItem](), total) }
			let end = min(filtered.count, offset + max(0, limit))
			let items = filtered[offset..<end].compactMap { entry in
				entry.toProfile().map { CrosshairDatabasePageItem(entry: entry, profile: $0) }
			}
			return (items, total)
		}.value
		for item in result.0 {
			storeProfile(item.profile, for: item.entry.id)
		}
		return result
	}
}

extension CrosshairDatabaseStore {
	func queryPage(
		query: String,
		filter: CrosshairDatabaseFilter,
		traits: Set<CrosshairTraitFilter> = [],
		limit: Int,
		offset: Int
	) async -> (entries: [CrosshairDatabaseEntry], totalCount: Int) {
		let res = await queryPageItems(
			query: query,
			filter: filter,
			traits: traits,
			limit: limit,
			offset: offset,
			includeCount: true
		)
		return (res.items.map(\.entry), res.totalCount ?? res.items.count)
	}
}
