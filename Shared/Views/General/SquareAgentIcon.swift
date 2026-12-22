import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct SquareAgentIcon: View {
	var agentID: Agent.ID
	var cornerRadius: CGFloat = 8
	var backgroundColor: Color = .primary.opacity(Double(0.25))
	
	var body: some View {
		AgentImage.icon(agentID, teamID: nil)
			.background(backgroundColor.opacity(Double(0.5)))
			.clipShape(RoundedRectangle(cornerRadius: max(0, cornerRadius - 1), style: .continuous))
			.padding(1)
			.overlay {
				RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
					.strokeBorder(backgroundColor)
			}
	}
}
