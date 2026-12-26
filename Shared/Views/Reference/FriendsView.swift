import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct FriendsView: View {
	@EnvironmentObject private var rosterModel: SocialRosterModel
	@EnvironmentObject private var connectionModel: SocialConnectionModel
	@Environment(\.socialManagerRef) private var socialManager
	@EnvironmentObject private var accountManager: AccountManager
	@EnvironmentObject private var settings: AppSettings
	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons
	@Environment(\.colorScheme) private var colorScheme
	
	private static let collapsedSectionsDefaultsKey = "Social.collapsedFriendSections"
	
	private enum SectionKey {
		static let pinned = "pinned"
		static let offline = "offline"
		static let incomingRequests = "requests:incoming"
		static let outgoingRequests = "requests:outgoing"
		static func party(_ id: String) -> String { "party:\(id)" }
		static func otherGame(_ game: String) -> String { "game:\(game)" }
	}
	
	private static func loadCollapsedSections() -> Set<String> {
		Set(UserDefaults.standard.stringArray(forKey: collapsedSectionsDefaultsKey) ?? [])
	}
	
	private enum QuickFilter: String, CaseIterable, Identifiable {
		case all
		case inGame
		case online
		case requests
		
		var id: String { rawValue }
		
		var localizedTitle: String {
			switch self {
			case .all: return String(localized: "All")
			case .inGame: return String(localized: "In Game")
			case .online: return String(localized: "Online")
			case .requests: return String(localized: "Requests")
			}
		}
		
		var icon: String {
			switch self {
			case .all: return "person.2"
			case .inGame: return "gamecontroller.fill"
			case .online: return "circle.fill"
			case .requests: return "person.badge.plus"
			}
		}
	}
	
	@State private var search = ""
	@State private var debouncedSearch = ""
	@State private var quickFilter: QuickFilter = .all
	@State private var showingAddFriend = false
	@State private var friendName = ""
	@State private var friendTag = ""
	@State private var actionError: String?
	@State private var showingChanges = false
	@State private var contextChatFriend: XMPPFriend?
	@State private var contextProfileUserID: User.ID?
	@State private var contextCompareUserID: User.ID?
	@State private var editingNoteFriend: XMPPFriend?
	@State private var showingNotesManager = false
	@State private var collapsedSections: Set<String> = Self.loadCollapsedSections()
	@State private var lastSectionsKey: SectionsKey?
	@State private var cachedSections = FriendSectionsSnapshot()
	
	private struct SectionsKey: Equatable {
		var friendsRevision: Int
		var pinnedJIDs: Set<String>
		var ownPartyID: String?
		var search: String
		var quickFilter: QuickFilter
		var sortOrder: AppSettings.FriendsSortOrder
		var sortOfflineByLastSeen: Bool
	}
	
	private struct OtherGameGroup: Identifiable {
		var id: String { game }
		var game: String
		var members: [XMPPFriend]
	}
	
	private struct FriendSectionsSnapshot {
		var partyFriends: [XMPPFriend] = []
		var pinned: [XMPPFriend] = []
		var valorantPartyGroups: [PartyGroup] = []
		var incoming: [XMPPFriend] = []
		var outgoing: [XMPPFriend] = []
		var otherGameGroups: [OtherGameGroup] = []
		var offline: [XMPPFriend] = []
		var inGameCount: Int = 0
		var onlineCount: Int = 0
		var requestsCount: Int = 0
		var incomingRequestsCount: Int = 0
		
		var isEmpty: Bool {
			partyFriends.isEmpty
				&& pinned.isEmpty
				&& valorantPartyGroups.isEmpty
				&& incoming.isEmpty
				&& outgoing.isEmpty
				&& otherGameGroups.isEmpty
				&& offline.isEmpty
		}
	}
	
	private var client: ValorantClient? {
		accountManager.activeAccount?.client
	}
	
	private var sectionsKey: SectionsKey {
		SectionsKey(
			friendsRevision: rosterModel.friendsRevision,
			pinnedJIDs: rosterModel.pinnedFriendJIDs,
			ownPartyID: rosterModel.myPresence?.partyID,
			search: debouncedSearch,
			quickFilter: quickFilter,
			sortOrder: settings.friendsSortOrder,
			sortOfflineByLastSeen: settings.sortOfflineByLastSeen
		)
	}
	
	private var showOwnPartySection: Bool {
		guard trimmedSearch.isEmpty else { return false }
		switch quickFilter {
		case .all, .online:
			return true
		case .inGame:
			let ownInGame = rosterModel.myPresence?.status == .inGame || rosterModel.myPresence?.status == .pregame
			return ownInGame || !cachedSections.partyFriends.isEmpty
		case .requests:
			return false
		}
	}
	
	var body: some View {
		let currentTiers = seasons?.currentTiers()
		let isSearching = !trimmedSearch.isEmpty
		List {
			searchBar
				.listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 8, trailing: 16))
				.listRowBackground(Color.clear)
				.listRowSeparator(.hidden)
			
			quickFilterBar
				.listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 10, trailing: 0))
				.listRowBackground(Color.clear)
				.listRowSeparator(.hidden)
			
			connectionBanner
				.listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 8, trailing: 16))
				.listRowBackground(Color.clear)
				.listRowSeparator(.hidden)
			
			if !isSearching && quickFilter == .all && client != nil, let changesFeed = socialManager?.changesFeed {
				Button {
					showingChanges = true
				} label: {
					FriendListChangesEntryCard(feed: changesFeed)
				}
				.buttonStyle(.reconCardPress)
				.listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 14, trailing: 16))
				.listRowBackground(Color.clear)
				.listRowSeparator(.hidden)
			}
			
			if let ownUserID = accountManager.activeAccount?.id, showOwnPartySection {
				ownPartySection(userID: ownUserID, currentTiers: currentTiers)
			}
			
			if quickFilter == .all || quickFilter == .requests {
				friendRequestsSection(isSearching: isSearching || quickFilter == .requests)
			}
			
			if quickFilter != .requests {
				pinnedFriendsSection(currentTiers: currentTiers, isSearching: isSearching)
				
				valorantPartiesSection(currentTiers: currentTiers, isSearching: isSearching)
				
				otherGamesSection(currentTiers: currentTiers, isSearching: isSearching)
			}
			
			if quickFilter == .all {
				offlineFriendsSection(currentTiers: currentTiers, isSearching: isSearching)
			}
			
			if isSearching && cachedSections.isEmpty {
				VStack(spacing: 6) {
					Text("No Matching Friends")
						.font(.subheadline.weight(.semibold))
					Text("No friends matched \"\(trimmedSearch)\".")
						.font(.caption)
						.foregroundStyle(.secondary)
				}
				.frame(maxWidth: .infinity)
				.padding(20)
				.modifier(FriendCardRowChrome(position: .single, colorScheme: colorScheme))
				.listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 14, trailing: 16))
				.listRowBackground(Color.clear)
				.listRowSeparator(.hidden)
			} else if !isSearching && quickFilter != .all && cachedSections.isEmpty && !showOwnPartySection {
				quickFilterEmptyState
					.frame(maxWidth: .infinity)
					.padding(20)
					.modifier(FriendCardRowChrome(position: .single, colorScheme: colorScheme))
					.listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 14, trailing: 16))
					.listRowBackground(Color.clear)
					.listRowSeparator(.hidden)
			} else if rosterModel.friends.isEmpty && connectionModel.connectionState == .connected {
				Text("No friends returned on your Riot roster yet.")
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity)
					.padding(20)
					.modifier(FriendCardRowChrome(position: .single, colorScheme: colorScheme))
					.listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 14, trailing: 16))
					.listRowBackground(Color.clear)
					.listRowSeparator(.hidden)
			}
		}
		.listStyle(.plain)
		.scrollContentBackground(.hidden)
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Friends")
		.navigationBarTitleDisplayMode(.inline)
		.navigationDestination(
			isPresented: Binding(
				get: { contextChatFriend != nil },
				set: { if !$0 { contextChatFriend = nil } }
			)
		) {
			if let friend = contextChatFriend {
				ChatView(friend: friend)
			}
		}
		.navigationDestination(
			isPresented: Binding(
				get: { contextProfileUserID != nil },
				set: { if !$0 { contextProfileUserID = nil } }
			)
		) {
			if let userID = contextProfileUserID {
				MatchListView(userID: userID)
			}
		}
		.navigationDestination(
			isPresented: Binding(
				get: { contextCompareUserID != nil },
				set: { if !$0 { contextCompareUserID = nil } }
			)
		) {
			if let targetID = contextCompareUserID, let ownID = accountManager.activeAccount?.id {
				HeadToHeadView(myUserID: ownID, opponentUserID: targetID)
			}
		}
		.navigationDestination(isPresented: $showingChanges) {
			makeFriendListChangesView()
		}
		.toolbar {
			friendsToolbar
		}
		.refreshable {
			if let client {
				await socialManager?.refreshNow(using: client)
			}
		}
		.task(id: accountManager.activeAccount?.id) {
			await socialManager?.connectIfNeeded(using: client)
		}
		.task(id: search) {
			if search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
				debouncedSearch = ""
				return
			}
			try? await Task.sleep(nanoseconds: 100_000_000)
			guard !Task.isCancelled else { return }
			debouncedSearch = search
		}
		.task(id: sectionsKey) {
			await recomputeSections(for: sectionsKey)
		}
		.alert("Add Friend", isPresented: $showingAddFriend) {
			TextField("Game Name", text: $friendName)
			TextField("Tag Line (without #)", text: $friendTag)
			Button("Send Request") {
				let name = friendName.trimmingCharacters(in: .whitespacesAndNewlines)
				let tag = friendTag.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "#", with: "")
				guard !name.isEmpty, !tag.isEmpty else { return }
				Task {
					do {
						try await socialManager?.addFriend(gameName: name, tagLine: tag)
					} catch {
						actionError = error.localizedDescription
					}
				}
			}
			Button("Cancel", role: .cancel) {}
		}
		.alert("Social Error", isPresented: Binding(
			get: { actionError != nil },
			set: { if !$0 { actionError = nil } }
		)) {
			Button("OK", role: .cancel) {}
		} message: {
			if let actionError {
				Text(actionError)
			}
		}
		.sheet(item: $editingNoteFriend) { friend in
			FriendNoteEditorSheet(friend: friend)
		}
		.sheet(isPresented: $showingNotesManager) {
			FriendNotesManagerSheet()
		}
	}
	
	private func makeFriendListChangesView() -> FriendListChangesView {
		let activeClient = client
		let manager = socialManager
		return FriendListChangesView(
			feed: manager?.changesFeed ?? FriendChangesFeedModel(),
			onRefresh: activeClient.map { c in { await manager?.refreshNow(using: c) } },
			onClear: { manager?.clearChangeEvents() }
		)
	}
	
	// MARK: - Toolbar
	
	@ToolbarContentBuilder
	private var friendsToolbar: some ToolbarContent {
		ToolbarItemGroup(placement: .navigationBarTrailing) {
			Button {
				friendName = ""
				friendTag = ""
				showingAddFriend = true
			} label: {
				Image(systemName: "person.badge.plus")
					.foregroundStyle(.tint)
			}
			.disabled(connectionModel.connectionState != .connected)
			
			Menu {
				Menu {
					Picker("Sort By", selection: $settings.friendsSortOrder) {
						ForEach(AppSettings.FriendsSortOrder.allCases, id: \.self) { order in
							Label(order.title, systemImage: order.icon)
								.tag(order)
						}
					}
				} label: {
					Label("Sort: \(settings.friendsSortOrder.shortTitle)", systemImage: "arrow.up.arrow.down")
				}
				
				Toggle(isOn: $settings.openProfileDirectly) {
					Label("Open Profile Directly", systemImage: "person.crop.circle")
				}
				
				Divider()
				
				let activeKeys = activeCollapsibleSectionKeys
				if !activeKeys.isEmpty && trimmedSearch.isEmpty {
					let expandAll = activeKeys.contains { collapsedSections.contains($0) }
					Button {
						toggleAllCollapsibleSections()
					} label: {
						Label(
							expandAll ? String(localized: "Expand All Sections") : String(localized: "Collapse All Sections"),
							systemImage: expandAll ? "rectangle.expand.vertical" : "rectangle.compress.vertical"
						)
					}
					
					Divider()
				}
				
				if let client {
					Button {
						Task { await socialManager?.refreshNow(using: client) }
					} label: {
						Label("Refresh Friends", systemImage: "arrow.clockwise")
					}
					
					Button {
						Task { await socialManager?.reconnect(using: client, clearExisting: false) }
					} label: {
						Label("Reconnect Chat", systemImage: "wifi")
					}
				}
				
				Button {
					showingNotesManager = true
				} label: {
					Label("Friend Notes", systemImage: "note.text")
				}
				
				Button {
					showingChanges = true
				} label: {
					Label("Friend List Changes", systemImage: "person.badge.clock")
				}
			} label: {
				Image(systemName: "ellipsis")
					.foregroundStyle(Color.primary)
			}
		}
	}
	
	// MARK: - Search & Connection State
	
	private var searchBar: some View {
		HStack(spacing: 8) {
			Image(systemName: "magnifyingglass")
				.font(.subheadline)
				.foregroundStyle(.secondary)
			
			TextField("Search friends", text: $search)
				.textInputAutocapitalization(.never)
				.autocorrectionDisabled()
			
			if !search.isEmpty {
				Button {
					search = ""
					debouncedSearch = ""
				} label: {
					Image(systemName: "xmark.circle.fill")
						.foregroundStyle(.secondary)
				}
				.buttonStyle(.plain)
			}
		}
		.padding(.horizontal, 12)
		.padding(.vertical, 10)
		.background(Color.secondaryGroupedBackground, in: Capsule())
		.overlay {
			Capsule()
				.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.75)
		}
	}
	
	private var quickFilterBar: some View {
		ScrollView(.horizontal, showsIndicators: false) {
			HStack(spacing: 8) {
				ForEach(QuickFilter.allCases) { filter in
					quickFilterPill(filter)
				}
			}
			.padding(.horizontal, 16)
		}
	}
	
	private func quickFilterPill(_ filter: QuickFilter) -> some View {
		let isSelected = quickFilter == filter
		let count = quickFilterCount(for: filter)
		let hasIncomingHighlight = filter == .requests && cachedSections.incomingRequestsCount > 0 && !isSelected
		
		return Button {
			withAnimation(.spring(response: Double(0.24), dampingFraction: Double(0.84))) {
				quickFilter = filter
			}
		} label: {
			HStack(spacing: 6) {
				if filter == .online {
					Circle()
						.fill(isSelected ? Color.white : Color.valorantPositive)
						.frame(width: 6, height: 6)
				} else if filter == .inGame {
					Circle()
						.fill(isSelected ? Color.white : Color.valorantBlue)
						.frame(width: 6, height: 6)
				} else if hasIncomingHighlight {
					Circle()
						.fill(Color.orange)
						.frame(width: 6, height: 6)
				} else {
					Image(systemName: filter.icon)
						.font(.caption2.weight(.bold))
				}
				
				Text(filter.localizedTitle)
					.font(.caption.weight(.semibold))
					.lineLimit(1)
				
				if let count, count > 0 {
					Text("\(count)")
						.font(.caption2.weight(.bold).monospacedDigit())
						.padding(.horizontal, 5)
						.padding(.vertical, 1)
						.background(
							isSelected
								? Color.white.opacity(Double(0.24))
								: (hasIncomingHighlight ? Color.orange.opacity(Double(0.18)) : Color.tertiaryGroupedBackground),
							in: Capsule()
						)
				}
			}
			.foregroundStyle(isSelected ? Color.white : (hasIncomingHighlight ? Color.orange : Color.primary))
			.padding(.horizontal, 12)
			.padding(.vertical, 7)
			.background {
				if isSelected {
					Capsule().fill(.tint)
				} else {
					Capsule().fill(Color.secondaryGroupedBackground)
				}
			}
			.overlay {
				if !isSelected {
					Capsule()
						.strokeBorder(
							hasIncomingHighlight ? Color.orange.opacity(Double(0.45)) : Color.cardBorder(for: colorScheme),
							lineWidth: 0.75
						)
				}
			}
		}
		.buttonStyle(.reconCardPress)
	}
	
	private func quickFilterCount(for filter: QuickFilter) -> Int? {
		switch filter {
		case .all: return nil
		case .inGame: return cachedSections.inGameCount
		case .online: return cachedSections.onlineCount
		case .requests: return cachedSections.requestsCount
		}
	}
	
	@ViewBuilder
	private var quickFilterEmptyState: some View {
		VStack(spacing: 6) {
			switch quickFilter {
			case .inGame:
				Text("No friends currently in game.")
					.font(.subheadline)
					.foregroundStyle(.secondary)
			case .online:
				Text("No friends currently online.")
					.font(.subheadline)
					.foregroundStyle(.secondary)
			case .requests:
				Text("No pending friend requests.")
					.font(.subheadline)
					.foregroundStyle(.secondary)
			case .all:
				EmptyView()
			}
		}
	}
	
	@ViewBuilder
	private var connectionBanner: some View {
		if case .failed(let message) = connectionModel.connectionState {
			HStack(spacing: 12) {
				Image(systemName: "exclamationmark.triangle.fill")
					.foregroundStyle(Color.valorantRed)
				VStack(alignment: .leading, spacing: 2) {
					Text("Chat Connection Failed")
						.font(.subheadline.weight(.semibold))
					Text(message)
						.font(.caption)
						.foregroundStyle(.secondary)
						.lineLimit(2)
				}
				Spacer()
				if let client {
					Button("Retry") {
						Task { await socialManager?.reconnect(using: client, clearExisting: false) }
					}
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.tint)
				}
			}
			.padding(14)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		} else if client == nil {
			Text("Sign in to view friends")
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.frame(maxWidth: .infinity, alignment: .leading)
				.padding(14)
				.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		} else if rosterModel.friends.isEmpty && connectionModel.connectionState == .connecting {
			HStack(spacing: 10) {
				ProgressView()
					.controlSize(.small)
				Text("Connecting to Riot Chat...")
					.font(.subheadline)
					.foregroundStyle(.secondary)
			}
			.padding(14)
			.frame(maxWidth: .infinity, alignment: .leading)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		} else if connectionModel.isRefreshing {
			HStack(spacing: 8) {
				ProgressView()
					.controlSize(.small)
				Text("Refreshing roster...")
					.font(.caption)
					.foregroundStyle(.secondary)
			}
			.padding(.horizontal, 4)
		}
	}
	
	// MARK: - Collapsible Sections
	
	private func isSectionCollapsed(_ key: String, isSearching: Bool) -> Bool {
		!isSearching && collapsedSections.contains(key)
	}
	
	private func toggleSection(_ key: String) {
		withAnimation(.easeInOut(duration: Double(0.18))) {
			if !collapsedSections.insert(key).inserted {
				collapsedSections.remove(key)
			}
		}
		UserDefaults.standard.set(Array(collapsedSections), forKey: Self.collapsedSectionsDefaultsKey)
	}
	
	private var activeCollapsibleSectionKeys: [String] {
		var keys: [String] = []
		if !cachedSections.pinned.isEmpty {
			keys.append(SectionKey.pinned)
		}
		for group in cachedSections.otherGameGroups {
			keys.append(SectionKey.otherGame(group.game))
		}
		if !cachedSections.offline.isEmpty {
			keys.append(SectionKey.offline)
		}
		if !cachedSections.incoming.isEmpty {
			keys.append(SectionKey.incomingRequests)
		}
		if !cachedSections.outgoing.isEmpty {
			keys.append(SectionKey.outgoingRequests)
		}
		return keys
	}
	
	private func toggleAllCollapsibleSections() {
		let activeKeys = activeCollapsibleSectionKeys
		guard !activeKeys.isEmpty else { return }
		let shouldExpand = activeKeys.contains { collapsedSections.contains($0) }
		withAnimation(.easeInOut(duration: Double(0.18))) {
			if shouldExpand {
				collapsedSections.subtract(activeKeys)
			} else {
				collapsedSections.formUnion(activeKeys)
			}
		}
		UserDefaults.standard.set(Array(collapsedSections), forKey: Self.collapsedSectionsDefaultsKey)
	}
	
	@ViewBuilder
	private func collapsibleFriendSection<Content: View>(
		key: String,
		title: String,
		isSearching: Bool,
		@ViewBuilder content: () -> Content
	) -> some View {
		let collapsed = isSectionCollapsed(key, isSearching: isSearching)
		Section {
			if !collapsed {
				content()
			}
		} header: {
			CollapsibleSectionHeader(
				title: title,
				isCollapsed: collapsed,
				isForcedExpanded: isSearching,
				onToggle: { toggleSection(key) }
			)
			.equatable()
			.textCase(nil)
			.padding(.horizontal, 16)
			.padding(.top, 4)
			.padding(.bottom, collapsed ? 4 : 6)
			.background(Color.groupedBackground)
			.listRowInsets(EdgeInsets())
		}
	}
	
	private func cardRowPosition(index: Int, count: Int) -> CardRowPosition {
		if count <= 1 { return .single }
		if index == 0 { return .top }
		if index == count - 1 { return .bottom }
		return .middle
	}
	
	@ViewBuilder
	private func friendCardRows(
		_ list: [XMPPFriend],
		currentTiers: CompetitiveTier.Collection?,
		hasTrailingRow: Bool = false
	) -> some View {
		let totalCount = list.count + (hasTrailingRow ? 1 : 0)
		ForEach(Array(list.enumerated()), id: \.element.id) { index, friend in
			let position = cardRowPosition(index: index, count: totalCount)
			friendPartyRow(friend, isOfflineStyle: friend.status == .offline, currentTiers: currentTiers)
				.modifier(FriendCardRowChrome(
					position: position,
					colorScheme: colorScheme,
					dividerLeadingInset: friend.playerCardID == nil ? 14 : 72
				))
				.listRowInsets(EdgeInsets(
					top: 0,
					leading: 16,
					bottom: (position == .bottom || position == .single) ? 14 : 0,
					trailing: 16
				))
				.listRowBackground(Color.clear)
				.listRowSeparator(.hidden)
		}
	}
	
	@ViewBuilder
	private func friendRequestRows(_ list: [XMPPFriend], isIncoming: Bool) -> some View {
		let totalCount = list.count
		ForEach(Array(list.enumerated()), id: \.element.id) { index, friend in
			let position = cardRowPosition(index: index, count: totalCount)
			friendRequestRow(friend, isIncoming: isIncoming)
				.modifier(FriendCardRowChrome(
					position: position,
					colorScheme: colorScheme,
					dividerLeadingInset: 70
				))
				.listRowInsets(EdgeInsets(
					top: 0,
					leading: 16,
					bottom: (position == .bottom || position == .single) ? 14 : 0,
					trailing: 16
				))
				.listRowBackground(Color.clear)
				.listRowSeparator(.hidden)
		}
	}
	
	// MARK: - Sections Snapshot
	
	private func recomputeSections(for key: SectionsKey) async {
		guard lastSectionsKey != key else { return }
		let friendsSnapshot = rosterModel.friends
		let pinnedJIDs = key.pinnedJIDs
		let snapshot: FriendSectionsSnapshot
		if friendsSnapshot.count > 40 {
			snapshot = await Task.detached(priority: .userInitiated) {
				Self.buildSectionsSnapshot(friends: friendsSnapshot, pinnedJIDs: pinnedJIDs, key: key)
			}.value
			guard !Task.isCancelled else { return }
		} else {
			snapshot = Self.buildSectionsSnapshot(friends: friendsSnapshot, pinnedJIDs: pinnedJIDs, key: key)
		}
		lastSectionsKey = key
		cachedSections = snapshot
	}
	
	private nonisolated static func buildSectionsSnapshot(
		friends: [XMPPFriend],
		pinnedJIDs: Set<String>,
		key: SectionsKey
	) -> FriendSectionsSnapshot {
		let query = key.search.isEmpty ? "" : key.search.trimmingCharacters(in: .whitespacesAndNewlines)
		let rawOwnPartyID = key.ownPartyID
		let effectiveOwnPartyID = query.isEmpty ? rawOwnPartyID : nil
		
		var partyFriends: [XMPPFriend] = []
		var pinned: [XMPPFriend] = []
		var valorantBuckets: [String: [XMPPFriend]] = [:]
		var incoming: [XMPPFriend] = []
		var outgoing: [XMPPFriend] = []
		var otherBuckets: [String: [XMPPFriend]] = [:]
		var offline: [XMPPFriend] = []
		var inGameCount = 0
		var onlineCount = 0
		var incomingRequestsCount = 0
		var requestsCount = 0
		
		for friend in friends {
			if friend.isIncomingRequest {
				incomingRequestsCount += 1
				requestsCount += 1
			} else if friend.isOutgoingRequest {
				requestsCount += 1
			} else if friend.status != .offline {
				onlineCount += 1
				if friend.status == .inGame || friend.status == .pregame {
					inGameCount += 1
				}
			}
			
			let matches = matchesSearch(friend, query: query)
			if friend.isIncomingRequest {
				if matches && (key.quickFilter == .all || key.quickFilter == .requests) {
					incoming.append(friend)
				}
				continue
			}
			if friend.isOutgoingRequest {
				if matches && (key.quickFilter == .all || key.quickFilter == .requests) {
					outgoing.append(friend)
				}
				continue
			}
			
			if key.quickFilter == .requests {
				continue
			}
			if key.quickFilter == .inGame && !(friend.status == .inGame || friend.status == .pregame) {
				continue
			}
			if key.quickFilter == .online && friend.status == .offline {
				continue
			}
			
			let inEffectiveOwnParty = (effectiveOwnPartyID != nil && friend.status != .offline && friend.partyID == effectiveOwnPartyID)
			if inEffectiveOwnParty {
				partyFriends.append(friend)
			}
			
			guard matches else { continue }
			
			if pinnedJIDs.contains(friend.jid) {
				if !inEffectiveOwnParty {
					pinned.append(friend)
				}
				continue
			}
			
			if friend.status == .offline {
				offline.append(friend)
			} else if friend.gameTitle == "VALORANT" {
				if let rawOwnPartyID, friend.partyID == rawOwnPartyID {
					continue
				}
				let bucketKey = friend.partyID ?? "solo:\(friend.jid)"
				valorantBuckets[bucketKey, default: []].append(friend)
			} else {
				otherBuckets[friend.gameTitle ?? String(localized: "Online"), default: []].append(friend)
			}
		}
		
		pinned.sort { lhs, rhs in
			let lhsOffline = lhs.status == .offline
			let rhsOffline = rhs.status == .offline
			if lhsOffline != rhsOffline {
				return !lhsOffline
			}
			return compareFriends(lhs, rhs, isOffline: lhsOffline, sortOrder: key.sortOrder, sortOfflineByLastSeen: key.sortOfflineByLastSeen)
		}
		
		let partyGroups: [PartyGroup] = valorantBuckets.compactMap { bucketKey, members in
			let sortedMembers = members.sorted { lhs, rhs in
				if key.sortOrder == .defaultOrder, lhs.isPartyOwner != rhs.isPartyOwner {
					return lhs.isPartyOwner
				}
				return compareFriends(lhs, rhs, isOffline: false, sortOrder: key.sortOrder, sortOfflineByLastSeen: key.sortOfflineByLastSeen)
			}
			guard let sample = sortedMembers.first else { return nil }
			let totalSize = max(sortedMembers.count, sample.partySize ?? sortedMembers.count)
			let maxSize = max(totalSize, sample.maxPartySize ?? 5)
			let title: String
			if sample.partyID != nil || totalSize > 1 || (sample.maxPartySize ?? 0) > 1 {
				title = String(localized: "Party — \(totalSize)/\(maxSize)")
			} else if sample.status == .inGame {
				title = String(localized: "In Game")
			} else if sample.status == .pregame {
				title = String(localized: "Agent Select")
			} else {
				title = String(localized: "Party — \(totalSize)/\(maxSize)")
			}
			return PartyGroup(
				id: bucketKey,
				headerTitle: title,
				members: sortedMembers,
				totalSize: totalSize,
				maxSize: maxSize,
				topSortRank: sortedMembers.map(\.status).min() ?? .online,
				leadFriend: sample
			)
		}
		.sorted { lhs, rhs in
			switch key.sortOrder {
			case .alphabeticalAsc:
				return XMPPFriend.compareNames(lhs.leadFriend, rhs.leadFriend)
			case .alphabeticalDesc:
				return XMPPFriend.compareNames(rhs.leadFriend, lhs.leadFriend)
			case .rank:
				let lRank = lhs.members.compactMap(\.competitiveTier).max() ?? -1
				let rRank = rhs.members.compactMap(\.competitiveTier).max() ?? -1
				if lRank != rRank { return lRank > rRank }
			case .level:
				let lLevel = lhs.members.compactMap(\.accountLevel).max() ?? -1
				let rLevel = rhs.members.compactMap(\.accountLevel).max() ?? -1
				if lLevel != rLevel { return lLevel > rLevel }
			case .defaultOrder, .lastSeen:
				break
			}
			if lhs.topSortRank != rhs.topSortRank {
				return lhs.topSortRank < rhs.topSortRank
			}
			if lhs.totalSize != rhs.totalSize {
				return lhs.totalSize > rhs.totalSize
			}
			return XMPPFriend.compareNames(lhs.leadFriend, rhs.leadFriend)
		}
		
		let otherGameGroups: [OtherGameGroup] = otherBuckets.keys.sorted().map { game in
			let sorted = (otherBuckets[game] ?? []).sorted {
				compareFriends($0, $1, isOffline: false, sortOrder: key.sortOrder, sortOfflineByLastSeen: key.sortOfflineByLastSeen)
			}
			return OtherGameGroup(game: game, members: sorted)
		}
		
		incoming.sort(by: XMPPFriend.compareNames)
		outgoing.sort(by: XMPPFriend.compareNames)
		offline.sort {
			compareFriends($0, $1, isOffline: true, sortOrder: key.sortOrder, sortOfflineByLastSeen: key.sortOfflineByLastSeen)
		}
		
		return FriendSectionsSnapshot(
			partyFriends: partyFriends,
			pinned: pinned,
			valorantPartyGroups: partyGroups,
			incoming: incoming,
			outgoing: outgoing,
			otherGameGroups: otherGameGroups,
			offline: offline,
			inGameCount: inGameCount,
			onlineCount: onlineCount,
			requestsCount: requestsCount,
			incomingRequestsCount: incomingRequestsCount
		)
	}
	
	// MARK: - Your Party
	
	@ViewBuilder
	private func ownPartySection(userID: User.ID, currentTiers: CompetitiveTier.Collection?) -> some View {
		let partyFriends = cachedSections.partyFriends
		let size = rosterModel.myPresence?.partySize ?? (1 + partyFriends.count)
		let maxSize = rosterModel.myPresence?.maxPartySize ?? 5
		
		let totalCount = 1 + partyFriends.count
		Section {
			let ownPosition = cardRowPosition(index: 0, count: totalCount)
			OwnPartyMemberRow(userID: userID, presence: rosterModel.myPresence, assets: assets, streamerMode: settings.streamerMode)
				.modifier(FriendCardRowChrome(position: ownPosition, colorScheme: colorScheme, dividerLeadingInset: 72))
				.listRowInsets(EdgeInsets(
					top: 0,
					leading: 16,
					bottom: (ownPosition == .bottom || ownPosition == .single) ? 14 : 0,
					trailing: 16
				))
				.listRowBackground(Color.clear)
				.listRowSeparator(.hidden)
			
			ForEach(Array(partyFriends.enumerated()), id: \.element.id) { index, member in
				let position = cardRowPosition(index: index + 1, count: totalCount)
				friendPartyRow(member, isOfflineStyle: false, currentTiers: currentTiers)
					.modifier(FriendCardRowChrome(
						position: position,
						colorScheme: colorScheme,
						dividerLeadingInset: member.playerCardID == nil ? 14 : 72
					))
					.listRowInsets(EdgeInsets(
						top: 0,
						leading: 16,
						bottom: (position == .bottom || position == .single) ? 14 : 0,
						trailing: 16
					))
					.listRowBackground(Color.clear)
					.listRowSeparator(.hidden)
			}
		} header: {
			Text("Your Party — \(size)/\(maxSize)")
				.font(.subheadline.weight(.medium))
				.foregroundStyle(.secondary)
				.textCase(nil)
				.padding(.horizontal, 20)
				.padding(.top, 4)
				.padding(.bottom, 6)
				.frame(maxWidth: .infinity, alignment: .leading)
				.background(Color.groupedBackground)
				.listRowInsets(EdgeInsets())
		}
	}
	
	// MARK: - Pinned Friends
	
	@ViewBuilder
	private func pinnedFriendsSection(currentTiers: CompetitiveTier.Collection?, isSearching: Bool) -> some View {
		let pinned = cachedSections.pinned
		if !pinned.isEmpty {
			collapsibleFriendSection(
				key: SectionKey.pinned,
				title: String(localized: "Pinned — \(pinned.count)"),
				isSearching: isSearching
			) {
				friendCardRows(pinned, currentTiers: currentTiers)
			}
		}
	}
	
	// MARK: - VALORANT Parties
	
	private struct PartyGroup: Identifiable {
		var id: String
		var headerTitle: String
		var members: [XMPPFriend]
		var totalSize: Int
		var maxSize: Int
		var topSortRank: XMPPFriendStatus
		var leadFriend: XMPPFriend
	}
	
	@ViewBuilder
	private func valorantPartiesSection(currentTiers: CompetitiveTier.Collection?, isSearching: Bool) -> some View {
		ForEach(cachedSections.valorantPartyGroups) { group in
			let hiddenCount = group.totalSize - group.members.count
			collapsibleFriendSection(
				key: SectionKey.party(group.id),
				title: group.headerTitle,
				isSearching: isSearching
			) {
				friendCardRows(group.members, currentTiers: currentTiers, hasTrailingRow: hiddenCount > 0)
				
				if hiddenCount > 0 {
					let position: CardRowPosition = group.members.isEmpty ? .single : .bottom
					HStack {
						Text("+ \(hiddenCount) more")
							.font(.subheadline)
							.foregroundStyle(.secondary)
						Spacer()
					}
					.padding(.horizontal, 14)
					.padding(.vertical, 12)
					.modifier(FriendCardRowChrome(position: position, colorScheme: colorScheme))
					.listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 14, trailing: 16))
					.listRowBackground(Color.clear)
					.listRowSeparator(.hidden)
				}
			}
		}
	}
	
	// MARK: - Friend Requests
	
	@ViewBuilder
	private func friendRequestsSection(isSearching: Bool) -> some View {
		let incoming = cachedSections.incoming
		let outgoing = cachedSections.outgoing
		
		if !incoming.isEmpty {
			collapsibleFriendSection(
				key: SectionKey.incomingRequests,
				title: String(localized: "Incoming Requests — \(incoming.count)"),
				isSearching: isSearching
			) {
				friendRequestRows(incoming, isIncoming: true)
			}
		}
		
		if !outgoing.isEmpty {
			collapsibleFriendSection(
				key: SectionKey.outgoingRequests,
				title: String(localized: "Outgoing Requests — \(outgoing.count)"),
				isSearching: isSearching
			) {
				friendRequestRows(outgoing, isIncoming: false)
			}
		}
	}
	
	private func friendRequestRow(_ friend: XMPPFriend, isIncoming: Bool) -> some View {
		let profileID = friend.resolvedUserID
		
		return HStack(spacing: 12) {
			Button {
				if let profileID {
					contextProfileUserID = profileID
				}
			} label: {
				HStack(spacing: 12) {
					requestAvatar(friend, isIncoming: isIncoming)
					
					VStack(alignment: .leading, spacing: 3) {
						HStack(spacing: 4) {
							FriendNameTitleView(friend: friend, isPinned: false, streamerMode: settings.streamerMode)
							if profileID != nil {
								Image(systemName: "chevron.right")
									.font(.caption2.weight(.semibold))
									.foregroundStyle(.tertiary)
							}
						}
						Text(isIncoming ? LocalizedStringKey("Incoming Friend Request") : LocalizedStringKey("Outgoing Request · Pending"))
							.font(.caption)
							.foregroundStyle(.secondary)
							.lineLimit(1)
					}
					
					Spacer(minLength: 4)
				}
				.contentShape(Rectangle())
			}
			.buttonStyle(.plain)
			.disabled(profileID == nil)
			
			if isIncoming {
				AsyncButton {
					do {
						try await socialManager?.acceptFriend(friend)
					} catch {
						actionError = error.localizedDescription
					}
				} label: {
					Image(systemName: "checkmark.circle.fill")
						.font(.title2)
						.foregroundStyle(Color.valorantPositive)
				}
				.buttonStyle(.plain)
				.accessibilityLabel("Accept Friend Request")
				
				AsyncButton {
					do {
						try await socialManager?.removeFriend(friend)
					} catch {
						actionError = error.localizedDescription
					}
				} label: {
					Image(systemName: "xmark.circle.fill")
						.font(.title2)
						.foregroundStyle(Color.valorantRed)
				}
				.buttonStyle(.plain)
				.accessibilityLabel("Decline Friend Request")
			} else {
				AsyncButton {
					do {
						try await socialManager?.removeFriend(friend)
					} catch {
						actionError = error.localizedDescription
					}
				} label: {
					Text("Cancel")
						.font(.caption.weight(.semibold))
						.foregroundStyle(Color.valorantRed)
						.padding(.horizontal, 10)
						.padding(.vertical, 6)
						.background(Color.tertiaryGroupedBackground, in: Capsule())
				}
				.buttonStyle(.plain)
			}
		}
		.padding(.horizontal, 14)
		.padding(.vertical, 12)
		.contextMenu {
			if let profileID {
				Button {
					contextProfileUserID = profileID
				} label: {
					Label("Open Profile", systemImage: "person.crop.circle")
				}
			}
			
			if isIncoming {
				Button {
					Task {
						do {
							try await socialManager?.acceptFriend(friend)
						} catch {
							actionError = error.localizedDescription
						}
					}
				} label: {
					Label("Accept Request", systemImage: "checkmark.circle")
				}
				
				Button(role: .destructive) {
					Task {
						do {
							try await socialManager?.removeFriend(friend)
						} catch {
							actionError = error.localizedDescription
						}
					}
				} label: {
					Label("Decline Request", systemImage: "xmark.circle")
				}
			} else {
				Button(role: .destructive) {
					Task {
						do {
							try await socialManager?.removeFriend(friend)
						} catch {
							actionError = error.localizedDescription
						}
					}
				} label: {
					Label("Cancel Request", systemImage: "xmark.circle")
				}
			}
		}
	}
	
	@ViewBuilder
	private func requestAvatar(_ friend: XMPPFriend, isIncoming: Bool) -> some View {
		if let cardID = friend.playerCardID {
			PlayerCardImage.small(cardID)
				.frame(width: 44, height: 44)
				.background(Color.tertiaryGroupedBackground)
				.clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
		} else {
			ZStack {
				RoundedRectangle(cornerRadius: 10, style: .continuous)
					.fill(Color.tertiaryGroupedBackground)
					.frame(width: 44, height: 44)
				Image(systemName: isIncoming ? "person.badge.plus" : "paperplane.fill")
					.font(.system(size: 17, weight: .semibold))
					.foregroundStyle(isIncoming ? Color.accentColor : Color.secondary)
			}
		}
	}
	
	// MARK: - Other Games
	
	@ViewBuilder
	private func otherGamesSection(currentTiers: CompetitiveTier.Collection?, isSearching: Bool) -> some View {
		ForEach(cachedSections.otherGameGroups) { group in
			collapsibleFriendSection(
				key: SectionKey.otherGame(group.game),
				title: String(localized: "\(group.game) — \(group.members.count)"),
				isSearching: isSearching
			) {
				friendCardRows(group.members, currentTiers: currentTiers)
			}
		}
	}
	
	// MARK: - Offline Friends
	
	@ViewBuilder
	private func offlineFriendsSection(currentTiers: CompetitiveTier.Collection?, isSearching: Bool) -> some View {
		let offline = cachedSections.offline
		if !offline.isEmpty {
			collapsibleFriendSection(
				key: SectionKey.offline,
				title: String(localized: "Offline — \(offline.count)"),
				isSearching: isSearching
			) {
				friendCardRows(offline, currentTiers: currentTiers)
			}
		}
	}
	
	// MARK: - Sorting
	
	private nonisolated static func compareFriends(
		_ lhs: XMPPFriend,
		_ rhs: XMPPFriend,
		isOffline: Bool,
		sortOrder: AppSettings.FriendsSortOrder,
		sortOfflineByLastSeen: Bool
	) -> Bool {
		let tieBreak: () -> Bool = {
			if isOffline {
				return compareByLastOnlineOrName(lhs, rhs)
			}
			if lhs.status != rhs.status {
				return lhs.status < rhs.status
			}
			return XMPPFriend.compareNames(lhs, rhs)
		}
		
		switch sortOrder {
		case .defaultOrder:
			if isOffline {
				return sortOfflineByLastSeen
					? compareByLastOnlineOrName(lhs, rhs)
					: XMPPFriend.compareNames(lhs, rhs)
			}
			if lhs.status != rhs.status { return lhs.status < rhs.status }
			return XMPPFriend.compareNames(lhs, rhs)
		case .alphabeticalAsc:
			return XMPPFriend.compareNames(lhs, rhs)
		case .alphabeticalDesc:
			return XMPPFriend.compareNames(rhs, lhs)
		case .lastSeen:
			return tieBreak()
		case .rank:
			let lRank = lhs.competitiveTier ?? -1
			let rRank = rhs.competitiveTier ?? -1
			if lRank != rRank { return lRank > rRank }
			return tieBreak()
		case .level:
			let lLevel = lhs.accountLevel ?? -1
			let rLevel = rhs.accountLevel ?? -1
			if lLevel != rLevel { return lLevel > rLevel }
			return tieBreak()
		}
	}
	
	private nonisolated static func compareByLastOnlineOrName(_ lhs: XMPPFriend, _ rhs: XMPPFriend) -> Bool {
		switch (lhs.lastOnline, rhs.lastOnline) {
		case let (.some(l), .some(r)) where l != r:
			return l > r
		case (.some, .none):
			return true
		case (.none, .some):
			return false
		default:
			return XMPPFriend.compareNames(lhs, rhs)
		}
	}
	
	// MARK: - Friend Card Row
	
	private func friendPartyRow(
		_ friend: XMPPFriend,
		isOfflineStyle: Bool = false,
		currentTiers: CompetitiveTier.Collection?
	) -> some View {
		let unreadCount = rosterModel.unreadByJID[friend.jid] ?? 0
		let isPinned = rosterModel.isPinned(friend)
		let openProfileDirectly = settings.openProfileDirectly && unreadCount == 0 && friend.resolvedUserID != nil
		let matchDetail = matchDetailLine(for: friend)
		let tierIcon = friend.competitiveTier.flatMap { $0 >= 3 ? currentTiers?.tier($0)?.icon : nil }
		
		return FriendCardRowView(
			friend: friend,
			isOfflineStyle: isOfflineStyle,
			isPinned: isPinned,
			unreadCount: unreadCount,
			openProfileDirectly: openProfileDirectly,
			streamerMode: settings.streamerMode,
			matchDetail: matchDetail,
			tierIcon: tierIcon,
			onPrimaryTap: {
				if openProfileDirectly, let profileID = friend.resolvedUserID {
					contextProfileUserID = profileID
				} else {
					contextChatFriend = friend
				}
			},
			onTogglePin: {
				withAnimation {
					socialManager?.togglePinned(jid: friend.jid)
				}
			},
			onOpenChat: {
				contextChatFriend = friend
			},
			onOpenProfile: {
				if let profileID = friend.resolvedUserID {
					contextProfileUserID = profileID
				}
			},
			onCompare: {
				if let profileID = friend.resolvedUserID {
					contextCompareUserID = profileID
				}
			},
			onEditNote: {
				editingNoteFriend = friend
			},
			onRemove: {
				Task {
					do {
						try await socialManager?.removeFriend(friend)
					} catch {
						actionError = error.localizedDescription
					}
				}
			}
		)
		.equatable()
	}
	
	private func matchDetailLine(for friend: XMPPFriend) -> String? {
		guard friend.status == .inGame || friend.status == .pregame else {
			return nil
		}
		var parts: [String] = []
		if friend.provisioningFlow == "CustomGame" {
			parts.append(String(localized: "Custom"))
		} else if let q = friend.queueID, !q.isEmpty {
			let qName = assets?.queues[QueueID(q)]?.name ?? formattedQueueName(q)
			parts.append(qName)
		}
		if let path = friend.mapPath, !path.isEmpty {
			let mapName = resolvedMapName(path)
			parts.append(mapName)
		}
		return parts.isEmpty ? nil : parts.joined(separator: "  ·  ")
	}
	
	private func resolvedMapName(_ path: String) -> String {
		if let match = assets?.mapInfo(for: path) {
			return match.displayName
		}
		let segment = path.split(separator: "/").last.map(String.init) ?? path
		return formattedQueueName(segment)
	}
	
	private func formattedQueueName(_ raw: String) -> String {
		raw.replacingOccurrences(of: "_", with: " ").capitalized
	}
	
	private var trimmedSearch: String {
		debouncedSearch.isEmpty ? "" : debouncedSearch.trimmingCharacters(in: .whitespacesAndNewlines)
	}
	
	private nonisolated static func matchesSearch(_ friend: XMPPFriend, query: String) -> Bool {
		guard !query.isEmpty else { return true }
		if friend.gameName.localizedCaseInsensitiveContains(query)
			|| friend.tagLine.localizedCaseInsensitiveContains(query)
			|| (friend.note?.localizedCaseInsensitiveContains(query) ?? false) {
			return true
		}
		if friend.gameName.isEmpty && friend.jid.localizedCaseInsensitiveContains(query) {
			return true
		}
		if !friend.tagLine.isEmpty && query.contains("#") {
			return friend.displayName.localizedCaseInsensitiveContains(query)
		}
		return false
	}
}

