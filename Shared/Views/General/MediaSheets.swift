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
		content.sheet(item: $player) { player in
			VideoPlayer(player: player)
				.overlay(alignment: .topLeading) { SheetCloseButton() }
				.edgesIgnoringSafeArea(.all)
		}
		.onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemDidPlayToEndTime)) { notification in
			guard let finishedItem = notification.object as? AVPlayerItem,
				  finishedItem == player?.currentItem else { return }
			player = nil
		}
	}
}

struct AssetImageLightbox: View {
	var images: [AssetImage]
	
	var body: some View {
		ZStack {
			Color.black
				.ignoresSafeArea()
			
			TabView {
				ForEach(images, id: \.self) { image in
					ZoomableLightboxImage(image: image)
				}
			}
			.tabViewStyle(.page)
		}
		.overlay(alignment: .topLeading) { SheetCloseButton() }
	}
}

private struct ZoomableLightboxImage: View {
	let image: AssetImage
	@State private var scale: CGFloat = 1
	@GestureState private var pinchScale: CGFloat = 1
	
	var body: some View {
		image.view(maxScale: 1)
			.scaleEffect(max(1, min(4, scale * pinchScale)))
			.frame(maxWidth: .infinity, maxHeight: .infinity)
			.contentShape(Rectangle())
			.gesture(
				MagnificationGesture()
					.updating($pinchScale) { value, state, _ in
						state = value
					}
					.onEnded { value in
						withAnimation(.easeOut(duration: Double(0.18))) {
							let next = scale * value
							scale = next < 1.15 ? 1 : min(4, next)
						}
					}
			)
			.onTapGesture(count: 2) {
				withAnimation(.easeInOut(duration: Double(0.2))) {
					scale = scale > 1.2 ? 1 : 2.2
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
