import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

/// Visual accent palette for a modular GitHub release share card.
enum ReleaseCardAccent: String, CaseIterable, Equatable, Hashable {
	case crimson
	case emerald
	case cyan
	case amber
	case violet
	
	var primary: Color {
		switch self {
		case .crimson:
			return Color(red: Double(0.94), green: Double(0.25), blue: Double(0.36))
		case .emerald:
			return Color(red: Double(0.14), green: Double(0.83), blue: Double(0.52))
		case .cyan:
			return Color(red: Double(0.18), green: Double(0.77), blue: Double(0.86))
		case .amber:
			return Color(red: Double(0.96), green: Double(0.74), blue: Double(0.22))
		case .violet:
			return Color(red: Double(0.61), green: Double(0.42), blue: Double(1.0))
		}
	}
	
	var secondary: Color {
		switch self {
		case .crimson:
			return Color(red: Double(0.76), green: Double(0.10), blue: Double(0.24))
		case .emerald:
			return Color(red: Double(0.08), green: Double(0.58), blue: Double(0.42))
		case .cyan:
			return Color(red: Double(0.10), green: Double(0.52), blue: Double(0.76))
		case .amber:
			return Color(red: Double(0.82), green: Double(0.46), blue: Double(0.10))
		case .violet:
			return Color(red: Double(0.42), green: Double(0.24), blue: Double(0.86))
		}
	}
	
	var glow: Color {
		switch self {
		case .crimson:
			return Color(red: Double(0.60), green: Double(0.10), blue: Double(0.20))
		case .emerald:
			return Color(red: Double(0.08), green: Double(0.46), blue: Double(0.30))
		case .cyan:
			return Color(red: Double(0.08), green: Double(0.42), blue: Double(0.54))
		case .amber:
			return Color(red: Double(0.56), green: Double(0.34), blue: Double(0.08))
		case .violet:
			return Color(red: Double(0.36), green: Double(0.18), blue: Double(0.62))
		}
	}
}

/// Semantic tone for metrics, benchmark deltas, pills, and callouts inside a release card.
enum ReleaseMetricTone: Equatable, Hashable {
	case neutral
	case positive
	case accent
	case warning
	case info
	
	func color(for accent: ReleaseCardAccent) -> Color {
		switch self {
		case .neutral:
			return .white
		case .positive:
			return Color(red: Double(0.24), green: Double(0.85), blue: Double(0.50))
		case .accent:
			return accent.primary
		case .warning:
			return Color(red: Double(0.96), green: Double(0.75), blue: Double(0.28))
		case .info:
			return Color(red: Double(0.30), green: Double(0.78), blue: Double(0.96))
		}
	}
}

/// Compact inline category badge for release highlight rows.
enum ReleaseChangeBadge: String, Equatable, Hashable {
	case new
	case ui
	case perf
	case fix
	case api
	case improved
	
	var label: String {
		switch self {
		case .new: return "NEW"
		case .ui: return "UI"
		case .perf: return "PERF"
		case .fix: return "FIX"
		case .api: return "API"
		case .improved: return "UPD"
		}
	}
	
	var color: Color {
		switch self {
		case .new:
			return Color(red: Double(0.24), green: Double(0.85), blue: Double(0.50))
		case .ui:
			return Color(red: Double(0.94), green: Double(0.25), blue: Double(0.36))
		case .perf:
			return Color(red: Double(0.30), green: Double(0.78), blue: Double(0.96))
		case .fix:
			return Color(red: Double(0.96), green: Double(0.75), blue: Double(0.28))
		case .api:
			return Color(red: Double(0.68), green: Double(0.52), blue: Double(1.0))
		case .improved:
			return Color(red: Double(0.36), green: Double(0.72), blue: Double(0.98))
		}
	}
}

/// Synchronous or pre-resolvable visual source rendered inside release card image modules.
enum ReleaseImageSource: Hashable, Equatable {
	case bundledAsset(String)
	case valorantMap(MapID)
	case valorantAgent(Agent.ID)
	case valorantWeapon(Weapon.ID)
	case valorantRankIcon
	
	var cacheKey: String {
		switch self {
		case .bundledAsset(let name):
			return "bundled:\(name)"
		case .valorantMap(let id):
			return "map:\(id.rawValue)"
		case .valorantAgent(let id):
			return "agent:\(id)"
		case .valorantWeapon(let id):
			return "weapon:\(id)"
		case .valorantRankIcon:
			return "rank:radiant"
		}
	}
	
	func resolveAsset(
		assets: AssetCollection?,
		seasons: SeasonCollection.Accessor?
	) -> (asset: AssetImage, bucket: ImageBucket)? {
		switch self {
		case .bundledAsset:
			return nil
		case .valorantMap(let id):
			guard let splash = assets?.maps[id]?.splash else { return nil }
			return (splash, .banner)
		case .valorantAgent(let id):
			guard let icon = assets?.agents[id]?.displayIcon else { return nil }
			return (icon, .icon)
		case .valorantWeapon(let id):
			guard let icon = assets?.weapons[id]?.displayIcon else { return nil }
			return (icon, .banner)
		case .valorantRankIcon:
			let tier = Self.resolveRadiantTier(assets: assets, seasons: seasons)
			guard let icon = tier?.icon else { return nil }
			return (icon, .icon)
		}
	}
	
