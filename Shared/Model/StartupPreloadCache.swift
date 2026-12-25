import Foundation
import ReconBoltWidgetCore
import UIKit
import ValorantAPI

// MARK: - Shared Lightweight Cache Snapshots

struct StorefrontCacheSnapshot: Codable {
	var userID: User.ID? = nil
	var storefront: Storefront
	var wallet: StoreWallet
	var updateTime: Date
	
	static func filename(for userID: User.ID) -> String {
		"StorefrontCache.\(userID.rawID.description).v1.json"
	}
	
	func isValid(for expectedUserID: User.ID, at now: Date = .now) -> Bool {
		if let userID, userID != expectedUserID {
			return false
		}
		let remaining = storefront.dailySkinStore.remainingDuration
		guard remaining > 0 else { return false }
		let dailyExpiry = updateTime.addingTimeInterval(remaining)
		return now < dailyExpiry
	}
}

struct LiveLoadoutSnapshot: Codable {
	var userID: User.ID
	var loadout: Loadout
	var fetchTime: Date
	
	static func filename(for userID: User.ID) -> String {
		"LiveLoadoutSnapshot.\(userID.rawID.description).v1.json"
	}
}

struct LiveInventorySnapshot: Codable {
	var userID: User.ID
	var inventory: Inventory
	var fetchTime: Date
	
	static func filename(for userID: User.ID) -> String {
		"LiveInventorySnapshot.\(userID.rawID.description).v1.json"
	}
}

struct LiveContractsCacheSnapshot: Codable {
	var userID: User.ID? = nil
	var contracts: ContractDetails
	var daily: DailyTicketProgress
	var fetchTime: Date
	var accountXP: AccountXP?
	var activeRecruitment: ActiveRecruitmentEvent?
	var agentMastery: AgentMastery?
	
	static func filename(for userID: User.ID) -> String {
		"LiveContractsCache.\(userID.rawID.description).v1.json"
	}
	
	func matches(userID expectedUserID: User.ID) -> Bool {
		userID == nil || userID == expectedUserID
	}
}

// MARK: - Unobserved Silent Idle Disk Preload Cache

/// Thread-safe, strictly non-observable in-memory preload cache for inactive root tabs.
/// Deliberately NOT an `ObservableObject` so background disk reads never trigger SwiftUI re-renders.
final class StartupPreloadCache: @unchecked Sendable {
	static let shared = StartupPreloadCache()
	
	private let lock = NSLock()
	private var activeUserID: User.ID?
	private var career: CareerStartupSnapshot?
	private var store: StorefrontCacheSnapshot?
	private var liveLoadout: LiveLoadoutSnapshot?
	private var liveContracts: LiveContractsCacheSnapshot?
	private var preloadTask: Task<Void, Never>?
	private var memoryWarningObserver: NSObjectProtocol?
	
	private init() {
		memoryWarningObserver = NotificationCenter.default.addObserver(
			forName: UIApplication.didReceiveMemoryWarningNotification,
			object: nil,
			queue: nil
		) { [weak self] _ in
			self?.clear()
		}
	}
	
	deinit {
		if let memoryWarningObserver {
			NotificationCenter.default.removeObserver(memoryWarningObserver)
		}
	}
	
	func clear() {
		lock.lock()
		let task = preloadTask
		preloadTask = nil
		activeUserID = nil
		career = nil
		store = nil
		liveLoadout = nil
		liveContracts = nil
		lock.unlock()
		task?.cancel()
	}
	
