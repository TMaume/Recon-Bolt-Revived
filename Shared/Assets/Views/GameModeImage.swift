import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct GameModeImage: View {
	var id: GameMode.ID
	
	@Environment(\.assets) private var assets
	
	var body: some View {
		if let icon = assets?.gameModes[id].flatMap(\.displayIcon) {
			icon.view(renderingMode: .template, shouldLoadImmediately: true)
		} else {
			Circle()
				.fill(Color.primary.opacity(Double(0.08)))
				.aspectRatio(1, contentMode: .fit)
		}
	}
}

#if DEBUG
struct GameModeImage_Previews: PreviewProvider {
	static var previews: some View {
		VStack {
			ForEach([
				GameMode.ID.standard, .spikeRush, .deathmatch,
				.snowballFight, .escalation, .replication,
				.onboarding, .practice,
			], id: \.self) { mode in
				GameModeImage(id: mode)
				Text(verbatim: mode.rawValue)
				Divider()
			}
		}
		.fixedSize()
		.padding()
		.previewLayout(.sizeThatFits)
	}
}
#endif
