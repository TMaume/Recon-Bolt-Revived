import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

// MARK: - Studio Enums & Building Blocks

enum ProfileStudioBlock: String, Codable, CaseIterable, Identifiable, Hashable {
	case badges = "Badges"
	case ranks = "Ranks"
	case agent = "Agent"
	case skins = "Skins"
	case buddy = "Gun Buddy"
	case crosshair = "Crosshair"
	case map = "Favorite Map"
	case performance = "K/D • HS% • ACS"
	case recentForm = "Recent Form & Top Agents"
	case stats = "Act & Career Stats"
	case currencies = "Currencies"
	case collection = "Collection"
	
	var id: String { rawValue }
	
	var localizedTitle: LocalizedStringKey {
		LocalizedStringKey(rawValue)
	}
	
	var icon: String {
		switch self {
		case .badges: return "tag.fill"
		case .ranks: return "shield.lefthalf.filled"
		case .agent: return "person.fill"
		case .skins: return "sparkles"
		case .buddy: return "star.circle.fill"
		case .crosshair: return "scope"
		case .map: return "map.fill"
		case .performance: return "chart.line.uptrend.xyaxis"
		case .recentForm: return "clock.badge.checkmark"
		case .stats: return "chart.bar.fill"
		case .currencies: return "creditcard.fill"
		case .collection: return "square.grid.2x2.fill"
		}
	}
}

struct ProfileStudioBadge: Identifiable, Codable, Equatable, Hashable {
	var id: UUID = UUID()
	var text: String
	var icon: String = "star.fill"
	var hexColor: String = "F0054FFF"
	
	static let availableIcons: [String] = [
		"star.fill", "flame.fill", "bolt.fill", "crown.fill", "scope",
		"shield.fill", "globe", "headphones", "gamecontroller.fill", "trophy.fill",
		"heart.fill", "sparkles", "target", "flag.fill"
	]
	
	static let presetColors: [(name: String, hex: String)] = [
		(String(localized: "Crimson"), "F0054FFF"),
		(String(localized: "Blue"), "3898FFFF"),
		(String(localized: "Emerald"), "29D68FFF"),
		(String(localized: "Gold"), "F2C247FF"),
		(String(localized: "Purple"), "C78AF5FF"),
		(String(localized: "Cyan"), "47C2D6FF"),
		(String(localized: "White"), "FFFFFFFF")
	]
}

enum ProfileStudioRatio: String, Codable, CaseIterable, Identifiable, Hashable {
	case feed = "Feed"
	case story = "Story 9:16"
	var id: String { rawValue }
	var localizedTitle: LocalizedStringKey { LocalizedStringKey(rawValue) }
}

enum ProfileStudioLayoutMode: String, Codable, CaseIterable, Identifiable, Hashable {
	case banner = "Banner"
	case poster = "Poster"
	case compact = "Compact"
	case centered = "Centered"
	case minimal = "Minimal"
	var id: String { rawValue }
	var localizedTitle: LocalizedStringKey { LocalizedStringKey(rawValue) }
	var localizedName: String {
		switch self {
		case .banner: return String(localized: "Banner")
		case .poster: return String(localized: "Poster")
		case .compact: return String(localized: "Compact")
		case .centered: return String(localized: "Centered")
		case .minimal: return String(localized: "Minimal")
		}
	}
}

enum ProfileStudioTileStyle: String, Codable, CaseIterable, Identifiable, Hashable {
	case softRounded = "Soft"
	case tacticalSharp = "Sharp"
	case outline = "Outline"
	case minimalist = "Flat"
	var id: String { rawValue }
	var localizedTitle: LocalizedStringKey { LocalizedStringKey(rawValue) }
}

enum ProfileStudioTheme: String, Codable, CaseIterable, Identifiable, Hashable {
	case tactical = "Tactical"
	case dualGlow = "Dual Glow"
	case blurredBanner = "Blurred Banner"
	case luminous = "Luminous"
	case tacticalGrid = "Tactical Grid"
	case scanlines = "Scanlines"
	case frostedGlass = "Frosted Glass"
	var id: String { rawValue }
	var localizedTitle: LocalizedStringKey { LocalizedStringKey(rawValue) }
	var localizedName: String {
		switch self {
		case .tactical: return String(localized: "Tactical")
		case .dualGlow: return String(localized: "Dual Glow")
		case .blurredBanner: return String(localized: "Blurred Banner")
		case .luminous: return String(localized: "Luminous")
		case .tacticalGrid: return String(localized: "Tactical Grid")
		case .scanlines: return String(localized: "Scanlines")
		case .frostedGlass: return String(localized: "Frosted Glass")
		}
	}
}

