import ReconBoltWidgetCore
import Foundation
import Compression
import ValorantAPI

// MARK: - Parsed Player Settings

struct ParsedPlayerSettings: Equatable {
	var mouseSensitivity: Double
	var scopedSensitivityMultiplier: Double?
	var crosshairProfiles: [CrosshairProfile]
	var activeCrosshairIndex: Int
	var maxCrosshairSlots: Int
	var globalKeybindSections: [KeybindCategorySection]
	var agentKeybinds: [AgentKeybindGroup]
	var unmappedKeybindCount: Int
	
	var availableCrosshairSlots: Int {
		max(0, maxCrosshairSlots - crosshairProfiles.count)
	}
}

struct KeybindEntry: Identifiable, Equatable {
	var id: String { actionID }
	var actionID: String
	var displayName: String
	var primaryBind: String?
	var secondaryBind: String?
}

struct KeybindCategorySection: Identifiable, Equatable {
	var id: String { title }
	var title: String
	var entries: [KeybindEntry]
}

struct AgentKeybindGroup: Identifiable, Equatable {
	var id: String { agentKey }
	var agentKey: String
	var displayName: String
	var entries: [KeybindEntry]
}

enum PlayerSettingsDocumentError: Error, LocalizedError {
	case invalidBase64
	case decompressionFailed
	case invalidJSON
	case noFreeCrosshairSlots
	case invalidSlotIndex
	case cannotDeleteLastCrosshair
	
	var errorDescription: String? {
		switch self {
		case .invalidBase64:
			return String(localized: "Player settings payload is not valid Base64.")
		case .decompressionFailed:
			return String(localized: "Could not decompress Riot cloud settings payload.")
		case .invalidJSON:
			return String(localized: "Could not parse Riot cloud settings JSON.")
		case .noFreeCrosshairSlots:
			return String(localized: "All 15 in-game crosshair slots are full. Choose an existing slot to replace.")
		case .invalidSlotIndex:
			return String(localized: "Selected crosshair slot is out of range.")
		case .cannotDeleteLastCrosshair:
			return String(localized: "VALORANT requires at least one in-game crosshair profile.")
		}
	}
}

// MARK: - Codec & Inspector

enum PayloadWireFormat: String, Equatable {
	case plainJSON
	case base64PlainJSON
	case base64Zlib
	case base64RawDeflate
}

enum PlayerSettingsPayloadCodec {
	static let maxCrosshairSlots = 15
	private static let savedCrosshairSettingKey = "EAresStringSettingName::SavedCrosshairProfileData"
	
	static func parse(_ rawData: String, assets: AssetCollection? = nil) throws -> ParsedPlayerSettings {
		let root = try decodeRawJSON(from: rawData)
		
		// 1. Sensitivity
		var mouseSensitivity = Double(1)
		var scopedSensitivity: Double? = nil
		if let floatSettings = root["floatSettings"] as? [[String: Any]] {
			for item in floatSettings {
				guard let key = item["settingEnum"] as? String,
					  let val = (item["value"] as? NSNumber)?.doubleValue else { continue }
				if key == "EAresFloatSettingName::MouseSensitivity" {
					mouseSensitivity = val
				} else if key == "EAresFloatSettingName::MouseSensitivityZoomed" ||
							key == "EAresFloatSettingName::MouseSensitivityADS" {
					if abs(val - Double(1)) > Double(0.0001) {
						scopedSensitivity = val
					}
				}
			}
		}
		
		// 2. Crosshair Profiles
		var crosshairProfiles: [CrosshairProfile] = []
		var activeCrosshairIndex = 0
		if let stringSettings = root["stringSettings"] as? [[String: Any]],
		   let crosshairEntry = stringSettings.first(where: { ($0["settingEnum"] as? String) == savedCrosshairSettingKey }),
		   let jsonString = crosshairEntry["value"] as? String,
		   let jsonData = jsonString.data(using: .utf8),
		   let parsedCrosshairs = try? JSONSerialization.jsonObject(with: jsonData) as? [String: Any] {
			activeCrosshairIndex = (parsedCrosshairs["currentProfile"] as? NSNumber)?.intValue ?? 0
			if let rawProfiles = parsedCrosshairs["profiles"] as? [[String: Any]] {
				crosshairProfiles = rawProfiles.enumerated().map { idx, dict in
					parseRiotCrosshairProfile(dict, fallbackName: String(localized: "Profile \(idx + 1)"))
				}
			}
		}
		
		if crosshairProfiles.isEmpty {
			crosshairProfiles = [CrosshairProfile(name: String(localized: "Default"))]
			activeCrosshairIndex = 0
		} else {
			activeCrosshairIndex = min(max(0, activeCrosshairIndex), crosshairProfiles.count - 1)
		}
		
		// 3. Keybinds
		let rawMappings = (root["actionMappings"] as? [[String: Any]]) ?? []
		let (globalSections, agentGroups, unmappedCount) = parseKeybinds(rawMappings, assets: assets)
		
		return ParsedPlayerSettings(
			mouseSensitivity: mouseSensitivity,
			scopedSensitivityMultiplier: scopedSensitivity,
			crosshairProfiles: crosshairProfiles,
			activeCrosshairIndex: activeCrosshairIndex,
			maxCrosshairSlots: maxCrosshairSlots,
			globalKeybindSections: globalSections,
			agentKeybinds: agentGroups,
			unmappedKeybindCount: unmappedCount
		)
	}
	
