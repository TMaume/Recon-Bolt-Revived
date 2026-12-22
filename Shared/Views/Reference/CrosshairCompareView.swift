import ReconBoltWidgetCore
import SwiftUI
import UIKit

struct CrosshairCompareView: View {
	enum StageMode: String, CaseIterable, Identifiable {
		case sideBySide = "Side by Side"
		case overlay = "Overlay"
		
		var id: String { rawValue }
		var localizedTitle: LocalizedStringKey { LocalizedStringKey(rawValue) }
	}
	
	@State private var leftProfile: CrosshairProfile
	@State private var rightProfile: CrosshairProfile
	let availableProfiles: [CrosshairProfile]
	var onSelectWinner: ((CrosshairProfile) -> Void)?
	
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var stageMode: StageMode = .sideBySide
	@State private var previewBackground: CrosshairPreviewBackground
	@State private var zoomScale: Double = Double(2.8)
	@State private var overlayRightOpacity: Double = Double(0.7)
	@State private var showOnlyDifferences = false
	@State private var isHoldingSoloOverlay = false
	@State private var isShowingBackgroundPicker = false
	@State private var pickerTargetIsRight: Bool?
	@State private var copiedSide: String?
	@State private var statusBanner: String?
	@State private var exportedImage: UIImage?
	
	init(
		initialLeft: CrosshairProfile,
		initialRight: CrosshairProfile,
		availableProfiles: [CrosshairProfile],
		initialBackground: CrosshairPreviewBackground = .dark,
		onSelectWinner: ((CrosshairProfile) -> Void)? = nil
	) {
		self._leftProfile = State(initialValue: initialLeft)
		self._rightProfile = State(initialValue: initialRight)
		self._previewBackground = State(initialValue: initialBackground)
		self.availableProfiles = availableProfiles
		self.onSelectWinner = onSelectWinner
	}
	
