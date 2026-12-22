import ReconBoltWidgetCore
import SwiftUI
import PhotosUI
import ValorantAPI
import ImageIO

// MARK: - Valorant Geometric Emblem

/// Crisp geometric V-chevron silhouette evoking VALORANT's tactical emblem.
struct ValorantEmblemShape: Shape {
	func path(in rect: CGRect) -> Path {
		let w = rect.width
		let h = rect.height
		var path = Path()
		
		// Left primary angled blade
		path.move(to: CGPoint(x: rect.minX + w * 0.04, y: rect.minY + h * 0.14))
		path.addLine(to: CGPoint(x: rect.minX + w * 0.04, y: rect.minY + h * 0.44))
		path.addLine(to: CGPoint(x: rect.minX + w * 0.46, y: rect.minY + h * 0.86))
		path.addLine(to: CGPoint(x: rect.minX + w * 0.64, y: rect.minY + h * 0.86))
		path.closeSubpath()
		
		// Right secondary angled blade
		path.move(to: CGPoint(x: rect.minX + w * 0.96, y: rect.minY + h * 0.14))
		path.addLine(to: CGPoint(x: rect.minX + w * 0.96, y: rect.minY + h * 0.44))
		path.addLine(to: CGPoint(x: rect.minX + w * 0.76, y: rect.minY + h * 0.64))
		path.addLine(to: CGPoint(x: rect.minX + w * 0.55, y: rect.minY + h * 0.64))
		path.closeSubpath()
		
		return path
	}
}

/// Minimal L-shaped corner bracket used to frame the fixed Instagram Story safe zone.
struct TacticalCornerBracket: Shape {
	enum Corner {
		case topLeading
		case topTrailing
		case bottomLeading
		case bottomTrailing
	}
	
	let corner: Corner
	
	func path(in rect: CGRect) -> Path {
		var path = Path()
		switch corner {
		case .topLeading:
			path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
			path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
			path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
		case .topTrailing:
			path.move(to: CGPoint(x: rect.minX, y: rect.minY))
			path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
			path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
		case .bottomLeading:
			path.move(to: CGPoint(x: rect.minX, y: rect.minY))
			path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
			path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
		case .bottomTrailing:
			path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
			path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
			path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
		}
		return path
	}
}

// MARK: - Release Share Card Sheet

struct ReleaseShareCardSheet: View {
	@ObservedObject var iconManager: AppIconManager
	
	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons
	@Environment(\.imageManager) private var imageManager
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var selectedReleaseID: String = AppReleaseCatalog.latest.id
	@State private var selectedFormat: ReleaseCardFormat = .instagramStory
	@State private var disabledModuleIDs: Set<String> = []
	@State private var showValorantAccents = true
	@State private var useCurrentAppIcon = false
	@State private var showGitHubFooter = true
	@State private var showSafeZoneGuides = false
	@State private var pickedPhotoItems: [PhotosPickerItem] = []
	@State private var attachedScreenshots: [AttachedScreenshot] = []
	@State private var screenshotCaption = ""
	@State private var isLoadingPhotos = false
	@State private var preloadedImages: [String: UIImage] = [:]
	@State private var renderedImage: UIImage?
	@State private var isPreparing = true
	@State private var didCopyImage = false
	
	private struct AttachedScreenshot: Identifiable, Equatable {
		let id: UUID
		let image: UIImage
	}
	
	private struct RenderTrigger: Equatable {
		let releaseID: String
		let format: ReleaseCardFormat
		let disabledModuleIDs: [String]
		let showValorantAccents: Bool
		let useCurrentAppIcon: Bool
		let showGitHubFooter: Bool
		let screenshotIDs: [UUID]
		let screenshotCaption: String
		let assetsVersion: AssetVersion?
	}
	
	private var selectedRelease: AppReleaseCard {
		AppReleaseCatalog.releases.first { $0.id == selectedReleaseID } ?? AppReleaseCatalog.latest
	}
	
	private var activeModules: [ReleaseCardModule] {
		selectedRelease.modules.filter { !disabledModuleIDs.contains($0.id) }
	}
	
	private var selectedAppIconImage: UIImage? {
		let assetName = useCurrentAppIcon
			? "app icons/\(iconManager.currentIcon.key ?? "AppIconBlueprintBlue")"
			: selectedRelease.defaultAppIconAsset
		return UIImage.bundledAsset(named: assetName)
	}
	
	private var releaseBinding: Binding<AppReleaseCard> {
		Binding(
			get: { selectedRelease },
			set: { newValue in
				guard newValue.id != selectedReleaseID else { return }
				selectedReleaseID = newValue.id
				disabledModuleIDs = []
			}
		)
	}
	