// MARK: - Section Header & Friend Row Subviews

private enum CardRowPosition {
	case single
	case top
	case middle
	case bottom
	
	var roundTop: Bool { self == .single || self == .top }
	var roundBottom: Bool { self == .single || self == .bottom }
}

private struct GroupedCardRowShape: Shape {
	let position: CardRowPosition
	let radius: CGFloat
	
	func path(in rect: CGRect) -> Path {
		let r = min(radius, min(rect.width, rect.height) / 2)
		let tl: CGFloat = position.roundTop ? r : 0
		let tr: CGFloat = position.roundTop ? r : 0
		let br: CGFloat = position.roundBottom ? r : 0
		let bl: CGFloat = position.roundBottom ? r : 0
		
		var path = Path()
		path.move(to: CGPoint(x: rect.minX + tl, y: rect.minY))
		path.addLine(to: CGPoint(x: rect.maxX - tr, y: rect.minY))
		if tr > 0 {
			path.addArc(center: CGPoint(x: rect.maxX - tr, y: rect.minY + tr), radius: tr, startAngle: .degrees(Double(-90)), endAngle: .degrees(Double(0)), clockwise: false)
		}
		path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - br))
		if br > 0 {
			path.addArc(center: CGPoint(x: rect.maxX - br, y: rect.maxY - br), radius: br, startAngle: .degrees(Double(0)), endAngle: .degrees(Double(90)), clockwise: false)
		}
		path.addLine(to: CGPoint(x: rect.minX + bl, y: rect.maxY))
		if bl > 0 {
			path.addArc(center: CGPoint(x: rect.minX + bl, y: rect.maxY - bl), radius: bl, startAngle: .degrees(Double(90)), endAngle: .degrees(Double(180)), clockwise: false)
		}
		path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + tl))
		if tl > 0 {
			path.addArc(center: CGPoint(x: rect.minX + tl, y: rect.minY + tl), radius: tl, startAngle: .degrees(Double(180)), endAngle: .degrees(Double(270)), clockwise: false)
		}
		path.closeSubpath()
		return path
	}
}

