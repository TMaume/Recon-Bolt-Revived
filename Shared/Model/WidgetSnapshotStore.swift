import Foundation
@preconcurrency import ValorantAPI

public enum WidgetSnapshotStore {
	private static func filename(kind: String, accountID: User.ID?) -> String {
		let scope = accountID?.rawID.description ?? "active"
		return "widget-snapshots/\(kind)_\(scope).json"
	}
	
	// MARK: - Storefront
	
	public struct StoreSnapshot: Codable, Sendable {
		public struct SkinOffer: Codable, Sendable {
			public var skinID: WeaponSkin.ID?
			public var name: String
			public var priceVP: Int?
			public var tierID: ContentTier.ID?
			public var iconURL: URL?
			public var tierIconURL: URL?
			public var isWishlisted: Bool
			
			public init(
				skinID: WeaponSkin.ID?,
				name: String,
				priceVP: Int?,
				tierID: ContentTier.ID?,
				iconURL: URL?,
				tierIconURL: URL?,
				isWishlisted: Bool
			) {
				self.skinID = skinID
				self.name = name
				self.priceVP = priceVP
				self.tierID = tierID
				self.iconURL = iconURL
				self.tierIconURL = tierIconURL
				self.isWishlisted = isWishlisted
			}
		}
		
		public var accountID: User.ID?
		public var fetchedAt: Date
		public var nextRefresh: Date
		public var skins: [SkinOffer]
		public var nightMarketWishlistCount: Int
		public var accessoryWishlistCount: Int
		
		public init(
			accountID: User.ID?,
			fetchedAt: Date,
			nextRefresh: Date,
			skins: [SkinOffer],
			nightMarketWishlistCount: Int,
			accessoryWishlistCount: Int
		) {
			self.accountID = accountID
			self.fetchedAt = fetchedAt
			self.nextRefresh = nextRefresh
			self.skins = skins
			self.nightMarketWishlistCount = nightMarketWishlistCount
			self.accessoryWishlistCount = accessoryWishlistCount
		}
	}
	
	public static func buildStoreSnapshot(
		storefront: Storefront,
		accountID: User.ID,
		assets: AssetCollection,
		wishlistEntries: [WishlistEntry],
		fetchDate: Date = .now
	) -> StoreSnapshot {
		let dailySkins: [StoreSnapshot.SkinOffer] = storefront.dailySkinStore.offers.compactMap { offer in
			guard let reward = offer.rewards.first,
				  let resolved = assets.resolveSkin(.init(rawID: reward.itemID)) else {
				return nil
			}
			let tier = resolved.skin.contentTierID.flatMap { assets.contentTiers[$0] }
			let isWishlisted = WishlistManager.isOfferWishlisted(offer, entries: wishlistEntries, assets: assets)
			return StoreSnapshot.SkinOffer(
				skinID: resolved.skin.id,
				name: resolved.displayName,
				priceVP: offer.cost[.valorantPoints],
				tierID: tier?.id,
				iconURL: resolved.displayIcon?.url,
				tierIconURL: tier?.displayIcon.url,
				isWishlisted: isWishlisted
			)
		}
		
		let nightMarketHits = storefront.nightMarket?.offers.count {
			WishlistManager.isOfferWishlisted($0.offer, entries: wishlistEntries, assets: assets)
		} ?? 0
		
		let accessoryHits = storefront.accessoryStore.offers?.count {
			WishlistManager.isOfferWishlisted($0.offer, entries: wishlistEntries, assets: assets)
		} ?? 0
		
		return StoreSnapshot(
			accountID: accountID,
			fetchedAt: fetchDate,
			nextRefresh: fetchDate.addingTimeInterval(storefront.dailySkinStore.remainingDuration + 1),
			skins: dailySkins,
			nightMarketWishlistCount: nightMarketHits,
			accessoryWishlistCount: accessoryHits
		)
	}
	
	public static func saveStore(_ snapshot: StoreSnapshot, reloadWidget: Bool = false) {
		LocalJSONStore.save(snapshot, to: filename(kind: "store", accountID: snapshot.accountID)) {
			if reloadWidget {
				SharedAppGroup.reloadWidget(.viewStore)
			}
		}
	}
	
