import ReconBoltWidgetCore
import SwiftUI
import AVKit

typealias AVPlayer = AVKit.AVPlayer

// had to move away from having a self-contained button because rotating to landscape could make a list unload it and stop the sheet

extension View {
	func fullScreenVideoPlayer(player: Binding<AVPlayer?>) -> some View {
		modifier(PlayerModifier(player: player))
	}
}

private struct PlayerModifier: ViewModifier {
	@Binding var player: AVPlayer?
	
	func body(content: Content) -> some View {
		content.fullScreenCover(item: $player) { activePlayer in
			VStack(spacing: 0) {
				HStack {
					Spacer()
					SheetCloseButton()
				}
				.background(Color.black)
				
				VideoPlayer(player: activePlayer)
					.frame(maxWidth: .infinity, maxHeight: .infinity)
					.ignoresSafeArea(edges: .bottom)
			}
			.background(Color.black.ignoresSafeArea())
			.onDisappear {
				activePlayer.pause()
			}
		}
	}
}

struct AssetImageLightbox: View {
	var images: [AssetImage]
	@State private var selectedIndex = 0
	
	var body: some View {
		ZStack {
			Color.black
				.ignoresSafeArea()
			
			TabView(selection: $selectedIndex) {
				ForEach(Array(images.enumerated()), id: \.offset) { index, image in
					ZoomableLightboxImage(image: image)
						.tag(index)
				}
			}
			.tabViewStyle(.page)
		}
		.overlay(alignment: .topLeading) { SheetCloseButton() }
		.overlay(alignment: .topTrailing) {
			if images.count > 1 {
				Text("\(selectedIndex + 1) / \(images.count)")
					.font(.caption.weight(.bold).monospacedDigit())
					.foregroundStyle(.white)
					.padding(.horizontal, 10)
					.padding(.vertical, 6)
					.background(Color.black.opacity(Double(0.55)), in: Capsule())
					.overlay {
						Capsule().strokeBorder(.white.opacity(Double(0.22)), lineWidth: 0.75)
					}
					.padding(16)
			}
		}
	}
}

private struct ZoomableLightboxImage: View {
	let image: AssetImage
	@State private var scale: CGFloat = 1
	@GestureState private var pinchScale: CGFloat = 1
	@State private var offset: CGSize = .zero
	@GestureState private var dragTranslation: CGSize = .zero
	
	private func clampedOffset(_ proposed: CGSize, scale: CGFloat, containerSize: CGSize) -> CGSize {
		guard scale > 1 else { return .zero }
		let maxX = max(0, (containerSize.width * (scale - 1)) / 2)
		let maxY = max(0, (containerSize.height * (scale - 1)) / 2)
		return CGSize(
			width: max(-maxX, min(maxX, proposed.width)),
			height: max(-maxY, min(maxY, proposed.height))
		)
	}
	
	var body: some View {
		GeometryReader { geometry in
			let effectiveScale = max(1, min(4, scale * pinchScale))
			let rawOffset = CGSize(
				width: offset.width + dragTranslation.width,
				height: offset.height + dragTranslation.height
			)
			let effectiveOffset = clampedOffset(rawOffset, scale: effectiveScale, containerSize: geometry.size)
			let panGesture = DragGesture(minimumDistance: 0)
				.updating($dragTranslation) { value, state, _ in
					state = value.translation
				}
				.onEnded { value in
					let proposed = CGSize(
						width: offset.width + value.translation.width,
						height: offset.height + value.translation.height
					)
					withAnimation(.easeOut(duration: Double(0.18))) {
						offset = clampedOffset(proposed, scale: scale, containerSize: geometry.size)
					}
				}
			
			let magnificationGesture = MagnificationGesture()
				.updating($pinchScale) { value, state, _ in
					state = value
				}
				.onEnded { value in
					withAnimation(.easeOut(duration: Double(0.18))) {
						let next = scale * value
						if next < 1.15 {
							scale = 1
							offset = .zero
						} else {
							scale = min(4, next)
							offset = clampedOffset(offset, scale: scale, containerSize: geometry.size)
						}
					}
				}
			
			image.view(maxScale: 1)
				.scaleEffect(effectiveScale)
				.offset(effectiveOffset)
				.frame(width: geometry.size.width, height: geometry.size.height)
				.contentShape(Rectangle())
				.gesture(panGesture, including: scale > 1.01 ? .all : .none)
				.simultaneousGesture(magnificationGesture)
				.onTapGesture(count: 2) {
					withAnimation(.easeInOut(duration: Double(0.2))) {
						if scale > 1.2 {
							scale = 1
							offset = .zero
						} else {
							scale = 2.5
							offset = clampedOffset(offset, scale: 2.5, containerSize: geometry.size)
						}
					}
				}
		}
	}
}

extension AssetImageLightbox {
	init(images: [AssetImage?]) {
		self.init(images: images.compactMap { $0 })
	}
}

struct AssetImageCollection: Identifiable {
	let id = UUID()
	var images: [AssetImage?]
}

extension AssetImageCollection: ExpressibleByArrayLiteral {
	init(arrayLiteral elements: AssetImage?...) {
		self.init(images: elements)
	}
}

extension View {
	func lightbox(for image: Binding<AssetImage?>) -> some View {
		sheet(item: image) { image in
			AssetImageLightbox(images: [image])
		}
	}
	
	func lightbox(for collection: Binding<AssetImageCollection?>) -> some View {
		sheet(item: collection) { collection in
			AssetImageLightbox(images: collection.images)
		}
	}
}

struct SheetCloseButton: View {
	@Environment(\.dismiss) private var dismiss
	
	var body: some View {
		Button {
			dismiss()
		} label: {
			Image(systemName: "xmark")
				.font(.subheadline.weight(.bold))
				.foregroundStyle(.white)
				.frame(width: 34, height: 34)
				.background(Color.black.opacity(Double(0.55)), in: Circle())
				.overlay {
					Circle().strokeBorder(.white.opacity(Double(0.22)), lineWidth: 0.75)
				}
				.frame(width: 44, height: 44)
				.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
		.accessibilityLabel("Close")
		.padding(10)
	}
}

extension AVPlayer: @retroactive Identifiable {}

extension AVPlayer {
	convenience init(url: URL, autoplay: Bool = false) {
		self.init(url: url)
		if autoplay {
			play()
		}
	}
}
