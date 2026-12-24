import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct HeadToHeadPickerSheet: View {
	let myUserID: User.ID
	let onSelectOpponent: (User.ID) -> Void

	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	@EnvironmentObject private var bookmarkList: BookmarkList
	@EnvironmentObject private var socialManager: SocialManager
	@StateObject private var history = LookupHistory()

	private var availableBookmarks: [BookmarkList.Entry] {
		bookmarkList.bookmarks.filter { $0.user != myUserID }
	}

	private var availableRecents: [LookupHistory.Entry] {
		history.entries.filter { entry in
			entry.user != myUserID && !bookmarkList.hasBookmark(for: entry.user)
		}
	}

	private var availableFriends: [(friend: XMPPFriend, userID: User.ID)] {
		var seen = Set<User.ID>([myUserID])
		return socialManager.friends.compactMap { friend in
			guard let id = friend.resolvedUserID, seen.insert(id).inserted else { return nil }
			return (friend, id)
		}
		.prefix(20)
		.map { $0 }
	}

	var body: some View {
		NavigationStack {
			ScrollView {
				LazyVStack(alignment: .leading, spacing: 18) {
					VStack(alignment: .leading, spacing: 8) {
						ReconSectionHeader("Compare With Anyone", systemImage: "magnifyingglass")

						LookupCell(history: history) { entry in
							guard entry.user != myUserID else { return }
							select(entry.user)
						}
						.padding(14)
						.frame(maxWidth: .infinity)
						.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
					}

					if !availableBookmarks.isEmpty {
						VStack(alignment: .leading, spacing: 8) {
							ReconSectionHeader("Bookmarks", systemImage: "bookmark.fill")
							VStack(spacing: 8) {
								ForEach(availableBookmarks) { entry in
									playerPickerRow(userID: entry.user)
										.environment(\.location, entry.location)
								}
							}
						}
					}

					if !availableRecents.isEmpty {
						VStack(alignment: .leading, spacing: 8) {
							ReconSectionHeader("Recent Lookups", systemImage: "clock")
							VStack(spacing: 8) {
								ForEach(availableRecents) { entry in
									playerPickerRow(userID: entry.user)
										.environment(\.location, entry.location)
								}
							}
						}
					}

					if !availableFriends.isEmpty {
						VStack(alignment: .leading, spacing: 8) {
							ReconSectionHeader("Friends", systemImage: "person.2.fill")
							VStack(spacing: 8) {
								ForEach(availableFriends, id: \.userID) { item in
									friendPickerRow(friend: item.friend, userID: item.userID)
								}
							}
						}
					}
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 12)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle("Head-to-Head")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .navigationBarTrailing) {
					Button("Cancel") { dismiss() }
				}
			}
		}
	}

	private func friendPickerRow(friend: XMPPFriend, userID: User.ID) -> some View {
		Button {
			select(userID)
		} label: {
			HStack(spacing: 12) {
				Group {
					if let cardID = friend.playerCardID {
						PlayerCardImage.small(cardID)
					} else {
						ZStack {
							Color.primary.opacity(Double(0.08))
							Image(systemName: "person.fill")
								.foregroundStyle(.secondary)
						}
					}
				}
				.frame(width: 40, height: 40)
				.clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

				VStack(alignment: .leading, spacing: 2) {
					Text(AppSettings.isStreamerModeEnabled ? "•••••" : friend.displayName)
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.primary)
						.lineLimit(1)
					if AppSettings.isStreamerModeEnabled {
						Text(verbatim: "#••••")
							.font(.caption)
							.foregroundStyle(.secondary)
							.lineLimit(1)
					} else if !friend.tagLine.isEmpty {
						Text(verbatim: "#\(friend.tagLine)")
							.font(.caption)
							.foregroundStyle(.secondary)
							.lineLimit(1)
					}
				}

				Spacer(minLength: 8)

				Image(systemName: "arrow.left.arrow.right")
					.font(.caption.weight(.bold))
					.foregroundStyle(.tint)
			}
			.padding(10)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		}
		.buttonStyle(.reconCardPress)
	}

	private func playerPickerRow(userID: User.ID) -> some View {
		Button {
			select(userID)
		} label: {
			HStack(spacing: 12) {
				UserLabel(userID: userID, shouldAutoUpdate: false)
					.lineLimit(1)

				Spacer(minLength: 8)

				Image(systemName: "arrow.left.arrow.right")
					.font(.caption.weight(.bold))
					.foregroundStyle(.tint)
			}
			.padding(.horizontal, 14)
			.padding(.vertical, 12)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		}
		.buttonStyle(.reconCardPress)
	}

	private func select(_ targetID: User.ID) {
		dismiss()
		onSelectOpponent(targetID)
	}
}
