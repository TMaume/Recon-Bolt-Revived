import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

// MARK: - Modular Release Card Canvas

struct ReleaseShareCardCanvas: View {
	let release: AppReleaseCard
	let modules: [ReleaseCardModule]
	let appIconImage: UIImage?
	let resolvedImages: [String: UIImage]
	let attachedScreenshots: [UIImage]
	let screenshotCaption: String
	let format: ReleaseCardFormat
	let showValorantAccents: Bool
	let showGitHubFooter: Bool
	var showSafeZoneGuides: Bool = false
	var clipCorners: Bool = true
	
	private let valorantCrimson = Color(red: Double(0.96), green: Double(0.27), blue: Double(0.36))
	private let positiveGreen = Color(red: Double(0.24), green: Double(0.85), blue: Double(0.50))
	
	private enum LayoutDensity {
		case card
		case storyRegular
		case storyCompact
		case storyDense
		case storyUltraDense
		
		var moduleSpacing: CGFloat {
			switch self {
			case .card: return 14
			case .storyRegular: return 8
			case .storyCompact: return 6.5
			case .storyDense: return 5
			case .storyUltraDense: return 4
			}
		}
		
		var modulePadding: CGFloat {
			switch self {
			case .card: return 13
			case .storyRegular: return 10
			case .storyCompact: return 8.5
			case .storyDense: return 7
			case .storyUltraDense: return 6
			}
		}
		
		var moduleCornerRadius: CGFloat {
			switch self {
			case .card: return 15
			case .storyRegular: return 14
			case .storyCompact: return 13
			case .storyDense: return 12
			case .storyUltraDense: return 11
			}
		}
		
		var moduleHeaderSpacing: CGFloat {
			switch self {
			case .card: return 10
			case .storyRegular: return 7
			case .storyCompact: return 5.5
			case .storyDense: return 4
			case .storyUltraDense: return 3.5
			}
		}
		
		var iconSize: CGFloat {
			switch self {
			case .card: return 52
			case .storyRegular: return 40
			case .storyCompact: return 35
			case .storyDense: return 30
			case .storyUltraDense: return 26
			}
		}
		
		var iconCornerRadius: CGFloat {
			switch self {
			case .card: return 12
			case .storyRegular: return 10
			case .storyCompact: return 9
			case .storyDense: return 8
			case .storyUltraDense: return 7
			}
		}
		
		var iconCaptionSize: CGFloat {
			switch self {
			case .card: return 10
			case .storyRegular: return 9.5
			case .storyCompact: return 9.5
			case .storyDense: return 8.5
			case .storyUltraDense: return 8
			}
		}
		
		var singleScreenshotHeight: CGFloat {
			switch self {
			case .card: return 164
			case .storyRegular: return 118
			case .storyCompact: return 96
			case .storyDense: return 78
			case .storyUltraDense: return 64
			}
		}
		
		var dualScreenshotHeight: CGFloat {
			switch self {
			case .card: return 132
			case .storyRegular: return 98
			case .storyCompact: return 82
			case .storyDense: return 66
			case .storyUltraDense: return 56
			}
		}
		
		var heroBannerHeight: CGFloat {
			switch self {
			case .card: return 152
			case .storyRegular: return 114
			case .storyCompact: return 94
			case .storyDense: return 78
			case .storyUltraDense: return 64
			}
		}
		
		var sideBySideHeight: CGFloat {
			switch self {
			case .card: return 112
			case .storyRegular: return 88
			case .storyCompact: return 76
			case .storyDense: return 64
			case .storyUltraDense: return 54
			}
		}
		
		var galleryHeight: CGFloat {
			switch self {
			case .card: return 92
			case .storyRegular: return 74
			case .storyCompact: return 64
			case .storyDense: return 54
			case .storyUltraDense: return 46
			}
		}
		
		var metricValueSize: CGFloat {
			switch self {
			case .card: return 19
			case .storyRegular: return 17.5
			case .storyCompact: return 16
			case .storyDense: return 14.5
			case .storyUltraDense: return 13.5
			}
		}
		
		var metricDividerHeight: CGFloat {
			switch self {
			case .card: return 30
			case .storyRegular: return 26
			case .storyCompact: return 24
			case .storyDense: return 22
			case .storyUltraDense: return 20
			}
		}
		
		var metricLabelSize: CGFloat {
			switch self {
			case .card: return 9
			case .storyRegular: return 8.5
			case .storyCompact: return 8.5
			case .storyDense: return 8
			case .storyUltraDense: return 7.5
			}
		}
		
		var gridVerticalPadding: CGFloat {
			switch self {
			case .card: return 9
			case .storyRegular: return 7
			case .storyCompact: return 6
			case .storyDense: return 5
			case .storyUltraDense: return 4
			}
		}
		
		var highlightDetailLineLimit: Int? {
			switch self {
			case .card: return nil
			case .storyRegular: return 2
			case .storyCompact: return 1
			case .storyDense: return 1
			case .storyUltraDense: return 1
			}
		}
		
		var showHighlightDetails: Bool {
			switch self {
			case .card, .storyRegular, .storyCompact: return true
			case .storyDense, .storyUltraDense: return false
			}
		}
		
		var highlightSpacing: CGFloat {
			switch self {
			case .card: return 10
			case .storyRegular: return 7
			case .storyCompact: return 5.5
			case .storyDense: return 4
			case .storyUltraDense: return 3
			}
		}
		
		var highlightHorizontalSpacing: CGFloat {
			switch self {
			case .card: return 10
			case .storyRegular: return 9
			case .storyCompact: return 8.5
			case .storyDense: return 8
			case .storyUltraDense: return 7
			}
		}
		