enum ProfileStudioGlowMode: String, Codable, CaseIterable, Identifiable, Hashable {
	case app = "App Color"
	case rank = "Rank Color"
	case agent = "Agent Color"
	case custom = "Custom Color"
	case none = "Off"
	var id: String { rawValue }
	var localizedTitle: LocalizedStringKey { LocalizedStringKey(rawValue) }
}

enum ProfileStudioBorderStyle: String, Codable, CaseIterable, Identifiable, Hashable {
	case none = "None"
	case hairline = "Hairline"
	case doubleTactical = "Tactical Corners"
	case neonGlow = "Neon Glow"
	var id: String { rawValue }
	var localizedTitle: LocalizedStringKey { LocalizedStringKey(rawValue) }
}

enum ProfileStudioTypography: String, Codable, CaseIterable, Identifiable, Hashable {
	case modern = "Rounded"
	case mono = "Tactical Mono"
	case editorial = "Editorial"
	var id: String { rawValue }
	var localizedTitle: LocalizedStringKey { LocalizedStringKey(rawValue) }
}

enum ProfileStudioFooterStyle: String, Codable, CaseIterable, Identifiable, Hashable {
	case full = "Full"
	case iconOnly = "Icon Only"
	case hidden = "Hidden"
	var id: String { rawValue }
	var localizedTitle: LocalizedStringKey { LocalizedStringKey(rawValue) }
}

enum ProfileStudioAgentStyle: String, Codable, CaseIterable, Identifiable, Hashable {
	case compact = "Icon"
	case encyclopedia = "Portrait (Dark)"
	case brightPortrait = "Portrait (Bright)"
	case encyclopediaGradient = "Portrait (Agent Gradient)"
	var id: String { rawValue }
	var localizedTitle: LocalizedStringKey { LocalizedStringKey(rawValue) }
}

enum ProfileStudioSkinMode: String, Codable, CaseIterable, Identifiable, Hashable {
	case none = "None"
	case single = "Single Skin"
	case dual = "Dual Loadout"
	var id: String { rawValue }
	var localizedTitle: LocalizedStringKey { LocalizedStringKey(rawValue) }
}

enum ProfileStudioCollectionMode: String, Codable, CaseIterable, Identifiable, Hashable {
	case none = "None"
	case summary = "Summary"
	case rarity = "Rarity Breakdown"
	var id: String { rawValue }
	var localizedTitle: LocalizedStringKey { LocalizedStringKey(rawValue) }
}

// MARK: - Main Design Model

struct ProfileStudioDesign: Identifiable, Codable, Equatable, Hashable {
	var id: UUID = UUID()
	var name: String
	
	// Canvas & Order
	var ratio: ProfileStudioRatio = .feed
	var layoutMode: ProfileStudioLayoutMode = .banner
	var tileStyle: ProfileStudioTileStyle = .softRounded
	var blockOrder: [ProfileStudioBlock] = ProfileStudioBlock.allCases
	
	// Theme & Visuals
	var cardTheme: ProfileStudioTheme = .tactical
	var glowMode: ProfileStudioGlowMode = .app
	var customColorHex: String = "F0054FFF"
	var borderStyle: ProfileStudioBorderStyle = .hairline
	var typography: ProfileStudioTypography = .modern
	var backdropOpacity: Double = 0.42
	var backdropBlur: Double = 16
	var footerStyle: ProfileStudioFooterStyle = .full
	
	// Identity
	var customCardRawID: String = ""
	var showRiotID: Bool = true
	var showLevelAndTitle: Bool = true
	var customTagline: String = ""
	
	// Badges (up to 4)
	var badges: [ProfileStudioBadge] = []
	
