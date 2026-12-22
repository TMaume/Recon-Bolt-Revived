import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

// MARK: - Drafted Power-Up Slots & Variants

enum GauntletSlot: Int, CaseIterable, Hashable, Identifiable {
	case grenade = 0
	case ability1 = 1
	case ability2 = 2
	case ultimate = 3

	var id: Int { rawValue }

	var keyLabel: String {
		switch self {
		case .grenade: return "C"
		case .ability1: return "Q"
		case .ability2: return "E"
		case .ultimate: return "X"
		}
	}

	var slotTitle: String {
		switch self {
		case .grenade: return String(localized: "Grenade")
		case .ability1: return String(localized: "Ability 1")
		case .ability2: return String(localized: "Ability 2")
		case .ultimate: return String(localized: "Ultimate")
		}
	}

	var defaultSymbol: String {
		switch self {
		case .grenade: return "flame.fill"
		case .ability1: return "bolt.fill"
		case .ability2: return "sparkles"
		case .ultimate: return "crown.fill"
		}
	}

	var accentColor: Color {
		switch self {
		case .grenade: return Color(red: Double(0.98), green: Double(0.56), blue: Double(0.24))
		case .ability1: return Color(red: Double(0.24), green: Double(0.78), blue: Double(0.98))
		case .ability2: return Color(red: Double(0.36), green: Double(0.88), blue: Double(0.64))
		case .ultimate: return Color(red: Double(0.96), green: Double(0.76), blue: Double(0.28))
		}
	}
}

enum GauntletVariant: Hashable {
	case base
	case branch1
	case branch2
	case glitch
	case other(String)

	init(rawValue: String?) {
		guard let trimmed = rawValue?.trimmingCharacters(in: .whitespacesAndNewlines),
			  !trimmed.isEmpty else {
			self = .base
			return
		}
		switch trimmed.lowercased() {
		case "branch1", "branch_1", "b1":
			self = .branch1
		case "branch2", "branch_2", "b2":
			self = .branch2
		case "glitch", "glitched":
			self = .glitch
		case "base", "none", "default":
			self = .base
		default:
			self = .other(trimmed)
		}
	}

	var shortBadge: String? {
		switch self {
		case .base: return nil
		case .branch1: return "B1"
		case .branch2: return "B2"
		case .glitch: return "GL"
		case .other(let raw):
			let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
			return cleaned.isEmpty ? nil : String(cleaned.prefix(3)).uppercased()
		}
	}

	var displayName: String {
		switch self {
		case .base: return String(localized: "Base")
		case .branch1: return String(localized: "Branch 1")
		case .branch2: return String(localized: "Branch 2")
		case .glitch: return String(localized: "Glitched")
		case .other(let raw): return raw
		}
	}

	var tintColor: Color {
		switch self {
		case .base: return .secondary
		case .branch1: return Color(red: Double(0.22), green: Double(0.76), blue: Double(0.98))
		case .branch2: return Color(red: Double(0.98), green: Double(0.58), blue: Double(0.18))
		case .glitch: return Color(red: Double(0.86), green: Double(0.32), blue: Double(0.94))
		case .other: return Color(red: Double(0.42), green: Double(0.88), blue: Double(0.72))
		}
	}

	var priority: Int {
		switch self {
		case .base: return 0
		case .branch1: return 2
		case .branch2: return 2
		case .glitch: return 3
		case .other: return 1
		}
	}
}

// MARK: - Extensible Catalog (51 Official Pool Abilities + Deterministic Fallback for Unmapped GUIDs)

enum GauntletAbilityCatalog {
	struct CatalogAbility: Hashable {
		var key: String
		var displayName: String
		var agentID: Agent.ID
		var agentSlot: AgentInfo.Ability.Slot
		var draftSlot: GauntletSlot
		var branch1Name: String?
		var branch2Name: String?
		var glitchName: String?
	}

	struct Entry: Hashable {
		var id: String
		var slot: GauntletSlot
		var name: String
		var shortCode: String
		var symbolName: String
		var hasOfficialMetadata: Bool
		var catalogAbility: CatalogAbility? = nil
	}

