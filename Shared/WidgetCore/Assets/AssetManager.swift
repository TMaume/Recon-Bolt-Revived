import SwiftUI
import ValorantAPI
import UserDefault
import HandyOperators
import WidgetKit

@MainActor
public final class AssetManager: ObservableObject {
	@Published public private(set) var assets: AssetCollection? {
		didSet {
			if RuntimeEnvironment.isWidgetExtension {
				Self.cachedWidgetAssets = assets
			}
		}
	}
	@Published public private(set) var error: Error?
	@Published public private(set) var isLoadingInitialAssets: Bool
	@Published public private(set) var isDownloadingAssets: Bool = false
	// Sendable: cached value is strictly guarded by NSLock.
	private final class LockedWidgetAssetsCache: @unchecked Sendable {
		private let lock = NSLock()
		private var value: AssetCollection?
		
		func get() -> AssetCollection? {
			lock.withLock { value }
		}
		
		func set(_ newValue: AssetCollection?) {
			lock.withLock { value = newValue }
		}
	}
	
	private nonisolated static let widgetAssetsCache = LockedWidgetAssetsCache()
	
	fileprivate nonisolated static var cachedWidgetAssets: AssetCollection? {
		get { widgetAssetsCache.get() }
		set { widgetAssetsCache.set(newValue) }
	}
	private var isDownloading = false
	private var initialDiskLoadTask: Task<Void, Never>?
	private var missingBundleAttemptDates: [StoreBundle.Asset.ID: Date] = [:]
	private var inFlightBundleTasks: [StoreBundle.Asset.ID: Task<Bool, Never>] = [:]
	private static let missingBundleCooldown: TimeInterval = 300
	
	public var languageOverride: String? {
		storage.languageOverride
	}
	
	public var installedAt: Date? {
		storage.installedAt
	}
	
	public var hasBackup: Bool {
		FileManager.default.fileExists(atPath: Self.backupFileURL.path)
	}
	
	@Published private var storage: Storage
	
	private nonisolated static let legacyStoredDefaultsKey = "AssetManager.stored"
	
	public nonisolated static var binaryStoredFileURL: URL {
		FolderLocations.localData.appendingPathComponent("AssetCollection.plist", isDirectory: false)
	}
	
	public nonisolated static var storedFileURL: URL {
		FolderLocations.localData.appendingPathComponent("AssetCollection.json", isDirectory: false)
	}
	
	public nonisolated static var backupFileURL: URL {
		FolderLocations.localData.appendingPathComponent("AssetBackup.bin", isDirectory: false)
	}
	
	public init() {
		let storage = PerfMonitor.measure("AssetManager.init", warnOverMs: 0) {
			Storage()
		}
		self.storage = storage
		
		if RuntimeEnvironment.isWidgetExtension {
			// Widgets must stay strictly read-only on disk to avoid hitting the ~30 MB Jetsam OOM ceiling.
			let loaded = Self.cachedWidgetAssets ?? Self.loadStoredAssetsFromDiskOrMigrate()
			self.assets = loaded
			self.isLoadingInitialAssets = false
			Self.cachedWidgetAssets = loaded
			if loaded != nil, storage.installedAt == nil {
				self.storage.installedAt = Date()
			}
		} else if isInSwiftUIPreview {
			let loaded = Self.loadStoredAssetsFromDiskOrMigrate()
			self.assets = loaded
			self.isLoadingInitialAssets = false
			if loaded != nil, storage.installedAt == nil {
				self.storage.installedAt = Date()
			}
			Task { await tryLoadAssets() }
		} else {
			self.isLoadingInitialAssets = true
			let loadTask = Task { @MainActor [weak self] in
				let loaded = await Task.detached(priority: .high) {
					Self.loadStoredAssetsFromDiskOrMigrate()
				}.value
				guard let self else { return }
				if self.assets == nil, let loaded {
					self.assets = loaded
					self.isLoadingInitialAssets = false
					if self.storage.installedAt == nil {
						self.storage.installedAt = Date()
					}
				}
			}
			self.initialDiskLoadTask = loadTask
			Task { [weak self] in
				await loadTask.value
				guard let self else { return }
				defer { self.isLoadingInitialAssets = false }
				await self.tryLoadAssets()
			}
		}
	}
	
