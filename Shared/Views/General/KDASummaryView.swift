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
		} else {
			Text("Spectator")
				.foregroundStyle(.secondary)
		}
	}
}
