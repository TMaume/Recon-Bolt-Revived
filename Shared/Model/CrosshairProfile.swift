import SwiftUI
import ValorantAPI

// MARK: - Crosshair Color Preset

public enum CrosshairColorPreset: Int, CaseIterable, Codable, Hashable, Identifiable, Sendable {
	case white = 0
	case green = 1
	case yellowGreen = 2
	case greenYellow = 3
	case yellow = 4
	case cyan = 5
	case pink = 6
	case red = 7
	case custom = 8
	
	public var id: Int { rawValue }
	
	public var displayName: String {
		switch self {
		case .white: return String(localized: "White")
		case .green: return String(localized: "Green")
		case .yellowGreen: return String(localized: "Yellow Green")
		case .greenYellow: return String(localized: "Green Yellow")
		case .yellow: return String(localized: "Yellow")
		case .cyan: return String(localized: "Cyan")
		case .pink: return String(localized: "Pink")
		case .red: return String(localized: "Red")
		case .custom: return String(localized: "Custom")
		}
	}
	
	public var defaultHexRGBA: String {
		switch self {
		case .white: return "FFFFFFFF"
		case .green: return "00FF00FF"
		case .yellowGreen: return "7FFF00FF"
		case .greenYellow: return "DFFF00FF"
		case .yellow: return "FFFF00FF"
		case .cyan: return "00FFFFFF"
		case .pink: return "FF00FFFF"
		case .red: return "FF0000FF"
		case .custom: return "FFFFFFFF"
		}
	}
	
	public var color: Color {
		Color(rgbaHex: defaultHexRGBA) ?? .white
	}
}

// MARK: - Crosshair Line Settings

public struct CrosshairLineSettings: Codable, Equatable, Hashable, Sendable {
	public var isShown: Bool
	public var thickness: Double
	public var length: Double
	public var verticalLength: Double
	public var independentLength: Bool
	public var offset: Double
	public var opacity: Double
	public var movementError: Bool
	public var movementErrorMultiplier: Double
	public var firingError: Bool
	public var firingErrorMultiplier: Double
	
	public var effectiveVerticalLength: Double {
		independentLength ? verticalLength : length
	}
	
	public static let defaultInner = CrosshairLineSettings(
		isShown: true,
		thickness: Double(2),
		length: Double(6),
		verticalLength: Double(6),
		independentLength: false,
		offset: Double(3),
		opacity: Double(0.8),
		movementError: false,
		movementErrorMultiplier: Double(1),
		firingError: true,
		firingErrorMultiplier: Double(1)
	)
	
	public static let defaultOuter = CrosshairLineSettings(
		isShown: true,
		thickness: Double(2),
		length: Double(2),
		verticalLength: Double(2),
		independentLength: false,
		offset: Double(10),
		opacity: Double(0.35),
		movementError: true,
		movementErrorMultiplier: Double(1),
		firingError: true,
		firingErrorMultiplier: Double(1)
	)
}

// MARK: - Crosshair Layer Settings

public struct CrosshairLayerSettings: Codable, Equatable, Hashable, Sendable {
	public var colorPreset: CrosshairColorPreset
	public var customColorHex: String
	public var outlinesEnabled: Bool
	public var outlineThickness: Double
	public var outlineOpacity: Double
	public var centerDotEnabled: Bool
	public var centerDotThickness: Double
	public var centerDotOpacity: Double
	public var fadeWithFiringError: Bool
	public var showSpectatedCrosshair: Bool
	public var overrideFiringErrorOffset: Bool
	public var innerLines: CrosshairLineSettings
	public var outerLines: CrosshairLineSettings
	
	public var resolvedColor: Color {
		if colorPreset == .custom {
			return Color(rgbaHex: customColorHex) ?? .white
		}
		return colorPreset.color
	}
	
	public var resolvedColorName: String {
		if colorPreset == .custom {
			let hex = customColorHex.uppercased()
			return "#\(String(hex.prefix(6)))"
		}
		return colorPreset.displayName
	}
	
