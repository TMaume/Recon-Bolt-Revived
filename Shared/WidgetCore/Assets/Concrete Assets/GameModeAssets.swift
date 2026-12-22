import Foundation
import ValorantAPI

public extension AssetClient {
	func getGameModeInfo() async throws -> [GameModeInfo] {
		try await send(GameModeInfoRequest())
	}
}

private struct GameModeInfoRequest: AssetDataRequest {
	let path = "/v1/gamemodes"
	
	typealias Response = [GameModeInfo]
}

public struct GameModeInfo: AssetItem, Codable, Identifiable {
	private var uuid: ID
	public var id: ObjectID<Self, LowercaseUUID> { uuid }
	public var displayName: String
	public var duration: String?
	public var allowsMatchTimeouts: Bool
	public var isTeamVoiceAllowed: Bool
	public var isMinimapHidden: Bool
	/// Always seems to be 1.
	public var orbCount: Int
	public var teamRoles: [String]?
	public var gameFeatureOverrides: [GameFeatureToggle.Override]?
	public var gameRuleBoolOverrides: [GameRuleBool.Override]?
	public var displayIcon: AssetImage?
	public var assetPath: String
	
	/// Of course they don't do what would make sense and use the UUID; instead we need to figure out the commonalities between the asset path and the client API game mode ID (which is also trimmed down)
	public func gameID() -> GameMode.ID {
		// e.g. "ShooterGame/Content/GameModes/Bomb/BombGameMode_PrimaryAsset"
		// e.g. "ShooterGame/Content/GameModes/_Development/Swiftplay_EndOfRoundCredits/SwiftPlay_GameMode_PrimaryAsset"
		
		let pathPrefix = "ShooterGame/Content/GameModes/"
		assert(assetPath.hasPrefix(pathPrefix))
		let trimmed = assetPath.dropFirst(pathPrefix.count)
		// e.g. "Bomb/BombGameMode_PrimaryAsset"
		
		// It doesn't always end in "PrimaryAsset", so let's rely on something else instead…
		let lastSeparator = trimmed.lastIndex(of: "/")!
		return .init(String(trimmed.prefix(upTo: lastSeparator)))
		// e.g. "Bomb", "_Development/Swiftplay_EndOfRoundCredits"
	}
	
	public func gameFeatureOverride(for name: GameFeatureToggle.Name) -> Bool? {
		gameFeatureOverrides?.first { $0.featureName == name }?.state
	}
	
	public func gameRuleOverride(for name: GameRuleBool.Name) -> Bool? {
		gameRuleBoolOverrides?.first { $0.ruleName == name }?.state
	}
	
	public struct TeamRole: NamespacedID {
		public static let freeForAll = Self("FreeForAll")
		
		public static let namespace = "EAresTeamRole"
		public var rawValue: String
		public init(rawValue: String) { self.rawValue = rawValue }
	}
}

public enum GameFeatureToggle {
	public struct Name: NamespacedID {
		public static let reuseActorOnRespawn = Self("ReuseActorOnRespawn")
		public static let gunshotsInFogOfWar = Self("GunshotsInFogOfWar")
		public static let allowShoppingWhileDead = Self("AllowShoppingWhileDead")
		public static let warmupSlowdownTransition = Self("WarmupSlowdownTransition")
		public static let encourageFarDeathmatchSpawning = Self("DeathmatchEncourageFarSpawning")
		
		public static let namespace = "EGameFeatureToggleName"
		public var rawValue: String
		public init(rawValue: String) { self.rawValue = rawValue }
	}
	
	public struct Override: Codable {
		public var featureName: Name
		public var state: Bool
	}
}

public enum GameRuleBool {
	public struct Name: NamespacedID {
		public static let majorityVoteAgents = Self("MajorityVoteAgents")
		public static let isOvertimeWinByTwo = Self("IsOvertimeWinByTwo")
		
		public static let namespace = "EGameRuleBoolName"
		public var rawValue: String
		public init(rawValue: String) { self.rawValue = rawValue }
	}
	
	public struct Override: Codable {
		public var ruleName: Name
		public var state: Bool
	}
}
