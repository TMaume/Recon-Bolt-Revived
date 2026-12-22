import ReconBoltWidgetCore
import Foundation
import UIKit
#if canImport(WebKit)
import WebKit
#endif

/// Loads, rasterizes, and caches clean 1:1 square map graphics from `tricks.gg` (`maps/<Map>.svg` with `.png` fallback).
@MainActor
final class TricksMapImageLoader {
	static let shared = TricksMapImageLoader()

	private let memoryCache = NSCache<NSString, UIImage>()
	private var inFlightTasks: [String: Task<UIImage?, Never>] = [:]
	private var isRasterizingSVG = false
	private var rasterizeWaiters: [CheckedContinuation<Void, Never>] = []

	private init() {
		memoryCache.countLimit = 20
	}

	func cachedImage(for rawMapName: String) -> UIImage? {
		let key = LineupsManager.canonicalTricksMapName(for: rawMapName) ?? rawMapName
		return memoryCache.object(forKey: key as NSString)
	}

	func loadMapImage(for rawMapName: String) async -> UIImage? {
		let key = LineupsManager.canonicalTricksMapName(for: rawMapName) ?? rawMapName
		guard !key.isEmpty else { return nil }

		if let cached = memoryCache.object(forKey: key as NSString) {
			return cached
		}

		if let existing = inFlightTasks[key] {
			return await existing.value
		}

		let task = Task<UIImage?, Never> { @MainActor in
			await self.resolveMapImage(for: key)
		}
		inFlightTasks[key] = task
		let result = await task.value
		inFlightTasks.removeValue(forKey: key)
		return result
	}

	private func resolveMapImage(for mapKey: String) async -> UIImage? {
		if let diskImage = await loadFromDiskCache(for: mapKey) {
			memoryCache.setObject(diskImage, forKey: mapKey as NSString)
			return diskImage
		}

		if let svgImage = await fetchAndRasterizeSVG(for: mapKey) {
			memoryCache.setObject(svgImage, forKey: mapKey as NSString)
			await saveToDiskCache(svgImage, for: mapKey)
			return svgImage
		}

		if let pngImage = await fetchPNGFallback(for: mapKey) {
			memoryCache.setObject(pngImage, forKey: mapKey as NSString)
			await saveToDiskCache(pngImage, for: mapKey)
			return pngImage
		}

		return nil
	}

	private func fetchAndRasterizeSVG(for mapKey: String) async -> UIImage? {
		#if os(iOS) && canImport(WebKit)
		guard let url = LineupsManager.tricksMapSVGURL(for: mapKey) else { return nil }
		do {
			var request = URLRequest(url: url, timeoutInterval: Double(15))
			request.setValue("image/svg+xml,text/plain,*/*", forHTTPHeaderField: "Accept")
			let (data, response) = try await URLSession.shared.data(for: request)
			if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
				return nil
			}
			guard let svgString = String(data: data, encoding: .utf8),
				  svgString.contains("<svg") else {
				return nil
			}

			await acquireRasterizerLock()
			defer { releaseRasterizerLock() }

			let image = await SVGMapSnapshotter.render(svgString: svgString)
			guard let image, Self.hasVisibleAlphaPixels(image) else {
				return nil
			}
			return image
		} catch {
			return nil
		}
		#else
		return nil
		#endif
	}

	private func fetchPNGFallback(for mapKey: String) async -> UIImage? {
		guard let url = LineupsManager.tricksMapPNGFallbackURL(for: mapKey) else { return nil }
		do {
			let request = URLRequest(url: url, timeoutInterval: Double(15))
			let (data, response) = try await URLSession.shared.data(for: request)
			if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
				return nil
			}
			return UIImage(data: data)
		} catch {
			return nil
		}
	}

	private func acquireRasterizerLock() async {
		if !isRasterizingSVG {
			isRasterizingSVG = true
			return
		}
		await withCheckedContinuation { continuation in
			rasterizeWaiters.append(continuation)
		}
	}

	private func releaseRasterizerLock() {
		if !rasterizeWaiters.isEmpty {
			let next = rasterizeWaiters.removeFirst()
			next.resume()
		} else {
			isRasterizingSVG = false
		}
	}

	private func loadFromDiskCache(for mapKey: String) async -> UIImage? {
		guard let fileURL = Self.cacheFileURL(for: mapKey) else { return nil }
		return await Task.detached(priority: .userInitiated) {
			guard let data = try? Data(contentsOf: fileURL) else { return nil }
			return UIImage(data: data)
		}.value
	}

	private func saveToDiskCache(_ image: UIImage, for mapKey: String) async {
		guard let fileURL = Self.cacheFileURL(for: mapKey),
			  let data = image.pngData() else { return }
		await Task.detached(priority: .utility) {
			let directory = fileURL.deletingLastPathComponent()
			try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
			try? data.write(to: fileURL, options: [.atomic])
		}.value
	}

	private nonisolated static func cacheFileURL(for mapKey: String) -> URL? {
		guard let cachesDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else {
			return nil
		}
		let safeName = mapKey.filter { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" }
		guard !safeName.isEmpty else { return nil }
		return cachesDir
			.appendingPathComponent("TricksMapCache_v1", isDirectory: true)
			.appendingPathComponent("\(safeName).png")
	}

	private nonisolated static func hasVisibleAlphaPixels(_ image: UIImage) -> Bool {
		guard let cgImage = image.cgImage else { return false }
		let width = 16
		let height = 16
		var pixels = [UInt8](repeating: 0, count: width * height * 4)
		let colorSpace = CGColorSpaceCreateDeviceRGB()
		guard let context = CGContext(
			data: &pixels,
			width: width,
			height: height,
			bitsPerComponent: 8,
			bytesPerRow: width * 4,
			space: colorSpace,
			bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
		) else {
			return false
		}
		context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
		for idx in stride(from: 3, to: pixels.count, by: 4) where pixels[idx] > 4 {
			return true
		}
		return false
	}
}