	func scheduleIdlePreload(
		for userID: User.ID,
		excluding initialTab: ContentView.Tab,
		delaySeconds: Double = Double(1.5)
	) {
		lock.lock()
		let previousTask = preloadTask
		if activeUserID != userID {
			career = nil
			store = nil
			liveLoadout = nil
			liveContracts = nil
		}
		activeUserID = userID
		let task = Task.detached(priority: .utility) { [weak self] in
			let sleepNanos = UInt64(max(Double(0), delaySeconds) * Double(1_000_000_000))
			try? await Task.sleep(nanoseconds: sleepNanos)
			guard !Task.isCancelled, let self, self.isCurrentUser(userID) else { return }
			
			if initialTab != .career {
				let loadedCareer = await CareerStartupSnapshot.loadAsync(for: userID)
				guard !Task.isCancelled, self.isCurrentUser(userID) else { return }
				if let loadedCareer {
					self.storeCareer(loadedCareer, for: userID)
				}
			}
			
			if initialTab != .store {
				let loadedStore = await LocalJSONStore.loadAsync(
					StorefrontCacheSnapshot.self,
					from: StorefrontCacheSnapshot.filename(for: userID),
					qos: .utility
				)
				guard !Task.isCancelled, self.isCurrentUser(userID) else { return }
				if let loadedStore, loadedStore.isValid(for: userID, at: .now) {
					self.storeShop(loadedStore, for: userID)
				}
			}
			
			if initialTab != .live {
				// Never preload heavy Inventory into StartupPreloadCache; only lightweight Loadout + Contracts.
				let loadedLoadout = await LocalJSONStore.loadAsync(
					LiveLoadoutSnapshot.self,
					from: LiveLoadoutSnapshot.filename(for: userID),
					qos: .utility
				)
				guard !Task.isCancelled, self.isCurrentUser(userID) else { return }
				if let loadedLoadout, loadedLoadout.userID == userID {
					self.storeLiveLoadout(loadedLoadout, for: userID)
				}
				
				let loadedContracts = await LocalJSONStore.loadAsync(
					LiveContractsCacheSnapshot.self,
					from: LiveContractsCacheSnapshot.filename(for: userID),
					qos: .utility
				)
				guard !Task.isCancelled, self.isCurrentUser(userID) else { return }
				if let loadedContracts, loadedContracts.matches(userID: userID) {
					self.storeLiveContracts(loadedContracts, for: userID)
				}
			}
		}
		preloadTask = task
		lock.unlock()
		previousTask?.cancel()
	}
	
	// MARK: - Consume-Once Synchronous Getters
	
	func takeCareer(for userID: User.ID) -> CareerStartupSnapshot? {
		lock.lock()
		defer { lock.unlock() }
		guard activeUserID == userID, let value = career, value.userID == userID else {
			return nil
		}
		career = nil
		return value
	}
	
	func takeValidStore(for userID: User.ID, at now: Date = .now) -> StorefrontCacheSnapshot? {
		lock.lock()
		defer { lock.unlock() }
		guard activeUserID == userID, let value = store else {
			return nil
		}
		store = nil
		guard value.isValid(for: userID, at: now) else {
			return nil
		}
		return value
	}
	
	func takeLiveLoadout(for userID: User.ID) -> LiveLoadoutSnapshot? {
		lock.lock()
		defer { lock.unlock() }
		guard activeUserID == userID, let value = liveLoadout, value.userID == userID else {
			return nil
		}
		liveLoadout = nil
		return value
	}
	
	func takeLiveContracts(for userID: User.ID) -> LiveContractsCacheSnapshot? {
		lock.lock()
		defer { lock.unlock() }
		guard activeUserID == userID, let value = liveContracts, value.matches(userID: userID) else {
			return nil
		}
		liveContracts = nil
		return value
	}
	
	// MARK: - Locked Helpers
	
	private func isCurrentUser(_ userID: User.ID) -> Bool {
		lock.lock()
		defer { lock.unlock() }
		return activeUserID == userID
	}
	
	private func storeCareer(_ value: CareerStartupSnapshot, for userID: User.ID) {
		lock.lock()
		defer { lock.unlock() }
		guard activeUserID == userID else { return }
		career = value
	}
	
	private func storeShop(_ value: StorefrontCacheSnapshot, for userID: User.ID) {
		lock.lock()
		defer { lock.unlock() }
		guard activeUserID == userID else { return }
		store = value
	}
	
	private func storeLiveLoadout(_ value: LiveLoadoutSnapshot, for userID: User.ID) {
		lock.lock()
		defer { lock.unlock() }
		guard activeUserID == userID else { return }
		liveLoadout = value
	}
	
	private func storeLiveContracts(_ value: LiveContractsCacheSnapshot, for userID: User.ID) {
		lock.lock()
		defer { lock.unlock() }
		guard activeUserID == userID else { return }
		liveContracts = value
	}
}