		var highlightIconSize: CGFloat {
			switch self {
			case .card: return 26
			case .storyRegular: return 23
			case .storyCompact: return 21
			case .storyDense: return 19
			case .storyUltraDense: return 17
			}
		}
		
		var highlightIconFontSize: CGFloat {
			switch self {
			case .card: return 11.5
			case .storyRegular: return 11
			case .storyCompact: return 10.5
			case .storyDense: return 9.5
			case .storyUltraDense: return 9
			}
		}
		
		var badgeWidth: CGFloat {
			switch self {
			case .card: return 36
			case .storyRegular: return 34
			case .storyCompact: return 33
			case .storyDense: return 32
			case .storyUltraDense: return 30
			}
		}
		
		var highlightTitleSize: CGFloat {
			switch self {
			case .card: return 12.5
			case .storyRegular: return 11.5
			case .storyCompact: return 11
			case .storyDense: return 10.5
			case .storyUltraDense: return 10
			}
		}
		
		var highlightDetailSize: CGFloat {
			switch self {
			case .card: return 11
			case .storyRegular: return 10
			case .storyCompact: return 9.5
			case .storyDense: return 9.5
			case .storyUltraDense: return 9
			}
		}
		
		var fixSpacing: CGFloat {
			switch self {
			case .card: return 7
			case .storyRegular: return 5
			case .storyCompact: return 4.5
			case .storyDense: return 3.5
			case .storyUltraDense: return 3
			}
		}
		
		var fixIconSize: CGFloat {
			switch self {
			case .card: return 11
			case .storyRegular: return 10.5
			case .storyCompact: return 10.5
			case .storyDense: return 9.5
			case .storyUltraDense: return 9
			}
		}
		
		var fixFontSize: CGFloat {
			switch self {
			case .card: return 11.5
			case .storyRegular: return 10.5
			case .storyCompact: return 10
			case .storyDense: return 9.5
			case .storyUltraDense: return 9
			}
		}
		
		var benchmarkSpacing: CGFloat {
			switch self {
			case .card: return 10
			case .storyRegular: return 7.5
			case .storyCompact: return 6
			case .storyDense: return 4.5
			case .storyUltraDense: return 3.5
			}
		}
		
		var benchmarkRowSpacing: CGFloat {
			switch self {
			case .card: return 5
			case .storyRegular: return 4.5
			case .storyCompact: return 4
			case .storyDense: return 3.5
			case .storyUltraDense: return 3
			}
		}
		
		var benchmarkBarHeight: CGFloat {
			switch self {
			case .card: return 5
			case .storyRegular: return 5
			case .storyCompact: return 4.5
			case .storyDense: return 4
			case .storyUltraDense: return 3.5
			}
		}
		
		var pillFontSize: CGFloat {
			switch self {
			case .card: return 10.5
			case .storyRegular: return 9.5
			case .storyCompact: return 9
			case .storyDense: return 8.5
			case .storyUltraDense: return 8
			}
		}
		
		var pillIconSize: CGFloat {
			switch self {
			case .card: return 9.5
			case .storyRegular: return 9
			case .storyCompact: return 9
			case .storyDense: return 8.5
			case .storyUltraDense: return 8
			}
		}
		
		var pillSpacing: CGFloat {
			switch self {
			case .card: return 6
			case .storyRegular: return 5.5
			case .storyCompact: return 5
			case .storyDense: return 4.5
			case .storyUltraDense: return 4
			}
		}
		
		var pillHorizontalPadding: CGFloat {
			switch self {
			case .card: return 9
			case .storyRegular: return 8.5
			case .storyCompact: return 8
			case .storyDense: return 7.5
			case .storyUltraDense: return 7
			}
		}
		
		var pillVerticalPadding: CGFloat {
			switch self {
			case .card: return 5
			case .storyRegular: return 4
			case .storyCompact: return 3.5
			case .storyDense: return 3
			case .storyUltraDense: return 2.5
			}
		}
		
		var calloutBodyLineLimit: Int? {
			switch self {
			case .storyDense, .storyUltraDense: return 2
			case .card, .storyRegular, .storyCompact: return nil
			}
		}
		
		var isUltraCompact: Bool {
			self == .storyDense || self == .storyUltraDense
		}
	}
	
	var body: some View {
		Group {
			if format == .instagramStory {
				storyBody
			} else {
				cardBody
			}
		}
		.background { releaseBackdrop }
		.overlay {
			if showSafeZoneGuides && format == .instagramStory {
				instagramSafeZoneGuidesOverlay
			}
		}
		.modifier(ShareCardChromeModifier(clipCorners: clipCorners))
	}
	
	private var cardBody: some View {
		VStack(alignment: .leading, spacing: LayoutDensity.card.moduleSpacing) {
			eyebrowRow(isStory: false)
			
			heroHeaderRow(isStory: false)
			
			titleAndValorantStrip(isStory: false)
			
			if !attachedScreenshots.isEmpty {
				attachedScreenshotsModule(density: .card)
			}
			
			ForEach(modules) { module in
				moduleView(module, density: .card)
			}
			
			footerView(isStory: false)
		}
		.padding(18)
	}
	
