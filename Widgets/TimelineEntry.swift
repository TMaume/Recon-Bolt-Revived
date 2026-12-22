import SwiftUI
import WidgetKit
import ValorantAPI
import HandyOperators
import ReconBoltWidgetCore

protocol TimelineEntryView: View {
	associatedtype Value: FetchedTimelineValue
	associatedtype Intent: FetchingIntent
	associatedtype ValueView: View
	
	typealias Entry = FetchedTimelineEntry<Value, Intent>
	
	var entry: Entry { get }
	
	@ViewBuilder
	func contents(for value: Value) -> ValueView
	
	func ambientColor(for value: Value) -> Color?
}

extension TimelineEntryView {
	var configuration: Intent { entry.configuration }
	var widgetAccent: Color { AppSettings.resolvedWidgetAccentColor() }
	
	func ambientColor(for value: Value) -> Color? { nil }
	
	var body: some View {
		let accent = AppSettings.resolvedWidgetAccentColor()
		let resolvedAmbient: Color? = {
			if case .success(let info) = entry.info {
				return ambientColor(for: info)
			}
			return nil
		}()
		
		return Group {
			switch entry.info {
			case .success(let info):
				contents(for: info)
			case .failure(let error):
				if error is FakeError {
					WidgetEmptyStateView(
						icon: "bolt.fill",
						headerTitle: "Recon Bolt",
						title: "Loading Widget…",
						subtitle: "Open the app or refresh to sync your data."
					)
				} else {
					WidgetErrorStateView(
						message: error.localizedDescription,
						nextRefresh: entry.nextRefresh()
					)
				}
			}
		}
		.environment(\.widgetAccentColor, accent)
		.environment(\.assets, entry.assets)
		.environment(\.configs, entry.configs)
		.environment(\.location, entry.location)
		.tint(accent)
		.modifier(TimelineEntryBackgroundModifier(accent: accent, ambient: resolvedAmbient))
		.modifier(WidgetLinkResolver(link: entry.link))
	}
}

private struct TimelineEntryBackgroundModifier: ViewModifier {
	let accent: Color
	let ambient: Color?
	
	@Environment(\.widgetFamily) private var widgetFamily
	
	private var isAccessoryFamily: Bool {
		switch widgetFamily {
		case .accessoryCircular, .accessoryRectangular, .accessoryInline:
			return true
		default:
			return false
		}
	}
	
	func body(content: Content) -> some View {
		content.reconWidgetBackground {
			if isAccessoryFamily {
				Color.clear
			} else {
				WidgetCanvasBackground(ambientColor: ambient)
					.environment(\.widgetAccentColor, accent)
			}
		}
	}
}

extension View {
	func reloadingOnTap(_ kind: WidgetKind) -> some View {
		environment(\.reloadKind, kind)
	}
}

private struct WidgetLinkResolver: ViewModifier {
	let link: WidgetLink
	
	@Environment(\.reloadKind) private var reloadKind
	
	func body(content: Content) -> some View {
		let resolved = link <- {
			$0.timelinesToReload = reloadKind
		}
		content
			.widgetURL(resolved.makeURL())
	}
}

private extension EnvironmentValues {
	var reloadKind: WidgetKind? {
		get { self[ReloadKindKey.self] }
		set { self[ReloadKindKey.self] = newValue }
	}
	
	private struct ReloadKindKey: EnvironmentKey {
		static let defaultValue: WidgetKind? = nil
	}
}

struct FetchedTimelineEntry<Value: FetchedTimelineValue, Intent: FetchingIntent>: TimelineEntry {
	var date: Date
	var info: Result<Value, Error>
	let location: Location? // let: no default nil
	var assets: AssetCollection? = nil
	var configs: [Location: GameConfig]? = nil
	var configuration: Intent
	var link: WidgetLink
	
	static func mocked(value: Value, configuration: Intent = .init()) -> Self {
		mocked(info: .success(value), configuration: configuration)
	}
	
	static func mocked(error: Error, configuration: Intent = .init()) -> Self {
		mocked(info: .failure(error), configuration: configuration)
	}
		
	static func mocked(info: Result<Value, Error>, configuration: Intent = .init()) -> Self {
		.init(
			date: .now,
			info: info,
			location: .europe,
			configuration: configuration,
			link: .init()
		)
	}
	
	func nextRefresh() -> Date {
		do {
			return try info.get().nextRefresh
		} catch APIError.rateLimited(let retryAfter) {
			return .init(timeIntervalSinceNow: max(Double(30), Double(retryAfter ?? 60)))
		} catch APIError.sessionResumptionFailure(let error) where error is URLError {
			return .init(timeIntervalSinceNow: 120) // can't fallthrough in catch
		} catch is URLError {
			return .init(timeIntervalSinceNow: 120) // likely connection failure; retry when connection is likely to be back
		} catch is APIError {
			return .init(timeIntervalSinceNow: 3600)
		} catch {
			return .init(timeIntervalSinceNow: 300) // decent default timeout
		}
	}
}

protocol FetchedTimelineValue {
	var nextRefresh: Date { get }
}
