import Foundation

public enum LocalJSONStore {
	// Sendable: transfers a freshly decoded value once from a file queue to the caller continuation.
	private struct UncheckedBox<T>: @unchecked Sendable {
		let value: T
	}
	
	private static let registryLock = NSLock()
	private static var queuesByFilename: [String: DispatchQueue] = [:]
	private static var ensuredDirectories: Set<URL> = []
	
	private static func queue(for filename: String) -> DispatchQueue {
		registryLock.lock()
		defer { registryLock.unlock() }
		if let existing = queuesByFilename[filename] {
			return existing
		}
		let created = DispatchQueue(
			label: "com.reconbolt.localjsonstore.\(filename)",
			qos: .utility
		)
		queuesByFilename[filename] = created
		return created
	}
	
	private static func makeDecoder() -> JSONDecoder {
		let decoder = JSONDecoder()
		decoder.dateDecodingStrategy = .iso8601
		return decoder
	}
	
	private static func makeEncoder() -> JSONEncoder {
		let encoder = JSONEncoder()
		encoder.dateEncodingStrategy = .iso8601
		return encoder
	}
	
	public static func url(for filename: String) -> URL {
		FolderLocations.localData.appendingPathComponent(filename, isDirectory: false)
	}
	
	public static func load<T: Decodable>(_ type: T.Type, from filename: String) -> T? {
		let fileURL = url(for: filename)
		return queue(for: filename).sync {
			decodeOnQueue(T.self, from: fileURL)
		}
	}
	
	public static func loadAsync<T: Decodable>(
		_ type: T.Type,
		from filename: String,
		qos: DispatchQoS.QoSClass = .utility
	) async -> T? {
		let fileURL = url(for: filename)
		let fileQueue = queue(for: filename)
		let dispatchQoS = DispatchQoS(qosClass: qos, relativePriority: 0)
		let box = await withCheckedContinuation { (continuation: CheckedContinuation<UncheckedBox<T?>, Never>) in
			fileQueue.async(qos: dispatchQoS) {
				let decoded = decodeOnQueue(T.self, from: fileURL)
				continuation.resume(returning: UncheckedBox(value: decoded))
			}
		}
		return box.value
	}
	
	public static func save<T: Encodable>(
		_ value: T,
		to filename: String,
		completion: (@Sendable () -> Void)? = nil
	) {
		let fileURL = url(for: filename)
		let boxed = UncheckedBox(value: value)
		queue(for: filename).async {
			writeOnQueue(boxed.value, to: fileURL, filename: filename)
			completion?()
		}
	}
	
	public static func saveAndWait<T: Encodable>(_ value: T, to filename: String) async {
		let fileURL = url(for: filename)
		let boxed = UncheckedBox(value: value)
		let fileQueue = queue(for: filename)
		await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
			fileQueue.async {
				writeOnQueue(boxed.value, to: fileURL, filename: filename)
				continuation.resume()
			}
		}
	}
	
	private static func writeOnQueue<T: Encodable>(_ value: T, to fileURL: URL, filename: String) {
		do {
			let directory = fileURL.deletingLastPathComponent()
			registryLock.lock()
			let needsCreate = !ensuredDirectories.contains(directory)
			registryLock.unlock()
			if needsCreate {
				try FileManager.default.createDirectory(
					at: directory,
					withIntermediateDirectories: true
				)
				registryLock.lock()
				ensuredDirectories.insert(directory)
				registryLock.unlock()
			}
			let data = try makeEncoder().encode(value)
			try data.write(to: fileURL, options: .atomic)
		} catch {
			AppLogger.storage.error("failed saving \(filename, privacy: .public): \(String(describing: error), privacy: .private)")
		}
	}
	
	private static func decodeOnQueue<T: Decodable>(_ type: T.Type, from fileURL: URL) -> T? {
		guard let data = try? Data(contentsOf: fileURL) else { return nil }
		return try? makeDecoder().decode(T.self, from: data)
	}
}