	/// All 51 official Gauntlet (Ability Draft Arena) pool abilities from DT_AbilityDraft_Pool{C,Q,E,X} + VulcanAbilityStrings.
	static let poolAbilities: [String: CatalogAbility] = [
		"BrimstoneStimBeacon": CatalogAbility(key: "BrimstoneStimBeacon", displayName: "Stim Beacon", agentID: Agent.ID("9f0d8ba9-4140-b941-57d3-a7ad57c6b417")!, agentSlot: .grenade, draftSlot: .grenade, branch1Name: "Quick Hits", branch2Name: "The Good Stuff", glitchName: nil),
		"CypherTrapwire": CatalogAbility(key: "CypherTrapwire", displayName: "Trapwire", agentID: Agent.ID("117ed9e3-49f3-6512-3ccf-0cada7e3823b")!, agentSlot: .grenade, draftSlot: .grenade, branch1Name: "Broadband", branch2Name: "Data Network", glitchName: nil),
		"FadeProwler": CatalogAbility(key: "FadeProwler", displayName: "Prowler", agentID: Agent.ID("dade69b4-4f5a-8528-247b-219e5a1facd6")!, agentSlot: .grenade, draftSlot: .grenade, branch1Name: "Herding Cats", branch2Name: "Chonky Cat", glitchName: nil),
		"HushFlow": CatalogAbility(key: "HushFlow", displayName: "Flow", agentID: Agent.ID("ddd5a15c-4fbe-42fa-3789-11a55ca5ee04")!, agentSlot: .grenade, draftSlot: .grenade, branch1Name: "Prone to Flight", branch2Name: "Go the Distance", glitchName: nil),
		"IsoContingency": CatalogAbility(key: "IsoContingency", displayName: "CONTINGENCY", agentID: Agent.ID("0e38b510-41a8-5780-5e8f-568b2a4f2d6c")!, agentSlot: .grenade, draftSlot: .grenade, branch1Name: "Redundancy", branch2Name: "Panoramic", glitchName: "Wave Runner"),
		"JettCloudburst": CatalogAbility(key: "JettCloudburst", displayName: "Cloudburst", agentID: Agent.ID("add6443a-41bd-e414-f6ad-e58d267f4e95")!, agentSlot: .grenade, draftSlot: .grenade, branch1Name: "Cloudy Day", branch2Name: "Whiteout", glitchName: "CoveBurst"),
		"MiksMPulse": CatalogAbility(key: "MiksMPulse", displayName: "M-pulse", agentID: Agent.ID("7c8a4701-4de6-9355-b254-e09bc2a34b72")!, agentSlot: .grenade, draftSlot: .grenade, branch1Name: "Bonus Tracks", branch2Name: "Extended Cut", glitchName: "Bass Goes Boom"),
		"OmenShroudedStep": CatalogAbility(key: "OmenShroudedStep", displayName: "Shrouded Step", agentID: Agent.ID("8e253930-4c05-31dd-1b6c-968525494517")!, agentSlot: .grenade, draftSlot: .grenade, branch1Name: "Shrouded Trot", branch2Name: "Shrouded Leap", glitchName: nil),
		"PhoenixBlaze": CatalogAbility(key: "PhoenixBlaze", displayName: "Blaze", agentID: Agent.ID("eb93336a-449b-9c1b-0a54-a891f7921d69")!, agentSlot: .grenade, draftSlot: .grenade, branch1Name: "Quickburn", branch2Name: "Far Flame", glitchName: "BE WATER"),
		"RazeBoombot": CatalogAbility(key: "RazeBoombot", displayName: "Boom Bot", agentID: Agent.ID("f94c3b30-42be-e959-889c-5aa313dba261")!, agentSlot: .grenade, draftSlot: .grenade, branch1Name: "Assembly Line", branch2Name: "Overclocked", glitchName: "C4 Bot"),
		"SageBarrierOrb": CatalogAbility(key: "SageBarrierOrb", displayName: "Barrier Orb", agentID: Agent.ID("569fdd95-4d10-43ab-ca70-79becc718b46")!, agentSlot: .grenade, draftSlot: .grenade, branch1Name: "Shorter But More", branch2Name: "Mountain Builder", glitchName: "Beanstalk"),
		"YoruFakeout": CatalogAbility(key: "YoruFakeout", displayName: "FAKEOUT", agentID: Agent.ID("7f94d92c-4234-0a36-9646-3a87eb8b5c89")!, agentSlot: .grenade, draftSlot: .grenade, branch1Name: "Reprint", branch2Name: "Splitter", glitchName: "It's Alive!"),
		"ChamberHeadhunter": CatalogAbility(key: "ChamberHeadhunter", displayName: "Headhunter", agentID: Agent.ID("22697a3d-45bf-8dd7-4fec-84a9e28c69d7")!, agentSlot: .ability1, draftSlot: .ability1, branch1Name: "Bulk Order", branch2Name: "Subscribe and Save", glitchName: "They Are So Dead"),
		"CypherCyberCage": CatalogAbility(key: "CypherCyberCage", displayName: "Cyber Cage", agentID: Agent.ID("117ed9e3-49f3-6512-3ccf-0cada7e3823b")!, agentSlot: .ability1, draftSlot: .ability1, branch1Name: "Black Market Stock", branch2Name: "Ultrawide Conceal", glitchName: "Give me a Corpse"),
		"GekkoWingman": CatalogAbility(key: "GekkoWingman", displayName: "Wingman", agentID: Agent.ID("e370fa57-4757-3604-3648-499e1f642d3f")!, agentSlot: .ability1, draftSlot: .ability1, branch1Name: "Ride or Die", branch2Name: "Zoomies", glitchName: "All Grown Up"),
		"JettUpdraft": CatalogAbility(key: "JettUpdraft", displayName: "Updraft", agentID: Agent.ID("add6443a-41bd-e414-f6ad-e58d267f4e95")!, agentSlot: .ability1, draftSlot: .ability1, branch1Name: "Touch The Sky", branch2Name: "Trampoline", glitchName: nil),
		"KAYOFlashDrive": CatalogAbility(key: "KAYOFlashDrive", displayName: "FLASH/drive", agentID: Agent.ID("601dbbe7-43ce-be57-2a40-4abd24953621")!, agentSlot: .ability1, draftSlot: .ability1, branch1Name: "Spare Drives", branch2Name: "Underhanded", glitchName: "Recon Drive"),
		"RazeBlastPack": CatalogAbility(key: "RazeBlastPack", displayName: "Blast Pack", agentID: Agent.ID("f94c3b30-42be-e959-889c-5aa313dba261")!, agentSlot: .ability1, draftSlot: .ability1, branch1Name: "Full Send Satchel", branch2Name: "Packs a Punch", glitchName: "Surprise Pack"),
		"SageSlowOrb": CatalogAbility(key: "SageSlowOrb", displayName: "Slow Orb", agentID: Agent.ID("569fdd95-4d10-43ab-ca70-79becc718b46")!, agentSlot: .ability1, draftSlot: .ability1, branch1Name: "Blanket of Slow", branch2Name: "Orbs Galore", glitchName: nil),
		"SkyeTrailblazer": CatalogAbility(key: "SkyeTrailblazer", displayName: "Trailblazer", agentID: Agent.ID("6f2a04ca-43e0-be17-7f36-b3908627744d")!, agentSlot: .ability1, draftSlot: .ability1, branch1Name: "Sharp Teeth", branch2Name: "Fast Feet", glitchName: "Give a Dog a Gun"),
		"SovaShockBolt": CatalogAbility(key: "SovaShockBolt", displayName: "Shock Bolt", agentID: Agent.ID("320b2a48-4d9b-a075-30f1-1f93a9b638fa")!, agentSlot: .ability1, draftSlot: .ability1, branch1Name: "Arrows Aplenty", branch2Name: "Bolt Revolt", glitchName: "Slow and Steady"),
		"TejoSpecialDelivery": CatalogAbility(key: "TejoSpecialDelivery", displayName: "Special Delivery", agentID: Agent.ID("b444168c-4e35-8076-db47-ef9bf368f384")!, agentSlot: .ability1, draftSlot: .ability1, branch1Name: "Spam Mail", branch2Name: "Handle With Care", glitchName: "Drone in a Box"),
		"WaylayLightspeed": CatalogAbility(key: "WaylayLightspeed", displayName: "Lightspeed", agentID: Agent.ID("df1cb487-4902-002e-5c17-d28e83e78588")!, agentSlot: .ability1, draftSlot: .ability1, branch1Name: "Frequency", branch2Name: "Extra Spark", glitchName: nil),
		"ChamberRendezvous": CatalogAbility(key: "ChamberRendezvous", displayName: "Rendezvous", agentID: Agent.ID("22697a3d-45bf-8dd7-4fec-84a9e28c69d7")!, agentSlot: .ability2, draftSlot: .ability2, branch1Name: "Frequent Flyer", branch2Name: "Transatlantic", glitchName: nil),
		"CypherCam": CatalogAbility(key: "CypherCam", displayName: "Spycam", agentID: Agent.ID("117ed9e3-49f3-6512-3ccf-0cada7e3823b")!, agentSlot: .ability2, draftSlot: .ability2, branch1Name: "Dart Maniac", branch2Name: "Always Watching", glitchName: "Extreme Supervision"),
		"DeadlockGravNet": CatalogAbility(key: "DeadlockGravNet", displayName: "GravNet", agentID: Agent.ID("cc8b64c8-4b25-4ff9-6e7f-37b4da43d235")!, agentSlot: .ability2, draftSlot: .ability2, branch1Name: "Pocket Full of Nets", branch2Name: "You Live Here Now", glitchName: nil),
		"FadeHaunt": CatalogAbility(key: "FadeHaunt", displayName: "Haunt", agentID: Agent.ID("dade69b4-4f5a-8528-247b-219e5a1facd6")!, agentSlot: .ability2, draftSlot: .ability2, branch1Name: "Haunt All Night", branch2Name: "Haunt All Day", glitchName: "Eye for an Eye"),
		"GekkoDizzy": CatalogAbility(key: "GekkoDizzy", displayName: "Dizzy", agentID: Agent.ID("e370fa57-4757-3604-3648-499e1f642d3f")!, agentSlot: .ability2, draftSlot: .ability2, branch1Name: "From Downtown", branch2Name: "Pickup Game", glitchName: "Goop Tether"),
		"HushDisplacement": CatalogAbility(key: "HushDisplacement", displayName: "Displacement", agentID: Agent.ID("ddd5a15c-4fbe-42fa-3789-11a55ca5ee04")!, agentSlot: .ability2, draftSlot: .ability2, branch1Name: "Tug of War", branch2Name: "Habit Forming", glitchName: nil),
		"JettTailwind": CatalogAbility(key: "JettTailwind", displayName: "Tailwind", agentID: Agent.ID("add6443a-41bd-e414-f6ad-e58d267f4e95")!, agentSlot: .ability2, draftSlot: .ability2, branch1Name: "Off The Block", branch2Name: "100 Meter Dash", glitchName: "Vampire Envy"),
		"KilljoyTurret": CatalogAbility(key: "KilljoyTurret", displayName: "TURRET", agentID: Agent.ID("1e58de9c-4950-5125-93e9-a0aee9f98746")!, agentSlot: .ability2, draftSlot: .ability2, branch1Name: "Mecha Legion", branch2Name: "Turret go BRRR", glitchName: nil),
		"RazePaintShells": CatalogAbility(key: "RazePaintShells", displayName: "Paint Shells", agentID: Agent.ID("f94c3b30-42be-e959-889c-5aa313dba261")!, agentSlot: .ability2, draftSlot: .ability2, branch1Name: "Paint Cache", branch2Name: "Make It Rain", glitchName: nil),
		"SageHealOrb": CatalogAbility(key: "SageHealOrb", displayName: "Healing Orb", agentID: Agent.ID("569fdd95-4d10-43ab-ca70-79becc718b46")!, agentSlot: .ability2, draftSlot: .ability2, branch1Name: "Spare Bandages", branch2Name: "Intensive Care", glitchName: "Emphasis on Shield"),
		"SovaReconBolt": CatalogAbility(key: "SovaReconBolt", displayName: "Recon Bolt", agentID: Agent.ID("320b2a48-4d9b-a075-30f1-1f93a9b638fa")!, agentSlot: .ability2, draftSlot: .ability2, branch1Name: "Nosy Neighbor", branch2Name: "Sir Pulse Alot", glitchName: nil),
		"TejoGuidedSalvos": CatalogAbility(key: "TejoGuidedSalvos", displayName: "Guided Salvo", agentID: Agent.ID("b444168c-4e35-8076-db47-ef9bf368f384")!, agentSlot: .ability2, draftSlot: .ability2, branch1Name: "Firecrackers", branch2Name: "Scorched Earth", glitchName: "Group Huddle"),
		"VetoInterceptor": CatalogAbility(key: "VetoInterceptor", displayName: "Interceptor", agentID: Agent.ID("92eeef5d-43b5-1d4a-8d03-b3927a09034b")!, agentSlot: .ability2, draftSlot: .ability2, branch1Name: "Cannon Fodder", branch2Name: "Long-term Assignment", glitchName: nil),
		"WaylayRefract": CatalogAbility(key: "WaylayRefract", displayName: "Refract", agentID: Agent.ID("df1cb487-4902-002e-5c17-d28e83e78588")!, agentSlot: .ability2, draftSlot: .ability2, branch1Name: "HODL", branch2Name: "Déjà vu", glitchName: nil),
		"SovaUltimate": CatalogAbility(key: "SovaUltimate", displayName: "Hunter's Fury", agentID: Agent.ID("320b2a48-4d9b-a075-30f1-1f93a9b638fa")!, agentSlot: .ultimate, draftSlot: .ultimate, branch1Name: nil, branch2Name: nil, glitchName: nil),
		"RazeUltimate": CatalogAbility(key: "RazeUltimate", displayName: "Showstopper", agentID: Agent.ID("f94c3b30-42be-e959-889c-5aa313dba261")!, agentSlot: .ultimate, draftSlot: .ultimate, branch1Name: nil, branch2Name: nil, glitchName: nil),
		"SkyeUltimate": CatalogAbility(key: "SkyeUltimate", displayName: "Seekers", agentID: Agent.ID("6f2a04ca-43e0-be17-7f36-b3908627744d")!, agentSlot: .ultimate, draftSlot: .ultimate, branch1Name: nil, branch2Name: nil, glitchName: nil),
		"JettUltimate": CatalogAbility(key: "JettUltimate", displayName: "Blade Storm", agentID: Agent.ID("add6443a-41bd-e414-f6ad-e58d267f4e95")!, agentSlot: .ultimate, draftSlot: .ultimate, branch1Name: nil, branch2Name: nil, glitchName: nil),
		"DeadlockUlt": CatalogAbility(key: "DeadlockUlt", displayName: "Annihilation", agentID: Agent.ID("cc8b64c8-4b25-4ff9-6e7f-37b4da43d235")!, agentSlot: .ultimate, draftSlot: .ultimate, branch1Name: nil, branch2Name: nil, glitchName: nil),
		"FadeUlt": CatalogAbility(key: "FadeUlt", displayName: "Nightfall", agentID: Agent.ID("dade69b4-4f5a-8528-247b-219e5a1facd6")!, agentSlot: .ultimate, draftSlot: .ultimate, branch1Name: nil, branch2Name: nil, glitchName: nil),
		"BrimstoneUlt": CatalogAbility(key: "BrimstoneUlt", displayName: "Orbital Strike", agentID: Agent.ID("9f0d8ba9-4140-b941-57d3-a7ad57c6b417")!, agentSlot: .ultimate, draftSlot: .ultimate, branch1Name: nil, branch2Name: nil, glitchName: nil),
		"TejoUlt": CatalogAbility(key: "TejoUlt", displayName: "Armageddon", agentID: Agent.ID("b444168c-4e35-8076-db47-ef9bf368f384")!, agentSlot: .ultimate, draftSlot: .ultimate, branch1Name: nil, branch2Name: nil, glitchName: nil),
		"SageUlt": CatalogAbility(key: "SageUlt", displayName: "Resurrection", agentID: Agent.ID("569fdd95-4d10-43ab-ca70-79becc718b46")!, agentSlot: .ultimate, draftSlot: .ultimate, branch1Name: nil, branch2Name: nil, glitchName: nil),
		"GekkoUlt": CatalogAbility(key: "GekkoUlt", displayName: "Thrash", agentID: Agent.ID("e370fa57-4757-3604-3648-499e1f642d3f")!, agentSlot: .ultimate, draftSlot: .ultimate, branch1Name: nil, branch2Name: nil, glitchName: nil),
		"PhoenixUlt": CatalogAbility(key: "PhoenixUlt", displayName: "Run it Back", agentID: Agent.ID("eb93336a-449b-9c1b-0a54-a891f7921d69")!, agentSlot: .ultimate, draftSlot: .ultimate, branch1Name: nil, branch2Name: nil, glitchName: nil),
		"WaylayUlt": CatalogAbility(key: "WaylayUlt", displayName: "Convergent Paths", agentID: Agent.ID("df1cb487-4902-002e-5c17-d28e83e78588")!, agentSlot: .ultimate, draftSlot: .ultimate, branch1Name: nil, branch2Name: nil, glitchName: nil),
		"VyseUlt": CatalogAbility(key: "VyseUlt", displayName: "Steel Garden", agentID: Agent.ID("efba5359-4016-a1e5-7626-b1ae76895940")!, agentSlot: .ultimate, draftSlot: .ultimate, branch1Name: nil, branch2Name: nil, glitchName: nil),
		"HushUlt": CatalogAbility(key: "HushUlt", displayName: "Suspension", agentID: Agent.ID("ddd5a15c-4fbe-42fa-3789-11a55ca5ee04")!, agentSlot: .ultimate, draftSlot: .ultimate, branch1Name: nil, branch2Name: nil, glitchName: nil),
	]