private struct GroupedCardRowBorderShape: Shape {
	let position: CardRowPosition
	let radius: CGFloat
	
	func path(in rect: CGRect) -> Path {
		let inset: CGFloat = 0.375
		let rRect = rect.insetBy(dx: inset, dy: inset)
		let r = min(radius, min(rRect.width, rRect.height) / 2)
		var path = Path()
		
		switch position {
		case .single:
			return RoundedRectangle(cornerRadius: r, style: .continuous).path(in: rRect)
		case .top:
			path.move(to: CGPoint(x: rRect.minX, y: rRect.maxY))
			path.addLine(to: CGPoint(x: rRect.minX, y: rRect.minY + r))
			path.addArc(center: CGPoint(x: rRect.minX + r, y: rRect.minY + r), radius: r, startAngle: .degrees(Double(180)), endAngle: .degrees(Double(270)), clockwise: false)
			path.addLine(to: CGPoint(x: rRect.maxX - r, y: rRect.minY))
			path.addArc(center: CGPoint(x: rRect.maxX - r, y: rRect.minY + r), radius: r, startAngle: .degrees(Double(270)), endAngle: .degrees(Double(0)), clockwise: false)
			path.addLine(to: CGPoint(x: rRect.maxX, y: rRect.maxY))
		case .middle:
			path.move(to: CGPoint(x: rRect.minX, y: rRect.minY))
			path.addLine(to: CGPoint(x: rRect.minX, y: rRect.maxY))
			path.move(to: CGPoint(x: rRect.maxX, y: rRect.minY))
			path.addLine(to: CGPoint(x: rRect.maxX, y: rRect.maxY))
		case .bottom:
			path.move(to: CGPoint(x: rRect.maxX, y: rRect.minY))
			path.addLine(to: CGPoint(x: rRect.maxX, y: rRect.maxY - r))
			path.addArc(center: CGPoint(x: rRect.maxX - r, y: rRect.maxY - r), radius: r, startAngle: .degrees(Double(0)), endAngle: .degrees(Double(90)), clockwise: false)
			path.addLine(to: CGPoint(x: rRect.minX + r, y: rRect.maxY))
			path.addArc(center: CGPoint(x: rRect.minX + r, y: rRect.maxY - r), radius: r, startAngle: .degrees(Double(90)), endAngle: .degrees(Double(180)), clockwise: false)
			path.addLine(to: CGPoint(x: rRect.minX, y: rRect.minY))
		}
		return path
	}
}