	public static let `default` = CrosshairLayerSettings(
		colorPreset: .white,
		customColorHex: "FFFFFFFF",
		outlinesEnabled: true,
		outlineThickness: Double(1),
		outlineOpacity: Double(0.5),
		centerDotEnabled: false,
		centerDotThickness: Double(2),
		centerDotOpacity: Double(1),
		fadeWithFiringError: true,
		showSpectatedCrosshair: true,
		overrideFiringErrorOffset: false,
		innerLines: .defaultInner,
		outerLines: .defaultOuter
	)
}

// MARK: - Crosshair Profile

public struct CrosshairProfile: Identifiable, Codable, Equatable, Hashable, Sendable {
	public var id: UUID
	public var name: String
	public var primary: CrosshairLayerSettings
	public var ads: CrosshairLayerSettings?
	public var usePrimaryForADS: Bool
	public var overrideAllPrimary: Bool
	public var useAdvancedOptions: Bool
	
	public init(
		id: UUID = UUID(),
		name: String = "Crosshair",
		primary: CrosshairLayerSettings = .default,
		ads: CrosshairLayerSettings? = nil,
		usePrimaryForADS: Bool = true,
		overrideAllPrimary: Bool = false,
		useAdvancedOptions: Bool = false
	) {
		self.id = id
		self.name = name
		self.primary = primary
		self.ads = ads
		self.usePrimaryForADS = usePrimaryForADS
		self.overrideAllPrimary = overrideAllPrimary
		self.useAdvancedOptions = useAdvancedOptions
	}
	
	public var shareCode: String {
		CrosshairCodeCodec.encode(self)
	}
}

// MARK: - Curated Presets

public extension CrosshairProfile {
	static let presets: [CrosshairProfile] = {
		let specs: [(name: String, code: String)] = [
			("TenZ Cyan", "0;s;1;P;c;5;h;0;m;1;0l;4;0o;2;0a;1;0f;0;1b;0"),
			("Main Cross", "0;P;c;5;h;0;f;0;0l;4;0v;4;0o;2;0a;1;0f;0;1b;0"),
			("Orange Dot", "0;P;c;8;u;FF8000FF;h;1;d;1;z;4;0b;0;1b;0"),
			("Long Range", "0;P;c;0;h;1;0t;1;0l;3;0o;4;0a;1;0f;0;1b;0"),
			("Classic 1-4-2-0", "0;P;c;1;h;0;f;0;0t;1;0l;4;0o;2;0a;1;0f;0;1b;0"),
			("Scream 1-Tap", "0;P;c;5;o;1;d;1;z;3;0b;0;1b;0"),
			("Yay Small Cross", "0;P;h;0;f;0;0l;4;0o;0;0a;1;0f;0;1b;0"),
			("Demon1 Dot", "0;P;c;8;u;000000FF;o;1;d;1;z;3;f;0;0b;0;1b;0"),
		]
		return specs.compactMap { spec in
			guard var parsed = CrosshairCodeCodec.parse(spec.code) else { return nil }
			parsed.name = spec.name
			return parsed
		}
	}()
}

// MARK: - Crosshair Code Codec

public enum CrosshairCodeCodec {
	public static func parse(_ rawCode: String) -> CrosshairProfile? {
		let trimmed = rawCode.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !trimmed.isEmpty else { return nil }
		
		let tokens = trimmed.split(separator: ";", omittingEmptySubsequences: false).map(String.init)
		guard !tokens.isEmpty else { return nil }
		
		var index = 0
		if tokens[0] == "0" {
			index = 1
		}
		
		var useAdvancedOptions = false
		var usePrimaryForADS = true
		var overrideAllPrimary = false
		var primary = CrosshairLayerSettings.default
		var ads: CrosshairLayerSettings?
		
		enum Section {
			case header
			case primary
			case ads
			case sniper
		}
		var section: Section = .header
		
		while index < tokens.count {
			let key = tokens[index]
			if key == "P" {
				section = .primary
				index += 1
				continue
			} else if key == "A" {
				section = .ads
				if ads == nil { ads = primary }
				index += 1
				continue
			} else if key == "S" {
				section = .sniper
				index += 1
				continue
			}
			
			guard index + 1 < tokens.count else { break }
			let value = tokens[index + 1]
			index += 2
			
			switch section {
			case .header:
				switch key {
				case "s":
					useAdvancedOptions = (value == "1")
				case "c":
					usePrimaryForADS = (value == "1")
				case "p":
					overrideAllPrimary = (value == "0")
				default:
					break
				}
			case .primary:
				apply(key: key, value: value, to: &primary)
			case .ads:
				var layer = ads ?? primary
				apply(key: key, value: value, to: &layer)
				ads = layer
			case .sniper:
				break
			}
		}
		
		return CrosshairProfile(
			name: "Imported",
			primary: primary,
			ads: ads,
			usePrimaryForADS: usePrimaryForADS,
			overrideAllPrimary: overrideAllPrimary,
			useAdvancedOptions: useAdvancedOptions
		)
	}
	
