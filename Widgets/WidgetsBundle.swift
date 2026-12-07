import WidgetKit
import SwiftUI

@main
struct WidgetsBundle: WidgetBundle {
	var body: some Widget {
		ViewStoreWidget()
		ViewRankWidget()
		ViewRankChangesWidget()
		ViewMissionsWidget()
		ViewSeasonGoalWidget()
		ViewBattlePassWidget()
	}
}