	/// Uppercased tempDAI GUID -> key in `poolAbilities` (extracted from ShooterGame/Content/Characters/*/AbilityPrimaryAsset_*).
	static let knownUUIDToKey: [String: String] = [
		"E95D76E8-481B-3A52-A934-689145A21197": "BrimstoneStimBeacon",
		"90DC6574-443A-8B06-76E9-47966F361C1C": "BrimstoneUlt",
		"479E782B-4A06-F5C6-DA43-6F9D4CAADCE8": "ChamberHeadhunter",
		"BCA8AE63-4BB4-0321-43E5-2AA68C6D9C57": "ChamberRendezvous",
		"6C9B8513-4F0E-4B04-A3AB-178DE3DD0D06": "CypherCam",
		"711DD585-4442-70FD-A474-D9B311EA917D": "CypherCyberCage",
		"3BB13F92-4626-E9B5-7D76-D18B9B4F9283": "CypherTrapwire",
		"1606B1F0-4764-4168-1907-63855BC229C0": "DeadlockGravNet",
		"74EF42BD-4484-AF86-61A3-15A73C2AFF29": "DeadlockUlt",
		"4CCD5F02-4755-AD7A-B329-87AE9B3AF18A": "FadeHaunt",
		"976A7CEA-4F3D-0FCF-BDA0-948C14D685F4": "FadeProwler",
		"5C8F70F0-474E-C9B1-F95A-18A81D2D6547": "FadeUlt",
		"F681FA7F-4B67-936F-5312-B8AA6481A268": "GekkoDizzy",
		"6DC91475-422C-A828-F338-AC96A5A60FD9": "GekkoUlt",
		"5B213D67-45E7-FF26-FBEE-E2BDF598E2B4": "GekkoWingman",
		"67EED499-49C2-C3EE-A0FE-6F8C25B95752": "HushDisplacement",
		"2F1653F8-4872-C794-E9F7-F1AC10B3F084": "HushFlow",
		"3D513F6C-44DD-9BF4-CAAB-C3A203B23B99": "HushUlt",
		"EB155019-4B0E-F857-BD00-CFAEBABDFB5C": "IsoContingency",
		"455531F4-4B49-E0D6-CD08-A6AB6FFB04EB": "JettCloudburst",
		"E896009E-4F10-6FD0-59CF-8AA2B407DAC4": "JettTailwind",
		"E398DA05-42E2-9D4A-C9F0-AABEC7E61125": "JettUltimate",
		"5AB94F45-4BB3-60B0-5F5C-0BB68CEFB7EC": "JettUpdraft",
		"52A1CE65-46D4-6BF7-F6AB-39B87B0BF548": "KAYOFlashDrive",
		"EADBE39A-4A89-FAC7-B2B6-C6A18B40F920": "KilljoyTurret",
		"53E7EC94-4E9B-A5C7-C44E-8EB4081CE9AA": "MiksMPulse",
		"6BBB3389-416F-582D-368E-B580788889A8": "OmenShroudedStep",
		"5678BC5E-49DF-A6B4-9543-88AA98E4F60F": "PhoenixBlaze",
		"33F35660-4DB6-CB36-2A94-E2B7722E105B": "PhoenixUlt",
		"0EDA4401-48F2-3683-62F0-3C8DB5047A0C": "RazeBlastPack",
		"33B4B502-430B-43AB-6B84-6B86ED503471": "RazeBoombot",
		"21ADFAB8-408E-7F44-D0D1-3EA62090FFE2": "RazePaintShells",
		"C5B5A6AE-40AF-CFA3-943E-AD9DC9CB0BFB": "RazeUltimate",
		"3E6F8611-421D-841C-118F-BDBA35774046": "SageBarrierOrb",
		"F530A91B-4CF5-8D7F-5EF4-DBB65445FE14": "SageHealOrb",
		"BF8E34E0-4CC7-ED4E-D0C0-79A8ECC8122E": "SageSlowOrb",
		"AC87FC96-422E-FB2F-523A-EAAF73EF4316": "SageUlt",
		"42EBE54D-4B75-3800-ED45-86A18A4A0EF5": "SkyeTrailblazer",
		"105CE30B-49ED-EEDB-6C67-ECA765806166": "SkyeUltimate",
		"5FEE7819-40AD-A96D-3B10-AF9B25FF00EC": "SovaReconBolt",
		"2D93E45E-493C-8378-C501-F9BBA9A48DD7": "SovaShockBolt",
		"D95292CA-4AA9-2C15-4B40-B2BCF3761F77": "SovaUltimate",
		"6FE4472C-4A9B-41A7-5A5B-918C10A09E8C": "TejoGuidedSalvos",
		"5367E6E1-4793-2BA4-3B67-4F882DDF16F0": "TejoSpecialDelivery",
		"FC9C559D-4659-1913-12A2-E9B87E3E9BE8": "TejoUlt",
		"E36C21FA-4A68-A0C3-0BBC-C88C3EB8C96B": "VetoInterceptor",
		"52A2FBC0-4578-32BD-F827-06A580316DE1": "VyseUlt",
		"BF6F0204-4829-59BE-854D-D9ACE3D882D1": "WaylayLightspeed",
		"8E431419-4AB0-024B-8462-A68E915CBB09": "WaylayRefract",
		"8CC73927-4019-D45B-DCED-84A883AE47FE": "WaylayUlt",
		"E499F281-48EA-A44F-67F3-79846A6275CD": "YoruFakeout",
	]