	// Cosmetics
	var showFavoriteAgent: Bool = true
	var agentStyle: ProfileStudioAgentStyle = .compact
	var favoriteAgentRawID: String = ""
	var skinMode: ProfileStudioSkinMode = .single
	var favoriteWeaponRawID: String = ""
	var favoriteSkinRawID: String = ""
	var secondaryWeaponRawID: String = ""
	var secondarySkinRawID: String = ""
	var favoriteBuddyRawID: String = ""
	var savedCrosshairID: String = ""
	var showCrosshairCode: Bool = false
	var favoriteMapRawID: String = ""
	
	// Ranks & Stats
	var showCurrentRank: Bool = true
	var showPeakRank: Bool = true
	var showTargetRank: Bool = false
	var targetRankNumber: Int = 0
	var showActStats: Bool = true
	var showCareerTotals: Bool = false
	var showPerformance: Bool = true
	var showRecentForm: Bool = true
	var showTopAgents: Bool = false
	
	// Economy
	var showCurrencies: Bool = false
	var showVP: Bool = true
	var showRP: Bool = true
	var showKC: Bool = true
	var collectionMode: ProfileStudioCollectionMode = .none
}

// MARK: - Quick Starters

enum ProfileStudioQuickStarter: String, CaseIterable, Identifiable {
	case blank = "Blank Card"
	case aesthetic = "Aesthetic / Flex"
	case ranked = "Ranked Grinder"
	case collector = "Collector & Economy"
	
	var id: String { rawValue }
	
	var localizedTitle: LocalizedStringKey {
		LocalizedStringKey(rawValue)
	}
	
	var icon: String {
		switch self {
		case .blank: return "doc.badge.plus"
		case .aesthetic: return "sparkles"
		case .ranked: return "trophy.fill"
		case .collector: return "creditcard.fill"
		}
	}
	
	var subtitle: LocalizedStringKey {
		switch self {
		case .blank: return "Start clean from scratch"
		case .aesthetic: return "Blurred banner, full agent & badges"
		case .ranked: return "Tactical grid, K/D, form & rank aura"
		case .collector: return "Glass theme, VP/RP/KC & skins"
		}
	}
	
	func makeDesign(index: Int) -> ProfileStudioDesign {
		switch self {
		case .blank:
			return ProfileStudioDesign(
				name: String(localized: "Card \(index)"),
				layoutMode: .compact,
				showFavoriteAgent: false,
				skinMode: .none,
				showPeakRank: false,
				showActStats: false,
				showPerformance: false,
				showRecentForm: false
			)
		case .aesthetic:
			return ProfileStudioDesign(
				name: String(localized: "Aesthetic \(index)"),
				layoutMode: .poster,
				tileStyle: .softRounded,
				cardTheme: .blurredBanner,
				glowMode: .agent,
				borderStyle: .doubleTactical,
				typography: .editorial,
				badges: [
					ProfileStudioBadge(text: String(localized: "Main"), icon: "star.fill", hexColor: "C78AF5FF"),
					ProfileStudioBadge(text: String(localized: "Vibes"), icon: "sparkles", hexColor: "3898FFFF")
				],
				showFavoriteAgent: true,
				agentStyle: .encyclopedia,
				skinMode: .single,
				showTargetRank: true,
				showActStats: false,
				showPerformance: false,
				showRecentForm: false
			)
		case .ranked:
			return ProfileStudioDesign(
				name: String(localized: "Ranked \(index)"),
				layoutMode: .compact,
				tileStyle: .tacticalSharp,
				cardTheme: .tacticalGrid,
				glowMode: .rank,
				borderStyle: .neonGlow,
				typography: .mono,
				badges: [
					ProfileStudioBadge(text: String(localized: "Grinding"), icon: "flame.fill", hexColor: "F0054FFF")
				],
				showFavoriteAgent: false,
				skinMode: .none,
				showTargetRank: true,
				showActStats: true,
				showCareerTotals: true,
				showPerformance: true,
				showRecentForm: true,
				showTopAgents: true
			)
		case .collector:
			return ProfileStudioDesign(
				name: String(localized: "Collector \(index)"),
				layoutMode: .banner,
				tileStyle: .outline,
				cardTheme: .frostedGlass,
				glowMode: .app,
				borderStyle: .neonGlow,
				showFavoriteAgent: false,
				skinMode: .dual,
				showPeakRank: false,
				showActStats: false,
				showPerformance: false,
				showRecentForm: false,
				showCurrencies: true,
				collectionMode: .rarity
			)
		}
	}
}