private struct FriendCardRowChrome: ViewModifier {
	let position: CardRowPosition
	let colorScheme: ColorScheme
	var dividerLeadingInset: CGFloat = 14
	
	private var borderColor: Color {
		colorScheme == .dark
			? Color.white.opacity(Double(0.11))
			: Color.black.opacity(Double(0.07))
	}
	
	func body(content: Content) -> some View {
		content
			.background(
				Color.secondaryGroupedBackground,
				in: GroupedCardRowShape(position: position, radius: AppRadius.largeCard)
			)
			.overlay {
				GroupedCardRowBorderShape(position: position, radius: AppRadius.largeCard)
					.stroke(borderColor, lineWidth: 0.75)
			}
			.overlay(alignment: .bottom) {
				if !position.roundBottom {
					Divider()
						.opacity(Double(0.22))
						.padding(.leading, dividerLeadingInset)
				}
			}
	}
}

private struct CollapsibleSectionHeader: View, Equatable {
	let title: String
	let isCollapsed: Bool
	let isForcedExpanded: Bool
	let onToggle: () -> Void
	
	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.title == rhs.title
			&& lhs.isCollapsed == rhs.isCollapsed
			&& lhs.isForcedExpanded == rhs.isForcedExpanded
	}
	
	var body: some View {
		Button(action: onToggle) {
			HStack(spacing: 6) {
				Text(title)
					.font(.subheadline.weight(.medium))
					.foregroundStyle(.secondary)
				
				Spacer(minLength: 8)
				
				if !isForcedExpanded {
					Image(systemName: "chevron.down")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.tertiary)
						.rotationEffect(.degrees(isCollapsed ? -90 : 0))
						.animation(.easeInOut(duration: Double(0.18)), value: isCollapsed)
				}
			}
			.padding(.horizontal, 4)
			.padding(.vertical, 2)
			.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
		.disabled(isForcedExpanded)
	}
}