	private static func apply(key: String, value: String, to layer: inout CrosshairLayerSettings) {
		switch key {
		case "c":
			if let intVal = Int(value), let preset = CrosshairColorPreset(rawValue: intVal) {
				layer.colorPreset = preset
			}
		case "u":
			layer.customColorHex = normalizeHexRGBA(value)
		case "h":
			layer.outlinesEnabled = (value == "1")
		case "t":
			if let d = Double(value) { layer.outlineThickness = d }
		case "o":
			if let d = Double(value) { layer.outlineOpacity = d }
		case "d":
			layer.centerDotEnabled = (value == "1")
		case "z":
			if let d = Double(value) { layer.centerDotThickness = d }
		case "a":
			if let d = Double(value) { layer.centerDotOpacity = d }
		case "f":
			layer.fadeWithFiringError = (value == "1")
		case "s":
			layer.showSpectatedCrosshair = (value == "1")
		case "m":
			layer.overrideFiringErrorOffset = (value == "1")
		case "0b":
			layer.innerLines.isShown = (value == "1")
		case "0t":
			if let d = Double(value) { layer.innerLines.thickness = d }
		case "0l":
			if let d = Double(value) { layer.innerLines.length = d }
		case "0v":
			if let d = Double(value) {
				layer.innerLines.verticalLength = d
			}
		case "0g":
			layer.innerLines.independentLength = (value == "1")
		case "0o":
			if let d = Double(value) { layer.innerLines.offset = d }
		case "0a":
			if let d = Double(value) { layer.innerLines.opacity = d }
		case "0m":
			layer.innerLines.movementError = (value == "1")
		case "0e":
			if let d = Double(value) { layer.innerLines.movementErrorMultiplier = d }
		case "0f":
			layer.innerLines.firingError = (value == "1")
		case "0s":
			if let d = Double(value) { layer.innerLines.firingErrorMultiplier = d }
		case "1b":
			layer.outerLines.isShown = (value == "1")
		case "1t":
			if let d = Double(value) { layer.outerLines.thickness = d }
		case "1l":
			if let d = Double(value) { layer.outerLines.length = d }
		case "1v":
			if let d = Double(value) {
				layer.outerLines.verticalLength = d
			}
		case "1g":
			layer.outerLines.independentLength = (value == "1")
		case "1o":
			if let d = Double(value) { layer.outerLines.offset = d }
		case "1a":
			if let d = Double(value) { layer.outerLines.opacity = d }
		case "1m":
			layer.outerLines.movementError = (value == "1")
		case "1e":
			if let d = Double(value) { layer.outerLines.movementErrorMultiplier = d }
		case "1f":
			layer.outerLines.firingError = (value == "1")
		case "1s":
			if let d = Double(value) { layer.outerLines.firingErrorMultiplier = d }
		default:
			break
		}
	}
	
	public static func encode(_ profile: CrosshairProfile) -> String {
		var parts = ["0"]
		if profile.useAdvancedOptions {
			parts += ["s", "1"]
		}
		if !profile.usePrimaryForADS {
			parts += ["c", "0"]
		}
		if profile.overrideAllPrimary {
			parts += ["p", "0"]
		}
		parts.append("P")
		parts += encodeLayer(profile.primary)
		
		if profile.useAdvancedOptions, !profile.usePrimaryForADS, let ads = profile.ads {
			parts.append("A")
			parts += encodeLayer(ads)
		}
		return parts.joined(separator: ";")
	}
	
