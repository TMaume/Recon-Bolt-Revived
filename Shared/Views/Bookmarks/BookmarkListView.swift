import SwiftUI
import ValorantAPI

struct BookmarkListView: View {
	let userID: User.ID
	@State var selection: SelectedBookmark? = .ownUser
	@AppStorage("BookmarkListView.shouldAutoUpdateRanks")
	var shouldAutoUpdateRanks = true
	
	@EnvironmentObject private var bookmarkList: BookmarkList
	@StateObject var history = LookupHistory()
	@Environment(\.valorantLoad) private var load
	
	var body: some View {
		ScrollViewReader { scrollView in
			List {
				content()
			}
			.refreshable { await refreshPlayers() }
			.valorantLoadTask(id: selection == nil ? bookmarkList.bookmarks : []) {
				guard selection == nil, !bookmarkList.bookmarks.isEmpty else { return }
				try await $0.fetchUsers(for: bookmarkList.bookmarks.map(\.id))
			}
			.valorantLoadTask(id: selection == nil ? history.entries : []) {
				guard selection == nil, !history.entries.isEmpty else { return }
				let unbookmarked = history.entries
					.filter { !bookmarkList.hasBookmark(for: $0.user) }
					.map { (userID: $0.user, location: $0.location) }
				guard !unbookmarked.isEmpty else { return }
				await $0.backfillMissingIdentities(for: unbookmarked)
			}
			.toolbar {
				ToolbarItemGroup(placement: .navigationBarTrailing) {
					if !bookmarkList.bookmarks.isEmpty {
						EditButton()
					}
					
					Menu {
						Toggle(isOn: $shouldAutoUpdateRanks) {
							Label(
								String(localized: "Automatically Update Ranks", comment: "Bookmark/Player List: toggle"),
								systemImage: "arrow.triangle.2.circlepath"
							)
						}
					} label: {
						Image(systemName: "ellipsis.circle")
					}
					.accessibilityLabel(String(localized: "Bookmark Options", comment: "Bookmark/Player List: toolbar menu accessibility label"))
				}
			}
			.deepLinkHandler { link in
				guard
					case .widget(let link) = link,
					case .career(let id) = link.destination
				else { return }
				
				selection = id == userID ? .ownUser : .init(userID: id)
				scrollView.scrollTo(selection)
			}
		}
		.navigationTitle(Text("Players", comment: "Bookmark/Player List: title"))
	}
	
	@ViewBuilder
	func content() -> some View {
		Section(header: Text("Your Account", comment: "Bookmark/Player List: section")) {
			userCell(id: nil)
		}
		.headerProminence(.increased)
		
		Section {
			if bookmarkList.bookmarks.isEmpty {
				HStack(spacing: 12) {
					Image(systemName: "bookmark")
						.font(.title3)
						.foregroundStyle(.secondary)
						.frame(width: 40, height: 40)
						.background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
					
					VStack(alignment: .leading, spacing: 2) {
						Text("No Bookmarks Yet", comment: "Bookmark/Player List: empty bookmarks title")
							.font(.subheadline.weight(.semibold))
						Text("Open any player profile and tap the bookmark button to pin them here.", comment: "Bookmark/Player List: empty bookmarks description")
							.font(.caption)
							.foregroundStyle(.secondary)
					}
				}
				.padding(.vertical, 6)
			} else {
				ForEach(bookmarkList.bookmarks, id: \.self) { entry in
					userCell(id: entry.user, shouldAutoUpdate: shouldAutoUpdateRanks && selection == nil)
						.environment(\.location, entry.location)
				}
				.onDelete { bookmarkList.bookmarks.remove(atOffsets: $0) }
				.onMove { bookmarkList.bookmarks.move(fromOffsets: $0, toOffset: $1) }
			}
		} header: {
			Text("Bookmarks", comment: "Bookmark/Player List: section")
		} footer: {
			if !bookmarkList.bookmarks.isEmpty {
				Text(
					"Turn off automatic rank updates in the top-right menu if you have many bookmarks or hit rate limits.",
					comment: "Bookmark/Player List: bookmarks footer hint"
				)
			}
		}
		.headerProminence(.increased)
		
		Section(header: Text("Search", comment: "Bookmark/Player List: section")) {
			LookupCell(history: history)
		}
		.headerProminence(.increased)
		
		let unbookmarkedEntries = history.entries.filter { !bookmarkList.hasBookmark(for: $0.user) }
		if !unbookmarkedEntries.isEmpty {
			Section(header: Text("Recent Lookups", comment: "Bookmark/Player List: section")) {
				ForEach(unbookmarkedEntries) { entry in
					userCell(id: entry.user, shouldAutoUpdate: shouldAutoUpdateRanks && selection == nil)
						.environment(\.location, entry.location)
				}
				.onDelete { offsets in
					let idsToRemove = Set(offsets.map { unbookmarkedEntries[$0].id })
					history.entries.removeAll { idsToRemove.contains($0.id) }
				}
			}
			.headerProminence(.increased)
		}
	}
	
	private func refreshPlayers() async {
		await load { client in
			try await User.autoUpdate(for: userID, using: client)
			if !bookmarkList.bookmarks.isEmpty {
				try await client.fetchUsers(for: bookmarkList.bookmarks.map(\.id))
			}
			let unbookmarked = history.entries
				.filter { !bookmarkList.hasBookmark(for: $0.user) }
				.map { (userID: $0.user, location: $0.location) }
			if !unbookmarked.isEmpty {
				await client.backfillMissingIdentities(for: unbookmarked)
			}
		}
	}
	
	@ViewBuilder
	func userCell(id: User.ID?, shouldAutoUpdate: Bool = false) -> some View {
		let tag = SelectedBookmark(userID: id)
		UserCell(userID: id ?? userID, isSelected: $selection.equals(tag), shouldAutoUpdate: shouldAutoUpdate)
			.id(tag)
	}
}

enum SelectedBookmark: Hashable {
	case ownUser
	case other(User.ID)
	
	init(userID: User.ID?) {
		self = userID.map(Self.other) ?? .ownUser
	}
	
	var userID: User.ID? {
		switch self {
		case .ownUser:
			return nil
		case .other(let user):
			return user
		}
	}
}

#if DEBUG
struct BookmarksList_Previews: PreviewProvider {
	static var previews: some View {
		BookmarkListView(
			userID: PreviewData.userID,
			history: LookupHistory(
				entries: PreviewData.liveGameInfo.players.prefix(3)
					.map { .init(user: $0.id, location: .europe) }
			)
		)
		.withToolbar(allowLargeTitles: false)
		.environmentObject(BookmarkList(
			bookmarks: (PreviewData.pregameInfo.team.players.map(\.id) + [.init()])
				.map { .init(user: $0, location: .europe) }
		))
	}
}
#endif
