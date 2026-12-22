import ReconBoltWidgetCore
import Foundation
import UniformTypeIdentifiers
import ValorantAPI

extension UTType {
	static let reconBoltBackup = UTType(exportedAs: "com.dtl21.recon-bolt.backup", conformingTo: .data)
}

enum BackupModuleGroup: String, CaseIterable, Identifiable, Sendable {
	case matches
	case profiles
	case accountData
	case social
	case appData
	
	var id: String { rawValue }
	
	private static let kindsByGroup: [BackupModuleGroup: [BackupModuleKind]] = {
		Dictionary(grouping: BackupModuleKind.allCases, by: \.group)
	}()
	
	var kinds: [BackupModuleKind] {
		Self.kindsByGroup[self] ?? []
	}
	
	var title: String {
		switch self {
		case .matches: return String(localized: "Matches")
		case .profiles: return String(localized: "Player Profiles")
		case .accountData: return String(localized: "Account & Bookmarks")
		case .social: return String(localized: "Social")
		case .appData: return String(localized: "App & Preferences")
		}
	}
}

enum BackupModuleKind: String, CaseIterable, Codable, Identifiable, Hashable, Sendable {
	case matchLists = "matches.lists"
	case matchDetails = "matches.details"
	case careerSummaries = "players.career"
	case users = "players.users"
	case playerIdentities = "players.identities"
	case usernameHistory = "players.usernames"
	case bookmarks = "bookmarks"
	case lookupHistory = "lookupHistory"
	case shopHistory = "account.shopHistory"
	case seasonGoals = "account.seasonGoals"
	case progressTimeline = "account.progressTimeline"
	case loadoutPresets = "account.loadoutPresets"
	case favoritesPresets = "account.favoritesPresets"
	case settingsSnapshots = "account.settingsSnapshots"
	case socialFriends = "social.friends"
	case socialMessages = "social.messages"
	case wishlist = "global.wishlist"
	case lineupFavorites = "global.lineups"
	case profileStudioDesigns = "global.profileStudioDesigns"
	case savedCrosshairs = "global.savedCrosshairs"
	case appSettings = "global.appSettings"
	
	var id: String { rawValue }
	
	static let currentSchemaVersion = 1
	
	static var defaultExportSelection: Set<BackupModuleKind> {
		Set(allCases).subtracting([.socialMessages])
	}
	
	static var essentialSelection: Set<BackupModuleKind> {
		Set(allCases).subtracting([.socialMessages, .appSettings])
	}
	
	var group: BackupModuleGroup {
		switch self {
		case .matchLists, .matchDetails:
			return .matches
		case .careerSummaries, .users, .playerIdentities, .usernameHistory:
			return .profiles
		case .bookmarks, .lookupHistory, .shopHistory, .seasonGoals, .progressTimeline, .loadoutPresets, .favoritesPresets, .settingsSnapshots:
			return .accountData
		case .socialFriends, .socialMessages:
			return .social
		case .wishlist, .lineupFavorites, .profileStudioDesigns, .savedCrosshairs, .appSettings:
			return .appData
		}
	}
	
	var displayName: String {
		switch self {
		case .matchLists: return String(localized: "Match History Lists")
		case .matchDetails: return String(localized: "Full Match Details")
		case .careerSummaries: return String(localized: "Career & Rank Summaries")
		case .users: return String(localized: "Player Names & Tags")
		case .playerIdentities: return String(localized: "Cards, Titles & Levels")
		case .usernameHistory: return String(localized: "Username History")
		case .bookmarks: return String(localized: "Bookmarked Players")
		case .lookupHistory: return String(localized: "Recent Player Searches")
		case .shopHistory: return String(localized: "Daily Shop & Night Market History")
		case .seasonGoals: return String(localized: "Season Rank Goals")
		case .progressTimeline: return String(localized: "Progress Timelines")
		case .loadoutPresets: return String(localized: "Loadout Presets")
		case .favoritesPresets: return String(localized: "Favorites Presets")
		case .settingsSnapshots: return String(localized: "Player Settings Snapshots")
		case .socialFriends: return String(localized: "Friends List & Activity")
		case .socialMessages: return String(localized: "Chat Messages")
		case .wishlist: return String(localized: "Skin Wishlist")
		case .lineupFavorites: return String(localized: "Favorite Line-Ups")
		case .profileStudioDesigns: return String(localized: "Profile Studio Cards")
		case .savedCrosshairs: return String(localized: "Saved Crosshairs")
		case .appSettings: return String(localized: "App Settings & Theme")
		}
	}
	
