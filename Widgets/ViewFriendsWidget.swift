import SwiftUI
import WidgetKit
import Intents
import ValorantAPI
import ReconBoltCore

struct ViewFriendsWidget: Widget {
	var body: some WidgetConfiguration {
		IntentConfiguration(
			kind: WidgetKind.viewFriends.rawValue,
			intent: ViewFriendsIntent.self,
			provider: FriendsEntryProvider()
		) { entry in
			FriendsEntryView(entry: entry)
				.reloadingOnTap(.viewFriends)
		}
		.reconWidgetConfiguration()
		.supportedFamilies([.systemSmall, .systemMedium])
		.configurationDisplayName(Text("Friends Radar", comment: "Friends Widget: title"))
		.description(Text("See online friends, active matches, scores, and party availability.", comment: "Friends Widget: description"))
	}
}

struct FriendsEntryView: TimelineEntryView {
	var entry: FriendsEntryProvider.Entry
	
	@Environment(\.widgetFamily) private var widgetFamily
	
	private var isSmall: Bool { widgetFamily == .systemSmall }
	
	@ViewBuilder
	func contents(for info: FriendsWidgetInfo) -> some View {
		if let snapshot = info.snapshot {
			VStack(spacing: isSmall ? 6 : 8) {
				WidgetHeaderBar(icon: "person.2.fill", title: isSmall ? "Friends" : "Friends Radar") {
					HStack(spacing: 4) {
						WidgetBadgePill(
							text: "\(snapshot.onlineCount)",
							icon: "circle.fill",
							color: snapshot.onlineCount > 0 ? .valorantPositive : .secondary
						)
						refreshButton
					}
				}
				
				if isSmall {
					smallContent(snapshot: snapshot)
				} else {
					mediumContent(snapshot: snapshot)
				}
			}
			.padding(isSmall ? WidgetLayout.outerPaddingSmall : WidgetLayout.outerPadding)
		} else {
			WidgetEmptyStateView(
				icon: "person.2.fill",
				headerTitle: "Friends Radar",
				title: "Friends Not Synced",
				subtitle: "Open Recon Bolt to connect Riot Chat and sync friends."
			)
		}
	}
	
	@ViewBuilder
	private var refreshButton: some View {
		if #available(iOS 17.0, *) {
			Button(intent: RefreshReconWidgetIntent(kind: .viewFriends)) {
				Image(systemName: "arrow.clockwise")
					.font(.system(size: 8.5, weight: .bold))
					.foregroundStyle(.secondary)
					.frame(width: 17, height: 17)
					.background(Color.primary.opacity(0.08), in: Circle())
			}
			.buttonStyle(.plain)
		}
	}
	
	private func smallContent(snapshot: WidgetSnapshotStore.FriendsSnapshot) -> some View {
		WidgetInnerCard(radius: WidgetLayout.cardRadius, ambientTint: widgetAccent) {
			VStack(alignment: .leading, spacing: 6) {
				if snapshot.friends.isEmpty {
					Spacer(minLength: 0)
					Text("No Friends Online")
						.font(.caption.weight(.bold))
						.foregroundStyle(.primary)
					Text("Last sync \(snapshot.syncedAt, style: .relative)")
						.font(.caption2)
						.foregroundStyle(.secondary)
						.lineLimit(2)
					Spacer(minLength: 0)
				} else {
					HStack(spacing: 5) {
						if snapshot.inGameCount + snapshot.pregameCount > 0 {
							WidgetBadgePill(
								text: "\(snapshot.inGameCount + snapshot.pregameCount) In Game",
								color: .valorantPositive
							)
						}
						if snapshot.lobbyCount > 0 {
							WidgetBadgePill(
								text: "\(snapshot.lobbyCount) Lobby",
								color: .valorantBlue
							)
						}
					}
					
					VStack(alignment: .leading, spacing: 5) {
						ForEach(snapshot.friends.prefix(2)) { friend in
							friendRow(friend, compact: true)
						}
					}
					
					Spacer(minLength: 0)
					
					Text("Synced \(snapshot.syncedAt, format: .dateTime.hour().minute())")
						.font(.system(size: 9, weight: .medium).monospacedDigit())
						.foregroundStyle(.secondary)
				}
			}
			.padding(9)
			.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
		}
	}
	
	private func mediumContent(snapshot: WidgetSnapshotStore.FriendsSnapshot) -> some View {
		WidgetInnerCard(radius: WidgetLayout.compactRadius, ambientTint: widgetAccent) {
			if snapshot.friends.isEmpty {
				VStack(spacing: 4) {
					Text("No Friends Online")
						.font(.caption.weight(.bold))
						.foregroundStyle(.primary)
					Text("Last synced at \(snapshot.syncedAt, format: .dateTime.hour().minute())")
						.font(.caption2)
						.foregroundStyle(.secondary)
				}
				.frame(maxWidth: .infinity, maxHeight: .infinity)
			} else {
				VStack(spacing: 4) {
					ForEach(Array(snapshot.friends.prefix(4).enumerated()), id: \.element.id) { idx, friend in
						friendRow(friend, compact: false)
							.frame(maxHeight: .infinity)
						if idx < min(3, snapshot.friends.count - 1) {
							Divider()
						}
					}
				}
				.padding(.horizontal, 10)
				.padding(.vertical, 7)
				.frame(maxWidth: .infinity, maxHeight: .infinity)
			}
		}
	}
	
	private func friendRow(_ friend: WidgetSnapshotStore.FriendsSnapshot.FriendItem, compact: Bool) -> some View {
		let dotColor: Color = {
			switch friend.statusRaw {
			case "inGame": return .valorantPositive
			case "pregame": return .valorantGold
			case "online": return .valorantBlue
			default: return .secondary
			}
		}()
		return HStack(spacing: 6) {
			Circle()
				.fill(dotColor)
				.reconAccentable()
				.frame(width: 6.5, height: 6.5)
			
			Text(friend.displayName)
				.font(.system(size: compact ? 10.5 : 11, weight: .bold))
				.foregroundStyle(.primary)
				.lineLimit(1)
			
			Spacer(minLength: 4)
			
			Text(friend.statusDetail)
				.font(.system(size: compact ? 9.5 : 10, weight: .semibold).monospacedDigit())
				.foregroundStyle(.secondary)
				.lineLimit(1)
				.minimumScaleFactor(0.75)
		}
	}
}