private struct FriendNameTitleView: View {
	let friend: XMPPFriend
	let isPinned: Bool
	let streamerMode: Bool
	
	var body: some View {
		HStack(spacing: 0) {
			if streamerMode {
				Text(verbatim: "•••••")
					.font(.headline.weight(.semibold))
					.foregroundStyle(.primary)
					.lineLimit(1)
				Text(verbatim: "#••••")
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.lineLimit(1)
			} else {
				Text(friend.gameName.isEmpty ? friend.jid : friend.gameName)
					.font(.headline.weight(.semibold))
					.foregroundStyle(.primary)
					.lineLimit(1)
				if !friend.tagLine.isEmpty {
					Text("#\(friend.tagLine)")
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
			}
			if isPinned {
				Image(systemName: "pin.fill")
					.font(.caption)
					.foregroundStyle(Color.valorantGold)
					.padding(.leading, 5)
			}
		}
	}
}

private struct FriendCardRowView: View, Equatable {
	let friend: XMPPFriend
	let isOfflineStyle: Bool
	let isPinned: Bool
	let unreadCount: Int
	let openProfileDirectly: Bool
	let streamerMode: Bool
	let matchDetail: String?
	let tierIcon: AssetImage?
	let onPrimaryTap: () -> Void
	let onTogglePin: () -> Void
	let onOpenChat: () -> Void
	let onOpenProfile: () -> Void
	let onCompare: () -> Void
	let onEditNote: () -> Void
	let onRemove: () -> Void
	
	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.friend == rhs.friend
			&& lhs.isOfflineStyle == rhs.isOfflineStyle
			&& lhs.isPinned == rhs.isPinned
			&& lhs.unreadCount == rhs.unreadCount
			&& lhs.openProfileDirectly == rhs.openProfileDirectly
			&& lhs.streamerMode == rhs.streamerMode
			&& lhs.matchDetail == rhs.matchDetail
			&& lhs.tierIcon == rhs.tierIcon
	}
	
