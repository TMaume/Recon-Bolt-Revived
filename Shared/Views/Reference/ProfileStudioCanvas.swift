import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

// MARK: - Studio Card Canvas

struct ProfileStudioCanvas: View {
	let design: ProfileStudioDesign
	let data: ProfileCardData
	let collection: CollectionCardSummary?
	let wallet: StoreWallet?
	let crosshair: CrosshairProfile?
	let mapName: String?
	let buddyName: String?
	let glowColor: Color
	let agentGradientColor: Color
	let agentGradientColors: [Color]
	let smallCardImage: UIImage?
	let wideCardImage: UIImage?
	let largeCardImage: UIImage?
	let currentRankImage: UIImage?
	let targetRankImage: UIImage?
	let peakRankImage: UIImage?
	let agentImage: UIImage?
	let agentFullPortrait: UIImage?
	let agentBackgroundImage: UIImage?
	let skinImage: UIImage?
	let secondarySkinImage: UIImage?
	let buddyImage: UIImage?
	let mapImage: UIImage?
	let topAgentImages: [(String, UIImage)]
	let vpIcon: UIImage?
	let rpIcon: UIImage?
	let kcIcon: UIImage?
	var clipCorners: Bool = true
	
	private let badgeIconColor = Color(red: 0.98, green: 0.95, blue: 0.80)
	
	private var tileCornerRadius: CGFloat {
		switch design.tileStyle {
		case .softRounded, .outline: return 14
		case .tacticalSharp: return 4
		case .minimalist: return 10
		}
	}
	
	private var fontDesign: Font.Design {
		switch design.typography {
		case .modern: return .rounded
		case .mono: return .monospaced
		case .editorial: return .serif
		}
	}
	
	var body: some View {
		VStack(alignment: design.layoutMode == .centered ? .center : .leading, spacing: 11) {
			if design.layoutMode == .poster {
				posterBodyLayout
			} else {
				headerSection
				
				let trimmedTag = design.customTagline.trimmingCharacters(in: .whitespacesAndNewlines)
				if !trimmedTag.isEmpty {
					Text(trimmedTag)
						.font(.system(size: 11.5, weight: .semibold, design: fontDesign))
						.foregroundStyle(.white.opacity(Double(0.84)))
						.lineLimit(2)
						.frame(maxWidth: .infinity, alignment: design.layoutMode == .centered ? .center : .leading)
				}
				
				ForEach(orderedVisibleBlocks) { block in
					blockView(for: block)
				}
			}
			
			if design.ratio == .story {
				Spacer(minLength: 12)
			}
			
			footerView
		}
		.padding(18)
		.frame(minHeight: design.ratio == .story ? 620 : nil, alignment: .top)
		.background { cardBackground }
		.modifier(ShareCardChromeModifier(clipCorners: clipCorners))
		.overlay { borderOverlay }
	}
	
	private var orderedVisibleBlocks: [ProfileStudioBlock] {
		design.blockOrder + ProfileStudioBlock.allCases.filter { !design.blockOrder.contains($0) }
	}
	
	private func isCanvasBlockActive(_ block: ProfileStudioBlock) -> Bool {
		switch block {
		case .badges: return !design.badges.isEmpty
		case .ranks: return design.showCurrentRank || design.showPeakRank || design.showTargetRank
		case .agent: return design.showFavoriteAgent && data.favoriteAgentName != nil
		case .skins:
			return (design.skinMode == .single && data.favoriteSkinName != nil)
				|| (design.skinMode == .dual && (data.favoriteSkinName != nil || data.secondarySkinName != nil))
		case .buddy: return buddyImage != nil || buddyName != nil
		case .crosshair: return crosshair != nil
		case .map: return mapName != nil
		case .performance: return design.showPerformance && data.rankedPerformance != nil
		case .recentForm:
			return (design.showRecentForm && !(data.rankedPerformance?.recentWins.isEmpty ?? true))
				|| (design.showTopAgents && !topAgentImages.isEmpty)
		case .stats: return design.showActStats || design.showCareerTotals
		case .currencies: return design.showCurrencies && wallet != nil
		case .collection: return design.collectionMode != .none && collection != nil
		}
	}
	
	private var posterBodyLayout: some View {
		let active = orderedVisibleBlocks.filter { isCanvasBlockActive($0) }
		let compactCandidates: Set<ProfileStudioBlock> = [.badges, .ranks, .agent, .crosshair, .map, .buddy]
		let rightColumnBlocks = Array(active.filter { compactCandidates.contains($0) }.prefix(3))
		let rightSet = Set(rightColumnBlocks)
		let bottomFullWidthBlocks = active.filter { !rightSet.contains($0) }
		
		return VStack(alignment: .leading, spacing: 10) {
			HStack(alignment: .top, spacing: 12) {
				posterLeftColumn
				
				VStack(alignment: .leading, spacing: 9) {
					let trimmedTag = design.customTagline.trimmingCharacters(in: .whitespacesAndNewlines)
					if !trimmedTag.isEmpty {
						Text(trimmedTag)
							.font(.system(size: 11, weight: .semibold, design: fontDesign))
							.foregroundStyle(.white.opacity(Double(0.84)))
							.lineLimit(2)
					}
					
					ForEach(rightColumnBlocks) { block in
						blockView(for: block, inNarrowColumn: true)
					}
				}
				.frame(maxWidth: .infinity, alignment: .topLeading)
			}
			.fixedSize(horizontal: false, vertical: true)
			
			ForEach(bottomFullWidthBlocks) { block in
				blockView(for: block, inNarrowColumn: false)
			}
		}
	}
	
