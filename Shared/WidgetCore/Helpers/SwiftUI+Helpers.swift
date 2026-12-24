import ImageIO
import SwiftUI
import SwiftUIMissingPieces

// TODO: remove this when FB9309847 (using implicit CGFloat–Double conversion breaks preview bounds display) is addressed
typealias FloatLiteralType = CGFloat

#if DEBUG
public var isInSwiftUIPreview: Bool {
	if RuntimeEnvironment.isWidgetExtension {
		return ProcessInfo.processInfo.environment["HOME"]?.contains("Previews") == true
	} else {
		return ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
	}
}
#else
public let isInSwiftUIPreview = false
#endif

public extension Color {
	static let separator = Color(.separator)
	static let groupedBackground = adaptive(light: (0xF3, 0xF5, 0xF9), dark: (0x0A, 0x0D, 0x12))
	static let secondaryGroupedBackground = adaptive(light: (0xFF, 0xFF, 0xFF), dark: (0x13, 0x18, 0x22))
	static let tertiaryGroupedBackground = adaptive(light: (0xEA, 0xF0, 0xF6), dark: (0x1B, 0x22, 0x30))
	static let elevatedSegmentThumb = adaptive(light: (0xFF, 0xFF, 0xFF), dark: (0x24, 0x2D, 0x3F))
	static let valorantBlue = adaptive(light: (0x12, 0xA0, 0x9F), dark: (0x66, 0xC2, 0xA9))
	static let valorantRed = adaptive(light: (0xDA, 0x2A, 0x58), dark: (0xF0, 0x5C, 0x57))
	static let valorantSelf = adaptive(light: (0x00, 0x2A, 0xA3), dark: (0xEA, 0xEE, 0xB2))
	static let valorantGold = adaptive(light: (0xA6, 0x74, 0x00), dark: (0xF2, 0xC9, 0x4C))
	static let valorantPositive = adaptive(light: (0x12, 0x8A, 0x4E), dark: (0x34, 0xD3, 0x7B))
	static let cardHairline = Self(uiColor: UIColor { traits in
		traits.userInterfaceStyle == .dark
			? UIColor.white.withAlphaComponent(0.08)
			: UIColor.black.withAlphaComponent(0.05)
	})
	
	static func cardBorder(for colorScheme: ColorScheme) -> Self {
		.primary.opacity(colorScheme == .dark ? Double(0.08) : Double(0.05))
	}
	
	private static func adaptive(
		light: (UInt8, UInt8, UInt8),
		dark: (UInt8, UInt8, UInt8)
	) -> Self {
		Self(uiColor: UIColor { traits in
			let (r, g, b) = traits.userInterfaceStyle == .dark ? dark : light
			return UIColor(
				red: CGFloat(r) / 255,
				green: CGFloat(g) / 255,
				blue: CGFloat(b) / 255,
				alpha: 1
			)
		})
	}
}

public enum AppRadius {
	public static let hero: CGFloat = 20
	public static let largeCard: CGFloat = 18
	public static let card: CGFloat = 16
	public static let compactCard: CGFloat = 14
	public static let nested: CGFloat = 12
	public static let thumb: CGFloat = 8
}

public extension View {
	func frame(size: CGFloat, alignment: Alignment = .center) -> some View {
		frame(width: size, height: size, alignment: alignment)
	}
	
	func cardStroke(_ radius: CGFloat, colorScheme: ColorScheme, lineWidth: CGFloat = 0.75) -> some View {
		overlay {
			RoundedRectangle(cornerRadius: radius, style: .continuous)
				.strokeBorder(
					LinearGradient(
						colors: colorScheme == .dark
							? [Color.white.opacity(Double(0.14)), Color.white.opacity(Double(0.03))]
							: [Color.black.opacity(Double(0.08)), Color.black.opacity(Double(0.03))],
						startPoint: .top,
						endPoint: .bottom
					),
					lineWidth: lineWidth
				)
		}
	}
}

public struct TactileRowButtonStyle: ButtonStyle {
	public func makeBody(configuration: Configuration) -> some View {
		configuration.label
			.overlay {
				if configuration.isPressed {
					Color.primary.opacity(Double(0.06))
				}
			}
			.animation(.easeOut(duration: Double(0.12)), value: configuration.isPressed)
	}
}

public extension ButtonStyle where Self == TactileRowButtonStyle {
	static var tactileRow: TactileRowButtonStyle { .init() }
}

public extension View {
	@ViewBuilder
	func withToolbar(allowLargeTitles: Bool = true) -> some View {
		NavigationStack {
			self.if(!allowLargeTitles) {
				$0.navigationBarTitleDisplayMode(.inline)
			}
		}
	}
}