	var body: some View {
		ScrollView {
			VStack(spacing: 16) {
				if let statusBanner {
					HStack(spacing: 8) {
						Image(systemName: "checkmark.circle.fill")
							.foregroundStyle(Color.valorantPositive)
						Text(statusBanner)
							.font(.caption.weight(.semibold))
						Spacer()
					}
					.padding(12)
					.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme, accentTint: .valorantPositive)
				}
				
				stageCard
				quickActionsCard
				exportComparisonRow
				CrosshairCompareDiffSection(
					left: leftProfile.primary,
					right: rightProfile.primary,
					leftName: leftProfile.name,
					rightName: rightProfile.name,
					showOnlyDifferences: $showOnlyDifferences
				)
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Compare Crosshairs")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .cancellationAction) {
				Button("Close") { dismiss() }
			}
			ToolbarItem(placement: .navigationBarTrailing) {
				Button {
					let temp = leftProfile
					leftProfile = rightProfile
					rightProfile = temp
				} label: {
					Label("Swap", systemImage: "arrow.left.arrow.right")
				}
			}
		}
		.sheet(isPresented: $isShowingBackgroundPicker) {
			NavigationStack {
				CrosshairBackgroundPickerSheet(
					selectedBackground: $previewBackground,
					previewLayer: leftProfile.primary
				)
			}
		}
		.task(id: "\(leftProfile.shareCode)|\(rightProfile.shareCode)|\(previewBackground.id)") {
			await Task.yield()
			guard !Task.isCancelled else { return }
			exportedImage = renderComparisonImage()
		}
		.sheet(isPresented: Binding(
			get: { pickerTargetIsRight != nil },
			set: { if !$0 { pickerTargetIsRight = nil } }
		)) {
			NavigationStack {
				CrosshairComparePickerSheet(
					profiles: availableProfiles,
					onPick: { picked in
						if pickerTargetIsRight == true {
							rightProfile = picked
						} else {
							leftProfile = picked
						}
						pickerTargetIsRight = nil
					}
				)
			}
		}
	}
	
	private var stageCard: some View {
		VStack(spacing: 12) {
			Picker("Mode", selection: $stageMode) {
				ForEach(StageMode.allCases) { mode in
					Text(mode.localizedTitle).tag(mode)
				}
			}
			.pickerStyle(.segmented)
			
			if stageMode == .sideBySide {
				HStack(spacing: 10) {
					stagePane(profile: leftProfile, tag: "A", isRight: false)
					stagePane(profile: rightProfile, tag: "B", isRight: true)
				}
			} else {
				overlayStage
			}
			
			CrosshairQuickBackgroundStrip(selectedBackground: $previewBackground) {
				isShowingBackgroundPicker = true
			}
			
			VStack(spacing: 8) {
				HStack {
					Text("Zoom")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.secondary)
					Spacer()
					Text("\(CrosshairCodeCodec.formatNumber(zoomScale))×")
						.font(.caption.weight(.semibold).monospacedDigit())
						.foregroundStyle(.secondary)
				}
				Slider(value: $zoomScale, in: Double(1.5)...Double(5.0), step: Double(0.25))
				
				if stageMode == .overlay {
					HStack {
						Text("B Opacity")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.secondary)
						Spacer()
						Text("\(Int((overlayRightOpacity * Double(100)).rounded()))%")
							.font(.caption.weight(.semibold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
					Slider(value: $overlayRightOpacity, in: Double(0.1)...Double(1.0), step: Double(0.05))
				}
			}
		}
		.padding(14)
		.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme)
	}
	
	private func stagePane(profile: CrosshairProfile, tag: String, isRight: Bool) -> some View {
		VStack(alignment: .leading, spacing: 6) {
			ZStack(alignment: .topLeading) {
				CrosshairStageBackground(style: previewBackground)
				CrosshairCanvasView(layer: profile.primary, scale: CGFloat(zoomScale))
					.frame(maxWidth: .infinity, maxHeight: .infinity)
				Text(tag)
					.font(.caption2.weight(.heavy))
					.foregroundStyle(.white)
					.padding(.horizontal, 7)
					.padding(.vertical, 3)
					.background(
						(isRight ? Color.valorantBlue : Color.accentColor).opacity(Double(0.85)),
						in: Capsule()
					)
					.padding(8)
			}
			.aspectRatio(1, contentMode: .fit)
			.clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
			
			Button {
				pickerTargetIsRight = isRight
			} label: {
				HStack(spacing: 4) {
					Text(profile.name)
						.font(.caption.weight(.bold))
						.lineLimit(1)
					Spacer(minLength: 2)
					Image(systemName: "chevron.up.chevron.down")
						.font(.caption2.weight(.semibold))
						.foregroundStyle(.secondary)
				}
				.foregroundStyle(.primary)
			}
			.buttonStyle(.plain)
		}
		.frame(maxWidth: .infinity)
	}
	
	private var overlayStage: some View {
		VStack(spacing: 8) {
			ZStack(alignment: .topTrailing) {
				CrosshairStageBackground(style: previewBackground)
				
				if !isHoldingSoloOverlay {
					CrosshairCanvasView(layer: leftProfile.primary, scale: CGFloat(zoomScale))
						.frame(maxWidth: .infinity, maxHeight: .infinity)
				}
				
				CrosshairCanvasView(layer: rightProfile.primary, scale: CGFloat(zoomScale))
					.opacity(isHoldingSoloOverlay ? Double(1) : overlayRightOpacity)
					.frame(maxWidth: .infinity, maxHeight: .infinity)
				
				Text(isHoldingSoloOverlay ? LocalizedStringKey("Showing B Only") : LocalizedStringKey("A + B"))
					.font(.caption2.weight(.bold))
					.foregroundStyle(.white)
					.padding(.horizontal, 9)
					.padding(.vertical, 5)
					.background(.black.opacity(Double(0.55)), in: Capsule())
					.padding(10)
			}
			.frame(height: 220)
			.clipShape(RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
			.onLongPressGesture(minimumDuration: 0.05, pressing: { pressing in
				isHoldingSoloOverlay = pressing
			}, perform: {})
			
			HStack {
				Button { pickerTargetIsRight = false } label: {
					Label("A: \(leftProfile.name)", systemImage: "a.circle.fill")
						.font(.caption.weight(.semibold))
						.lineLimit(1)
				}
				.buttonStyle(.plain)
				
				Spacer()
				
				Text("Hold stage for B")
					.font(.caption2)
					.foregroundStyle(.secondary)
				
				Spacer()
				
				Button { pickerTargetIsRight = true } label: {
					Label("B: \(rightProfile.name)", systemImage: "b.circle.fill")
						.font(.caption.weight(.semibold))
						.lineLimit(1)
				}
				.buttonStyle(.plain)
			}
		}
	}
	
	private var quickActionsCard: some View {
		HStack(spacing: 8) {
			copyButton(for: leftProfile, side: "A")
			copyButton(for: rightProfile, side: "B")
			if let onSelectWinner {
				Menu {
					Button("Use A (\(leftProfile.name))") {
						onSelectWinner(leftProfile)
						dismiss()
					}
					Button("Use B (\(rightProfile.name))") {
						onSelectWinner(rightProfile)
						dismiss()
					}
				} label: {
					Label("Use", systemImage: "checkmark.circle.fill")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.white)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 10)
						.background(Color.accentColor, in: Capsule())
				}
			}
		}
	}
	
	private var exportComparisonRow: some View {
		HStack(spacing: 8) {
			Button {
				let image = renderComparisonImage()
				exportedImage = image
				if let image {
					UIPasteboard.general.image = image
					AppHaptics.impact(.light)
					statusBanner = String(localized: "Comparison image copied to clipboard.")
				}
			} label: {
				Label("Copy Comparison Image", systemImage: "photo.on.rectangle")
					.font(.caption.weight(.semibold))
					.foregroundStyle(Color.accentColor)
					.frame(maxWidth: .infinity)
					.padding(.vertical, 10)
					.background(Color.accentColor.opacity(Double(0.14)), in: Capsule())
			}
			.buttonStyle(.reconCardPress)
			
			if let image = exportedImage {
				ShareLink(
					item: Image(uiImage: image),
					preview: SharePreview(
						String(localized: "\(leftProfile.name) vs \(rightProfile.name)"),
						image: Image(uiImage: image)
					)
				) {
					Label("Share Image", systemImage: "square.and.arrow.up")
						.font(.caption.weight(.semibold))
						.foregroundStyle(Color.accentColor)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 10)
						.background(Color.accentColor.opacity(Double(0.14)), in: Capsule())
				}
				.buttonStyle(.reconCardPress)
			}
		}
	}
	
	@MainActor
	private func renderComparisonImage() -> UIImage? {
		let card = CrosshairCompareShareCard(
			leftProfile: leftProfile,
			rightProfile: rightProfile,
			background: previewBackground
		)
		let renderer = ImageRenderer(content: card)
		renderer.scale = 3.0
		return renderer.uiImage
	}
	
	private func copyButton(for profile: CrosshairProfile, side: String) -> some View {
		let isCopied = copiedSide == side
		return Button {
			UIPasteboard.general.string = profile.shareCode
			AppHaptics.impact(.light)
			copiedSide = side
			statusBanner = String(localized: "Copied \(side) (\(profile.name)) code.")
		} label: {
			Label(
				isCopied ? String(localized: "Copied \(side)") : String(localized: "Copy \(side)"),
				systemImage: isCopied ? "checkmark" : "doc.on.doc"
			)
				.font(.caption.weight(.semibold))
				.foregroundStyle(isCopied ? Color.valorantPositive : Color.accentColor)
				.frame(maxWidth: .infinity)
				.padding(.vertical, 10)
				.background(
					(isCopied ? Color.valorantPositive : Color.accentColor).opacity(Double(0.14)),
					in: Capsule()
				)
		}
		.buttonStyle(.reconCardPress)
	}
}

