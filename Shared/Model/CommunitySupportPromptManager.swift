import Foundation
import SwiftUI

@MainActor
final class CommunitySupportPromptManager: ObservableObject {
	static let shared = CommunitySupportPromptManager()
	
	static let githubURL = URL(string: "https://github.com/TMaume/Recon-Bolt-Revived")!
	static let discordURL = URL(string: "https://discord.gg/fk5MG2gtyS")!
	
	private static let minDaysSinceFirstSeen: TimeInterval = Double(5) * Double(86_400)
	private static let minActiveSessions = 6
	private static let dismissalCooldown: TimeInterval = Double(30) * Double(86_400)
	private static let maxDismissals = 3
	private static let sessionThrottleInterval: TimeInterval = Double(300)
	
	private enum Keys {
		static let firstSeenTimestamp = "CommunitySupportPrompt.firstSeenTimestamp"
		static let activeSessionCount = "CommunitySupportPrompt.activeSessionCount"
		static let lastSessionTimestamp = "CommunitySupportPrompt.lastSessionTimestamp"
		static let dismissalTimestamps = "CommunitySupportPrompt.dismissalTimestamps"
		static let hasEngaged = "CommunitySupportPrompt.hasEngaged"
	}
	
	@Published private(set) var isPresented = false
	@Published private(set) var isPreviewPresentation = false
	
	private var didAutoPresentThisLaunch = false
	private var scheduledTask: Task<Void, Never>?
	private let defaults: UserDefaults
	
	private init(defaults: UserDefaults = .standard) {
		self.defaults = defaults
	}
	
	private var firstSeenTimestamp: Double {
		get { defaults.double(forKey: Keys.firstSeenTimestamp) }
		set { defaults.set(newValue, forKey: Keys.firstSeenTimestamp) }
	}
	
	private var activeSessionCount: Int {
		get { defaults.integer(forKey: Keys.activeSessionCount) }
		set { defaults.set(newValue, forKey: Keys.activeSessionCount) }
	}
	
	private var lastSessionTimestamp: Double {
		get { defaults.double(forKey: Keys.lastSessionTimestamp) }
		set { defaults.set(newValue, forKey: Keys.lastSessionTimestamp) }
	}
	
	private var dismissalTimestamps: [Double] {
		get { defaults.array(forKey: Keys.dismissalTimestamps) as? [Double] ?? [] }
		set { defaults.set(newValue, forKey: Keys.dismissalTimestamps) }
	}
	
	private var hasEngaged: Bool {
		get { defaults.bool(forKey: Keys.hasEngaged) }
		set { defaults.set(newValue, forKey: Keys.hasEngaged) }
	}
	
	func recordActiveSession(hasSignedInAccount: Bool) {
		let now = Date().timeIntervalSince1970
		if firstSeenTimestamp == Double(0) {
			firstSeenTimestamp = now
		}
		guard hasSignedInAccount else { return }
		if (now - lastSessionTimestamp) >= Self.sessionThrottleInterval {
			activeSessionCount += 1
			lastSessionTimestamp = now
		}
	}
	
	var isEligibleForAutoPrompt: Bool {
		guard !isPresented, !didAutoPresentThisLaunch, !hasEngaged else { return false }
		let dismissals = dismissalTimestamps
		guard dismissals.count < Self.maxDismissals else { return false }
		let firstSeen = firstSeenTimestamp
		guard firstSeen > Double(0) else { return false }
		let now = Date().timeIntervalSince1970
		guard (now - firstSeen) >= Self.minDaysSinceFirstSeen else { return false }
		guard activeSessionCount >= Self.minActiveSessions else { return false }
		if let lastDismissal = dismissals.last, (now - lastDismissal) < Self.dismissalCooldown {
			return false
		}
		return true
	}
	
	func scheduleAutoPromptIfEligible(canPresentNow: @escaping @MainActor () -> Bool) {
		scheduledTask?.cancel()
		scheduledTask = nil
		guard isEligibleForAutoPrompt && canPresentNow() else { return }
		
		scheduledTask = Task { @MainActor [weak self] in
			try? await Task.sleep(nanoseconds: 1_500_000_000)
			guard !Task.isCancelled, let self else { return }
			guard self.isEligibleForAutoPrompt && canPresentNow() else { return }
			self.didAutoPresentThisLaunch = true
			self.isPreviewPresentation = false
			self.isPresented = true
		}
	}
	
	func cancelScheduledPrompt() {
		scheduledTask?.cancel()
		scheduledTask = nil
	}
	
	func presentPreview() {
		cancelScheduledPrompt()
		isPreviewPresentation = true
		isPresented = true
	}
	
	func handlePrimaryEngagement(openURL: OpenURLAction, destination: URL) {
		if !isPreviewPresentation {
			hasEngaged = true
		}
		isPresented = false
		isPreviewPresentation = false
		openURL(destination)
	}
	
	func handleDismiss() {
		if !isPreviewPresentation {
			var dismissals = dismissalTimestamps
			dismissals.append(Date().timeIntervalSince1970)
			dismissalTimestamps = dismissals
		}
		isPresented = false
		isPreviewPresentation = false
	}
}