// Sendable: NSCache is thread-safe and missingNames is strictly guarded by NSLock.
private final class BundledAssetCache: @unchecked Sendable {
	static let shared = BundledAssetCache()
	
	private let images: NSCache<NSString, UIImage> = {
		let cache = NSCache<NSString, UIImage>()
		if RuntimeEnvironment.isWidgetExtension {
			cache.countLimit = 24
			cache.totalCostLimit = 2 * 1024 * 1024
		} else {
			cache.countLimit = 128
			cache.totalCostLimit = 16 * 1024 * 1024
		}
		return cache
	}()
	private let lock = NSLock()
	private var missingNames: Set<String> = []
	private var memoryWarningObserver: NSObjectProtocol?
	
	private init() {
		memoryWarningObserver = NotificationCenter.default.addObserver(
			forName: UIApplication.didReceiveMemoryWarningNotification,
			object: nil,
			queue: nil
		) { [weak self] _ in
			self?.images.removeAllObjects()
		}
	}
	
	deinit {
		if let memoryWarningObserver {
			NotificationCenter.default.removeObserver(memoryWarningObserver)
		}
	}
	
	func lookup(_ name: String) -> (hit: Bool, image: UIImage?) {
		if let cached = images.object(forKey: name as NSString) {
			return (true, cached)
		}
		lock.lock()
		let isMissing = missingNames.contains(name)
		lock.unlock()
		return isMissing ? (true, nil) : (false, nil)
	}
	
	func store(_ image: UIImage?, for name: String) {
		guard let image else {
			lock.lock()
			missingNames.insert(name)
			lock.unlock()
			return
		}
		let cost: Int
		if let cgImage = image.cgImage {
			cost = max(1, cgImage.bytesPerRow * cgImage.height)
		} else {
			cost = max(1, Int(image.size.width * image.scale) * Int(image.size.height * image.scale) * 4)
		}
		images.setObject(image, forKey: name as NSString, cost: cost)
	}
}

public enum BundledAssetsLocator {
	public static let baseURL: URL? = {
		Bundle.main.url(forResource: "BundledAssets", withExtension: nil)
	}()
}

public extension UIImage {
	/// Loads an asset image from either the compiled asset catalog or `BundledAssets`.
	static func bundledAsset(named name: String) -> UIImage? {
		let cached = BundledAssetCache.shared.lookup(name)
		if cached.hit {
			return cached.image
		}
		
		let resolved: UIImage?
		if let assetImage = UIImage(named: name) {
			resolved = assetImage
		} else if let baseURL = BundledAssetsLocator.baseURL {
			let fileURL = baseURL.appendingPathComponent("\(name).png")
			let scaledURL = baseURL.appendingPathComponent("\(name)@3x.png")
			if RuntimeEnvironment.isWidgetExtension {
				if FileManager.default.fileExists(atPath: fileURL.path) {
					resolved = Self.downsampledBundledImage(at: fileURL, maxPixelSize: 360, scale: 2)
				} else if FileManager.default.fileExists(atPath: scaledURL.path) {
					resolved = Self.downsampledBundledImage(at: scaledURL, maxPixelSize: 360, scale: 3)
				} else {
					resolved = nil
				}
			} else if let image = UIImage(contentsOfFile: fileURL.path) {
				resolved = image
			} else if let data = try? Data(contentsOf: scaledURL) {
				resolved = UIImage(data: data, scale: 3)
			} else {
				resolved = nil
			}
		} else {
			resolved = nil
		}
		
		BundledAssetCache.shared.store(resolved, for: name)
		return resolved
	}
	
	private static func downsampledBundledImage(at url: URL, maxPixelSize: Int, scale: CGFloat) -> UIImage? {
		let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
		guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions as CFDictionary) else {
			return UIImage(contentsOfFile: url.path)
		}
		let thumbnailOptions: [CFString: Any] = [
			kCGImageSourceCreateThumbnailFromImageAlways: true,
			kCGImageSourceShouldCacheImmediately: true,
			kCGImageSourceCreateThumbnailWithTransform: true,
			kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
		]
		guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions as CFDictionary) else {
			return UIImage(contentsOfFile: url.path)
		}
		return UIImage(cgImage: cgImage, scale: scale, orientation: .up)
	}
}

public extension Image {
	init?(at url: URL) {
		guard let image = UIImage(contentsOfFile: url.path) else { return nil }
		self.init(uiImage: image)
	}
	
	static func bundledAsset(_ name: String, renderingMode: TemplateRenderingMode? = nil) -> Self {
		let image = UIImage.bundledAsset(named: name).map(Image.init(uiImage:)) ?? Image(name)
		return image.renderingMode(renderingMode)
	}
}

public struct AppAccentKey: EnvironmentKey {
	public static let defaultValue = Color(.displayP3, red: 0.940, green: 0.019, blue: 0.311)
}

