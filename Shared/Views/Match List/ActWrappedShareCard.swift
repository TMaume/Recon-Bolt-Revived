import SwiftUI
import ValorantAPI

struct ActWrappedPreloadedImages {
	var playerCard: UIImage?
	var topAgentIcon: UIImage?
	var rankTierIcon: UIImage?
	var weaponIcon: UIImage?
}

/// Synchronous `9:16` (`360×640 pt` rendered at `@3x` = `1080×1920 px`) Story poster safe-zoned for social sharing.
struct ActWrappedStoryCanvas: View {
	let report: ActWrappedReport
	let user: User?
	let topAgentName: String?
	let bestMapName: String?
	let rankName: String?
	let images: ActWrappedPreloadedImages

	var body: some View {
		ZStack {
			LinearGradient(
				colors: [
					Color(red: 0.08, green: 0.09, blue: 0.14),
					Color(red: 0.04, green: 0.05, blue: 0.08),
					Color(red: 0.14, green: 0.04, blue: 0.07),
				],
				startPoint: .topLeading,
				endPoint: .bottomTrailing
			)

			VStack(spacing: 12) {
				storyHeader
				heroHoursBlock
				statsGrid
				highlightsStrip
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
			if let card = images.playerCard {
				Image(uiImage: card)
					.resizable()
					.scaledToFill()
					.frame(width: 40, height: 40)
					.clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
			}

			VStack(alignment: .leading, spacing: 2) {
				Text("\(report.actTitle.uppercased()) WRAPPED")
					.font(.system(size: 11, weight: .black))
					.tracking(1.2)
					.foregroundStyle(Color.accentColor)
				if let user {
					Text("\(user.gameName)#\(user.tagLine)")
						.font(.subheadline.weight(.bold))
						.foregroundStyle(.white)
						.lineLimit(1)
				}
			}

			Spacer(minLength: 4)

			if let rankIcon = images.rankTierIcon {
				Image(uiImage: rankIcon)
					.resizable()
					.scaledToFit()
					.frame(width: 36, height: 36)
			}
		}
		.padding(10)
		.background(Color.white.opacity(Double(0.08)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: 14, style: .continuous)
				.strokeBorder(.white.opacity(Double(0.14)), lineWidth: 0.75)
		}
	}

	private var heroHoursBlock: some View {
		VStack(alignment: .leading, spacing: 6) {
			HStack {
				Label(report.persona.title, systemImage: report.persona.icon)
					.font(.caption.weight(.black))
					.foregroundStyle(Color.valorantGold)
					.padding(.horizontal, 9)
					.padding(.vertical, 4)
					.background(Color.valorantGold.opacity(Double(0.16)), in: Capsule())
				Spacer()
				if let rankName {
					Text(rankName)
						.font(.caption2.weight(.bold))
						.foregroundStyle(.white.opacity(Double(0.75)))
				}
			}

			HStack(alignment: .firstTextBaseline, spacing: 8) {
				Text(String(format: "%.1f", report.totalHours))
					.font(.system(size: 46, weight: .black, design: .rounded))
					.monospacedDigit()
					.foregroundStyle(.white)
				Text("HRS PLAYED")
					.font(.subheadline.weight(.black))
					.foregroundStyle(.white.opacity(Double(0.65)))
			}

			Text("\(report.totalMatches) matches · \(report.wins)W–\(report.losses)L (\(String(format: "%.1f%%", report.winRate)))")
				.font(.caption.weight(.semibold).monospacedDigit())
				.foregroundStyle(.white.opacity(Double(0.78)))
		}
		.padding(14)
		.frame(maxWidth: .infinity, alignment: .leading)
		.background(Color.white.opacity(Double(0.07)), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: 16, style: .continuous)
				.strokeBorder(.white.opacity(Double(0.14)), lineWidth: 0.75)
		}
	}