	private init(assets: AssetCollection?) {
		self.storage = Storage()
		self.assets = assets
		self.isLoadingInitialAssets = (assets == nil)
		
		Task { [weak self] in
			guard let self else { return }
			defer { self.isLoadingInitialAssets = false }
			await self.tryLoadAssets()
		}
	}
	
	public func setLanguageOverride(to language: String?) async {
		storage.languageOverride = language
		await tryLoadAssets()
		SharedAppGroup.reloadAllWidgets()
	}
	
	public func tryLoadAssets() async {
		guard !RuntimeEnvironment.isWidgetExtension else { return }
		await initialDiskLoadTask?.value
		guard !isDownloading else { return }
		isDownloading = true
		isDownloadingAssets = true
		defer {
			isDownloading = false
			isDownloadingAssets = false
		}
		
		// Only publish actual changes: this runs on every scene activation (e.g. returning from Mail
		// during 2FA), and a spurious objectWillChange re-renders the whole app, including open sheets.
		if self.error != nil { self.error = nil }
		do {
			let loaded = try await loadAssets()
			if let current = assets, current.version == loaded.version, current.language == loaded.language, storage.schemaVersion == Self.currentSchemaVersion {
				if current.flex.isEmpty != loaded.flex.isEmpty
					|| current.levelBorders.isEmpty != loaded.levelBorders.isEmpty
					|| current.gamePods.isEmpty != loaded.gamePods.isEmpty {
					assets = loaded
				}
				return
			}
			assets = loaded
		} catch {
			self.error = error
		}
	}
	
	/// Checks for newer assets on Valorant-API and downloads them if an update is available (or when `force` is true).
	/// - returns: `true` if new assets were downloaded, `false` if already up to date.
	@discardableResult
	public func checkForUpdates(force: Bool = false) async throws -> Bool {
		guard !RuntimeEnvironment.isWidgetExtension else { return false }
		await initialDiskLoadTask?.value
		guard !isDownloading else { return false }
		isDownloading = true
		isDownloadingAssets = true
		defer {
			isDownloading = false
			isDownloadingAssets = false
		}
		
		error = nil
		let language = resolvedLanguage
		let client = AssetClient(language: language)
		let newest = try await client.getCurrentVersion()
		
		if !force, let current = assets, storage.schemaVersion == Self.currentSchemaVersion, current.version == newest, current.language == language {
			return false
		}
		
		let downloaded = try await downloadAndStore(client: client, version: newest, existingAssets: assets)
		assets = downloaded
		return true
	}
	
	/// Fetches a single missing bundle from Valorant-API on demand, coalescing concurrent requests and throttling retries.
	@discardableResult
	public func fetchMissingBundleIfNeeded(id: StoreBundle.Asset.ID, force: Bool = false) async -> Bool {
		guard !RuntimeEnvironment.isWidgetExtension else { return assets?.bundles[id] != nil }
		await initialDiskLoadTask?.value
		if assets?.bundles[id] != nil {
			return true
		}
		if !force,
		   let lastAttempt = missingBundleAttemptDates[id],
		   Date().timeIntervalSince(lastAttempt) < Self.missingBundleCooldown {
			return false
		}
		if let existingTask = inFlightBundleTasks[id] {
			return await existingTask.value
		}
		
		let language = resolvedLanguage
		let task = Task<Bool, Never> {
			self.missingBundleAttemptDates[id] = Date()
			do {
				let bundle = try await AssetClient(language: language).getBundleInfo(id: id)
				guard let current = self.assets, current.language == language else { return false }
				let updated = current.withBundle(bundle)
				self.assets = updated
				try? await self.persistCollection(updated)
				return true
			} catch {
				return false
			}
		}
		inFlightBundleTasks[id] = task
		let resolved = await task.value
		inFlightBundleTasks[id] = nil
		return resolved
	}
	
	public func repairAssets(imageManager: ImageManager = .shared) async {
		await imageManager.clear()
		await reset()
		await tryLoadAssets()
	}
	