	private var posterLeftColumn: some View {
		ZStack(alignment: .bottomLeading) {
			Color.clear
				.frame(width: 124)
				.frame(maxHeight: .infinity)
				.overlay {
					if let img = largeCardImage ?? smallCardImage {
						Image(uiImage: img)
							.resizable()
							.scaledToFill()
					} else {
						ZStack {
							Color(red: 0.16, green: 0.18, blue: 0.24)
							Image(systemName: "person.fill")
								.font(.system(size: 40))
								.foregroundStyle(.white.opacity(Double(0.45)))
						}
					}
				}
				.clipped()
			
			LinearGradient(
				colors: [Color.clear, Color.black.opacity(Double(0.88))],
				startPoint: .center,
				endPoint: .bottom
			)
			
			VStack(alignment: .leading, spacing: 3) {
				if design.showLevelAndTitle && data.accountLevel > 0 {
					HStack {
						Spacer()
						Text("LVL \(data.accountLevel)")
							.font(.system(size: 9, weight: .bold, design: fontDesign))
							.monospacedDigit()
							.foregroundStyle(.white)
							.padding(.horizontal, 7)
							.padding(.vertical, 3)
							.background(.black.opacity(Double(0.55)), in: Capsule())
					}
				}
				Spacer(minLength: 0)
				if let gameName = data.gameName {
					Text(AppSettings.isStreamerModeEnabled ? "•••••" : gameName)
						.font(.system(size: 15.5, weight: .heavy, design: fontDesign))
						.foregroundStyle(.white)
						.lineLimit(1)
						.minimumScaleFactor(0.7)
					if AppSettings.isStreamerModeEnabled {
						Text(verbatim: "#••••")
							.font(.system(size: 10.5, weight: .semibold, design: fontDesign))
							.foregroundStyle(.white.opacity(Double(0.65)))
							.lineLimit(1)
					} else if let tag = data.tagLine, !tag.isEmpty {
						Text("#\(tag)")
							.font(.system(size: 10.5, weight: .semibold, design: fontDesign))
							.foregroundStyle(.white.opacity(Double(0.65)))
							.lineLimit(1)
					}
				} else {
					Text("VALORANT")
						.font(.system(size: 15, weight: .heavy, design: fontDesign))
						.foregroundStyle(.white)
				}
				if design.showLevelAndTitle, let title = data.titleText, !title.isEmpty {
					Text(title)
						.font(.system(size: 10, weight: .medium, design: fontDesign))
						.foregroundStyle(.white.opacity(Double(0.75)))
						.lineLimit(1)
				}
			}
			.padding(10)
		}
		.frame(width: 124)
		.frame(minHeight: 220, maxHeight: .infinity)
		.clipShape(RoundedRectangle(cornerRadius: tileCornerRadius, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: tileCornerRadius, style: .continuous)
				.stroke(.white.opacity(Double(0.14)), lineWidth: 1)
		}
	}
	
	// MARK: - Themes & Borders
	
	@ViewBuilder
	private var cardBackground: some View {
		switch design.cardTheme {
		case .tactical:
			ShareCardBackdrop(glowOverride: glowColor)
		case .dualGlow:
			ZStack {
				ShareCardBackdrop.baseColor
				if glowColor != .clear {
					RadialGradient(
						colors: [glowColor.opacity(Double(0.30)), .clear],
						center: .topTrailing,
						startRadius: 10,
						endRadius: 240
					)
					RadialGradient(
						colors: [agentGradientColor.opacity(Double(0.22)), .clear],
						center: .bottomLeading,
						startRadius: 10,
						endRadius: 240
					)
				}
			}
		case .blurredBanner:
			ZStack {
				ShareCardBackdrop.baseColor
				if let bg = wideCardImage ?? smallCardImage {
					Color.clear
						.overlay {
							Image(uiImage: bg)
								.resizable()
								.scaledToFill()
								.blur(radius: CGFloat(design.backdropBlur))
								.scaleEffect(1.18)
						}
						.clipped()
						.opacity(design.backdropOpacity)
				}
				LinearGradient(
					colors: [Color.black.opacity(Double(0.40)), Color.black.opacity(Double(0.82))],
					startPoint: .top,
					endPoint: .bottom
				)
			}
		case .luminous:
			let primaryTint = glowColor == .clear ? agentGradientColor : glowColor
			ZStack {
				LinearGradient(
					colors: [
						primaryTint.opacity(Double(0.55)),
						Color(red: 0.16, green: 0.19, blue: 0.30),
						agentGradientColor.opacity(Double(0.42))
					],
					startPoint: .topLeading,
					endPoint: .bottomTrailing
				)
				RadialGradient(
					colors: [.white.opacity(Double(0.18)), .clear],
					center: .topTrailing,
					startRadius: 10,
					endRadius: 260
				)
			}
		case .tacticalGrid:
			ZStack {
				ShareCardBackdrop(glowOverride: glowColor)
				Canvas { context, size in
					let step: CGFloat = 22
					var path = Path()
					var x: CGFloat = 0
					while x <= size.width {
						path.move(to: CGPoint(x: x, y: 0))
						path.addLine(to: CGPoint(x: x, y: size.height))
						x += step
					}
					var y: CGFloat = 0
					while y <= size.height {
						path.move(to: CGPoint(x: 0, y: y))
						path.addLine(to: CGPoint(x: size.width, y: y))
						y += step
					}
					context.stroke(path, with: .color(.white.opacity(Double(0.045))), lineWidth: 0.7)
				}
			}
		case .scanlines:
			ZStack {
				ShareCardBackdrop(glowOverride: glowColor)
				Canvas { context, size in
					var path = Path()
					var y: CGFloat = 0
					while y <= size.height {
						path.move(to: CGPoint(x: 0, y: y))
						path.addLine(to: CGPoint(x: size.width, y: y))
						y += 4
					}
					context.stroke(path, with: .color(.black.opacity(Double(0.24))), lineWidth: 1.5)
				}
			}
		case .frostedGlass:
			ZStack {
				Color(red: 0.10, green: 0.11, blue: 0.15)
				LinearGradient(
					colors: [Color.white.opacity(Double(0.10)), Color.white.opacity(Double(0.02))],
					startPoint: .topLeading,
					endPoint: .bottomTrailing
				)
				if glowColor != .clear {
					RadialGradient(
						colors: [glowColor.opacity(Double(0.28)), .clear],
						center: .topTrailing,
						startRadius: 10,
						endRadius: 260
					)
				}
			}
		}
	}
	