	/// Optional map for pre-built entries; keyed by uppercased UUID.
	private static let knownEntries: [String: Entry] = [:]

	private static let grenadeSymbols: [String] = [
		"flame.fill",
		"burst.fill",
		"smoke.fill",
		"scope",
		"sun.max.fill",
		"wind",
		"snowflake",
		"tornado",
		"drop.triangle.fill",
	]

	private static let ability1Symbols: [String] = [
		"bolt.fill",
		"arrow.up.forward.circle.fill",
		"shield.lefthalf.filled",
		"waveform.path",
		"eye.fill",
		"bolt.horizontal.fill",
		"arrow.triangle.2.circlepath",
		"hare.fill",
		"wand.and.stars",
	]

	private static let ability2Symbols: [String] = [
		"sparkles",
		"cross.case.fill",
		"rays",
		"waveform",
		"cube.transparent.fill",
		"circle.hexagongrid.fill",
		"bolt.shield.fill",
		"drop.fill",
		"triangle.fill",
	]

	private static let ultimateSymbols: [String] = [
		"crown.fill",
		"star.circle.fill",
		"bolt.circle.fill",
		"hurricane",
		"flame.circle.fill",
		"shield.checkered",
		"exclamationmark.octagon.fill",
	]

	static func entry(for rawID: String?, slot: GauntletSlot) -> Entry? {
		guard let trimmed = rawID?.trimmingCharacters(in: .whitespacesAndNewlines),
			  !trimmed.isEmpty,
			  trimmed.caseInsensitiveCompare("None") != .orderedSame else {
			return nil
		}

		let upper = trimmed.uppercased()
		if let known = knownEntries[upper] {
			return known
		}
		if let key = knownUUIDToKey[upper], let ability = poolAbilities[key] {
			return Entry(
				id: upper,
				slot: ability.draftSlot,
				name: ability.displayName,
				shortCode: String(ability.displayName.prefix(4)).uppercased(),
				symbolName: ability.draftSlot.defaultSymbol,
				hasOfficialMetadata: true,
				catalogAbility: ability
			)
		}

		let symbols: [String]
		switch slot {
		case .grenade: symbols = grenadeSymbols
		case .ability1: symbols = ability1Symbols
		case .ability2: symbols = ability2Symbols
		case .ultimate: symbols = ultimateSymbols
		}

		let idx = Int(stableHash(upper) % UInt64(symbols.count))
		let hexChars = upper.filter { $0.isHexDigit }
		let shortCode = hexChars.isEmpty ? String(upper.prefix(4)) : String(hexChars.prefix(4))

		return Entry(
			id: upper,
			slot: slot,
			name: "\(slot.slotTitle) #\(shortCode)",
			shortCode: "#\(shortCode)",
			symbolName: symbols[idx],
			hasOfficialMetadata: false
		)
	}