	public func reset() async {
		await initialDiskLoadTask?.value
		error = nil
		assets = nil
		storage.schemaVersion = 0
		await Task.detached(priority: .utility) {
			try? FileManager.default.removeItem(at: Self.binaryStoredFileURL)
			try? FileManager.default.removeItem(at: Self.storedFileURL)
			UserDefaults.shared.removeObject(forKey: Self.legacyStoredDefaultsKey)
		}.value
	}
	
	public nonisolated static func computeStorageSizes() async -> (installedBytes: Int64, backupBytes: Int64, widgetBytes: Int64) {
		await Task.detached(priority: .userInitiated) {
			let binaryBytes = FileManager.default.sizeOfItem(atPath: Self.binaryStoredFileURL.path)
			let jsonBytes = FileManager.default.sizeOfItem(atPath: Self.storedFileURL.path)
			let combined = Int64(binaryBytes ?? 0) + Int64(jsonBytes ?? 0)
			let installedBytes = combined > 0 ? combined : Int64(Self.legacyStoredDefaultsData()?.count ?? 0)
			let backupBytes = Int64(FileManager.default.sizeOfItem(atPath: Self.backupFileURL.path) ?? 0)
			let widgetBytes = Self.computeWidgetBytes()
			return (installedBytes, backupBytes, widgetBytes)
		}.value
	}
	
	private nonisolated static func legacyStoredDefaultsData() -> Data? {
		(UserDefaults.shared.array(forKey: legacyStoredDefaultsKey) as? [Data])?.first
			?? UserDefaults.shared.data(forKey: legacyStoredDefaultsKey)
	}
	
	public nonisolated static func loadCachedAssetsFromDisk() -> AssetCollection? {
		cachedWidgetAssets ?? loadStoredAssetsFromDiskOrMigrate()
	}
	
	private nonisolated static func decodeStoredCollection(from url: URL, preferBinaryPlist: Bool) -> AssetCollection? {
		guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
		if preferBinaryPlist {
			if let decoded = try? PropertyListDecoder().decode(AssetCollection.self, from: data) {
				return decoded
			}
			return try? JSONDecoder().decode(AssetCollection.self, from: data)
		} else {
			if let decoded = try? JSONDecoder().decode(AssetCollection.self, from: data) {
				return decoded
			}
			return try? PropertyListDecoder().decode(AssetCollection.self, from: data)
		}
	}
	
	private nonisolated static func encodeCollectionForDisk(_ collection: AssetCollection) throws -> (data: Data, isBinaryPlist: Bool) {
		let plistEncoder = PropertyListEncoder()
		plistEncoder.outputFormat = .binary
		do {
			let data = try plistEncoder.encode(collection)
			return (data, true)
		} catch {
			AppLogger.assets.warning("binary plist encode failed, falling back to JSON: \(String(describing: error), privacy: .private)")
			let jsonData = try JSONEncoder().encode(collection)
			return (jsonData, false)
		}
	}
	
