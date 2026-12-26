import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct UpcomingMissionsList: View {
	var missions: ArraySlice<MissionInfo>
	@State var isExpanded = false
	var title: (Int) -> Text
	
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	private static let dateFormatter = RelativeDateTimeFormatter()
	
	var body: some View {
		if !missions.isEmpty {
			let totalXP = missions.reduce(0) { $0 + $1.xpGrant }
			
			VStack(spacing: 0) {
				Button {
					withAnimation(.spring(response: Double(0.28), dampingFraction: Double(0.84))) {
						isExpanded.toggle()
					}
				} label: {
					HStack(spacing: 10) {
						Image(systemName: "clock.arrow.circlepath")
							.scaledFont(size: 13, weight: .bold, relativeTo: .caption)
							.foregroundStyle(appAccent)
							.frame(width: 28, height: 28)
							.background(
								appAccent.opacity(Double(0.14)),
								in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
							)
						
						title(missions.count)
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(.primary)
							.multilineTextAlignment(.leading)
						
						Spacer(minLength: 8)
						
						Text("+\(totalXP.formatted()) XP")
							.scaledFont(size: 10.5, weight: .bold, relativeTo: .caption2, maxSize: 13, monospacedDigit: true)
							.foregroundStyle(.secondary)
							.padding(.horizontal, 8)
							.padding(.vertical, 3)
							.background(Color.tertiaryGroupedBackground, in: Capsule())
						
						Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
							.font(.caption.weight(.bold))
							.foregroundStyle(.secondary)
					}
					.padding(14)
					.contentShape(Rectangle())
				}
				.buttonStyle(.reconCardPress)
				
				if isExpanded {
					let groups = groupedByActivationDate()
					VStack(alignment: .leading, spacing: 12) {
						ForEach(Array(groups.enumerated()), id: \.offset) { _, group in
							VStack(alignment: .leading, spacing: 0) {
								if let date = group.date {
									Text(date, formatter: Self.dateFormatter)
										.scaledFont(size: 11, weight: .bold, relativeTo: .caption2)
										.tracking(0.8)
										.textCase(.uppercase)
										.foregroundStyle(.secondary)
										.padding(.horizontal, 4)
										.padding(.bottom, 6)
								}
								
								VStack(spacing: 0) {
									ForEach(Array(group.items.enumerated()), id: \.element.id) { index, info in
										if index > 0 {
											SettingsRowDivider(leadingInset: 14)
										}
										MissionView(missionInfo: info)
											.padding(.horizontal, 14)
											.padding(.vertical, 12)
									}
								}
								.background(
									Color.tertiaryGroupedBackground,
									in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous)
								)
							}
						}
					}
					.padding(.horizontal, 14)
					.padding(.bottom, 14)
				}
			}
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
	
	private func groupedByActivationDate() -> [(date: Date?, items: [MissionInfo])] {
		var result: [(date: Date?, items: [MissionInfo])] = []
		var currentDate: Date?
		var currentItems: [MissionInfo] = []
		var hasStarted = false
		
		for mission in missions {
			let date = mission.activationDate
			if !hasStarted {
				hasStarted = true
				currentDate = date
				currentItems = [mission]
			} else if date == currentDate {
				currentItems.append(mission)
			} else {
				result.append((currentDate, currentItems))
				currentDate = date
				currentItems = [mission]
			}
		}
		if hasStarted {
			result.append((currentDate, currentItems))
		}
		return result
	}
}
