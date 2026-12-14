import XCTest
import CryptoKit
import ValorantAPI
#if canImport(ReconBoltCore)
@testable import ReconBoltCore
#else
@testable import Recon_Bolt
#endif

final class CoreLogicTests: XCTestCase {
	func testCrosshairCodecRoundTrip() throws {
		let samples = [
			"0;s;1;P;c;5;h;0;m;1;0l;4;0o;2;0a;1;0f;0;1b;0",
			"0;P;c;8;u;FF8000FF;h;1;d;1;z;4;0b;0;1b;0",
			"0;s;1;c;0;P;c;1;0g;1;0l;5;0v;3;0o;2;0a;1;1b;0;A;c;5;d;1;z;2;0b;0;1b;0",
		]
		for sample in samples {
			let parsed = try XCTUnwrap(CrosshairCodeCodec.parse(sample))
			let reencoded = CrosshairCodeCodec.encode(parsed)
			let reparsed = try XCTUnwrap(CrosshairCodeCodec.parse(reencoded))
			XCTAssertEqual(parsed.primary, reparsed.primary)
			XCTAssertEqual(parsed.ads, reparsed.ads)
			XCTAssertEqual(parsed.usePrimaryForADS, reparsed.usePrimaryForADS)
			XCTAssertEqual(parsed.useAdvancedOptions, reparsed.useAdvancedOptions)
		}
		XCTAssertNil(CrosshairCodeCodec.parse("   "))
		XCTAssertEqual(CrosshairCodeCodec.normalizeHexRGBA("#ff8000"), "FF8000FF")
		XCTAssertEqual(CrosshairCodeCodec.normalizeHexRGBA("123456ab"), "123456AB")
	}
	
	func testShopHistoryRotationKeyStability() {
		let calendar = Calendar(identifier: .gregorian)
		var comps = DateComponents()
		comps.timeZone = TimeZone(secondsFromGMT: 0)
		comps.year = 2026
		comps.month = 12
		comps.day = 14
		comps.hour = 0
		comps.minute = 5
		let justAfterMidnight = calendar.date(from: comps)!
		let nearEnd = justAfterMidnight.addingTimeInterval(23 * 3600 + 50 * 60)
		
		let keyStart = ShopHistoryStore.rotationKey(now: justAfterMidnight, remainingDuration: 23 * 3600 + 55 * 60)
		let keyEnd = ShopHistoryStore.rotationKey(now: nearEnd, remainingDuration: 5 * 60)
		XCTAssertEqual(keyStart, "2026-12-14")
		XCTAssertEqual(keyStart, keyEnd)
		
		let fallbackKey = ShopHistoryStore.rotationKey(now: justAfterMidnight, remainingDuration: nil)
		XCTAssertEqual(fallbackKey, "2026-12-14")
	}
	
	@MainActor
	func testLookupHistoryDeduplicationAndCap() {
		let backup = LookupHistory.exportEntries(for: nil)
		defer { _ = LookupHistory.importEntries(backup, replaceAll: true) }
		
		_ = LookupHistory.importEntries([], replaceAll: true)
		let history = LookupHistory()
		let firstID = User.ID()
		history.lookedUp(firstID, location: .europe)
		for _ in 0..<60 {
			history.lookedUp(User.ID(), location: .northAmerica)
		}
		XCTAssertEqual(history.entries.count, 50)
		XCTAssertFalse(history.entries.contains { $0.user == firstID })
		
		let repeatedID = history.entries.last!.user
		history.lookedUp(repeatedID, location: .asiaPacific)
		XCTAssertEqual(history.entries.count, 50)
		XCTAssertEqual(history.entries.first?.user, repeatedID)
		XCTAssertEqual(history.entries.first?.location, .asiaPacific)
	}
	
