import ReconBoltWidgetCore
import Foundation
import ValorantAPI

struct RecordedAccessoryOffer: Codable, Equatable, Hashable, UntypedStoreItem {
	var itemTypeID: ItemType.ID
	var itemID: LowercaseUUID
	var cost: Int? = nil
	
	var count: Int { 1 }
}

struct RecordedBundleItem: Identifiable, Codable, Equatable, Hashable, UntypedStoreItem {
	var itemTypeID: ItemType.ID
	var itemID: LowercaseUUID
	var count: Int = 1
	var basePrice: Int
	var discountedPrice: Int
	var currencyID: Currency.ID
	var isPromoItem: Bool = false
	
	var id: String { "\(itemTypeID.description)-\(itemID.description)" }
}

struct RecordedBundle: Identifiable, Codable, Equatable, Hashable {
	var assetID: StoreBundle.Asset.ID
	var currencyID: Currency.ID
	var totalPrice: Int
	var baseTotalPrice: Int
	var remainingDuration: TimeInterval? = nil
	var items: [RecordedBundleItem]
	
	var id: StoreBundle.Asset.ID { assetID }
	
	init(
		assetID: StoreBundle.Asset.ID,
		currencyID: Currency.ID,
		totalPrice: Int,
		baseTotalPrice: Int,
		remainingDuration: TimeInterval? = nil,
		items: [RecordedBundleItem]
	) {
		self.assetID = assetID
		self.currencyID = currencyID
		self.totalPrice = totalPrice
		self.baseTotalPrice = baseTotalPrice
		self.remainingDuration = remainingDuration
		self.items = items
	}
	
	init(from bundle: StoreBundle) {
		self.assetID = bundle.assetID
		self.currencyID = bundle.currencyID
		self.totalPrice = bundle.items.reduce(0) { $0 + $1.discountedPrice }
		self.baseTotalPrice = bundle.items.reduce(0) { $0 + $1.basePrice }
		self.remainingDuration = bundle.remainingDuration
		self.items = bundle.items.map { item in
			RecordedBundleItem(
				itemTypeID: item.info.itemTypeID,
				itemID: item.info.itemID,
				count: item.info.count,
				basePrice: item.basePrice,
				discountedPrice: item.discountedPrice,
				currencyID: item.currencyID,
				isPromoItem: item.isPromoItem
			)
		}
	}
}

struct BundleHistoryEntry: Identifiable {
	var id: StoreBundle.Asset.ID { bundle.assetID }
	var bundle: RecordedBundle
	var firstSeenDate: Date
	var lastSeenDate: Date
	var expiresAt: Date?
	var daysRecorded: Int
	
	var isCurrentlyActive: Bool {
		guard let expiresAt else { return false }
		return expiresAt > Date()
	}
}

struct NightMarketHistoryEntry: Identifiable {
	var id: String
	var accountID: User.ID?
	var levelIDs: [Weapon.Skin.Level.ID]
	var prices: [Weapon.Skin.Level.ID: Int]?
	var firstSeenDate: Date
	var lastSeenDate: Date
	var daysRecorded: Int
}

struct ShopCalendarIndex {
	var daysByID: [String: ShopHistoryDay]
	var bundlesByDayID: [String: [RecordedBundle]]
	var sortedDayIDs: [String]
}

struct ShopHistoryDay: Identifiable, Codable, Equatable {
	var id: String // YYYY-MM-DD
	var accountID: User.ID
	var date: Date
	var offerSkinLevelIDs: [Weapon.Skin.Level.ID]
	var offerPrices: [Weapon.Skin.Level.ID: Int]? = nil
	var nightMarketLevelIDs: [Weapon.Skin.Level.ID]?
	var nightMarketPrices: [Weapon.Skin.Level.ID: Int]? = nil
	var accessoryOffers: [RecordedAccessoryOffer]? = nil
	var bundles: [RecordedBundle]? = nil
	var dailyRemainingDuration: TimeInterval? = nil
	
	var expiryDate: Date? {
		guard let dailyRemainingDuration else { return nil }
		return date.addingTimeInterval(dailyRemainingDuration)
	}
	
	var isCurrentlyActive: Bool {
		guard let expiryDate else { return false }
		return expiryDate > Date()
	}
}

struct WishlistAppearanceStats {
	var count: Int
	var lastSeenDate: Date?
}

struct SkinFrequencyStat: Identifiable {
	var id: WeaponSkin.ID { skin.id }
	var skin: WeaponSkin
	var weapon: WeaponInfo
	var levelID: WeaponSkin.Level.ID
	var count: Int
	var lastSeenDate: Date
	var averageIntervalDays: Int?
}

struct AccessoryFrequencyStat: Identifiable {
	var id: String { "\(kind.rawValue)-\(itemID)" }
	var kind: WishlistItemKind
	var itemID: LowercaseUUID
	var levelID: Weapon.Buddy.Level.ID? = nil
	var displayName: String
	var categoryLabel: String
	var image: AssetImage?
	var count: Int
	var lastSeenDate: Date
	var averageIntervalDays: Int?
	var latestCost: Int?
}

@MainActor
final class ShopHistoryStore: ObservableObject {
	private struct AccountDayKey: Hashable {
		var accountID: User.ID
		var id: String
	}
	
	private struct StatsScopeKey: Hashable {
		var accountID: User.ID?
		var version: AssetVersion
	}
	
	private struct AccessoryKey: Hashable {
		var kind: WishlistItemKind
		var itemID: LowercaseUUID
	}
	
