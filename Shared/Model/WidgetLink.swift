import Foundation
import HandyOperators
@preconcurrency import ValorantAPI

public struct WidgetLink: Codable, Sendable {
	/// if non-nil, this becomes the active account
	public var account: User.ID?
	public var destination: Destination?
	public var timelinesToReload: WidgetKind?
	
	public init(
		account: User.ID? = nil,
		destination: Destination? = nil,
		timelinesToReload: WidgetKind? = nil
	) {
		self.account = account
		self.destination = destination
		self.timelinesToReload = timelinesToReload
	}
	
	public func makeURL() -> URL {
		var components = URLComponents()
		components.host = "widget"
		if let data = try? JSONEncoder().encode(self) {
			components.fragment = data.base64EncodedString()
		}
		return components.url ?? URL(fileURLWithPath: "/")
	}
	
	public enum Destination: Codable, Sendable {
		case career(User.ID?)
		case store
		case live
		case missions
		case battlePass
		case seasonGoal
		case lastMatch(Match.ID?, User.ID?)
		case sessionRecap(User.ID?)
		case topAgents(User.ID?)
		case groupStats(User.ID?)
		case friends
	}
}

public extension WidgetLink {
	init?(from url: URL) throws {
		guard url.host == "widget" else { return nil }
		let fragment = try url.fragment ??? DecodingError.noFragment
		let data = try Data(base64Encoded: fragment) ??? DecodingError.notBase64(fragment)
		self = try JSONDecoder().decode(Self.self, from: data)
	}
	
	enum DecodingError: Error {
		case noFragment
		case notBase64(String)
	}
}

public enum WidgetKind: String, Codable, CaseIterable, Sendable {
	case viewRank = "view rank"
	case viewRankChanges = "view rank changes"
	case viewStore = "view store"
	case viewMissions = "view missions"
	case viewSeasonGoal = "view season goal"
	case viewBattlePass = "view battle pass"
	case viewLastMatch = "view last match"
	case viewSessionRecap = "view session recap"
	case viewTopAgent = "view top agent"
	case viewSquadSynergy = "view squad synergy"
	case viewWallet = "view wallet"
	case viewFriends = "view friends"
}