	var body: some View {
		Button(action: onPrimaryTap) {
			HStack(spacing: 12) {
				if let cardID = friend.playerCardID {
					ZStack(alignment: .bottomTrailing) {
						PlayerCardImage.small(cardID)
							.frame(width: 48, height: 48)
							.background(Color.tertiaryGroupedBackground)
							.clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
							.opacity(isOfflineStyle ? Double(0.55) : 1)
						
						PresenceBadgeView(status: friend.status)
							.offset(x: 3, y: 3)
					}
				}
				
				VStack(alignment: .leading, spacing: 3) {
					FriendNameTitleView(friend: friend, isPinned: isPinned, streamerMode: streamerMode)
					
					Text(Self.statusHeadline(for: friend))
						.font(.subheadline)
						.foregroundStyle(isOfflineStyle ? Color.secondary : Color.primary.opacity(Double(0.85)))
						.lineLimit(1)
					
					if let matchDetail {
						Text(matchDetail)
							.font(.caption)
							.foregroundStyle(.secondary)
							.lineLimit(1)
					}
					
					if let note = friend.note, !note.isEmpty {
						HStack(spacing: 5) {
							Image(systemName: "text.quote")
								.font(.caption2)
							Text(note)
								.lineLimit(1)
						}
						.font(.caption)
						.foregroundStyle(.secondary)
					}
				}
				
				Spacer(minLength: 8)
				
				if unreadCount > 0 {
					Text("\(unreadCount)")
						.font(.caption2.bold().monospacedDigit())
						.padding(.horizontal, 7)
						.padding(.vertical, 3)
						.background(.tint, in: Capsule())
						.foregroundStyle(.white)
				}
				
				if let tier = friend.competitiveTier, tier >= 3 {
					if let tierIcon {
						tierIcon.view(bucket: .icon)
							.frame(width: 34, height: 34)
					} else {
						Circle()
							.opacity(Double(0.1))
							.aspectRatio(1, contentMode: .fit)
							.frame(width: 34, height: 34)
					}
				}
				
				Image(systemName: "chevron.right")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
			}
			.padding(.horizontal, 14)
			.padding(.vertical, 12)
			.background(alignment: .center) {
				if friend.isPartyOwner && friend.status != .offline {
					Image(systemName: "crown")
						.font(.system(size: 46, weight: .ultraLight))
						.foregroundStyle(Color.primary.opacity(Double(0.06)))
						.offset(x: 20, y: 2)
				}
			}
			.contentShape(Rectangle())
		}
		.buttonStyle(.tactileRow)
		.contextMenu {
			Button(action: onTogglePin) {
				Label(
					isPinned ? String(localized: "Unpin Friend") : String(localized: "Pin Friend"),
					systemImage: isPinned ? "pin.slash" : "pin"
				)
			}
			
			if openProfileDirectly {
				Button(action: onOpenChat) {
					Label("Open Chat", systemImage: "message")
				}
			} else if friend.resolvedUserID != nil {
				Button(action: onOpenProfile) {
					Label("Open Profile", systemImage: "person.crop.circle")
				}
			}
			
			if friend.resolvedUserID != nil {
				Button(action: onCompare) {
					Label("Compare Head-to-Head", systemImage: "arrow.left.arrow.right")
				}
			}
			
			if !friend.isIncomingRequest && !friend.isOutgoingRequest {
				Button(action: onEditNote) {
					let hasNote = (friend.note?.isEmpty == false)
					Label(
						hasNote ? String(localized: "Edit Note") : String(localized: "Add Note"),
						systemImage: hasNote ? "note.text" : "note.text.badge.plus"
					)
				}
			}
			
			Button(role: .destructive, action: onRemove) {
				Label("Remove Friend", systemImage: "person.badge.minus")
			}
		}
	}
	
