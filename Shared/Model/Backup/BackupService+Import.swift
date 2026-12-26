import ReconBoltWidgetCore
import Foundation
import CryptoKit
import ValorantAPI

extension BackupService {
	// MARK: - Inspection & Unlock
	
	static func inspectBackup(at url: URL) async throws -> VerifiedBackupArchive {
		let accessed = url.startAccessingSecurityScopedResource()
		defer {
			if accessed {
				url.stopAccessingSecurityScopedResource()
			}
		}
		
		let data = try await Task.detached(priority: .userInitiated) {
			let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
			if let fileSize = attrs?[.size] as? NSNumber, fileSize.int64Value > Int64(maxBackupFileBytes) {
				throw BackupError.invalidFormat("Backup file exceeds maximum supported size.")
			}
			let rawData = try Data(contentsOf: url, options: .mappedIfSafe)
			guard rawData.count <= maxBackupFileBytes else {
				throw BackupError.invalidFormat("Backup file exceeds maximum supported size.")
			}
			return rawData
		}.value
		
		return try await Task.detached(priority: .userInitiated) {
			try BackupContainer.inspectArchive(data)
		}.value
	}
	
	static func unlockBackup(
		_ archive: VerifiedBackupArchive,
		password: String
	) async throws -> SymmetricKey {
		try await Task.detached(priority: .userInitiated) {
			try BackupContainer.unlockEncryptionKey(for: archive, password: password)
		}.value
	}
	
	// MARK: - Import (2-Phase: Validate All -> Commit Atomically)
	
	private struct ValidatedImportPayload {
		var matchLists: [LocalDataManager<MatchList>.Entry]?
		var matchDetails: [LocalDataManager<MatchDetails>.Entry]?
		var careerSummaries: [LocalDataManager<CareerSummary>.Entry]?
		var users: [LocalDataManager<User>.Entry]?
		var playerIdentities: [LocalDataManager<Player.Identity>.Entry]?
		var mergedIdentitiesToImport: [LocalDataManager<Player.Identity>.Entry]?
		var explicitIdentityCount: Int?
		var usernameHistory: [User.ID: [NameHistoryRecord]]?
		var bookmarks: [BookmarkList.Entry]?
		var lookupHistory: [LookupHistory.Entry]?
		var shopHistory: [ShopHistoryDay]?
		var seasonGoals: [SeasonGoal]?
		var progressTimeline: [ProgressTimelinePoint]?
		var loadoutPresets: [LoadoutPreset]?
		var favoritesPresets: [FavoritesPreset]?
		var settingsSnapshots: [PlayerSettingsSnapshot]?
		var socialFriends: [String: SocialFriendsBackup]?
		var socialMessages: [String: [String: [XMPPChatMessage]]]?
		var wishlist: [WishlistEntry]?
		var lineupFavorites: [LineupGuide]?
		var profileStudioDesigns: [ProfileStudioDesign]?
		var savedCrosshairs: [CrosshairProfile]?
		var appSettings: AppSettings.BackupSnapshot?
		var skippedUnknownModules: [String] = []
	}
	
