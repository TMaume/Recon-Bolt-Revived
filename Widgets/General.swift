import SwiftUI
import WidgetKit
import ReconBoltWidgetCore
import HandyOperators

enum Managers {
	@AutoReloadedManager static var accounts = AccountManager()
	@AutoReloadedManager static var assets = AssetManager() <- {
		if let assets = $0.assets {
			images.setVersion(assets.version)
		}
	}
	@AutoReloadedManager static var store = InAppStore(isReadOnly: true)
	@MainActor static let images = ImageManager.shared
}

/// keeps a manager around for a short time to function as a singleton within one operation,
/// but clears/reloads it afterwards to make sure it matches the newest data from the app
@MainActor
@propertyWrapper
final class AutoReloadedManager<Value> {
	private let makeValue: () -> Value
	private var cache: (Value, Date)?
	private let reloadDelay: TimeInterval = Double(300)
	
	var wrappedValue: Value {
		if let (value, date) = cache, -date.timeIntervalSinceNow < reloadDelay {
			return value
		} else {
			let value = makeValue()
			cache = (value, .now)
			return value
		}
	}
	
	init(wrappedValue: @escaping @autoclosure @MainActor () -> Value) {
		makeValue = wrappedValue
	}
}

enum WidgetImagePreloader {
	private static let maxCachedPreloads = 24
	@MainActor private static var preloadOrder: [AssetImage] = []
	
	static func preload(_ requests: [(AssetImage?, ImageBucket)]) async {
		var seen: Set<AssetImage> = []
		var unique: [(AssetImage, ImageBucket)] = []
		unique.reserveCapacity(requests.count)
		for (asset, bucket) in requests {
			guard let asset, seen.insert(asset).inserted else { continue }
			unique.append((asset, bucket))
		}
		guard !unique.isEmpty else { return }
		
		let loaded: [(AssetImage, Image)] = await unique.concurrentMap { asset, bucket in
			let uiImage = await Managers.images.awaitImage(for: asset, bucket: bucket)
			return (asset, uiImage.map(Image.init(uiImage:)))
		}.compactMap { asset, image in
			image.map { (asset, $0) }
		}
		
		await MainActor.run {
			for (asset, image) in loaded {
				if AssetImage.preloaded[asset] == nil {
					preloadOrder.append(asset)
				} else if let idx = preloadOrder.firstIndex(of: asset) {
					preloadOrder.remove(at: idx)
					preloadOrder.append(asset)
				}
				AssetImage.preloaded[asset] = image
			}
			while AssetImage.preloaded.count > maxCachedPreloads, !preloadOrder.isEmpty {
				let oldest = preloadOrder.removeFirst()
				AssetImage.preloaded.removeValue(forKey: oldest)
			}
		}
	}
	
	static func loadImage(for asset: AssetImage?, bucket: ImageBucket = .icon) async -> Image? {
		guard let asset else { return nil }
		return await Managers.images.awaitImage(for: asset, bucket: bucket).map(Image.init(uiImage:))
	}
}

extension Sequence {
	func concurrentMap<T>(_ transform: (Element) async throws -> T) async throws -> [T] {
		try await withoutActuallyEscaping(transform) { transform in
			try await withThrowingTaskGroup(of: (Int, T).self) { group in
				var count = 0
				for (i, element) in self.enumerated() {
					count += 1
					group.addTask {
						(i, try await transform(element))
					}
				}
				
				// maintain order
				var transformed: [T?] = .init(repeating: nil, count: count)
				for try await (i, newElement) in group {
					transformed[i] = newElement
				}
				return transformed.map { $0! }
			}
		}
	}
	
	func concurrentMap<T>(_ transform: (Element) async -> T) async -> [T] {
		await withoutActuallyEscaping(transform) { transform in
			await withTaskGroup(of: (Int, T).self) { group in
				var count = 0
				for (i, element) in self.enumerated() {
					count += 1
					group.addTask {
						(i, await transform(element))
					}
				}
				
				// maintain order
				var transformed: [T?] = .init(repeating: nil, count: count)
				for await (i, newElement) in group {
					transformed[i] = newElement
				}
				return transformed.map { $0! }
			}
		}
	}
}