	private static func stableHash(_ string: String) -> UInt64 {
		var hash: UInt64 = 14_695_981_039_346_656_037
		for byte in string.utf8 {
			hash ^= UInt64(byte)
			hash &*= 1_099_511_628_211
		}
		return hash
	}
}

// MARK: - Build Models

struct GauntletDraftedLevelStep: Hashable, Identifiable {
	var level: Int
	var variant: GauntletVariant
	var casts: Int

	var id: String { "\(level)-\(variant.displayName)" }
}

struct GauntletDraftedSlot: Hashable, Identifiable {
	var slot: GauntletSlot
	var abilityID: String?
	var catalogEntry: GauntletAbilityCatalog.Entry?
	var currentLevel: Int
	var primaryVariant: GauntletVariant
	var totalCasts: Int
	var steps: [GauntletDraftedLevelStep]

	var id: GauntletSlot { slot }

	var isEmpty: Bool {
		catalogEntry == nil && currentLevel == 0 && totalCasts == 0
	}

	var displayTitle: String {
		catalogEntry?.name ?? String(localized: "Empty \(slot.slotTitle)")
	}

	func variantDisplayName(for variant: GauntletVariant) -> String {
		if let ability = catalogEntry?.catalogAbility {
			switch variant {
			case .branch1: return ability.branch1Name ?? variant.displayName
			case .branch2: return ability.branch2Name ?? variant.displayName
			case .glitch: return ability.glitchName ?? variant.displayName
			case .base, .other: return variant.displayName
			}
		}
		return variant.displayName
	}
}

struct GauntletPlayerBuild: Hashable {
	var playerID: Player.ID
	var slots: [GauntletDraftedSlot]
	var totalCasts: Int
	var maxSlotLevel: Int
	var glitchedCount: Int
	var branch1Count: Int
	var branch2Count: Int

	func slot(_ target: GauntletSlot) -> GauntletDraftedSlot? {
		slots.first { $0.slot == target }
	}
}

// MARK: - Round & Arena Reconstruction Models

struct GauntletKillEvent: Hashable, Identifiable {
	var id: String
	var roundNumber: Int
	var roundTimeMillis: Int
	var killer: Player.ID
	var killerTeamID: Team.ID
	var victim: Player.ID
	var victimTeamID: Team.ID
	var assistants: [Player.ID]
	var damageType: Kill.Damage.DamageType
	var damageSource: String
	var weaponID: Weapon.ID?
	var isAbilityKill: Bool
	var isFirstBlood: Bool
}

struct GauntletRoundPlayerSnapshot: Hashable, Identifiable {
	var id: Player.ID { playerID }
	var playerID: Player.ID
	var teamID: Team.ID
	var kills: Int
	var deaths: Int
	var assists: Int
	var damageDealt: Int
	var damageTaken: Int
	var combatScore: Int
	var headshots: Int
	var shotsHit: Int
	var weaponID: Weapon.ID?
	var armorID: Armor.ID?
	var loadoutValue: Int
	var creditsSpent: Int
	var isFirstBlood: Bool
	var abilityKills: Int
	var wasAFK: Bool

	var headshotPercentage: Int? {
		guard shotsHit > 0 else { return nil }
		return Int((Double(headshots) / Double(shotsHit) * Double(100)).rounded())
	}
}

struct GauntletArenaMatchup: Hashable, Identifiable {
	var id: String
	var roundNumber: Int
	var teamIDs: [Team.ID]
	var winningTeamID: Team.ID?
	var killsByTeam: [Team.ID: Int]
	var deathsByTeam: [Team.ID: Int]
	var damageByTeam: [Team.ID: Int]
	var combatScoreByTeam: [Team.ID: Int]
	var eliminatedTeams: Set<Team.ID>
	var playerStats: [Player.ID: GauntletRoundPlayerSnapshot]
	var killEvents: [GauntletKillEvent]
}

struct GauntletRoundHPState: Hashable {
	var before: Int
	var after: Int
	var delta: Int
	var wonArena: Bool

	var formattedTransition: String {
		if delta < 0 {
			return "\(before) → \(after)"
		}
		return "\(after)"
	}
}

struct GauntletRoundSummary: Hashable, Identifiable {
	var id: Int { roundNumber }
	var roundNumber: Int
	var ceremony: String
	var outcome: RoundResult.Outcome
	var firstBloodPlayer: Player.ID?
	var arenas: [GauntletArenaMatchup]
	var inactiveTeamIDs: [Team.ID]
	private var arenaByTeamID: [Team.ID: Int]
	var hpTransitions: [Team.ID: GauntletRoundHPState]
	var totalKills: Int
	var abilityKillCount: Int

	init(
		roundNumber: Int,
		ceremony: String,
		outcome: RoundResult.Outcome,
		firstBloodPlayer: Player.ID?,
		arenas: [GauntletArenaMatchup],
		inactiveTeamIDs: [Team.ID],
		arenaByTeamID: [Team.ID: Int],
		hpTransitions: [Team.ID: GauntletRoundHPState] = [:],
		totalKills: Int,
		abilityKillCount: Int
	) {
		self.roundNumber = roundNumber
		self.ceremony = ceremony
		self.outcome = outcome
		self.firstBloodPlayer = firstBloodPlayer
		self.arenas = arenas
		self.inactiveTeamIDs = inactiveTeamIDs
		self.arenaByTeamID = arenaByTeamID
		self.hpTransitions = hpTransitions
		self.totalKills = totalKills
		self.abilityKillCount = abilityKillCount
	}

	func hpState(for teamID: Team.ID) -> GauntletRoundHPState? {
		hpTransitions[teamID]
	}

	func arena(for teamID: Team.ID) -> GauntletArenaMatchup? {
		guard let index = arenaByTeamID[teamID], arenas.indices.contains(index) else {
			return nil
		}
		return arenas[index]
	}
}

struct GauntletTeamSummary: Hashable, Identifiable {
	var id: Team.ID { teamID }
	var teamID: Team.ID
	var placement: Int
	var won: Bool
	var roundsWon: Int
	var roundsPlayed: Int
	var activeRoundsCount: Int
	var lastActiveRoundNumber: Int?
	var startingHealth: Int?
	var endingHealth: Int?
	var mvpPlayerID: Player.ID?
	var playerIDs: [Player.ID]
	var totalKills: Int
	var totalDeaths: Int
	var totalAssists: Int
	var totalDamageDealt: Int

	var hasSurvivingHP: Bool {
		(endingHealth ?? 0) > 0
	}
}

// MARK: - Top-Level Gauntlet Analytics

struct GauntletMatchAnalytics {
	let isGauntlet: Bool
	let playerBuilds: [Player.ID: GauntletPlayerBuild]
	let teamSummaries: [Team.ID: GauntletTeamSummary]
	let orderedTeamSummaries: [GauntletTeamSummary]
	let rounds: [GauntletRoundSummary]
	let maxHP: Int
	let firstPlaceTeamID: Team.ID?