	private nonisolated static func loadStoredAssetsFromDiskOrMigrate() -> AssetCollection? {
		PerfMonitor.measure("AssetManager.loadStoredAssets", warnOverMs: 5.0) {
			let fm = FileManager.default
			
			// Fast path: binary PropertyList (App + read-only Widgets)
			if fm.fileExists(atPath: binaryStoredFileURL.path) {
				if let decoded = decodeStoredCollection(from: binaryStoredFileURL, preferBinaryPlist: true) {
					return decoded
				}
				if fm.fileExists(atPath: backupFileURL.path),
				   let decodedBackup = decodeStoredCollection(from: backupFileURL, preferBinaryPlist: true) {
					return decodedBackup
				}
				return nil
			}
			
			// Legacy JSON path with silent background migration to binary plist
			if fm.fileExists(atPath: storedFileURL.path) {
				if let decoded = decodeStoredCollection(from: storedFileURL, preferBinaryPlist: false) {
					if !RuntimeEnvironment.isWidgetExtension {
						Task.detached(priority: .utility) {
							do {
								let encoded = try encodeCollectionForDisk(decoded)
								guard encoded.isBinaryPlist else { return }
								try FileManager.default.createDirectory(
									at: binaryStoredFileURL.deletingLastPathComponent(),
									withIntermediateDirectories: true
								)
								try encoded.data.write(to: binaryStoredFileURL, options: .atomic)
								try? FileManager.default.removeItem(at: storedFileURL)
							} catch {
								AppLogger.assets.error("failed to migrate AssetCollection to binary plist: \(String(describing: error), privacy: .private)")
							}
						}
					}
					return decoded
				}
				if fm.fileExists(atPath: backupFileURL.path),
				   let decodedBackup = decodeStoredCollection(from: backupFileURL, preferBinaryPlist: true) {
					return decodedBackup
				}
				return nil
			}
			
			if let legacyData = legacyStoredDefaultsData(),
			   let decoded = try? JSONDecoder().decode(AssetCollection.self, from: legacyData) {
				do {
					try fm.createDirectory(
						at: binaryStoredFileURL.deletingLastPathComponent(),
						withIntermediateDirectories: true
					)
					let encoded = try encodeCollectionForDisk(decoded)
					let targetURL = encoded.isBinaryPlist ? binaryStoredFileURL : storedFileURL
					try encoded.data.write(to: targetURL, options: .atomic)
					UserDefaults.shared.removeObject(forKey: legacyStoredDefaultsKey)
				} catch {
					AppLogger.assets.error("failed to migrate AssetCollection to file: \(String(describing: error), privacy: .private)")
				}
				return decoded
			}
			
			if fm.fileExists(atPath: backupFileURL.path),
			   let decodedBackup = decodeStoredCollection(from: backupFileURL, preferBinaryPlist: true) {
				return decodedBackup
			}
			return nil
		}
	}
	
