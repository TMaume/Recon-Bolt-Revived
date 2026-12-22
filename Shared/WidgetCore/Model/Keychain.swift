import Foundation
import HandyOperators

public protocol Keychain {
	func store(_ data: Data, forKey key: String) throws
	func loadData(forKey key: String) throws -> Data
	func deleteEntry(forKey key: String) throws
}

public extension Keychain where Self == OSKeychain {
	static var standard: Self { .instance }
}

public final class OSKeychain: Keychain {
	public static let instance = OSKeychain()
	
	private init() {}
	
	public func store(_ data: Data, forKey key: String) throws {
		try Context(key: key).store(data)
		if !RuntimeEnvironment.isWidgetExtension {
			Self.writeWidgetMirror(data, forKey: key)
		}
	}
	
	public func loadData(forKey key: String) throws -> Data {
		do {
			let data = try Context(key: key).loadData()
			if !RuntimeEnvironment.isWidgetExtension {
				Self.writeWidgetMirrorIfMissing(data, forKey: key)
			}
			return data
		} catch {
			if RuntimeEnvironment.isWidgetExtension,
			   let mirrored = Self.readWidgetMirror(forKey: key) {
				return mirrored
			}
			throw error
		}
	}
	
	public func deleteEntry(forKey key: String) throws {
		try Context(key: key).deleteEntry()
		if !RuntimeEnvironment.isWidgetExtension {
			Self.deleteWidgetMirror(forKey: key)
		}
	}
	
	public static func mirrorExistingEntriesIfNeeded(keys: [String]) {
		guard !RuntimeEnvironment.isWidgetExtension, mirrorDirectoryURL != nil else { return }
		for key in keys {
			guard mirrorFileURL(forKey: key).map({ !FileManager.default.fileExists(atPath: $0.path) }) == true,
				  let data = try? Context(key: key).loadData() else { continue }
			writeWidgetMirror(data, forKey: key)
		}
	}
	
	private static var mirrorDirectoryURL: URL? {
		SharedAppGroup.containerURL?
			.appendingPathComponent("Library/Application Support/widget-sessions", isDirectory: true)
	}
	
	private static func mirrorFileURL(forKey key: String) -> URL? {
		let sanitized = key.replacingOccurrences(of: "/", with: "_")
		return mirrorDirectoryURL?.appendingPathComponent("\(sanitized).bin", isDirectory: false)
	}
	
	private static func writeWidgetMirrorIfMissing(_ data: Data, forKey key: String) {
		guard let url = mirrorFileURL(forKey: key),
			  !FileManager.default.fileExists(atPath: url.path) else { return }
		writeWidgetMirror(data, forKey: key)
	}
	
	private static func writeWidgetMirror(_ data: Data, forKey key: String) {
		guard let url = mirrorFileURL(forKey: key) else { return }
		do {
			try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
			try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
		} catch {
			AppLogger.auth.error("failed writing widget session mirror: \(String(describing: error), privacy: .private)")
		}
	}
	
	private static func readWidgetMirror(forKey key: String) -> Data? {
		guard let url = mirrorFileURL(forKey: key) else { return nil }
		return try? Data(contentsOf: url)
	}
	
	private static func deleteWidgetMirror(forKey key: String) {
		guard let url = mirrorFileURL(forKey: key) else { return }
		try? FileManager.default.removeItem(at: url)
	}
	
	private struct Context {
		var key: String
		
		func makeQuery(setting attributes: [CFString: Any] = [:]) -> CFDictionary {
			attributes.merging([
				kSecClass: kSecClassGenericPassword,
				kSecAttrAccount: key,
			]) { (arg, def) in arg } as CFDictionary
		}
		
		func store(_ data: Data) throws {
			let attributes: [CFString: Any] = [
				kSecValueData: data,
				kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlock,
			]
			let updateStatus = SecItemUpdate(makeQuery(), attributes as CFDictionary)
			if updateStatus == noErr {
				return
			}
			if updateStatus == errSecItemNotFound {
				let addStatus = SecItemAdd(makeQuery(setting: attributes), nil)
				if addStatus == errSecDuplicateItem {
					try SecItemUpdate(makeQuery(), attributes as CFDictionary) <- checkStatus
					return
				}
				try checkStatus(addStatus)
				return
			}
			try checkStatus(updateStatus)
		}
		
		func loadData() throws -> Data {
			let query = makeQuery(setting: [
				kSecReturnData: true,
			])
			
			var item: CFTypeRef?
			try SecItemCopyMatching(query, &item) <- checkStatus
			guard let data = item as? Data else {
				throw error(reason: .wrongType(item.map { type(of: $0) } ?? CFTypeRef?.self))
			}
			return data
		}
		
		func deleteEntry() throws {
			let query = makeQuery()
			let status = SecItemDelete(query)
			guard status == noErr || status == errSecItemNotFound else {
				try checkStatus(status)
				return
			}
		}
		
		private func checkStatus(_ status: OSStatus) throws {
			guard status == noErr else {
				AppLogger.auth.error("keychain operation failed with OSStatus \(status)")
				throw error(reason: .osError(status))
			}
		}
		
		func error(reason: KeychainError.Reason) -> KeychainError {
			.init(key: key, reason: reason)
		}
	}
	
	public struct KeychainError: Error, LocalizedError {
		public var key: String
		public var reason: Reason
		
		public var errorDescription: String? {
			String(localized: "Keychain error for key '\(key)': \(reason.description)", table: "Errors")
		}
		
		public enum Reason: CustomStringConvertible {
			case osError(OSStatus)
			case wrongType(Any.Type)
			
			public var description: String {
				switch self {
				case .osError(let status):
					return String(localized: "Unknown keychain error: \(status)", table: "Errors")
				case .wrongType(let type):
					return String(localized: "Unexpected type found: \("\(type)")", table: "Errors", comment: "Keychain error.")
				}
			}
		}
	}
}

#if DEBUG
public struct MockKeychain: Keychain {
	public func store(_ data: Data, forKey key: String) throws { throw MockError() }
	public func loadData(forKey key: String) throws -> Data { throw MockError() }
	public func deleteEntry(forKey key: String) throws { throw MockError() }
	
	public struct MockError: Error {}
}
#endif
