import XCTest
import ValorantAPI
#if canImport(ReconBoltCore)
@testable import ReconBoltCore
#else
@testable import Recon_Bolt
#endif

final class BackupAndStoreTests: XCTestCase {
	private func makeUTCDate(year: Int, month: Int, day: Int, hour: Int = 12, minute: Int = 0) throws -> Date {
		var calendar = Calendar(identifier: .gregorian)
		calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
		let comps = DateComponents(timeZone: calendar.timeZone, year: year, month: month, day: day, hour: hour, minute: minute)
		return try XCTUnwrap(calendar.date(from: comps))
	}
	
	private func makeModule(kind: BackupModuleKind = .wishlist, json: String = #"{"items":[1,2,3]}"#) -> BackupContainer.RawModuleInput {
		BackupContainer.RawModuleInput(
			kindID: kind.rawValue,
			schemaVersion: 1,
			itemCount: 1,
			rawJSON: Data(json.utf8)
		)
	}
	
	func testUnencryptedBackupArchiveRoundTrip() throws {
		let module = makeModule(kind: .wishlist, json: #"{"skins":["vandal"]}"#)
		let built = try BackupContainer.buildArchive(
			appVersion: "2.6.0",
			players: [],
			modules: [module],
			password: nil
		)
		let verified = try BackupContainer.inspectArchive(built.data)
		XCTAssertFalse(verified.isPasswordEncrypted)
		let descriptor = try XCTUnwrap(verified.manifest.modules.first)
		let extracted = try BackupContainer.extractModuleJSON(descriptor: descriptor, from: verified, encryptionKey: nil)
		XCTAssertEqual(extracted, module.rawJSON)
	}
	
	func testBackupArchiveRejectsCorruptedMagicTruncationAndTampering() throws {
		let built = try BackupContainer.buildArchive(appVersion: "2.6.0", players: [], modules: [makeModule()], password: nil)
		
		var badMagic = built.data
		badMagic[0] ^= 0xFF
		XCTAssertThrowsError(try BackupContainer.inspectArchive(badMagic)) { error in
			guard case BackupError.invalidFormat = error else {
				return XCTFail("Expected invalidFormat, got \(error)")
			}
		}
		
		let truncated = built.data.prefix(max(1, built.data.count / 2))
		XCTAssertThrowsError(try BackupContainer.inspectArchive(Data(truncated))) { error in
			guard case BackupError.invalidFormat = error else {
				return XCTFail("Expected invalidFormat, got \(error)")
			}
		}
		
		var trailing = built.data
		trailing.append(0x00)
		XCTAssertThrowsError(try BackupContainer.inspectArchive(trailing)) { error in
			guard case BackupError.integrityViolation = error else {
				return XCTFail("Expected integrityViolation, got \(error)")
			}
		}
	}
	
	func testEncryptedBackupRejectsWrongPassword() throws {
		let built = try BackupContainer.buildArchive(
			appVersion: "2.6.0",
			players: [],
			modules: [makeModule()],
			password: "strong-password"
		)
		let verified = try BackupContainer.inspectArchive(built.data)
		XCTAssertTrue(verified.isPasswordEncrypted)
		XCTAssertThrowsError(try BackupContainer.unlockEncryptionKey(for: verified, password: "wrong-password")) { error in
			guard case BackupError.wrongPassword = error else {
				return XCTFail("Expected wrongPassword, got \(error)")
			}
		}
		let key = try BackupContainer.unlockEncryptionKey(for: verified, password: "strong-password")
		let descriptor = try XCTUnwrap(verified.manifest.modules.first)
		let extracted = try BackupContainer.extractModuleJSON(descriptor: descriptor, from: verified, encryptionKey: key)
		XCTAssertEqual(extracted, makeModule().rawJSON)
	}
	
	func testBackupPlayerSelectionStoreRoundTrip() {
		let previous = BackupPlayerSelectionStore.load()
		defer {
			if let previous {
				BackupPlayerSelectionStore.save(previous)
			} else {
				BackupPlayerSelectionStore.clear()
			}
		}
		
		let idA = User.ID()
		let idB = User.ID()
		let idC = User.ID()
		
		BackupPlayerSelectionStore.clear()
		XCTAssertNil(BackupPlayerSelectionStore.load())
		XCTAssertNil(BackupPlayerSelectionStore.resolvedSelection(within: [idA, idB]))
		
		BackupPlayerSelectionStore.save(.all)
		XCTAssertEqual(BackupPlayerSelectionStore.load(), .all)
		XCTAssertEqual(BackupPlayerSelectionStore.resolvedSelection(within: [idA, idB]), [idA, idB])
		
		BackupPlayerSelectionStore.save(.specific([idA, idC]))
		XCTAssertEqual(BackupPlayerSelectionStore.resolvedSelection(within: [idA, idB]), [idA])
		XCTAssertNil(BackupPlayerSelectionStore.resolvedSelection(within: [idB]))
		
		BackupPlayerSelectionStore.save(.specific([]))
		XCTAssertEqual(BackupPlayerSelectionStore.resolvedSelection(within: [idA]), [])
	}
	
	func testBackupSemanticValidatorChecksBounds() throws {
		let validSettings = Data("""
		{
			"theme": "dark",
			"customAccentColorComponents": "",
			"autoOpenMatchDetails": false,
			"vibrateOnMatchFound": true,
			"isCompactListStyle": false,
			"autoDownloadMatches": true,
			"copyPlayerNames": true,
			"openProfileDirectly": false,
			"sortOfflineByLastSeen": true,
			"friendsSortOrder": "defaultOrder",
			"clearWebSignInDataOnOpen": true,
			"matchRetentionDays": 30,
			"keepsOwnMatches": true,
			"keepsBookmarkedMatches": true,
			"keepsUnlinkedMatches": false,
			"notificationLeadTimeHours": 24,
			"quietHoursEnabled": true,
			"quietHoursStartHour": 23,
			"quietHoursEndHour": 8
		}
		""".utf8)
		var snapshot = try JSONDecoder().decode(AppSettings.BackupSnapshot.self, from: validSettings)
		XCTAssertNoThrow(try BackupSemanticValidator.validateAppSettings(snapshot))
		snapshot.quietHoursStartHour = 25
		XCTAssertThrowsError(try BackupSemanticValidator.validateAppSettings(snapshot))
		
		let badDay = ShopHistoryDay(id: "bad", accountID: User.ID(), date: Date(), offerSkinLevelIDs: [])
		XCTAssertThrowsError(try BackupSemanticValidator.validateShopHistory([badDay]))
		
		let validCrosshair = CrosshairProfile(name: "Main")
		XCTAssertNoThrow(try BackupSemanticValidator.validateSavedCrosshairs([validCrosshair]))
		let badCrosshair = CrosshairProfile(name: String(repeating: "x", count: 200))
		XCTAssertThrowsError(try BackupSemanticValidator.validateSavedCrosshairs([badCrosshair]))
		
		let validBookmark = BookmarkList.Entry(user: User.ID(), location: .europe)
		XCTAssertNoThrow(try BackupSemanticValidator.validateBookmarks([validBookmark]))
		let badBookmark = BookmarkList.Entry(user: User.ID(), location: Location(region: "", shard: "eu"))
		XCTAssertThrowsError(try BackupSemanticValidator.validateBookmarks([badBookmark]))
		
		let validLineup = try JSONDecoder().decode(LineupGuide.self, from: Data(#"{"id":"l1","title":"A Main"}"#.utf8))
		XCTAssertNoThrow(try BackupSemanticValidator.validateLineupFavorites([validLineup]))
		let longID = String(repeating: "a", count: 140)
		let badLineup = try JSONDecoder().decode(LineupGuide.self, from: Data(#"{"id":"\#(longID)","title":"A"}"#.utf8))
		XCTAssertThrowsError(try BackupSemanticValidator.validateLineupFavorites([badLineup]))
	}
	
	func testShopHistoryRotationKeyAndLegacyDecoding() throws {
		let beforeMidnight = try makeUTCDate(year: 2026, month: 12, day: 14, hour: 23, minute: 50)
		let afterMidnight = try makeUTCDate(year: 2026, month: 12, day: 15, hour: 0, minute: 10)
		XCTAssertEqual(ShopHistoryStore.rotationKey(now: beforeMidnight, remainingDuration: 600), "2026-12-14")
		XCTAssertEqual(ShopHistoryStore.rotationKey(now: afterMidnight, remainingDuration: 85_800), "2026-12-15")
		XCTAssertEqual(ShopHistoryStore.rotationKey(now: afterMidnight, remainingDuration: nil), "2026-12-15")
		
		let accountID = User.ID()
		let legacyJSON = Data("""
		{
			"id": "2026-12-14",
			"accountID": "\(accountID.description)",
			"date": 0,
			"offerSkinLevelIDs": []
		}
		""".utf8)
		let decoded = try JSONDecoder().decode(ShopHistoryDay.self, from: legacyJSON)
		XCTAssertEqual(decoded.id, "2026-12-14")
		XCTAssertEqual(decoded.accountID, accountID)
		XCTAssertNil(decoded.nightMarketLevelIDs)
		XCTAssertNil(decoded.bundles)
		XCTAssertNil(decoded.offerPrices)
		
		let roundTripped = try JSONDecoder().decode(ShopHistoryDay.self, from: JSONEncoder().encode(decoded))
		XCTAssertEqual(decoded, roundTripped)
	}
	
	@MainActor
	func testShopHistoryImportExportAndIndexes() async throws {
		let store = ShopHistoryStore()
		await store.waitUntilLoaded()
		let backup = store.exportDays(for: nil)
		defer {
			Task { @MainActor in
				await store.importDays(backup, replaceAll: true)
			}
		}
		
		let accountA = User.ID()
		let accountB = User.ID()
		let dayDate = try makeUTCDate(year: 2026, month: 12, day: 10, hour: 12)
		let skinLevel = Weapon.Skin.Level.ID()
		let bundleAssetID = StoreBundle.Asset.ID()
		let currencyID = Currency.ID()
		let bundle = RecordedBundle(
			assetID: bundleAssetID,
			currencyID: currencyID,
			totalPrice: 3550,
			baseTotalPrice: 5100,
			remainingDuration: 86_400,
			items: []
		)
		let dayA = ShopHistoryDay(
			id: "2026-12-10",
			accountID: accountA,
			date: dayDate,
			offerSkinLevelIDs: [skinLevel],
			nightMarketLevelIDs: [skinLevel],
			bundles: [bundle]
		)
		let dayB = ShopHistoryDay(
			id: "2026-12-11",
			accountID: accountB,
			date: dayDate.addingTimeInterval(86_400),
			offerSkinLevelIDs: []
		)
		
		let imported = await store.importDays([dayA, dayB], replaceAll: true)
		XCTAssertEqual(imported, 2)
		XCTAssertEqual(store.exportDays(for: [accountA]).count, 1)
		XCTAssertEqual(store.calendarIndex(for: accountA).sortedDayIDs, ["2026-12-10"])
		XCTAssertEqual(store.nightMarketHistory(for: accountA).count, 1)
		XCTAssertEqual(store.bundleHistory().count, 1)
		XCTAssertEqual(store.bundleHistory().first?.id, bundleAssetID)
	}
	
	func testWidgetLinkMakeURLRoundTrip() throws {
		let userID = User.ID()
		let matchID = Match.ID()
		let link = WidgetLink(
			account: userID,
			destination: .lastMatch(matchID, userID),
			timelinesToReload: .viewLastMatch
		)
		let url = link.makeURL()
		let parsed = try XCTUnwrap(try WidgetLink(from: url))
		XCTAssertEqual(parsed.account, userID)
		XCTAssertEqual(parsed.timelinesToReload, .viewLastMatch)
		if case .lastMatch(let parsedMatch, let parsedUser) = parsed.destination {
			XCTAssertEqual(parsedMatch, matchID)
			XCTAssertEqual(parsedUser, userID)
		} else {
			XCTFail("Unexpected destination: \(String(describing: parsed.destination))")
		}
	}
}