	private static func formatLastOnline(_ date: Date, now: Date = .now) -> String {
		let totalSeconds = Int(max(0, now.timeIntervalSince(date)))
		if totalSeconds < 60 {
			return String(localized: "Last online just now")
		}
		let days = totalSeconds / 86_400
		let hours = (totalSeconds % 86_400) / 3_600
		let minutes = (totalSeconds % 3_600) / 60
		
		var parts: [String] = []
		parts.reserveCapacity(3)
		if days > 0 { parts.append(days == 1 ? String(localized: "1 day") : String(localized: "\(days) days")) }
		if hours > 0 { parts.append(hours == 1 ? String(localized: "1 hour") : String(localized: "\(hours) hours")) }
		if minutes > 0 { parts.append(minutes == 1 ? String(localized: "1 minute") : String(localized: "\(minutes) minutes")) }
		
		guard !parts.isEmpty else {
			return String(localized: "Last online just now")
		}
		return String(localized: "Last online \(parts.joined(separator: ", ")) ago")
	}
	
	private static func statusHeadline(for friend: XMPPFriend) -> String {
		if let game = friend.gameTitle, game != "VALORANT" {
			if game == "Riot Client" {
				return friend.statusText ?? (friend.status == .away ? String(localized: "Away") : String(localized: "Online"))
			}
			return friend.statusText ?? (friend.status == .away ? String(localized: "Away") : String(localized: "In Game"))
		}
		switch friend.status {
		case .inGame:
			if let ally = friend.allyScore, let enemy = friend.enemyScore {
				return String(localized: "In Game  |  \(ally) – \(enemy)")
			}
			return String(localized: "In Game")
		case .pregame:
			return String(localized: "Agent Select")
		case .online:
			return friend.statusText ?? String(localized: "Online")
		case .away:
			return friend.statusText ?? String(localized: "Away")
		case .offline:
			if let lastOnline = friend.lastOnline {
				return formatLastOnline(lastOnline)
			}
			return String(localized: "Offline")
		}
	}
}

