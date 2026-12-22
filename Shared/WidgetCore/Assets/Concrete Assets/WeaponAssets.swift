import SwiftUI
import ValorantAPI
import HandyOperators

public extension AssetClient {
	func getWeaponInfo() async throws -> [WeaponInfo] {
		try await send(WeaponInfoRequest())
	}
}

private struct WeaponInfoRequest: AssetDataRequest {
	let path = "/v1/weapons"
	
	typealias Response = [WeaponInfo]
}

public struct WeaponInfo: AssetItem, Codable, Identifiable {
	public var id: Weapon.ID
	public var displayName: String
	public var category: Category
	public var defaultSkinID: WeaponSkin.ID
	public var displayIcon: AssetImage
	public var killStreamIcon: AssetImage
	public var stats: WeaponStats?
	public var shopData: ShopData?
	// this also has info on skins but I don't care about those for now.
	public var skins: [WeaponSkin]
	
	private enum CodingKeys: String, CodingKey {
		case id = "uuid"
		case displayName
		case category
		case defaultSkinID = "defaultSkinUuid"
		case displayIcon
		case killStreamIcon
		case stats = "weaponStats"
		case shopData
		case skins
	}
	
	public struct Category: NamespacedID {
		public static let melee = Self("Melee")
		public static let sidearm = Self("Sidearm")
		public static let smg = Self("SMG")
		public static let shotgun = Self("Shotgun")
		public static let rifle = Self("Rifle")
		public static let heavy = Self("Heavy")
		public static let sniper = Self("Sniper")
		
		public static let namespace = "EEquippableCategory"
		public var rawValue: String
		
		public init(rawValue: String) {
			self.rawValue = rawValue
		}
		
		public var localizedTitle: String {
			switch self {
			case .sidearm:
				return String(localized: "Sidearms", comment: "Weapon Reference: category")
			case .smg:
				return String(localized: "SMGs", comment: "Weapon Reference: category")
			case .shotgun:
				return String(localized: "Shotguns", comment: "Weapon Reference: category")
			case .rifle:
				return String(localized: "Rifles", comment: "Weapon Reference: category")
			case .sniper:
				return String(localized: "Sniper Rifles", comment: "Weapon Reference: category")
			case .heavy:
				return String(localized: "Heavy", comment: "Weapon Reference: category")
			case .melee:
				return String(localized: "Melee", comment: "Weapon Reference: category")
			default:
				return rawValue
			}
		}
	}
	
	public struct ShopData: Codable {
		public var price: Int
		public var category: String
		public var canBeTrashed: Bool // this always seems to be true
		public var image: AssetImage
		
		private enum CodingKeys: String, CodingKey {
			case price = "cost"
			case category = "categoryText"
			case canBeTrashed
			case image = "newImage"
		}
	}
}

public struct WeaponSkin: AssetItem, Codable, Identifiable {
	public var id: Weapon.Skin.ID
	public var displayName: String
	public var themeID: Theme.ID
	public var contentTierID: ContentTier.ID?
	public var displayIcon: AssetImage?
	public var wallpaper: AssetImage?
	public var chromas: [Chroma]
	public var levels: [Level]
	
	private enum CodingKeys: String, CodingKey {
		case id = "uuid"
		case displayName
		case themeID = "themeUuid"
		case contentTierID = "contentTierUuid"
		case displayIcon
		case wallpaper
		case chromas
		case levels
	}
	
	public enum Theme {
		public typealias ID = ObjectID<Self, LowercaseUUID>
	}
	
	public struct Chroma: AssetItem, Codable, Identifiable {
		public var id: Weapon.Skin.Chroma.ID
		public var displayName: String
		public var displayIcon: AssetImage?
		public var fullRender: AssetImage
		public var swatch: AssetImage?
		public var streamedVideo: URL?
		
		private enum CodingKeys: String, CodingKey {
			case id = "uuid"
			case displayName
			case displayIcon
			case fullRender
			case swatch
			case streamedVideo
		}
	}
	
	public struct Level: AssetItem, Codable, Identifiable {
		public var id: Weapon.Skin.Level.ID
		public var displayName: String?
		public var levelItem: Item?
		public var displayIcon: AssetImage?
		public var streamedVideo: URL?
		
		private enum CodingKeys: String, CodingKey {
			case id = "uuid"
			case displayName
			case levelItem
			case displayIcon
			case streamedVideo
		}
		
		public struct Item: NamespacedID {
			public static let animation = Self("Animation")
			public static let attackerDefenderSwap = Self("AttackerDefenderSwap")
			public static let finisher = Self("Finisher")
			public static let fishAnimation = Self("FishAnimation")
			public static let heartbeatAndMapSensor = Self("HeartbeatAndMapSensor")
			public static let inspectAndKill = Self("InspectAndKill")
			public static let killBanner = Self("KillBanner")
			public static let killCounter = Self("KillCounter")
			public static let killEffect = Self("KillEffect")
			public static let randomizer = Self("Randomizer")
			public static let soundEffects = Self("SoundEffects")
			public static let topFrag = Self("TopFrag")
			public static let vfx = Self("VFX")
			public static let voiceover = Self("Voiceover")
			
