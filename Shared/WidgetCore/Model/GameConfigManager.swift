import SwiftUI
import ValorantAPI
import UserDefault

@MainActor
public final class GameConfigManager: ObservableObject {
	@Published
	// got intractable errors when trying to compose these naively
	private var _stored = UserDefault(wrappedValue: StoredConfigs(), "GameConfigManager.stored", defaults: .shared)
	
	private var stored: StoredConfigs {
		get { _stored.wrappedValue }
		set { _stored.wrappedValue = newValue }
	}
	
	private var inProgress: Set<Location> = []
	private let updateInterval: TimeInterval = 24 * 3600
	
	public init() {}
	
	public func config(for location: Location) -> GameConfig? {
		stored.configs[location]?.config
	}
	
	public func configs() -> [Location: GameConfig] {
		stored.configs.mapValues(\.config)
	}
	
	public func autoUpdate(for location: Location, using client: ValorantClient) async {
		if let entry = stored.configs[location], -entry.lastUpdate.timeIntervalSinceNow < updateInterval { return }
		guard inProgress.insert(location).inserted else { return }
		defer { inProgress.remove(location) }
		do {
			let config = try await client.getGameConfig()
			stored.configs[location] = .init(lastUpdate: .now, config: config)
		} catch {
			AppLogger.network.error("error updating game config for \(String(describing: location), privacy: .private): \(String(describing: error), privacy: .private)")
		}
	}
	
	private struct StoredConfigs: Codable, DefaultsValueConvertible {
		var configs: [Location: Entry] = [:]
		
		struct Entry: Codable {
			var lastUpdate: Date
			var config: GameConfig
		}
	}
}

public extension EnvironmentValues {
	var location: Location? {
		get { self[LocationKey.self] ?? (isInSwiftUIPreview ? .europe : nil) }
		set { self[LocationKey.self] = newValue }
	}
	
	private enum LocationKey: EnvironmentKey {
		static let defaultValue: Location? = nil
	}
	
	var seasons: SeasonCollection.Accessor? {
		config.flatMap { assets?.seasons.with($0) }
	}
	
	var config: GameConfig? {
		guard let location else { return nil }
		return configs?[location]
	}
	
	var configs: [Location: GameConfig]? {
		get {
			if let explicit = self[ConfigsKey.self] { return explicit }
			if RuntimeEnvironment.isWidgetExtension {
				return MainActor.assumeIsolated { GameConfigManager().configs() }
			}
			return nil
		}
		set { self[ConfigsKey.self] = newValue }
	}
	
	private enum ConfigsKey: EnvironmentKey {
		static let defaultValue: [Location: GameConfig]? = nil
	}
}