// MARK: - Own Party Card Row

private struct OwnPartyMemberRow: View {
	let userID: User.ID
	let presence: XMPPPresenceUpdate?
	let assets: AssetCollection?
	let streamerMode: Bool
	
	@LocalData var user: User?
	@LocalData var identity: Player.Identity?
	
	init(userID: User.ID, presence: XMPPPresenceUpdate?, assets: AssetCollection?, streamerMode: Bool) {
		self.userID = userID
		self.presence = presence
		self.assets = assets
		self.streamerMode = streamerMode
		self._user = .init(id: userID)
		self._identity = .init(id: userID)
	}
	
	var body: some View {
		let cardID = presence?.playerCardID ?? identity?.cardID
		let status = presence?.status ?? .online
		
		HStack(spacing: 12) {
			ZStack(alignment: .bottomTrailing) {
				PlayerCardImage.small(cardID)
					.frame(width: 48, height: 48)
					.background(Color.tertiaryGroupedBackground)
					.clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
				
				PresenceBadgeView(status: status)
					.offset(x: 3, y: 3)
			}
			
			VStack(alignment: .leading, spacing: 3) {
				HStack(spacing: 0) {
					if streamerMode {
						Text(verbatim: "•••••")
							.font(.headline.weight(.semibold))
							.lineLimit(1)
						Text(verbatim: "#••••")
							.font(.subheadline)
							.foregroundStyle(.secondary)
							.lineLimit(1)
					} else {
						Text(user?.gameName ?? String(localized: "You"))
							.font(.headline.weight(.semibold))
							.lineLimit(1)
						if let tag = user?.tagLine, !tag.isEmpty {
							Text("#\(tag)")
								.font(.subheadline)
								.foregroundStyle(.secondary)
								.lineLimit(1)
						}
					}
				}
				
				Text(ownStatusText(status))
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.lineLimit(1)
			}
			
			Spacer()
		}
		.padding(.horizontal, 14)
		.padding(.vertical, 12)
		.withLocalData($user, id: userID)
		.withLocalData($identity, id: userID)
	}
	
	private func ownStatusText(_ status: XMPPFriendStatus) -> String {
		switch status {
		case .inGame:
			if let ally = presence?.allyScore, let enemy = presence?.enemyScore {
				return String(localized: "In Game  |  \(ally) – \(enemy)")
			}
			return String(localized: "In Game")
		case .pregame:
			return String(localized: "Agent Select")
		case .away:
			return String(localized: "Away")
		case .online, .offline:
			return String(localized: "Online")
		}
	}
}

// MARK: - Presence Dot / Minus Badge

private struct PresenceBadgeView: View {
	let status: XMPPFriendStatus
	
	var body: some View {
		ZStack {
			switch status {
			case .inGame, .pregame:
				Circle()
					.fill(Color.valorantRed)
					.frame(width: 14, height: 14)
					.overlay {
						Rectangle()
							.fill(.black.opacity(Double(0.85)))
							.frame(width: 8, height: 2.2)
							.clipShape(Capsule())
					}
			case .online:
				Circle()
					.fill(Color.valorantPositive)
					.frame(width: 13, height: 13)
			case .away:
				Circle()
					.fill(Color.valorantGold)
					.frame(width: 13, height: 13)
			case .offline:
				Circle()
					.fill(.gray)
					.frame(width: 12, height: 12)
			}
		}
		.overlay(
			Circle()
				.stroke(Color.secondaryGroupedBackground, lineWidth: 2)
		)
	}
}

// MARK: - Friend Chat View