	static func isGauntletMatch(_ details: MatchDetails) -> Bool {
		if details.matchInfo.queueID == .gauntlet || details.matchInfo.modeID == .gauntlet || details.matchInfo.mapID == .gauntlet {
			return true
		}
		let queueRaw = details.matchInfo.queueID?.rawValue.lowercased() ?? ""
		let modeRaw = details.matchInfo.modeID.rawValue.lowercased()
		if queueRaw.contains("abilitydraft") || modeRaw.contains("abilitydraft") {
			return true
		}
		if details.teams.count > 2,
		   details.players.contains(where: { $0.stats?.abilityCasts?.hasDraftedAbilities == true }) {
			return true
		}
		return false
	}

	init?(details: MatchDetails) {
		guard Self.isGauntletMatch(details) else { return nil }
		self.isGauntlet = true

		let playersByID = Dictionary(uniqueKeysWithValues: details.players.map { ($0.id, $0) })
		let playersByTeam = Dictionary(grouping: details.players, by: \.teamID)

		// 1. Drafted builds per player
		var builds: [Player.ID: GauntletPlayerBuild] = [:]
		builds.reserveCapacity(details.players.count)
		for player in details.players {
			let build = Self.buildPlayerBuild(for: player)
			builds[player.id] = build
		}
		self.playerBuilds = builds

		// 2. Round-by-round 2v2 arena reconstruction
		let sortedRounds = details.roundResults.sorted { $0.number < $1.number }
		let teamOrder = details.rankedTeams().map(\.id)
		let teamRankIndex = Dictionary(uniqueKeysWithValues: teamOrder.enumerated().map { ($0.element, $0.offset) })

		var builtRounds: [GauntletRoundSummary] = []
		builtRounds.reserveCapacity(sortedRounds.count)

		var activeRoundCountsByTeam: [Team.ID: Int] = [:]
		var lastActiveRoundByTeam: [Team.ID: Int] = [:]
		var killsByTeamTotal: [Team.ID: Int] = [:]
		var deathsByTeamTotal: [Team.ID: Int] = [:]
		var assistsByTeamTotal: [Team.ID: Int] = [:]
		var damageByTeamTotal: [Team.ID: Int] = [:]

		for player in details.players {
			killsByTeamTotal[player.teamID, default: 0] += player.stats?.kills ?? 0
			deathsByTeamTotal[player.teamID, default: 0] += player.stats?.deaths ?? 0
			assistsByTeamTotal[player.teamID, default: 0] += player.stats?.assists ?? 0
		}

		var runningHP: [Team.ID: Int] = [:]
		for team in details.teams {
			runningHP[team.id] = team.health?.starting ?? 100
		}

		for round in sortedRounds {
			var summary = Self.buildRoundSummary(
				round: round,
				playersByID: playersByID,
				playersByTeam: playersByTeam,
				orderedTeamIDs: teamOrder,
				teamRankIndex: teamRankIndex
			)
			let lossAmount = Self.stageHPLoss(forRoundNumber: summary.roundNumber)
			var transitions: [Team.ID: GauntletRoundHPState] = [:]

			for arena in summary.arenas {
				for teamID in arena.teamIDs {
					activeRoundCountsByTeam[teamID, default: 0] += 1
					lastActiveRoundByTeam[teamID] = summary.roundNumber

					let before = runningHP[teamID] ?? 100
					let wonArena = arena.winningTeamID == teamID
					let loss = wonArena ? 0 : lossAmount
					let after = max(0, before - loss)
					runningHP[teamID] = after
					transitions[teamID] = GauntletRoundHPState(
						before: before,
						after: after,
						delta: after - before,
						wonArena: wonArena
					)
				}
				for (teamID, dmg) in arena.damageByTeam {
					damageByTeamTotal[teamID, default: 0] += dmg
				}
			}

			summary.hpTransitions = transitions
			builtRounds.append(summary)
		}

		// Fallback damage totals from season/match player damageDealtByRound if roundStats lacked any
		for player in details.players where damageByTeamTotal[player.teamID] == nil {
			let dmg = (player.damageDealtByRound ?? []).reduce(0) { $0 + $1.damage }
			damageByTeamTotal[player.teamID, default: 0] += dmg
		}

		self.rounds = builtRounds

		// 3. Team summaries & standings
		let rankedTeams = details.rankedTeams()
		var teamMap: [Team.ID: GauntletTeamSummary] = [:]
		var orderedSummaries: [GauntletTeamSummary] = []
		var detectedMaxHP = 100

		for (index, team) in rankedTeams.enumerated() {
			if let starting = team.health?.starting, starting > detectedMaxHP {
				detectedMaxHP = starting
			}

			let teamPlayers = (playersByTeam[team.id] ?? [])
				.sorted { ($0.stats?.score ?? 0) > ($1.stats?.score ?? 0) }
			let placement = team.placement ?? (index + 1)

			let mvpID = team.mvp ?? teamPlayers.first?.id
			let summary = GauntletTeamSummary(
				teamID: team.id,
				placement: placement,
				won: team.won || placement == 1,
				roundsWon: team.roundsWon,
				roundsPlayed: team.roundsPlayed,
				activeRoundsCount: activeRoundCountsByTeam[team.id] ?? 0,
				lastActiveRoundNumber: lastActiveRoundByTeam[team.id],
				startingHealth: team.health?.starting,
				endingHealth: team.health?.ending,
				mvpPlayerID: mvpID,
				playerIDs: teamPlayers.map(\.id),
				totalKills: killsByTeamTotal[team.id] ?? 0,
				totalDeaths: deathsByTeamTotal[team.id] ?? 0,
				totalAssists: assistsByTeamTotal[team.id] ?? 0,
				totalDamageDealt: damageByTeamTotal[team.id] ?? 0
			)
			teamMap[team.id] = summary
			orderedSummaries.append(summary)
		}

		self.teamSummaries = teamMap
		self.orderedTeamSummaries = orderedSummaries
		self.maxHP = detectedMaxHP
		self.firstPlaceTeamID = orderedSummaries.first?.teamID
	}

	func build(for playerID: Player.ID) -> GauntletPlayerBuild? {
		playerBuilds[playerID]
	}

	func teamSummary(for teamID: Team.ID) -> GauntletTeamSummary? {
		teamSummaries[teamID]
	}

	/// Official Gauntlet stage HP loss per defeat (0-indexed roundNumber):
	/// Stages 1–2 (Rounds 1–6): -10 HP, Stages 3–5 (Rounds 7–15): -20 HP, Stages 6–7 (Rounds 16+): -30 HP.
	static func stageHPLoss(forRoundNumber roundNumber: Int) -> Int {
		switch roundNumber {
		case ..<6: return 10
		case 6..<15: return 20
		default: return 30
		}
	}

	func roundSummary(for roundNumber: Int) -> GauntletRoundSummary? {
		rounds.first { $0.roundNumber == roundNumber }
	}

	// MARK: - Helpers

