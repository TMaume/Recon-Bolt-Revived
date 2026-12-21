import Foundation
import CryptoKit

@MainActor
final class SecretCodeManager: ObservableObject {
	static let shared = SecretCodeManager()

	enum RedeemResult: Equatable {
		case unlocked(AppIcon)
		case alreadyUnlocked(AppIcon)
		case invalid
	}

	private static let storageKey = "unlockedSecretIconKeys"
	private static let salt = "recon-bolt-revived.secret-icons.v1:"

	/// Salted SHA-256 hashes mapped to secret icon keys (never store plaintext codes here).
	private static let codeHashes: [String: String] = [
		"44dafb578abcf4b0f842d29fa5e6d584a045c592831f76ebd5eac3d90e54bd20": "AppIconFrance",
		"fbd1ea0f1eeb7247f7fbde045b0c30de2fd4535b8083f0c5860691a45708f91b": "AppIconChrome",
		"fc20e54b134aef9f1ebc7df2d7e9a09a2d3ae1684a594807b34ff686077f40b0": "AppIconTemplate",
	]

	private let defaults: UserDefaults

	@Published private(set) var unlockedKeys: Set<String>

	init(defaults: UserDefaults = .standard) {
		self.defaults = defaults
		let saved = defaults.stringArray(forKey: Self.storageKey) ?? []
		self.unlockedKeys = Set(saved)
	}

	var unlockedSecretIcons: [AppIcon] {
		AppIcon.secretIcons.filter { icon in
			guard let key = icon.key else { return false }
			return unlockedKeys.contains(key)
		}
	}

	func isUnlocked(_ icon: AppIcon) -> Bool {
		guard let key = icon.key else { return false }
		return unlockedKeys.contains(key)
	}

	@discardableResult
	func redeem(_ rawCode: String) -> RedeemResult {
		let normalized = rawCode.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
		guard !normalized.isEmpty else { return .invalid }

		let hash = Self.sha256Hex(Self.salt + normalized)
		guard let iconKey = Self.codeHashes[hash],
		      let icon = AppIcon.secretIcons.first(where: { $0.key == iconKey }) else {
			return .invalid
		}

		if unlockedKeys.contains(iconKey) {
			return .alreadyUnlocked(icon)
		}

		unlockedKeys.insert(iconKey)
		defaults.set(Array(unlockedKeys).sorted(), forKey: Self.storageKey)
		return .unlocked(icon)
	}

	func resetAll() {
		unlockedKeys.removeAll()
		defaults.removeObject(forKey: Self.storageKey)
	}

	private static func sha256Hex(_ input: String) -> String {
		let digest = SHA256.hash(data: Data(input.utf8))
		return digest.map { String(format: "%02x", $0) }.joined()
	}
}
