import Foundation
import WidgetKit

public enum RuntimeEnvironment {
	public static let isWidgetExtension: Bool = Bundle.main.bundleURL.pathExtension == "appex"
}

public enum SharedAppGroup {
	private static let fallbackIdentifiers = [
		"group.com.dtl21.Recon-Bolt.shared",
		"group.juliand665.Recon-Bolt.shared",
	]
	
	private static let resolved: (identifier: String?, containerURL: URL?) = {
		let fileManager = FileManager.default
		var candidates: [String] = []
		var seen: Set<String> = []
		
		func appendCandidates(_ list: [String]?) {
			guard let list else { return }
			for raw in list {
				let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
				guard !trimmed.isEmpty, !trimmed.contains("*"), seen.insert(trimmed).inserted else { continue }
				candidates.append(trimmed)
			}
		}
		
		// 1. AltStore / SideStore / iloader remapped groups
		appendCandidates(Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String])
		
		let parentAppURL: URL? = RuntimeEnvironment.isWidgetExtension
			? Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent()
			: nil
		
		if let parentAppURL,
		   let parentPlist = NSDictionary(contentsOf: parentAppURL.appendingPathComponent("Info.plist")) as? [String: Any] {
			appendCandidates(parentPlist["ALTAppGroups"] as? [String])
		}
		
		// 2. Provisioning profile entitlements (works across paid teams and remapped profiles)
		appendCandidates(appGroupsFromProvisioningProfile(in: Bundle.main.bundleURL))
		if let parentAppURL {
			appendCandidates(appGroupsFromProvisioningProfile(in: parentAppURL))
		}
		
		// 3. Explicit fallbacks
		appendCandidates(fallbackIdentifiers)
		
		for identifier in candidates {
			if let url = fileManager.containerURL(forSecurityApplicationGroupIdentifier: identifier) {
				return (identifier, url)
			}
		}
		return (nil, nil)
	}()
	
	public static var activeIdentifier: String? { resolved.identifier }
	public static var containerURL: URL? { resolved.containerURL }
	
	public static let userDefaults: UserDefaults = {
		if containerURL != nil,
		   let identifier = activeIdentifier,
		   let suite = UserDefaults(suiteName: identifier) {
			return suite
		}
		return .standard
	}()
	
	public static func reloadAllWidgets(allowFromExtension: Bool = false) {
		guard allowFromExtension || !RuntimeEnvironment.isWidgetExtension else { return }
		WidgetCenter.shared.reloadAllTimelines()
	}
	
	public static func reloadWidget(_ kind: WidgetKind, allowFromExtension: Bool = false) {
		guard allowFromExtension || !RuntimeEnvironment.isWidgetExtension else { return }
		WidgetCenter.shared.reloadTimelines(ofKind: kind.rawValue)
	}
	
	private static func appGroupsFromProvisioningProfile(in bundleURL: URL) -> [String] {
		let profileURL = bundleURL.appendingPathComponent("embedded.mobileprovision")
		guard let data = try? Data(contentsOf: profileURL) else { return [] }
		let content = String(decoding: data, as: UTF8.self)
		guard let start = content.range(of: "<?xml"),
			  let end = content.range(of: "</plist>", range: start.lowerBound..<content.endIndex) else {
			return []
		}
		let plistSlice = String(content[start.lowerBound..<end.upperBound])
		guard let plistData = plistSlice.data(using: .utf8),
			  let dict = try? PropertyListSerialization.propertyList(from: plistData, format: nil) as? [String: Any],
			  let entitlements = dict["Entitlements"] as? [String: Any],
			  let groups = entitlements["com.apple.security.application-groups"] as? [String] else {
			return []
		}
		return groups
	}
}