	private var renderTrigger: RenderTrigger {
		RenderTrigger(
			releaseID: selectedRelease.id,
			format: selectedFormat,
			disabledModuleIDs: disabledModuleIDs.sorted(),
			showValorantAccents: showValorantAccents,
			useCurrentAppIcon: useCurrentAppIcon,
			showGitHubFooter: showGitHubFooter,
			screenshotIDs: attachedScreenshots.map(\.id),
			screenshotCaption: screenshotCaption,
			assetsVersion: assets?.version
		)
	}
	
	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(spacing: 18) {
					previewSection
					
					ReconSegmentedBar(
						options: ReleaseCardFormat.allCases,
						selection: $selectedFormat,
						label: { $0.displayTitle },
						icon: { $0.icon }
					)
					
					if AppReleaseCatalog.releases.count > 1 {
						ReconSegmentedBar(
							options: AppReleaseCatalog.releases,
							selection: releaseBinding,
							isScrollable: true,
							label: { $0.versionTag }
						)
					}
					
					modulesSection
					
					customVisualsSection
					
					styleSection
					
					ShareCardActionButtons(
						renderedImage: renderedImage,
						isPreparing: isPreparing,
						shareTitle: selectedFormat.shareButtonTitle,
						previewTitle: selectedFormat == .instagramStory
							? String(localized: "Recon Bolt Revived \(selectedRelease.versionTag) Story")
							: "Recon Bolt Revived \(selectedRelease.versionTag)",
						didCopyImage: $didCopyImage
					)
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle("Share GitHub Release")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button {
						dismiss()
					} label: {
						Image(systemName: "xmark")
							.font(.subheadline.weight(.bold))
							.foregroundStyle(.tint)
					}
				}
				