	static func addingCrosshair(
		_ profile: CrosshairProfile,
		into rawData: String,
		replacingSlot slotIndex: Int? = nil,
		setActive: Bool = true
	) throws -> String {
		try addingCrosshairWithFormat(
			profile,
			into: rawData,
			replacingSlot: slotIndex,
			setActive: setActive
		).encodedData
	}
	
	static func addingCrosshairWithFormat(
		_ profile: CrosshairProfile,
		into rawData: String,
		replacingSlot slotIndex: Int? = nil,
		setActive: Bool = true
	) throws -> (encodedData: String, wireFormat: PayloadWireFormat, targetIndex: Int) {
		var (root, wireFormat) = try decodeRawJSONWithFormat(from: rawData)
		var stringSettings = (root["stringSettings"] as? [[String: Any]]) ?? []
		
		let existingIndex = stringSettings.firstIndex { ($0["settingEnum"] as? String) == savedCrosshairSettingKey }
		var crosshairRoot: [String: Any] = [:]
		if let existingIndex,
		   let jsonStr = stringSettings[existingIndex]["value"] as? String,
		   let data = jsonStr.data(using: .utf8),
		   let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
			crosshairRoot = obj
		}
		
		var profiles = (crosshairRoot["profiles"] as? [[String: Any]]) ?? []
		let template: [String: Any]?
		if let slotIndex {
			template = profiles.indices.contains(slotIndex) ? profiles[slotIndex] : nil
		} else {
			template = profiles.first
		}
		let serializedProfile = serializeRiotCrosshairProfile(profile, basedOn: template)
		
		let targetIndex: Int
		if let slotIndex {
			guard slotIndex >= 0, slotIndex < profiles.count else {
				throw PlayerSettingsDocumentError.invalidSlotIndex
			}
			profiles[slotIndex] = serializedProfile
			targetIndex = slotIndex
		} else {
			guard profiles.count < maxCrosshairSlots else {
				throw PlayerSettingsDocumentError.noFreeCrosshairSlots
			}
			profiles.append(serializedProfile)
			targetIndex = profiles.count - 1
		}
		
		crosshairRoot["profiles"] = profiles
		if setActive {
			crosshairRoot["currentProfile"] = targetIndex
		}
		
		let updatedCrosshairData = try JSONSerialization.data(
			withJSONObject: crosshairRoot,
			options: [.withoutEscapingSlashes]
		)
		guard let updatedCrosshairString = String(data: updatedCrosshairData, encoding: .utf8) else {
			throw PlayerSettingsDocumentError.invalidJSON
		}
		
		if let existingIndex {
			stringSettings[existingIndex]["value"] = updatedCrosshairString
		} else {
			stringSettings.append([
				"settingEnum": savedCrosshairSettingKey,
				"value": updatedCrosshairString,
			])
		}
		root["stringSettings"] = stringSettings
		