	private struct WeekKey: Hashable {
		var year: Int
		var week: Int
	}
	
	private nonisolated static let isoWeekCalendar: Calendar = {
		var cal = Calendar(identifier: .iso8601)
		cal.timeZone = TimeZone(secondsFromGMT: 0)!
		return cal
	}()
	
	private nonisolated static func parseDayIDMiddayUTC(_ dayID: String) -> Date? {
		guard dayID.count == 10 else { return nil }
		let parts = dayID.split(separator: "-")
		guard parts.count == 3,
		      let year = Int(parts[0]),
		      let month = Int(parts[1]),
		      let day = Int(parts[2]) else {
			return nil
		}
		var comps = DateComponents()
		comps.calendar = isoWeekCalendar
		comps.timeZone = TimeZone(secondsFromGMT: 0)
		comps.year = year
		comps.month = month
		comps.day = day
		comps.hour = 12
		return comps.date
	}
	
	private nonisolated static func accessoryWeekKey(for day: ShopHistoryDay) -> WeekKey {
		let utcDate = parseDayIDMiddayUTC(day.id) ?? day.date
		// Accessory Shop resets every Wednesday at 00:00 UTC (01:00 CET / 02:00 CEST).
		// Shifting back 2 days aligns Wednesday 00:00 UTC with ISO-8601 Monday 00:00 UTC.
		let shifted = utcDate.addingTimeInterval(-172_800)
		let comps = isoWeekCalendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: shifted)
		return WeekKey(year: comps.yearForWeekOfYear ?? 0, week: comps.weekOfYear ?? 0)
	}
	
	private struct CachedAccountStats {
		var skinStats: [WeaponSkin.ID: WishlistAppearanceStats]
		var accessoryStats: [AccessoryKey: WishlistAppearanceStats]
	}
	
	@Published var days: [ShopHistoryDay] = [] {
		didSet {
			revision &+= 1
			statsCache.removeAll(keepingCapacity: true)
			skinFrequenciesCache.removeAll(keepingCapacity: true)
			accessoryFrequenciesCache.removeAll(keepingCapacity: true)
			bundleHistoryCache = nil
		}
	}
	@Published private(set) var revision: Int = 0
	@Published private(set) var lastDailyCheckAt: Date?
	@Published private(set) var lastDailyCheckAccountCount: Int
	
	private let filename = "ShopHistory.v1.json"
	private static let lastCheckAtKey = "ShopHistory.lastCheckAt"
	private static let lastCheckCountKey = "ShopHistory.lastCheckAccountCount"
	
	private static let dayFormatter: DateFormatter = {
		let formatter = DateFormatter()
		formatter.locale = Locale(identifier: "en_US_POSIX")
		formatter.timeZone = TimeZone(secondsFromGMT: 0)!
		formatter.dateFormat = "yyyy-MM-dd"
		return formatter
	}()
	
	nonisolated private static let expiryMatchTolerance: TimeInterval = 7_200 // 2h leeway for clock drift
	nonisolated private static let offerDuplicateWindow: TimeInterval = 26 * 3_600
	
	private var hasLoadedFromDisk = false
	private var initialLoadTask: Task<Void, Never>?
	private var pendingSaveTask: Task<Void, Never>?
	private var statsCache: [StatsScopeKey: CachedAccountStats] = [:]
	private var skinFrequenciesCache: [StatsScopeKey: [SkinFrequencyStat]] = [:]
	private var accessoryFrequenciesCache: [StatsScopeKey: [AccessoryFrequencyStat]] = [:]
	private var bundleHistoryCache: [BundleHistoryEntry]? = nil
	
	init() {
		lastDailyCheckAt = UserDefaults.standard.object(forKey: Self.lastCheckAtKey) as? Date
		lastDailyCheckAccountCount = UserDefaults.standard.integer(forKey: Self.lastCheckCountKey)
		initialLoadTask = Task { @MainActor [weak self] in
			guard let self else { return }
			let loaded = await LocalJSONStore.loadAsync([ShopHistoryDay].self, from: self.filename) ?? []
			let deduplicated = await Task.detached(priority: .userInitiated) {
				Self.deduplicateRotations(loaded)
			}.value
			self.mergeDiskDays(deduplicated, originalCount: loaded.count, didChangeOnLoad: deduplicated != loaded)
		}
	}
	
	func waitUntilLoaded() async {
		if let initialLoadTask, !hasLoadedFromDisk {
			await initialLoadTask.value
		}
	}
	
	private func mergeDiskDays(_ diskDays: [ShopHistoryDay], originalCount: Int, didChangeOnLoad: Bool) {
		hasLoadedFromDisk = true
		if days.isEmpty {
			days = diskDays
			if didChangeOnLoad {
				persist()
			}
			return
		}
		let merged = Self.deduplicateRotations(diskDays + days)
		days = merged
		if didChangeOnLoad || merged.count != originalCount {
			persist()
		}
	}
	
	nonisolated static func computeDays(from allDays: [ShopHistoryDay], for accountID: User.ID?) -> [ShopHistoryDay] {
		guard let accountID else { return allDays }
		return allDays.filter { $0.accountID == accountID }
	}
	
	func days(for accountID: User.ID?) -> [ShopHistoryDay] {
		Self.computeDays(from: days, for: accountID)
	}
	
	func dayCount(for accountID: User.ID?) -> Int {
		guard let accountID else { return days.count }
		var count = 0
		for day in days where day.accountID == accountID {
			count += 1
		}
		return count
	}
	
	func firstRecordedDate(for accountID: User.ID?) -> Date? {
		if let accountID {
			return days.last { $0.accountID == accountID }?.date
		}
		return days.last?.date
	}
	
	func recordDailyCheck(accountCount: Int) {
		let now = Date()
		lastDailyCheckAt = now
		lastDailyCheckAccountCount = max(1, accountCount)
		UserDefaults.standard.set(now, forKey: Self.lastCheckAtKey)
		UserDefaults.standard.set(lastDailyCheckAccountCount, forKey: Self.lastCheckCountKey)
	}
	
	private var hasPendingDeferredPersist = false
	
	func record(storefront: Storefront, for accountID: User.ID, persistImmediately: Bool = true) {
		let offerLevels = storefront.dailySkinStore.offers.compactMap { $0.rewards.first?.skinLevel }
		guard !offerLevels.isEmpty else { return }
		
		var recordedOfferPrices: [Weapon.Skin.Level.ID: Int] = [:]
		for offer in storefront.dailySkinStore.offers {
			if let levelID = offer.rewards.first?.skinLevel,
			   let vp = offer.cost[.valorantPoints] {
				recordedOfferPrices[levelID] = vp
			}
		}
		let offerPrices: [Weapon.Skin.Level.ID: Int]? = recordedOfferPrices.isEmpty ? nil : recordedOfferPrices
		
		let nmLevels = storefront.nightMarket?.offers.compactMap { $0.offer.rewards.first?.skinLevel }
		var recordedNMPrices: [Weapon.Skin.Level.ID: Int] = [:]
		if let nmOffers = storefront.nightMarket?.offers {
			for nmOffer in nmOffers {
				if let levelID = nmOffer.offer.rewards.first?.skinLevel,
				   let vp = nmOffer.discountedCosts[.valorantPoints] ?? nmOffer.offer.cost[.valorantPoints] {
					recordedNMPrices[levelID] = vp
				}
			}
		}
		let nmPrices: [Weapon.Skin.Level.ID: Int]? = recordedNMPrices.isEmpty ? nil : recordedNMPrices
		
		let accessories = storefront.accessoryStore.offers?.compactMap { offer -> RecordedAccessoryOffer? in
			guard let reward = offer.offer.rewards.first else { return nil }
			return RecordedAccessoryOffer(
				itemTypeID: reward.itemTypeID,
				itemID: reward.itemID,
				cost: offer.offer.cost[.kingdomCredits]
			)
		}
		let mappedBundles = storefront.featuredBundle.bundles.map(RecordedBundle.init(from:))
		let recordedBundles: [RecordedBundle]? = mappedBundles.isEmpty ? nil : mappedBundles
		let remaining = storefront.dailySkinStore.remainingDuration
		let now = Date()
		let dayKey = Self.rotationKey(now: now, remainingDuration: remaining)
		
		var daysModified = false
		if let existingIdx = days.firstIndex(where: {
			$0.accountID == accountID
			&& Self.isSameRotation(
				$0,
				now: now,
				remaining: remaining,
				offerLevels: offerLevels,
				targetKey: dayKey
			)
		}) {
			let existing = days[existingIdx]
			let contentUnchanged = existing.id == dayKey
				&& existing.offerSkinLevelIDs == offerLevels
				&& (offerPrices == nil || existing.offerPrices == offerPrices)
				&& (nmLevels == nil || existing.nightMarketLevelIDs == nmLevels)
				&& (nmPrices == nil || existing.nightMarketPrices == nmPrices)
				&& (accessories == nil || existing.accessoryOffers == accessories)
				&& (recordedBundles == nil || existing.bundles == recordedBundles)
				&& existing.dailyRemainingDuration != nil
			if !contentUnchanged {
				var updated = existing
				updated.id = dayKey
				updated.dailyRemainingDuration = remaining
				updated.date = max(existing.date, now)
				updated.offerSkinLevelIDs = offerLevels
				updated.offerPrices = offerPrices ?? existing.offerPrices
				updated.nightMarketLevelIDs = nmLevels ?? existing.nightMarketLevelIDs
				updated.nightMarketPrices = nmPrices ?? existing.nightMarketPrices
				updated.accessoryOffers = accessories ?? existing.accessoryOffers
				updated.bundles = recordedBundles ?? existing.bundles
				days[existingIdx] = updated
				days.sort { $0.date > $1.date }
				daysModified = true
			}
		} else {
			let newEntry = ShopHistoryDay(
				id: dayKey,
				accountID: accountID,
				date: now,
				offerSkinLevelIDs: offerLevels,
				offerPrices: offerPrices,
				nightMarketLevelIDs: nmLevels,
				nightMarketPrices: nmPrices,
				accessoryOffers: accessories,
				bundles: recordedBundles,
				dailyRemainingDuration: remaining
			)
			if let insertIdx = days.firstIndex(where: { $0.date <= now }) {
				days.insert(newEntry, at: insertIdx)
			} else {
				days.append(newEntry)
			}
			daysModified = true
		}
		
		let shouldUpdateCheckMetadata = daysModified
			|| lastDailyCheckAt == nil
			|| now.timeIntervalSince(lastDailyCheckAt!) >= 60
		if shouldUpdateCheckMetadata {
			lastDailyCheckAt = now
			if lastDailyCheckAccountCount == 0 {
				lastDailyCheckAccountCount = 1
			}
			UserDefaults.standard.set(now, forKey: Self.lastCheckAtKey)
			UserDefaults.standard.set(lastDailyCheckAccountCount, forKey: Self.lastCheckCountKey)
		}
		if daysModified {
			if persistImmediately {
				hasPendingDeferredPersist = false
				persist()
			} else {
				hasPendingDeferredPersist = true
			}
		}
	}
	
	func flushDeferredPersist() {
		guard hasPendingDeferredPersist else { return }
		hasPendingDeferredPersist = false
		persist()
	}
	
	func appearanceCount(for skinID: Weapon.Skin.ID, accountID: User.ID?, assets: AssetCollection?) -> Int {
		appearanceStats(for: WishlistEntry(skinID: skinID), accountID: accountID, assets: assets).count
	}
	
	func appearanceStats(
		for entry: WishlistEntry,
		accountID: User.ID?,
		assets: AssetCollection?
	) -> WishlistAppearanceStats {
		guard let assets else { return WishlistAppearanceStats(count: 0, lastSeenDate: nil) }
		let stats = cachedAccountStats(for: accountID, assets: assets)
		if entry.kind == .skin {
			return stats.skinStats[entry.skinID] ?? WishlistAppearanceStats(count: 0, lastSeenDate: nil)
		}
		let key = AccessoryKey(kind: entry.kind, itemID: entry.itemID)
		return stats.accessoryStats[key] ?? WishlistAppearanceStats(count: 0, lastSeenDate: nil)
	}
	
	private func cachedAccountStats(for accountID: User.ID?, assets: AssetCollection) -> CachedAccountStats {
		let scopeKey = StatsScopeKey(accountID: accountID, version: assets.version)
		if let cached = statsCache[scopeKey] {
			return cached
		}
		
		var skinStats: [WeaponSkin.ID: WishlistAppearanceStats] = [:]
		var accessoryStats: [AccessoryKey: WishlistAppearanceStats] = [:]
		var seenAccessoryWeeks: [AccessoryKey: Set<WeekKey>] = [:]
		let accountDays = days(for: accountID)
		
		for day in accountDays {
			var seenSkinsInDay: Set<WeaponSkin.ID> = []
			for levelID in day.offerSkinLevelIDs {
				guard let resolved = assets.resolveSkin(levelID),
					  seenSkinsInDay.insert(resolved.skin.id).inserted else { continue }
				var stat = skinStats[resolved.skin.id] ?? WishlistAppearanceStats(count: 0, lastSeenDate: day.date)
				stat.count += 1
				if stat.lastSeenDate == nil || day.date > stat.lastSeenDate! {
					stat.lastSeenDate = day.date
				}
				skinStats[resolved.skin.id] = stat
			}
			if let nm = day.nightMarketLevelIDs {
				for levelID in nm {
					guard let resolved = assets.resolveSkin(levelID),
						  seenSkinsInDay.insert(resolved.skin.id).inserted else { continue }
					var stat = skinStats[resolved.skin.id] ?? WishlistAppearanceStats(count: 0, lastSeenDate: day.date)
					stat.count += 1
					if stat.lastSeenDate == nil || day.date > stat.lastSeenDate! {
						stat.lastSeenDate = day.date
					}
					skinStats[resolved.skin.id] = stat
				}
			}
			if let accessories = day.accessoryOffers {
				let week = Self.accessoryWeekKey(for: day)
				for offer in accessories {
					let kind: WishlistItemKind?
					let resolvedID: LowercaseUUID
					switch offer.itemTypeID {
					case .buddies:
						kind = .buddy
						resolvedID = assets.resolveBuddy(.init(rawID: offer.itemID))?.id.rawID ?? offer.itemID
					case .sprays:
						kind = .spray
						resolvedID = offer.itemID
					case .cards:
						kind = .card
						resolvedID = offer.itemID
					case .titles:
						kind = .title
						resolvedID = offer.itemID
					case .totems:
						kind = .flex
						resolvedID = offer.itemID
					default:
						kind = nil
						resolvedID = offer.itemID
					}
					guard let kind else { continue }
					let key = AccessoryKey(kind: kind, itemID: resolvedID)
					var stat = accessoryStats[key] ?? WishlistAppearanceStats(count: 0, lastSeenDate: day.date)
					if seenAccessoryWeeks[key, default: []].insert(week).inserted {
						stat.count += 1
					}
					if stat.lastSeenDate == nil || day.date > stat.lastSeenDate! {
						stat.lastSeenDate = day.date
					}
					accessoryStats[key] = stat
				}
			}
		}
		
		let built = CachedAccountStats(skinStats: skinStats, accessoryStats: accessoryStats)
		statsCache[scopeKey] = built
		return built
	}
	
	func skinFrequencies(for accountID: User.ID?, assets: AssetCollection?) -> [SkinFrequencyStat] {
		guard let assets else { return [] }
		let scopeKey = StatsScopeKey(accountID: accountID, version: assets.version)
		if let cached = skinFrequenciesCache[scopeKey] {
			return cached
		}
		let result = Self.computeSkinFrequencies(from: days, accountID: accountID, assets: assets)
		skinFrequenciesCache[scopeKey] = result
		return result
	}
	
	nonisolated static func computeSkinFrequencies(
		from allDays: [ShopHistoryDay],
		accountID: User.ID?,
		assets: AssetCollection?
	) -> [SkinFrequencyStat] {
		guard let assets else { return [] }
		let accountDays = computeDays(from: allDays, for: accountID)
		// accountDays is maintained in descending date order; appending yields dates already descending.
		var bySkin: [WeaponSkin.ID: (resolved: ResolvedLevel, count: Int, newest: Date, oldest: Date)] = [:]
		
		for day in accountDays {
			var seenInDay: Set<WeaponSkin.ID> = []
			for levelID in day.offerSkinLevelIDs {
				guard let resolved = assets.resolveSkin(levelID),
					  seenInDay.insert(resolved.skin.id).inserted else { continue }
				if var entry = bySkin[resolved.skin.id] {
					entry.count += 1
					if day.date > entry.newest { entry.newest = day.date }
					if day.date < entry.oldest { entry.oldest = day.date }
					bySkin[resolved.skin.id] = entry
				} else {
					bySkin[resolved.skin.id] = (resolved, 1, day.date, day.date)
				}
			}
		}
		
		return bySkin.values.map { item in
			let avgInterval: Int? = {
				guard item.count >= 2 else { return nil }
				let spanDays = item.newest.timeIntervalSince(item.oldest) / Double(86_400)
				return max(1, Int(round(spanDays / Double(item.count - 1))))
			}()
			return SkinFrequencyStat(
				skin: item.resolved.skin,
				weapon: item.resolved.weapon,
				levelID: item.resolved.level.id,
				count: item.count,
				lastSeenDate: item.newest,
				averageIntervalDays: avgInterval
			)
		}
		.sorted { lhs, rhs in
			if lhs.count != rhs.count { return lhs.count > rhs.count }
			return lhs.lastSeenDate > rhs.lastSeenDate
		}
	}
	
	func accessoryFrequencies(for accountID: User.ID?, assets: AssetCollection?) -> [AccessoryFrequencyStat] {
		guard let assets else { return [] }
		let scopeKey = StatsScopeKey(accountID: accountID, version: assets.version)
		if let cached = accessoryFrequenciesCache[scopeKey] {
			return cached
		}
		let result = Self.computeAccessoryFrequencies(from: days, accountID: accountID, assets: assets)
		accessoryFrequenciesCache[scopeKey] = result
		return result
	}
	
	nonisolated static func computeAccessoryFrequencies(
		from allDays: [ShopHistoryDay],
		accountID: User.ID?,
		assets: AssetCollection?
	) -> [AccessoryFrequencyStat] {
		guard let assets else { return [] }
		
		struct Accumulator {
			var kind: WishlistItemKind
			var itemID: LowercaseUUID
			var levelID: Weapon.Buddy.Level.ID?
			var displayName: String
			var categoryLabel: String
			var image: AssetImage?
			var seenWeeks: Set<WeekKey>
			var newest: Date
			var oldest: Date
			var latestCost: Int?
		}
		
		let accountDays = computeDays(from: allDays, for: accountID)
		var byKey: [AccessoryKey: Accumulator] = [:]
		
		for day in accountDays {
			guard let accessories = day.accessoryOffers, !accessories.isEmpty else { continue }
			let week = Self.accessoryWeekKey(for: day)
			for offer in accessories {
				let kind: WishlistItemKind
				let resolvedID: LowercaseUUID
				let levelID: Weapon.Buddy.Level.ID?
				let displayName: String
				let categoryLabel: String
				let image: AssetImage?
				
				if let buddyLevel = offer.buddy, let info = assets.resolveBuddy(buddyLevel) {
					kind = .buddy
					resolvedID = info.id.rawID
					levelID = buddyLevel
					displayName = info.displayName
					categoryLabel = "Gun Buddy"
					image = info.displayIcon
				} else if let sprayID = offer.spray, let info = assets.sprays[sprayID] {
					kind = .spray
					resolvedID = sprayID.rawID
					levelID = nil
					displayName = info.displayName
					categoryLabel = "Spray"
					image = info.bestIcon
				} else if let cardID = offer.card, let info = assets.playerCards[cardID] {
					kind = .card
					resolvedID = cardID.rawID
					levelID = nil
					displayName = info.displayName
					categoryLabel = "Player Card"
					image = info.smallArt
				} else if let titleID = offer.title, let info = assets.playerTitles[titleID] {
					kind = .title
					resolvedID = titleID.rawID
					levelID = nil
					displayName = info.titleText ?? info.displayName ?? "Title"
					categoryLabel = "Player Title"
					image = nil
				} else if let totemID = offer.totem, let info = assets.flex[totemID] {
					kind = .flex
					resolvedID = totemID.rawID
					levelID = nil
					displayName = info.displayName
					categoryLabel = "Flex"
					image = info.displayIcon
				} else {
					continue
				}
				
				let key = AccessoryKey(kind: kind, itemID: resolvedID)
				
				if var existing = byKey[key] {
					existing.seenWeeks.insert(week)
					if day.date > existing.newest {
						existing.newest = day.date
						if let cost = offer.cost {
							existing.latestCost = cost
						}
					}
					if day.date < existing.oldest {
						existing.oldest = day.date
					}
					if existing.latestCost == nil, let cost = offer.cost {
						existing.latestCost = cost
					}
					byKey[key] = existing
				} else {
					byKey[key] = Accumulator(
						kind: kind,
						itemID: resolvedID,
						levelID: levelID,
						displayName: displayName,
						categoryLabel: categoryLabel,
						image: image,
						seenWeeks: [week],
						newest: day.date,
						oldest: day.date,
						latestCost: offer.cost
					)
				}
			}
		}
		
		return byKey.values.map { item in
			let weekCount = item.seenWeeks.count
			let avgInterval: Int? = {
				guard weekCount >= 2 else { return nil }
				let spanDays = item.newest.timeIntervalSince(item.oldest) / Double(86_400)
				return max(7, Int(round(spanDays / Double(weekCount - 1))))
			}()
			return AccessoryFrequencyStat(
				kind: item.kind,
				itemID: item.itemID,
				levelID: item.levelID,
				displayName: item.displayName,
				categoryLabel: item.categoryLabel,
				image: item.image,
				count: weekCount,
				lastSeenDate: item.newest,
				averageIntervalDays: avgInterval,
				latestCost: item.latestCost
			)
		}
		.sorted { lhs, rhs in
			if lhs.count != rhs.count { return lhs.count > rhs.count }
			return lhs.lastSeenDate > rhs.lastSeenDate
		}
	}
	
	func bundleHistory() -> [BundleHistoryEntry] {
		if let cached = bundleHistoryCache {
			return cached
		}
		let entries = Self.computeBundleHistory(from: days)
		bundleHistoryCache = entries
		return entries
	}
	
	nonisolated static func computeBundleHistory(from allDays: [ShopHistoryDay]) -> [BundleHistoryEntry] {
		struct Accumulator {
			var bundle: RecordedBundle
			var firstSeenDate: Date
			var lastSeenDate: Date
			var latestRecordDate: Date
			var expiresAt: Date?
			var dayIDs: Set<String>
		}
		
		var byAssetID: [StoreBundle.Asset.ID: Accumulator] = [:]
		for day in allDays {
			guard let bundles = day.bundles, !bundles.isEmpty else { continue }
			let displayDate = day.rotationDisplayDate
			for bundle in bundles {
				let candidateExpiry = bundle.remainingDuration.map { day.date.addingTimeInterval($0) }
				if var existing = byAssetID[bundle.assetID] {
					existing.dayIDs.insert(day.id)
					if displayDate < existing.firstSeenDate {
						existing.firstSeenDate = displayDate
					}
					if displayDate > existing.lastSeenDate {
						existing.lastSeenDate = displayDate
					}
					let shouldReplaceBundle: Bool
					if existing.bundle.items.isEmpty != bundle.items.isEmpty {
						shouldReplaceBundle = !bundle.items.isEmpty
					} else {
						shouldReplaceBundle = day.date >= existing.latestRecordDate
					}
					if shouldReplaceBundle {
						existing.bundle = bundle
					}
					if day.date >= existing.latestRecordDate {
						existing.latestRecordDate = day.date
						if let candidateExpiry {
							existing.expiresAt = candidateExpiry
						}
					}
					byAssetID[bundle.assetID] = existing
				} else {
					byAssetID[bundle.assetID] = Accumulator(
						bundle: bundle,
						firstSeenDate: displayDate,
						lastSeenDate: displayDate,
						latestRecordDate: day.date,
						expiresAt: candidateExpiry,
						dayIDs: [day.id]
					)
				}
			}
		}
		
		return byAssetID.values.map { acc in
			BundleHistoryEntry(
				bundle: acc.bundle,
				firstSeenDate: acc.firstSeenDate,
				lastSeenDate: acc.lastSeenDate,
				expiresAt: acc.expiresAt,
				daysRecorded: acc.dayIDs.count
			)
		}
		.sorted { lhs, rhs in
			if lhs.lastSeenDate != rhs.lastSeenDate {
				return lhs.lastSeenDate > rhs.lastSeenDate
			}
			if lhs.isCurrentlyActive != rhs.isCurrentlyActive {
				return lhs.isCurrentlyActive
			}
			return lhs.bundle.assetID.description < rhs.bundle.assetID.description
		}
	}
	
	func nightMarketHistory(for accountID: User.ID?) -> [NightMarketHistoryEntry] {
		Self.computeNightMarketHistory(from: days, accountID: accountID)
	}
	
	nonisolated static func computeNightMarketHistory(
		from allDays: [ShopHistoryDay],
		accountID: User.ID?
	) -> [NightMarketHistoryEntry] {
		struct GroupKey: Hashable {
			var accountID: User.ID?
			var sortedLevelIDs: [String]
		}
		
		struct Accumulator {
			var accountID: User.ID?
			var levelIDs: [Weapon.Skin.Level.ID]
			var prices: [Weapon.Skin.Level.ID: Int]?
			var firstSeenDate: Date
			var lastSeenDate: Date
			var dayIDs: Set<String>
		}
		
		let maxEventGap: TimeInterval = 30 * 24 * 60 * 60
		let chronological = computeDays(from: allDays, for: accountID)
			.filter { !($0.nightMarketLevelIDs ?? []).isEmpty }
			.sorted { lhs, rhs in
				if lhs.rotationDisplayDate != rhs.rotationDisplayDate {
					return lhs.rotationDisplayDate < rhs.rotationDisplayDate
				}
				return lhs.date < rhs.date
			}
		
		var activeByKey: [GroupKey: Int] = [:]
		var accumulators: [Accumulator] = []
		
		for day in chronological {
			guard let nmLevels = day.nightMarketLevelIDs, !nmLevels.isEmpty else { continue }
			let displayDate = day.rotationDisplayDate
			let key = GroupKey(
				accountID: day.accountID,
				sortedLevelIDs: nmLevels.map(\.description).sorted()
			)
			
			if let existingIndex = activeByKey[key],
			   displayDate.timeIntervalSince(accumulators[existingIndex].lastSeenDate) <= maxEventGap {
				accumulators[existingIndex].dayIDs.insert(day.id)
				if displayDate < accumulators[existingIndex].firstSeenDate {
					accumulators[existingIndex].firstSeenDate = displayDate
				}
				if displayDate > accumulators[existingIndex].lastSeenDate {
					accumulators[existingIndex].lastSeenDate = displayDate
				}
				if let prices = day.nightMarketPrices, !prices.isEmpty {
					accumulators[existingIndex].prices = prices
				}
			} else {
				let newIndex = accumulators.count
				accumulators.append(Accumulator(
					accountID: day.accountID,
					levelIDs: nmLevels,
					prices: day.nightMarketPrices,
					firstSeenDate: displayDate,
					lastSeenDate: displayDate,
					dayIDs: [day.id]
				))
				activeByKey[key] = newIndex
			}
		}
		
		return accumulators.map { acc in
			let signature = acc.levelIDs.map(\.description).sorted().joined(separator: ",")
			let accountToken = acc.accountID?.description ?? "all"
			return NightMarketHistoryEntry(
				id: "\(accountToken)-\(Int(acc.firstSeenDate.timeIntervalSince1970))-\(signature)",
				accountID: acc.accountID,
				levelIDs: acc.levelIDs,
				prices: acc.prices,
				firstSeenDate: acc.firstSeenDate,
				lastSeenDate: acc.lastSeenDate,
				daysRecorded: acc.dayIDs.count
			)
		}
		.sorted { lhs, rhs in
			if lhs.lastSeenDate != rhs.lastSeenDate {
				return lhs.lastSeenDate > rhs.lastSeenDate
			}
			return lhs.firstSeenDate > rhs.firstSeenDate
		}
	}
	
	func bundles(forDayID dayID: String, preferredAccountID: User.ID?) -> [RecordedBundle] {
		Self.computeBundles(from: days, forDayID: dayID, preferredAccountID: preferredAccountID)
	}
	
	nonisolated static func computeBundles(
		from allDays: [ShopHistoryDay],
		forDayID dayID: String,
		preferredAccountID: User.ID?
	) -> [RecordedBundle] {
		if let preferredAccountID,
		   let match = allDays.first(where: { $0.accountID == preferredAccountID && $0.id == dayID && !($0.bundles ?? []).isEmpty }),
		   let bundles = match.bundles {
			return bundles
		}
		return allDays.first(where: { $0.id == dayID && !($0.bundles ?? []).isEmpty })?.bundles ?? []
	}
	
	func calendarIndex(for accountID: User.ID?) -> ShopCalendarIndex {
		Self.computeCalendarIndex(from: days, accountID: accountID)
	}
	
	nonisolated static func computeCalendarIndex(
		from allDays: [ShopHistoryDay],
		accountID: User.ID?
	) -> ShopCalendarIndex {
		var daysByID: [String: ShopHistoryDay] = [:]
		var bundlesByDayID: [String: [RecordedBundle]] = [:]
		
		for day in computeDays(from: allDays, for: accountID) {
			if daysByID[day.id] == nil {
				daysByID[day.id] = day
			}
			if let bundles = day.bundles, !bundles.isEmpty, bundlesByDayID[day.id] == nil {
				bundlesByDayID[day.id] = bundles
			}
		}
		
		// Featured bundles are global across accounts, so fall back to any account's bundles recorded for that UTC rotation day.
		for day in allDays {
			if let bundles = day.bundles, !bundles.isEmpty, bundlesByDayID[day.id] == nil {
				bundlesByDayID[day.id] = bundles
			}
		}
		
		let sortedDayIDs = Set(daysByID.keys).union(bundlesByDayID.keys).sorted(by: >)
		return ShopCalendarIndex(
			daysByID: daysByID,
			bundlesByDayID: bundlesByDayID,
			sortedDayIDs: sortedDayIDs
		)
	}
	
	func exportDays(for playerIDs: Set<User.ID>?) -> [ShopHistoryDay] {
		guard let playerIDs else { return days }
		return days.filter { playerIDs.contains($0.accountID) }
	}
	
	@discardableResult
	func importDays(_ incoming: [ShopHistoryDay], replaceAll: Bool) async -> Int {
		await waitUntilLoaded()
		pendingSaveTask?.cancel()
		var working = replaceAll ? [] : days
		var indexByKey: [AccountDayKey: Int] = [:]
		indexByKey.reserveCapacity(working.count + incoming.count)
		for (idx, day) in working.enumerated() {
			indexByKey[AccountDayKey(accountID: day.accountID, id: day.id)] = idx
		}
		var changedCount = 0
		
		for day in incoming {
			let key = AccountDayKey(accountID: day.accountID, id: day.id)
			if let idx = indexByKey[key] {
				if day.date > working[idx].date {
					working[idx] = day
					changedCount += 1
				}
			} else {
				indexByKey[key] = working.count
				working.append(day)
				changedCount += 1
			}
		}
		
		let deduplicated = Self.deduplicateRotations(working)
		days = deduplicated
		await LocalJSONStore.saveAndWait(days, to: filename)
		return replaceAll ? deduplicated.count : changedCount
	}
	
	private nonisolated static let utcDayCalendar: Calendar = {
		var calendar = Calendar(identifier: .gregorian)
		calendar.timeZone = TimeZone(secondsFromGMT: 0)! // safety:constant-utc
		return calendar
	}()
	
	private nonisolated static func formatDayUTC(_ date: Date) -> String {
		let comps = utcDayCalendar.dateComponents([.year, .month, .day], from: date)
		return String(format: "%04d-%02d-%02d", comps.year ?? 0, comps.month ?? 0, comps.day ?? 0)
	}
	
	nonisolated static func rotationKey(now: Date, remainingDuration: TimeInterval?) -> String {
		if let remaining = remainingDuration, remaining > 0, remaining <= 172_800 {
			let expiry = now.addingTimeInterval(remaining)
			// Anchoring 12h before expiry maps every timestamp inside a 24h UTC shop window to the same yyyy-MM-dd key.
			let midpoint = expiry.addingTimeInterval(-43_200)
			return formatDayUTC(midpoint)
		}
		return formatDayUTC(now)
	}
	
	private nonisolated static func isSameRotation(
		_ existing: ShopHistoryDay,
		now: Date,
		remaining: TimeInterval?,
		offerLevels: [Weapon.Skin.Level.ID],
		targetKey: String,
		existingNormalizedKey: String? = nil
	) -> Bool {
		if existing.id == targetKey {
			return true
		}
		let normalizedExisting = existingNormalizedKey ?? existing.dailyRemainingDuration.map {
			rotationKey(now: existing.date, remainingDuration: $0)
		} ?? existing.id
		if normalizedExisting == targetKey {
			return true
		}
		if let existingRemaining = existing.dailyRemainingDuration, existingRemaining > 0,
		   let remaining, remaining > 0 {
			let existingExpiry = existing.date.addingTimeInterval(existingRemaining)
			let newExpiry = now.addingTimeInterval(remaining)
			if abs(existingExpiry.timeIntervalSince(newExpiry)) <= expiryMatchTolerance {
				return true
			}
		}
		if !offerLevels.isEmpty,
		   existing.offerSkinLevelIDs.count == offerLevels.count,
		   abs(now.timeIntervalSince(existing.date)) <= offerDuplicateWindow,
		   Set(existing.offerSkinLevelIDs) == Set(offerLevels) {
			return true
		}
		return false
	}
	
	private nonisolated static func deduplicateRotations(_ input: [ShopHistoryDay]) -> [ShopHistoryDay] {
		var result: [ShopHistoryDay] = []
		result.reserveCapacity(input.count)
		var indexByKey: [AccountDayKey: Int] = [:]
		var recentIndicesByAccount: [User.ID: [Int]] = [:]
		
		let chronological = input.sorted { $0.date < $1.date }
		
		for var entry in chronological {
			let normalizedKey: String
			if let remaining = entry.dailyRemainingDuration, remaining > 0 {
				normalizedKey = rotationKey(now: entry.date, remainingDuration: remaining)
				entry.id = normalizedKey
			} else {
				normalizedKey = entry.id
			}
			
			let exactKey = AccountDayKey(accountID: entry.accountID, id: normalizedKey)
			var matchedIndex = indexByKey[exactKey]
			
			if matchedIndex == nil, let candidates = recentIndicesByAccount[entry.accountID] {
				for idx in candidates.reversed() {
					let existing = result[idx]
					if isSameRotation(
						existing,
						now: entry.date,
						remaining: entry.dailyRemainingDuration,
						offerLevels: entry.offerSkinLevelIDs,
						targetKey: normalizedKey,
						existingNormalizedKey: existing.id
					) {
						matchedIndex = idx
						break
					}
				}
			}
			
			if let matchIdx = matchedIndex {
				let older = result[matchIdx]
				var merged = entry.date >= older.date ? entry : older
				merged.id = normalizedKey.count == 10 ? normalizedKey : merged.id
				merged.offerPrices = entry.offerPrices ?? older.offerPrices
				merged.nightMarketLevelIDs = entry.nightMarketLevelIDs ?? older.nightMarketLevelIDs
				merged.nightMarketPrices = entry.nightMarketPrices ?? older.nightMarketPrices
				merged.accessoryOffers = entry.accessoryOffers ?? older.accessoryOffers
				merged.bundles = entry.bundles ?? older.bundles
				if merged.dailyRemainingDuration == nil {
					merged.dailyRemainingDuration = older.dailyRemainingDuration
				}
				result[matchIdx] = merged
				indexByKey[AccountDayKey(accountID: merged.accountID, id: merged.id)] = matchIdx
			} else {
				let newIndex = result.count
				result.append(entry)
				indexByKey[exactKey] = newIndex
				var recent = recentIndicesByAccount[entry.accountID] ?? []
				recent.append(newIndex)
				if recent.count > 3 {
					recent.removeFirst(recent.count - 3)
				}
				recentIndicesByAccount[entry.accountID] = recent
			}
		}
		
		return result.sorted { $0.date > $1.date }
	}
	
	private func persist() {
		if hasLoadedFromDisk {
			LocalJSONStore.save(days, to: filename)
		} else {
			pendingSaveTask?.cancel()
			pendingSaveTask = Task { @MainActor [weak self] in
				await self?.waitUntilLoaded()
				guard let self, !Task.isCancelled else { return }
				LocalJSONStore.save(self.days, to: self.filename)
			}
		}
	}
}

extension ShopHistoryDay {
	private static let localDayParser: DateFormatter = {
		let formatter = DateFormatter()
		formatter.locale = Locale(identifier: "en_US_POSIX")
		formatter.calendar = Calendar(identifier: .gregorian)
		formatter.timeZone = .autoupdatingCurrent
		formatter.dateFormat = "yyyy-MM-dd"
		return formatter
	}()
	
	/// Calendar-friendly date matching the UTC rotation ID (`yyyy-MM-dd`), avoiding local post-midnight shifts.
	var rotationDisplayDate: Date {
		if id.count == 10, let localDate = Self.localDayParser.date(from: id) {
			return localDate
		}
		return date
	}
}
