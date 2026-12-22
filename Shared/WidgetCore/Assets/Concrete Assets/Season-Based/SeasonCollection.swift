import Foundation
import ValorantAPI
import Algorithms
import HandyOperators

public struct SeasonCollection: AssetItem, Codable {
	public var episodes: [Episode.ID: Episode]
	public var episodesInOrder: [Episode]
	
	public var acts: [Act.ID: Act]
	public var actsInOrder: [Act]
	
	public var competitiveTiers: [CompetitiveTier.Collection.ID: CompetitiveTier.Collection]
	
	private func currentAct(at time: Date) -> Act? {
		// not requiring the time to be greater than the start date avoids possible undefined periods between acts (like the 3 days between closed beta and act 1) and lets us use binary search for quicker searching
		let firstExceedingIndex = actsInOrder
			.partitioningIndex { time < $0.timeSpan.end } // binary search
		return actsInOrder.elementIfValid(at: firstExceedingIndex)
	}
	
	public func actBefore(_ current: Act?) -> Act? {
		guard let current else { return nil }
		guard let currentIndex = actsInOrder.firstIndex(withID: current.id) else { return nil }
		return actsInOrder.elementIfValid(at: currentIndex - 1)
	}
	
	public func tierCollections(relevantTo range: ClosedRange<Date>) -> [Act.WithTiers] {
		actsInOrder
			.drop { $0.timeSpan.end < range.lowerBound }
			.prefix { $0.timeSpan.start < range.upperBound }
			.map { ($0, competitiveTiers[$0.competitiveTiers]!) }
	}
	
	public func tierInfo(number: Int, in actID: Act.ID) -> CompetitiveTier? {
		guard let act = acts[actID] else { return nil }
		return tiers(in: act).tier(number)
	}
	
	public func tierInfo(_ snapshot: RankSnapshot) -> CompetitiveTier? {
		tierInfo(number: snapshot.rank, in: snapshot.season)
	}
	
	public func tiers(in act: Act) -> CompetitiveTier.Collection {
		competitiveTiers[act.competitiveTiers]!
	}
	
	public func with(_ config: GameConfig) -> Accessor {
		.init(collection: self, offset: config.seasonOffset)
	}
	
	public func lowestImmortalPlusTier(in actID: Act.ID) -> Int? {
		guard let act = acts[actID] else { return nil }
		return tiers(in: act).lowestImmortalPlusTier()
	}
	
	public struct Accessor {
		public var collection: SeasonCollection
		public var offset: TimeInterval
		
		/// adjusts acts forwards for matching against unadjusted times
		public func adjust(_ act: Act) -> Act {
			act <- adjust(_:)
		}
		
		/// adjusts acts forwards for matching against unadjusted times
		public func adjust(_ act: inout Act) {
			act.timeSpan.offset(by: offset)
		}
		
		/// adjusts times backwards for matching against unadjusted acts
		private func adjust(_ time: Date?) -> Date {
			(time ?? .now) - offset
		}
		
		public func act(_ id: Act.ID?) -> Act? {
			id.flatMap { collection.acts[$0] }.map(adjust(_:))
		}
		
		public func tierInfo(number: Int, in actID: Act.ID? = nil) -> CompetitiveTier? {
			tierInfo(number: number, in: actID.flatMap { collection.acts[$0] })
		}
		
		public func tierInfo(_ snapshot: RankSnapshot) -> CompetitiveTier? {
			collection.tierInfo(snapshot)
		}
		
		public func currentAct(at time: Date? = nil) -> Act? {
			collection.currentAct(at: adjust(time)).map(adjust(_:))
		}
		
		public func currentTiers(at time: Date? = nil) -> CompetitiveTier.Collection? {
			currentAct(at: time).map(collection.tiers(in:))
		}
		
		public func currentTierInfo(number: Int, at time: Date? = nil) -> CompetitiveTier? {
			currentTiers(at: time)?.tier(number)
		}
		
		public func tierInfo(number: Int?, in act: Act? = nil) -> CompetitiveTier? {
			act.flatMap(collection.tiers(in:))?.tier(number)
		}
		
		public func tierCollections(relevantTo range: ClosedRange<Date>) -> [Act.WithTiers] {
			collection.tierCollections(relevantTo: adjust(range.lowerBound)...adjust(range.upperBound))
				.map { $0 <- { adjust(&$0.act) } }
		}
	}
}

public struct Act: AssetItem, Identifiable, Codable {
	public typealias WithTiers = (act: Act, tiers: CompetitiveTier.Collection)
	
	public var id: Season.ID
	public var name: String
	public var timeSpan: SeasonTimeSpan
	/// - Note: Closed Beta (the first "act") did not have an associated episode.
	public var episode: Episode?
	
	public var borders: [ActRankBorder]
	public var competitiveTiers: CompetitiveTier.Collection.ID
	
	public var nameWithEpisode: String {
		if let episode {
			return "\(episode.name) – \(name)"
		} else {
			return name
		}
	}
	
	private static let absoluteRRStartTime = Date(timeIntervalSince1970: 1611014400) // start of ep2 act1, where they merged immortals
	public var usesAbsoluteRRForImmortalPlus: Bool {
		timeSpan.start >= Self.absoluteRRStartTime // >= to cover this and future acts, plus it still works if timeSpan was shifted with a season offset since those are positive
	}
}

public struct Episode: Identifiable, Codable {
	public var id: Season.ID
	public var name: String
	public var timeSpan: SeasonTimeSpan
}

public struct SeasonTimeSpan: Codable {
	public var start, end: Date
	
	public func contains(_ date: Date) -> Bool {
		// inclusive-exclusive avoids overlap between consecutive time spans
		start <= date && date < end
	}
	
	public func merging(_ other: Self) -> Self {
		.init(start: min(start, other.start), end: max(end, other.end))
	}
	
	public mutating func offset(by offset: TimeInterval) {
		start += offset
		end += offset
	}
}

public struct ActRankBorder: AssetItem, Codable {
	public var id: ObjectID<Self, LowercaseUUID>
	
	public var level: Int
	public var winsRequired: Int
	/// The full triangle used to display your act rank progress in your career tab.
	public var fullImage: AssetImage
	/// The icon used to show the top 9 wins in player lists.
	public var icon: AssetImage?
	
	private enum CodingKeys: String, CodingKey {
		case id = "uuid"
		case level
		case winsRequired
		case fullImage = "displayIcon"
		case icon = "smallIcon"
	}
}