		let encoded = try encodeRawJSON(root, format: wireFormat)
		_ = try decodeRawJSON(from: encoded)
		return (encoded, wireFormat, targetIndex)
	}
	
	static func removingCrosshair(at slotIndex: Int, from rawData: String) throws -> String {
		var (root, wireFormat) = try decodeRawJSONWithFormat(from: rawData)
		var stringSettings = (root["stringSettings"] as? [[String: Any]]) ?? []
		guard let existingIndex = stringSettings.firstIndex(where: { ($0["settingEnum"] as? String) == savedCrosshairSettingKey }),
			  let jsonStr = stringSettings[existingIndex]["value"] as? String,
			  let data = jsonStr.data(using: .utf8),
			  var crosshairRoot = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
			  var profiles = crosshairRoot["profiles"] as? [[String: Any]] else {
			throw PlayerSettingsDocumentError.invalidJSON
		}
		guard slotIndex >= 0, slotIndex < profiles.count else {
			throw PlayerSettingsDocumentError.invalidSlotIndex
		}
		guard profiles.count > 1 else {
			throw PlayerSettingsDocumentError.cannotDeleteLastCrosshair
		}
		
		profiles.remove(at: slotIndex)
		let current = (crosshairRoot["currentProfile"] as? NSNumber)?.intValue ?? 0
		if current == slotIndex {
			crosshairRoot["currentProfile"] = max(0, min(slotIndex, profiles.count - 1))
		} else if current > slotIndex {
			crosshairRoot["currentProfile"] = current - 1
		}
		crosshairRoot["profiles"] = profiles
		
		let updatedCrosshairData = try JSONSerialization.data(
			withJSONObject: crosshairRoot,
			options: [.withoutEscapingSlashes]
		)
		guard let updatedCrosshairString = String(data: updatedCrosshairData, encoding: .utf8) else {
			throw PlayerSettingsDocumentError.invalidJSON
		}
		stringSettings[existingIndex]["value"] = updatedCrosshairString
		root["stringSettings"] = stringSettings
		
		let encoded = try encodeRawJSON(root, format: wireFormat)
		_ = try decodeRawJSON(from: encoded)
		return encoded
	}
	
	// MARK: - Compression & JSON
	
	static func decodeRawJSON(from rawData: String) throws -> [String: Any] {
		try decodeRawJSONWithFormat(from: rawData).json
	}
	
	static func decodeRawJSONWithFormat(from rawData: String) throws -> (json: [String: Any], format: PayloadWireFormat) {
		let trimmed = rawData.trimmingCharacters(in: .whitespacesAndNewlines)
		if trimmed.hasPrefix("{"), let data = trimmed.data(using: .utf8),
		   let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
			return (json, .plainJSON)
		}
		
		guard let compressed = Data(base64Encoded: trimmed, options: .ignoreUnknownCharacters) else {
			throw PlayerSettingsDocumentError.invalidBase64
		}
		
		if let json = try? JSONSerialization.jsonObject(with: compressed) as? [String: Any] {
			return (json, .base64PlainJSON)
		}
		
		if isValidZlibHeader(compressed), let zlibJSON = decodeZlibJSON(compressed) {
			return (zlibJSON, .base64Zlib)
		}
		
		if let rawDecompressed = try? performCompression(compressed, operation: COMPRESSION_STREAM_DECODE),
		   let rawJSON = try? JSONSerialization.jsonObject(with: rawDecompressed) as? [String: Any] {
			return (rawJSON, .base64RawDeflate)
		}
		
		if compressed.count > 6, compressed[compressed.startIndex] == 0x78,
		   let fallbackZlib = decodeZlibJSON(compressed) {
			return (fallbackZlib, .base64Zlib)
		}
		
		throw PlayerSettingsDocumentError.invalidJSON
	}
	
	static func encodeRawJSON(_ json: [String: Any], format: PayloadWireFormat = .base64RawDeflate) throws -> String {
		let jsonData = try JSONSerialization.data(withJSONObject: json, options: [.withoutEscapingSlashes])
		switch format {
		case .plainJSON:
			guard let text = String(data: jsonData, encoding: .utf8) else {
				throw PlayerSettingsDocumentError.invalidJSON
			}
			return text
		case .base64PlainJSON:
			return jsonData.base64EncodedString()
		case .base64Zlib:
			return try compressZlib(jsonData).base64EncodedString()
		case .base64RawDeflate:
			return try performCompression(jsonData, operation: COMPRESSION_STREAM_ENCODE).base64EncodedString()
		}
	}
	
	private static func isValidZlibHeader(_ data: Data) -> Bool {
		guard data.count > 6 else { return false }
		let cmf = Int(data[data.startIndex])
		let flg = Int(data[data.index(after: data.startIndex)])
		return (cmf & 0x0F) == 8 && ((cmf * 256 + flg) % 31) == 0
	}
	
	private static func decodeZlibJSON(_ data: Data) -> [String: Any]? {
		guard data.count > 6 else { return nil }
		let stripped = data.dropFirst(2).dropLast(4)
		if let result = try? performCompression(Data(stripped), operation: COMPRESSION_STREAM_DECODE),
		   let json = try? JSONSerialization.jsonObject(with: result) as? [String: Any] {
			return json
		}
		let strippedHeaderOnly = data.dropFirst(2)
		if let result = try? performCompression(Data(strippedHeaderOnly), operation: COMPRESSION_STREAM_DECODE),
		   let json = try? JSONSerialization.jsonObject(with: result) as? [String: Any] {
			return json
		}
		return nil
	}
	
	private static func compressZlib(_ data: Data) throws -> Data {
		let rawDeflate = try performCompression(data, operation: COMPRESSION_STREAM_ENCODE)
		var out = Data([0x78, 0x9C])
		out.append(rawDeflate)
		var adler = adler32(data).bigEndian
		withUnsafeBytes(of: &adler) { out.append(contentsOf: $0) }
		return out
	}
	
	private static func performCompression(_ input: Data, operation: compression_stream_operation) throws -> Data {
		guard !input.isEmpty else { return Data() }
		
		let streamPointer = UnsafeMutablePointer<compression_stream>.allocate(capacity: 1)
		defer { streamPointer.deallocate() }
		
		var status = compression_stream_init(streamPointer, operation, COMPRESSION_ZLIB)
		guard status != COMPRESSION_STATUS_ERROR else {
			throw PlayerSettingsDocumentError.decompressionFailed
		}
		defer { compression_stream_destroy(streamPointer) }
		
		let bufferSize = 65_536
		let dstBuffer = UnsafeMutablePointer<UInt8>.allocate(capacity: bufferSize)
		defer { dstBuffer.deallocate() }
		
		var output = Data()
		
		try input.withUnsafeBytes { rawBuffer in
			guard let baseAddress = rawBuffer.bindMemory(to: UInt8.self).baseAddress else {
				throw PlayerSettingsDocumentError.decompressionFailed
			}
			streamPointer.pointee.src_ptr = baseAddress
			streamPointer.pointee.src_size = input.count
			
			let flags = Int32(COMPRESSION_STREAM_FINALIZE.rawValue)
			repeat {
				streamPointer.pointee.dst_ptr = dstBuffer
				streamPointer.pointee.dst_size = bufferSize
				status = compression_stream_process(streamPointer, flags)
				let produced = bufferSize - streamPointer.pointee.dst_size
				if produced > 0 {
					output.append(dstBuffer, count: produced)
				}
			} while status == COMPRESSION_STATUS_OK
			
			if status == COMPRESSION_STATUS_ERROR {
				throw PlayerSettingsDocumentError.decompressionFailed
			}
		}
		
		return output
	}
	
	private static func adler32(_ data: Data) -> UInt32 {
		let mod: UInt32 = 65521
		var a: UInt32 = 1
		var b: UInt32 = 0
		for byte in data {
			a = (a + UInt32(byte)) % mod
			b = (b + a) % mod
		}
		return (b << 16) | a
	}
}