				ToolbarItem(placement: .primaryAction) {
					Link(destination: selectedRelease.releaseURL) {
						Image(systemName: "arrow.up.right.square")
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(.tint)
					}
				}
			}
			.onChange(of: pickedPhotoItems) { newItems in
				guard !newItems.isEmpty else { return }
				Task {
					await loadPickedPhotos(newItems)
				}
			}
			.task(id: renderTrigger) {
				await prepareAndRender()
			}
		}
	}
	
	@ViewBuilder
	private var previewSection: some View {
		VStack(spacing: 10) {
			if selectedFormat == .instagramStory {
				let previewScale: CGFloat = 0.74
				ReleaseShareCardCanvas(
					release: selectedRelease,
					modules: activeModules,
					appIconImage: selectedAppIconImage,
					resolvedImages: preloadedImages,
					attachedScreenshots: attachedScreenshots.map(\.image),
					screenshotCaption: screenshotCaption,
					format: .instagramStory,
					showValorantAccents: showValorantAccents,
					showGitHubFooter: showGitHubFooter,
					showSafeZoneGuides: showSafeZoneGuides,
					clipCorners: true
				)
				.scaleEffect(previewScale)
				.frame(width: 360 * previewScale, height: 640 * previewScale)
				.shadow(
					color: .black.opacity(Double(colorScheme == .dark ? 0.45 : 0.16)),
					radius: colorScheme == .dark ? 20 : 12,
					y: colorScheme == .dark ? 10 : 6
				)
			} else {
				ReleaseShareCardCanvas(
					release: selectedRelease,
					modules: activeModules,
					appIconImage: selectedAppIconImage,
					resolvedImages: preloadedImages,
					attachedScreenshots: attachedScreenshots.map(\.image),
					screenshotCaption: screenshotCaption,
					format: .card,
					showValorantAccents: showValorantAccents,
					showGitHubFooter: showGitHubFooter,
					showSafeZoneGuides: false,
					clipCorners: true
				)
				.frame(maxWidth: 380)
				.shadow(
					color: .black.opacity(Double(colorScheme == .dark ? 0.45 : 0.16)),
					radius: colorScheme == .dark ? 20 : 12,
					y: colorScheme == .dark ? 10 : 6
				)
			}
			
			Text(selectedFormat.formatBadgeText)
				.font(.caption.weight(.semibold).monospacedDigit())
				.foregroundStyle(.secondary)
		}
	}
	
	// MARK: - Controls
	
	private var modulesSection: some View {
		VStack(alignment: .leading, spacing: 8) {
			SettingsSectionHeader("Card Modules")
			
			SettingsCard {
				ForEach(Array(selectedRelease.modules.enumerated()), id: \.element.id) { index, module in
					if index > 0 {
						SettingsRowDivider(leadingInset: 48)
					}
					Toggle(isOn: moduleToggleBinding(for: module.id)) {
						HStack(spacing: 12) {
							Image(systemName: module.icon)
								.font(.system(size: 13, weight: .semibold))
								.foregroundStyle(.tint)
								.frame(width: 24)
							
							Text(module.controlLabel)
								.font(.subheadline.weight(.medium))
								.foregroundStyle(.primary)
						}
					}
					.padding(.horizontal, 16)
					.padding(.vertical, 12)
				}
			}
		}
	}
	
	private var customVisualsSection: some View {
		VStack(alignment: .leading, spacing: 8) {
			SettingsSectionHeader("Custom Visuals")
			
			SettingsCard {
				PhotosPicker(selection: $pickedPhotoItems, maxSelectionCount: 2, matching: .images) {
					HStack(spacing: 12) {
						Image(systemName: "photo.on.rectangle.angled")
							.font(.system(size: 14, weight: .semibold))
							.foregroundStyle(.tint)
							.frame(width: 24)
						
						Text("Attach Screenshots")
							.font(.subheadline.weight(.medium))
							.foregroundStyle(.primary)
						
						Spacer()
						
						if isLoadingPhotos {
							ProgressView()
								.controlSize(.small)
						} else if attachedScreenshots.isEmpty {
							Text("Up to 2")
								.font(.caption.weight(.semibold).monospacedDigit())
								.foregroundStyle(.secondary)
						} else {
							Text(verbatim: "\(attachedScreenshots.count)/2")
								.font(.caption.weight(.semibold).monospacedDigit())
								.foregroundStyle(.secondary)
						}
						
						Image(systemName: "chevron.right")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.tertiary)
					}
					.padding(.horizontal, 16)
					.padding(.vertical, 12)
					.contentShape(Rectangle())
				}
				.buttonStyle(.reconCardPress)
				
				if !attachedScreenshots.isEmpty {
					SettingsRowDivider(leadingInset: 16)
					
					HStack(spacing: 10) {
						ForEach(attachedScreenshots) { item in
							ZStack(alignment: .topTrailing) {
								Image(uiImage: item.image)
									.resizable()
									.scaledToFill()
									.frame(width: 56, height: 56)
									.clipped()
									.clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
									.overlay {
										RoundedRectangle(cornerRadius: 10, style: .continuous)
											.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.75)
									}
								
								Button {
									attachedScreenshots.removeAll { $0.id == item.id }
								} label: {
									Image(systemName: "xmark.circle.fill")
										.font(.system(size: 15))
										.symbolRenderingMode(.palette)
										.foregroundStyle(.white, Color.black.opacity(Double(0.7)))
								}
								.offset(x: 4, y: -4)
							}
						}
						
						Spacer()
						
						Button("Clear") {
							attachedScreenshots = []
							screenshotCaption = ""
						}
						.font(.caption.weight(.bold))
						.foregroundStyle(Color.valorantRed)
						.padding(.horizontal, 10)
						.padding(.vertical, 5)
						.background(Color.valorantRed.opacity(Double(0.14)), in: Capsule())
					}
					.padding(.horizontal, 16)
					.padding(.vertical, 12)
					
					SettingsRowDivider(leadingInset: 16)
					
					TextField("Optional visual caption (e.g. New UI)", text: $screenshotCaption)
						.font(.subheadline)
						.textInputAutocapitalization(.sentences)
						.padding(.horizontal, 16)
						.padding(.vertical, 12)
				}
			}
		}
	}
	
	private var styleSection: some View {
		VStack(alignment: .leading, spacing: 8) {
			SettingsSectionHeader("Card Style")
			
			SettingsCard {
				Toggle("Valorant Visual Accents", isOn: $showValorantAccents)
					.padding(.horizontal, 16)
					.padding(.vertical, 12)
				SettingsRowDivider(leadingInset: 16)
				Toggle("Use Current App Icon", isOn: $useCurrentAppIcon)
					.padding(.horizontal, 16)
					.padding(.vertical, 12)
				SettingsRowDivider(leadingInset: 16)
				Toggle("Show GitHub Link Footer", isOn: $showGitHubFooter)
					.padding(.horizontal, 16)
					.padding(.vertical, 12)
				
				if selectedFormat == .instagramStory {
					SettingsRowDivider(leadingInset: 16)
					Toggle("Preview IG Safe Zones", isOn: $showSafeZoneGuides)
						.padding(.horizontal, 16)
						.padding(.vertical, 12)
				}
			}
			
			if selectedFormat == .instagramStory {
				SettingsFooter("Fixed 1080 × 1920 (9:16) layout keeping all elements inside Instagram Story safe zones (228 px top · 240 px bottom · 30 px sides).")
			}
		}
	}
	
	private func moduleToggleBinding(for moduleID: String) -> Binding<Bool> {
		Binding(
			get: { !disabledModuleIDs.contains(moduleID) },
			set: { isEnabled in
				if isEnabled {
					disabledModuleIDs.remove(moduleID)
				} else {
					disabledModuleIDs.insert(moduleID)
				}
			}
		)
	}
	
	// MARK: - Photo Attachment & Snapshot Rendering
	
	@MainActor
	private func loadPickedPhotos(_ items: [PhotosPickerItem]) async {
		isLoadingPhotos = true
		pickedPhotoItems = []
		defer { isLoadingPhotos = false }
		
		var loaded: [AttachedScreenshot] = []
		for item in items.prefix(2) {
			guard let rawData = try? await item.loadTransferable(type: Data.self) else { continue }
			let downscaled = await Task.detached(priority: .userInitiated) {
				Self.downscaledImage(from: rawData, maxDimension: 1200)
			}.value
			if let downscaled {
				loaded.append(AttachedScreenshot(id: UUID(), image: downscaled))
			}
		}
		
		guard !loaded.isEmpty else { return }
		if loaded.count >= 2 {
			attachedScreenshots = Array(loaded.prefix(2))
		} else {
			attachedScreenshots = Array((attachedScreenshots + loaded).suffix(2))
		}
	}
	
	private nonisolated static func downscaledImage(from rawData: Data, maxDimension: CGFloat) -> UIImage? {
		let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
		if let source = CGImageSourceCreateWithData(rawData as CFData, sourceOptions) {
			let thumbOptions: [CFString: Any] = [
				kCGImageSourceCreateThumbnailFromImageAlways: true,
				kCGImageSourceThumbnailMaxPixelSize: maxDimension,
				kCGImageSourceCreateThumbnailWithTransform: true,
				kCGImageSourceShouldCacheImmediately: false,
			]
			if let cgThumb = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbOptions as CFDictionary) {
				return UIImage(cgImage: cgThumb)
			}
		}
		return UIImage(data: rawData)
	}
	
	@MainActor
	private func prepareAndRender() async {
		renderedImage = nil
		isPreparing = true
		
		var loaded = preloadedImages
		var assetTargets: [(key: String, asset: AssetImage, bucket: ImageBucket)] = []
		
		for module in activeModules {
			guard case .imageShowcase(let showcase) = module.kind else { continue }
			for item in showcase.items {
				switch item.source {
				case .bundledAsset(let name):
					if loaded[item.source.cacheKey] == nil, let image = UIImage.bundledAsset(named: name) {
						loaded[item.source.cacheKey] = image
					}
				default:
					if let resolved = item.source.resolveAsset(assets: assets, seasons: seasons) {
						assetTargets.append((item.source.cacheKey, resolved.asset, resolved.bucket))
					}
				}
			}
		}
		
		if showValorantAccents {
			if let vandalIcon = assets?.weapons[.vandal]?.killStreamIcon {
				assetTargets.append(("__valorant_vandal", vandalIcon, .banner))
			}
			if let radiantResolved = ReleaseImageSource.valorantRankIcon.resolveAsset(assets: assets, seasons: seasons) {
				assetTargets.append(("__valorant_radiant", radiantResolved.asset, radiantResolved.bucket))
			}
		}
		
		var missing: [(key: String, asset: AssetImage, bucket: ImageBucket)] = []
		var seenKeys: Set<String> = []
		for target in assetTargets where loaded[target.key] == nil && seenKeys.insert(target.key).inserted {
			if let cached = imageManager.cachedImage(for: target.asset, bucket: target.bucket) {
				loaded[target.key] = cached
			} else {
				missing.append(target)
			}
		}
		
		if !missing.isEmpty {
			await withTaskGroup(of: (String, UIImage?).self) { group in
				for target in missing {
					group.addTask {
						let image = await imageManager.awaitImage(for: target.asset, bucket: target.bucket)
						return (target.key, image)
					}
				}
				for await (key, image) in group {
					if let image {
						loaded[key] = image
					}
				}
			}
		}
		
		guard !Task.isCancelled else { return }
		preloadedImages = loaded
		
		let snapshot = ReleaseShareCardCanvas(
			release: selectedRelease,
			modules: activeModules,
			appIconImage: selectedAppIconImage,
			resolvedImages: loaded,
			attachedScreenshots: attachedScreenshots.map(\.image),
			screenshotCaption: screenshotCaption,
			format: selectedFormat,
			showValorantAccents: showValorantAccents,
			showGitHubFooter: showGitHubFooter,
			showSafeZoneGuides: false,
			clipCorners: false
		)
		
		await Task.yield()
		guard !Task.isCancelled else { return }
		
		renderedImage = ShareCardRenderer.render(
			snapshot,
			width: selectedFormat.canvasWidth,
			scale: selectedFormat.exportScale
		)
		isPreparing = false
	}
}