			public static let namespace = "EEquippableSkinLevelItem"
			public var rawValue: String
			
			public init(rawValue: String) {
				self.rawValue = rawValue
			}
			
			private static let descriptionOverrides: [Self: Text] = [
				.animation: Text("Animation", tableName: "Skin Level Effects"),
				.attackerDefenderSwap: Text("Attacker/Defender Swap", tableName: "Skin Level Effects"),
				.finisher: Text("Finisher", tableName: "Skin Level Effects"),
				.fishAnimation: Text("Fish Animation", tableName: "Skin Level Effects"),
				.heartbeatAndMapSensor: Text("Heartbeat & Map Sensor", tableName: "Skin Level Effects"),
				.inspectAndKill: Text("Inspect & Kill Effects", tableName: "Skin Level Effects"),
				.killBanner: Text("Kill Banner", tableName: "Skin Level Effects"),
				.killCounter: Text("Kill Counter", tableName: "Skin Level Effects"),
				.killEffect: Text("Kill Effect", tableName: "Skin Level Effects"),
				.randomizer: Text("Randomizer", tableName: "Skin Level Effects"),
				.soundEffects: Text("Sound Effects", tableName: "Skin Level Effects"),
				.topFrag: Text("Champion's Aura", tableName: "Skin Level Effects"),
				.vfx: Text("VFX", tableName: "Skin Level Effects"),
				.voiceover: Text("Voiceover", tableName: "Skin Level Effects"),
			]
			
			@ViewBuilder
			public var description: some View {
				if let override = Self.descriptionOverrides[self] {
					override
				} else {
					Text(rawValue).foregroundStyle(.secondary)
				}
			}
		}
		
		public struct Path: Hashable, Codable {
			public var weapon: Weapon.ID
			public var skinIndex: Int
			public var levelIndex: Int
		}
	}
}

public extension WeaponSkin.Theme.ID {
	static let standard = Self("5a629df4-4765-0214-bd40-fbb96542941f")!
	static let random = Self("0d7a5bfb-4850-098e-1821-d989bbfd58a8")!
	
	var isFree: Bool {
		self == .standard || self == .random
	}
}

public extension AssetCollection {
	func resolveSkin(_ level: WeaponSkin.Level.ID) -> ResolvedLevel? {
		self[skinsByLevelID[level]]
	}
	
	func resolveBuddy(_ level: Weapon.Buddy.Level.ID) -> BuddyInfo? {
		buddiesByLevelID[level].flatMap { buddies[$0] }
	}
	
	subscript(path: WeaponSkin.Level.Path?) -> ResolvedLevel? {
		guard
			let path,
			let weapon = weapons[path.weapon]
		else { return nil }
		let skin = weapon.skins[path.skinIndex]
		let level = skin.levels[path.levelIndex]
		return .init(weapon: weapon, skin: skin, level: level, levelIndex: path.levelIndex)
	}
}

public struct ResolvedLevel: Identifiable {
	public var weapon: WeaponInfo
	public var skin: WeaponSkin
	public var level: WeaponSkin.Level
	public var levelIndex: Int
	
	public init(weapon: WeaponInfo, skin: WeaponSkin, level: WeaponSkin.Level, levelIndex: Int) {
		self.weapon = weapon
		self.skin = skin
		self.level = level
		self.levelIndex = levelIndex
	}
	
	public var id: WeaponSkin.Level.ID { level.id }
	
	public var displayIcon: AssetImage? {
		skin.chromas.first?.fullRender ?? level.displayIcon ?? skin.displayIcon
	}
	
	public var displayName: String {
		level.displayName ?? skin.displayName
	}
	
	public func chroma(_ id: WeaponSkin.Chroma.ID?) -> WeaponSkin.Chroma? {
		id.flatMap(skin.chromas.firstElement(withID:)) ?? skin.chromas.first
	}
}

public struct WeaponStats: Codable {
	public var fireRate: Double
	public var magazineSize: Int
	public var runSpeedMultiplier: Double
	public var equipTime: TimeInterval
	public var reloadTime: TimeInterval
	public var firstBulletAccuracy: Double
	public var shotgunPelletCount: Int
	public var wallPenetration: WallPenetration
	public var feature: Feature?
	/// automatic unless specified otherwise
	public var fireMode: FireMode?
	public var altFireMode: AltFireMode?
	public var damageRanges: [DamageRange]
	
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		
		try fireRate = container.decodeValue(forKey: .fireRate)
		try magazineSize = container.decodeValue(forKey: .magazineSize)
		try runSpeedMultiplier = container.decodeValue(forKey: .runSpeedMultiplier)
		try equipTime = container.decodeValue(forKey: .equipTime)
		try reloadTime = container.decodeValue(forKey: .reloadTime)
		try firstBulletAccuracy = container.decodeValue(forKey: .firstBulletAccuracy)
		try shotgunPelletCount = container.decodeValue(forKey: .shotgunPelletCount)
		try wallPenetration = container.decodeValue(forKey: .wallPenetration)
		try feature = container.decodeValueIfPresent(forKey: .feature)
		try fireMode = container.decodeValueIfPresent(forKey: .fireMode)
		try damageRanges = container.decodeValue(forKey: .damageRanges)
		