// MARK: - Store (0 to 16 Saved Designs in Cache)

@MainActor
final class ProfileStudioStore: ObservableObject {
	nonisolated static let maxDesigns = 16
	private static let filename = "profile_studio_designs.json"
	private static let legacyStorageKey = "ProfileStudio.savedDesigns.v2"
	
	@Published var designs: [ProfileStudioDesign] = []
	private var persistTask: Task<Void, Never>?
	private var loadTask: Task<Void, Never>?
	private var deletedIDsBeforeLoad: Set<UUID> = []
	
	init() {
		loadTask = Task { @MainActor [weak self] in
			let loaded: [ProfileStudioDesign]?
			if let fromDisk = await LocalJSONStore.loadAsync([ProfileStudioDesign].self, from: Self.filename) {
				loaded = Array(fromDisk.prefix(Self.maxDesigns))
			} else if let legacyData = UserDefaults.standard.data(forKey: Self.legacyStorageKey),
					  let decoded = try? JSONDecoder().decode([ProfileStudioDesign].self, from: legacyData) {
				let migrated = Array(decoded.prefix(Self.maxDesigns))
				LocalJSONStore.save(migrated, to: Self.filename)
				UserDefaults.standard.removeObject(forKey: Self.legacyStorageKey)
				loaded = migrated
			} else {
				loaded = nil
			}
			guard let self, !Task.isCancelled else { return }
			if let loaded {
				if self.designs.isEmpty && self.deletedIDsBeforeLoad.isEmpty {
					self.designs = loaded
				} else {
					let existingIDs = Set(self.designs.map(\.id))
					let merged = loaded.filter { !existingIDs.contains($0.id) && !self.deletedIDsBeforeLoad.contains($0.id) }
					self.designs = Array((self.designs + merged).prefix(Self.maxDesigns))
				}
			}
			self.deletedIDsBeforeLoad.removeAll()
			self.loadTask = nil
		}
	}
	
	var canAddMore: Bool { designs.count < Self.maxDesigns }
	
	@discardableResult
	func create(from starter: ProfileStudioQuickStarter) -> ProfileStudioDesign? {
		guard canAddMore else { return nil }
		let design = starter.makeDesign(index: designs.count + 1)
		designs.insert(design, at: 0)
		persistNow()
		return design
	}
	
	func update(_ design: ProfileStudioDesign) {
		guard let idx = designs.firstIndex(where: { $0.id == design.id }) else { return }
		designs[idx] = design
		schedulePersist()
	}
	
	func duplicate(_ design: ProfileStudioDesign) {
		guard canAddMore else { return }
		var copy = design
		copy.id = UUID()
		copy.name = String(localized: "\(copy.name) Copy")
		designs.insert(copy, at: 0)
		ProfileStudioThumbnailCache.shared.copyThumbnail(from: design.id, to: copy.id)
		persistNow()
	}
	
	func rename(_ id: UUID, to newName: String) {
		let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !trimmed.isEmpty, let idx = designs.firstIndex(where: { $0.id == id }) else { return }
		designs[idx].name = trimmed
		persistNow()
	}
	
	func delete(_ id: UUID) {
		if loadTask != nil {
			deletedIDsBeforeLoad.insert(id)
		}
		designs.removeAll { $0.id == id }
		ProfileStudioThumbnailCache.shared.removeThumbnail(for: id)
		persistNow()
	}
	
	func flushPendingSave() {
		guard persistTask != nil else { return }
		persistTask?.cancel()
		persistTask = nil
		persistNow()
	}
	
	private func schedulePersist() {
		persistTask?.cancel()
		persistTask = Task { [weak self] in
			try? await Task.sleep(nanoseconds: 350_000_000)
			guard !Task.isCancelled else { return }
			self?.persistNow()
		}
	}
	
	private func persistNow() {
		persistTask = nil
		LocalJSONStore.save(designs, to: Self.filename)
	}
	
