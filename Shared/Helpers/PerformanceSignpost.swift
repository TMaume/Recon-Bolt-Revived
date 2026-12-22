import ReconBoltWidgetCore
import Foundation
import os

enum PerformanceSignpost {
	private static let log = OSLog(
		subsystem: Bundle.main.bundleIdentifier ?? "com.dtl21.Recon-Bolt",
		category: "Performance"
	)
	
	static let signposter = OSSignposter(logHandle: log)
	
	static func begin(_ name: StaticString) -> OSSignpostIntervalState {
		signposter.beginInterval(name)
	}
	
	static func end(_ name: StaticString, _ state: OSSignpostIntervalState) {
		signposter.endInterval(name, state)
	}
}
