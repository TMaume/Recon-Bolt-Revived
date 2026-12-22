import ReconBoltWidgetCore
import Foundation
import CryptoKit
import ValorantAPI

@MainActor
final class SecretCodeManager: ObservableObject {
	static let shared = SecretCodeManager()

	enum RedeemResult: Equatable {
		case unlocked(AppIcon)
		case alreadyUnlocked(AppIcon)
		case unlockedAllRanks
		case alreadyUnlockedAllRanks
		case expired
		case networkUnavailable
		case invalid
	}

	private struct RemoteManifest: Codable {
		let version: Int
		let salt: String
		let codes: [RemoteCodeEntry]
	}

	private struct RemoteCodeEntry: Codable {
		let hash: String
		let target: String
		let enabled: Bool?
		let expiresAt: String?
	}

	private static let remoteURL = URL(
		string: "https://raw.githubusercontent.com/TMaume/Recon-Bolt-Revived/main/.github/data/codes.json"
	)!
	private static let storageKey = "unlockedSecretIconKeys"
	private static let allRanksStorageKey = "allRanksUnlockedByCode"
	private static let highestRankTierStorageKey = "highestUnlockedRankTier"
	private static let cachedManifestKey = "cachedSecretCodeManifest"
	private static let allRanksSentinel = "__all_ranks__"

	private let defaults: UserDefaults
	private let session: URLSession

	@Published private(set) var unlockedKeys: Set<String>
	@Published private(set) var allRanksUnlockedByCode: Bool
	@Published private(set) var highestUnlockedRankTier: Int
	@Published private(set) var isRedeeming = false

	init(defaults: UserDefaults = .standard, session: URLSession = .shared) {
		self.defaults = defaults
		self.session = session
		let saved = defaults.stringArray(forKey: Self.storageKey) ?? []
		self.unlockedKeys = Set(saved)
		self.allRanksUnlockedByCode = defaults.bool(forKey: Self.allRanksStorageKey)
		self.highestUnlockedRankTier = defaults.integer(forKey: Self.highestRankTierStorageKey)
	}

	var hasAnyCodeUnlock: Bool {
		!unlockedKeys.isEmpty || allRanksUnlockedByCode
	}

	var unlockedCodeCount: Int {
		unlockedKeys.count + (allRanksUnlockedByCode ? 1 : 0)
	}

	var unlockedSecretIcons: [AppIcon] {
		AppIcon.secretIcons.filter { icon in
			guard let key = icon.key else { return false }
			return unlockedKeys.contains(key)
		}
	}

	func isUnlocked(_ icon: AppIcon) -> Bool {
		if icon.requiredRankTier != nil {
			return isRankIconUnlocked(icon)
		}
		guard let key = icon.key else { return false }
		return unlockedKeys.contains(key)
	}

	func isRankIconUnlocked(_ icon: AppIcon) -> Bool {
		guard let requiredTier = icon.requiredRankTier else { return true }
		return allRanksUnlockedByCode || highestUnlockedRankTier >= requiredTier
	}

	func recordPeakRankTier(_ tier: Int) {
		guard tier >= 3, tier > highestUnlockedRankTier else { return }
		highestUnlockedRankTier = tier
		defaults.set(tier, forKey: Self.highestRankTierStorageKey)
	}

	func recordPeakRank(from summary: CareerSummary) {
		guard let bySeason = summary.competitiveInfo?.bySeason else { return }
		let maxTier = bySeason.values.compactMap { $0.peakRank()?.rank }.max() ?? 0
		recordPeakRankTier(maxTier)
	}

	func syncPeakRanks(from accountManager: AccountManager) async {
		let accountIDs = accountManager.storedAccounts
		let manager = LocalDataProvider.shared.careerSummaryManager
		for id in accountIDs {
			if let summary = await manager.cachedObject(for: id) {
				recordPeakRank(from: summary)
			}
		}
	}