public extension EnvironmentValues {
	var appAccent: Color {
		get { self[AppAccentKey.self] }
		set { self[AppAccentKey.self] = newValue }
	}
}

public extension ShapeStyle where Self == Color {
	// not sure why apple missed this tbh
	static var accentColor: Self { Color.accentColor }
}

public extension Gradient {
	init(_ color: Color, opacities: [Double] = [1, 0]) {
		self.init(colors: opacities.map(color.opacity))
	}
}

public extension View {
	func measuring<Key: PreferenceKey>(
		_ path: KeyPath<CGSize, CGFloat>, as key: Key.Type
	) -> some View where Key.Value == CGFloat {
		modifier(Measuring<Key>(measurePath: path))
	}
}

private struct Measuring<Key: PreferenceKey>: ViewModifier where Key.Value == CGFloat {
	let measurePath: KeyPath<CGSize, CGFloat>
	
	@State private var value = 0.0
	
	func body(content: Content) -> some View {
		content
			.measured { value = $0[keyPath: measurePath] }
			.preference(key: Key.self, value: value)
	}
}

public extension View {
	func onSceneActivation(perform task: @escaping @MainActor () async -> Void) -> some View {
		modifier(OnSceneActivationModifier(task: task))
	}
}

private struct OnSceneActivationModifier: ViewModifier {
	var task: @MainActor () async -> Void
	
	@Environment(\.scenePhase) private var scenePhase
	@State private var lastPhase: ScenePhase?
	
	func body(content: Content) -> some View {
		content
			.task(id: scenePhase) {
				let previous = lastPhase
				lastPhase = scenePhase
				guard scenePhase == .active, let previous, previous != .active else { return }
				await task()
			}
	}
}

public extension View {
	@ViewBuilder
	func aligningListRowSeparator() -> some View {
		if #available(iOS 16.0, *) {
			alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
		} else {
			self
		}
	}
}

public extension Binding {
	func contains<T: Hashable>(_ value: T) -> Binding<Bool> where Value == Set<T> {
		.init(
			get: { wrappedValue.contains(value) },
			set: {
				if $0 {
					wrappedValue.insert(value)
				} else {
					wrappedValue.remove(value)
				}
			}
		)
	}
	
	/// - note: this cannot be set back to true when currently false
	func isSome<T>() -> Binding<Bool> where Value == T? {
		.init(
			get: { wrappedValue != nil },
			set: { wrappedValue = $0 ? wrappedValue : nil }
		)
	}
	
	func equals<T: Equatable>(_ value: T) -> Binding<Bool> where Value == T? {
		.init(
			get: { wrappedValue == value },
			set: { isEqual in
				guard (wrappedValue == value) != isEqual else { return }
				wrappedValue = isEqual ? value : nil
			}
		)
	}
}

public extension View {
	/// ``sheet(item:onDismiss:content:)`` nils out the binding before calling onDismiss, but sometimes you still want to access it.
	func sheet<Item, Content>(
		caching item: Binding<Item?>,
		content: @escaping (Item) -> Content,
		onDismiss: @escaping (Item) -> Void
	) -> some View where Item: Identifiable, Content: View {
		modifier(CachingSheetModifier(item: item, sheetContent: content, onDismiss: onDismiss))
	}
}

private struct CachingSheetModifier<Item: Identifiable, SheetContent: View>: ViewModifier {
	@Binding var item: Item?
	let sheetContent: (Item) -> SheetContent
	let onDismiss: (Item) -> Void
	@State private var cachedItem: Item?
	
	func body(content: Content) -> some View {
		content
			.onAppear {
				if let current = item {
					cachedItem = current
				}
			}
			.onChange(of: item?.id) { _ in
				if let current = item {
					cachedItem = current
				}
			}
			.sheet(
				item: $item,
				onDismiss: {
					if let dismissed = cachedItem {
						cachedItem = nil
						onDismiss(dismissed)
					}
				},
				content: { presented in
					sheetContent(presented)
						.onAppear {
							cachedItem = presented
						}
				}
			)
	}
}

public extension View {
	func placeholder(`if` isPlaceholder: Bool) -> some View {
		redacted(reason: isPlaceholder ? .placeholder : [])
	}
}

/// button that looks like a ``NavigationLink``
public struct NavigationButton<Label: View>: View {
	public var action: () -> Void
	@ViewBuilder public var label: Label
	
	public var body: some View {
		Button(action: action) {
			NavigationLink {} label: {
				HStack {
					label
				}
			}
			.tint(.primary)
		}
	}
}

public struct HorizontalFillCapsuleShape: Shape {
	public var fraction: Double
	public var minWidth: CGFloat = 6
	
	public init(fraction: Double, minWidth: CGFloat = 6) {
		self.fraction = fraction
		self.minWidth = minWidth
	}
	
