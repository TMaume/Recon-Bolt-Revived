import Foundation
import Intents

@objc(StoreDisplayMode)
public enum StoreDisplayMode: Int {
	case unknown = 0
	case iconAndText = 1
	case iconOnly = 2
	case textOnly = 3
}

@objc(Account)
public final class Account: INObject {
}

@objc(ViewStoreIntent)
public final class ViewStoreIntent: INIntent {
	@NSManaged public var displayMode: StoreDisplayMode
	@NSManaged public var showRefreshTime: NSNumber?
	@NSManaged public var showWishlistBadges: NSNumber?
	@NSManaged public var useActiveAccount: NSNumber?
	@NSManaged public var account: Account?
}

@objc(ViewMissionsIntent)
public final class ViewMissionsIntent: INIntent {
	@NSManaged public var useActiveAccount: NSNumber?
	@NSManaged public var account: Account?
}

@objc(ViewRankIntent)
public final class ViewRankIntent: INIntent {
	@NSManaged public var showActName: NSNumber?
	@NSManaged public var showRankName: NSNumber?
	@NSManaged public var showRankRating: NSNumber?
	@NSManaged public var useActiveAccount: NSNumber?
	@NSManaged public var account: Account?
}

@objc(ViewRankChangesIntent)
public final class ViewRankChangesIntent: INIntent {
	@NSManaged public var useActiveAccount: NSNumber?
	@NSManaged public var account: Account?
}

@objc(ViewSeasonGoalIntent)
public final class ViewSeasonGoalIntent: INIntent {
	@NSManaged public var showPaceDetails: NSNumber?
	@NSManaged public var useActiveAccount: NSNumber?
	@NSManaged public var account: Account?
}

@objc(ViewBattlePassIntent)
public final class ViewBattlePassIntent: INIntent {
	@NSManaged public var includeEpilogue: NSNumber?
	@NSManaged public var showDailyGoal: NSNumber?
	@NSManaged public var useActiveAccount: NSNumber?
	@NSManaged public var account: Account?
}