	private static func resolveRadiantTier(
		assets: AssetCollection?,
		seasons: SeasonCollection.Accessor?
	) -> CompetitiveTier? {
		let pickBest: ([CompetitiveTier]) -> CompetitiveTier? = { tiers in
			let withIcon = tiers.filter { $0.icon != nil }
			if let radiant = withIcon.first(where: { $0.divisionID == .radiant }) {
				return radiant
			}
			return withIcon.max(by: { $0.number < $1.number })
		}
		
		if let currentTiers = seasons?.currentTiers()?.tiers.values {
			if let found = pickBest(Array(currentTiers)) {
				return found
			}
		}
		if let allCollections = assets?.seasons.competitiveTiers.values {
			let flattened = allCollections.flatMap(\.tiers.values)
			return pickBest(flattened)
		}
		return nil
	}
}

/// A reusable, toggleable content block rendered inside the shared GitHub release card template.
struct ReleaseCardModule: Identifiable, Equatable, Hashable {
	let id: String
	let title: String?
	let icon: String
	let controlLabel: String
	let kind: Kind
	
	struct MetricItem: Identifiable, Equatable, Hashable {
		let id: String
		let value: String
		let label: String
		var delta: String? = nil
		var tone: ReleaseMetricTone = .neutral
	}
	
	struct BenchmarkRow: Identifiable, Equatable, Hashable {
		let id: String
		let label: String
		let before: String
		let after: String
		let improvement: String
		let progress: Double
		var tone: ReleaseMetricTone = .positive
	}
	
	struct HighlightItem: Identifiable, Equatable, Hashable {
		let id: String
		let badge: ReleaseChangeBadge
		let icon: String
		let title: String
		var detail: String? = nil
	}
	
	struct PillItem: Identifiable, Equatable, Hashable {
		let id: String
		let text: String
		var icon: String? = nil
		var tone: ReleaseMetricTone = .neutral
	}
	
	struct Callout: Equatable, Hashable {
		let eyebrow: String
		var badge: String? = nil
		let headline: String
		let body: String
		var tone: ReleaseMetricTone = .accent
	}
	
	enum ShowcaseLayout: Equatable, Hashable {
		case heroBanner
		case sideBySide
		case iconStrip
		case galleryGrid
	}
	
	enum ImageFitMode: Equatable, Hashable {
		case fill
		case fit
	}
	
	struct ImageItem: Identifiable, Equatable, Hashable {
		let id: String
		let source: ReleaseImageSource
		var caption: String? = nil
		var fitMode: ImageFitMode = .fill
	}
	
	struct ImageShowcase: Equatable, Hashable {
		let layout: ShowcaseLayout
		let items: [ImageItem]
	}
	
	enum Kind: Equatable, Hashable {
		case metrics([MetricItem])
		case beforeAfter([BenchmarkRow])
		case highlights([HighlightItem])
		case fixes([String])
		case imageShowcase(ImageShowcase)
		case pills([PillItem])
		case callout(Callout)
	}
}

/// Output aspect ratio and canvas dimensions for exporting release cards.
enum ReleaseCardFormat: String, CaseIterable, Identifiable, Equatable, Hashable {
	case card
	case instagramStory
	
	var id: String { rawValue }
	
	var displayTitle: String {
		switch self {
		case .card:
			return String(localized: "Card")
		case .instagramStory:
			return String(localized: "IG Story 9:16")
		}
	}
	
	var icon: String {
		switch self {
		case .card:
			return "rectangle.portrait"
		case .instagramStory:
			return "iphone"
		}
	}
	
	var canvasWidth: CGFloat {
		switch self {
		case .card:
			return 370
		case .instagramStory:
			return 360
		}
	}
	
	var fixedCanvasHeight: CGFloat? {
		switch self {
		case .card:
			return nil
		case .instagramStory:
			return 640
		}
	}
	
	var exportScale: CGFloat {
		3.0
	}
	
	var shareButtonTitle: LocalizedStringKey {
		switch self {
		case .card:
			return "Share Release Card"
		case .instagramStory:
			return "Share IG Story (9:16)"
		}
	}
	
	var formatBadgeText: String {
		switch self {
		case .card:
			return String(localized: "Adaptive Card · 1110 px wide")
		case .instagramStory:
			return String(localized: "Instagram Story · 1080 × 1920 px (9:16)")
		}
	}
	
	var storyTopSafeInset: CGFloat { 76 }
	var storyBottomSafeInset: CGFloat { 80 }
	var storyHorizontalSafeInset: CGFloat { 10 }
}

