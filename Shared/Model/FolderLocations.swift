import Foundation
import HandyOperators

public enum FolderLocations {
	private static let fileManager = FileManager.default
	
	private static func resolvedDirectory(
		_ directory: FileManager.SearchPathDirectory,
		component: String
	) -> URL {
		let baseURL = (try? fileManager.url(
			for: directory,
			in: .userDomainMask,
			appropriateFor: nil,
			create: true
		)) ?? fileManager.urls(for: directory, in: .userDomainMask).first ?? fileManager.temporaryDirectory
		return baseURL.appendingPathComponent(component, isDirectory: true)
	}
	
	private static let oldLocalData = resolvedDirectory(.cachesDirectory, component: "local")
	
	private static let appSupportLocalData = resolvedDirectory(.applicationSupportDirectory, component: "local")
	
	private static let newLocalData: URL = {
		if let groupURL = SharedAppGroup.containerURL {
			return groupURL.appendingPathComponent("Library/Application Support/local", isDirectory: true)
		}
		return appSupportLocalData
	}()
	<- { newFolder in
		guard !RuntimeEnvironment.isWidgetExtension else { return }
		migrateDirectoryIfNeeded(from: oldLocalData, to: newFolder)
		if newFolder.standardizedFileURL != appSupportLocalData.standardizedFileURL {
			migrateDirectoryIfNeeded(from: appSupportLocalData, to: newFolder)
		}
	}
	
	private static func migrateDirectoryIfNeeded(from source: URL, to destination: URL) {
		guard source.standardizedFileURL != destination.standardizedFileURL,
			  fileManager.fileExists(atPath: source.path) else { return }
		do {
			if !fileManager.fileExists(atPath: destination.path) {
				try fileManager.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
				try fileManager.moveItem(at: source, to: destination)
			} else {
				try copyMissingContents(from: source, to: destination)
			}
		} catch {
			AppLogger.storage.error("could not migrate from \(source.path, privacy: .private) to \(destination.path, privacy: .private): \(String(describing: error), privacy: .private)")
		}
	}
	
	private static func copyMissingContents(from source: URL, to destination: URL) throws {
		let items = try fileManager.contentsOfDirectory(at: source, includingPropertiesForKeys: [.isDirectoryKey])
		for item in items {
			let target = destination.appendingPathComponent(item.lastPathComponent, isDirectory: false)
			let isDir = (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
			if isDir {
				if !fileManager.fileExists(atPath: target.path) {
					try fileManager.copyItem(at: item, to: target)
				} else {
					try copyMissingContents(from: item, to: target)
				}
			} else if !fileManager.fileExists(atPath: target.path) {
				try fileManager.copyItem(at: item, to: target)
			}
		}
	}
	
	public static let localData = isInSwiftUIPreview
	? (Bundle.main.resourceURL ?? fileManager.temporaryDirectory).appendingPathComponent("Local", isDirectory: true)
	: newLocalData
}