#if os(iOS) && canImport(WebKit)
@MainActor
private final class SVGMapSnapshotter: NSObject, WKNavigationDelegate {
	private var webView: WKWebView?
	private var continuation: CheckedContinuation<UIImage?, Never>?
	private var timeoutTask: Task<Void, Never>?
	private var didFinish = false

	static func render(svgString: String) async -> UIImage? {
		let sanitizedSVG = sanitizeSVGMarkup(svgString)
		let snapshotter = SVGMapSnapshotter()
		return await withCheckedContinuation { continuation in
			snapshotter.start(svgString: sanitizedSVG, continuation: continuation)
		}
	}

	private func start(svgString: String, continuation: CheckedContinuation<UIImage?, Never>) {
		self.continuation = continuation

		let config = WKWebViewConfiguration()
		config.defaultWebpagePreferences.allowsContentJavaScript = false

		let canvasSize: CGFloat = 600
		let view = WKWebView(frame: CGRect(x: -2400, y: -2400, width: canvasSize, height: canvasSize), configuration: config)
		view.isOpaque = false
		view.backgroundColor = .clear
		view.scrollView.backgroundColor = .clear
		view.scrollView.isScrollEnabled = false
		view.isUserInteractionEnabled = false
		view.alpha = 0.01
		view.navigationDelegate = self

		if let hostWindow = activeKeyWindow() {
			hostWindow.addSubview(view)
		}
		webView = view

		let html = """
		<!DOCTYPE html>
		<html>
		<head>
		<meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
		<style>
		html, body {
			margin: 0;
			padding: 0;
			width: 600px;
			height: 600px;
			background: transparent;
			display: flex;
			align-items: center;
			justify-content: center;
			overflow: hidden;
		}
		svg {
			width: 100%;
			height: 100%;
			max-width: 600px;
			max-height: 600px;
			display: block;
		}
		</style>
		</head>
		<body>\(svgString)</body>
		</html>
		"""

		timeoutTask = Task { @MainActor [weak self] in
			try? await Task.sleep(for: .seconds(Double(6)))
			self?.complete(with: nil)
		}

		view.loadHTMLString(html, baseURL: nil)
	}

	private func activeKeyWindow() -> UIWindow? {
		let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
		return scenes.first(where: { $0.activationState == .foregroundActive })?.windows.first(where: \.isKeyWindow)
			?? scenes.flatMap(\.windows).first(where: \.isKeyWindow)
			?? scenes.flatMap(\.windows).first
	}

	private static func sanitizeSVGMarkup(_ raw: String) -> String {
		var result = raw
		if let regex = try? NSRegularExpression(pattern: "<script[\\s\\S]*?</script>", options: [.caseInsensitive]) {
			let range = NSRange(result.startIndex..<result.endIndex, in: result)
			result = regex.stringByReplacingMatches(in: result, options: [], range: range, withTemplate: "")
		}
		return result
	}

	nonisolated func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
		Task { @MainActor [weak self] in
			try? await Task.sleep(for: .milliseconds(70))
			self?.captureSnapshot()
		}
	}

	nonisolated func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
		Task { @MainActor [weak self] in
			self?.complete(with: nil)
		}
	}

	nonisolated func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
		Task { @MainActor [weak self] in
			self?.complete(with: nil)
		}
	}

	private func captureSnapshot() {
		guard !didFinish, let webView else { return }
		let snapshotConfig = WKSnapshotConfiguration()
		snapshotConfig.rect = CGRect(x: 0, y: 0, width: 600, height: 600)
		snapshotConfig.snapshotWidth = 1200
		snapshotConfig.afterScreenUpdates = true
		webView.alpha = 1.0
		webView.takeSnapshot(with: snapshotConfig) { [weak self] image, _ in
			Task { @MainActor [weak self] in
				self?.complete(with: image)
			}
		}
	}

	private func complete(with image: UIImage?) {
		guard !didFinish else { return }
		didFinish = true
		timeoutTask?.cancel()
		timeoutTask = nil
		if let webView {
			webView.stopLoading()
			webView.navigationDelegate = nil
			webView.removeFromSuperview()
		}
		webView = nil
		let cont = continuation
		continuation = nil
		cont?.resume(returning: image)
	}
}
#endif
