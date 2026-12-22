import ReconBoltWidgetCore
import UIKit

// Sendable: mutable identifier is strictly guarded by NSLock.
/// Thread-safe handle for pairing `beginBackgroundTask` and `endBackgroundTask` across threads.
final class BackgroundTaskToken: @unchecked Sendable {
	private let lock = NSLock()
	private var identifier: UIBackgroundTaskIdentifier = .invalid
	
	func set(_ id: UIBackgroundTaskIdentifier) {
		lock.lock()
		identifier = id
		lock.unlock()
	}
	
	@MainActor
	func endIfNeeded() {
		lock.lock()
		let id = identifier
		identifier = .invalid
		lock.unlock()
		guard id != .invalid else { return }
		UIApplication.shared.endBackgroundTask(id)
	}
}