private struct CrosshairCompareDiffSection: View {
	let left: CrosshairLayerSettings
	let right: CrosshairLayerSettings
	let leftName: String
	let rightName: String
	@Binding var showOnlyDifferences: Bool
	@Environment(\.colorScheme) private var colorScheme
	
	private struct DiffRow: Identifiable {
		let id: String
		let label: LocalizedStringKey
		let leftValue: String
		let rightValue: String
		var differs: Bool { leftValue != rightValue }
	}
	
	private var rows: [DiffRow] {
		let all: [DiffRow] = [
			DiffRow(id: "color", label: "Color", leftValue: left.resolvedColorName, rightValue: right.resolvedColorName),
			DiffRow(
				id: "outlines",
				label: "Outlines",
				leftValue: formatOutlines(left),
				rightValue: formatOutlines(right)
			),
			DiffRow(
				id: "dot",
				label: "Center Dot",
				leftValue: formatDot(left),
				rightValue: formatDot(right)
			),
			DiffRow(id: "inner", label: "Inner Lines", leftValue: formatLines(left.innerLines), rightValue: formatLines(right.innerLines)),
			DiffRow(id: "outer", label: "Outer Lines", leftValue: formatLines(left.outerLines), rightValue: formatLines(right.outerLines)),
			DiffRow(
				id: "fade",
				label: "Firing Fade",
				leftValue: left.fadeWithFiringError ? String(localized: "On") : String(localized: "Off"),
				rightValue: right.fadeWithFiringError ? String(localized: "On") : String(localized: "Off")
			),
		]
		return showOnlyDifferences ? all.filter(\.differs) : all
	}
	
	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			HStack {
				ReconSectionHeader("Parameter Comparison", systemImage: "slider.horizontal.3")
				Spacer()
				Toggle("Diffs Only", isOn: $showOnlyDifferences)
					.labelsHidden()
				Text("Diffs Only")
					.font(.caption.weight(.medium))
					.foregroundStyle(.secondary)
			}
			
