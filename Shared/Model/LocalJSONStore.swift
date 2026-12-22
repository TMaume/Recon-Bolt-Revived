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
	
	/// Performs a cross-process coordinated read-modify-write cycle using `NSFileCoordinator`
	/// on the per-filename serial queue, preventing lost updates between App and Widget processes.
	@discardableResult
	public static func mutateAsync<T: Codable>(
		_ type: T.Type,
		in filename: String,
		defaultValue: @autoclosure @escaping @Sendable () -> T,
		transform: @escaping @Sendable (inout T) -> Void
	) async -> T {
		let fileURL = url(for: filename)
		let fileQueue = queue(for: filename)
		let box = await withCheckedContinuation { (continuation: CheckedContinuation<UncheckedBox<T>, Never>) in
			fileQueue.async {
				let updated = mutateOnQueue(
					T.self,
					at: fileURL,
					filename: filename,
					defaultValue: defaultValue,
					transform: transform
				)
				continuation.resume(returning: UncheckedBox(value: updated))
			}
		}
		return box.value
	}
	
	private static func ensureDirectoryExists(for fileURL: URL) throws {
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
	}
	
	private static func mutateOnQueue<T: Codable>(
		_ type: T.Type,
		at fileURL: URL,
		filename: String,
		defaultValue: () -> T,
		transform: (inout T) -> Void
	) -> T {
		var result = defaultValue()
		var coordinatorError: NSError?
		let coordinator = NSFileCoordinator(filePresenter: nil)
		coordinator.coordinate(
			writingItemAt: fileURL,
			options: .forReplacing,
			error: &coordinatorError
		) { coordinatedURL in
			if let existingData = try? Data(contentsOf: coordinatedURL),
			   let decoded = try? makeDecoder().decode(T.self, from: existingData) {
				result = decoded
			}
			transform(&result)
			do {
				try ensureDirectoryExists(for: coordinatedURL)
				let data = try makeEncoder().encode(result)
				try data.write(to: coordinatedURL, options: .atomic)
			} catch {
				AppLogger.storage.error("failed mutating \(filename, privacy: .public): \(String(describing: error), privacy: .private)")
			}
		}
		if let coordinatorError {
			AppLogger.storage.error("file coordinator mutate error for \(filename, privacy: .public): \(String(describing: coordinatorError), privacy: .private)")
		}
		return result
	}
	
	private static func writeOnQueue<T: Encodable>(_ value: T, to fileURL: URL, filename: String) {
		do {
			try ensureDirectoryExists(for: fileURL)
			let data = try makeEncoder().encode(value)
			var coordinatorError: NSError?
			var writeError: Error?
			let coordinator = NSFileCoordinator(filePresenter: nil)
			coordinator.coordinate(
				writingItemAt: fileURL,
				options: .forReplacing,
				error: &coordinatorError
			) { coordinatedURL in
				do {
					try data.write(to: coordinatedURL, options: .atomic)
				} catch {
					writeError = error
				}
			}
			if let coordinatorError {
				throw coordinatorError
			}
			if let writeError {
				throw writeError
			}
		} catch {
			AppLogger.storage.error("failed saving \(filename, privacy: .public): \(String(describing: error), privacy: .private)")
		}
	}
	
	private static func decodeOnQueue<T: Decodable>(_ type: T.Type, from fileURL: URL) -> T? {
		var coordinatorError: NSError?
		var decoded: T?
		let coordinator = NSFileCoordinator(filePresenter: nil)
		coordinator.coordinate(
			readingItemAt: fileURL,
			options: [],
			error: &coordinatorError
		) { coordinatedURL in
			guard let data = try? Data(contentsOf: coordinatedURL) else { return }
			decoded = try? makeDecoder().decode(T.self, from: data)
		}
		return decoded
	}
}
