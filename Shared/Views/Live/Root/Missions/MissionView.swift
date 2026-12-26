import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct MissionView: View {
	var missionInfo: MissionInfo
	var mission: Mission?
	
	@Environment(\.assets) private var assets
	@Environment(\.appAccent) private var appAccent
	
	var body: some View {
		let resolved = ResolvedMission(info: missionInfo, mission: mission, assets: assets)
		let isComplete = mission?.isComplete == true
		let fraction: Double = {
			guard let progress = resolved.progress, resolved.toComplete > 0 else { return Double(0) }
			return min(Double(1), max(Double(0), Double(progress) / Double(resolved.toComplete)))
		}()
		
		VStack(alignment: .leading, spacing: 8) {
			HStack(alignment: .center, spacing: 10) {
				Text(resolved.name)
					.font(.subheadline.weight(isComplete ? .regular : .medium))
					.foregroundStyle(isComplete ? .secondary : .primary)
					.lineLimit(2)
				
				Spacer(minLength: 8)
				
				if isComplete {
					HStack(spacing: 4) {
						Image(systemName: "checkmark.circle.fill")
							.font(.caption.weight(.bold))
						Text("Done")
							.scaledFont(size: 10.5, weight: .bold, relativeTo: .caption2, maxSize: 13)
					}
					.foregroundStyle(Color.valorantPositive)
					.padding(.horizontal, 8)
					.padding(.vertical, 4)
					.background(Color.valorantPositive.opacity(Double(0.14)), in: Capsule())
				} else {
					Text("+\(missionInfo.xpGrant.formatted()) XP")
						.scaledFont(size: 10.5, weight: .bold, relativeTo: .caption2, maxSize: 13, monospacedDigit: true)
						.foregroundStyle(appAccent)
						.padding(.horizontal, 8)
						.padding(.vertical, 4)
						.background(appAccent.opacity(Double(0.14)), in: Capsule())
				}
			}
			
			if !isComplete, let progress = resolved.progress {
				VStack(spacing: 4) {
					Capsule()
						.fill(Color.primary.opacity(Double(0.10)))
						.overlay(alignment: .leading) {
							if fraction > Double(0) {
								HorizontalFillCapsuleShape(fraction: fraction, minWidth: 6)
									.fill(appAccent)
							}
						}
						.clipShape(Capsule())
						.frame(height: 6)
					
					HStack {
						Text("\(progress.formatted()) / \(resolved.toComplete.formatted())")
							.font(.caption2.weight(.medium).monospacedDigit())
							.foregroundStyle(.secondary)
						Spacer()
						Text("\(Int((fraction * Double(100)).rounded()))%")
							.font(.caption2.weight(.bold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
				}
			} else if isComplete {
				Capsule()
					.fill(Color.valorantPositive.opacity(Double(0.45)))
					.frame(height: 4)
			}
		}
	}
}

#if DEBUG
struct MissionView_Previews: PreviewProvider {
	static let assets = AssetManager.forPreviews.assets
	static let data = PreviewData.contractDetails
	
	static var previews: some View {
		Group {
			VStack(spacing: 16) {
				ForEach(data.missions) { mission in
					MissionView(missionInfo: assets!.missions[mission.id]!, mission: mission)
				}
			}
			
			VStack(spacing: 8) {
				ForEach(data.missions) { mission in
					MissionView(missionInfo: assets!.missions[mission.id]!)
				}
			}
		}
		.padding()
		.frame(width: 300)
		.previewLayout(.sizeThatFits)
	}
}
#endif
