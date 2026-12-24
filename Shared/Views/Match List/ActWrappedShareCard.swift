import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

enum ActWrappedShareKind: String, CaseIterable, Identifiable {
	case fullPoster
	case topAgent
	case bestDuo
	case heatmap

	var id: String { rawValue }

	var label: String {
		switch self {
		case .fullPoster: return String(localized: "Poster")
		case .topAgent: return String(localized: "Agent")
		case .bestDuo: return String(localized: "Duo")
		case .heatmap: return String(localized: "Heatmap")
		}
	}
}

enum ActWrappedShareTheme: String, CaseIterable, Identifiable {
	case crimsonTactical
	case agentSignature
	case blueprint
	case oledMinimal

	var id: String { rawValue }

	var label: String {
		switch self {
		case .crimsonTactical: return String(localized: "Crimson")
		case .agentSignature: return String(localized: "Agent")
		case .blueprint: return String(localized: "Blueprint")
		case .oledMinimal: return String(localized: "OLED")
		}
	}

	var gradientColors: [Color] {
		switch self {
		case .crimsonTactical:
			return [
				Color(red: 0.08, green: 0.09, blue: 0.14),
				Color(red: 0.04, green: 0.05, blue: 0.08),
				Color(red: 0.18, green: 0.04, blue: 0.08),
			]
		case .agentSignature:
			return [
				Color(red: 0.14, green: 0.11, blue: 0.24),
				Color(red: 0.06, green: 0.06, blue: 0.11),
				Color(red: 0.09, green: 0.17, blue: 0.26),
			]
		case .blueprint:
			return [
				Color(red: 0.04, green: 0.13, blue: 0.22),
				Color(red: 0.03, green: 0.08, blue: 0.15),
				Color(red: 0.05, green: 0.18, blue: 0.24),
			]
		case .oledMinimal:
			return [Color.black, Color(red: 0.03, green: 0.03, blue: 0.04), Color.black]
		}
	}

	var accent: Color {
		switch self {
		case .crimsonTactical: return .accentColor
		case .agentSignature: return .valorantGold
		case .blueprint: return Color(red: 0.28, green: 0.82, blue: 0.98)
		case .oledMinimal: return .white
		}
	}
}

struct ActWrappedPreloadedImages {
	var playerCard: UIImage?
	var topAgentIcon: UIImage?
	var topAgentPortrait: UIImage?
	var rankTierIcon: UIImage?
	var weaponIcon: UIImage?
	var topMapMinimap: UIImage?
}

/// Synchronous `9:16` (`360×640 pt` rendered at `@3x` = `1080×1920 px`) Story poster safe-zoned for social sharing.
struct ActWrappedStoryCanvas: View {
	let report: ActWrappedReport
	let user: User?
	let topAgentName: String?
	let bestMapName: String?
	let topMapName: String?
	let rankName: String?
	let images: ActWrappedPreloadedImages
	let kind: ActWrappedShareKind
	let theme: ActWrappedShareTheme
	let hideUsername: Bool
	let tone: ActWrappedTone

	var body: some View {
		ZStack {
			LinearGradient(colors: theme.gradientColors, startPoint: .topLeading, endPoint: .bottomTrailing)

			if theme == .agentSignature, let portrait = images.topAgentPortrait {
				Image(uiImage: portrait)
					.resizable()
					.scaledToFill()
					.frame(width: 360, height: 640)
					.opacity(Double(0.16))
					.clipped()
			}

			VStack(spacing: 12) {
				storyHeader
				switch kind {
				case .fullPoster:
					fullPosterContent
				case .topAgent:
					topAgentContent
				case .bestDuo:
					bestDuoContent
				case .heatmap:
					heatmapContent
				}
				Spacer(minLength: 4)
				storyFooter
			}
			.padding(.top, 76)
			.padding(.bottom, 80)
			.padding(.horizontal, 16)
		}
		.frame(width: 360, height: 640)
	}