	public static func loadStore(for accountID: User.ID?) async -> StoreSnapshot? {
		await LocalJSONStore.loadAsync(StoreSnapshot.self, from: filename(kind: "store", accountID: accountID))
	}
	
	// MARK: - Missions
	
	public struct MissionsSnapshot: Codable, Sendable {
		public struct WeeklyItem: Codable, Sendable {
			public var name: String
			public var progress: Int?
			public var toComplete: Int
			public var isComplete: Bool
			
			public init(name: String, progress: Int?, toComplete: Int, isComplete: Bool) {
				self.name = name
				self.progress = progress
				self.toComplete = toComplete
				self.isComplete = isComplete
			}
		}
		
		public var accountID: User.ID?
		public var fetchedAt: Date
		public var dailyMilestones: [DailyTicketProgress.Milestone]
		public var dailyRefresh: Date?
		public var weeklyRefresh: Date?
		public var weeklies: [WeeklyItem]
		public var queuedWeeklyCount: Int
		
		public init(
			accountID: User.ID?,
			fetchedAt: Date,
			dailyMilestones: [DailyTicketProgress.Milestone],
			dailyRefresh: Date?,
			weeklyRefresh: Date?,
			weeklies: [WeeklyItem],
			queuedWeeklyCount: Int
		) {
			self.accountID = accountID
			self.fetchedAt = fetchedAt
			self.dailyMilestones = dailyMilestones
			self.dailyRefresh = dailyRefresh
			self.weeklyRefresh = weeklyRefresh
			self.weeklies = weeklies
			self.queuedWeeklyCount = queuedWeeklyCount
		}
	}
	
	public static func buildMissionsSnapshot(
		contracts: ResolvedContracts,
		accountID: User.ID,
		assets: AssetCollection?,
		fetchDate: Date = .now
	) -> MissionsSnapshot {
		let weeklyItems: [MissionsSnapshot.WeeklyItem] = contracts.weeklies.map { item in
			if let info = item.info {
				let resolved = ResolvedMission(info: info, mission: item.mission, assets: assets)
				return MissionsSnapshot.WeeklyItem(
					name: resolved.name,
					progress: resolved.progress,
					toComplete: resolved.toComplete,
					isComplete: item.mission.isComplete
				)
			}
			return MissionsSnapshot.WeeklyItem(
				name: "Weekly Mission",
				progress: nil,
				toComplete: 1,
				isComplete: item.mission.isComplete
			)
		}
		
		return MissionsSnapshot(
			accountID: accountID,
			fetchedAt: fetchDate,
			dailyMilestones: contracts.daily.milestones,
			dailyRefresh: contracts.dailyRefresh,
			weeklyRefresh: contracts.weeklyRefresh,
			weeklies: weeklyItems,
			queuedWeeklyCount: contracts.queuedUpWeeklies?.count ?? 0
		)
	}
	
	public static func saveMissions(_ snapshot: MissionsSnapshot, reloadWidget: Bool = false) {
		LocalJSONStore.save(snapshot, to: filename(kind: "missions", accountID: snapshot.accountID)) {
			if reloadWidget {
				SharedAppGroup.reloadWidget(.viewMissions)
			}
		}
	}
	
	public static func loadMissions(for accountID: User.ID?) async -> MissionsSnapshot? {
		await LocalJSONStore.loadAsync(MissionsSnapshot.self, from: filename(kind: "missions", accountID: accountID))
	}
	
	// MARK: - Battle Pass
	
	public struct BattlePassSnapshot: Codable, Sendable {
		public var accountID: User.ID?
		public var fetchedAt: Date
		public var title: String
		public var currentLevel: Int
		public var totalLevels: Int
		public var levelXP: Int
		public var levelTotalXP: Int
		public var earnedXP: Int
		public var totalXP: Int
		public var daysRemaining: Int
		public var dailyXPRequired: Int
		public var nextRewardName: String?
		public var nextRewardIconURL: URL?
		public var actEndDate: Date?
		public var includeEpilogue: Bool
		