			VStack(spacing: 0) {
				HStack {
					Text("Setting").frame(maxWidth: .infinity, alignment: .leading)
					Text("A: \(leftName)").lineLimit(1).frame(maxWidth: .infinity, alignment: .trailing)
					Text("B: \(rightName)").lineLimit(1).frame(maxWidth: .infinity, alignment: .trailing)
				}
				.font(.caption2.weight(.bold))
				.foregroundStyle(.secondary)
				.padding(.horizontal, 14)
				.padding(.vertical, 10)
				
				Divider().opacity(Double(0.25))
				
				if rows.isEmpty {
					Text("Both crosshairs have identical primary parameters.")
						.font(.caption)
						.foregroundStyle(.secondary)
						.padding(14)
				} else {
					ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
						HStack(spacing: 8) {
							HStack(spacing: 5) {
								if row.differs {
									Circle()
										.fill(Color.accentColor)
										.frame(width: 6, height: 6)
								}
								Text(row.label)
									.font(.caption.weight(.semibold))
							}
							.frame(maxWidth: .infinity, alignment: .leading)
							
							Text(row.leftValue)
								.font(.caption2.monospacedDigit())
								.foregroundStyle(row.differs ? .primary : .secondary)
								.frame(maxWidth: .infinity, alignment: .trailing)
							
							Text(row.rightValue)
								.font(.caption2.monospacedDigit())
								.foregroundStyle(row.differs ? .primary : .secondary)
								.frame(maxWidth: .infinity, alignment: .trailing)
						}
						.padding(.horizontal, 14)
						.padding(.vertical, 10)
						
						if index < rows.count - 1 {
							Divider().opacity(Double(0.2))
						}
					}
				}
			}
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
	
	private func formatOutlines(_ layer: CrosshairLayerSettings) -> String {
		guard layer.outlinesEnabled else { return String(localized: "Off") }
		let thick = CrosshairCodeCodec.formatNumber(layer.outlineThickness)
		let alpha = CrosshairCodeCodec.formatNumber(layer.outlineOpacity)
		return "\(thick)px · \(alpha)"
	}
	
	private func formatDot(_ layer: CrosshairLayerSettings) -> String {
		guard layer.centerDotEnabled else { return String(localized: "Off") }
		let thick = CrosshairCodeCodec.formatNumber(layer.centerDotThickness)
		let alpha = CrosshairCodeCodec.formatNumber(layer.centerDotOpacity)
		return "\(thick)px · \(alpha)"
	}
	
	private func formatLines(_ lines: CrosshairLineSettings) -> String {
		guard lines.isShown else { return String(localized: "Off") }
		let alpha = CrosshairCodeCodec.formatNumber(lines.opacity)
		let len = CrosshairCodeCodec.formatNumber(lines.length)
		let thick = CrosshairCodeCodec.formatNumber(lines.thickness)
		let off = CrosshairCodeCodec.formatNumber(lines.offset)
		return "\(alpha)-\(len)-\(thick)-\(off)"
	}
}