	static func buildPlayerBuild(for player: Player) -> GauntletPlayerBuild {
		let casts = player.stats?.abilityCasts
		let rawSlots: [(GauntletSlot, [Player.Stats.DraftedAbilityCast]?)] = [
			(.grenade, casts?.draftedGrenade),
			(.ability1, casts?.draftedAbility1),
			(.ability2, casts?.draftedAbility2),
			(.ultimate, casts?.draftedUltimate),
		]

		let builtSlots = rawSlots.map { slot, entries in
			buildSlot(slot: slot, rawEntries: entries ?? [])
		}

		let totalCasts = builtSlots.reduce(0) { $0 + $1.totalCasts }
		let maxLevel = builtSlots.map(\.currentLevel).max() ?? 0
		let glitched = builtSlots.filter { $0.primaryVariant == .glitch }.count
		let branch1 = builtSlots.filter { $0.primaryVariant == .branch1 }.count
		let branch2 = builtSlots.filter { $0.primaryVariant == .branch2 }.count

		return GauntletPlayerBuild(
			playerID: player.id,
			slots: builtSlots,
			totalCasts: totalCasts,
			maxSlotLevel: maxLevel,
			glitchedCount: glitched,
			branch1Count: branch1,
			branch2Count: branch2
		)
	}

	private static func buildSlot(
		slot: GauntletSlot,
		rawEntries: [Player.Stats.DraftedAbilityCast]
	) -> GauntletDraftedSlot {
		var resolvedAbilityID: String?
		var steps: [GauntletDraftedLevelStep] = []
		var totalCasts = 0

		for entry in rawEntries {
			totalCasts += entry.casts
			if resolvedAbilityID == nil, let validID = entry.resolvedID {
				resolvedAbilityID = validID
			}

			guard entry.resolvedID != nil || entry.casts > 0 || entry.ability.level != nil else {
				continue
			}

			let level = min(max(entry.ability.level ?? 1, 1), 3)
			let variant = GauntletVariant(rawValue: entry.ability.variant)
			if let existingIdx = steps.firstIndex(where: { $0.level == level && $0.variant == variant }) {
				steps[existingIdx].casts += entry.casts
			} else {
				steps.append(GauntletDraftedLevelStep(level: level, variant: variant, casts: entry.casts))
			}
		}

		steps.sort {
			if $0.level != $1.level { return $0.level < $1.level }
			return $0.variant.priority < $1.variant.priority
		}

		let catalogEntry = GauntletAbilityCatalog.entry(for: resolvedAbilityID, slot: slot)
		let currentLevel = steps.map(\.level).max() ?? (catalogEntry != nil ? 1 : 0)

		let primaryVariant = steps.max { lhs, rhs in
			if lhs.variant.priority != rhs.variant.priority {
				return lhs.variant.priority < rhs.variant.priority
			}
			return lhs.level < rhs.level
		}?.variant ?? .base

		return GauntletDraftedSlot(
			slot: slot,
			abilityID: resolvedAbilityID,
			catalogEntry: catalogEntry,
			currentLevel: currentLevel,
			primaryVariant: primaryVariant,
			totalCasts: totalCasts,
			steps: steps
		)
	}