	private var storyHeader: some View {
		HStack(spacing: 10) {
			if let card = images.playerCard, !hideUsername {
				Image(uiImage: card)
					.resizable()
					.scaledToFill()
					.frame(width: 38, height: 38)
					.clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
			}

			VStack(alignment: .leading, spacing: 2) {
				Text("\(report.actTitle.uppercased()) · \(kind.label.uppercased())")
					.font(.system(size: 10, weight: .black))
					.tracking(1.2)
					.foregroundStyle(theme.accent)
				let shouldHide = hideUsername || AppSettings.isStreamerModeEnabled
				Text(shouldHide ? String(localized: "Anonymous Agent") : (user.map { "\($0.gameName)#\($0.tagLine)" } ?? String(localized: "Recon Bolt Player")))
					.font(.subheadline.weight(.bold))
					.foregroundStyle(.white)
					.lineLimit(1)
			}

			Spacer(minLength: 4)

			if let rankIcon = images.rankTierIcon {
				Image(uiImage: rankIcon)
					.resizable()
					.scaledToFit()
					.frame(width: 34, height: 34)
			}
		}
		.padding(10)
		.background(Color.white.opacity(Double(0.08)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: 14, style: .continuous)
				.strokeBorder(.white.opacity(Double(0.14)), lineWidth: 0.75)
		}
	}

	@ViewBuilder
	private var fullPosterContent: some View {
		VStack(alignment: .leading, spacing: 6) {
			Label(report.persona.title, systemImage: report.persona.icon)
				.font(.system(size: 11, weight: .black))
				.foregroundStyle(Color.valorantGold)

			HStack(alignment: .firstTextBaseline, spacing: 6) {
				Text(String(format: "%.1f", report.totalHours))
					.font(.system(size: 40, weight: .black, design: .rounded))
					.monospacedDigit()
					.foregroundStyle(.white)
				Text("HOURS PLAYED")
					.font(.caption.weight(.black))
					.foregroundStyle(.white.opacity(Double(0.65)))
			}

			Text("\(report.wins)W–\(report.losses)L (\(String(format: "%.1f", report.winRate))% WR) · \(report.totalRounds.formatted()) rounds")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.white.opacity(Double(0.76)))
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(14)
		.background(theme.accent.opacity(Double(0.16)), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

		LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
			posterCell(label: "K/D RATIO", value: String(format: "%.2f", report.kd), detail: "\(report.totalKills) K / \(report.totalDeaths) D")
			posterCell(label: "AVG ACS", value: "\(report.averageACS)", detail: "\(String(format: "%.1f", report.headshotPercent))% HS")
			posterCell(label: "TOP AGENT", value: topAgentName ?? "—", detail: report.topAgent.map { String(localized: "\($0.matches)G · \(Int($0.winRate.rounded()))% WR") } ?? String(localized: "No data"))
			posterCell(label: "BEST MAP", value: bestMapName ?? "—", detail: report.bestMap.map { String(localized: "\(Int($0.winRate.rounded()))% WR") } ?? String(localized: "No data"))
		}

		HStack(spacing: 8) {
			miniBadge(title: "ACES", value: "\(report.acesCount)")
			miniBadge(title: "CLUTCHES", value: "\(report.clutchesCount)")
			miniBadge(title: "MVPS", value: "\(report.mvpCount)")
			miniBadge(title: "STREAK", value: "\(report.longestWinStreak)W")
		}
	}