		public init(
			accountID: User.ID?,
			fetchedAt: Date,
			title: String,
			currentLevel: Int,
			totalLevels: Int,
			levelXP: Int,
			levelTotalXP: Int,
			earnedXP: Int,
			totalXP: Int,
			daysRemaining: Int,
			dailyXPRequired: Int,
			nextRewardName: String?,
			nextRewardIconURL: URL?,
			actEndDate: Date?,
			includeEpilogue: Bool
		) {
			self.accountID = accountID
			self.fetchedAt = fetchedAt
			self.title = title
			self.currentLevel = currentLevel
			self.totalLevels = totalLevels
			self.levelXP = levelXP
			self.levelTotalXP = levelTotalXP
			self.earnedXP = earnedXP
			self.totalXP = totalXP
			self.daysRemaining = daysRemaining
			self.dailyXPRequired = dailyXPRequired
			self.nextRewardName = nextRewardName
			self.nextRewardIconURL = nextRewardIconURL
			self.actEndDate = actEndDate
			self.includeEpilogue = includeEpilogue
		}
	}
	
	public static func buildBattlePassSnapshot(
		contracts: ResolvedContracts,
		accountID: User.ID,
		assets: AssetCollection?,
		seasons: SeasonCollection.Accessor?,
		includeEpilogue: Bool = true,
		fetchDate: Date = .now
	) -> BattlePassSnapshot? {
		guard let (info, progress) = PassPlanner.currentBattlePass(in: contracts, assets: assets, seasons: seasons) else {
			return nil
		}
		let act = info.content.seasonID.flatMap { seasons?.act($0) } ?? seasons?.currentAct()
		let stats = PassPlanner.levelProgress(contract: info, details: progress, includeEpilogue: includeEpilogue)
		let levels = (includeEpilogue ? info.content.chapters : info.content.chapters.filter { !$0.isEpilogue })
			.flatMap(\.levels)
		let nextLevel = stats.currentLevel < levels.count ? levels[stats.currentLevel] : nil
		let planner = PassPlanner(
			totalXPRequired: stats.totalXP,
			currentXP: stats.earnedXP,
			endDate: act?.timeSpan.end
		)
		let nextRewardName = nextLevel.map { PassPlanner.rewardTitle(for: $0.reward, assets: assets) }
		let nextRewardIconURL = nextLevel.flatMap { PassPlanner.rewardIcon(for: $0.reward, assets: assets)?.url }
		
		return BattlePassSnapshot(
			accountID: accountID,
			fetchedAt: fetchDate,
			title: info.displayName,
			currentLevel: stats.currentLevel,
			totalLevels: stats.totalLevels,
			levelXP: stats.levelXP,
			levelTotalXP: stats.levelTotalXP,
			earnedXP: stats.earnedXP,
			totalXP: stats.totalXP,
			daysRemaining: planner.daysRemaining,
			dailyXPRequired: planner.dailyXPRequired,
			nextRewardName: nextRewardName,
			nextRewardIconURL: nextRewardIconURL,
			actEndDate: act?.timeSpan.end,
			includeEpilogue: includeEpilogue
		)
	}
	
	public static func saveBattlePass(_ snapshot: BattlePassSnapshot, reloadWidget: Bool = false) {
		let suffix = snapshot.includeEpilogue ? "epilogue" : "base"
		LocalJSONStore.save(snapshot, to: filename(kind: "battlepass_\(suffix)", accountID: snapshot.accountID)) {
			if reloadWidget {
				SharedAppGroup.reloadWidget(.viewBattlePass)
			}
		}
	}
	
	public static func loadBattlePass(for accountID: User.ID?, includeEpilogue: Bool = true) async -> BattlePassSnapshot? {
		let suffix = includeEpilogue ? "epilogue" : "base"
		return await LocalJSONStore.loadAsync(
			BattlePassSnapshot.self,
			from: filename(kind: "battlepass_\(suffix)", accountID: accountID)
		)
	}
}