	@ViewBuilder
	private var borderOverlay: some View {
		let accent = glowColor == .clear ? data.currentRankColor : glowColor
		let radius: CGFloat = clipCorners ? 24 : 0
		switch design.borderStyle {
		case .none:
			EmptyView()
		case .hairline:
			if clipCorners {
				RoundedRectangle(cornerRadius: radius, style: .continuous)
					.strokeBorder(Color.white.opacity(Double(0.10)), lineWidth: 1)
			}
		case .doubleTactical:
			RoundedRectangle(cornerRadius: radius, style: .continuous)
				.strokeBorder(accent.opacity(Double(0.45)), lineWidth: 1)
				.padding(4)
		case .neonGlow:
			RoundedRectangle(cornerRadius: radius, style: .continuous)
				.strokeBorder(accent.opacity(Double(0.75)), lineWidth: 1.5)
		}
	}
	
	// MARK: - Header
	
	@ViewBuilder
	private var headerSection: some View {
		switch design.layoutMode {
		case .banner:
			ZStack(alignment: .bottomLeading) {
				Color.clear
					.frame(height: 104)
					.overlay {
						if let img = wideCardImage ?? smallCardImage {
							Image(uiImage: img).resizable().scaledToFill()
						}
					}
					.clipped()
				LinearGradient(colors: [.clear, Color.black.opacity(Double(0.84))], startPoint: .top, endPoint: .bottom)
				VStack(alignment: .leading, spacing: 4) {
					if design.showLevelAndTitle && data.accountLevel > 0 {
						HStack {
							Spacer()
							Text("LVL \(data.accountLevel)")
								.font(.system(size: 10, weight: .bold, design: fontDesign))
								.monospacedDigit()
								.foregroundStyle(.white)
								.padding(.horizontal, 8)
								.padding(.vertical, 3)
								.background(.black.opacity(Double(0.55)), in: Capsule())
						}
					}
					Spacer(minLength: 0)
					playerNameRow(fontSize: 19)
					if design.showLevelAndTitle, let title = data.titleText, !title.isEmpty {
						Text(title)
							.font(.system(size: 11.5, weight: .medium, design: fontDesign))
							.foregroundStyle(.white.opacity(Double(0.75)))
							.lineLimit(1)
					}
				}
				.padding(12)
			}
			.frame(height: 104)
			.clipShape(RoundedRectangle(cornerRadius: tileCornerRadius, style: .continuous))
			
		case .poster:
			HStack(spacing: 12) {
				Color.clear
					.frame(width: 72, height: 100)
					.overlay {
						if let img = largeCardImage ?? smallCardImage {
							Image(uiImage: img).resizable().scaledToFill()
						}
					}
					.clipShape(RoundedRectangle(cornerRadius: tileCornerRadius, style: .continuous))
				identityHeader(centered: false)
			}
			
		case .compact:
			HStack(spacing: 12) {
				Color.clear
					.frame(width: 52, height: 52)
					.overlay {
						if let smallCardImage { Image(uiImage: smallCardImage).resizable().scaledToFill() }
					}
					.clipShape(RoundedRectangle(cornerRadius: tileCornerRadius, style: .continuous))
				identityHeader(centered: false)
			}
			
		case .centered:
			VStack(spacing: 8) {
				if let smallCardImage {
					Color.clear
						.frame(width: 62, height: 62)
						.overlay { Image(uiImage: smallCardImage).resizable().scaledToFill() }
						.clipShape(Circle())
						.overlay(Circle().stroke(Color.white.opacity(Double(0.18)), lineWidth: 1.5))
				}
				identityHeader(centered: true)
			}
			.frame(maxWidth: .infinity)
			
		case .minimal:
			identityHeader(centered: false)
		}
	}
	
	@ViewBuilder
	private func identityHeader(centered: Bool) -> some View {
		if centered {
			VStack(spacing: 3) {
				playerNameRow(fontSize: 20)
				if design.showLevelAndTitle {
					HStack(spacing: 6) {
						if let title = data.titleText, !title.isEmpty {
							Text(title)
								.font(.system(size: 11.5, weight: .medium, design: fontDesign))
								.foregroundStyle(.white.opacity(Double(0.65)))
						}
						if data.accountLevel > 0 {
							Text("• LVL \(data.accountLevel)")
								.font(.system(size: 11, weight: .bold, design: fontDesign))
								.foregroundStyle(.white.opacity(Double(0.55)))
						}
					}
				}
			}
		} else {
			HStack(alignment: .top, spacing: 8) {
				VStack(alignment: .leading, spacing: 3) {
					Text("PLAYER PROFILE")
						.font(.system(size: 9.5, weight: .semibold, design: fontDesign))
						.tracking(1.1)
						.foregroundStyle(.white.opacity(Double(0.45)))
					playerNameRow(fontSize: 19)
					if design.showLevelAndTitle, let title = data.titleText, !title.isEmpty {
						Text(title)
							.font(.system(size: 12, weight: .medium, design: fontDesign))
							.foregroundStyle(.white.opacity(Double(0.62)))
							.lineLimit(1)
					}
				}
				Spacer(minLength: 4)
				if design.showLevelAndTitle && data.accountLevel > 0 {
					VStack(alignment: .trailing, spacing: 1) {
						Text("\(data.accountLevel)")
							.font(.system(size: 18, weight: .heavy, design: fontDesign))
							.monospacedDigit()
							.foregroundStyle(.white)
						Text("LEVEL")
							.font(.system(size: 9, weight: .semibold, design: fontDesign))
							.tracking(0.8)
							.foregroundStyle(.white.opacity(Double(0.45)))
					}
				}
			}
		}
	}
	