// MARK: - Riot Crosshair JSON Mapping

extension PlayerSettingsPayloadCodec {
	
	private static func parseRiotCrosshairProfile(_ dict: [String: Any], fallbackName: String) -> CrosshairProfile {
		let name = (dict["profileName"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? fallbackName
		let primaryDict = (dict["primary"] as? [String: Any]) ?? [:]
		let adsDict = (dict["aDS"] as? [String: Any]) ?? (dict["ads"] as? [String: Any])
		let usePrimaryForADS = (dict["bUsePrimaryCrosshairForADS"] as? Bool) ?? true
		let overrideAllPrimary = (dict["bUseCustomCrosshairOnAllPrimary"] as? Bool) ?? false
		let useAdvancedOptions = (dict["bUseAdvancedOptions"] as? Bool) ?? false
		
		return CrosshairProfile(
			name: name,
			primary: parseRiotLayer(primaryDict),
			ads: adsDict.map { parseRiotLayer($0) },
			usePrimaryForADS: usePrimaryForADS,
			overrideAllPrimary: overrideAllPrimary,
			useAdvancedOptions: useAdvancedOptions
		)
	}
	
	private static func parseRiotLayer(_ dict: [String: Any]) -> CrosshairLayerSettings {
		var layer = CrosshairLayerSettings.default
		
		if let colorDict = dict["color"] as? [String: Any] {
			let hex = hexFromRGBADict(colorDict)
			if let matched = CrosshairColorPreset.allCases.first(where: {
				$0 != .custom && $0.defaultHexRGBA == hex
			}) {
				layer.colorPreset = matched
			} else {
				layer.colorPreset = .custom
				layer.customColorHex = hex
			}
		}
		if let b = dict["bHasOutline"] as? Bool { layer.outlinesEnabled = b }
		if let n = dict["outlineThickness"] as? NSNumber { layer.outlineThickness = n.doubleValue }
		if let n = dict["outlineOpacity"] as? NSNumber { layer.outlineOpacity = n.doubleValue }
		if let b = dict["bDisplayCenterDot"] as? Bool { layer.centerDotEnabled = b }
		if let n = dict["centerDotSize"] as? NSNumber { layer.centerDotThickness = n.doubleValue }
		if let n = dict["centerDotOpacity"] as? NSNumber { layer.centerDotOpacity = n.doubleValue }
		if let b = dict["bFadeCrosshairWithFiringError"] as? Bool { layer.fadeWithFiringError = b }
		if let b = dict["bShowSpectatedPlayerCrosshair"] as? Bool { layer.showSpectatedCrosshair = b }
		if let b = dict["bHideCrosshair"] as? Bool { layer.showSpectatedCrosshair = !b }
		if let b = dict["bTouchCrosshairHighlightEnabled"] as? Bool { _ = b }
		if let b = dict["bUseCustomColor"] as? Bool, b, let customDict = dict["colorCustom"] as? [String: Any] {
			layer.colorPreset = .custom
			layer.customColorHex = hexFromRGBADict(customDict)
		}
		
		if let inner = dict["innerLines"] as? [String: Any] {
			layer.innerLines = parseRiotLines(inner, defaults: .defaultInner)
		}
		if let outer = dict["outerLines"] as? [String: Any] {
			layer.outerLines = parseRiotLines(outer, defaults: .defaultOuter)
		}
		return layer
	}
	
	private static func parseRiotLines(_ dict: [String: Any], defaults: CrosshairLineSettings) -> CrosshairLineSettings {
		var lines = defaults
		if let b = dict["bShowLines"] as? Bool { lines.isShown = b }
		if let n = dict["lineThickness"] as? NSNumber { lines.thickness = n.doubleValue }
		if let n = dict["lineLength"] as? NSNumber { lines.length = n.doubleValue }
		if let n = dict["lineLengthVertical"] as? NSNumber {
			lines.verticalLength = n.doubleValue
			if abs(lines.verticalLength - lines.length) > Double(0.001) {
				lines.independentLength = true
			}
		} else {
			lines.verticalLength = lines.length
		}
		if let b = (dict["bAllowVertScaling"] as? Bool)
			?? (dict["bAllowVertLength"] as? Bool)
			?? (dict["bAllowVerticalLength"] as? Bool)
			?? (dict["bUseIndependentVerticalLength"] as? Bool) {
			if b {
				lines.independentLength = true
			}
		}
		if let n = dict["lineOffset"] as? NSNumber { lines.offset = n.doubleValue }
		if let n = dict["opacity"] as? NSNumber { lines.opacity = n.doubleValue }
		if let b = dict["bShowMovementError"] as? Bool { lines.movementError = b }
		if let n = dict["movementErrorMultiplier"] as? NSNumber { lines.movementErrorMultiplier = n.doubleValue }
		if let b = dict["bShowFiringError"] as? Bool { lines.firingError = b }
		if let n = dict["firingErrorMultiplier"] as? NSNumber { lines.firingErrorMultiplier = n.doubleValue }
		return lines
	}
	
	private static func serializeRiotCrosshairProfile(
		_ profile: CrosshairProfile,
		basedOn template: [String: Any]? = nil
	) -> [String: Any] {
		var dict: [String: Any] = template ?? [:]
		let existingPrimary = template?["primary"] as? [String: Any]
		dict["profileName"] = profile.name
		dict["primary"] = serializeRiotLayer(profile.primary, basedOn: existingPrimary)
		dict["bUsePrimaryCrosshairForADS"] = profile.usePrimaryForADS
		dict["bUseCustomCrosshairOnAllPrimary"] = profile.overrideAllPrimary
		dict["bUseAdvancedOptions"] = profile.useAdvancedOptions
		
		let adsKey = (template?["ads"] != nil && template?["aDS"] == nil) ? "ads" : "aDS"
		let existingADS = (template?["aDS"] as? [String: Any])
			?? (template?["ads"] as? [String: Any])
			?? existingPrimary
		dict[adsKey] = serializeRiotLayer(profile.ads ?? profile.primary, basedOn: existingADS)
		return dict
	}
	
	private static func serializeRiotLayer(
		_ layer: CrosshairLayerSettings,
		basedOn template: [String: Any]? = nil
	) -> [String: Any] {
		let hex = layer.colorPreset == .custom ? layer.customColorHex : layer.colorPreset.defaultHexRGBA
		let rgba = rgbaDictFromHex(hex)
		var dict: [String: Any] = template ?? [:]
		dict["color"] = rgba
		dict["colorCustom"] = rgba
		dict["bUseCustomColor"] = layer.colorPreset == .custom
		dict["bHasOutline"] = layer.outlinesEnabled
		dict["outlineThickness"] = layer.outlineThickness
		dict["outlineOpacity"] = layer.outlineOpacity
		if dict["outlineColor"] == nil {
			dict["outlineColor"] = ["r": 0, "g": 0, "b": 0, "a": 255]
		}
		dict["bDisplayCenterDot"] = layer.centerDotEnabled
		dict["centerDotSize"] = layer.centerDotThickness
		dict["centerDotOpacity"] = layer.centerDotOpacity
		dict["bFadeCrosshairWithFiringError"] = layer.fadeWithFiringError
		dict["bShowSpectatedPlayerCrosshair"] = layer.showSpectatedCrosshair
		if template?["bHideCrosshair"] != nil {
			dict["bHideCrosshair"] = !layer.showSpectatedCrosshair
		}
		dict["innerLines"] = serializeRiotLines(layer.innerLines, basedOn: template?["innerLines"] as? [String: Any])
		dict["outerLines"] = serializeRiotLines(layer.outerLines, basedOn: template?["outerLines"] as? [String: Any])
		return dict
	}
	
	private static func serializeRiotLines(
		_ lines: CrosshairLineSettings,
		basedOn template: [String: Any]? = nil
	) -> [String: Any] {
		var dict: [String: Any] = template ?? [:]
		dict["bShowLines"] = lines.isShown
		dict["lineThickness"] = lines.thickness
		dict["lineLength"] = lines.length
		dict["lineLengthVertical"] = lines.effectiveVerticalLength
		dict["bAllowVertScaling"] = lines.independentLength
		if template?["bAllowVertLength"] != nil || template == nil {
			dict["bAllowVertLength"] = lines.independentLength
		}
		if template?["bAllowVerticalLength"] != nil {
			dict["bAllowVerticalLength"] = lines.independentLength
		}
		if template?["bUseIndependentVerticalLength"] != nil {
			dict["bUseIndependentVerticalLength"] = lines.independentLength
		}
		dict["lineOffset"] = lines.offset
		dict["opacity"] = lines.opacity
		dict["bShowMovementError"] = lines.movementError
		dict["movementErrorMultiplier"] = lines.movementErrorMultiplier
		dict["bShowFiringError"] = lines.firingError
		dict["firingErrorMultiplier"] = lines.firingErrorMultiplier
		return dict
	}
	
	private static func hexFromRGBADict(_ dict: [String: Any]) -> String {
		let r = min(255, max(0, (dict["r"] as? NSNumber)?.intValue ?? 255))
		let g = min(255, max(0, (dict["g"] as? NSNumber)?.intValue ?? 255))
		let b = min(255, max(0, (dict["b"] as? NSNumber)?.intValue ?? 255))
		let a = min(255, max(0, (dict["a"] as? NSNumber)?.intValue ?? 255))
		return String(format: "%02X%02X%02X%02X", r, g, b, a)
	}
	
	private static func rgbaDictFromHex(_ hex: String) -> [String: Int] {
		let normalized = CrosshairCodeCodec.normalizeHexRGBA(hex)
		let value = UInt64(normalized, radix: 16) ?? 0xFFFFFFFF
		return [
			"r": Int((value >> 24) & 0xFF),
			"g": Int((value >> 16) & 0xFF),
			"b": Int((value >> 8) & 0xFF),
			"a": Int(value & 0xFF),
		]
	}
}

// MARK: - Keybind Mapping

extension PlayerSettingsPayloadCodec {
	
	private static func parseKeybinds(
		_ rawMappings: [[String: Any]],
		assets: AssetCollection?
	) -> ([KeybindCategorySection], [AgentKeybindGroup], Int) {
		struct BindPair {
			var primary: String?
			var secondary: String?
		}
		
		var globalBinds: [String: BindPair] = [:]
		var agentBinds: [String: [String: BindPair]] = [:]
		
		for mapping in rawMappings {
			guard let actionName = mapping["name"] as? String else { continue }
			let bindIndex = (mapping["bindIndex"] as? NSNumber)?.intValue ?? 0
			let rawKey = (mapping["key"] as? String) ?? "None"
			let formattedKey = formatKey(
				rawKey,
				alt: (mapping["alt"] as? Bool) ?? false,
				cmd: (mapping["cmd"] as? Bool) ?? false,
				ctrl: (mapping["ctrl"] as? Bool) ?? false,
				shift: (mapping["shift"] as? Bool) ?? false
			)
			let characterName = (mapping["characterName"] as? String)?
				.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
			
			if characterName.isEmpty {
				var pair = globalBinds[actionName] ?? BindPair()
				if bindIndex == 0 { pair.primary = formattedKey }
				else if bindIndex == 1 { pair.secondary = formattedKey }
				globalBinds[actionName] = pair
			} else {
				var perAgent = agentBinds[characterName] ?? [:]
				var pair = perAgent[actionName] ?? BindPair()
				if bindIndex == 0 { pair.primary = formattedKey }
				else if bindIndex == 1 { pair.secondary = formattedKey }
				perAgent[actionName] = pair
				agentBinds[characterName] = perAgent
			}
		}
		
		var sections: [KeybindCategorySection] = []
		var mappedActions = Set<String>()
		
		for category in knownCategories {
			var entries: [KeybindEntry] = []
			for spec in category.actions {
				if let pair = globalBinds[spec.id] {
					mappedActions.insert(spec.id)
					entries.append(KeybindEntry(
						actionID: spec.id,
						displayName: spec.label,
						primaryBind: pair.primary,
						secondaryBind: pair.secondary
					))
				}
			}
			if !entries.isEmpty {
				sections.append(KeybindCategorySection(title: category.title, entries: entries))
			}
		}
		
		let unmappedCount = globalBinds.keys.filter { !mappedActions.contains($0) }.count
		
		let agentGroups: [AgentKeybindGroup] = agentBinds.keys.sorted().map { agentKey in
			let binds = agentBinds[agentKey] ?? [:]
			let entries = binds.keys.sorted().map { actionID in
				let pair = binds[actionID]!
				return KeybindEntry(
					actionID: actionID,
					displayName: friendlyActionName(actionID),
					primaryBind: pair.primary,
					secondaryBind: pair.secondary
				)
			}
			return AgentKeybindGroup(
				agentKey: agentKey,
				displayName: resolveAgentName(agentKey, assets: assets),
				entries: entries
			)
		}
		
		return (sections, agentGroups, unmappedCount)
	}
	
	private static func resolveAgentName(_ codename: String, assets: AssetCollection?) -> String {
		if let assets {
			let lower = codename.lowercased()
			if let match = assets.agents.values.first(where: {
				$0.developerName.lowercased() == lower || $0.displayName.lowercased() == lower
			}) {
				return match.displayName
			}
		}
		return agentCodenameFallback[codename.lowercased()] ?? codename
	}
	
	private static func friendlyActionName(_ actionID: String) -> String {
		for category in knownCategories {
			if let found = category.actions.first(where: { $0.id == actionID }) {
				return found.label
			}
		}
		return actionID
	}
	
	private static func formatKey(_ key: String, alt: Bool, cmd: Bool, ctrl: Bool, shift: Bool) -> String {
		if key == "None" || key.isEmpty {
			return String(localized: "Unbound")
		}
		let base = knownKeyNames[key] ?? humanizePascalCase(key)
		var prefixes: [String] = []
		if ctrl { prefixes.append(String(localized: "Ctrl")) }
		if shift { prefixes.append(String(localized: "Shift")) }
		if alt { prefixes.append(String(localized: "Alt")) }
		if cmd { prefixes.append(String(localized: "Cmd")) }
		if prefixes.isEmpty { return base }
		return (prefixes + [base]).joined(separator: " + ")
	}
	
	private static func humanizePascalCase(_ text: String) -> String {
		guard text.count > 1 else { return text }
		var result = ""
		for (idx, char) in text.enumerated() {
			if idx > 0, char.isUppercase {
				result.append(" ")
			}
			result.append(char)
		}
		return result
	}
	
	private struct ActionSpec {
		let id: String
		let label: String
	}
	
	private struct CategorySpec {
		let title: String
		let actions: [ActionSpec]
	}
	
	private static let knownCategories: [CategorySpec] = [
		CategorySpec(title: String(localized: "Movement"), actions: [
			ActionSpec(id: "MoveForward", label: String(localized: "Move Forward")),
			ActionSpec(id: "MoveBackward", label: String(localized: "Move Back")),
			ActionSpec(id: "MoveLeft", label: String(localized: "Strafe Left")),
			ActionSpec(id: "MoveRight", label: String(localized: "Strafe Right")),
			ActionSpec(id: "Walk", label: String(localized: "Walk")),
			ActionSpec(id: "Jump", label: String(localized: "Jump")),
			ActionSpec(id: "Crouch", label: String(localized: "Crouch")),
		]),
		CategorySpec(title: String(localized: "Equipment"), actions: [
			ActionSpec(id: "Fire", label: String(localized: "Fire")),
			ActionSpec(id: "AltFire", label: String(localized: "Alt Fire")),
			ActionSpec(id: "Reload", label: String(localized: "Reload")),
			ActionSpec(id: "EquipPrimary", label: String(localized: "Primary Weapon")),
			ActionSpec(id: "EquipSecondary", label: String(localized: "Secondary Weapon")),
			ActionSpec(id: "EquipMelee", label: String(localized: "Melee")),
			ActionSpec(id: "EquipBomb", label: String(localized: "Spike")),
			ActionSpec(id: "UseObject", label: String(localized: "Use / Defuse")),
			ActionSpec(id: "DropEquipped", label: String(localized: "Drop Weapon")),
			ActionSpec(id: "UseAbility1", label: String(localized: "Ability 1")),
			ActionSpec(id: "UseAbility2", label: String(localized: "Ability 2")),
			ActionSpec(id: "UseSignatureAbility", label: String(localized: "Signature Ability")),
			ActionSpec(id: "UseUltimateAbility", label: String(localized: "Ultimate")),
			ActionSpec(id: "InspectWeapon", label: String(localized: "Inspect Weapon")),
		]),
		CategorySpec(title: String(localized: "Communication"), actions: [
			ActionSpec(id: "Ping", label: String(localized: "Ping")),
			ActionSpec(id: "RadioWheel", label: String(localized: "Radio Wheel")),
			ActionSpec(id: "PushToTalk", label: String(localized: "Team Voice")),
			ActionSpec(id: "PartyPushToTalk", label: String(localized: "Party Voice")),
			ActionSpec(id: "TeamChat", label: String(localized: "Team Chat")),
			ActionSpec(id: "AllChat", label: String(localized: "All Chat")),
		]),
		CategorySpec(title: String(localized: "Interface"), actions: [
			ActionSpec(id: "BuyMenu", label: String(localized: "Buy Menu")),
			ActionSpec(id: "Scoreboard", label: String(localized: "Scoreboard")),
			ActionSpec(id: "Minimap", label: String(localized: "Map")),
			ActionSpec(id: "Spray", label: String(localized: "Spray")),
			ActionSpec(id: "PauseMenu", label: String(localized: "Menu")),
		]),
	]
	
	private static let knownKeyNames: [String: String] = [
		"SpaceBar": String(localized: "Space Bar"),
		"LeftControl": String(localized: "Left Ctrl"),
		"RightControl": String(localized: "Right Ctrl"),
		"LeftShift": String(localized: "Left Shift"),
		"RightShift": String(localized: "Right Shift"),
		"LeftAlt": String(localized: "Left Alt"),
		"RightAlt": String(localized: "Right Alt"),
		"Tab": String(localized: "Tab"),
		"CapsLock": String(localized: "Caps Lock"),
		"Escape": String(localized: "Esc"),
		"Enter": String(localized: "Enter"),
		"BackSpace": String(localized: "Backspace"),
		"LeftMouseButton": String(localized: "Left Mouse Button"),
		"RightMouseButton": String(localized: "Right Mouse Button"),
		"MiddleMouseButton": String(localized: "Middle Mouse Button"),
		"ThumbMouseButton": String(localized: "Mouse 4"),
		"ThumbMouseButton2": String(localized: "Mouse 5"),
		"MouseScrollUp": String(localized: "Mouse Wheel Up"),
		"MouseScrollDown": String(localized: "Mouse Wheel Down"),
		"One": "1", "Two": "2", "Three": "3", "Four": "4", "Five": "5",
		"Six": "6", "Seven": "7", "Eight": "8", "Nine": "9", "Zero": "0",
	]
	
	private static let agentCodenameFallback: [String: String] = [
		"clay": "Raze",
		"pandemic": "Viper",
		"wraith": "Omen",
		"hunter": "Sova",
		"thorne": "Sage",
		"phoenix": "Phoenix",
		"wushu": "Jett",
		"gumshoe": "Cypher",
		"sarge": "Brimstone",
		"breach": "Breach",
		"vampire": "Reyna",
		"killjoy": "Killjoy",
		"guide": "Skye",
		"stealth": "Yoru",
		"rift": "Astra",
		"grenadier": "KAY/O",
		"deadeye": "Chamber",
		"sprinter": "Neon",
		"bountyhunter": "Fade",
		"mage": "Harbor",
		"aggrobot": "Gekko",
		"cable": "Deadlock",
		"sequoia": "Iso",
		"smonk": "Clove",
		"nox": "Vyse",
		"cashew": "Tejo",
		"terra": "Waylay",
	]
}