	private nonisolated static func computeWidgetBytes() -> Int64 {
		guard let groupURL = SharedAppGroup.containerURL else {
			return 0
		}
		let cachesURL = groupURL.appendingPathComponent("Library/Caches", isDirectory: true)
		guard let contents = try? FileManager.default.contentsOfDirectory(
			at: cachesURL,
			includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey]
		) else {
			return 0
		}
		var total: Int64 = 0
		for item in contents where item.lastPathComponent != "AssetImage" {
			total += directoryOrFileSize(at: item)
		}
		return total
	}
	
	private nonisolated static func directoryOrFileSize(at url: URL) -> Int64 {
		guard let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey]) else {
			return 0
		}
		if values.isDirectory == true {
			guard let children = try? FileManager.default.contentsOfDirectory(
				at: url,
				includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey]
			) else { return 0 }
			return children.reduce(0) { $0 + directoryOrFileSize(at: $1) }
		}
		return Int64(values.fileSize ?? 0)
	}
	
	#if DEBUG
	public static let forPreviews = AssetManager()
	public static let mockEmpty = AssetManager(assets: nil)
	#endif
	
	private static let currentSchemaVersion = 7
	
	public var resolvedLanguage: String {
		languageOverride
		?? Bundle.preferredLocalizations(from: Locale.valorantLanguages).first
		?? "en-US"
	}
	
	private func loadAssets() async throws -> AssetCollection {
		let language = resolvedLanguage
		let client = AssetClient(language: language)
		
		let version = try await client.getCurrentVersion()
		if
			storage.schemaVersion == Self.currentSchemaVersion,
			let stored = self.assets,
			stored.version == version,
			stored.language == language
		{
			return stored
		} else {
			return try await downloadAndStore(client: client, version: version, existingAssets: self.assets)
		}
	}
	
	private func downloadAndStore(
		client: AssetClient,
		version: AssetVersion,
		existingAssets: AssetCollection?
	) async throws -> AssetCollection {
		guard !RuntimeEnvironment.isWidgetExtension else {
			if let existingAssets {
				return existingAssets
			}
			throw CancellationError()
		}
		var downloaded = try await client.collectAssets(for: version)
		if let existing = existingAssets, existing.language == downloaded.language {
			if (downloaded.flex.isEmpty && !existing.flex.isEmpty)
				|| (downloaded.levelBorders.isEmpty && !existing.levelBorders.isEmpty)
				|| (downloaded.gamePods.isEmpty && !existing.gamePods.isEmpty) {
				downloaded = AssetCollection(
					version: downloaded.version,
					language: downloaded.language,
					maps: downloaded.maps,
					agents: downloaded.agents,
					missions: downloaded.missions,
					contracts: downloaded.contracts,
					gameModes: downloaded.gameModes,
					queues: downloaded.queues,
					objectives: downloaded.objectives,
					playerCards: downloaded.playerCards,
					playerTitles: downloaded.playerTitles,
					weapons: downloaded.weapons,
					seasons: downloaded.seasons,
					skinsByLevelID: downloaded.skinsByLevelID,
					sprays: downloaded.sprays,
					buddies: downloaded.buddies,
					buddiesByLevelID: downloaded.buddiesByLevelID,
					currencies: downloaded.currencies,
					bundles: downloaded.bundles,
					contentTiers: downloaded.contentTiers,
					flex: downloaded.flex.isEmpty ? existing.flex : downloaded.flex,
					levelBorders: downloaded.levelBorders.isEmpty ? existing.levelBorders : downloaded.levelBorders,
					gamePods: downloaded.gamePods.isEmpty ? existing.gamePods : downloaded.gamePods
				)
			}
		}
		let finalCollection = downloaded
		try await persistCollection(finalCollection)
		storage.schemaVersion = Self.currentSchemaVersion
		storage.installedAt = Date()
		return finalCollection
	}
	
	private func persistCollection(_ collection: AssetCollection) async throws {
		try await Task.detached(priority: .utility) {
			let fm = FileManager.default
			try fm.createDirectory(
				at: Self.binaryStoredFileURL.deletingLastPathComponent(),
				withIntermediateDirectories: true
			)
			let sourceForBackup: URL? = fm.fileExists(atPath: Self.binaryStoredFileURL.path)
				? Self.binaryStoredFileURL
				: (fm.fileExists(atPath: Self.storedFileURL.path) ? Self.storedFileURL : nil)
			if let sourceForBackup {
				let tempBackup = Self.backupFileURL.appendingPathExtension("tmp")
				try? fm.removeItem(at: tempBackup)
				try? fm.copyItem(at: sourceForBackup, to: tempBackup)
				if fm.fileExists(atPath: tempBackup.path) {
					try? fm.removeItem(at: Self.backupFileURL)
					try? fm.moveItem(at: tempBackup, to: Self.backupFileURL)
				}
			} else if let legacyData = Self.legacyStoredDefaultsData() {
				try? legacyData.write(to: Self.backupFileURL, options: .atomic)
			}
			let encoded = try Self.encodeCollectionForDisk(collection)
			if encoded.isBinaryPlist {
				try encoded.data.write(to: Self.binaryStoredFileURL, options: .atomic)
				try? fm.removeItem(at: Self.storedFileURL)
			} else {
				try encoded.data.write(to: Self.storedFileURL, options: .atomic)
				try? fm.removeItem(at: Self.binaryStoredFileURL)
			}
			UserDefaults.shared.removeObject(forKey: Self.legacyStoredDefaultsKey)
		}.value
	}
	
	private struct Storage {
		@UserDefault("AssetManager.languageOverride", defaults: .shared)
		var languageOverride: String?
		@UserDefault("AssetManager.schemaVersion", defaults: .shared)
		var schemaVersion = 0
		@UserDefault("AssetManager.installedAt", defaults: .shared)
		var installedAt: Date?
	}
}

public extension EnvironmentValues {
	var assetManager: AssetManager? {
		get { self[ManagerKey.self] }
		set { self[ManagerKey.self] = newValue }
	}
	
	var assets: AssetCollection? {
		get {
			if let explicit = self[Key.self] { return explicit }
			if RuntimeEnvironment.isWidgetExtension {
				return AssetManager.cachedWidgetAssets
			}
			#if DEBUG
			if isInSwiftUIPreview {
				return MainActor.assumeIsolated { AssetManager.forPreviews.assets }
			}
			#endif
			return nil
		}
		set { self[Key.self] = newValue }
	}
	
	private enum ManagerKey: EnvironmentKey {
		static let defaultValue: AssetManager? = nil
	}
	
	private enum Key: EnvironmentKey {
		static let defaultValue: AssetCollection? = nil
	}
}
