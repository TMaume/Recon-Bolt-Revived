import WidgetKit
import SwiftUI

@main
struct WidgetsBundle: WidgetBundle {
	var body: some Widget {
		coreWidgets
		newWidgets
	}
	
	@WidgetBundleBuilder
	private var coreWidgets: some Widget {
		ViewStoreWidget()
		ViewRankWidget()
		ViewRankChangesWidget()
		ViewMissionsWidget()
		ViewSeasonGoalWidget()
		ViewBattlePassWidget()
	}
	
	@WidgetBundleBuilder
	private var newWidgets: some Widget {
		ViewLastMatchWidget()
		ViewSessionRecapWidget()
		ViewTopAgentWidget()
		ViewSquadSynergyWidget()
		ViewWalletWidget()
		ViewFriendsWidget()
		#if canImport(ActivityKit)
		if #available(iOS 16.1, *) {
			LiveMatchLiveActivity()
		}
		#endif
	}
}