	var subtitle: String {
		switch self {
		case .matchLists: return String(localized: "Competitive updates, RR changes, and match index per player")
		case .matchDetails: return String(localized: "Scoreboards, rounds, economy, kills, and player stats")
		case .careerSummaries: return String(localized: "Seasonal ranks, act badges, and win counts")
		case .users: return String(localized: "Game names and taglines (includes incognito co-players in exported matches)")
		case .playerIdentities: return String(localized: "Player cards, titles, and account levels")
		case .usernameHistory: return String(localized: "Tracked Riot ID name changes over time")
		case .bookmarks: return String(localized: "Saved player bookmarks and regions")
		case .lookupHistory: return String(localized: "Recent career search history")
		case .shopHistory: return String(localized: "Recorded daily store and Night Market offers")
		case .seasonGoals: return String(localized: "Target ranks and climb baselines")
		case .progressTimeline: return String(localized: "Account level, leaderboard rank, and wallet history over time")
		case .loadoutPresets: return String(localized: "Saved weapon skin and expression loadouts")
		case .favoritesPresets: return String(localized: "Saved in-game VALORANT favorites collections")
		case .settingsSnapshots: return String(localized: "Backed-up in-game Valorant settings")
		case .socialFriends: return String(localized: "Cached friends, cards, and friend list events")
		case .socialMessages: return String(localized: "Private XMPP chat history (unchecked by default)")
		case .wishlist: return String(localized: "Wishlisted weapon skins")
		case .lineupFavorites: return String(localized: "Saved Tricks.gg line-up guides")
		case .profileStudioDesigns: return String(localized: "Custom Profile Studio card designs and layouts")
		case .savedCrosshairs: return String(localized: "Locally created and saved crosshair profiles")
		case .appSettings: return String(localized: "Theme, custom accent color, interface, and auto-delete rules")
		}
	}
	
	var icon: String {
		switch self {
		case .matchLists: return "list.bullet.rectangle"
		case .matchDetails: return "sportscourt"
		case .careerSummaries: return "chart.bar"
		case .users: return "person.text.rectangle"
		case .playerIdentities: return "person.crop.square"
		case .usernameHistory: return "clock.arrow.circlepath"
		case .bookmarks: return "bookmark"
		case .lookupHistory: return "magnifyingglass"
		case .shopHistory: return "bag"
		case .seasonGoals: return "flag"
		case .progressTimeline: return "chart.xyaxis.line"
		case .loadoutPresets: return "square.3.layers.3d"
		case .favoritesPresets: return "star.square.on.square"
		case .settingsSnapshots: return "slider.horizontal.below.rectangle"
		case .socialFriends: return "person.2"
		case .socialMessages: return "bubble.left.and.bubble.right"
		case .wishlist: return "heart"
		case .lineupFavorites: return "map"
		case .profileStudioDesigns: return "person.text.rectangle.fill"
		case .savedCrosshairs: return "scope"
		case .appSettings: return "gearshape"
		}
	}
	
	var isPlayerScoped: Bool {
		switch self {
		case .wishlist, .lineupFavorites, .profileStudioDesigns, .savedCrosshairs, .appSettings:
			return false
		default:
			return true
		}
	}
	
	var isSensitivePrivate: Bool {
		self == .socialMessages
	}
}

struct BackupEncryptionMetadata: Codable, Equatable, Sendable {
	var algorithm: String
	var kdf: String
	var iterations: Int
	var saltBase64: String
}

struct BackupPlayerSummary: Codable, Identifiable, Equatable, Hashable {
	enum Role: String, Codable, Comparable, Sendable {
		case account
		case bookmark
		case cached
		
		private var sortRank: Int {
			switch self {
			case .account: return 0
			case .bookmark: return 1
			case .cached: return 2
			}
		}
		
		var sectionTitle: String {
			switch self {
			case .account: return String(localized: "My Accounts")
			case .bookmark: return String(localized: "Bookmarked Players")
			case .cached: return String(localized: "Other Cached Players")
			}
		}
		
		var icon: String {
			switch self {
			case .account: return "person.crop.circle"
			case .bookmark: return "bookmark"
			case .cached: return "person.2"
			}
		}
		