	private var storyBody: some View {
		VStack(alignment: .leading, spacing: 7) {
			// Fixed top anchor shared identically by every release, well inside IG safe zones
			VStack(alignment: .leading, spacing: 6) {
				eyebrowRow(isStory: true)
				
				heroHeaderRow(isStory: true)
				
				titleAndValorantStrip(isStory: true)
				
				Rectangle()
					.fill(
						LinearGradient(
							colors: [
								release.accent.primary.opacity(Double(0.45)),
								Color.white.opacity(Double(0.06)),
							],
							startPoint: .leading,
							endPoint: .trailing
						)
					)
					.frame(height: 1)
			}
			.layoutPriority(2)
			
			// Consistent middle modular window adapting density so 9:16 dimensions stay identical
			ViewThatFits(in: .vertical) {
				storyModulesStack(density: .storyRegular)
				storyModulesStack(density: .storyCompact)
				storyModulesStack(density: .storyDense)
				storyModulesStack(density: .storyUltraDense)
			}
			.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
			.clipped()
			.layoutPriority(1)
			
			// Fixed bottom anchor clear of Instagram reply bar / link sticker zone
			VStack(alignment: .leading, spacing: 6) {
				Rectangle()
					.fill(Color.white.opacity(Double(0.08)))
					.frame(height: 1)
				
				footerView(isStory: true)
			}
			.layoutPriority(2)
		}
		.padding(.top, format.storyTopSafeInset + 10)
		.padding(.bottom, format.storyBottomSafeInset + 10)
		.padding(.horizontal, format.storyHorizontalSafeInset + 10)
		.frame(width: 360, height: 640)
	}
	
