import ReconBoltWidgetCore
import Foundation
import CryptoKit
import ValorantAPI

extension BackupService {
	// MARK: - Export
	
	@MainActor
	static func exportBackup(
		options: BackupExportOptions,
		inventory: BackupInventory,
		stores: BackupStores,
		onProgress: (@MainActor (String) -> Void)? = nil
	) async throws -> BackupExportResult {
		guard !options.selectedModules.isEmpty else {
			throw BackupError.emptySelection
		}
		await waitUntilStoresLoaded(stores)
		
		let provider = LocalDataProvider.shared
		let playerFilter: Set<User.ID>? = options.allPlayersSelected ? nil : options.selectedPlayerIDs
		let selectedSet = options.selectedPlayerIDs
		let isSplittingMatches = options.splitMode != .none && options.selectedModules.contains(.matchDetails)
		
		let needMatchLists = options.selectedModules.contains(.matchLists)
			|| (options.selectedModules.contains(.matchDetails) && !isSplittingMatches && !options.allPlayersSelected)
		let matchListIDsToLoad: [User.ID] = needMatchLists
			? (playerFilter.map { Array($0.intersection(Set(inventory.matchIDsByPlayer.keys))) }
				?? Array(inventory.matchIDsByPlayer.keys))
			: []
		let careerIDsToLoad: Set<User.ID> = options.selectedModules.contains(.careerSummaries)
			? (playerFilter.map { $0.intersection(inventory.careerIDs) } ?? inventory.careerIDs)
			: []
		
		// Gather independent disk/store reads concurrently
		async let matchListTask: [LocalDataManager<MatchList>.Entry] = needMatchLists
			? provider.matchListManager.loadEntriesFromDiskOnly(for: matchListIDsToLoad)
			: []
		async let careerTask: [LocalDataManager<CareerSummary>.Entry] = options.selectedModules.contains(.careerSummaries)
			? provider.careerSummaryManager.loadEntriesFromDiskOnly(for: careerIDsToLoad)
			: []
		async let usernameTask: [User.ID: [NameHistoryRecord]] = options.selectedModules.contains(.usernameHistory)
			? stores.usernameHistoryStore.exportRecords(for: playerFilter)
			: [:]
		async let socialTask: (friends: [String: SocialFriendsBackup], messages: [String: [String: [XMPPChatMessage]]]) = (options.selectedModules.contains(.socialFriends) || options.selectedModules.contains(.socialMessages))
			? stores.socialManager.exportSocialData(for: playerFilter)
			: (friends: [:], messages: [:])
		
		let matchListEntries = await matchListTask
		
		let matchDetailEntries: [LocalDataManager<MatchDetails>.Entry]
		if options.selectedModules.contains(.matchDetails) && !isSplittingMatches {
			let targetMatchIDs: Set<Match.ID>
			if options.allPlayersSelected {
				targetMatchIDs = inventory.allCachedMatchDetailIDs
			} else {
				targetMatchIDs = matchListEntries
					.reduce(into: Set<Match.ID>()) { $0.formUnion($1.object.matches.map(\.id)) }
					.intersection(inventory.allCachedMatchDetailIDs)
			}
			matchDetailEntries = await provider.matchDetailsManager.loadEntriesFromDiskOnly(for: targetMatchIDs)
		} else {
			matchDetailEntries = []
		}
		
		// Automatically bundle cached User records for incognito co-players in exported matches
		var incognitoParticipantIDs: Set<User.ID> = []
		if !isSplittingMatches,
		   (options.selectedModules.contains(.users) || options.selectedModules.contains(.playerIdentities)),
		   playerFilter != nil {
			for entry in matchDetailEntries {
				for player in entry.object.players where player.gameName.isEmpty {
					incognitoParticipantIDs.insert(player.id)
				}
			}
		}
		
		let userIDsToLoad: Set<User.ID> = options.selectedModules.contains(.users)
			? (playerFilter.map { $0.union(incognitoParticipantIDs).intersection(inventory.userIDs) } ?? inventory.userIDs)
			: []
		let identityIDsToLoad: Set<User.ID> = options.selectedModules.contains(.playerIdentities)
			? (playerFilter.map { $0.union(incognitoParticipantIDs).intersection(inventory.identityIDs) } ?? inventory.identityIDs)
			: []
		
		async let userTask: [LocalDataManager<User>.Entry] = options.selectedModules.contains(.users)
			? provider.userManager.loadEntriesFromDiskOnly(for: userIDsToLoad)
			: []
		async let identityTask: [LocalDataManager<Player.Identity>.Entry] = options.selectedModules.contains(.playerIdentities)
			? provider.playerIdentityManager.loadEntriesFromDiskOnly(for: identityIDsToLoad)
			: []
		
		let careerEntries = await careerTask
		let userEntries = await userTask
		let identityEntries = await identityTask
		let usernameRecords = await usernameTask
		let socialExport = await socialTask
		
		let bookmarks = options.selectedModules.contains(.bookmarks)
			? stores.bookmarkList.exportBookmarks(for: playerFilter)
			: []
		
		let lookupHistory = options.selectedModules.contains(.lookupHistory)
			? LookupHistory.exportEntries(for: playerFilter)
			: []
		
		let shopHistory = options.selectedModules.contains(.shopHistory)
			? stores.shopHistoryStore.exportDays(for: playerFilter)
			: []
		
		let seasonGoals = options.selectedModules.contains(.seasonGoals)
			? stores.seasonGoalStore.exportGoals(for: playerFilter)
			: []
		
		let progressTimeline = options.selectedModules.contains(.progressTimeline)
			? stores.progressTimelineStore.exportPoints(for: playerFilter)
			: []
		
		let loadoutPresets = options.selectedModules.contains(.loadoutPresets)
			? stores.loadoutPresetManager.exportPresets(for: playerFilter)
			: []
		
		let favoritesPresets = options.selectedModules.contains(.favoritesPresets)
			? stores.loadoutPresetManager.exportFavoritesPresets(for: playerFilter)
			: []
		
		let settingsSnapshots = options.selectedModules.contains(.settingsSnapshots)
			? stores.playerSettingsSnapshotStore.exportSnapshots(for: playerFilter)
			: []
		
		let wishlistEntries = options.selectedModules.contains(.wishlist)
			? stores.wishlistManager.entries
			: []
		
		let lineupFavorites = options.selectedModules.contains(.lineupFavorites)
			? stores.lineupsManager.favorites
			: []
		
		let profileStudioDesigns = options.selectedModules.contains(.profileStudioDesigns)
			? ProfileStudioStore.exportDesignsForBackup()
			: []
		
		let savedCrosshairs = options.selectedModules.contains(.savedCrosshairs)
			? SavedCrosshairStore.exportCrosshairsForBackup()
			: []
		
		let appSettingsSnapshot: AppSettings.BackupSnapshot? = options.selectedModules.contains(.appSettings)
			? stores.settings.exportSnapshot()
			: nil
		
		let playerSummaries = inventory.players
			.filter { options.allPlayersSelected || selectedSet.contains($0.id) }
			.map { $0.toSummary() }
		
		let appVersion = appVersionString
		let selectedModules = options.selectedModules
		let password = options.password
		let socialFriendsPayload = selectedModules.contains(.socialFriends) ? socialExport.friends : [:]
		let socialMessagesPayload = selectedModules.contains(.socialMessages) ? socialExport.messages : [:]
		let exportedMatchListEntries = selectedModules.contains(.matchLists) ? matchListEntries : []
		
		@Sendable func appendNonMatchModules(
			to builder: inout BackupContainer.StreamingBuilder,
			using encoder: JSONEncoder
		) throws -> (moduleCount: Int, totalItems: Int, kinds: Set<BackupModuleKind>) {
			var moduleCount = 0
			var totalItems = 0
			var kinds: Set<BackupModuleKind> = []
			
			func appendModule<T: Encodable>(_ kind: BackupModuleKind, value: T, itemCount: Int) throws {
				guard itemCount > 0 else { return }
				let json = try encoder.encode(value)
				try builder.addModule(
					kindID: kind.rawValue,
					schemaVersion: BackupModuleKind.currentSchemaVersion,
					itemCount: itemCount,
					rawJSON: json
				)
				moduleCount += 1
				totalItems += itemCount
				kinds.insert(kind)
			}
			
			if selectedModules.contains(.matchLists) {
				try appendModule(.matchLists, value: exportedMatchListEntries, itemCount: exportedMatchListEntries.count)
			}
			if selectedModules.contains(.careerSummaries) {
				try appendModule(.careerSummaries, value: careerEntries, itemCount: careerEntries.count)
			}
			if selectedModules.contains(.users) {
				try appendModule(.users, value: userEntries, itemCount: userEntries.count)
			}
			if selectedModules.contains(.playerIdentities) {
				try appendModule(.playerIdentities, value: identityEntries, itemCount: identityEntries.count)
			}
			if selectedModules.contains(.usernameHistory) {
				try appendModule(.usernameHistory, value: usernameRecords, itemCount: usernameRecords.count)
			}
			if selectedModules.contains(.bookmarks) {
				try appendModule(.bookmarks, value: bookmarks, itemCount: bookmarks.count)
			}
			if selectedModules.contains(.lookupHistory) {
				try appendModule(.lookupHistory, value: lookupHistory, itemCount: lookupHistory.count)
			}
			if selectedModules.contains(.shopHistory) {
				try appendModule(.shopHistory, value: shopHistory, itemCount: shopHistory.count)
			}
			if selectedModules.contains(.seasonGoals) {
				try appendModule(.seasonGoals, value: seasonGoals, itemCount: seasonGoals.count)
			}
			if selectedModules.contains(.progressTimeline) {
				try appendModule(.progressTimeline, value: progressTimeline, itemCount: progressTimeline.count)
			}
			if selectedModules.contains(.loadoutPresets) {
				try appendModule(.loadoutPresets, value: loadoutPresets, itemCount: loadoutPresets.count)
			}
			if selectedModules.contains(.favoritesPresets) {
				try appendModule(.favoritesPresets, value: favoritesPresets, itemCount: favoritesPresets.count)
			}
			if selectedModules.contains(.settingsSnapshots) {
				try appendModule(.settingsSnapshots, value: settingsSnapshots, itemCount: settingsSnapshots.count)
			}
			if selectedModules.contains(.socialFriends) {
				try appendModule(.socialFriends, value: socialFriendsPayload, itemCount: socialFriendsPayload.count)
			}
			if selectedModules.contains(.socialMessages) {
				let msgCount = socialMessagesPayload.values.reduce(0) { acc, convs in
					acc + convs.values.reduce(0) { $0 + $1.count }
				}
				try appendModule(.socialMessages, value: socialMessagesPayload, itemCount: msgCount)
			}
			if selectedModules.contains(.wishlist) {
				try appendModule(.wishlist, value: wishlistEntries, itemCount: wishlistEntries.count)
			}
			if selectedModules.contains(.lineupFavorites) {
				try appendModule(.lineupFavorites, value: lineupFavorites, itemCount: lineupFavorites.count)
			}
			if selectedModules.contains(.profileStudioDesigns) {
				try appendModule(.profileStudioDesigns, value: profileStudioDesigns, itemCount: profileStudioDesigns.count)
			}
			if selectedModules.contains(.savedCrosshairs) {
				try appendModule(.savedCrosshairs, value: savedCrosshairs, itemCount: savedCrosshairs.count)
			}
			if let appSettingsSnapshot, selectedModules.contains(.appSettings) {
				try appendModule(.appSettings, value: appSettingsSnapshot, itemCount: 1)
			}
			return (moduleCount, totalItems, kinds)
		}
		
		if !isSplittingMatches {
			onProgress?("Building verified archive…")
			return try await Task.detached(priority: .userInitiated) {
				let encoder = BackupCoders.makeEncoder()
				var builder = try BackupContainer.StreamingBuilder(
					appVersion: appVersion,
					players: playerSummaries,
					password: password,
					expectedModuleCount: selectedModules.count
				)
				var summary = try appendNonMatchModules(to: &builder, using: encoder)
				if selectedModules.contains(.matchDetails) && !matchDetailEntries.isEmpty {
					let json = try encoder.encode(matchDetailEntries)
					try builder.addModule(
						kindID: BackupModuleKind.matchDetails.rawValue,
						schemaVersion: BackupModuleKind.currentSchemaVersion,
						itemCount: matchDetailEntries.count,
						rawJSON: json
					)
					summary.moduleCount += 1
					summary.totalItems += matchDetailEntries.count
				}
				
				guard summary.moduleCount > 0 else {
					throw BackupError.emptySelection
				}
				
				let built = try builder.finalize()
				let formatter = DateFormatter()
				formatter.locale = Locale(identifier: "en_US_POSIX")
				formatter.dateFormat = "yyyy-MM-dd-HHmm"
				let filename = "ReconBolt-Backup-\(formatter.string(from: built.manifest.createdAt)).rbbackup"
				let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
				try built.data.write(to: tempURL, options: .atomic)
				
				let part = BackupExportPart(
					fileURL: tempURL,
					byteCount: Int64(built.data.count),
					label: "Complete Backup",
					moduleCount: summary.moduleCount,
					itemCount: summary.totalItems
				)
				return BackupExportResult(
					parts: [part],
					moduleCount: summary.moduleCount,
					totalItems: summary.totalItems,
					playerCount: playerSummaries.count,
					fingerprint: built.fingerprint,
					isEncrypted: password?.isEmpty == false
				)
			}.value
		}
		
		// Split-by-period multi-file export
		let effectivePlayers = options.allPlayersSelected ? inventory.allPlayerIDs : options.selectedPlayerIDs
		let allBuckets = inventory.computePeriodBuckets(mode: options.splitMode, selectedPlayers: effectivePlayers)
		let selectedBuckets = options.selectedPeriodIDs.map { ids in
			allBuckets.filter { ids.contains($0.id) }
		} ?? allBuckets
		
		let stampFormatter = DateFormatter()
		stampFormatter.locale = Locale(identifier: "en_US_POSIX")
		stampFormatter.dateFormat = "yyyy-MM-dd-HHmm"
		let exportDate = Date()
		let exportStamp = stampFormatter.string(from: exportDate)
		
		var parts: [BackupExportPart] = []
		var uniqueModules: Set<BackupModuleKind> = []
		var totalItems = 0
		var fingerprint = ""
		
		do {
			// Part 0: Core Data (all non-matchDetails modules) if any non-empty module exists
			let hasPotentialCoreModules = !selectedModules.subtracting([.matchDetails]).isEmpty
			if hasPotentialCoreModules {
				try Task.checkCancellation()
				onProgress?("Building Core Data archive…")
				let coreResult: (part: BackupExportPart, fingerprint: String, kinds: Set<BackupModuleKind>)? = try await Task.detached(priority: .userInitiated) {
					let encoder = BackupCoders.makeEncoder()
					var builder = try BackupContainer.StreamingBuilder(
						createdAt: exportDate,
						appVersion: appVersion,
						players: playerSummaries,
						password: password,
						expectedModuleCount: max(1, selectedModules.count - 1)
					)
					let summary = try appendNonMatchModules(to: &builder, using: encoder)
					guard summary.moduleCount > 0 else { return nil }
					let built = try builder.finalize()
					let filename = "ReconBolt-Backup-\(exportStamp)-Core.rbbackup"
					let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
					try built.data.write(to: tempURL, options: .atomic)
					let part = BackupExportPart(
						fileURL: tempURL,
						byteCount: Int64(built.data.count),
						label: "Core Data & Settings",
						moduleCount: summary.moduleCount,
						itemCount: summary.totalItems
					)
					return (part, built.fingerprint, summary.kinds)
				}.value
				
				if let coreResult {
					parts.append(coreResult.part)
					uniqueModules.formUnion(coreResult.kinds)
					totalItems += coreResult.part.itemCount
					fingerprint = coreResult.fingerprint
				}
			}
			
			// Period Parts: sequential load -> encode -> write -> release RAM before next bucket
			for (index, bucket) in selectedBuckets.enumerated() {
				try Task.checkCancellation()
				onProgress?("Exporting \(bucket.displayTitle) (\(index + 1)/\(selectedBuckets.count))…")
				
				let periodMatches = await provider.matchDetailsManager.loadEntriesFromDiskOnly(for: bucket.matchIDs)
				guard !periodMatches.isEmpty else { continue }
				
				var periodIncognitoIDs: Set<User.ID> = []
				if playerFilter != nil && (selectedModules.contains(.users) || selectedModules.contains(.playerIdentities)) {
					for entry in periodMatches {
						for player in entry.object.players where player.gameName.isEmpty {
							periodIncognitoIDs.insert(player.id)
						}
					}
				}
				let periodUserIDs = selectedModules.contains(.users)
					? periodIncognitoIDs.intersection(inventory.userIDs)
					: []
				let periodIdentityIDs = selectedModules.contains(.playerIdentities)
					? periodIncognitoIDs.intersection(inventory.identityIDs)
					: []
				
				async let periodUsersTask: [LocalDataManager<User>.Entry] = periodUserIDs.isEmpty
					? []
					: provider.userManager.loadEntriesFromDiskOnly(for: periodUserIDs)
				async let periodIdentitiesTask: [LocalDataManager<Player.Identity>.Entry] = periodIdentityIDs.isEmpty
					? []
					: provider.playerIdentityManager.loadEntriesFromDiskOnly(for: periodIdentityIDs)
				
				let periodUsers = await periodUsersTask
				let periodIdentities = await periodIdentitiesTask
				
				let periodResult: (part: BackupExportPart, fingerprint: String, kinds: Set<BackupModuleKind>) = try await Task.detached(priority: .userInitiated) {
					let encoder = BackupCoders.makeEncoder()
					var builder = try BackupContainer.StreamingBuilder(
						createdAt: exportDate,
						appVersion: appVersion,
						players: playerSummaries,
						password: password,
						expectedModuleCount: 3
					)
					var modCount = 0
					var itemsCount = 0
					var kinds: Set<BackupModuleKind> = [.matchDetails]
					
					let matchJSON = try encoder.encode(periodMatches)
					try builder.addModule(
						kindID: BackupModuleKind.matchDetails.rawValue,
						schemaVersion: BackupModuleKind.currentSchemaVersion,
						itemCount: periodMatches.count,
						rawJSON: matchJSON
					)
					modCount += 1
					itemsCount += periodMatches.count
					
					if !periodUsers.isEmpty {
						let uJSON = try encoder.encode(periodUsers)
						try builder.addModule(
							kindID: BackupModuleKind.users.rawValue,
							schemaVersion: BackupModuleKind.currentSchemaVersion,
							itemCount: periodUsers.count,
							rawJSON: uJSON
						)
						modCount += 1
						itemsCount += periodUsers.count
						kinds.insert(.users)
					}
					if !periodIdentities.isEmpty {
						let idJSON = try encoder.encode(periodIdentities)
						try builder.addModule(
							kindID: BackupModuleKind.playerIdentities.rawValue,
							schemaVersion: BackupModuleKind.currentSchemaVersion,
							itemCount: periodIdentities.count,
							rawJSON: idJSON
						)
						modCount += 1
						itemsCount += periodIdentities.count
						kinds.insert(.playerIdentities)
					}
					
					let built = try builder.finalize()
					let filename = "ReconBolt-Backup-\(exportStamp)-Matches-\(bucket.shortFilenameTag).rbbackup"
					let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
					try built.data.write(to: tempURL, options: .atomic)
					let part = BackupExportPart(
						fileURL: tempURL,
						byteCount: Int64(built.data.count),
						label: bucket.displayTitle,
						moduleCount: modCount,
						itemCount: itemsCount
					)
					return (part, built.fingerprint, kinds)
				}.value
				
				parts.append(periodResult.part)
				uniqueModules.formUnion(periodResult.kinds)
				totalItems += periodResult.part.itemCount
				if fingerprint.isEmpty {
					fingerprint = periodResult.fingerprint
				}
			}
			
			guard !parts.isEmpty else {
				throw BackupError.emptySelection
			}
			
			return BackupExportResult(
				parts: parts,
				moduleCount: uniqueModules.count,
				totalItems: totalItems,
				playerCount: playerSummaries.count,
				fingerprint: fingerprint,
				isEncrypted: password?.isEmpty == false
			)
		} catch {
			for part in parts {
				try? FileManager.default.removeItem(at: part.fileURL)
			}
			throw error
		}
	}
}