	@ViewBuilder
	private func playerNameRow(fontSize: CGFloat) -> some View {
		if let gameName = data.gameName {
			HStack(spacing: 4) {
				Text(AppSettings.isStreamerModeEnabled ? "•••••" : gameName)
					.font(.system(size: fontSize, weight: .heavy, design: fontDesign))
					.foregroundStyle(.white)
				if AppSettings.isStreamerModeEnabled {
					Text(verbatim: "#••••")
						.font(.system(size: fontSize, weight: .medium, design: fontDesign))
						.foregroundStyle(.white.opacity(Double(0.5)))
				} else if let tag = data.tagLine, !tag.isEmpty {
					Text("#\(tag)")
						.font(.system(size: fontSize, weight: .medium, design: fontDesign))
						.foregroundStyle(.white.opacity(Double(0.5)))
				}
			}
			.lineLimit(1)
			.minimumScaleFactor(0.75)
		} else {
			Text("VALORANT Player")
				.font(.system(size: fontSize - 1, weight: .heavy, design: fontDesign))
				.foregroundStyle(.white)
		}
	}
	
	// MARK: - Reorderable Blocks
	
	@ViewBuilder
	private func blockView(for block: ProfileStudioBlock, inNarrowColumn: Bool = false) -> some View {
		switch block {
		case .badges:
			if !design.badges.isEmpty { badgesStrip }
		case .ranks:
			if design.showCurrentRank || design.showPeakRank || design.showTargetRank {
				ranksSection(stackVertically: inNarrowColumn)
			}
		case .agent:
			if design.showFavoriteAgent, let agentName = data.favoriteAgentName {
				switch design.agentStyle {
				case .encyclopedia, .brightPortrait, .encyclopediaGradient:
					encyclopediaAgentHero(
						name: agentName,
						role: data.favoriteAgentRole,
						style: design.agentStyle,
						inNarrowColumn: inNarrowColumn
					)
				case .compact:
					compactAgentBlock(name: agentName, role: data.favoriteAgentRole)
				}
			}
		case .skins:
			if design.skinMode == .single, let skinName = data.favoriteSkinName {
				skinBlock(label: "FAVORITE SKIN", name: skinName, image: skinImage, height: 38, showBuddy: true)
			} else if design.skinMode == .dual, (data.favoriteSkinName != nil || data.secondarySkinName != nil) {
				HStack(spacing: 10) {
					if let skinName = data.favoriteSkinName {
						skinBlock(label: "PRIMARY", name: skinName, image: skinImage, height: 30, showBuddy: true)
					}
					if let secName = data.secondarySkinName {
						skinBlock(label: "SECONDARY", name: secName, image: secondarySkinImage, height: 30, showBuddy: false)
					}
				}
				.fixedSize(horizontal: false, vertical: true)
			}
		case .buddy:
			if buddyImage != nil || buddyName != nil {
				buddyBlock
			}
		case .crosshair:
			if let crosshair {
				crosshairBlock(crosshair)
			}
		case .map:
			if let mapName {
				favoriteMapBlock(name: mapName)
			}
		case .performance:
			if design.showPerformance, let perf = data.rankedPerformance {
				performanceStrip(perf)
			}
		case .recentForm:
			if (design.showRecentForm && !(data.rankedPerformance?.recentWins.isEmpty ?? true)) || (design.showTopAgents && !topAgentImages.isEmpty) {
				formAndTopAgentsRow
			}
		case .stats:
			if design.showActStats || design.showCareerTotals {
				statsSection
			}
		case .currencies:
			if design.showCurrencies, let wallet {
				currenciesRow(wallet)
			}
		case .collection:
			if design.collectionMode == .summary, let collection {
				collectionSummaryStrip(collection)
			} else if design.collectionMode == .rarity, let collection {
				collectionRarityCard(collection)
			}
		}
	}
	
	private var buddyBlock: some View {
		HStack(spacing: 12) {
			if let buddyImage {
				Image(uiImage: buddyImage)
					.resizable()
					.scaledToFit()
					.frame(width: 34, height: 34)
			}
			VStack(alignment: .leading, spacing: 2) {
				Text("GUN BUDDY")
					.font(.system(size: 8, weight: .bold, design: fontDesign))
					.tracking(0.8)
					.foregroundStyle(.white.opacity(Double(0.45)))
				if let buddyName {
					Text(buddyName)
						.font(.system(size: 13.5, weight: .bold, design: fontDesign))
						.foregroundStyle(.white)
						.lineLimit(1)
						.minimumScaleFactor(0.7)
				}
			}
			Spacer()
		}
		.padding(.horizontal, 12)
		.padding(.vertical, 9)
		.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
	}
	
	private func collectionSummaryStrip(_ summary: CollectionCardSummary) -> some View {
		HStack(spacing: 0) {
			statCol("\(summary.totalSkins)", "SKINS")
			Divider().frame(height: 24).overlay(.white.opacity(Double(0.1)))
			statCol("\(summary.agentsCount)", "AGENTS")
			Divider().frame(height: 24).overlay(.white.opacity(Double(0.1)))
			statCol("\(summary.cardsCount)", "CARDS")
			Divider().frame(height: 24).overlay(.white.opacity(Double(0.1)))
			statCol("\(summary.spraysCount)", "SPRAYS")
		}
		.padding(.vertical, 10)
		.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
	}
	
