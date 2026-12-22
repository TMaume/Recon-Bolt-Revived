import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct BookmarkListView: View {
	let userID: User.ID
	@AppStorage("BookmarkListView.shouldAutoUpdateRanks")
	var shouldAutoUpdateRanks = true
	@AppStorage("BookmarkListView.isBookmarksCollapsed")
	private var isBookmarksCollapsed = false
	@AppStorage("BookmarkListView.isHistoryCollapsed")
	private var isHistoryCollapsed = false
	
	@EnvironmentObject private var bookmarkList: BookmarkList
	@StateObject var history = LookupHistory()
	@Environment(\.valorantLoad) private var load
	@Environment(\.colorScheme) private var colorScheme
	@State private var isEditing = false
	@State private var latestLookupResult: LookupHistory.Entry?
	@State private var comparingUserID: User.ID?
	
	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 20) {
				VStack(alignment: .leading, spacing: 8) {
					ReconSectionHeader("Lookup Player", systemImage: "magnifyingglass")
					
					LookupCell(history: history) { entry in
						withAnimation(.easeInOut(duration: Double(0.2))) {
							latestLookupResult = entry
						}
					}
					.padding(14)
					.frame(maxWidth: .infinity)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
					
					if let latestLookupResult {
						UserCell(
							userID: latestLookupResult.user,
							shouldAutoUpdate: shouldAutoUpdateRanks,
							usesCardSurface: true
						)
						.environment(\.location, latestLookupResult.location)
						
						if latestLookupResult.user != userID {
							Button {
								comparingUserID = latestLookupResult.user
							} label: {
								Label("Compare Head-to-Head", systemImage: "arrow.left.arrow.right")
									.font(.caption.weight(.bold))
									.foregroundStyle(Color.accentColor)
									.frame(maxWidth: .infinity)
									.padding(.vertical, 9)
									.reconSurface(radius: AppRadius.nested, colorScheme: colorScheme, accentTint: .accentColor)
							}
							.buttonStyle(.reconCardPress)
						}
					}
				}
				
				VStack(alignment: .leading, spacing: 8) {
					ReconSectionHeader("Your Account", systemImage: "person.crop.circle")
					
					UserCell(userID: userID, usesCardSurface: true)
				}
				
				bookmarksSection
				
				let unbookmarkedEntries = history.entries.filter { !bookmarkList.hasBookmark(for: $0.user) }
				if !unbookmarkedEntries.isEmpty {
					recentLookupsSection(entries: unbookmarkedEntries)
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.refreshable { await refreshPlayers() }
		.valorantLoadTask(id: bookmarkList.bookmarks) {
			guard !bookmarkList.bookmarks.isEmpty else { return }
			try await $0.fetchUsers(for: bookmarkList.bookmarks.map(\.id))
		}
		.valorantLoadTask(id: history.entries) {
			guard !history.entries.isEmpty else { return }
			let unbookmarked = history.entries
				.filter { !bookmarkList.hasBookmark(for: $0.user) }
				.map { (userID: $0.user, location: $0.location) }
			guard !unbookmarked.isEmpty else { return }
			await $0.backfillMissingIdentities(for: unbookmarked)
		}
		.toolbar {
			ToolbarItemGroup(placement: .navigationBarTrailing) {
				if !bookmarkList.bookmarks.isEmpty || !history.entries.isEmpty {
					Button(isEditing ? String(localized: "Done") : String(localized: "Edit")) {
						withAnimation(.easeInOut(duration: Double(0.2))) {
							isEditing.toggle()
						}
					}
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
		.navigationTitle(Text("Players", comment: "Bookmark/Player List: title"))
		.navigationBarTitleDisplayMode(.inline)
		.navigationDestination(
			isPresented: Binding(
				get: { comparingUserID != nil },
				set: { if !$0 { comparingUserID = nil } }
			)
		) {
			if let targetID = comparingUserID {
				HeadToHeadView(myUserID: userID, opponentUserID: targetID)
			}
		}
	}
	
	private var bookmarksSection: some View {
		VStack(alignment: .leading, spacing: 8) {
			Button {
				withAnimation(.easeInOut(duration: Double(0.2))) {
					isBookmarksCollapsed.toggle()
				}
			} label: {
				ReconSectionHeader("Bookmarks", systemImage: "bookmark.fill") {
					HStack(spacing: 6) {
						if !bookmarkList.bookmarks.isEmpty {
							Text("\(bookmarkList.bookmarks.count)")
								.font(.caption.weight(.bold).monospacedDigit())
								.foregroundStyle(.secondary)
						}
						
						Image(systemName: isBookmarksCollapsed ? "chevron.right" : "chevron.down")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.secondary)
					}
				}
				.contentShape(Rectangle())
			}
			.buttonStyle(.plain)
			
			if !isBookmarksCollapsed {
				if bookmarkList.bookmarks.isEmpty {
				HStack(spacing: 12) {
					Image(systemName: "bookmark")
						.font(.title3)
						.foregroundStyle(.secondary)
						.frame(width: 40, height: 40)
						.background(Color.primary.opacity(Double(0.06)), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
					
					VStack(alignment: .leading, spacing: 2) {
						Text("No Bookmarks Yet", comment: "Bookmark/Player List: empty bookmarks title")
							.font(.subheadline.weight(.semibold))
						Text("Open any player profile and tap the bookmark button to pin them here.", comment: "Bookmark/Player List: empty bookmarks description")
							.font(.caption)
							.foregroundStyle(.secondary)
					}
				}
				.frame(maxWidth: .infinity, alignment: .leading)
				.padding(14)
				.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
			} else {
				VStack(spacing: 10) {
					ForEach(Array(bookmarkList.bookmarks.enumerated()), id: \.element.id) { index, entry in
						HStack(spacing: 10) {
							if isEditing {
								Button {
									withAnimation {
										bookmarkList.removeBookmark(for: entry.user)
									}
								} label: {
									Image(systemName: "minus.circle.fill")
										.font(.title3)
										.foregroundStyle(Color.valorantRed)
								}
								.buttonStyle(.plain)
							}
							
							UserCell(
								userID: entry.user,
								shouldAutoUpdate: shouldAutoUpdateRanks,
								usesCardSurface: true
							)
							.environment(\.location, entry.location)
							.contextMenu {
								if entry.user != userID {
									Button {
										comparingUserID = entry.user
									} label: {
										Label("Compare Head-to-Head", systemImage: "arrow.left.arrow.right")
									}
								}
								if index > 0 {
									Button {
										bookmarkList.bookmarks.move(fromOffsets: IndexSet(integer: index), toOffset: index - 1)
									} label: {
										Label("Move Up", systemImage: "arrow.up")
									}
								}
								if index < bookmarkList.bookmarks.count - 1 {
									Button {
										bookmarkList.bookmarks.move(fromOffsets: IndexSet(integer: index), toOffset: index + 2)
									} label: {
										Label("Move Down", systemImage: "arrow.down")
									}
								}
								Button(role: .destructive) {
									bookmarkList.removeBookmark(for: entry.user)
								} label: {
									Label("Remove Bookmark", systemImage: "trash")
								}
							}
						}
					}
				}
				
				Text(
					"Turn off automatic rank updates in the top-right menu if you have many bookmarks or hit rate limits.",
					comment: "Bookmark/Player List: bookmarks footer hint"
				)
				.font(.footnote)
				.foregroundStyle(.secondary)
				.padding(.horizontal, 4)
				}
			}
		}
	}
	
	private func recentLookupsSection(entries: [LookupHistory.Entry]) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			Button {
				withAnimation(.easeInOut(duration: Double(0.2))) {
					isHistoryCollapsed.toggle()
				}
			} label: {
				ReconSectionHeader("Recent Lookups", systemImage: "clock.arrow.circlepath") {
					HStack(spacing: 6) {
						Text("\(entries.count)")
							.font(.caption.weight(.bold).monospacedDigit())
							.foregroundStyle(.secondary)
						
						Image(systemName: isHistoryCollapsed ? "chevron.right" : "chevron.down")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.secondary)
					}
				}
				.contentShape(Rectangle())
			}
			.buttonStyle(.plain)
			
			if !isHistoryCollapsed {
				VStack(spacing: 10) {
				ForEach(entries) { entry in
					HStack(spacing: 10) {
						if isEditing {
							Button {
								withAnimation {
									history.entries.removeAll { $0.id == entry.id }
								}
							} label: {
								Image(systemName: "minus.circle.fill")
									.font(.title3)
									.foregroundStyle(Color.valorantRed)
							}
							.buttonStyle(.plain)
						}
						
						UserCell(
							userID: entry.user,
							shouldAutoUpdate: shouldAutoUpdateRanks,
							usesCardSurface: true
						)
						.environment(\.location, entry.location)
						.contextMenu {
							if entry.user != userID {
								Button {
									comparingUserID = entry.user
								} label: {
									Label("Compare Head-to-Head", systemImage: "arrow.left.arrow.right")
								}
							}
							Button(role: .destructive) {
								history.entries.removeAll { $0.id == entry.id }
							} label: {
								Label("Remove from Recent", systemImage: "trash")
							}
						}
					}
				}
			}
			}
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