	private var statsGrid: some View {
		LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
			storyCell(title: "K/D RATIO", value: String(format: "%.2f", report.kd), tint: .valorantBlue)
			storyCell(title: "AVG ACS", value: "\(report.averageACS)", tint: .white)
			storyCell(title: "HEADSHOT %", value: String(format: "%.1f%%", report.headshotPercent), tint: .valorantGold)
			storyCell(
				title: "TOP AGENT",
				value: topAgentName ?? "—",
				tint: .accentColor,
				icon: images.topAgentIcon
			)
		}
	}

	private var highlightsStrip: some View {
		VStack(spacing: 8) {
			if let bestMapName, let bestMap = report.bestMap {
				HStack {
					Label("Best Map: \(bestMapName)", systemImage: "map.fill")
						.font(.caption.weight(.bold))
						.foregroundStyle(.white)
					Spacer()
					Text(String(format: "%.0f%% WR", bestMap.winRate))
						.font(.caption.weight(.black).monospacedDigit())
						.foregroundStyle(Color.valorantPositive)
				}
				.padding(.horizontal, 12)
				.padding(.vertical, 9)
				.background(Color.white.opacity(Double(0.06)), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
			}

			HStack(spacing: 8) {
				storyBadge(title: "ACES", value: "\(report.acesCount)")
				storyBadge(title: "CLUTCHES", value: "\(report.clutchesCount)")
				storyBadge(title: "MVPS", value: "\(report.mvpCount)")
				if let duo = report.bestDuo {
					storyBadge(title: "DUO", value: duo.displayName)
				}
			}
		}
	}

	private var storyFooter: some View {
		HStack {
			Text("RECON BOLT · ACT WRAPPED")
				.font(.system(size: 10, weight: .black))
				.tracking(1.1)
				.foregroundStyle(.white.opacity(Double(0.55)))
			Spacer()
			if let weaponIcon = images.weaponIcon {
				Image(uiImage: weaponIcon)
					.renderingMode(.template)
					.resizable()
					.scaledToFit()
					.foregroundStyle(.white.opacity(Double(0.75)))
					.frame(width: 56, height: 18)
			}
		}
		.padding(.horizontal, 4)
	}

	private func storyCell(title: String, value: String, tint: Color, icon: UIImage? = nil) -> some View {
		HStack(spacing: 8) {
			if let icon {
				Image(uiImage: icon)
					.resizable()
					.scaledToFill()
					.frame(width: 28, height: 28)
					.clipShape(Circle())
			}
			VStack(alignment: .leading, spacing: 2) {
				Text(title)
					.font(.system(size: 8.5, weight: .black))
					.tracking(0.8)
					.foregroundStyle(.white.opacity(Double(0.6)))
				Text(value)
					.font(.subheadline.weight(.black).monospacedDigit())
					.foregroundStyle(tint)
					.lineLimit(1)
					.minimumScaleFactor(0.7)
			}
			Spacer(minLength: 0)
		}
		.padding(10)
		.background(Color.white.opacity(Double(0.07)), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
	}

	private func storyBadge(title: String, value: String) -> some View {
		VStack(spacing: 2) {
			Text(value)
				.font(.caption.weight(.black).monospacedDigit())
				.foregroundStyle(.white)
				.lineLimit(1)
				.minimumScaleFactor(0.7)
			Text(title)
				.font(.system(size: 8, weight: .bold))
				.foregroundStyle(.white.opacity(Double(0.58)))
		}
		.frame(maxWidth: .infinity)
		.padding(.vertical, 8)
		.background(Color.white.opacity(Double(0.06)), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
	}
}

struct ActWrappedShareSheet: View {
	let report: ActWrappedReport
	let user: User?
	let cardID: PlayerCard.ID?

	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons
	@Environment(\.imageManager) private var imageManager
	@Environment(\.dismiss) private var dismiss

	@State private var preloaded = ActWrappedPreloadedImages()
	@State private var renderedImage: UIImage?

	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(spacing: 16) {
					storyPoster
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
							Label("Share Story Image", systemImage: "square.and.arrow.up")
								.font(.headline)
								.foregroundStyle(.white)
								.frame(maxWidth: .infinity)
								.padding(.vertical, 14)
								.background(Color.accentColor, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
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
				await preloadAndRender()
			}
		}
		.preferredColorScheme(.dark)
	}

	private var topAgentName: String? {
		report.topAgent.flatMap { assets?.agents[$0.agentID]?.displayName }
	}

	private var bestMapName: String? {
		report.bestMap.flatMap { assets?.maps[$0.mapID]?.displayName }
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
			rankName: rankName,
			images: preloaded
		)
	}

	@MainActor
	private func preloadAndRender() async {
		var loaded = ActWrappedPreloadedImages()
		if let cardID, let cardAsset = assets?.playerCards[cardID]?.smallArt {
			loaded.playerCard = await imageManager.awaitImage(for: cardAsset, bucket: .icon)
		}
		if let agentID = report.topAgent?.agentID, let agentAsset = assets?.agents[agentID]?.displayIcon {
			loaded.topAgentIcon = await imageManager.awaitImage(for: agentAsset, bucket: .icon)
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

		preloaded = loaded

		let canvas = ActWrappedStoryCanvas(
			report: report,
			user: user,
			topAgentName: topAgentName,
			bestMapName: bestMapName,
			rankName: rankName,
			images: loaded
		)
		let renderer = ImageRenderer(content: canvas)
		renderer.scale = 3.0
		renderer.isOpaque = true
		renderedImage = renderer.uiImage
	}
}