	@ViewBuilder
	private var topAgentContent: some View {
		if let top = report.topAgent {
			VStack(spacing: 12) {
				if let icon = images.topAgentIcon {
					Image(uiImage: icon)
						.resizable()
						.scaledToFit()
						.frame(width: 108, height: 108)
						.clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
				}
				Text(topAgentName ?? String(localized: "Signature Agent"))
					.font(.system(size: 28, weight: .black, design: .rounded))
					.foregroundStyle(.white)
				Text(report.persona.subtitle(for: tone))
					.font(.caption)
					.foregroundStyle(.white.opacity(Double(0.75)))
					.multilineTextAlignment(.center)
			}
			.frame(maxWidth: .infinity)
			.padding(18)
			.background(Color.white.opacity(Double(0.08)), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

			LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
				posterCell(label: "MATCHES", value: "\(top.matches)", detail: "\(top.wins) wins")
				posterCell(label: "WIN RATE", value: "\(Int(top.winRate.rounded()))%", detail: String(localized: "With \(topAgentName ?? String(localized: "Agent"))"))
				posterCell(label: "K/D RATIO", value: String(format: "%.2f", top.kd), detail: "\(top.kills) kills")
				posterCell(label: "AVG ACS", value: "\(top.avgACS)", detail: "\(report.firstBloodsCount) First Bloods")
			}
		} else {
			fullPosterContent
		}
	}

	@ViewBuilder
	private var bestDuoContent: some View {
		let duo = report.social.luckyCharm ?? report.bestDuo
		VStack(spacing: 14) {
			Image(systemName: "person.2.fill")
				.font(.system(size: 42, weight: .bold))
				.foregroundStyle(theme.accent)
			Text(duo?.displayName ?? String(localized: "SoloQ Warrior"))
				.font(.system(size: 28, weight: .black, design: .rounded))
				.foregroundStyle(.white)
				.multilineTextAlignment(.center)
			Text(duo.map { String(localized: "\($0.matches) games together · \(Int($0.winRate.rounded()))% Win Rate") } ?? String(localized: "Braved the Act solo."))
				.font(.subheadline.weight(.semibold))
				.foregroundStyle(Color.valorantPositive)
		}
		.frame(maxWidth: .infinity)
		.padding(22)
		.background(Color.white.opacity(Double(0.08)), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

		LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
			if let charm = report.social.luckyCharm {
				posterCell(label: "LUCKY CHARM", value: charm.displayName, detail: "\(Int(charm.winRate.rounded()))% WR")
			}
			if let jinx = report.social.jinxFriend {
				posterCell(label: "CURSED DUO", value: jinx.displayName, detail: "\(Int(jinx.winRate.rounded()))% WR")
			}
			if let syn = report.social.bestSynergy {
				posterCell(label: "SYNERGY", value: syn.displayName, detail: "\(syn.totalCombined) shared assists")
			}
			if let nemesis = report.social.nemesisPlayer {
				posterCell(label: "RIVAL", value: nemesis.displayName, detail: "\(nemesis.matchesFaced) games faced")
			}
		}
	}

	@ViewBuilder
	private var heatmapContent: some View {
		let spatial = report.spatial
		VStack(alignment: .leading, spacing: 8) {
			Text("HEATMAP · \((topMapName ?? String(localized: "TOP MAP")).uppercased())")
				.font(.system(size: 11, weight: .black))
				.foregroundStyle(theme.accent)

			ZStack {
				Color(red: 0.06, green: 0.08, blue: 0.12)
				if let mapImg = images.topMapMinimap {
					Image(uiImage: mapImg)
						.resizable()
						.scaledToFit()
				}
				GeometryReader { geo in
					ZStack {
						ForEach(Array(spatial.killPoints.prefix(80).enumerated()), id: \.offset) { _, pt in
							Circle()
								.fill(Color.valorantPositive.opacity(Double(0.75)))
								.frame(width: 5, height: 5)
								.position(x: pt.x * geo.size.width, y: pt.y * geo.size.height)
						}
						ForEach(Array(spatial.deathPoints.prefix(80).enumerated()), id: \.offset) { _, pt in
							Circle()
								.fill(Color.valorantRed.opacity(Double(0.8)))
								.frame(width: 5, height: 5)
								.position(x: pt.x * geo.size.width, y: pt.y * geo.size.height)
						}
					}
				}
			}
			.frame(width: 248, height: 248)
			.clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
			.frame(maxWidth: .infinity)

			HStack(spacing: 8) {
				posterCell(label: "HUNT ZONE", value: spatial.topKillCallout ?? "—", detail: "\(spatial.topKillZoneCount) kills")
				posterCell(label: "CEMETERY", value: spatial.cemeteryCallout ?? "—", detail: "\(spatial.cemeteryDeathCount) deaths")
			}
		}
	}

