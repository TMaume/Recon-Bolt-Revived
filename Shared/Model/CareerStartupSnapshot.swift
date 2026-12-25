import Foundation
import ReconBoltWidgetCore
import ValorantAPI

struct CareerStartupSnapshot: Codable {
	private static let maxPersistedMatches = 15
	
	var userID: User.ID
	var user: User?
	var identity: Player.Identity?
	var summary: CareerSummary?
	var matchList: MatchList?
	var savedAt: Date
	
	init(
		userID: User.ID,
		user: User?,
		identity: Player.Identity?,
		summary: CareerSummary?,
		matchList: MatchList?,
		savedAt: Date = .now
	) {
		self.userID = userID
		self.user = user
		self.identity = identity
		self.summary = summary
		self.matchList = matchList.map { list in
			MatchList(
				userID: list.userID,
				matches: Array(list.matches.prefix(Self.maxPersistedMatches)),
				highestLoadedIndex: list.highestLoadedIndex
			)
		}
		self.savedAt = savedAt
	}
	
	static func filename(for userID: User.ID) -> String {
		"CareerStartupSnapshot.\(userID.rawID.description).v1.json"
	}
	
	static func loadSync(for userID: User.ID) -> CareerStartupSnapshot? {
		guard let decoded = LocalJSONStore.load(
			CareerStartupSnapshot.self,
			from: filename(for: userID)
		), decoded.userID == userID else {
			return nil
		}
		return decoded
	}
	
	static func loadAsync(for userID: User.ID) async -> CareerStartupSnapshot? {
		guard let decoded = await LocalJSONStore.loadAsync(
			CareerStartupSnapshot.self,
			from: filename(for: userID),
			qos: .userInitiated
		), decoded.userID == userID else {
			return nil
		}
		return decoded
	}
	
	static func save(_ snapshot: CareerStartupSnapshot) {
		LocalJSONStore.save(snapshot, to: filename(for: snapshot.userID))
	}
}
