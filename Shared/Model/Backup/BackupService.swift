import ReconBoltWidgetCore
import Foundation
import CryptoKit
import ValorantAPI

enum BackupService {
	static let maxBackupFileBytes = 1024 * 1024 * 1024
	
	static var appVersionString: String {
		(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "2.0"
	}
	
	// MARK: - Store Readiness

	@MainActor
	static func waitUntilStoresLoaded(_ stores: BackupStores, includeDerivedCaches: Bool = false) async {
		async let wishlist: Void = stores.wishlistManager.waitUntilLoaded()
		async let shop: Void = stores.shopHistoryStore.waitUntilLoaded()
		async let timeline: Void = stores.progressTimelineStore.waitUntilLoaded()
		async let presets: Void = stores.loadoutPresetManager.waitUntilLoaded()
		async let goals: Void = stores.seasonGoalStore.waitUntilLoaded()
		async let snapshots: Void = stores.playerSettingsSnapshotStore.waitUntilLoaded()
		async let lineups: Void = stores.lineupsManager.waitUntilLoaded()
		if includeDerivedCaches {
			async let accolades: Void = AccoladesCacheStore.shared.waitUntilLoaded()
			async let groupPerf: Void = GroupPerformanceCacheStore.shared.waitUntilLoaded()
			_ = await (wishlist, shop, timeline, presets, goals, snapshots, lineups, accolades, groupPerf)
		} else {
			_ = await (wishlist, shop, timeline, presets, goals, snapshots, lineups)
		}
	}
	
	// MARK: - Inventory Discovery
	
	@MainActor
	static func buildInventory(stores: BackupStores) async -> BackupInventory {
		await waitUntilStoresLoaded(stores)
		if Task.isCancelled { return BackupInventory() }
		let provider = LocalDataProvider.shared
		
		let ownAccounts = Set(stores.accountManager.storedAccounts)
		let bookmarkedIDs = Set(stores.bookmarkList.bookmarks.map(\.user))
		let liveFriends = stores.socialManager.friends
		let historyFriendIDs = stores.usernameHistoryStore.friendIDs
		let lookupEntries = LookupHistory.exportEntries(for: nil)
		let shopDays = stores.shopHistoryStore.exportDays(for: nil)
		let goals = stores.seasonGoalStore.exportGoals(for: nil)
		let progressPoints = stores.progressTimelineStore.exportPoints(for: nil)
		let presets = stores.loadoutPresetManager.exportPresets(for: nil)
		let favoritesPresets = stores.loadoutPresetManager.exportFavoritesPresets(for: nil)
		let snapshots = stores.playerSettingsSnapshotStore.exportSnapshots(for: nil)
		let wishlistCount = stores.wishlistManager.entries.count
		let lineupsCount = stores.lineupsManager.favorites.count
		let profileStudioCount = ProfileStudioStore.exportDesignsForBackup().count
		let savedCrosshairsCount = SavedCrosshairStore.exportCrosshairsForBackup().count
		
		async let matchListSizesTask = provider.matchListManager.diskSizesByID()
		async let matchDetailMetaTask = provider.matchDetailsManager.diskMetadataByID()
		async let careerSizesTask = provider.careerSummaryManager.diskSizesByID()
		async let userSizesTask = provider.userManager.diskSizesByID()
		async let identitySizesTask = provider.playerIdentityManager.diskSizesByID()
		async let usernameHistoryTask = stores.usernameHistoryStore.exportRecords(for: nil)
		async let socialTask = stores.socialManager.exportSocialData(for: nil)
		
		let matchListSizes = await matchListSizesTask
		if Task.isCancelled { return BackupInventory() }
		let matchLists = await provider.matchListManager.loadEntriesFromDiskOnly(for: Array(matchListSizes.keys))
		if Task.isCancelled { return BackupInventory() }
		let matchDetailMeta = await matchDetailMetaTask
		let careerSizes = await careerSizesTask
		let userSizes = await userSizesTask
		let identitySizes = await identitySizesTask
		let usernameHistory = await usernameHistoryTask
		let social = await socialTask
		if Task.isCancelled { return BackupInventory() }
		
		let intermediate = await Task.detached(priority: .userInitiated) {
			let matchDetailSizes = matchDetailMeta.mapValues(\.size)
			let matchDetailIDs = Set(matchDetailSizes.keys)
			let careerIDs = Set(careerSizes.keys)
			let userIDs = Set(userSizes.keys)
			let identityIDs = Set(identitySizes.keys)
			let lookupIDs = Set(lookupEntries.map(\.user))
			
			var matchIDsByPlayer: [User.ID: Set<Match.ID>] = Dictionary(minimumCapacity: matchLists.count)
			var matchDatesByID: [Match.ID: Date] = Dictionary(minimumCapacity: matchDetailSizes.count)
			for entry in matchLists {
				matchIDsByPlayer[entry.id] = Set(entry.object.matches.map(\.id))
				for update in entry.object.matches {
					if matchDatesByID[update.id] == nil {
						matchDatesByID[update.id] = update.startTime
					}
				}
			}
			for (matchID, meta) in matchDetailMeta where matchDatesByID[matchID] == nil {
				matchDatesByID[matchID] = meta.modifiedAt
			}
			
			var shopDayCounts: [User.ID: Int] = [:]
			for day in shopDays {
				shopDayCounts[day.accountID, default: 0] += 1
			}
			
			var progressPointCounts: [User.ID: Int] = [:]
			for point in progressPoints {
				progressPointCounts[point.accountID, default: 0] += 1
			}
			
			var socialFriendPlayers: Set<User.ID> = []
			var knownFriendIDs = historyFriendIDs
			var friendNamesByID: [User.ID: (gameName: String, tagLine: String)] = [:]
			
			for friend in liveFriends where !friend.isIncomingRequest && !friend.isOutgoingRequest {
				if let friendID = friend.resolvedUserID {
					knownFriendIDs.insert(friendID)
					if !friend.gameName.isEmpty {
						friendNamesByID[friendID] = (friend.gameName, friend.tagLine)
					}
				}
			}
			
			for (key, backup) in social.friends {
				if let id = User.ID(key.lowercased()) {
					socialFriendPlayers.insert(id)
				}
				for friend in backup.friendsByJID.values where !friend.isIncomingRequest && !friend.isOutgoingRequest {
					if let friendID = friend.resolvedUserID {
						knownFriendIDs.insert(friendID)
						if friendNamesByID[friendID] == nil && !friend.gameName.isEmpty {
							friendNamesByID[friendID] = (friend.gameName, friend.tagLine)
						}
					}
				}
			}
			
			var socialMessageCounts: [User.ID: Int] = [:]
			for (key, conversations) in social.messages {
				if let id = User.ID(key.lowercased()) {
					let msgCount = conversations.values.reduce(0) { $0 + $1.count }
					if msgCount > 0 {
						socialMessageCounts[id] = msgCount
					}
				}
			}
			
			var discoveredIDs = Set<User.ID>()
			discoveredIDs.formUnion(ownAccounts)
			discoveredIDs.formUnion(bookmarkedIDs)
			discoveredIDs.formUnion(lookupIDs)
			discoveredIDs.formUnion(matchIDsByPlayer.keys)
			discoveredIDs.formUnion(careerIDs)
			discoveredIDs.formUnion(usernameHistory.keys)
			discoveredIDs.formUnion(shopDayCounts.keys)
			discoveredIDs.formUnion(goals.compactMap(\.accountID))
			discoveredIDs.formUnion(progressPointCounts.keys)
			discoveredIDs.formUnion(presets.compactMap(\.accountID))
			discoveredIDs.formUnion(favoritesPresets.compactMap(\.accountID))
			discoveredIDs.formUnion(snapshots.compactMap(\.accountID))
			discoveredIDs.formUnion(socialFriendPlayers)
			discoveredIDs.formUnion(socialMessageCounts.keys)
			
			let coreIDs = ownAccounts.union(bookmarkedIDs).union(knownFriendIDs)
			var targetUserIDs: Set<User.ID> = []
			targetUserIDs.reserveCapacity(discoveredIDs.count)
			for id in discoveredIDs where userIDs.contains(id) {
				if coreIDs.contains(id) {
					targetUserIDs.insert(id)
				} else if let records = usernameHistory[id], records.contains(where: { !$0.gameName.isEmpty }) {
					continue
				} else {
					targetUserIDs.insert(id)
				}
			}
			
			return (
				matchDetailSizes: matchDetailSizes,
				matchDatesByID: matchDatesByID,
				matchDetailIDs: matchDetailIDs,
				careerIDs: careerIDs,
				userIDs: userIDs,
				identityIDs: identityIDs,
				lookupIDs: lookupIDs,
				matchIDsByPlayer: matchIDsByPlayer,
				shopDayCounts: shopDayCounts,
				progressPointCounts: progressPointCounts,
				socialFriendPlayers: socialFriendPlayers,
				socialMessageCounts: socialMessageCounts,
				knownFriendIDs: knownFriendIDs,
				friendNamesByID: friendNamesByID,
				discoveredIDs: discoveredIDs,
				targetUserIDs: targetUserIDs
			)
		}.value
		
		if Task.isCancelled { return BackupInventory() }
		let userEntries = await provider.userManager.loadEntriesFromDiskOnly(for: intermediate.targetUserIDs)
		if Task.isCancelled { return BackupInventory() }
		
		let goalAccountIDs = goals.map(\.accountID)
		let presetAccountIDs = presets.map(\.accountID)
		let favoritesPresetAccountIDs = favoritesPresets.map(\.accountID)
		let snapshotAccountIDs = snapshots.map(\.accountID)
		
		return await Task.detached(priority: .userInitiated) {
			var usersByID: [User.ID: User] = Dictionary(minimumCapacity: userEntries.count)
			for entry in userEntries where usersByID[entry.id] == nil {
				usersByID[entry.id] = entry.object
			}
			
			let byteFormatter = BackupSelectablePlayer.makeByteFormatter()
			let matchDetailSizes = intermediate.matchDetailSizes
			let matchDetailIDs = intermediate.matchDetailIDs
			let matchIDsByPlayer = intermediate.matchIDsByPlayer
			let knownFriendIDs = intermediate.knownFriendIDs
			let friendNamesByID = intermediate.friendNamesByID
			
			var sortablePlayers: [(player: BackupSelectablePlayer, sortKey: String)] = []
			sortablePlayers.reserveCapacity(intermediate.discoveredIDs.count)
			
			for id in intermediate.discoveredIDs {
				let role: BackupPlayerSummary.Role
				if ownAccounts.contains(id) {
					role = .account
				} else if bookmarkedIDs.contains(id) {
					role = .bookmark
				} else {
					role = .cached
				}
				let isFriend = (role == .cached) && knownFriendIDs.contains(id)
				
				let cachedUser = usersByID[id]
				let latestName = usernameHistory[id]?.max { $0.lastSeen < $1.lastSeen }
				let friendName = friendNamesByID[id]
				let gameName = (cachedUser?.gameName.isEmpty == false ? cachedUser?.gameName : nil)
					?? (latestName?.gameName.isEmpty == false ? latestName?.gameName : nil)
					?? friendName?.gameName
					?? ""
				let tagLine = (cachedUser?.tagLine.isEmpty == false ? cachedUser?.tagLine : nil)
					?? (latestName?.gameName.isEmpty == false ? latestName?.tagLine : nil)
					?? friendName?.tagLine
					?? ""
				
				let playerMatches = matchIDsByPlayer[id]
				let matchCount = playerMatches?.count ?? 0
				var cachedMatchBytes: Int64 = 0
				if let playerMatches, !playerMatches.isEmpty {
					for matchID in playerMatches where matchDetailIDs.contains(matchID) {
						cachedMatchBytes += matchDetailSizes[matchID] ?? 0
					}
				}
				let estBytes = (matchListSizes[id] ?? 0)
					+ (careerSizes[id] ?? 0)
					+ (userSizes[id] ?? 0)
					+ (identitySizes[id] ?? 0)
					+ cachedMatchBytes
				
				let selectable = BackupSelectablePlayer(
					id: id,
					gameName: gameName,
					tagLine: tagLine,
					role: role,
					isFriend: isFriend,
					matchCount: matchCount,
					estimatedBytes: estBytes,
					byteFormatter: byteFormatter
				)
				let sortKey = selectable.displayName.folding(
					options: [.caseInsensitive, .diacriticInsensitive],
					locale: .current
				)
				sortablePlayers.append((selectable, sortKey))
			}
			
			sortablePlayers.sort { lhs, rhs in
				if lhs.player.displayGroup != rhs.player.displayGroup {
					return lhs.player.displayGroup < rhs.player.displayGroup
				}
				if lhs.player.matchCount != rhs.player.matchCount {
					return lhs.player.matchCount > rhs.player.matchCount
				}
				return lhs.sortKey < rhs.sortKey
			}
			
			var inventory = BackupInventory(
				players: sortablePlayers.map(\.player),
				matchIDsByPlayer: matchIDsByPlayer,
				matchListSizes: matchListSizes,
				allCachedMatchDetailIDs: matchDetailIDs,
				matchDetailSizes: intermediate.matchDetailSizes,
				matchDatesByID: intermediate.matchDatesByID,
				careerIDs: intermediate.careerIDs,
				careerSizes: careerSizes,
				userIDs: intermediate.userIDs,
				userSizes: userSizes,
				identityIDs: intermediate.identityIDs,
				identitySizes: identitySizes,
				usernameHistoryPlayers: Set(usernameHistory.keys),
				bookmarkedUserIDs: bookmarkedIDs,
				lookupUserIDs: intermediate.lookupIDs,
				shopDayCountsByPlayer: intermediate.shopDayCounts,
				goalAccountIDs: goalAccountIDs,
				progressPointCountsByPlayer: intermediate.progressPointCounts,
				presetAccountIDs: presetAccountIDs,
				favoritesPresetAccountIDs: favoritesPresetAccountIDs,
				snapshotAccountIDs: snapshotAccountIDs,
				socialFriendPlayers: intermediate.socialFriendPlayers,
				socialMessageCountsByPlayer: intermediate.socialMessageCounts,
				wishlistCount: wishlistCount,
				lineupsCount: lineupsCount,
				profileStudioCount: profileStudioCount,
				savedCrosshairsCount: savedCrosshairsCount,
				allPlayerIDs: intermediate.discoveredIDs
			)
			inventory.allSelectedModuleStats = inventory.computeModuleStats(selectedPlayers: intermediate.discoveredIDs)
			return inventory
		}.value
	}
}