		// > i made it type safe!
		// > what did it cost?
		// > everything…
		if let altFireMode = try? container.decode(AltFireMode.self, forKey: .altFireMode) {
			self.altFireMode = altFireMode
		} else {
			let apiContainer = try decoder.container(keyedBy: APICodingKeys.self)
			let altFireType = try apiContainer.decodeIfPresent(AltFireType.self, forKey: .altFireType)
			
			switch altFireType {
			case nil:
				altFireMode = nil
			case .aimDownSights?:
				altFireMode = .aimDownSights(
					try apiContainer.decodeValue(forKey: .adsStats)
					??? DecodingError.dataCorruptedError(
						forKey: .adsStats, in: apiContainer,
						debugDescription: "Expected ADS stats based on alt fire type."
					)
				)
			case .shotgun?:
				altFireMode = .shotgun(
					try apiContainer.decodeValue(forKey: .altShotgunStats)
					??? DecodingError.dataCorruptedError(
						forKey: .altShotgunStats, in: apiContainer,
						debugDescription: "Expected alt shotgun stats based on alt fire type."
					)
				)
			case .airBurst?:
				altFireMode = .airBurst(
					try apiContainer.decodeValue(forKey: .airBurstStats)
					??? DecodingError.dataCorruptedError(
						forKey: .airBurstStats, in: apiContainer,
						debugDescription: "Expected air burst stats based on alt fire type."
					)
				)
			case let type?:
				throw DecodingError.dataCorruptedError(
					forKey: .altFireType, in: apiContainer,
					debugDescription: "Unknown alt fire type: \(type)"
				)
			}
		}
	}
	
	private enum CodingKeys: String, CodingKey {
		case fireRate
		case magazineSize
		case runSpeedMultiplier
		case equipTime = "equipTimeSeconds"
		case reloadTime = "reloadTimeSeconds"
		case firstBulletAccuracy
		case shotgunPelletCount
		case wallPenetration
		case feature
		case fireMode
		case altFireMode
		case damageRanges
	}
	
	private enum APICodingKeys: String, CodingKey {
		case altFireType
		case adsStats
		case altShotgunStats
		case airBurstStats
	}
	
	public struct WallPenetration: NamespacedID {
		public static let high = Self("High")
		public static let medium = Self("Medium")
		public static let low = Self("Low")
		
		public static let namespace = "EWallPenetrationDisplayType"
		public var rawValue: String
		public init(rawValue: String) { self.rawValue = rawValue }
	}
	
	public struct Feature: NamespacedID {
		/// Rate of fire increases over time (Ares, Odin).
		public static let rateOfFireIncrease = Self("ROFIncrease")
		public static let silenced = Self("Silenced")
		public static let dualZoom = Self("DualZoom")
		
		public static let namespace = "EWeaponStatsFeature"
		public var rawValue: String
		public init(rawValue: String) { self.rawValue = rawValue }
	}
	
	public struct FireMode: NamespacedID {
		public static let semiAutomatic = Self("SemiAutomatic")
		
		public static let namespace = "EWeaponFireModeDisplayType"
		public var rawValue: String
		public init(rawValue: String) { self.rawValue = rawValue }
	}
	
	public struct DamageRange: Codable {
		public var start, end: Int
		public var damageToHead: Double
		public var damageToBody: Double
		public var damageToLegs: Double
		
		private enum CodingKeys: String, CodingKey {
			case start = "rangeStartMeters"
			case end = "rangeEndMeters"
			case damageToHead = "headDamage"
			case damageToBody = "bodyDamage"
			case damageToLegs = "legDamage"
		}
	}
	
	private struct AltFireType: NamespacedID {
		static let aimDownSights = Self("ADS")
		static let airBurst = Self("AirBurst")
		static let shotgun = Self("Shotgun")
		
		static let namespace = "EWeaponAltFireDisplayType"
		var rawValue: String
	}
}

public enum AltFireMode: Codable {
	case aimDownSights(ADSStats)
	/// bullets burst into pellets in midair (Bucky)
	case airBurst(AirBurstStats)
	/// works like a shotgun (Classic right-click)
	case shotgun(ShotgunStats)
	
	public struct ADSStats: Codable {
		public var zoomMultiplier: Double
		public var fireRate: Double
		public var runSpeedMultiplier: Double
		/// number of bullets in a burst (Stinger, Bulldog)
		public var burstCount: Int
		public var firstBulletAccuracy: Double
	}
	
	public struct AirBurstStats: Codable {
		public var pelletCount: Int
		public var detonationDistance: Double
		
		private enum CodingKeys: String, CodingKey {
			case pelletCount = "shotgunPelletCount"
			case detonationDistance = "burstDistance"
		}
	}
	
	public struct ShotgunStats: Codable {
		public var pelletCount: Int
		public var rateOfFire: Double
		
		private enum CodingKeys: String, CodingKey {
			case pelletCount = "shotgunPelletCount"
			case rateOfFire = "burstRate"
		}
	}
}