	private func collectionRarityCard(_ summary: CollectionCardSummary) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			HStack {
				Text("SKIN COLLECTION")
					.font(.system(size: 8.5, weight: .bold, design: fontDesign))
					.tracking(0.8)
					.foregroundStyle(.white.opacity(Double(0.45)))
				Spacer()
				Text("\(summary.totalSkins) Total")
					.font(.system(size: 10.5, weight: .bold, design: fontDesign))
					.foregroundStyle(.white.opacity(Double(0.7)))
			}
			
			HStack(spacing: 6) {
				ForEach(SkinRarityTier.allCases) { tier in
					let count = summary.countsByTier[tier, default: 0]
					VStack(spacing: 2) {
						Text("\(count)")
							.font(.system(size: 14, weight: .bold, design: fontDesign))
							.monospacedDigit()
							.foregroundStyle(tier.accentColor)
						Text(tier.title)
							.font(.system(size: 7.5, weight: .bold, design: fontDesign))
							.foregroundStyle(.white.opacity(Double(0.5)))
							.lineLimit(1)
							.minimumScaleFactor(0.7)
					}
					.frame(maxWidth: .infinity)
				}
			}
		}
		.padding(.horizontal, 12)
		.padding(.vertical, 12)
		.frame(maxWidth: .infinity)
		.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
	}
	
	private func rankIconView(_ image: UIImage?, fallback: String, size: CGFloat) -> some View {
		Group {
			if let image {
				Image(uiImage: image).resizable().scaledToFit()
			} else {
				Image(systemName: fallback).font(.system(size: size * 0.62)).foregroundStyle(badgeIconColor)
			}
		}
		.frame(width: size, height: size)
	}
	
	// MARK: - Block Implementations
	
	private var badgesStrip: some View {
		StudioFlowLayout(spacing: 6) {
			ForEach(design.badges.prefix(4)) { badge in
				let c = Color(rgbaHex: badge.hexColor) ?? .white
				HStack(spacing: 5) {
					Image(systemName: badge.icon)
						.font(.system(size: 9.5, weight: .bold))
						.foregroundStyle(c)
					Text(badge.text)
						.font(.system(size: 10.5, weight: .bold, design: fontDesign))
						.foregroundStyle(.white)
						.lineLimit(1)
						.minimumScaleFactor(0.75)
				}
				.padding(.horizontal, 9)
				.padding(.vertical, 5)
				.background(c.opacity(Double(0.16)), in: Capsule())
				.overlay(Capsule().stroke(c.opacity(Double(0.45)), lineWidth: 1))
			}
		}
		.frame(maxWidth: .infinity, alignment: design.layoutMode == .centered ? .center : .leading)
	}
	
	@ViewBuilder
	private func ranksSection(stackVertically: Bool) -> some View {
		let tiles: [(LocalizedStringKey, String, Color, UIImage?, String, Int?)] = {
			var list: [(LocalizedStringKey, String, Color, UIImage?, String, Int?)] = []
			if design.showCurrentRank {
				list.append(("CURRENT", data.currentRankName, data.currentRankColor, currentRankImage, "chart.xyaxis.line", data.currentRR))
			}
			if design.showPeakRank {
				list.append(("PEAK", data.peakRankName, data.peakRankColor, peakRankImage, "medal.fill", nil))
			}
			if design.showTargetRank {
				list.append(("TARGET", data.targetRankName, data.targetRankColor, targetRankImage, "target", nil))
			}
			return list
		}()
		
		if stackVertically {
			VStack(spacing: 7) {
				ForEach(Array(tiles.enumerated()), id: \.offset) { _, tile in
					rankMiniTile(tile)
				}
			}
		} else if tiles.count == 2 {
			HStack(spacing: 10) {
				rankMiniTile(tiles[0])
				rankMiniTile(tiles[1])
			}
			.fixedSize(horizontal: false, vertical: true)
		} else if tiles.count == 3 {
			VStack(spacing: 10) {
				HStack(spacing: 10) {
					rankMiniTile(tiles[0])
					rankMiniTile(tiles[1])
				}
				.fixedSize(horizontal: false, vertical: true)
				rankMiniTile(tiles[2])
			}
		} else if let only = tiles.first {
			rankMiniTile(only)
		}
	}
	
	private func rankMiniTile(_ info: (label: LocalizedStringKey, name: String, color: Color, image: UIImage?, fallback: String, rr: Int?)) -> some View {
		HStack(spacing: 8) {
			Group {
				if let img = info.image {
					Image(uiImage: img).resizable().scaledToFit()
				} else {
					Image(systemName: info.fallback).font(.system(size: 16)).foregroundStyle(badgeIconColor)
				}
			}
			.frame(width: 26, height: 26)
			
			VStack(alignment: .leading, spacing: 2) {
				Text(info.label)
					.font(.system(size: 8.5, weight: .bold, design: fontDesign))
					.tracking(0.8)
					.foregroundStyle(.white.opacity(Double(0.45)))
					.lineLimit(1)
					.minimumScaleFactor(0.6)
				Text(info.name)
					.font(.system(size: 13.5, weight: .bold, design: fontDesign))
					.foregroundStyle(info.color)
					.lineLimit(1)
					.minimumScaleFactor(0.55)
				if let rr = info.rr {
					VStack(alignment: .leading, spacing: 3) {
						Text("\(rr) RR")
							.font(.system(size: 10.5, weight: .semibold, design: fontDesign))
							.monospacedDigit()
							.foregroundStyle(.white.opacity(Double(0.65)))
							.lineLimit(1)
							.minimumScaleFactor(0.7)
						ZStack(alignment: .leading) {
							Capsule()
								.fill(.white.opacity(Double(0.12)))
							HorizontalFillCapsuleShape(
								fraction: Double(min(max(rr, 0), 100)) / Double(100),
								minWidth: 4
							)
							.fill(info.color)
						}
						.frame(height: 3.5)
					}
				}
			}
			Spacer(minLength: 0)
		}
		.padding(.horizontal, 10)
		.padding(.vertical, 8)
		.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
		.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
	}
	
	private func encyclopediaAgentHero(
		name: String,
		role: String?,
		height: CGFloat = 118,
		style: ProfileStudioAgentStyle = .encyclopedia,
		inNarrowColumn: Bool = false
	) -> some View {
		let isBright = style == .brightPortrait
		let isAgentGradient = style == .encyclopediaGradient
		let useLightTextChrome = isBright || isAgentGradient
		
		return ZStack(alignment: .bottomLeading) {
			if isAgentGradient {
				if !agentGradientColors.isEmpty {
					OKLCHGradient.linearGradient(
						colors: agentGradientColors,
						smoothing: Double(0.28),
						startPoint: .top,
						endPoint: .bottom
					)
				} else {
					OKLCHGradient.linearGradient(
						colors: [agentGradientColor, agentGradientColor.opacity(Double(0.45))],
						startPoint: .top,
						endPoint: .bottom
					)
				}
			} else if isBright {
				OKLCHGradient.linearGradient(
					colors: [
						agentGradientColor.opacity(Double(0.82)),
						agentGradientColor.opacity(Double(0.44)),
						Color(red: 0.16, green: 0.18, blue: 0.28).opacity(Double(0.88))
					],
					smoothing: Double(0.22),
					startPoint: .topLeading,
					endPoint: .bottomTrailing
				)
				RadialGradient(
					colors: [.white.opacity(Double(0.28)), .clear],
					center: .trailing,
					startRadius: 5,
					endRadius: 130
				)
			} else {
				LinearGradient(
					colors: [agentGradientColor.opacity(Double(0.35)), Color.black.opacity(Double(0.55))],
					startPoint: .topLeading,
					endPoint: .bottomTrailing
				)
			}
			
			if let agentBackgroundImage {
				Color.clear
					.frame(height: height)
					.overlay(alignment: .trailing) {
						Image(uiImage: agentBackgroundImage)
							.resizable()
							.scaledToFit()
							.opacity(Double(useLightTextChrome ? 0.32 : 0.28))
					}
					.clipped()
			}
			
			if let agentFullPortrait {
				Color.clear
					.frame(height: height)
					.overlay(alignment: .trailing) {
						Image(uiImage: agentFullPortrait)
							.resizable()
							.scaledToFill()
							.frame(width: inNarrowColumn ? 116 : 150, height: height + 22, alignment: .top)
							.offset(x: 8, y: 12)
					}
					.clipped()
			}
			
			LinearGradient(
				colors: [
					isBright
						? agentGradientColor.opacity(Double(0.42))
						: (isAgentGradient ? Color.black.opacity(Double(0.42)) : Color.black.opacity(Double(0.75))),
					.clear
				],
				startPoint: .leading,
				endPoint: .trailing
			)
			
			VStack(alignment: .leading, spacing: 3) {
				Text("MAIN AGENT")
					.font(.system(size: 8.5, weight: .bold, design: fontDesign))
					.tracking(1.0)
					.foregroundStyle(.white.opacity(Double(useLightTextChrome ? 0.85 : 0.60)))
					.lineLimit(1)
					.minimumScaleFactor(0.7)
				Text(name.uppercased())
					.font(.system(size: inNarrowColumn ? 18 : 20, weight: .black, design: fontDesign))
					.foregroundStyle(.white)
					.lineLimit(1)
					.minimumScaleFactor(0.65)
					.shadow(color: .black.opacity(Double(useLightTextChrome ? 0.45 : 0.0)), radius: 4, y: 1)
				if let role {
					Text(role)
						.font(.system(size: 11, weight: .semibold, design: fontDesign))
						.foregroundStyle(useLightTextChrome ? .white.opacity(Double(0.92)) : agentGradientColor)
						.lineLimit(1)
						.minimumScaleFactor(0.7)
				}
			}
			.padding(inNarrowColumn ? 11 : 14)
		}
		.frame(height: height)
		.clipShape(RoundedRectangle(cornerRadius: tileCornerRadius, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: tileCornerRadius, style: .continuous)
				.stroke(agentGradientColor.opacity(Double(useLightTextChrome ? 0.65 : 0.35)), lineWidth: useLightTextChrome ? 1.2 : 1)
		}
	}
	
	private func compactAgentBlock(name: String, role: String?) -> some View {
		HStack(spacing: 10) {
			Color.clear
				.frame(width: 34, height: 34)
				.overlay {
					if let agentImage { Image(uiImage: agentImage).resizable().scaledToFill() }
				}
				.background(Color.white.opacity(Double(0.06)), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
				.clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
			
			VStack(alignment: .leading, spacing: 1) {
				Text("MAIN AGENT")
					.font(.system(size: 8, weight: .bold, design: fontDesign))
					.tracking(0.8)
					.foregroundStyle(.white.opacity(Double(0.45)))
					.lineLimit(1)
				Text(name)
					.font(.system(size: 13.5, weight: .bold, design: fontDesign))
					.foregroundStyle(.white)
					.lineLimit(1)
					.minimumScaleFactor(0.7)
			}
			Spacer(minLength: 4)
			if let role {
				Text(role)
					.font(.system(size: 11, weight: .medium, design: fontDesign))
					.foregroundStyle(.white.opacity(Double(0.55)))
					.lineLimit(1)
					.minimumScaleFactor(0.7)
			}
		}
		.padding(.horizontal, 12)
		.padding(.vertical, 9)
		.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
	}
	
	private func skinBlock(label: LocalizedStringKey, name: String, image: UIImage?, height: CGFloat, showBuddy: Bool) -> some View {
		VStack(alignment: .leading, spacing: 5) {
			HStack {
				Text(label)
					.font(.system(size: 8, weight: .bold, design: fontDesign))
					.tracking(0.8)
					.foregroundStyle(.white.opacity(Double(0.45)))
				Spacer()
				if showBuddy, let buddyImage {
					Image(uiImage: buddyImage)
						.resizable()
						.scaledToFit()
						.frame(width: 18, height: 18)
				}
			}
			if let image {
				Color.clear
					.frame(height: height)
					.overlay { Image(uiImage: image).resizable().scaledToFit() }
					.clipped()
			}
			Text(name)
				.font(.system(size: 12, weight: .bold, design: fontDesign))
				.foregroundStyle(.white)
				.lineLimit(1)
				.minimumScaleFactor(0.7)
		}
		.padding(.horizontal, 11)
		.padding(.vertical, 8)
		.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
		.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
	}
	
	private func crosshairBlock(_ profile: CrosshairProfile) -> some View {
		HStack(spacing: 12) {
			CrosshairCanvasView(layer: profile.primary, scale: 1.8)
				.frame(width: 44, height: 44)
				.background(Color.black.opacity(Double(0.45)), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
				.overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(.white.opacity(Double(0.10)), lineWidth: 1))
			
			VStack(alignment: .leading, spacing: 2) {
				Text("CROSSHAIR")
					.font(.system(size: 8, weight: .bold, design: fontDesign))
					.tracking(0.8)
					.foregroundStyle(.white.opacity(Double(0.45)))
				Text(profile.name)
					.font(.system(size: 13.5, weight: .bold, design: fontDesign))
					.foregroundStyle(.white)
					.lineLimit(1)
					.minimumScaleFactor(0.7)
				if design.showCrosshairCode && !profile.shareCode.isEmpty {
					Text(profile.shareCode)
						.font(.system(size: 9.5, weight: .medium, design: .monospaced))
						.foregroundStyle(.white.opacity(Double(0.55)))
						.lineLimit(1)
						.truncationMode(.middle)
				}
			}
			Spacer()
			Image(systemName: "scope")
				.font(.caption)
				.foregroundStyle(.white.opacity(Double(0.35)))
		}
		.padding(.horizontal, 12)
		.padding(.vertical, 8)
		.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
	}
	
	private func favoriteMapBlock(name: String, height: CGFloat = 46) -> some View {
		ZStack(alignment: .leading) {
			if let mapImage {
				Color.clear
					.frame(height: height)
					.overlay { Image(uiImage: mapImage).resizable().scaledToFill() }
					.clipped()
					.opacity(Double(0.45))
			}
			LinearGradient(colors: [Color.black.opacity(Double(0.78)), .clear], startPoint: .leading, endPoint: .trailing)
			HStack {
				VStack(alignment: .leading, spacing: 1) {
					Text("FAVORITE MAP")
						.font(.system(size: 8, weight: .bold, design: fontDesign))
						.tracking(0.8)
						.foregroundStyle(.white.opacity(Double(0.55)))
					Text(name)
						.font(.system(size: 14, weight: .bold, design: fontDesign))
						.foregroundStyle(.white)
						.lineLimit(1)
						.minimumScaleFactor(0.7)
				}
				Spacer()
				Image(systemName: "map.fill")
					.font(.caption)
					.foregroundStyle(.white.opacity(Double(0.55)))
			}
			.padding(.horizontal, 12)
		}
		.frame(height: height)
		.clipShape(RoundedRectangle(cornerRadius: tileCornerRadius, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: tileCornerRadius, style: .continuous)
				.stroke(.white.opacity(Double(0.10)), lineWidth: 1)
		}
	}
	
	private func performanceStrip(_ perf: ProfileRankedPerformance) -> some View {
		HStack(spacing: 0) {
			statCol(String(format: "%.2f", perf.kdRatio), "K/D")
			Divider().frame(height: 24).overlay(.white.opacity(Double(0.1)))
			statCol("\(perf.hsPercent)%", "HS %")
			Divider().frame(height: 24).overlay(.white.opacity(Double(0.1)))
			statCol("\(perf.acs)", "AVG ACS")
		}
		.padding(.vertical, 10)
		.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
	}
	
	private var formAndTopAgentsRow: some View {
		HStack(spacing: 10) {
			if design.showRecentForm, let wins = data.rankedPerformance?.recentWins, !wins.isEmpty {
				VStack(alignment: .leading, spacing: 6) {
					Text("RECENT FORM")
						.font(.system(size: 8, weight: .bold, design: fontDesign))
						.tracking(0.8)
						.foregroundStyle(.white.opacity(Double(0.45)))
					HStack(spacing: 4) {
						ForEach(Array(wins.suffix(5).enumerated()), id: \.offset) { _, won in
							Text(won ? LocalizedStringKey("W") : LocalizedStringKey("L"))
								.font(.system(size: 9.5, weight: .heavy, design: fontDesign))
								.foregroundStyle(.white)
								.frame(width: 20, height: 20)
								.background((won ? Color.valorantPositive : Color.valorantRed).opacity(Double(0.85)), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
						}
					}
				}
				.padding(10)
				.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
				.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
			}
			
			if design.showTopAgents && !topAgentImages.isEmpty {
				VStack(alignment: .leading, spacing: 6) {
					Text("TOP AGENTS")
						.font(.system(size: 8, weight: .bold, design: fontDesign))
						.tracking(0.8)
						.foregroundStyle(.white.opacity(Double(0.45)))
					HStack(spacing: 6) {
						ForEach(Array(topAgentImages.prefix(3).enumerated()), id: \.offset) { _, item in
							Image(uiImage: item.1)
								.resizable()
								.scaledToFill()
								.frame(width: 24, height: 24)
								.background(Color.white.opacity(Double(0.06)), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
								.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
						}
					}
				}
				.padding(10)
				.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
				.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
			}
		}
		.fixedSize(horizontal: false, vertical: true)
	}
	
	private var statsSection: some View {
		HStack(spacing: 0) {
			if design.showActStats {
				statCol("\(data.displayGames)", "ACT GAMES")
				Divider().frame(height: 24).overlay(.white.opacity(Double(0.1)))
				statCol("\(data.displayWinRatePercent)%", "ACT WR")
			}
			if design.showActStats && design.showCareerTotals {
				Divider().frame(height: 24).overlay(.white.opacity(Double(0.1)))
			}
			if design.showCareerTotals {
				statCol("\(data.lifetimeWins)", "CAREER WINS")
				Divider().frame(height: 24).overlay(.white.opacity(Double(0.1)))
				statCol("\(data.lifetimeWinRatePercent)%", "CAREER WR")
			}
		}
		.padding(.vertical, 10)
		.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
	}
	
	@ViewBuilder
	private func currenciesRow(_ wallet: StoreWallet) -> some View {
		let items: [(String, Int, UIImage?)] = {
			var res: [(String, Int, UIImage?)] = []
			if design.showVP { res.append(("VP", wallet[.valorantPoints], vpIcon)) }
			if design.showRP { res.append(("RP", wallet[.radianitePoints], rpIcon)) }
			if design.showKC { res.append(("KC", wallet[.kingdomCredits], kcIcon)) }
			return res
		}()
		
		if !items.isEmpty {
			HStack(spacing: 8) {
				ForEach(items, id: \.0) { item in
					HStack(spacing: 6) {
						if let img = item.2 {
							Image(uiImage: img)
								.resizable()
								.renderingMode(.template)
								.scaledToFit()
								.frame(width: 14, height: 14)
								.foregroundStyle(glowColor == .clear ? .white : glowColor)
						}
						Text(item.1.formatted())
							.font(.system(size: 12.5, weight: .bold, design: fontDesign))
							.monospacedDigit()
							.foregroundStyle(.white)
							.lineLimit(1)
							.minimumScaleFactor(0.65)
						Text(item.0)
							.font(.system(size: 9.5, weight: .semibold, design: fontDesign))
							.foregroundStyle(.white.opacity(Double(0.5)))
							.lineLimit(1)
					}
					.padding(.horizontal, 10)
					.padding(.vertical, 8)
					.frame(maxWidth: .infinity)
					.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
				}
			}
		}
	}
	
	@ViewBuilder
	private func collectionBlock(_ summary: CollectionCardSummary) -> some View {
		if design.collectionMode == .summary {
			HStack(spacing: 0) {
				statCol("\(summary.totalSkins)", "SKINS")
				Divider().frame(height: 24).overlay(.white.opacity(Double(0.1)))
				statCol("\(summary.agentsCount)", "AGENTS")
				Divider().frame(height: 24).overlay(.white.opacity(Double(0.1)))
				statCol("\(summary.cardsCount)", "CARDS")
				Divider().frame(height: 24).overlay(.white.opacity(Double(0.1)))
				statCol("\(summary.spraysCount)", "SPRAYS")
			}
			.padding(.vertical, 10)
			.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
		} else if design.collectionMode == .rarity {
			VStack(alignment: .leading, spacing: 6) {
				HStack {
					Text("SKIN COLLECTION")
						.font(.system(size: 8.5, weight: .bold, design: fontDesign))
						.tracking(0.8)
						.foregroundStyle(.white.opacity(Double(0.45)))
					Spacer()
					Text("\(summary.totalSkins) Total")
						.font(.system(size: 10.5, weight: .bold, design: fontDesign))
						.foregroundStyle(.white.opacity(Double(0.7)))
				}
				
				HStack(spacing: 6) {
					ForEach(SkinRarityTier.allCases) { tier in
						let count = summary.countsByTier[tier, default: 0]
						VStack(spacing: 2) {
							Text("\(count)")
								.font(.system(size: 13, weight: .bold, design: fontDesign))
								.monospacedDigit()
								.foregroundStyle(tier.accentColor)
							Text(tier.title)
								.font(.system(size: 7.5, weight: .bold, design: fontDesign))
								.foregroundStyle(.white.opacity(Double(0.5)))
								.lineLimit(1)
								.minimumScaleFactor(0.7)
						}
						.frame(maxWidth: .infinity)
					}
				}
			}
			.padding(.horizontal, 12)
			.padding(.vertical, 9)
			.modifier(StudioTileChrome(style: design.tileStyle, radius: tileCornerRadius))
		}
	}
	
	@ViewBuilder
	private var footerView: some View {
		switch design.footerStyle {
		case .full:
			ShareCardFooterRow()
		case .iconOnly:
			HStack {
				Spacer()
				ShareCardWatermarkBadge()
			}
		case .hidden:
			EmptyView()
		}
	}
	
	private func statCol(_ value: String, _ label: LocalizedStringKey) -> some View {
		VStack(spacing: 2) {
			Text(value)
				.font(.system(size: 15, weight: .bold, design: fontDesign))
				.monospacedDigit()
				.foregroundStyle(.white)
				.lineLimit(1)
				.minimumScaleFactor(0.7)
			Text(label)
				.font(.system(size: 8.5, weight: .semibold, design: fontDesign))
				.tracking(0.5)
				.foregroundStyle(.white.opacity(Double(0.45)))
				.lineLimit(1)
				.minimumScaleFactor(0.65)
		}
		.frame(maxWidth: .infinity)
	}
}
