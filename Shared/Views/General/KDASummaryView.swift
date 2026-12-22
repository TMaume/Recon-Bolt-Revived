import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct KDASummaryView: View {
	let player: Player
	
	var body: some View {
		if let stats = player.stats {
			HStack(spacing: 3) {
				Text("\(stats.kills)")
				Text("/").foregroundStyle(.secondary)
				Text("\(stats.deaths)")
				Text("/").foregroundStyle(.secondary)
				Text("\(stats.assists)")
			}
			.monospacedDigit()
			.lineLimit(1)
			.fixedSize(horizontal: true, vertical: false)
		} else {
			Text("Spectator")
				.foregroundStyle(.secondary)
		}
	}
}