	private func storyModulesStack(density: LayoutDensity) -> some View {
		VStack(alignment: .leading, spacing: density.moduleSpacing) {
			if !attachedScreenshots.isEmpty {
				attachedScreenshotsModule(density: density)
			}
			
			ForEach(modules) { module in
				moduleView(module, density: density)
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
	
	// MARK: - Backdrop & Safe Zones
	
	private var releaseBackdrop: some View {
		ZStack {
			ShareCardBackdrop.baseColor
			
			LinearGradient(
				colors: [
					Color(red: Double(0.08), green: Double(0.08), blue: Double(0.11)),
					ShareCardBackdrop.baseColor,
				],
				startPoint: .topLeading,
				endPoint: .bottomTrailing
			)
			
			RadialGradient(
				colors: [
					release.accent.glow.opacity(Double(0.42)),
					Color.clear,
				],
				center: .topTrailing,
				startRadius: 10,
				endRadius: format == .instagramStory ? 310 : 270
			)
			
			RadialGradient(
				colors: [
					release.accent.glow.opacity(Double(format == .instagramStory ? 0.22 : 0.16)),
					Color.clear,
				],
				center: format == .instagramStory ? .bottomTrailing : .bottomLeading,
				startRadius: 10,
				endRadius: format == .instagramStory ? 260 : 210
			)
			
			if format == .instagramStory {
				RadialGradient(
					colors: [
						release.accent.glow.opacity(Double(0.14)),
						Color.clear,
					],
					center: .bottomLeading,
					startRadius: 10,
					endRadius: 230
				)
			}
			
			// Subtle tactical radar rings & crosshair lines anchored inside the safe area
			GeometryReader { geo in
				let center = CGPoint(
					x: geo.size.width * 0.88,
					y: format == .instagramStory ? format.storyTopSafeInset + 48 : 64
				)
				ZStack {
					ForEach([76.0, 126.0, 178.0], id: \.self) { radius in
						Circle()
							.stroke(Color.white.opacity(Double(0.045)), lineWidth: 1)
							.frame(width: radius * 2, height: radius * 2)
							.position(center)
					}
					
					Rectangle()
						.fill(Color.white.opacity(Double(0.035)))
						.frame(width: 1, height: 210)
						.position(center)
					
					Rectangle()
						.fill(Color.white.opacity(Double(0.035)))
						.frame(width: 210, height: 1)
						.position(center)
					
					if showValorantAccents, let vandalUI = resolvedImages["__valorant_vandal"] {
						Image(uiImage: vandalUI)
							.renderingMode(.template)
							.resizable()
							.scaledToFit()
							.frame(width: 145)
							.foregroundStyle(Color.white.opacity(Double(0.065)))
							.rotationEffect(.degrees(Double(-8)))
							.position(
								x: geo.size.width * 0.82,
								y: format == .instagramStory ? format.storyTopSafeInset + 48 : 68
							)
					}
				}
			}
			.allowsHitTesting(false)
			
			if format == .instagramStory {
				storyFramingBrackets
			}
		}
		.clipped()
	}
	
	private var storyFramingBrackets: some View {
		let bracketColor = Color.white.opacity(Double(0.14))
		return VStack {
			HStack {
				TacticalCornerBracket(corner: .topLeading)
					.stroke(bracketColor, lineWidth: 1)
					.frame(width: 8, height: 8)
				Spacer()
				TacticalCornerBracket(corner: .topTrailing)
					.stroke(bracketColor, lineWidth: 1)
					.frame(width: 8, height: 8)
			}
			Spacer()
			HStack {
				TacticalCornerBracket(corner: .bottomLeading)
					.stroke(bracketColor, lineWidth: 1)
					.frame(width: 8, height: 8)
				Spacer()
				TacticalCornerBracket(corner: .bottomTrailing)
					.stroke(bracketColor, lineWidth: 1)
					.frame(width: 8, height: 8)
			}
		}
		.padding(.top, format.storyTopSafeInset)
		.padding(.bottom, format.storyBottomSafeInset)
		.padding(.horizontal, format.storyHorizontalSafeInset)
		.allowsHitTesting(false)
	}
	
	private var instagramSafeZoneGuidesOverlay: some View {
		let dashStyle = StrokeStyle(lineWidth: 1, dash: [4, 4])
		return VStack(spacing: 0) {
			ZStack {
				Color.red.opacity(Double(0.16))
				Text("IG TOP SAFE ZONE (228 px)")
					.font(.system(size: 8.5, weight: .heavy))
					.tracking(0.8)
					.foregroundStyle(.white.opacity(Double(0.85)))
			}
			.frame(height: format.storyTopSafeInset)
			.overlay(alignment: .bottom) {
				Rectangle()
					.stroke(style: dashStyle)
					.foregroundStyle(Color.red.opacity(Double(0.6)))
					.frame(height: 1)
			}
			
			HStack(spacing: 0) {
				Color.red.opacity(Double(0.12))
					.frame(width: format.storyHorizontalSafeInset)
					.overlay(alignment: .trailing) {
						Rectangle()
							.stroke(style: dashStyle)
							.foregroundStyle(Color.red.opacity(Double(0.5)))
							.frame(width: 1)
					}
				
				Spacer()
				
				Color.red.opacity(Double(0.12))
					.frame(width: format.storyHorizontalSafeInset)
					.overlay(alignment: .leading) {
						Rectangle()
							.stroke(style: dashStyle)
							.foregroundStyle(Color.red.opacity(Double(0.5)))
							.frame(width: 1)
					}
			}
			
			ZStack {
				Color.red.opacity(Double(0.16))
				Text("IG BOTTOM SAFE ZONE (240 px)")
					.font(.system(size: 8.5, weight: .heavy))
					.tracking(0.8)
					.foregroundStyle(.white.opacity(Double(0.85)))
			}
			.frame(height: format.storyBottomSafeInset)
			.overlay(alignment: .top) {
				Rectangle()
					.stroke(style: dashStyle)
					.foregroundStyle(Color.red.opacity(Double(0.6)))
					.frame(height: 1)
			}
		}
		.allowsHitTesting(false)
	}
	
	// MARK: - Header Sections
	
	private func eyebrowRow(isStory: Bool) -> some View {
		HStack(spacing: 8) {
			HStack(spacing: 5) {
				ValorantEmblemShape()
					.fill(valorantCrimson)
					.frame(width: isStory ? 10 : 11, height: isStory ? 9 : 10)
				
				Text("VALORANT COMPANION")
					.font(.system(size: isStory ? 9 : 9.5, weight: .heavy))
					.tracking(0.9)
					.foregroundStyle(.white.opacity(Double(0.92)))
			}
			.padding(.horizontal, isStory ? 8 : 9)
			.padding(.vertical, isStory ? 3.5 : 4)
			.background(valorantCrimson.opacity(Double(0.16)), in: Capsule())
			.overlay {
				Capsule()
					.strokeBorder(valorantCrimson.opacity(Double(0.36)), lineWidth: 1)
			}
			
			Spacer(minLength: 6)
			
			HStack(spacing: 4) {
				Image(systemName: "tag.fill")
					.font(.system(size: isStory ? 8 : 8.5, weight: .bold))
					.foregroundStyle(release.accent.primary)
				
				Text(release.channelLabel)
					.font(.system(size: isStory ? 8.5 : 9, weight: .bold))
					.tracking(0.8)
					.foregroundStyle(.white.opacity(Double(0.68)))
			}
			.padding(.horizontal, isStory ? 7.5 : 8)
			.padding(.vertical, isStory ? 3.5 : 4)
			.background(Color.white.opacity(Double(0.06)), in: Capsule())
			.overlay {
				Capsule()
					.strokeBorder(Color.white.opacity(Double(0.10)), lineWidth: 1)
			}
		}
	}
	
	private func heroHeaderRow(isStory: Bool) -> some View {
		let appIconSize: CGFloat = isStory ? 40 : 52
		let appIconRadius: CGFloat = isStory ? 10 : 12
		let badgeBoxSize: CGFloat = isStory ? 32 : 36
		let radiantSize: CGFloat = isStory ? 22 : 26
		
		return HStack(alignment: .center, spacing: isStory ? 10 : 12) {
			Group {
				if let appIconImage {
					Image(uiImage: appIconImage)
						.resizable()
						.scaledToFill()
				} else {
					ZStack {
						release.accent.glow
						Image(systemName: "bolt.shield.fill")
							.font(.system(size: isStory ? 20 : 24, weight: .bold))
							.foregroundStyle(release.accent.primary)
					}
				}
			}
			.frame(width: appIconSize, height: appIconSize)
			.clipped()
			.clipShape(RoundedRectangle(cornerRadius: appIconRadius, style: .continuous))
			.overlay {
				RoundedRectangle(cornerRadius: appIconRadius, style: .continuous)
					.strokeBorder(.white.opacity(Double(0.16)), lineWidth: 1)
			}
			
			VStack(alignment: .leading, spacing: isStory ? 4 : 5) {
				Text("Recon Bolt Revived")
					.font(.system(size: isStory ? 16.5 : 18.5, weight: .heavy))
					.foregroundStyle(.white)
					.lineLimit(1)
					.minimumScaleFactor(0.8)
				
				HStack(spacing: 6) {
					Text(release.versionTag)
						.font(.system(size: isStory ? 10.5 : 11, weight: .heavy, design: .rounded))
						.monospacedDigit()
						.foregroundStyle(.white)
						.padding(.horizontal, isStory ? 7.5 : 8)
						.padding(.vertical, isStory ? 2.5 : 3)
						.background(
							LinearGradient(
								colors: [release.accent.primary, release.accent.secondary],
								startPoint: .topLeading,
								endPoint: .bottomTrailing
							),
							in: Capsule()
						)
					
					Text("\(release.dateLabel) · \(release.platformLabel)")
						.font(.system(size: isStory ? 9.5 : 10, weight: .semibold))
						.tracking(0.4)
						.foregroundStyle(.white.opacity(Double(0.52)))
						.lineLimit(1)
				}
			}
			
			Spacer(minLength: 4)
			
			if showValorantAccents {
				ZStack {
					RoundedRectangle(cornerRadius: isStory ? 9 : 10, style: .continuous)
						.fill(Color.white.opacity(Double(0.055)))
					RoundedRectangle(cornerRadius: isStory ? 9 : 10, style: .continuous)
						.strokeBorder(Color.white.opacity(Double(0.10)), lineWidth: 1)
					
					if let radiantUI = resolvedImages["__valorant_radiant"] {
						Image(uiImage: radiantUI)
							.resizable()
							.scaledToFit()
							.frame(width: radiantSize, height: radiantSize)
					} else {
						ValorantEmblemShape()
							.fill(valorantCrimson)
							.frame(width: 15, height: 13)
					}
				}
				.frame(width: badgeBoxSize, height: badgeBoxSize)
			}
		}
	}
	
	private func titleAndValorantStrip(isStory: Bool) -> some View {
		VStack(alignment: .leading, spacing: isStory ? 4 : 6) {
			Text(release.releaseTitle)
				.font(.system(size: isStory ? 14.5 : 16, weight: .heavy))
				.foregroundStyle(.white)
				.fixedSize(horizontal: false, vertical: true)
			
			Text(release.tagline)
				.font(.system(size: isStory ? 10.5 : 11.5, weight: .medium))
				.foregroundStyle(.white.opacity(Double(0.64)))
				.lineSpacing(Double(isStory ? 1.4 : 2))
				.lineLimit(isStory ? 2 : nil)
				.fixedSize(horizontal: false, vertical: true)
			
			if showValorantAccents && !release.valorantTags.isEmpty {
				HighlightFlowLayout(spacing: isStory ? 4 : 5) {
					ForEach(release.valorantTags, id: \.self) { tag in
						HStack(spacing: isStory ? 3.5 : 4) {
							Circle()
								.fill(valorantCrimson)
								.frame(width: isStory ? 3.5 : 4, height: isStory ? 3.5 : 4)
							
							Text(tag.uppercased())
								.font(.system(size: isStory ? 8 : 9, weight: .bold))
								.tracking(isStory ? 0.45 : 0.6)
								.foregroundStyle(.white.opacity(Double(0.75)))
						}
						.padding(.horizontal, isStory ? 6.5 : 8)
						.padding(.vertical, isStory ? 3 : 4)
						.background(Color.white.opacity(Double(0.055)), in: Capsule())
						.overlay {
							Capsule()
								.strokeBorder(Color.white.opacity(Double(0.09)), lineWidth: 1)
						}
					}
				}
				.padding(.top, isStory ? 1 : 2)
			}
		}
	}
	
	// MARK: - Attached Screenshots Module
	
	private func attachedScreenshotsModule(density: LayoutDensity) -> some View {
		let trimmedCaption = screenshotCaption.trimmingCharacters(in: .whitespacesAndNewlines)
		let headerTitle = trimmedCaption.isEmpty ? "RELEASE PREVIEW" : trimmedCaption.uppercased()
		
		return moduleContainer(title: headerTitle, icon: "photo.fill", trailingBadge: nil, density: density) {
			if attachedScreenshots.count == 1, let image = attachedScreenshots.first {
				Image(uiImage: image)
					.resizable()
					.scaledToFill()
					.frame(maxWidth: .infinity)
					.frame(height: density.singleScreenshotHeight)
					.clipped()
					.clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
					.overlay {
						RoundedRectangle(cornerRadius: 11, style: .continuous)
							.strokeBorder(.white.opacity(Double(0.12)), lineWidth: 1)
					}
			} else {
				HStack(spacing: 8) {
					ForEach(Array(attachedScreenshots.prefix(2).enumerated()), id: \.offset) { _, image in
						Image(uiImage: image)
							.resizable()
							.scaledToFill()
							.frame(maxWidth: .infinity)
							.frame(height: density.dualScreenshotHeight)
							.clipped()
							.clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
							.overlay {
								RoundedRectangle(cornerRadius: 10, style: .continuous)
									.strokeBorder(.white.opacity(Double(0.12)), lineWidth: 1)
							}
					}
				}
			}
		}
	}
	
	// MARK: - Declarative Module Renderers
	
	@ViewBuilder
	private func moduleView(_ module: ReleaseCardModule, density: LayoutDensity) -> some View {
		switch module.kind {
		case .metrics(let items):
			moduleContainer(title: module.title, icon: module.icon, trailingBadge: nil, density: density) {
				metricsContent(items, density: density)
			}
		case .beforeAfter(let rows):
			moduleContainer(title: module.title, icon: module.icon, trailingBadge: nil, density: density) {
				beforeAfterContent(rows, density: density)
			}
		case .highlights(let items):
			moduleContainer(title: module.title, icon: module.icon, trailingBadge: nil, density: density) {
				highlightsContent(items, density: density)
			}
		case .fixes(let fixes):
			moduleContainer(title: module.title, icon: module.icon, trailingBadge: "\(fixes.count) FIXED", density: density) {
				fixesContent(fixes, density: density)
			}
		case .imageShowcase(let showcase):
			moduleContainer(title: module.title, icon: module.icon, trailingBadge: nil, density: density) {
				imageShowcaseContent(showcase, density: density)
			}
		case .pills(let pills):
			moduleContainer(title: module.title, icon: module.icon, trailingBadge: nil, density: density) {
				pillsContent(pills, density: density)
			}
		case .callout(let callout):
			calloutContent(callout, density: density)
		}
	}
	
	private func moduleContainer<Content: View>(
		title: String?,
		icon: String,
		trailingBadge: String?,
		density: LayoutDensity,
		@ViewBuilder content: () -> Content
	) -> some View {
		VStack(alignment: .leading, spacing: density.moduleHeaderSpacing) {
			if let title, !title.isEmpty {
				HStack(spacing: 6) {
					Image(systemName: icon)
						.font(.system(size: 10, weight: .bold))
						.foregroundStyle(release.accent.primary)
					
					Text(title)
						.font(.system(size: 10, weight: .bold))
						.tracking(1.0)
						.foregroundStyle(.white.opacity(Double(0.52)))
						.lineLimit(1)
					
					Spacer(minLength: 4)
					
					if let trailingBadge, !trailingBadge.isEmpty {
						Text(trailingBadge)
							.font(.system(size: 9, weight: .bold))
							.tracking(0.5)
							.foregroundStyle(.white.opacity(Double(0.70)))
							.padding(.horizontal, 7)
							.padding(.vertical, 2.5)
							.background(Color.white.opacity(Double(0.07)), in: Capsule())
					}
				}
			}
			
			content()
		}
		.padding(density.modulePadding)
		.frame(maxWidth: .infinity, alignment: .leading)
		.background(Color.white.opacity(Double(0.05)), in: RoundedRectangle(cornerRadius: density.moduleCornerRadius, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: density.moduleCornerRadius, style: .continuous)
				.strokeBorder(.white.opacity(Double(0.085)), lineWidth: 1)
		}
	}
	
	@ViewBuilder
	private func metricsContent(_ items: [ReleaseCardModule.MetricItem], density: LayoutDensity) -> some View {
		if items.count <= 3 {
			HStack(spacing: 0) {
				ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
					if index > 0 {
						Rectangle()
							.fill(Color.white.opacity(Double(0.09)))
							.frame(width: 1, height: density.metricDividerHeight)
					}
					metricCell(item, density: density)
				}
			}
		} else {
			let columns = [
				GridItem(.flexible(), spacing: 8),
				GridItem(.flexible(), spacing: 8),
			]
			LazyVGrid(columns: columns, spacing: 8) {
				ForEach(items) { item in
					metricCell(item, density: density)
						.padding(.vertical, density.gridVerticalPadding)
						.padding(.horizontal, 8)
						.background(Color.white.opacity(Double(0.04)), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
				}
			}
		}
	}
	
	private func metricCell(_ item: ReleaseCardModule.MetricItem, density: LayoutDensity) -> some View {
		let toneColor = item.tone.color(for: release.accent)
		return VStack(spacing: density == .card ? 3 : 2) {
			HStack(spacing: 4) {
				Text(item.value)
					.font(.system(size: density.metricValueSize, weight: .heavy, design: .rounded))
					.monospacedDigit()
					.foregroundStyle(toneColor)
					.lineLimit(1)
					.minimumScaleFactor(0.65)
				
				if let delta = item.delta, !delta.isEmpty {
					Text(delta)
						.font(.system(size: 9, weight: .bold))
						.foregroundStyle(toneColor)
						.padding(.horizontal, 5)
						.padding(.vertical, 2)
						.background(toneColor.opacity(Double(0.15)), in: Capsule())
				}
			}
			
			Text(item.label)
				.font(.system(size: density.metricLabelSize, weight: .bold))
				.tracking(0.7)
				.foregroundStyle(.white.opacity(Double(0.48)))
				.lineLimit(1)
				.minimumScaleFactor(0.75)
		}
		.frame(maxWidth: .infinity)
	}
	
	private func beforeAfterContent(_ rows: [ReleaseCardModule.BenchmarkRow], density: LayoutDensity) -> some View {
		VStack(spacing: density.benchmarkSpacing) {
			ForEach(rows) { row in
				let toneColor = row.tone.color(for: release.accent)
				VStack(alignment: .leading, spacing: density.benchmarkRowSpacing) {
					HStack(spacing: 6) {
						Text(row.label)
							.font(.system(size: density.isUltraCompact ? 11 : (density == .card ? 12 : 11.5), weight: .semibold))
							.foregroundStyle(.white.opacity(Double(0.88)))
							.lineLimit(1)
							.minimumScaleFactor(0.8)
						
						Spacer(minLength: 4)
						
						HStack(spacing: 4) {
							Text(row.before)
								.font(.system(size: density.isUltraCompact ? 10 : 10.5, weight: .medium))
								.strikethrough()
								.foregroundStyle(.white.opacity(Double(0.42)))
							
							Image(systemName: "arrow.right")
								.font(.system(size: 8.5, weight: .bold))
								.foregroundStyle(.white.opacity(Double(0.45)))
							
							Text(row.after)
								.font(.system(size: density.isUltraCompact ? 11 : 11.5, weight: .bold))
								.foregroundStyle(toneColor)
						}
						
						Text(row.improvement)
							.font(.system(size: 8.5, weight: .heavy))
							.tracking(0.4)
							.foregroundStyle(toneColor)
							.padding(.horizontal, 6)
							.padding(.vertical, 2)
							.background(toneColor.opacity(Double(0.16)), in: Capsule())
					}
					
					ZStack(alignment: .leading) {
						Capsule()
							.fill(Color.white.opacity(Double(0.08)))
						
						HorizontalFillCapsuleShape(fraction: row.progress, minWidth: 10)
							.fill(toneColor)
					}
					.frame(height: density.benchmarkBarHeight)
				}
			}
		}
	}
	
	private func highlightsContent(_ items: [ReleaseCardModule.HighlightItem], density: LayoutDensity) -> some View {
		VStack(alignment: .leading, spacing: density.highlightSpacing) {
			ForEach(items) { item in
				HStack(alignment: density.showHighlightDetails ? .top : .center, spacing: density.highlightHorizontalSpacing) {
					ZStack {
						RoundedRectangle(cornerRadius: 7, style: .continuous)
							.fill(item.badge.color.opacity(Double(0.16)))
						RoundedRectangle(cornerRadius: 7, style: .continuous)
							.strokeBorder(item.badge.color.opacity(Double(0.28)), lineWidth: 1)
						Image(systemName: item.icon)
							.font(.system(size: density.highlightIconFontSize, weight: .semibold))
							.foregroundStyle(item.badge.color)
					}
					.frame(width: density.highlightIconSize, height: density.highlightIconSize)
					.padding(.top, density.showHighlightDetails ? 1 : 0)
					
					VStack(alignment: .leading, spacing: 2) {
						HStack(alignment: .center, spacing: 6) {
							Text(item.badge.label)
								.font(.system(size: density.isUltraCompact ? 8 : 8.5, weight: .heavy))
								.tracking(0.5)
								.foregroundStyle(item.badge.color)
								.frame(width: density.badgeWidth)
								.padding(.vertical, 2)
								.background(item.badge.color.opacity(Double(0.16)), in: Capsule())
							
							Text(item.title)
								.font(.system(size: density.highlightTitleSize, weight: .bold))
								.foregroundStyle(.white)
								.fixedSize(horizontal: false, vertical: true)
						}
						
						if density.showHighlightDetails, let detail = item.detail, !detail.isEmpty {
							Text(detail)
								.font(.system(size: density.highlightDetailSize, weight: .regular))
								.foregroundStyle(.white.opacity(Double(0.60)))
								.lineSpacing(Double(1.4))
								.lineLimit(density.highlightDetailLineLimit)
								.fixedSize(horizontal: false, vertical: true)
						}
					}
					.frame(maxWidth: .infinity, alignment: .leading)
				}
			}
		}
	}
	
	private func fixesContent(_ fixes: [String], density: LayoutDensity) -> some View {
		VStack(alignment: .leading, spacing: density.fixSpacing) {
			ForEach(Array(fixes.enumerated()), id: \.offset) { _, fix in
				HStack(alignment: .top, spacing: 8) {
					Image(systemName: "checkmark.circle.fill")
						.font(.system(size: density.fixIconSize, weight: .semibold))
						.foregroundStyle(positiveGreen)
						.frame(width: 14, alignment: .center)
						.padding(.top, 1.5)
					
					Text(fix)
						.font(.system(size: density.fixFontSize, weight: .medium))
						.foregroundStyle(.white.opacity(Double(0.84)))
						.fixedSize(horizontal: false, vertical: true)
				}
			}
		}
	}
	
	@ViewBuilder
	private func imageShowcaseContent(_ showcase: ReleaseCardModule.ImageShowcase, density: LayoutDensity) -> some View {
		switch showcase.layout {
		case .heroBanner:
			if let first = showcase.items.first {
				showcaseImageTile(first, height: density.heroBannerHeight, cornerRadius: 11)
			}
		case .sideBySide:
			HStack(spacing: 8) {
				ForEach(showcase.items.prefix(2)) { item in
					showcaseImageTile(item, height: density.sideBySideHeight, cornerRadius: 10)
						.frame(maxWidth: .infinity)
				}
			}
		case .iconStrip:
			if showcase.items.count <= 4 {
				HStack(spacing: 8) {
					ForEach(showcase.items) { item in
						iconStripCell(item, density: density)
							.frame(maxWidth: .infinity)
					}
				}
			} else {
				let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)
				LazyVGrid(columns: columns, spacing: 10) {
					ForEach(showcase.items) { item in
						iconStripCell(item, density: density)
					}
				}
			}
		case .galleryGrid:
			let columns = [
				GridItem(.flexible(), spacing: 8),
				GridItem(.flexible(), spacing: 8),
			]
			LazyVGrid(columns: columns, spacing: 8) {
				ForEach(showcase.items) { item in
					showcaseImageTile(item, height: density.galleryHeight, cornerRadius: 10)
				}
			}
		}
	}
	
	private func iconStripCell(_ item: ReleaseCardModule.ImageItem, density: LayoutDensity) -> some View {
		let uiImage = resolveUIImage(for: item.source)
		return VStack(spacing: density == .card ? 5 : 4) {
			Group {
				if let uiImage {
					Image(uiImage: uiImage)
						.resizable()
						.aspectRatio(contentMode: item.fitMode == .fill ? .fill : .fit)
				} else {
					ZStack {
						Color.white.opacity(Double(0.06))
						Image(systemName: "app.fill")
							.font(.system(size: 18))
							.foregroundStyle(.white.opacity(Double(0.35)))
					}
				}
			}
			.frame(width: density.iconSize, height: density.iconSize)
			.clipped()
			.clipShape(RoundedRectangle(cornerRadius: density.iconCornerRadius, style: .continuous))
			.overlay {
				RoundedRectangle(cornerRadius: density.iconCornerRadius, style: .continuous)
					.strokeBorder(.white.opacity(Double(0.14)), lineWidth: 1)
			}
			
			if let caption = item.caption, !caption.isEmpty {
				Text(caption)
					.font(.system(size: density.iconCaptionSize, weight: .semibold))
					.foregroundStyle(.white.opacity(Double(0.68)))
					.lineLimit(1)
					.minimumScaleFactor(0.8)
			}
		}
	}
	
	private func showcaseImageTile(
		_ item: ReleaseCardModule.ImageItem,
		height: CGFloat,
		cornerRadius: CGFloat
	) -> some View {
		let uiImage = resolveUIImage(for: item.source)
		return ZStack(alignment: .bottomLeading) {
			Group {
				if let uiImage {
					Image(uiImage: uiImage)
						.resizable()
						.aspectRatio(contentMode: item.fitMode == .fill ? .fill : .fit)
				} else {
					ZStack {
						Color.white.opacity(Double(0.06))
						Image(systemName: "photo")
							.font(.system(size: 20))
							.foregroundStyle(.white.opacity(Double(0.35)))
					}
				}
			}
			.frame(maxWidth: .infinity)
			.frame(height: height)
			.clipped()
			
			if let caption = item.caption, !caption.isEmpty {
				LinearGradient(
					colors: [Color.clear, Color.black.opacity(Double(0.72))],
					startPoint: .top,
					endPoint: .bottom
				)
				.frame(height: 44)
				
				Text(caption)
					.font(.system(size: 10.5, weight: .bold))
					.foregroundStyle(.white)
					.lineLimit(1)
					.padding(.horizontal, 9)
					.padding(.vertical, 6)
			}
		}
		.clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
				.strokeBorder(.white.opacity(Double(0.12)), lineWidth: 1)
		}
	}
	
	private func pillsContent(_ pills: [ReleaseCardModule.PillItem], density: LayoutDensity) -> some View {
		HighlightFlowLayout(spacing: density.pillSpacing) {
			ForEach(pills) { pill in
				let toneColor = pill.tone.color(for: release.accent)
				let isNeutral = pill.tone == .neutral
				HStack(spacing: 5) {
					if let icon = pill.icon, !icon.isEmpty {
						Image(systemName: icon)
							.font(.system(size: density.pillIconSize, weight: .bold))
							.foregroundStyle(isNeutral ? Color.white.opacity(Double(0.75)) : toneColor)
					}
					
					Text(pill.text)
						.font(.system(size: density.pillFontSize, weight: .semibold))
						.foregroundStyle(isNeutral ? Color.white.opacity(Double(0.86)) : toneColor)
				}
				.padding(.horizontal, density.pillHorizontalPadding)
				.padding(.vertical, density.pillVerticalPadding)
				.background(
					isNeutral ? Color.white.opacity(Double(0.065)) : toneColor.opacity(Double(0.15)),
					in: Capsule()
				)
				.overlay {
					Capsule()
						.strokeBorder(
							isNeutral ? Color.white.opacity(Double(0.10)) : toneColor.opacity(Double(0.28)),
							lineWidth: 1
						)
				}
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
	
	private func calloutContent(_ callout: ReleaseCardModule.Callout, density: LayoutDensity) -> some View {
		let toneColor = callout.tone.color(for: release.accent)
		return VStack(alignment: .leading, spacing: density.isUltraCompact ? 4 : 6) {
			HStack {
				Text(callout.eyebrow.uppercased())
					.font(.system(size: 9.5, weight: .bold))
					.tracking(0.9)
					.foregroundStyle(toneColor)
				
				Spacer(minLength: 6)
				
				if let badge = callout.badge, !badge.isEmpty {
					Text(badge.uppercased())
						.font(.system(size: 9, weight: .heavy))
						.foregroundStyle(toneColor)
						.padding(.horizontal, 7)
						.padding(.vertical, 2.5)
						.background(toneColor.opacity(Double(0.18)), in: Capsule())
				}
			}
			
			Text(callout.headline)
				.font(.system(size: density.isUltraCompact ? 13 : 14, weight: .heavy))
				.foregroundStyle(.white)
				.fixedSize(horizontal: false, vertical: true)
			
			Text(callout.body)
				.font(.system(size: density.isUltraCompact ? 10.5 : 11.5, weight: .medium))
				.foregroundStyle(.white.opacity(Double(0.72)))
				.lineSpacing(Double(1.5))
				.lineLimit(density.calloutBodyLineLimit)
				.fixedSize(horizontal: false, vertical: true)
		}
		.padding(density.modulePadding)
		.frame(maxWidth: .infinity, alignment: .leading)
		.background(toneColor.opacity(Double(0.12)), in: RoundedRectangle(cornerRadius: density.moduleCornerRadius, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: density.moduleCornerRadius, style: .continuous)
				.strokeBorder(toneColor.opacity(Double(0.28)), lineWidth: 1)
		}
	}
	
	private func resolveUIImage(for source: ReleaseImageSource) -> UIImage? {
		if let cached = resolvedImages[source.cacheKey] {
			return cached
		}
		if case .bundledAsset(let name) = source {
			return UIImage.bundledAsset(named: name)
		}
		return nil
	}
	
	// MARK: - Footer
	
	@ViewBuilder
	private func footerView(isStory: Bool) -> some View {
		if showGitHubFooter {
			HStack(alignment: .center, spacing: 10) {
				VStack(alignment: .leading, spacing: 2) {
					HStack(spacing: 5) {
						Image(systemName: "chevron.left.forwardslash.chevron.right")
							.font(.system(size: 9, weight: .bold))
							.foregroundStyle(release.accent.primary)
						
						Text("github.com/\(release.repoSlug)")
							.font(.system(size: isStory ? 9 : 9.5, weight: .semibold, design: .monospaced))
							.foregroundStyle(.white.opacity(Double(0.64)))
							.lineLimit(1)
							.minimumScaleFactor(0.8)
					}
					
					Text("Recon Bolt Revived · Open-Source VALORANT iOS Companion")
						.font(.system(size: isStory ? 8 : 8.5, weight: .medium))
						.foregroundStyle(.white.opacity(Double(0.38)))
						.lineLimit(1)
						.minimumScaleFactor(0.85)
				}
				
				Spacer(minLength: 6)
				
				ShareCardWatermarkBadge()
			}
			.padding(.top, isStory ? 0 : 2)
		} else {
			ShareCardFooterRow()
				.padding(.top, isStory ? 0 : 2)
		}
	}
}