	func testBackupCryptoAndArchiveRoundTrip() throws {
		let payload = Data(#"{"hello":"world","items":[1,2,3]}"#.utf8)
		let compressed = try BackupCrypto.compressLZFSE(payload)
		let decompressed = try BackupCrypto.decompressLZFSE(compressed, expectedSize: payload.count)
		XCTAssertEqual(decompressed, payload)
		
		let salt = try BackupCrypto.randomBytes(count: 16)
		let master = try BackupCrypto.derivePBKDF2Key(password: "correct-horse", salt: salt, iterations: 10_000)
		let (encKey, authKey) = BackupCrypto.deriveEncryptionAndAuthKeys(masterKey: master, salt: salt)
		let aad = Data("test-aad".utf8)
		let ciphertext = try BackupCrypto.encryptModule(payload, using: encKey, aad: aad)
		XCTAssertEqual(try BackupCrypto.decryptModule(ciphertext, using: encKey, aad: aad), payload)
		XCTAssertThrowsError(try BackupCrypto.decryptModule(ciphertext, using: encKey, aad: Data("bad-aad".utf8)))
		
		let mac = BackupCrypto.computePasswordHMAC(for: payload, using: authKey)
		XCTAssertTrue(BackupCrypto.verifyPasswordHMAC(mac, for: payload, using: authKey))
		XCTAssertFalse(BackupCrypto.verifyPasswordHMAC(mac, for: Data("tampered".utf8), using: authKey))
		
		let module = BackupContainer.RawModuleInput(
			kindID: BackupModuleKind.wishlist.rawValue,
			schemaVersion: 1,
			itemCount: 1,
			rawJSON: payload
		)
		let built = try BackupContainer.buildArchive(
			appVersion: "2.5.1",
			players: [],
			modules: [module],
			password: "secret"
		)
		let verified = try BackupContainer.inspectArchive(built.data)
		XCTAssertTrue(verified.isPasswordEncrypted)
		XCTAssertThrowsError(try BackupContainer.unlockEncryptionKey(for: verified, password: "wrong"))
		let unlocked = try BackupContainer.unlockEncryptionKey(for: verified, password: "secret")
		let descriptor = try XCTUnwrap(verified.manifest.modules.first)
		let extracted = try BackupContainer.extractModuleJSON(descriptor: descriptor, from: verified, encryptionKey: unlocked)
		XCTAssertEqual(extracted, payload)
	}
	
	func testLegacyAppSettingsBackupDecodingAndValidation() throws {
		let legacyJSON = Data("""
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
			"matchRetentionDays": 14,
			"keepsOwnMatches": true,
			"keepsBookmarkedMatches": true,
			"keepsUnlinkedMatches": false
		}
		""".utf8)
		let decoded = try JSONDecoder().decode(AppSettings.BackupSnapshot.self, from: legacyJSON)
		XCTAssertTrue(decoded.enableLiveActivities)
		XCTAssertFalse(decoded.notifyBattlePassEndingSoon)
		XCTAssertFalse(decoded.quietHoursEnabled)
		XCTAssertEqual(decoded.quietHoursStartHour, 23)
		XCTAssertEqual(decoded.quietHoursEndHour, 8)
		XCTAssertNoThrow(try BackupSemanticValidator.validateAppSettings(decoded))
	}
	
	func testNotificationQuietHoursAndBattlePassReminders() {
		var calendar = Calendar(identifier: .gregorian)
		calendar.timeZone = TimeZone(secondsFromGMT: 0)!
		let makeUTC: (Int, Int, Int) -> Date = { day, hour, minute in
			calendar.date(from: DateComponents(
				timeZone: calendar.timeZone,
				year: 2026,
				month: 12,
				day: day,
				hour: hour,
				minute: minute
			))!
		}
		
		let night = makeUTC(14, 23, 30)
		let adjustedNight = StoreNotificationScheduleMath.adjustForQuietHours(
			night,
			enabled: true,
			startHour: 23,
			endHour: 8,
			calendar: calendar
		)
		XCTAssertEqual(adjustedNight, makeUTC(15, 8, 0))
		
		let earlyMorning = makeUTC(15, 7, 59)
		let adjustedMorning = StoreNotificationScheduleMath.adjustForQuietHours(
			earlyMorning,
			enabled: true,
			startHour: 23,
			endHour: 8,
			calendar: calendar
		)
		XCTAssertEqual(adjustedMorning, makeUTC(15, 8, 0))
		
		let daytime = makeUTC(15, 8, 0)
		XCTAssertEqual(
			StoreNotificationScheduleMath.adjustForQuietHours(daytime, enabled: true, startHour: 23, endHour: 8, calendar: calendar),
			daytime
		)
		
		let bpEnd = makeUTC(20, 12, 0)
		let now = makeUTC(14, 12, 0)
		let reminders = StoreNotificationScheduleMath.battlePassReminderDates(
			endDate: bpEnd,
			leadTimeHours: 24,
			isComplete: false,
			now: now
		)
		XCTAssertEqual(reminders.map(\.remainingHours), [72, 24])
		XCTAssertTrue(StoreNotificationScheduleMath.battlePassReminderDates(
			endDate: bpEnd,
			leadTimeHours: 24,
			isComplete: true,
			now: now
		).isEmpty)
		
		let longItems = (1...4).map { idx in
			MatchedWishlistOffer(
				name: "Extremely Long Weapon Skin Name Number \(idx) Vandal",
				priceText: "2,175 VP",
				accountName: nil,
				accountID: nil,
				isAccessory: false
			)
		}
		let content = StoreNotificationContentBuilder.wishlistMatch(items: longItems, accountNames: ["Main"])
		XCTAssertLessThanOrEqual(content.body.count, 140)
	}
	
	func testWidgetInteractiveStateCyclingAndClearing() {
		let scope = "unit-test-\(UUID().uuidString)"
		defer {
			WidgetInteractiveState.clearRecentInteraction(for: scope)
			WidgetInteractiveState.clearRecentInteraction(for: "lastMatch.\(scope)")
			WidgetInteractiveState.clearRecentInteraction(for: "topAgent.\(scope)")
		}
		
		XCTAssertEqual(WidgetInteractiveState.stepLastMatchIndex(for: scope, delta: 1, count: 0), 0)
		XCTAssertEqual(WidgetInteractiveState.stepLastMatchIndex(for: scope, delta: -1, count: 5), 4)
		XCTAssertEqual(WidgetInteractiveState.stepLastMatchIndex(for: scope, delta: 2, count: 5), 1)
		XCTAssertTrue(WidgetInteractiveState.wasRecentlyInteracted(for: "lastMatch.\(scope)"))
		WidgetInteractiveState.clearRecentInteraction(for: "lastMatch.\(scope)")
		XCTAssertFalse(WidgetInteractiveState.wasRecentlyInteracted(for: "lastMatch.\(scope)"))
		
		var sorts: [TopAgentWidgetSort] = []
		for _ in 0..<4 {
			sorts.append(WidgetInteractiveState.cycleTopAgentSort(for: scope))
		}
		XCTAssertEqual(sorts.last, .mastery)
	}
	
	func testContractInfoDecodesPremiumRewardScheduleID() throws {
		let json = Data("""
		{
			"relationType": "Season",
			"relationUuid": "00000000-0000-0000-0000-000000000001",
			"chapters": [],
			"premiumVPCost": 1000,
			"premiumRewardScheduleUuid": "abcdef00-1111-2222-3333-444455556666"
		}
		""".utf8)
		let decoded = try JSONDecoder().decode(ContractInfo.Content.self, from: json)
		XCTAssertEqual(decoded.premiumVPCost, 1000)
		XCTAssertEqual(decoded.premiumRewardScheduleID, "abcdef00-1111-2222-3333-444455556666")
	}
}