	@MainActor
	static func importBackup(
		archive: VerifiedBackupArchive,
		encryptionKey: SymmetricKey?,
		options: BackupImportOptions,
		stores: BackupStores
	) async throws -> BackupImportSummary {
		guard !options.selectedModules.isEmpty else {
			throw BackupError.emptySelection
		}
		
		// Phase 1: Extract, decode, and strictly validate ALL selected modules off-MainActor before touching any store.
		let validated = try await Task.detached(priority: .userInitiated) {
			let decoder = BackupCoders.makeDecoder()
			var payload = ValidatedImportPayload()
			
			for descriptor in archive.manifest.modules {
				guard let kind = descriptor.knownKind else {
					payload.skippedUnknownModules.append(descriptor.id)
					continue
				}
				guard options.selectedModules.contains(kind) else { continue }
				
				let rawJSON = try BackupContainer.extractModuleJSON(
					descriptor: descriptor,
					from: archive,
					encryptionKey: encryptionKey
				)
				
				switch kind {
				case .matchLists:
					let entries = try decoder.decode([LocalDataManager<MatchList>.Entry].self, from: rawJSON)
					try BackupSemanticValidator.validateMatchLists(entries)
					payload.matchLists = entries
					
				case .matchDetails:
					let entries = try decoder.decode([LocalDataManager<MatchDetails>.Entry].self, from: rawJSON)
					try BackupSemanticValidator.validateMatchDetails(entries)
					payload.matchDetails = entries
					
				case .careerSummaries:
					let entries = try decoder.decode([LocalDataManager<CareerSummary>.Entry].self, from: rawJSON)
					try BackupSemanticValidator.validateCareerSummaries(entries)
					payload.careerSummaries = entries
					
				case .users:
					let entries = try decoder.decode([LocalDataManager<User>.Entry].self, from: rawJSON)
					try BackupSemanticValidator.validateUsers(entries)
					payload.users = entries
					
				case .playerIdentities:
					let entries = try decoder.decode([LocalDataManager<Player.Identity>.Entry].self, from: rawJSON)
					try BackupSemanticValidator.validatePlayerIdentities(entries)
					payload.playerIdentities = entries
					
				case .usernameHistory:
					let records = try decoder.decode([User.ID: [NameHistoryRecord]].self, from: rawJSON)
					try BackupSemanticValidator.validateUsernameHistory(records)
					payload.usernameHistory = records
					
				case .bookmarks:
					let entries = try decoder.decode([BookmarkList.Entry].self, from: rawJSON)
					try BackupSemanticValidator.validateBookmarks(entries)
					payload.bookmarks = entries
					
				case .lookupHistory:
					let entries = try decoder.decode([LookupHistory.Entry].self, from: rawJSON)
					try BackupSemanticValidator.validateLookupHistory(entries)
					payload.lookupHistory = entries
					
				case .shopHistory:
					let days = try decoder.decode([ShopHistoryDay].self, from: rawJSON)
					try BackupSemanticValidator.validateShopHistory(days)
					payload.shopHistory = days
					
				case .seasonGoals:
					let goals = try decoder.decode([SeasonGoal].self, from: rawJSON)
					try BackupSemanticValidator.validateSeasonGoals(goals)
					payload.seasonGoals = goals
					
				case .progressTimeline:
					let points = try decoder.decode([ProgressTimelinePoint].self, from: rawJSON)
					try BackupSemanticValidator.validateProgressTimeline(points)
					payload.progressTimeline = points
					
				case .loadoutPresets:
					let presets = try decoder.decode([LoadoutPreset].self, from: rawJSON)
					try BackupSemanticValidator.validateLoadoutPresets(presets)
					payload.loadoutPresets = presets
					
				case .favoritesPresets:
					let favorites = try decoder.decode([FavoritesPreset].self, from: rawJSON)
					try BackupSemanticValidator.validateFavoritesPresets(favorites)
					payload.favoritesPresets = favorites
					
				case .settingsSnapshots:
					let snapshots = try decoder.decode([PlayerSettingsSnapshot].self, from: rawJSON)
					try BackupSemanticValidator.validateSettingsSnapshots(snapshots)
					payload.settingsSnapshots = snapshots
					
				case .socialFriends:
					let friends = try decoder.decode([String: SocialFriendsBackup].self, from: rawJSON)
					try BackupSemanticValidator.validateSocialFriends(friends)
					payload.socialFriends = friends
					
				case .socialMessages:
					let messages = try decoder.decode([String: [String: [XMPPChatMessage]]].self, from: rawJSON)
					try BackupSemanticValidator.validateSocialMessages(messages)
					payload.socialMessages = messages
					
				case .wishlist:
					let entries = try decoder.decode([WishlistEntry].self, from: rawJSON)
					try BackupSemanticValidator.validateWishlist(entries)
					payload.wishlist = entries
					
				case .lineupFavorites:
					let guides = try decoder.decode([LineupGuide].self, from: rawJSON)
					try BackupSemanticValidator.validateLineupFavorites(guides)
					payload.lineupFavorites = guides
					
				case .profileStudioDesigns:
					let designs = try decoder.decode([ProfileStudioDesign].self, from: rawJSON)
					try BackupSemanticValidator.validateProfileStudioDesigns(designs)
					payload.profileStudioDesigns = designs
					
				case .savedCrosshairs:
					let crosshairs = try decoder.decode([CrosshairProfile].self, from: rawJSON)
					try BackupSemanticValidator.validateSavedCrosshairs(crosshairs)
					payload.savedCrosshairs = crosshairs
					
				case .appSettings:
					let settings = try decoder.decode(AppSettings.BackupSnapshot.self, from: rawJSON)
					try BackupSemanticValidator.validateAppSettings(settings)
					payload.appSettings = settings
				}
			}
			
			if !options.allManifestPlayersSelected {
				let selectedPlayers = options.selectedPlayerIDs
				let lowerSelectedKeys = Set(selectedPlayers.map { $0.description.lowercased() })
				
				if let lists = payload.matchLists {
					payload.matchLists = lists.filter { selectedPlayers.contains($0.id) }
				}
				
				let linkedMatchIDs = (payload.matchLists ?? [])
					.reduce(into: Set<Match.ID>()) { $0.formUnion($1.object.matches.map(\.id)) }
				
				if let details = payload.matchDetails {
					payload.matchDetails = details.filter { entry in
						if linkedMatchIDs.contains(entry.id) { return true }
						return entry.object.players.contains { selectedPlayers.contains($0.id) }
					}
				}
				
				var matchParticipantIDs: Set<User.ID> = []
				for entry in payload.matchDetails ?? [] {
					for player in entry.object.players {
						matchParticipantIDs.insert(player.id)
					}
				}
				let userAndIdentityAllowed = selectedPlayers.union(matchParticipantIDs)
				
				if let careers = payload.careerSummaries {
					payload.careerSummaries = careers.filter { selectedPlayers.contains($0.id) }
				}
				if let users = payload.users {
					payload.users = users.filter { userAndIdentityAllowed.contains($0.id) }
				}
				if let identities = payload.playerIdentities {
					payload.playerIdentities = identities.filter { userAndIdentityAllowed.contains($0.id) }
				}
				if let usernames = payload.usernameHistory {
					payload.usernameHistory = usernames.filter { selectedPlayers.contains($0.key) }
				}
				if let bookmarks = payload.bookmarks {
					payload.bookmarks = bookmarks.filter { selectedPlayers.contains($0.user) }
				}
				if let lookups = payload.lookupHistory {
					payload.lookupHistory = lookups.filter { selectedPlayers.contains($0.user) }
				}
				if let shop = payload.shopHistory {
					payload.shopHistory = shop.filter { selectedPlayers.contains($0.accountID) }
				}
				if let goals = payload.seasonGoals {
					payload.seasonGoals = goals.filter { goal in
						guard let id = goal.accountID else { return !selectedPlayers.isEmpty }
						return selectedPlayers.contains(id)
					}
				}
				if let progress = payload.progressTimeline {
					payload.progressTimeline = progress.filter { selectedPlayers.contains($0.accountID) }
				}
				if let presets = payload.loadoutPresets {
					payload.loadoutPresets = presets.filter { preset in
						guard let id = preset.accountID else { return !selectedPlayers.isEmpty }
						return selectedPlayers.contains(id)
					}
				}
				if let favPresets = payload.favoritesPresets {
					payload.favoritesPresets = favPresets.filter { preset in
						guard let id = preset.accountID else { return !selectedPlayers.isEmpty }
						return selectedPlayers.contains(id)
					}
				}
				if let snapshots = payload.settingsSnapshots {
					payload.settingsSnapshots = snapshots.filter { snapshot in
						guard let id = snapshot.accountID else { return !selectedPlayers.isEmpty }
						return selectedPlayers.contains(id)
					}
				}
				if let friends = payload.socialFriends {
					payload.socialFriends = friends.filter { lowerSelectedKeys.contains($0.key.lowercased()) }
				}
				if let messages = payload.socialMessages {
					payload.socialMessages = messages.filter { lowerSelectedKeys.contains($0.key.lowercased()) }
				}
			}
			
			let derivedIdentities: [LocalDataManager<Player.Identity>.Entry]
			if let matchDetails = payload.matchDetails, !matchDetails.isEmpty {
				var list: [LocalDataManager<Player.Identity>.Entry] = []
				list.reserveCapacity(matchDetails.count * 10)
				for entry in matchDetails {
					let gameStart = entry.object.matchInfo.gameStart
					for player in entry.object.players {
						list.append(LocalDataManager<Player.Identity>.Entry(
							lastUpdate: gameStart,
							object: player.identity
						))
					}
				}
				derivedIdentities = list
			} else {
				derivedIdentities = []
			}
			if payload.playerIdentities != nil || !derivedIdentities.isEmpty {
				var mergedByID: [User.ID: LocalDataManager<Player.Identity>.Entry] = Dictionary(
					minimumCapacity: (payload.playerIdentities?.count ?? 0) + derivedIdentities.count
				)
				for entry in derivedIdentities {
					if let existing = mergedByID[entry.id], existing.lastUpdate >= entry.lastUpdate {
						continue
					}
					mergedByID[entry.id] = entry
				}
				for entry in payload.playerIdentities ?? [] {
					if let existing = mergedByID[entry.id], existing.lastUpdate > entry.lastUpdate {
						continue
					}
					mergedByID[entry.id] = entry
				}
				payload.mergedIdentitiesToImport = Array(mergedByID.values)
				payload.explicitIdentityCount = payload.playerIdentities?.count
				payload.playerIdentities = nil
			}
			
			return payload
		}.value
		
		// Phase 2: Commit validated data into stores.
		await waitUntilStoresLoaded(stores, includeDerivedCaches: true)
		let replaceAll = (options.mode == .replace)
		let provider = LocalDataProvider.shared
		var counts: [BackupModuleKind: Int] = [:]
		
		if let matchLists = validated.matchLists {
			counts[.matchLists] = try await provider.matchListManager.importMatchLists(matchLists, replaceAll: replaceAll)
		}
		if let matchDetails = validated.matchDetails {
			counts[.matchDetails] = try await provider.matchDetailsManager.importEntries(matchDetails, replaceAll: replaceAll)
		}
		if let careers = validated.careerSummaries {
			counts[.careerSummaries] = try await provider.careerSummaryManager.importEntries(careers, replaceAll: replaceAll)
		}
		if let users = validated.users {
			counts[.users] = try await provider.userManager.importEntries(users, replaceAll: replaceAll)
		}
		if let mergedIdentities = validated.mergedIdentitiesToImport {
			let hasExplicitIdentities = validated.explicitIdentityCount != nil
			let importedCount = try await provider.playerIdentityManager.importEntries(
				mergedIdentities,
				replaceAll: replaceAll && hasExplicitIdentities
			)
			if let explicitCount = validated.explicitIdentityCount {
				counts[.playerIdentities] = min(importedCount, explicitCount)
			}
		}
		if let usernames = validated.usernameHistory {
			counts[.usernameHistory] = await stores.usernameHistoryStore.importRecords(usernames, replaceAll: replaceAll)
		}
		if let bookmarks = validated.bookmarks {
			counts[.bookmarks] = stores.bookmarkList.importBookmarks(bookmarks, replaceAll: replaceAll)
		}
		if let lookups = validated.lookupHistory {
			counts[.lookupHistory] = LookupHistory.importEntries(lookups, replaceAll: replaceAll)
		}
		if let shop = validated.shopHistory {
			counts[.shopHistory] = await stores.shopHistoryStore.importDays(shop, replaceAll: replaceAll)
		}
		if let goals = validated.seasonGoals {
			counts[.seasonGoals] = await stores.seasonGoalStore.importGoals(goals, replaceAll: replaceAll)
		}
		if let progress = validated.progressTimeline {
			counts[.progressTimeline] = await stores.progressTimelineStore.importPoints(progress, replaceAll: replaceAll)
		}
		if let presets = validated.loadoutPresets {
			counts[.loadoutPresets] = await stores.loadoutPresetManager.importPresets(presets, replaceAll: replaceAll)
		}
		if let favPresets = validated.favoritesPresets {
			counts[.favoritesPresets] = await stores.loadoutPresetManager.importFavoritesPresets(favPresets, replaceAll: replaceAll)
		}
		if let snapshots = validated.settingsSnapshots {
			counts[.settingsSnapshots] = await stores.playerSettingsSnapshotStore.importSnapshots(snapshots, replaceAll: replaceAll)
		}
		if let friends = validated.socialFriends {
			counts[.socialFriends] = await stores.socialManager.importSocialFriends(friends, replaceAll: replaceAll)
		}
		if let messages = validated.socialMessages {
			counts[.socialMessages] = await stores.socialManager.importSocialMessages(messages, replaceAll: replaceAll)
		}
		if let wishlist = validated.wishlist {
			counts[.wishlist] = await stores.wishlistManager.importEntries(wishlist, replaceAll: replaceAll)
		}
		if let lineups = validated.lineupFavorites {
			counts[.lineupFavorites] = await stores.lineupsManager.importFavorites(lineups, replaceAll: replaceAll)
		}
		if let designs = validated.profileStudioDesigns {
			counts[.profileStudioDesigns] = ProfileStudioStore.importDesignsFromBackup(designs, replaceAll: replaceAll)
		}
		if let crosshairs = validated.savedCrosshairs {
			counts[.savedCrosshairs] = SavedCrosshairStore.importCrosshairsFromBackup(crosshairs, replaceAll: replaceAll)
		}
		if let appSettings = validated.appSettings {
			stores.settings.applySnapshot(appSettings)
			counts[.appSettings] = 1
		}
		
		// Recalculate derived accolades & group performance caches from validated MatchDetails
		if let matchDetails = validated.matchDetails {
			if replaceAll {
				AccoladesCacheStore.shared.clearAll()
				GroupPerformanceCacheStore.shared.clearAll()
			} else if !matchDetails.isEmpty {
				let importedIDs = matchDetails.map(\.id)
				AccoladesCacheStore.shared.remove(matchIDs: importedIDs)
				GroupPerformanceCacheStore.shared.remove(matchIDs: importedIDs)
			}
			var affectedUsers = Set((validated.matchLists ?? []).map(\.id))
			if !options.allManifestPlayersSelected {
				affectedUsers.formUnion(options.selectedPlayerIDs)
			} else {
				affectedUsers.formUnion(stores.accountManager.storedAccounts)
				affectedUsers.formUnion(stores.bookmarkList.bookmarks.map(\.user))
			}
			await AccoladesCacheStore.shared.refreshForImportedUsers(affectedUsers)
			await GroupPerformanceCacheStore.shared.refreshForImportedUsers(affectedUsers)
		} else if validated.matchLists != nil {
			var affectedUsers = Set((validated.matchLists ?? []).map(\.id))
			if options.allManifestPlayersSelected {
				affectedUsers.formUnion(stores.accountManager.storedAccounts)
				affectedUsers.formUnion(stores.bookmarkList.bookmarks.map(\.user))
			}
			await AccoladesCacheStore.shared.refreshForImportedUsers(affectedUsers)
			await GroupPerformanceCacheStore.shared.refreshForImportedUsers(affectedUsers)
		}
		
		return BackupImportSummary(
			trustStatus: archive.trustStatus,
			mode: options.mode,
			importedCounts: counts,
			skippedUnknownModules: validated.skippedUnknownModules
		)
	}
}