	private func posterCell(label: LocalizedStringKey, value: String, detail: String) -> some View {
		VStack(alignment: .leading, spacing: 3) {
			Text(label)
				.font(.system(size: 9, weight: .black))
				.tracking(0.8)
				.foregroundStyle(.white.opacity(Double(0.55)))
			Text(value)
				.font(.headline.weight(.black))
				.foregroundStyle(.white)
				.lineLimit(1)
				.minimumScaleFactor(0.75)
			Text(detail)
				.font(.caption2)
				.foregroundStyle(.white.opacity(Double(0.72)))
				.lineLimit(1)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(10)
		.background(Color.white.opacity(Double(0.07)), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
	}

	private func miniBadge(title: LocalizedStringKey, value: String) -> some View {
		VStack(spacing: 2) {
			Text(value)
				.font(.subheadline.weight(.black).monospacedDigit())
				.foregroundStyle(.white)
			Text(title)
				.font(.system(size: 8, weight: .bold))
				.foregroundStyle(.white.opacity(Double(0.55)))
		}
		.frame(maxWidth: .infinity)
		.padding(.vertical, 8)
		.background(Color.white.opacity(Double(0.06)), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
	}

	private var storyFooter: some View {
		HStack {
			if let rankName {
				Text(rankName)
					.font(.caption2.weight(.bold))
					.foregroundStyle(Color.valorantGold)
			}
			Spacer()
			Text("RECON BOLT")
				.font(.system(size: 10, weight: .black))
				.tracking(1.4)
				.foregroundStyle(.white.opacity(Double(0.5)))
		}
		.padding(.horizontal, 4)
	}
}

struct ActWrappedShareSheet: View {
	let report: ActWrappedReport
	let user: User?
	let cardID: PlayerCard.ID?
	var initialKind: ActWrappedShareKind = .fullPoster
	var tone: ActWrappedTone = .hype

	@Environment(\.dismiss) private var dismiss
	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons
	@Environment(\.imageManager) private var imageManager

	@State private var selectedKind: ActWrappedShareKind = .fullPoster
	@State private var selectedTheme: ActWrappedShareTheme = .crimsonTactical
	@State private var hideUsername = false
	@State private var preloaded = ActWrappedPreloadedImages()
	@State private var renderedImage: UIImage?

	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(spacing: 14) {
					Picker("Card Type", selection: $selectedKind) {
						ForEach(ActWrappedShareKind.allCases) { kind in
							Text(kind.label).tag(kind)
						}
					}
					.pickerStyle(.segmented)

					Picker("Theme", selection: $selectedTheme) {
						ForEach(ActWrappedShareTheme.allCases) { theme in
							Text(theme.label).tag(theme)
						}
					}
					.pickerStyle(.segmented)

					Toggle("Hide Username", isOn: $hideUsername)
						.font(.subheadline.weight(.semibold))
						.padding(.horizontal, 4)

					storyPoster
						.scaleEffect(0.74)
						.frame(width: 360 * 0.74, height: 640 * 0.74)
						.clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
						.overlay {
							RoundedRectangle(cornerRadius: 20, style: .continuous)
								.strokeBorder(.white.opacity(Double(0.16)), lineWidth: 1)
						}

					if let renderedImage {
						ShareLink(
							item: Image(uiImage: renderedImage),
							preview: SharePreview("\(report.actTitle) Wrapped", image: Image(uiImage: renderedImage))
						) {
							Label("Share 9:16 Story Image", systemImage: "square.and.arrow.up")
								.font(.headline)
								.foregroundStyle(.white)
								.frame(maxWidth: .infinity)
								.padding(.vertical, 14)
								.background(.tint, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
						}
					} else {
						ProgressView("Rendering Story card...")
					}
				}
				.padding(16)
			}
			.background(Color.groupedBackground)
			.navigationTitle("Share Act Wrapped")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button("Done") { dismiss() }
				}
			}
			.task {
				selectedKind = initialKind
				await preloadAssets()
				renderSnapshot()
			}
			.onChange(of: selectedKind) { _ in renderSnapshot() }
			.onChange(of: selectedTheme) { _ in renderSnapshot() }
			.onChange(of: hideUsername) { _ in renderSnapshot() }
		}
		.preferredColorScheme(.dark)
	}

	private var topAgentName: String? {
		report.topAgent.flatMap { assets?.agents[$0.agentID]?.displayName }
	}

	private var bestMapName: String? {
		report.bestMap.flatMap { assets?.maps[$0.mapID]?.displayName }
	}

	private var topMapName: String? {
		report.spatial.topMapID.flatMap { assets?.maps[$0]?.displayName }
	}

	private var rankName: String? {
		guard let tier = report.rankJourney?.currentTier ?? report.rankJourney?.peakTier else { return nil }
		let act = report.actID.flatMap { seasons?.act($0) }
		return seasons?.tierInfo(number: tier, in: act)?.name
	}

	private var storyPoster: ActWrappedStoryCanvas {
		ActWrappedStoryCanvas(
			report: report,
			user: user,
			topAgentName: topAgentName,
			bestMapName: bestMapName,
			topMapName: topMapName,
			rankName: rankName,
			images: preloaded,
			kind: selectedKind,
			theme: selectedTheme,
			hideUsername: hideUsername,
			tone: tone
		)
	}

	@MainActor
	private func preloadAssets() async {
		var loaded = ActWrappedPreloadedImages()
		if let cardID, let cardAsset = assets?.playerCards[cardID]?.smallArt {
			loaded.playerCard = await imageManager.awaitImage(for: cardAsset, bucket: .icon)
		}
		if let agentID = report.topAgent?.agentID {
			if let iconAsset = assets?.agents[agentID]?.displayIcon {
				loaded.topAgentIcon = await imageManager.awaitImage(for: iconAsset, bucket: .icon)
			}
			if let portraitAsset = assets?.agents[agentID]?.fullPortrait {
				loaded.topAgentPortrait = await imageManager.awaitImage(for: portraitAsset, bucket: .medium)
			}
		}
		if let tier = report.rankJourney?.currentTier ?? report.rankJourney?.peakTier {
			let act = report.actID.flatMap { seasons?.act($0) }
			if let rankAsset = seasons?.tierInfo(number: tier, in: act)?.icon {
				loaded.rankTierIcon = await imageManager.awaitImage(for: rankAsset, bucket: .icon)
			}
		}
		if let weaponID = report.favoriteWeapon?.weaponID,
		   let weaponAsset = assets?.weapons[weaponID]?.killStreamIcon {
			loaded.weaponIcon = await imageManager.awaitImage(for: weaponAsset, bucket: .banner)
		}
		if let topMapID = report.spatial.topMapID,
		   let mapAsset = assets?.maps[topMapID]?.displayIcon {
			loaded.topMapMinimap = await imageManager.awaitImage(for: mapAsset, bucket: .icon)
		}
		preloaded = loaded
	}

	@MainActor
	private func renderSnapshot() {
		let renderer = ImageRenderer(content: storyPoster)
		renderer.scale = 3.0
		renderer.isOpaque = true
		renderedImage = renderer.uiImage
	}
}