/// Complete declarative definition for a shareable GitHub release card.
struct AppReleaseCard: Identifiable, Equatable, Hashable {
	let id: String
	let versionTag: String
	let releaseTitle: String
	let tagline: String
	let dateLabel: String
	var platformLabel: String = "iOS 16+"
	var channelLabel: String = "GITHUB RELEASE"
	let accent: ReleaseCardAccent
	let valorantTags: [String]
	var repoSlug: String = "TMaume/Recon-Bolt-Revived"
	var defaultAppIconAsset: String = "app icons/AppIconTacticalHeatmap"
	let modules: [ReleaseCardModule]
	
	var releaseURL: URL {
		URL(string: "https://github.com/\(repoSlug)/releases/tag/\(versionTag)")
			?? URL(string: "https://github.com/\(repoSlug)/releases")!
	}
}

/// Catalog of modular release cards.
///
/// Follow the repository's `AGENTS.md` release-card rules when adding a new version
/// (release-specific items only, ≤98-char 2-line tagline, `Stats` instead of `Telemetry`,
/// `Notifications` instead of `Alerts`).
///
/// To publish a future release (for example `v2.5`), prepend a new `AppReleaseCard` entry
/// at the top of `releases` mixing any combination of `ReleaseCardModule.Kind` blocks:
/// ```swift
/// AppReleaseCard(
///     id: "v2.5",
///     versionTag: "v2.5",
///     releaseTitle: "My Next Update",
///     tagline: "Short summary of what shipped.",
///     dateLabel: "JAN 2027",
///     accent: .cyan,
///     valorantTags: ["Live Match", "Store", "Stats"],
///     modules: [
///         .init(id: "perf", title: "BENCHMARKS", icon: "gauge.with.dots.needle.67percent", controlLabel: "Optimization Stats", kind: .beforeAfter([...])),
///         .init(id: "visuals", title: "NEW SCREENS", icon: "photo.stack", controlLabel: "Visual Showcase", kind: .imageShowcase(...)),
///         .init(id: "fixes", title: "BUG FIXES", icon: "checkmark.seal.fill", controlLabel: "Fixes", kind: .fixes([...])),
///     ]
/// )
/// ```
enum AppReleaseCatalog {
	static let releases: [AppReleaseCard] = [
		AppReleaseCard(
			id: "v2.7.1",
			versionTag: "v2.7.1",
			releaseTitle: "Speed, Auto Scout & UI Polish",
			tagline: "Faster cold start, Auto Scout, Name History, App Icon Studio V2 & smoother Stats & Leaderboard.",
			dateLabel: "DEC 2026",
			accent: .crimson,
			valorantTags: ["Cold Start", "Auto Scout", "Name History", "Stats Perf"],
			defaultAppIconAsset: "app icons/AppIconReveal",
			modules: [
				ReleaseCardModule(
					id: "v2.7.1-overview",
					title: "RELEASE OVERVIEW",
					icon: "bolt.fill",
					controlLabel: String(localized: "Release Overview Stats"),
					kind: .metrics([
						.init(id: "startup", value: "Instant", label: "COLD START", tone: .positive),
						.init(id: "scout", value: "Auto Scout", label: "LIVE MATCHES", tone: .info),
						.init(id: "icons", value: "Studio V2", label: "APP ICONS", tone: .warning),
					])
				),
				ReleaseCardModule(
					id: "v2.7.1-highlights",
					title: "WHAT'S NEW",
					icon: "sparkles",
					controlLabel: String(localized: "What's New Highlights"),
					kind: .highlights([
						.init(
							id: "cold-start",
							badge: .perf,
							icon: "gauge.with.dots.needle.67percent",
							title: "Faster Cold Start & Loading",
							detail: "Instant cached tabs, tailored screen skeletons & smoother crossfade transitions"
						),
						.init(
							id: "auto-scout",
							badge: .new,
							icon: "radar",
							title: "Auto Scout & Name History",
							detail: "Opt-in Live Match auto scouting & multi-account friend/party name tracking"
						),
						.init(
							id: "stats-lb",
							badge: .perf,
							icon: "chart.bar.xaxis",
							title: "Smooth Stats & Radiant Podium",
							detail: "Eliminated scroll lag in Stats & Leaderboard with automatic pagination"
						),
						.init(
							id: "ui-polish",
							badge: .ui,
							icon: "slider.horizontal.3",
							title: "UI Overhaul & Media Polish",
							detail: "Zoom & pan lightbox, Party Code & Queue controls, requests up top & compact Notifications"
						),
						.init(
							id: "fixes-icons",
							badge: .fix,
							icon: "app.badge.fill",
							title: "App Icon Studio V2 & Fixes",
							detail: "Redesigned icon studio, live accent color fix, API optimizations & delete confirmations"
						),
					])
				),
				ReleaseCardModule(
					id: "v2.7.1-extras",
					title: "ALSO INCLUDED",
					icon: "checkmark.seal.fill",
					controlLabel: String(localized: "Extra Improvements"),
					kind: .pills([
						.init(id: "synced-econ", text: "Synced Economy", tone: .info),
						.init(id: "skin-zoom", text: "Skin Zoom", tone: .accent),
						.init(id: "secret-icons", text: "New Secret Icons", tone: .warning),
						.init(id: "cloud-guard", text: "Crosshair Guard", tone: .positive),
					])
				),
			]
		),
		AppReleaseCard(
			id: "v2.7",
			versionTag: "v2.7",
			releaseTitle: "Head-to-Head, Warmup & 10× Smaller",
			tagline: "Head-to-Head, Warmup Routine, full FR & ES, 10× smaller IPAs, new icons & major speed upgrades.",
			dateLabel: "DEC 2026",
			accent: .crimson,
			valorantTags: ["Head-to-Head", "Warmup", "FR & ES", "10× Smaller"],
			defaultAppIconAsset: "app icons/AppIconReveal",
			modules: [
				ReleaseCardModule(
					id: "v2.7-overview",
					title: "RELEASE OVERVIEW",
					icon: "sparkles",
					controlLabel: String(localized: "Release Overview Stats"),
					kind: .metrics([
						.init(id: "ipa", value: "10× Smaller", label: "IPA SIZE", tone: .positive),
						.init(id: "l10n", value: "EN · FR · ES", label: "FULL PARITY", tone: .info),
						.init(id: "icons", value: "Rank + New", label: "APP ICONS", tone: .warning),
					])
				),
				ReleaseCardModule(
					id: "v2.7-icons",
					title: "NEW APP ICONS",
					icon: "app.badge.fill",
					controlLabel: String(localized: "Featured App Icons"),
					kind: .imageShowcase(
						.init(
							layout: .iconStrip,
							items: [
								.init(id: "reveal", source: .bundledAsset("app icons/AppIconReveal"), caption: "Reveal (Default)", fitMode: .fit),
								.init(id: "damascus", source: .bundledAsset("app icons/AppIconDamascus"), caption: "Damascus", fitMode: .fit),
							]
						)
					)
				),
				ReleaseCardModule(
					id: "v2.7-highlights",
					title: "WHAT'S NEW",
					icon: "bolt.fill",
					controlLabel: String(localized: "What's New Highlights"),
					kind: .highlights([
						.init(
							id: "h2h-warmup",
							badge: .new,
							icon: "person.2.wave.2.fill",
							title: "Head-to-Head & Warmup Routine",
							detail: "Compare any opponent with match counts & track pre-game warmup impact"
						),
						.init(
							id: "l10n-fr-es",
							badge: .new,
							icon: "globe",
							title: "Full French & Spanish Support",
							detail: "Complete FR, ES & ES-419 translations with official Valorant terms"
						),
						.init(
							id: "size-perf",
							badge: .perf,
							icon: "arrow.down.circle.fill",
							title: "10× Smaller & Much Faster",
							detail: "Slashed download size, faster cold start & smoother 120 Hz scrolling"
						),
						.init(
							id: "icons-v27",
							badge: .ui,
							icon: "app.badge.fill",
							title: "Reveal, Damascus & Rank Icons",
							detail: "New Reveal default, Damascus, peak Rank icons & secret unlocks"
						),
						.init(
							id: "stability-v27",
							badge: .fix,
							icon: "checkmark.shield.fill",
							title: "Stability, Login & Notifications",
							detail: "Light & Dark polish, text scaling, widget memory fix & safer notifications"
						),
					])
				),
			]
		),
		AppReleaseCard(
			id: "v2.6.1",
			versionTag: "v2.6.1",
			releaseTitle: "Hub Overhaul, Pregame & Stability",
			tagline: "Pregame enemies, Night Market radar, Hub redesign, sharper agent gradients & smoother loading.",
			dateLabel: "DEC 2026",
			accent: .cyan,
			valorantTags: ["Hub UI", "Live Match", "Store Radar", "Stability"],
			defaultAppIconAsset: "app icons/AppIconTacticalHeatmap",
			modules: [
				ReleaseCardModule(
					id: "v2.6.1-overview",
					title: "RELEASE OVERVIEW",
					icon: "sparkles",
					controlLabel: String(localized: "Release Overview Stats"),
					kind: .metrics([
						.init(id: "l10n", value: "FR + EN", label: "FULL PARITY", tone: .positive),
						.init(id: "hub", value: "Rebuilt", label: "HUB LAYOUT", tone: .warning),
						.init(id: "perf", value: "Smoother", label: "LOADING UI", tone: .info),
					])
				),
				ReleaseCardModule(
					id: "v2.6.1-highlights",
					title: "WHAT'S NEW",
					icon: "bolt.fill",
					controlLabel: String(localized: "What's New Highlights"),
					kind: .highlights([
						.init(
							id: "pregame-enemies",
							badge: .new,
							icon: "person.2.fill",
							title: "Pregame Enemies & Incognito",
							detail: "See enemy loadouts in Agent Select with incognito badges for hidden names"
						),
						.init(
							id: "hub-overhaul",
							badge: .ui,
							icon: "square.grid.2x2.fill",
							title: "Hub Redesign & Richer Gradients",
							detail: "Cleaner Hub sections, sharper colors, and smoother agent gradients"
						),
						.init(
							id: "skeletons-perf",
							badge: .perf,
							icon: "gauge.with.dots.needle.67percent",
							title: "Faster Loading & Search",
							detail: "Smooth loading placeholders, faster search filtering & quicker widget updates"
						),
						.init(
							id: "radar-fixes",
							badge: .fix,
							icon: "checkmark.shield.fill",
							title: "Night Market Radar & Account Sync",
							detail: "Night Market offers in Multi-Account Radar & isolated account-switch reloads"
						),
						.init(
							id: "hardening-l10n",
							badge: .fix,
							icon: "lock.shield.fill",
							title: "Stability, Widgets & Translations",
							detail: "Safer error handling, fixed Squad Synergy names & full FR/EN translation parity"
						),
					])
				),
				ReleaseCardModule(
					id: "v2.6.1-extras",
					title: "ALSO INCLUDED",
					icon: "checkmark.seal.fill",
					controlLabel: String(localized: "Extra Improvements"),
					kind: .pills([
						.init(id: "website", text: "Official Website", tone: .accent),
						.init(id: "star-btn", text: "Star & Site Links", tone: .info),
						.init(id: "kingdom-fix", text: "Store Footer Fix", tone: .positive),
						.init(id: "tests", text: "Stability Boost", tone: .warning),
					])
				),
			]
		),
		AppReleaseCard(
			id: "v2.6",
			versionTag: "v2.6",
			releaseTitle: "Act Wrapped, Heatmaps & Desk Mode",
			tagline: "9-chapter Act Wrapped, interactive Line-Ups & Heatmaps, Landscape Desk Mode & instant Stats.",
			dateLabel: "DEC 2026",
			accent: .amber,
			valorantTags: ["Act Wrapped", "Heat Maps", "Line-Ups", "Desk Mode"],
			defaultAppIconAsset: "app icons/AppIconTacticalHeatmap",
			modules: [
				ReleaseCardModule(
					id: "v2.6-overview",
					title: "RELEASE OVERVIEW",
					icon: "sparkles",
					controlLabel: String(localized: "Release Overview Stats"),
					kind: .metrics([
						.init(id: "wrapped", value: "9 Slides", label: "ACT WRAPPED", tone: .warning),
						.init(id: "heatmaps", value: "Per-Map", label: "HEAT MAPS", tone: .positive),
						.init(id: "desk", value: "2nd Screen", label: "DESK MODE", tone: .info),
					])
				),
				ReleaseCardModule(
					id: "v2.6-highlights",
					title: "WHAT'S NEW",
					icon: "bolt.fill",
					controlLabel: String(localized: "What's New Highlights"),
					kind: .highlights([
						.init(
							id: "act-wrapped",
							badge: .new,
							icon: "sparkles.rectangle.stack.fill",
							title: "Act Wrapped Overhaul",
							detail: "9 chapters with chronotype, mechanics, quizzes, Hype/Roast tone & 9:16 cards"
						),
						.init(
							id: "lineups-map",
							badge: .new,
							icon: "map.fill",
							title: "Interactive Line-Ups Map",
							detail: "Zoomable tactical minimaps with dynamic spot clustering & direct video previews"
						),
						.init(
							id: "heatmaps",
							badge: .new,
							icon: "scope",
							title: "Kill & Death Heat Maps",
							detail: "Hotspot & cemetery callout zones per map inside Wrapped and the Stats tab"
						),
						.init(
							id: "desk-mode",
							badge: .ui,
							icon: "rectangle.landscape.rotate",
							title: "Landscape Desk Companion",
							detail: "2nd-screen live scoreboard, quick agent lock, team Scout & Awake lock"
						),
						.init(
							id: "stats-preload",
							badge: .perf,
							icon: "gauge.with.dots.needle.67percent",
							title: "Preloaded Stats & Tactical Icons",
							detail: "Instant Stats tab loading, Skirmish filtering & 3 new Tactical app icons"
						),
					])
				),
				ReleaseCardModule(
					id: "v2.6-extras",
					title: "ALSO INCLUDED",
					icon: "checkmark.seal.fill",
					controlLabel: String(localized: "Extra Improvements"),
					kind: .pills([
						.init(id: "merged-wrapped", text: "Multi-Account Wrapped", tone: .accent),
						.init(id: "recon-archive", text: "Recon Bolt Archive", tone: .info),
						.init(id: "tactical-icons", text: "3 Tactical Icons", tone: .positive),
						.init(id: "custom-cards", text: "4 Poster Themes", tone: .warning),
					])
				),
			]
		),
		AppReleaseCard(
			id: "v2.5.2",
			versionTag: "v2.5.2",
			releaseTitle: "Live Match, Collection & Crosshairs",
			tagline: "Dynamic Island live matches, 120fps Collection locker, Crosshair Compare & smart notifications.",
			dateLabel: "DEC 2026",
			accent: .emerald,
			valorantTags: ["Dynamic Island", "Collection", "Crosshairs", "Notifications"],
			defaultAppIconAsset: "app icons/AppIconBlueprintBlue",
			modules: [
				ReleaseCardModule(
					id: "v2.5.2-overview",
					title: "RELEASE OVERVIEW",
					icon: "sparkles",
					controlLabel: String(localized: "Release Overview Stats"),
					kind: .metrics([
						.init(id: "live", value: "Dynamic", label: "LIVE ISLAND", tone: .positive),
						.init(id: "locker", value: "Locker", label: "SKIN VALUE", tone: .accent),
						.init(id: "siri", value: "8 Actions", label: "SIRI & WIDGETS", tone: .info),
					])
				),
				ReleaseCardModule(
					id: "v2.5.2-highlights",
					title: "WHAT'S NEW",
					icon: "bolt.fill",
					controlLabel: String(localized: "What's New Highlights"),
					kind: .highlights([
						.init(
							id: "dynamic-island",
							badge: .new,
							icon: "platter.filled.top.iphone",
							title: "Dynamic Island & Live Match",
							detail: "Track queue, Agent Select timers, lock status & live score with 3 layout styles"
						),
						.init(
							id: "collection",
							badge: .new,
							icon: "square.stack.3d.up.fill",
							title: "Hub Collection & Store History",
							detail: "Browse owned skins with estimated VP value, Shop History stats & Wishlist total"
						),
						.init(
							id: "crosshairs",
							badge: .ui,
							icon: "square.split.2x1.fill",
							title: "Crosshair Comparator & Filters",
							detail: "Side-by-side & overlay compare, image export, trait filters & instant search"
						),
						.init(
							id: "notifications",
							badge: .improved,
							icon: "bell.badge.fill",
							title: "Smart Notifications & Widgets",
							detail: "Quiet Hours, Battle Pass & friend notifications, Lock Screen Shop reset & Siri"
						),
					])
				),
			]
		),
		AppReleaseCard(
			id: "v2.5.1",
			versionTag: "v2.5.1",
			releaseTitle: "Profile Studio & Share Cards",
			tagline: "Custom Profile Studio card builder, upgraded Share Cards, and Lock Screen widget fixes.",
			dateLabel: "DEC 2026",
			accent: .violet,
			valorantTags: ["Profile Studio", "Share Cards", "Widgets", "9:16 Stories"],
			defaultAppIconAsset: "app icons/AppIconBlueprintBlue",
			modules: [
				ReleaseCardModule(
					id: "v2.5.1-overview",
					title: "PROFILE STUDIO",
					icon: "person.text.rectangle.fill",
					controlLabel: String(localized: "Profile Studio Stats"),
					kind: .metrics([
						.init(id: "layouts", value: "5 Modes", label: "CARD LAYOUTS", tone: .accent),
						.init(id: "themes", value: "7 Styles", label: "BACKGROUNDS", tone: .info),
						.init(id: "slots", value: "Up to 16", label: "SAVED CARDS", tone: .positive),
					])
				),
				ReleaseCardModule(
					id: "v2.5.1-highlights",
					title: "WHAT'S NEW",
					icon: "sparkles",
					controlLabel: String(localized: "What's New Highlights"),
					kind: .highlights([
						.init(
							id: "studio",
							badge: .new,
							icon: "person.text.rectangle.fill",
							title: "Profile Studio Card Builder",
							detail: "5 layouts, 7 themes, custom badges, agent portraits, skins & 9:16 Story export"
						),
						.init(
							id: "share-cards",
							badge: .ui,
							icon: "square.and.arrow.up.fill",
							title: "Upgraded Loadout & Profile Share",
							detail: "Redesigned Loadout & Profile cards with default accent glow toggle"
						),
						.init(
							id: "widgets-fixes",
							badge: .fix,
							icon: "rectangle.3.group.fill",
							title: "Lock Screen Widgets & Settings",
							detail: "Fixed Battle Pass & Missions countdown clipping and updated Discord & support links"
						),
					])
				),
			]
		),
		AppReleaseCard(
			id: "v2.5",
			versionTag: "v2.5",
			releaseTitle: "Widgets, Crosshairs & Stats",
			tagline: "6 new widgets, 12k+ Crosshair Studio, Career & Stats overhaul & 2 Blueprint icons.",
			dateLabel: "DEC 2026",
			accent: .cyan,
			valorantTags: ["Widgets", "12k+ Crosshairs", "Match Stats", "Hub & Store"],
			defaultAppIconAsset: "app icons/AppIconBlueprintBlue",
			modules: [
				ReleaseCardModule(
					id: "v2.5-overview",
					title: "RELEASE OVERVIEW",
					icon: "square.grid.2x2.fill",
					controlLabel: String(localized: "Release Overview Stats"),
					kind: .metrics([
						.init(id: "widgets", value: "6 New", label: "WIDGETS & LS", tone: .accent),
						.init(id: "crosshair", value: "12k+", label: "VCRDB CROSSHAIRS", tone: .info),
						.init(id: "icons", value: "2 Icons", label: "BLUEPRINT", tone: .positive),
					])
				),
				ReleaseCardModule(
					id: "v2.5-icons",
					title: "BLUEPRINT ICON DUO",
					icon: "app.badge.fill",
					controlLabel: String(localized: "Blueprint Icon Duo"),
					kind: .imageShowcase(
						.init(
							layout: .iconStrip,
							items: [
								.init(id: "bp-dark", source: .bundledAsset("app icons/AppIconBlueprintDark"), caption: "Blueprint Dark", fitMode: .fit),
								.init(id: "bp-blue", source: .bundledAsset("app icons/AppIconBlueprintBlue"), caption: "Blueprint Blue", fitMode: .fit),
							]
						)
					)
				),
				ReleaseCardModule(
					id: "v2.5-highlights",
					title: "WHAT'S NEW",
					icon: "sparkles",
					controlLabel: String(localized: "What's New Highlights"),
					kind: .highlights([
						.init(
							id: "widgets",
							badge: .new,
							icon: "rectangle.3.group.fill",
							title: "Interactive & Lock Screen Widgets",
							detail: "6 new widgets, iOS 18 accented mode, offline snapshots & accent sync"
						),
						.init(
							id: "crosshair",
							badge: .new,
							icon: "scope",
							title: "Crosshair Studio & 12k+ VCRDB",
							detail: "12,000+ pro & community crosshairs, map previews & settings inspector"
						),
						.init(
							id: "stats",
							badge: .ui,
							icon: "chart.bar.xaxis",
							title: "Stats, Career & Hub Overhaul",
							detail: "Tabbed Win Rate & K/D, round damage, Session Recap & split Hub tools"
						),
						.init(
							id: "store-live",
							badge: .improved,
							icon: "bag.fill",
							title: "Store Calendar, Live & Backups",
							detail: "Shop calendar, Live Loadout Inspector, Mission XP & concurrent backups"
						),
					])
				),
			]
		),
		AppReleaseCard(
			id: "v2.4.1",
			versionTag: "v2.4.1",
			releaseTitle: "Gauntlet, TDM & Loadout",
			tagline: "Gauntlet 51-ability catalog, TDM & FFA Deathmatch upgrades, live party stats & lineup fixes.",
			dateLabel: "DEC 2026",
			accent: .crimson,
			valorantTags: ["Gauntlet", "TDM & FFA", "Live Lobby", "Loadout"],
			defaultAppIconAsset: "app icons/AppIconStealthCrimson",
			modules: [
				ReleaseCardModule(
					id: "v2.4.1-overview",
					title: "RELEASE OVERVIEW",
					icon: "square.grid.2x2.fill",
					controlLabel: String(localized: "Release Overview Stats"),
					kind: .metrics([
						.init(id: "abilities", value: "51", label: "GAUNTLET SKILLS", tone: .accent),
						.init(id: "modes", value: "TDM + FFA", label: "MATCH DETAILS", tone: .info),
						.init(id: "fixes", value: "Lineups", label: "MEDIA & ZOOM", tone: .positive),
					])
				),
				ReleaseCardModule(
					id: "v2.4.1-highlights",
					title: "WHAT'S NEW",
					icon: "sparkles",
					controlLabel: String(localized: "What's New Highlights"),
					kind: .highlights([
						.init(
							id: "gauntlet",
							badge: .new,
							icon: "bolt.shield.fill",
							title: "Gauntlet Ability Catalog",
							detail: "51-ability catalog, per-round HP tracking & dedicated Gauntlet UI"
						),
						.init(
							id: "tdm-ffa",
							badge: .ui,
							icon: "person.3.sequence.fill",
							title: "TDM & FFA Match Details",
							detail: "Redesigned Team & FFA Deathmatch scoreboards, stats & share cards"
						),
						.init(
							id: "live-party",
							badge: .new,
							icon: "person.2.wave.2.fill",
							title: "Live Party & Player Stats",
							detail: "Party detection badges & on-demand player stats in Live Match"
						),
						.init(
							id: "loadout-store",
							badge: .improved,
							icon: "paintbrush.fill",
							title: "Loadout, Store & Lineups",
							detail: "Buddy sorting, card previews, privacy indicators & zoomable lineups"
						),
					])
				),
				ReleaseCardModule(
					id: "v2.4.1-fixes",
					title: "KEY FIXES",
					icon: "checkmark.seal.fill",
					controlLabel: String(localized: "Key Fixes"),
					kind: .fixes([
						"Lineup YouTube embeds, MP4 redirects & pinch-to-zoom images",
						"Friend name change history tracking & scoped filtering",
						"Disabled Team MVP on solo FFA Deathmatch teams",
					])
				),
			]
		),
		AppReleaseCard(
			id: "v2.4",
			versionTag: "v2.4",
			releaseTitle: "UI Overhaul",
			tagline: "Full UI Overhaul across 5 tabs, hidden MMR, store notifications & new Overhaul icons.",
			dateLabel: "DEC 2026",
			accent: .crimson,
			valorantTags: ["RR & MMR", "Live Lobby", "Daily Store", "Loadout"],
			defaultAppIconAsset: "app icons/AppIconStealthCrimson",
			modules: [
				ReleaseCardModule(
					id: "v2.4-overview",
					title: "RELEASE OVERVIEW",
					icon: "square.grid.2x2.fill",
					controlLabel: String(localized: "Release Overview Stats"),
					kind: .metrics([
						.init(id: "tabs", value: "5 Tabs", label: "REDESIGNED", tone: .accent),
						.init(id: "icons", value: "4", label: "OVERHAUL ICONS", tone: .neutral),
						.init(id: "notifs", value: "Store + NM", label: "NOTIFICATIONS", tone: .info),
					])
				),
				ReleaseCardModule(
					id: "v2.4-icons",
					title: "OVERHAUL ICON SUITE",
					icon: "app.badge.fill",
					controlLabel: String(localized: "Overhaul Icon Suite"),
					kind: .imageShowcase(
						.init(
							layout: .iconStrip,
							items: [
								.init(id: "stealth", source: .bundledAsset("app icons/AppIconStealthCrimson"), caption: "Stealth", fitMode: .fit),
								.init(id: "obsidian", source: .bundledAsset("app icons/AppIconObsidianCrimson"), caption: "Obsidian", fitMode: .fit),
								.init(id: "stats", source: .bundledAsset("app icons/AppIconCrimsonStats"), caption: "Stats", fitMode: .fit),
								.init(id: "revived", source: .bundledAsset("app icons/AppIconRevived"), caption: "Revived", fitMode: .fit),
							]
						)
					)
				),
				ReleaseCardModule(
					id: "v2.4-highlights",
					title: "WHAT'S NEW",
					icon: "sparkles",
					controlLabel: String(localized: "What's New Highlights"),
					kind: .highlights([
						.init(
							id: "ui",
							badge: .ui,
							icon: "paintbrush.pointed.fill",
							title: "UI Overhaul",
							detail: "Full UI Overhaul across Career, Live, Store, Hub & Settings"
						),
						.init(
							id: "mmr",
							badge: .new,
							icon: "chart.line.uptrend.xyaxis",
							title: "Ranked & MMR Analysis",
							detail: "Hidden MMR estimate, RR impact cards & ranked outlook"
						),
						.init(
							id: "store",
							badge: .new,
							icon: "bell.badge.fill",
							title: "Store & Night Market Notifications",
							detail: "Local refresh notifications, Wishlist & Shop History diagnostics"
						),
						.init(
							id: "duels",
							badge: .new,
							icon: "scope",
							title: "Duel Matrix & Match Stats",
							detail: "Hit zones, range breakdown, RR impact & lobby rank badges"
						),
					])
				),
			]
		),
		AppReleaseCard(
			id: "v2.3",
			versionTag: "v2.3",
			releaseTitle: "Performance & Custom Lobby",
			tagline: "Zero-stutter Live tab, async local stores, bucketed asset caching & custom lobby stability fixes.",
			dateLabel: "NOV 2026",
			accent: .emerald,
			valorantTags: ["Custom Games", "Live Lobby", "Asset Cache", "Backups"],
			defaultAppIconAsset: "app icons/AppIconRevived",
			modules: [
				ReleaseCardModule(
					id: "v2.3-perf",
					title: "OPTIMIZATION STATS",
					icon: "bolt.horizontal.fill",
					controlLabel: String(localized: "Optimization Stats"),
					kind: .beforeAfter([
						.init(
							id: "live-tab",
							label: "Live Tab Switching",
							before: "Blocking",
							after: "Instant",
							improvement: "SMOOTH",
							progress: Double(0.95),
							tone: .positive
						),
						.init(
							id: "json-io",
							label: "Saved Data Access",
							before: "Blocking",
							after: "Background",
							improvement: "SMOOTHER",
							progress: Double(0.90),
							tone: .positive
						),
						.init(
							id: "image-cache",
							label: "Image Memory Cache",
							before: "Full Size",
							after: "Optimized",
							improvement: "LOW RAM",
							progress: Double(0.84),
							tone: .info
						),
					])
				),
				ReleaseCardModule(
					id: "v2.3-fixes",
					title: "BUG FIXES",
					icon: "wrench.and.screwdriver.fill",
					controlLabel: String(localized: "Bug Fixes"),
					kind: .fixes([
						"Fixed Custom Game map selector & 404 map asset errors",
						"Fixed direct queue switching & XMPP MUC join handling",
						"Improved weapon skin favorite chroma ID & ownership checks",
					])
				),
				ReleaseCardModule(
					id: "v2.3-included",
					title: "INCLUDED IN v2.3",
					icon: "shippingbox.fill",
					controlLabel: String(localized: "Included Features"),
					kind: .pills([
						.init(id: "backup", text: "Encrypted .rbbackup", icon: "lock.doc.fill", tone: .positive),
						.init(id: "group", text: "Group Performance", icon: "person.3.fill", tone: .info),
						.init(id: "stutter", text: "Zero-Stutter Live Tab", icon: "bolt.fill", tone: .accent),
						.init(id: "map-ranks", text: "Map Ranks", icon: "map.fill", tone: .warning),
					])
				),
			]
		),
	]
	
	static var latest: AppReleaseCard {
		releases[0]
	}
}