	private static func encodeLayer(_ layer: CrosshairLayerSettings) -> [String] {
		let def = CrosshairLayerSettings.default
		var parts: [String] = []
		
		if layer.colorPreset != def.colorPreset {
			parts += ["c", "\(layer.colorPreset.rawValue)"]
		}
		if layer.colorPreset == .custom {
			parts += ["u", normalizeHexRGBA(layer.customColorHex)]
		}
		if layer.outlinesEnabled != def.outlinesEnabled {
			parts += ["h", layer.outlinesEnabled ? "1" : "0"]
		}
		if layer.outlinesEnabled {
			if abs(layer.outlineThickness - def.outlineThickness) > Double(0.001) {
				parts += ["t", formatNumber(layer.outlineThickness)]
			}
			if abs(layer.outlineOpacity - def.outlineOpacity) > Double(0.001) {
				parts += ["o", formatNumber(layer.outlineOpacity)]
			}
		}
		if layer.centerDotEnabled != def.centerDotEnabled {
			parts += ["d", layer.centerDotEnabled ? "1" : "0"]
		}
		if layer.centerDotEnabled {
			if abs(layer.centerDotThickness - def.centerDotThickness) > Double(0.001) {
				parts += ["z", formatNumber(layer.centerDotThickness)]
			}
			if abs(layer.centerDotOpacity - def.centerDotOpacity) > Double(0.001) {
				parts += ["a", formatNumber(layer.centerDotOpacity)]
			}
		}
		if layer.fadeWithFiringError != def.fadeWithFiringError {
			parts += ["f", layer.fadeWithFiringError ? "1" : "0"]
		}
		if layer.showSpectatedCrosshair != def.showSpectatedCrosshair {
			parts += ["s", layer.showSpectatedCrosshair ? "1" : "0"]
		}
		if layer.overrideFiringErrorOffset != def.overrideFiringErrorOffset {
			parts += ["m", layer.overrideFiringErrorOffset ? "1" : "0"]
		}
		
		parts += encodeLines(layer.innerLines, defaults: def.innerLines, prefix: "0")
		parts += encodeLines(layer.outerLines, defaults: def.outerLines, prefix: "1")
		return parts
	}
	
	private static func encodeLines(
		_ lines: CrosshairLineSettings,
		defaults def: CrosshairLineSettings,
		prefix: String
	) -> [String] {
		var parts: [String] = []
		if lines.isShown != def.isShown {
			parts += ["\(prefix)b", lines.isShown ? "1" : "0"]
		}
		guard lines.isShown else { return parts }
		
		if abs(lines.thickness - def.thickness) > Double(0.001) {
			parts += ["\(prefix)t", formatNumber(lines.thickness)]
		}
		if abs(lines.length - def.length) > Double(0.001) {
			parts += ["\(prefix)l", formatNumber(lines.length)]
		}
		if lines.independentLength {
			parts += ["\(prefix)g", "1"]
			parts += ["\(prefix)v", formatNumber(lines.verticalLength)]
		} else if abs(lines.verticalLength - def.verticalLength) > Double(0.001) {
			parts += ["\(prefix)v", formatNumber(lines.verticalLength)]
		}
		if abs(lines.offset - def.offset) > Double(0.001) {
			parts += ["\(prefix)o", formatNumber(lines.offset)]
		}
		if abs(lines.opacity - def.opacity) > Double(0.001) {
			parts += ["\(prefix)a", formatNumber(lines.opacity)]
		}
		if lines.movementError != def.movementError {
			parts += ["\(prefix)m", lines.movementError ? "1" : "0"]
		}
		if lines.movementError, abs(lines.movementErrorMultiplier - def.movementErrorMultiplier) > Double(0.001) {
			parts += ["\(prefix)e", formatNumber(lines.movementErrorMultiplier)]
		}
		if lines.firingError != def.firingError {
			parts += ["\(prefix)f", lines.firingError ? "1" : "0"]
		}
		if lines.firingError, abs(lines.firingErrorMultiplier - def.firingErrorMultiplier) > Double(0.001) {
			parts += ["\(prefix)s", formatNumber(lines.firingErrorMultiplier)]
		}
		return parts
	}
	