	@discardableResult
	func redeem(_ rawCode: String) async -> RedeemResult {
		let normalized = rawCode.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
		guard !normalized.isEmpty else { return .invalid }

		isRedeeming = true
		defer { isRedeeming = false }

		guard let manifest = await loadManifest() else {
			return .networkUnavailable
		}

		let hash = Self.sha256Hex(manifest.salt + normalized)
		let matchingEntries = manifest.codes.filter { $0.hash.lowercased() == hash }
		guard !matchingEntries.isEmpty else {
			return .invalid
		}

		let now = Date()
		var sawExpired = false
		var unlockedAnyIcon: AppIcon?
		var alreadyUnlockedIcon: AppIcon?
		var unlockedAllRanksNow = false
		var alreadyUnlockedAllRanksNow = false

		for entry in matchingEntries {
			if entry.enabled == false {
				continue
			}

			if let expiresAt = entry.expiresAt, let expirationDate = Self.parseISO8601(expiresAt), expirationDate < now {
				sawExpired = true
				continue
			}

			let target = entry.target
			if target == Self.allRanksSentinel {
				if allRanksUnlockedByCode {
					alreadyUnlockedAllRanksNow = true
				} else {
					allRanksUnlockedByCode = true
					defaults.set(true, forKey: Self.allRanksStorageKey)
					unlockedAllRanksNow = true
				}
				continue
			}

			guard let icon = AppIcon.secretIcons.first(where: { $0.key == target }) else {
				continue
			}

			if unlockedKeys.contains(target) {
				if alreadyUnlockedIcon == nil { alreadyUnlockedIcon = icon }
			} else {
				unlockedKeys.insert(target)
				if unlockedAnyIcon == nil { unlockedAnyIcon = icon }
			}
		}

		if unlockedAnyIcon != nil {
			defaults.set(Array(unlockedKeys).sorted(), forKey: Self.storageKey)
		}

		if let icon = unlockedAnyIcon {
			return .unlocked(icon)
		}
		if unlockedAllRanksNow {
			return .unlockedAllRanks
		}
		if let icon = alreadyUnlockedIcon {
			return .alreadyUnlocked(icon)
		}
		if alreadyUnlockedAllRanksNow {
			return .alreadyUnlockedAllRanks
		}
		return sawExpired ? .expired : .invalid
	}

	func resetAll() {
		unlockedKeys.removeAll()
		allRanksUnlockedByCode = false
		defaults.removeObject(forKey: Self.storageKey)
		defaults.removeObject(forKey: Self.allRanksStorageKey)
	}

	private func loadManifest() async -> RemoteManifest? {
		if let remote = await fetchRemoteManifest() {
			return remote
		}
		return loadCachedManifest()
	}

	private func fetchRemoteManifest() async -> RemoteManifest? {
		var request = URLRequest(url: Self.remoteURL)
		request.cachePolicy = .reloadIgnoringLocalCacheData
		request.timeoutInterval = 8

		do {
			let (data, response) = try await session.data(for: request)
			guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
				return nil
			}
			let manifest = try JSONDecoder().decode(RemoteManifest.self, from: data)
			defaults.set(data, forKey: Self.cachedManifestKey)
			return manifest
		} catch {
			return nil
		}
	}

	private func loadCachedManifest() -> RemoteManifest? {
		guard let data = defaults.data(forKey: Self.cachedManifestKey) else {
			return nil
		}
		return try? JSONDecoder().decode(RemoteManifest.self, from: data)
	}

	private static func parseISO8601(_ value: String) -> Date? {
		let formatter = ISO8601DateFormatter()
		formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
		if let date = formatter.date(from: value) {
			return date
		}
		formatter.formatOptions = [.withInternetDateTime]
		return formatter.date(from: value)
	}

	private static func sha256Hex(_ input: String) -> String {
		let digest = SHA256.hash(data: Data(input.utf8))
		return digest.map { String(format: "%02x", $0) }.joined()
	}
}