	static func exportDesignsForBackup() -> [ProfileStudioDesign] {
		if let loaded = LocalJSONStore.load([ProfileStudioDesign].self, from: filename) {
			return Array(loaded.prefix(maxDesigns))
		}
		if let legacyData = UserDefaults.standard.data(forKey: legacyStorageKey),
		   let decoded = try? JSONDecoder().decode([ProfileStudioDesign].self, from: legacyData) {
			return Array(decoded.prefix(maxDesigns))
		}
		return []
	}
	
	@discardableResult
	static func importDesignsFromBackup(_ incoming: [ProfileStudioDesign], replaceAll: Bool) -> Int {
		var result: [ProfileStudioDesign] = replaceAll ? [] : exportDesignsForBackup()
		for item in incoming {
			if let idx = result.firstIndex(where: { $0.id == item.id }) {
				result[idx] = item
			} else if result.count < maxDesigns {
				result.append(item)
			}
		}
		let capped = Array(result.prefix(maxDesigns))
		LocalJSONStore.save(capped, to: filename)
		return incoming.prefix(maxDesigns).count
	}
}

// MARK: - Lightweight Disk + Memory Thumbnail Cache (~10 KB/card, < 250 KB total)

final class ProfileStudioThumbnailCache: ObservableObject {
	static let shared = ProfileStudioThumbnailCache()
	
	private let memory = NSCache<NSUUID, UIImage>()
	private let directoryURL: URL
	
	@Published private(set) var revision: [UUID: Int] = [:]
	
	private init() {
		let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
			?? FileManager.default.temporaryDirectory
		self.directoryURL = caches.appendingPathComponent("ProfileStudioThumbnails", isDirectory: true)
		try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
		memory.countLimit = 20
	}
	
	private func fileURL(for id: UUID) -> URL {
		directoryURL.appendingPathComponent("\(id.uuidString).jpg")
	}
	
	func cachedMemoryImage(for id: UUID) -> UIImage? {
		memory.object(forKey: id as NSUUID)
	}
	
	func loadThumbnail(for id: UUID) async -> UIImage? {
		if let mem = memory.object(forKey: id as NSUUID) {
			return mem
		}
		let url = fileURL(for: id)
		return await Task.detached(priority: .utility) { [memory] in
			guard let data = try? Data(contentsOf: url),
				  let img = UIImage(data: data) else { return nil }
			memory.setObject(img, forKey: id as NSUUID)
			return img
		}.value
	}
	
	func saveThumbnail(from fullImage: UIImage, for id: UUID) {
		let url = fileURL(for: id)
		Task.detached(priority: .utility) { [memory] in
			let targetWidth: CGFloat = 240
			let scale = min(1, targetWidth / max(1, fullImage.size.width))
			let targetSize = CGSize(
				width: (fullImage.size.width * scale).rounded(),
				height: (fullImage.size.height * scale).rounded()
			)
			let format = UIGraphicsImageRendererFormat()
			format.scale = 1
			format.opaque = true
			let thumb = UIGraphicsImageRenderer(size: targetSize, format: format).image { _ in
				fullImage.draw(in: CGRect(origin: .zero, size: targetSize))
			}
			guard let jpeg = thumb.jpegData(compressionQuality: 0.65) else { return }
			try? jpeg.write(to: url, options: .atomic)
			memory.setObject(thumb, forKey: id as NSUUID)
			await MainActor.run {
				ProfileStudioThumbnailCache.shared.revision[id, default: 0] += 1
			}
		}
	}
	
	func copyThumbnail(from sourceID: UUID, to destID: UUID) {
		let src = fileURL(for: sourceID)
		let dst = fileURL(for: destID)
		if let mem = memory.object(forKey: sourceID as NSUUID) {
			memory.setObject(mem, forKey: destID as NSUUID)
		}
		Task.detached(priority: .utility) {
			try? FileManager.default.copyItem(at: src, to: dst)
		}
	}
	
	func removeThumbnail(for id: UUID) {
		memory.removeObject(forKey: id as NSUUID)
		let url = fileURL(for: id)
		Task.detached(priority: .utility) {
			try? FileManager.default.removeItem(at: url)
		}
	}
}