	static func formatNumber(_ value: Double) -> String {
		let rounded = (value * Double(1000)).rounded() / Double(1000)
		if abs(rounded.rounded() - rounded) < Double(0.0001) {
			return "\(Int(rounded.rounded()))"
		}
		var text = String(format: "%.3f", rounded)
		while text.last == "0" { text.removeLast() }
		if text.last == "." { text.removeLast() }
		return text
	}
	
	static func normalizeHexRGBA(_ hex: String) -> String {
		let cleaned = hex
			.trimmingCharacters(in: .whitespacesAndNewlines)
			.replacingOccurrences(of: "#", with: "")
			.uppercased()
		if cleaned.count == 6 {
			return cleaned + "FF"
		}
		if cleaned.count == 8 {
			return cleaned
		}
		return "FFFFFFFF"
	}
}

// MARK: - Color Hex Helper

extension Color {
	init?(rgbaHex: String) {
		let cleaned = rgbaHex
			.trimmingCharacters(in: .whitespacesAndNewlines)
			.replacingOccurrences(of: "#", with: "")
		guard cleaned.count == 6 || cleaned.count == 8,
			  let value = UInt64(cleaned, radix: 16) else {
			return nil
		}
		let r, g, b, a: Double
		if cleaned.count == 8 {
			r = Double((value >> 24) & 0xFF) / Double(255)
			g = Double((value >> 16) & 0xFF) / Double(255)
			b = Double((value >> 8) & 0xFF) / Double(255)
			a = Double(value & 0xFF) / Double(255)
		} else {
			r = Double((value >> 16) & 0xFF) / Double(255)
			g = Double((value >> 8) & 0xFF) / Double(255)
			b = Double(value & 0xFF) / Double(255)
			a = Double(1)
		}
		self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
	}
	
	var rgbaHexString: String {
		let uiColor = UIColor(self)
		var r: CGFloat = 1
		var g: CGFloat = 1
		var b: CGFloat = 1
		var a: CGFloat = 1
		uiColor.getRed(&r, green: &g, blue: &b, alpha: &a)
		let ri = Int((max(0, min(1, r)) * 255).rounded())
		let gi = Int((max(0, min(1, g)) * 255).rounded())
		let bi = Int((max(0, min(1, b)) * 255).rounded())
		let ai = Int((max(0, min(1, a)) * 255).rounded())
		return String(format: "%02X%02X%02X%02X", ri, gi, bi, ai)
	}
}

// MARK: - Local Saved Crosshair Store

@MainActor
public final class SavedCrosshairStore: ObservableObject {
	public static let storageFilename = "saved_crosshairs.json"
	private static let filename = SavedCrosshairStore.storageFilename
	
	@Published private(set) var savedCrosshairs: [CrosshairProfile] = []
	private var deletedIDsBeforeLoad: Set<UUID> = []
	private var loadTask: Task<Void, Never>?
	
	init() {
		loadTask = Task { @MainActor [weak self] in
			let loaded = await LocalJSONStore.loadAsync([CrosshairProfile].self, from: Self.filename) ?? []
			guard let self, !Task.isCancelled else { return }
			if self.savedCrosshairs.isEmpty && self.deletedIDsBeforeLoad.isEmpty {
				self.savedCrosshairs = loaded
			} else {
				let existingIDs = Set(self.savedCrosshairs.map(\.id))
				let merged = loaded.filter { !existingIDs.contains($0.id) && !self.deletedIDsBeforeLoad.contains($0.id) }
				self.savedCrosshairs.append(contentsOf: merged)
			}
			self.deletedIDsBeforeLoad.removeAll()
			self.loadTask = nil
		}
	}
	
	func save(_ profile: CrosshairProfile) {
		deletedIDsBeforeLoad.remove(profile.id)
		if let index = savedCrosshairs.firstIndex(where: { $0.id == profile.id }) {
			savedCrosshairs[index] = profile
		} else {
			savedCrosshairs.insert(profile, at: 0)
		}
		persist()
	}
	
	func delete(id: UUID) {
		if loadTask != nil {
			deletedIDsBeforeLoad.insert(id)
		}
		savedCrosshairs.removeAll { $0.id == id }
		persist()
	}
	