	public var animatableData: Double {
		get { fraction }
		set { fraction = newValue }
	}
	
	public func path(in rect: CGRect) -> Path {
		guard rect.width > 0, rect.height > 0 else { return Path() }
		let clamped = max(0, min(1, fraction))
		let fillWidth = max(min(rect.width, minWidth), rect.width * CGFloat(clamped))
		let barRect = CGRect(x: rect.minX, y: rect.minY, width: fillWidth, height: rect.height)
		return Capsule().path(in: barRect)
	}
}

public extension AttributedString {
	/// Parses Unreal/Valorant ability markup such as `<whitebold>...</>`, `<debuffred>...</>`, and `<teal>...</>`
	/// into styled segments while stripping unrecognized tag markers.
	static func valorantRichText(_ raw: String) -> AttributedString {
		let normalized = raw
			.replacingOccurrences(of: "\r\n", with: "\n")
			.replacingOccurrences(of: "\r", with: "\n")
			.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !normalized.isEmpty else { return AttributedString() }
		
		var output = AttributedString()
		var styleStack: [String] = []
		var index = normalized.startIndex
		
		while index < normalized.endIndex {
			if let openTag = normalized[index...].firstIndex(of: "<") {
				if openTag > index {
					appendRichSegment(normalized[index..<openTag], styles: styleStack, to: &output)
				}
				
				let afterOpen = normalized.index(after: openTag)
				if let closeTag = normalized[afterOpen...].firstIndex(of: ">") {
					let candidate = normalized[afterOpen..<closeTag]
					if let parsed = parseValorantMarkupTag(candidate) {
						switch parsed {
						case .open(let name):
							styleStack.append(name)
						case .closeGeneric:
							if !styleStack.isEmpty {
								styleStack.removeLast()
							}
						case .closeNamed(let name):
							if let matchIndex = styleStack.lastIndex(of: name) {
								styleStack.remove(at: matchIndex)
							}
						}
						index = normalized.index(after: closeTag)
						continue
					}
				}
				
				// Literal '<' not forming a markup tag (e.g. "< 5m")
				appendRichSegment(normalized[openTag..<afterOpen], styles: styleStack, to: &output)
				index = afterOpen
			} else {
				appendRichSegment(normalized[index...], styles: styleStack, to: &output)
				break
			}
		}
		
		return output
	}
	
	private enum ValorantMarkupTag {
		case open(String)
		case closeGeneric
		case closeNamed(String)
	}
	
	private static func isValidMarkupTagIdentifier(_ s: Substring) -> Bool {
		!s.isEmpty && s.allSatisfy { ch in
			ch.isASCII && (ch.isLetter || ch.isNumber || ch == "_" || ch == "-" || ch == ".")
		}
	}
	
	private static func parseValorantMarkupTag(_ content: Substring) -> ValorantMarkupTag? {
		if content == "/" {
			return .closeGeneric
		}
		if content.first == "/" {
			let name = content.dropFirst()
			guard isValidMarkupTagIdentifier(name) else { return nil }
			return .closeNamed(name.lowercased())
		}
		guard isValidMarkupTagIdentifier(content) else { return nil }
		return .open(content.lowercased())
	}
	
	private static func appendRichSegment(_ slice: Substring, styles: [String], to output: inout AttributedString) {
		guard !slice.isEmpty else { return }
		var segment = AttributedString(String(slice))
		for style in styles {
			switch style {
			case "whitebold", "bold", "b", "strong", "white", "highlight", "keyword":
				segment.foregroundColor = .primary
				segment.inlinePresentationIntent = (segment.inlinePresentationIntent ?? []).union(.stronglyEmphasized)
			case "debuffred", "red", "debuff", "enemy", "damage", "warning":
				segment.foregroundColor = .valorantRed
				segment.inlinePresentationIntent = (segment.inlinePresentationIntent ?? []).union(.stronglyEmphasized)
			case "teal", "buff", "buffgreen", "buffteal", "green", "ally", "heal", "positive":
				segment.foregroundColor = .valorantPositive
				segment.inlinePresentationIntent = (segment.inlinePresentationIntent ?? []).union(.stronglyEmphasized)
			case "yellow", "gold", "amber", "orange":
				segment.foregroundColor = .orange
				segment.inlinePresentationIntent = (segment.inlinePresentationIntent ?? []).union(.stronglyEmphasized)
			case "blue", "cyan", "info":
				segment.foregroundColor = .blue
				segment.inlinePresentationIntent = (segment.inlinePresentationIntent ?? []).union(.stronglyEmphasized)
			case "italic", "i", "em":
				segment.inlinePresentationIntent = (segment.inlinePresentationIntent ?? []).union(.emphasized)
			default:
				break
			}
		}
		output.append(segment)
	}
}