	private static func buildRoundSummary(
		round: RoundResult,
		playersByID: [Player.ID: Player],
		playersByTeam: [Team.ID: [Player]],
		orderedTeamIDs: [Team.ID],
		teamRankIndex: [Team.ID: Int]
	) -> GauntletRoundSummary {
		let statsByPlayer = Dictionary(
			round.playerStats.map { ($0.subject, $0) },
			uniquingKeysWith: { first, _ in first }
		)
		let economyByPlayer = Dictionary(
			(round.playerEconomies ?? []).compactMap { econ in
				econ.subject.map { ($0, econ) }
			},
			uniquingKeysWith: { first, _ in first }
		)

		var killsByPlayer: [Player.ID: Int] = [:]
		var deathsByPlayer: [Player.ID: Int] = [:]
		var assistsByPlayer: [Player.ID: Int] = [:]
		var abilityKillsByPlayer: [Player.ID: Int] = [:]
		var damageDealtByPlayer: [Player.ID: Int] = [:]
		var damageTakenByPlayer: [Player.ID: Int] = [:]
		var headshotsByPlayer: [Player.ID: Int] = [:]
		var shotsHitByPlayer: [Player.ID: Int] = [:]
		var killingWeaponByPlayer: [Player.ID: Weapon.ID] = [:]

		var edges: [Team.ID: Set<Team.ID>] = [:]
		var combatActiveTeams: Set<Team.ID> = []
		var dedupedKillKeys: Set<String> = []
		var rawKillEvents: [GauntletKillEvent] = []

		for playerStat in round.playerStats {
			let actorID = playerStat.subject
			let actorTeamID = playersByID[actorID]?.teamID

			// Damage entries connect teams even when no kill happens (draws/timeouts)
			for dmg in playerStat.damageDealt where dmg.damage > 0 {
				damageDealtByPlayer[actorID, default: 0] += dmg.damage
				damageTakenByPlayer[dmg.receiver, default: 0] += dmg.damage
				headshotsByPlayer[actorID, default: 0] += dmg.headshots
				shotsHitByPlayer[actorID, default: 0] += dmg.headshots + dmg.bodyshots + dmg.legshots

				if let aTeam = actorTeamID,
				   let rTeam = playersByID[dmg.receiver]?.teamID,
				   aTeam != rTeam {
					edges[aTeam, default: []].insert(rTeam)
					edges[rTeam, default: []].insert(aTeam)
					combatActiveTeams.insert(aTeam)
					combatActiveTeams.insert(rTeam)
				}
			}

			for kill in playerStat.kills {
				let killerID = kill.killer ?? actorID
				let key = "\(round.number)|\(kill.roundTimeMillis)|\(killerID.description)|\(kill.victim.description)"
				guard dedupedKillKeys.insert(key).inserted else { continue }

				guard let killerTeamID = playersByID[killerID]?.teamID,
					  let victimTeamID = playersByID[kill.victim]?.teamID else {
					continue
				}

				if killerID != kill.victim {
					killsByPlayer[killerID, default: 0] += 1
				}
				deathsByPlayer[kill.victim, default: 0] += 1

				for assistant in kill.assistants where assistant != killerID {
					assistsByPlayer[assistant, default: 0] += 1
				}

				let isAbility = kill.finishingDamage.type == .ability
				if isAbility, killerID != kill.victim {
					abilityKillsByPlayer[killerID, default: 0] += 1
				}

				var weaponID: Weapon.ID?
				if kill.finishingDamage.type == .weapon,
				   let uuid = UUID(uuidString: kill.finishingDamage.source) {
					weaponID = Weapon.ID(uuid.uuidString.lowercased())
				} else if kill.finishingDamage.type == .melee {
					weaponID = Weapon.ID.melee
				}
				if let weaponID, killingWeaponByPlayer[killerID] == nil {
					killingWeaponByPlayer[killerID] = weaponID
				}

				if killerTeamID != victimTeamID {
					edges[killerTeamID, default: []].insert(victimTeamID)
					edges[victimTeamID, default: []].insert(killerTeamID)
					combatActiveTeams.insert(killerTeamID)
					combatActiveTeams.insert(victimTeamID)
				}

				let isFirstBlood = round.firstBloodPlayer == killerID
				rawKillEvents.append(
					GauntletKillEvent(
						id: key,
						roundNumber: round.number,
						roundTimeMillis: kill.roundTimeMillis,
						killer: killerID,
						killerTeamID: killerTeamID,
						victim: kill.victim,
						victimTeamID: victimTeamID,
						assistants: kill.assistants,
						damageType: kill.finishingDamage.type,
						damageSource: kill.finishingDamage.source,
						weaponID: weaponID,
						isAbilityKill: isAbility,
						isFirstBlood: isFirstBlood
					)
				)
			}

			// Fallback: if a team had round combat score or kills despite missing damage edge
			if playerStat.combatScore > 0 || !playerStat.kills.isEmpty {
				if let actorTeamID {
					combatActiveTeams.insert(actorTeamID)
				}
			}
		}

		// Connected components via BFS across teams that fought each other
		var visited: Set<Team.ID> = []
		var arenaComponents: [[Team.ID]] = []

		let sortedActiveTeams = orderedTeamIDs.filter { combatActiveTeams.contains($0) }
			+ combatActiveTeams.filter { !orderedTeamIDs.contains($0) }.sorted { $0.rawID < $1.rawID }

		for seedTeam in sortedActiveTeams where !visited.contains(seedTeam) {
			var queue: [Team.ID] = [seedTeam]
			var component: [Team.ID] = []
			visited.insert(seedTeam)

			while !queue.isEmpty {
				let current = queue.removeFirst()
				component.append(current)
				let neighbors = edges[current] ?? []
				for neighbor in neighbors where !visited.contains(neighbor) {
					visited.insert(neighbor)
					queue.append(neighbor)
				}
			}

			component.sort { (teamRankIndex[$0] ?? 999) < (teamRankIndex[$1] ?? 999) }
			arenaComponents.append(component)
		}

		var arenas: [GauntletArenaMatchup] = []
		arenas.reserveCapacity(arenaComponents.count)
		var arenaByTeamID: [Team.ID: Int] = [:]

		for (arenaIdx, component) in arenaComponents.enumerated() {
			let componentSet = Set(component)
			var killsByTeam: [Team.ID: Int] = [:]
			var deathsByTeam: [Team.ID: Int] = [:]
			var damageByTeam: [Team.ID: Int] = [:]
			var scoreByTeam: [Team.ID: Int] = [:]
			var arenaPlayerStats: [Player.ID: GauntletRoundPlayerSnapshot] = [:]

			for teamID in component {
				let roster = playersByTeam[teamID] ?? []
				for player in roster {
					let stat = statsByPlayer[player.id]
					let econ = stat?.economy ?? economyByPlayer[player.id]
					let weaponID = econ?.weapon ?? killingWeaponByPlayer[player.id]

					let k = killsByPlayer[player.id] ?? 0
					let d = deathsByPlayer[player.id] ?? 0
					let a = assistsByPlayer[player.id] ?? 0
					let dmg = damageDealtByPlayer[player.id] ?? 0
					let taken = damageTakenByPlayer[player.id] ?? 0
					let cs = stat?.combatScore ?? 0

					killsByTeam[teamID, default: 0] += k
					deathsByTeam[teamID, default: 0] += d
					damageByTeam[teamID, default: 0] += dmg
					scoreByTeam[teamID, default: 0] += cs

					arenaPlayerStats[player.id] = GauntletRoundPlayerSnapshot(
						playerID: player.id,
						teamID: teamID,
						kills: k,
						deaths: d,
						assists: a,
						damageDealt: dmg,
						damageTaken: taken,
						combatScore: cs,
						headshots: headshotsByPlayer[player.id] ?? 0,
						shotsHit: shotsHitByPlayer[player.id] ?? 0,
						weaponID: weaponID,
						armorID: econ?.armor,
						loadoutValue: econ?.loadoutValue ?? 0,
						creditsSpent: econ?.spent ?? 0,
						isFirstBlood: round.firstBloodPlayer == player.id,
						abilityKills: abilityKillsByPlayer[player.id] ?? 0,
						wasAFK: stat?.wasAFK ?? false
					)
				}
				arenaByTeamID[teamID] = arenaIdx
			}

			var eliminated: Set<Team.ID> = []
			for teamID in component {
				let teamSize = max(playersByTeam[teamID]?.count ?? 2, 1)
				if (deathsByTeam[teamID] ?? 0) >= teamSize {
					eliminated.insert(teamID)
				}
			}

			let winningTeamID = resolveArenaWinner(
				component: component,
				componentSet: componentSet,
				explicitWinner: round.winningTeam,
				eliminatedTeams: eliminated,
				deathsByTeam: deathsByTeam,
				killsByTeam: killsByTeam,
				damageByTeam: damageByTeam
			)

			let arenaKills = rawKillEvents
				.filter { componentSet.contains($0.killerTeamID) || componentSet.contains($0.victimTeamID) }
				.sorted { $0.roundTimeMillis < $1.roundTimeMillis }

			let id = "\(round.number)-\(component.map(\.rawID).joined(separator: "-"))"
			arenas.append(
				GauntletArenaMatchup(
					id: id,
					roundNumber: round.number,
					teamIDs: component,
					winningTeamID: winningTeamID,
					killsByTeam: killsByTeam,
					deathsByTeam: deathsByTeam,
					damageByTeam: damageByTeam,
					combatScoreByTeam: scoreByTeam,
					eliminatedTeams: eliminated,
					playerStats: arenaPlayerStats,
					killEvents: arenaKills
				)
			)
		}

		let inactiveTeams = orderedTeamIDs.filter { arenaByTeamID[$0] == nil }
		let totalAbilityKills = rawKillEvents.filter(\.isAbilityKill).count

		return GauntletRoundSummary(
			roundNumber: round.number,
			ceremony: round.ceremony,
			outcome: round.outcome,
			firstBloodPlayer: round.firstBloodPlayer,
			arenas: arenas,
			inactiveTeamIDs: inactiveTeams,
			arenaByTeamID: arenaByTeamID,
			totalKills: rawKillEvents.count,
			abilityKillCount: totalAbilityKills
		)
	}

	private static func resolveArenaWinner(
		component: [Team.ID],
		componentSet: Set<Team.ID>,
		explicitWinner: Team.ID,
		eliminatedTeams: Set<Team.ID>,
		deathsByTeam: [Team.ID: Int],
		killsByTeam: [Team.ID: Int],
		damageByTeam: [Team.ID: Int]
	) -> Team.ID? {
		if explicitWinner != .neutral && componentSet.contains(explicitWinner) {
			return explicitWinner
		}
		guard component.count > 1 else { return component.first }

		let surviving = component.filter { !eliminatedTeams.contains($0) }
		if surviving.count == 1 {
			return surviving.first
		}

		let ranked = component.sorted { lhs, rhs in
			let lhsSurvived = !eliminatedTeams.contains(lhs)
			let rhsSurvived = !eliminatedTeams.contains(rhs)
			if lhsSurvived != rhsSurvived { return lhsSurvived }

			let lhsKills = killsByTeam[lhs] ?? 0
			let rhsKills = killsByTeam[rhs] ?? 0
			if lhsKills != rhsKills { return lhsKills > rhsKills }

			let lhsDeaths = deathsByTeam[lhs] ?? 0
			let rhsDeaths = deathsByTeam[rhs] ?? 0
			if lhsDeaths != rhsDeaths { return lhsDeaths < rhsDeaths }

			return (damageByTeam[lhs] ?? 0) > (damageByTeam[rhs] ?? 0)
		}

		guard let best = ranked.first, let second = ranked.dropFirst().first else {
			return ranked.first
		}
		let bestTied = !eliminatedTeams.contains(best) == !eliminatedTeams.contains(second)
			&& (killsByTeam[best] ?? 0) == (killsByTeam[second] ?? 0)
			&& (deathsByTeam[best] ?? 0) == (deathsByTeam[second] ?? 0)
			&& (damageByTeam[best] ?? 0) == (damageByTeam[second] ?? 0)
		return bestTied ? nil : best
	}
}
