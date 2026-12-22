import ReconBoltWidgetCore
import Foundation

/// Checks GitHub Releases at most once per day (or on demand) to compare the installed app version
/// against the latest published release.
@MainActor
final class GitHubUpdateChecker: ObservableObject {
	enum Status: Equatable {
		case checking
		case upToDate(latestVersion: String, releaseURL: URL)
		case updateAvailable(latestVersion: String, releaseURL: URL)
		case error(message: String, releaseURL: URL)
	}
	
	private struct GitHubReleaseResponse: Decodable {
		let tagName: String
		let htmlURL: String
		
		enum CodingKeys: String, CodingKey {
			case tagName = "tag_name"
			case htmlURL = "html_url"
		}
	}
	
	private enum CacheKey {
		static let lastCheckedAt = "githubUpdateChecker.lastCheckedAt"
		static let lastStatusKind = "githubUpdateChecker.lastStatusKind"
		static let lastLatestVersion = "githubUpdateChecker.lastLatestVersion"
		static let lastReleaseURL = "githubUpdateChecker.lastReleaseURL"
		static let lastErrorMessage = "githubUpdateChecker.lastErrorMessage"
	}
	
	private static let checkInterval: TimeInterval = 24 * 60 * 60
	
	let repoSlug: String
	let currentVersion: String
	@Published private(set) var status: Status
	@Published private(set) var lastCheckedAt: Date?
	
	private let defaults: UserDefaults
	private let session: URLSession
	
	var fallbackReleasesURL: URL {
		URL(string: "https://github.com/\(repoSlug)/releases/latest")
			?? URL(string: "https://github.com/\(repoSlug)/releases")!
	}
	
	init(
		repoSlug: String = AppReleaseCatalog.latest.repoSlug,
		currentVersion: String? = nil,
		defaults: UserDefaults = .standard,
		session: URLSession = .shared
	) {
		self.repoSlug = repoSlug
		self.currentVersion = currentVersion ?? Self.installedVersion()
		self.defaults = defaults
		self.session = session
		
		let cachedTimestamp = defaults.double(forKey: CacheKey.lastCheckedAt)
		if cachedTimestamp > 0 {
			self.lastCheckedAt = Date(timeIntervalSince1970: cachedTimestamp)
		} else {
			self.lastCheckedAt = nil
		}
		
		self.status = Self.loadCachedStatus(
			defaults: defaults,
			fallbackURL: URL(string: "https://github.com/\(repoSlug)/releases/latest")!
		) ?? .checking
	}
	
	/// Checks GitHub only if no recent check succeeded within the last 24 hours.
	func checkIfNeeded(now: Date = Date()) async {
		if let lastCheckedAt,
		   now.timeIntervalSince(lastCheckedAt) < Self.checkInterval,
		   case .error = status {
			// Retry automatically when the previous cached state was an error.
		} else if let lastCheckedAt,
				  now.timeIntervalSince(lastCheckedAt) < Self.checkInterval,
				  status != .checking {
			return
		}
		
		await fetchLatestRelease(now: now)
	}
	
	/// Forces an immediate GitHub release check regardless of the 24-hour cache.
	func forceCheck() async {
		await fetchLatestRelease(now: Date())
	}
	
	private func fetchLatestRelease(now: Date) async {
		status = .checking
		
		guard let apiURL = URL(string: "https://api.github.com/repos/\(repoSlug)/releases/latest") else {
			applyResult(.error(message: String(localized: "Invalid repository URL"), releaseURL: fallbackReleasesURL), checkedAt: now)
			return
		}
		
		var request = URLRequest(url: apiURL)
		request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
		request.setValue("Recon-Bolt-Revived", forHTTPHeaderField: "User-Agent")
		request.timeoutInterval = 10
		
		do {
			let (data, response) = try await session.data(for: request)
			if let httpResponse = response as? HTTPURLResponse,
			   !(200...299).contains(httpResponse.statusCode) {
				applyResult(
					.error(message: String(localized: "GitHub returned HTTP \(httpResponse.statusCode)"), releaseURL: fallbackReleasesURL),
					checkedAt: now
				)
				return
			}
			
			let decoded = try JSONDecoder().decode(GitHubReleaseResponse.self, from: data)
			let releaseURL = URL(string: decoded.htmlURL) ?? fallbackReleasesURL
			let formattedLatest = Self.displayTag(for: decoded.tagName)
			
			if Self.isVersion(decoded.tagName, newerThan: currentVersion) {
				applyResult(.updateAvailable(latestVersion: formattedLatest, releaseURL: releaseURL), checkedAt: now)
			} else {
				applyResult(.upToDate(latestVersion: formattedLatest, releaseURL: releaseURL), checkedAt: now)
			}
		} catch is CancellationError {
			return
		} catch {
			applyResult(.error(message: error.localizedDescription, releaseURL: fallbackReleasesURL), checkedAt: now)
		}
	}
	
