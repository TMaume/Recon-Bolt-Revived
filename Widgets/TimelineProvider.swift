import WidgetKit
import Intents
import ValorantAPI
import HandyOperators
import ReconBoltCore

protocol AsyncIntentTimelineProvider: IntentTimelineProvider {
	func getSnapshot(for configuration: Intent, in context: Context) async -> Entry
	func getTimeline(for configuration: Intent, in context: Context) async -> Timeline<Entry>
}

extension AsyncIntentTimelineProvider {
	func getSnapshot(
		for configuration: Intent,
		in context: Context,
		completion: @escaping (Entry) -> Void
	) {
		Task {
			completion(await getSnapshot(for: configuration, in: context))
		}
	}
	
	func getTimeline(
		for configuration: Intent,
		in context: Context,
		completion: @escaping (Timeline<Entry>) -> Void
	) {
		Task {
			completion(await getTimeline(for: configuration, in: context))
		}
	}
}

protocol FetchingIntentTimelineProvider: AsyncIntentTimelineProvider
where Entry == FetchedTimelineEntry<Value, Intent>, Intent: FetchingIntent {
	associatedtype Value: FetchedTimelineValue
	
	typealias FetchingContext = FetchContext<Intent>
	
	func fetchValue(in context: inout FetchingContext) async throws -> Value
	func preloadImages(for value: Value, in context: FetchingContext) async
	func fallbackValue(in context: inout FetchingContext, error: Error) async -> Value?
}

extension FetchingIntentTimelineProvider {
	func preloadImages(for value: Value, in context: FetchingContext) async {}
	func fallbackValue(in context: inout FetchingContext, error: Error) async -> Value? { nil }
	
	func placeholder(in context: Context) -> Entry {
		.mocked(error: FakeError.blankPreview)
	}
	
	func getSnapshot(for configuration: Intent, in context: Context) async -> Entry {
		await getCurrentEntry(for: configuration, in: context)
	}
	
	func getTimeline(for configuration: Intent, in context: Context) async -> Timeline<Entry> {
		let entry = await getCurrentEntry(for: configuration, in: context)
		return Timeline(entries: [entry], policy: .after(entry.nextRefresh()))
	}
	
	func getCurrentEntry(for configuration: Intent, in timelineContext: Context) async -> Entry {
		var link = WidgetLink()
		var location: Location?
		var assetsSnapshot: AssetCollection?
		var configsSnapshot: [Location: GameConfig]?
		let result: Result<Value, Error>
		do {
			guard await Managers.store.ownsProVersion else {
				throw WidgetError.needProVersion
			}
			
			await Managers.assets.tryLoadAssets()
			
			let accountID = try configuration.accountID()
			link.account = accountID
			let account = try await Managers.accounts.getAccount(for: accountID)
			
			guard await !account.client.getSession().hasExpired else {
				throw APIError.sessionExpired(mfaRequired: true)
			}
			
			location = account.location
			if let version = await Managers.assets.assets?.version.riotClientVersion {
				account.setClientVersion(version)
			}
			
			let assets = try await Managers.assets.assets ??? FetchError.noAssets
			assetsSnapshot = assets
			let manager = await GameConfigManager()
			if await manager.config(for: account.location) == nil {
				await manager.autoUpdate(for: account.location, using: account.client)
			}
			configsSnapshot = await manager.configs()
			let config = try await manager.config(for: account.location)
			??? FetchError.noConfig(account.location)
			var context = FetchingContext(
				client: account.client,
				configuration: configuration,
				context: timelineContext,
				assets: assets,
				seasons: assets.seasons.with(config),
				link: link
			)
			do {
				let value = try await fetchValue(in: &context)
				await preloadImages(for: value, in: context)
				link = context.link
				result = .success(value)
			} catch {
				if !Self.isAuthError(error),
				   let cached = await fallbackValue(in: &context, error: error) {
					await preloadImages(for: cached, in: context)
					link = context.link
					result = .success(cached)
				} else {
					throw error
				}
			}
		} catch {
			AppLogger.widgets.error("timeline load failed: \(String(describing: error), privacy: .private)")
			result = .failure(error)
		}
		
		return .init(
			date: .now,
			info: result,
			location: location,
			assets: assetsSnapshot,
			configs: configsSnapshot,
			configuration: configuration,
			link: link
		)
	}
	
	private static func isAuthError(_ error: Error) -> Bool {
		if case APIError.sessionExpired = error { return true }
		return false
	}
}

enum FakeError: Error, LocalizedError {
	case blankPreview
	
	var errorDescription: String? { "" }
}

enum WidgetError: Error, LocalizedError {
	case needProVersion
	
	var errorDescription: String? {
		switch self {
		case .needProVersion:
			return String(localized: "Widgets require Recon Bolt Pro!", table: "Errors")
		}
	}
}

enum FetchError: Error, LocalizedError {
	case noAssets
	case noConfig(Location)
	
	var errorDescription: String? {
		switch self {
		case .noAssets:
			return String(localized: "Missing Assets!", table: "Errors")
		case .noConfig(let location):
			return String(localized: "Missing game configuration data for \(location.name) region!", table: "Errors")
		}
	}
}

struct FetchContext<Intent: INIntent> {
	let client: ValorantClient
	let configuration: Intent
	let context: TimelineProviderContext
	let assets: AssetCollection
	let seasons: SeasonCollection.Accessor
	var link: WidgetLink
}