private struct CrosshairComparePickerSheet: View {
	let profiles: [CrosshairProfile]
	let onPick: (CrosshairProfile) -> Void
	@Environment(\.dismiss) private var dismiss
	@State private var pasteCode = ""
	@State private var pasteError: String?
	
	var body: some View {
		List {
			Section("Paste Code") {
				HStack {
					TextField("0;P;c;5;...", text: $pasteCode)
						.font(.system(.caption, design: .monospaced))
						.autocorrectionDisabled()
					Button("Apply") {
						if var parsed = CrosshairCodeCodec.parse(pasteCode) {
							parsed.name = String(localized: "Pasted")
							onPick(parsed)
						} else {
							pasteError = String(localized: "Invalid crosshair code.")
						}
					}
					.disabled(pasteCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
				}
				if let pasteError {
					Text(pasteError)
						.font(.caption)
						.foregroundStyle(Color.valorantRed)
				}
			}
			
			Section("Profiles") {
				ForEach(profiles, id: \.shareCode) { profile in
					Button {
						onPick(profile)
					} label: {
						HStack(spacing: 12) {
							ZStack {
								RoundedRectangle(cornerRadius: 8, style: .continuous)
									.fill(Color(white: 0.14))
								CrosshairCanvasView(layer: profile.primary, scale: 1.0)
							}
							.frame(width: 38, height: 38)
							
							VStack(alignment: .leading, spacing: 2) {
								Text(profile.name)
									.font(.subheadline.weight(.semibold))
									.foregroundStyle(.primary)
								Text(profile.shareCode)
									.font(.system(.caption2, design: .monospaced))
									.foregroundStyle(.secondary)
									.lineLimit(1)
							}
						}
					}
				}
			}
		}
		.navigationTitle("Choose Crosshair")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .cancellationAction) {
				Button("Cancel") { dismiss() }
			}
		}
	}
}

private struct CrosshairCompareShareCard: View {
	let leftProfile: CrosshairProfile
	let rightProfile: CrosshairProfile
	let background: CrosshairPreviewBackground
	
	var body: some View {
		VStack(spacing: 14) {
			HStack {
				Text("CROSSHAIR COMPARISON")
					.font(.system(size: 11, weight: .bold))
					.tracking(1.1)
					.foregroundStyle(Color.white.opacity(Double(0.7)))
				Spacer()
				Text("Recon Bolt")
					.font(.system(size: 11, weight: .semibold))
					.foregroundStyle(Color.valorantRed)
			}
			
			HStack(spacing: 12) {
				shareColumn(badge: "A", profile: leftProfile)
				shareColumn(badge: "B", profile: rightProfile)
			}
		}
		.padding(16)
		.frame(width: 440)
		.background(Color(red: 0.08, green: 0.09, blue: 0.12))
	}
	
	private func shareColumn(badge: String, profile: CrosshairProfile) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			ZStack(alignment: .topLeading) {
				CrosshairStageBackground(style: background)
				CrosshairCanvasView(layer: profile.primary, scale: CGFloat(2.6))
					.frame(maxWidth: .infinity, maxHeight: .infinity)
				Text(badge)
					.font(.system(size: 10, weight: .heavy))
					.foregroundStyle(Color.white)
					.padding(.horizontal, 6)
					.padding(.vertical, 3)
					.background(Color.black.opacity(Double(0.55)), in: Capsule())
					.padding(8)
			}
			.frame(height: 150)
			.clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
			
			Text(profile.name)
				.font(.system(size: 13, weight: .bold))
				.foregroundStyle(Color.white)
				.lineLimit(1)
			
			Text(profile.shareCode)
				.font(.system(size: 9, design: .monospaced))
				.foregroundStyle(Color.white.opacity(Double(0.6)))
				.lineLimit(1)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}