	private func applyResult(_ newStatus: Status, checkedAt: Date) {
		status = newStatus
		lastCheckedAt = checkedAt
		defaults.set(checkedAt.timeIntervalSince1970, forKey: CacheKey.lastCheckedAt)
		
		switch newStatus {
		case .checking:
			break
		case .upToDate(let latestVersion, let releaseURL):
			defaults.set("upToDate", forKey: CacheKey.lastStatusKind)
			defaults.set(latestVersion, forKey: CacheKey.lastLatestVersion)
			defaults.set(releaseURL.absoluteString, forKey: CacheKey.lastReleaseURL)
			defaults.removeObject(forKey: CacheKey.lastErrorMessage)
		case .updateAvailable(let latestVersion, let releaseURL):
			defaults.set("updateAvailable", forKey: CacheKey.lastStatusKind)
			defaults.set(latestVersion, forKey: CacheKey.lastLatestVersion)
			defaults.set(releaseURL.absoluteString, forKey: CacheKey.lastReleaseURL)
			defaults.removeObject(forKey: CacheKey.lastErrorMessage)
		case .error(let message, let releaseURL):
			defaults.set("error", forKey: CacheKey.lastStatusKind)
			defaults.set(message, forKey: CacheKey.lastErrorMessage)
			defaults.set(releaseURL.absoluteString, forKey: CacheKey.lastReleaseURL)
		}
	}
	
	private static func loadCachedStatus(defaults: UserDefaults, fallbackURL: URL) -> Status? {
		guard let kind = defaults.string(forKey: CacheKey.lastStatusKind) else { return nil }
		let releaseURL = defaults.string(forKey: CacheKey.lastReleaseURL).flatMap(URL.init(string:)) ?? fallbackURL
		
		switch kind {
		case "upToDate":
			guard let version = defaults.string(forKey: CacheKey.lastLatestVersion) else { return nil }
			return .upToDate(latestVersion: version, releaseURL: releaseURL)
		case "updateAvailable":
			guard let version = defaults.string(forKey: CacheKey.lastLatestVersion) else { return nil }
			return .updateAvailable(latestVersion: version, releaseURL: releaseURL)
		case "error":
			let message = defaults.string(forKey: CacheKey.lastErrorMessage) ?? String(localized: "Unable to check for updates")
			return .error(message: message, releaseURL: releaseURL)
		default:
			return nil
		}
	}
	
	private nonisolated static func installedVersion() -> String {
		let shortVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String
		return displayTag(for: shortVersion ?? AppReleaseCatalog.latest.versionTag)
	}
	
	private nonisolated static func displayTag(for raw: String) -> String {
		let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !trimmed.isEmpty else { return "v0.0.0" }
		return trimmed.hasPrefix("v") || trimmed.hasPrefix("V") ? "v\(trimmed.dropFirst())" : "v\(trimmed)"
	}
	
	static func isVersion(_ candidate: String, newerThan current: String) -> Bool {
		let lhs = numericComponents(from: candidate)
		let rhs = numericComponents(from: current)
		let count = max(lhs.count, rhs.count)
		
		for index in 0..<count {
			let lValue = index < lhs.count ? lhs[index] : 0
			let rValue = index < rhs.count ? rhs[index] : 0
			if lValue != rValue {
				return lValue > rValue
			}
		}
		return false
	}
	
	private static func numericComponents(from version: String) -> [Int] {
		var cleaned = version.trimmingCharacters(in: .whitespacesAndNewlines)
		if cleaned.hasPrefix("v") || cleaned.hasPrefix("V") {
			cleaned = String(cleaned.dropFirst())
		}
		let core = cleaned.split(separator: "-", maxSplits: 1).first.map(String.init) ?? cleaned
		return core.split(separator: ".").map { Int($0) ?? 0 }
	}
}