		static func < (lhs: Role, rhs: Role) -> Bool {
			lhs.sortRank < rhs.sortRank
		}
	}
	
	var id: User.ID
	var gameName: String
	var tagLine: String
	var role: Role
	var matchCount: Int
	
	var displayName: String {
		if !gameName.isEmpty {
			return tagLine.isEmpty ? gameName : "\(gameName) #\(tagLine)"
		}
		return String(id.description.prefix(8)) + "…"
	}
}

struct BackupModuleDescriptor: Codable, Equatable, Identifiable, Sendable {
	var id: String
	var schemaVersion: Int
	var compression: String
	var itemCount: Int
	var uncompressedBytes: Int
	var wireBytes: Int
	var wireSHA256: String
	var plaintextSHA256: String
	
	var knownKind: BackupModuleKind? {
		BackupModuleKind(rawValue: id)
	}
}

struct BackupManifest: Codable, Equatable {
	var formatVersion: Int
	var exportID: UUID
	var createdAt: Date
	var appVersion: String
	var encryption: BackupEncryptionMetadata?
	var players: [BackupPlayerSummary]
	var modules: [BackupModuleDescriptor]
}

struct BackupIntegrityBlock: Codable, Equatable, Sendable {
	var hmacAlgorithm: String
	var appHMACBase64: String
	var signatureAlgorithm: String
	var signerPublicKeyBase64: String
	var signerFingerprint: String
	var deviceSignatureBase64: String
	var passwordHMACBase64: String?
}

enum BackupImportMode: String, CaseIterable, Identifiable, Sendable {
	case merge
	case replace
	
	var id: String { rawValue }
	
	var title: String {
		switch self {
		case .merge: return String(localized: "Merge with Existing")
		case .replace: return String(localized: "Replace Selected")
		}
	}
	
	var subtitle: String {
		switch self {
		case .merge: return String(localized: "Keeps existing local data and adds or updates newer entries from the backup.")
		case .replace: return String(localized: "Clears each selected category before restoring data from the backup.")
		}
	}
}

enum BackupTrustStatus: Equatable, Sendable {
	case verifiedThisDevice(fingerprint: String)
	case verifiedOtherDevice(fingerprint: String)
	
	var fingerprint: String {
		switch self {
		case .verifiedThisDevice(let fp), .verifiedOtherDevice(let fp):
			return fp
		}
	}
	
	var isThisDevice: Bool {
		if case .verifiedThisDevice = self { return true }
		return false
	}
}

enum BackupError: Error, LocalizedError {
	case emptySelection
	case invalidFormat(String)
	case unsupportedVersion(Int)
	case integrityViolation(String)
	case passwordRequired
	case wrongPassword
	case decryptionFailed
	case decompressionFailed(String)
	case semanticValidationFailed(String)
	case cryptoFailure(String)
	
	var errorDescription: String? {
		switch self {
		case .emptySelection:
			return String(localized: "Select at least one category with data to continue.")
		case .invalidFormat(let reason):
			return String(localized: "Invalid backup file: \(reason)")
		case .unsupportedVersion(let version):
			return String(localized: "Backup format version \(version) is not supported by this version of Recon Bolt.")
		case .integrityViolation(let reason):
			return String(localized: "Integrity verification failed — this backup has been modified or corrupted (\(reason)). Import has been blocked.")
		case .passwordRequired:
			return String(localized: "This backup is password-encrypted. Enter the password to unlock it.")
		case .wrongPassword:
			return String(localized: "Incorrect password. Unable to verify and decrypt this backup.")
		case .decryptionFailed:
			return String(localized: "Decryption failed — the encrypted payload may have been tampered with.")
		case .decompressionFailed(let reason):
			return String(localized: "Could not decompress backup payload: \(reason)")
		case .semanticValidationFailed(let reason):
			return String(localized: "Backup data failed validation checks and was rejected: \(reason)")
		case .cryptoFailure(let reason):
			return String(localized: "Cryptographic operation failed: \(reason)")
		}
	}
}

enum BackupCoders {
	static func makeEncoder() -> JSONEncoder {
		let encoder = JSONEncoder()
		encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
		encoder.dateEncodingStrategy = .millisecondsSince1970
		return encoder
	}
	
	static func makeDecoder() -> JSONDecoder {
		let decoder = JSONDecoder()
		decoder.dateDecodingStrategy = .millisecondsSince1970
		return decoder
	}
}