	private func persist() {
		LocalJSONStore.save(savedCrosshairs, to: Self.filename)
	}
	
	static func exportCrosshairsForBackup() -> [CrosshairProfile] {
		LocalJSONStore.load([CrosshairProfile].self, from: filename) ?? []
	}
	
	@discardableResult
	static func importCrosshairsFromBackup(_ incoming: [CrosshairProfile], replaceAll: Bool) -> Int {
		var result: [CrosshairProfile] = replaceAll ? [] : exportCrosshairsForBackup()
		for item in incoming {
			if let idx = result.firstIndex(where: { $0.id == item.id }) {
				result[idx] = item
			} else {
				result.append(item)
			}
		}
		LocalJSONStore.save(result, to: filename)
		return incoming.count
	}
}

// MARK: - Per-Account Cloud Crosshair Cache

struct CachedCloudCrosshairs: Codable {
	var rawSettingsData: String
	var updatedAt: Date
}

@MainActor
final class CloudCrosshairCacheStore: ObservableObject {
	static let shared = CloudCrosshairCacheStore()
	
	private static let filename = "cloud_crosshairs_cache.json"
	private var cacheByAccount: [String: CachedCloudCrosshairs] = [:]
	private var loadTask: Task<Void, Never>?
	
	init() {
		loadTask = Task { @MainActor [weak self] in
			let loaded = await LocalJSONStore.loadAsync([String: CachedCloudCrosshairs].self, from: Self.filename) ?? [:]
			guard let self, !Task.isCancelled else { return }
			if self.cacheByAccount.isEmpty {
				self.cacheByAccount = loaded
			} else {
				for (key, value) in loaded where self.cacheByAccount[key] == nil {
					self.cacheByAccount[key] = value
				}
			}
			self.loadTask = nil
		}
	}
	
	func cachedSettings(for userID: User.ID?) -> PlayerSettings? {
		guard let key = userID?.description.lowercased(),
			  let entry = cacheByAccount[key] else {
			return nil
		}
		return PlayerSettings(data: entry.rawSettingsData)
	}
	
	func save(_ settings: PlayerSettings, for userID: User.ID?) {
		guard let key = userID?.description.lowercased() else { return }
		cacheByAccount[key] = CachedCloudCrosshairs(rawSettingsData: settings.data, updatedAt: Date())
		LocalJSONStore.save(cacheByAccount, to: Self.filename)
	}
}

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
	
	private func storeProfile(_ profile: CrosshairProfile, for id: Int) {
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
	
	func queryPage(
		query: String,
		filter: CrosshairDatabaseFilter,
		traits: Set<CrosshairTraitFilter> = [],
		limit: Int,
		offset: Int
	) async -> (entries: [CrosshairDatabaseEntry], totalCount: Int) {
		let result: (entries: [CrosshairDatabaseEntry], totalCount: Int, parsedProfiles: [(Int, CrosshairProfile)])
		if let reader = sqliteReader {
			result = await Task.detached(priority: .userInitiated) {
				let page = reader.queryPage(query: query, filter: filter, traits: traits, limit: limit, offset: offset)
				let parsed = page.entries.compactMap { entry in
					entry.toProfile().map { (entry.id, $0) }
				}
				return (page.entries, page.totalCount, parsed)
			}.value
		} else {
			let source: [CrosshairDatabaseEntry] = switch filter {
			case .all: fallbackEntries
			case .team: fallbackTeamEntries
			case .fun: fallbackFunEntries
			}
			let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
			result = await Task.detached(priority: .userInitiated) {
				let filtered = source.filter { entry in
					(trimmed.isEmpty || entry.searchableText.contains(trimmed))
						&& traits.allSatisfy { $0.matches(code: entry.code) }
				}
				guard offset < filtered.count else { return ([], filtered.count, []) }
				let end = min(filtered.count, offset + max(0, limit))
				let slice = Array(filtered[offset..<end])
				let parsed = slice.compactMap { entry in
					entry.toProfile().map { (entry.id, $0) }
				}
				return (slice, filtered.count, parsed)
			}.value
		}
		for (id, profile) in result.parsedProfiles {
			storeProfile(profile, for: id)
		}
		return (result.entries, result.totalCount)
	}
}
