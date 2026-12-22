import Foundation
import AppIntents
import SwiftUI
import UIKit
import WidgetKit
import ValorantAPI
import ReconBoltWidgetCore

@available(iOS 17.0, *)
struct StepLastMatchIntent: AppIntent {
	static var title: LocalizedStringResource = "Switch Match"
	static var description = IntentDescription("Step backward or forward through recent matches in the Last Match widget.")
	static var isDiscoverable: Bool = false
	
	@Parameter(title: "Delta")
	var delta: Int
	
	@Parameter(title: "Match Count")
	var matchCount: Int
	
	@Parameter(title: "Account Scope")
	var accountScope: String
	
	init() {
		self.delta = 1
		self.matchCount = 5
		self.accountScope = "active"
	}
	
	init(delta: Int, matchCount: Int, accountScope: String) {
		self.delta = delta
		self.matchCount = matchCount
		self.accountScope = accountScope
	}
	
	func perform() async throws -> some IntentResult {
		WidgetInteractiveState.stepLastMatchIndex(for: accountScope, delta: delta, count: matchCount)
		WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.viewLastMatch.rawValue)
		return .result()
	}
}

@available(iOS 17.0, *)
struct CycleTopAgentSortIntent: AppIntent {
	static var title: LocalizedStringResource = "Cycle Top Agent Sort"
	static var description = IntentDescription("Cycle between Mastery, Win Rate, K/D, and Matches in the Top Agents widget.")
	static var isDiscoverable: Bool = false
	
	@Parameter(title: "Account Scope")
	var accountScope: String
	
	init() {
		self.accountScope = "active"
	}
	
	init(accountScope: String) {
		self.accountScope = accountScope
	}
	
	func perform() async throws -> some IntentResult {
		WidgetInteractiveState.cycleTopAgentSort(for: accountScope)
		WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.viewTopAgent.rawValue)
		return .result()
	}
}

@available(iOS 17.0, *)
struct ToggleStoreWishlistIntent: AppIntent {
	static var title: LocalizedStringResource = "Toggle Skin Wishlist"
	static var description = IntentDescription("Add or remove a daily shop skin from your Recon Bolt wishlist.")
	static var isDiscoverable: Bool = false
	
	@Parameter(title: "Skin ID")
	var skinID: String
	
	@Parameter(title: "Account ID")
	var accountID: String
	
	init() {
		self.skinID = ""
		self.accountID = ""
	}
	
	init(skinID: String, accountID: String) {
		self.skinID = skinID
		self.accountID = accountID
	}
	
	func perform() async throws -> some IntentResult {
		if let resolvedSkinID = WeaponSkin.ID(skinID) {
			let resolvedAccountID = accountID.isEmpty ? nil : User.ID(accountID)
			await WidgetInteractiveActions.toggleStoreSkinWishlist(skinID: resolvedSkinID, accountID: resolvedAccountID)
		}
		return .result()
	}
}

@available(iOS 17.0, *)
struct RefreshReconWidgetIntent: AppIntent {
	static var title: LocalizedStringResource = "Refresh Widget"
	static var description = IntentDescription("Reload a Recon Bolt widget timeline.")
	static var isDiscoverable: Bool = false
	
	@Parameter(title: "Widget Kind")
	var widgetKind: String
	
	@Parameter(title: "Account Scope", default: "")
	var accountScope: String
	
	init() {
		self.widgetKind = WidgetKind.viewFriends.rawValue
		self.accountScope = ""
	}
	
	init(kind: WidgetKind, accountScope: String = "") {
		self.widgetKind = kind.rawValue
		self.accountScope = accountScope
	}
	
	func perform() async throws -> some IntentResult {
		if widgetKind == WidgetKind.viewStore.rawValue {
			if accountScope.isEmpty {
				WidgetInteractiveState.clearAllStoreRecentInteractions()
			} else {
				WidgetInteractiveState.clearRecentInteraction(for: "store.\(accountScope)")
			}
		}
		WidgetCenter.shared.reloadTimelines(ofKind: widgetKind)
		return .result()
	}
}

@available(iOS 17.0, *)
struct CopySavedCrosshairIntent: AppIntent {
	static var title: LocalizedStringResource = "Copy Crosshair Code"
	static var description = IntentDescription("Copy a saved Recon Bolt crosshair share code to the clipboard.")
	static var isDiscoverable: Bool = true
	
	@Parameter(title: "Crosshair Name", default: "")
	var crosshairName: String
	
	init() {
		self.crosshairName = ""
	}
	
	init(crosshairName: String) {
		self.crosshairName = crosshairName
	}
	
	func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
		let saved = await LocalJSONStore.loadAsync(
			[CrosshairProfile].self,
			from: SavedCrosshairStore.storageFilename
		) ?? []
		let candidates = saved.isEmpty ? CrosshairProfile.presets : saved
		let query = crosshairName.trimmingCharacters(in: .whitespacesAndNewlines)
		let matched: CrosshairProfile? = query.isEmpty
			? candidates.first
			: candidates.first { $0.name.localizedCaseInsensitiveContains(query) }
		
		guard let profile = matched ?? candidates.first else {
			let msg = "No saved crosshairs found in Recon Bolt."
			return .result(value: "", dialog: IntentDialog(stringLiteral: msg))
		}
		let code = profile.shareCode
		UIPasteboard.general.string = code
		return .result(
			value: code,
			dialog: IntentDialog(stringLiteral: "Copied \(profile.name) crosshair code.")
		)
	}
}

@available(iOS 17.0, *)
struct CheckDailyShopIntent: AppIntent {
	static var title: LocalizedStringResource = "Check Valorant Shop"
	static var description = IntentDescription("Read your cached Valorant daily shop skins and wishlist matches.")
	static var isDiscoverable: Bool = true
	
	func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog & ShowsSnippetView {
		let activeID = await MainActor.run { AccountManager().activeAccount?.session.userID }
		WidgetInteractiveState.clearAllStoreRecentInteractions()
		WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.viewStore.rawValue)
		
		guard let snapshot = await WidgetSnapshotStore.loadStore(for: activeID),
			  !snapshot.skins.isEmpty else {
			let msg = "No cached daily shop found. Open Recon Bolt to sync your store."
			return .result(
				value: msg,
				dialog: IntentDialog(stringLiteral: msg),
				view: StoreQuickSummarySnippetView(skins: [])
			)
		}
		
		let itemList = snapshot.skins.map { skin -> String in
			let hit = skin.isWishlisted ? " [Wishlist]" : ""
			if let price = skin.priceVP {
				return "\(skin.name) (\(price) VP)\(hit)"
			}
			return "\(skin.name)\(hit)"
		}.joined(separator: ", ")
		let hitsCount = snapshot.skins.count(where: \.isWishlisted)
		let hitSuffix = hitsCount > 0 ? " \(hitsCount) wishlist hit(s)!" : ""
		let summary = "Daily shop: \(itemList).\(hitSuffix)"
		return .result(
			value: summary,
			dialog: IntentDialog(stringLiteral: summary),
			view: StoreQuickSummarySnippetView(skins: snapshot.skins)
		)
	}
}

@available(iOS 17.0, *)
private struct StoreQuickSummarySnippetView: View {
	let skins: [WidgetSnapshotStore.StoreSnapshot.SkinOffer]
	
	var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			HStack(spacing: 6) {
				Image(systemName: "bag.fill")
					.foregroundStyle(Color.accentColor)
				Text("Valorant Daily Shop")
					.font(.headline)
				Spacer()
				let hits = skins.count(where: \.isWishlisted)
				if hits > 0 {
					Text("♥ \(hits)")
						.font(.caption.bold())
						.padding(.horizontal, 8)
						.padding(.vertical, 3)
						.background(Color.yellow.opacity(Double(0.22)), in: Capsule())
				}
			}
			if skins.isEmpty {
				Text("Open Recon Bolt to sync your storefront.")
					.font(.subheadline)
					.foregroundStyle(.secondary)
			} else {
				ForEach(Array(skins.prefix(4).enumerated()), id: \.offset) { _, skin in
					HStack(spacing: 8) {
						Image(systemName: skin.isWishlisted ? "heart.fill" : "sparkles")
							.font(.caption)
							.foregroundStyle(skin.isWishlisted ? Color.yellow : Color.secondary)
						Text(skin.name)
							.font(.subheadline.weight(skin.isWishlisted ? .semibold : .regular))
							.lineLimit(1)
						Spacer()
						if let price = skin.priceVP {
							Text("\(price) VP")
								.font(.caption.monospacedDigit())
								.foregroundStyle(.secondary)
						}
					}
				}
			}
		}
		.padding(14)
	}
}

@available(iOS 17.0, *)
struct StepStoreAccessoryPageIntent: AppIntent {
	static var title: LocalizedStringResource = "Switch Store Widget Skins"
	static var isDiscoverable: Bool = false
	
	@Parameter(title: "Account Scope", default: "")
	var accountScope: String
	
	init() {
		self.accountScope = ""
	}
	
	init(accountScope: String) {
		self.accountScope = accountScope
	}
	
	func perform() async throws -> some IntentResult {
		WidgetInteractiveState.toggleStoreAccessoryPage(for: accountScope)
		WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.viewStore.rawValue)
		return .result()
	}
}

@available(iOS 17.0, *)
struct CheckRankIntent: AppIntent {
	static var title: LocalizedStringResource = "Check Valorant Rank & RR"
	static var description = IntentDescription("Read your cached Valorant competitive rank, RR, and latest match change.")
	static var isDiscoverable: Bool = true
	
	func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog & ShowsSnippetView {
		let (account, assets) = await MainActor.run {
			(AccountManager().activeAccount, AssetManager().assets)
		}
		guard let account,
			  let summary = await LocalDataProvider.shared.careerSummaryManager.cachedObject(for: account.session.userID) else {
			let msg = "No cached rank data found. Open Recon Bolt to sync your career."
			return .result(
				value: msg,
				dialog: IntentDialog(stringLiteral: msg),
				view: RankSummarySnippetView(rankName: nil, rr: 0, lastDelta: nil)
			)
		}
		
		let userID = account.session.userID
		let config = await GameConfigManager().config(for: account.location)
		let seasons = config.flatMap { assets?.seasons.with($0) }
		let act = seasons?.currentAct()
		let seasonInfo = summary.competitiveInfo?.inSeason(act?.id)
		let tierInfo = seasons?.tierInfo(number: seasonInfo?.competitiveTier, in: act)
		let rankName = tierInfo?.name ?? "Unranked"
		let rr = seasonInfo?.adjustedRankedRating ?? 0
		
		let matches = await LocalDataProvider.shared.matchListManager.cachedObject(for: userID)
		let lastDelta = matches?.matches.first(where: { $0.ratingEarned != 0 })?.ratingEarned
		let deltaSuffix = lastDelta.map { " Last match: \($0 > 0 ? "+\($0)" : "\($0)") RR." } ?? ""
		let text = "\(rankName) (\(rr) RR).\(deltaSuffix)"
		return .result(
			value: text,
			dialog: IntentDialog(stringLiteral: text),
			view: RankSummarySnippetView(rankName: rankName, rr: rr, lastDelta: lastDelta)
		)
	}
}

@available(iOS 17.0, *)
private struct RankSummarySnippetView: View {
	let rankName: String?
	let rr: Int
	let lastDelta: Int?
	
	var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			HStack(spacing: 6) {
				Image(systemName: "shield.lefthalf.filled")
					.foregroundStyle(Color.accentColor)
				Text("Valorant Rank & RR")
					.font(.headline)
				Spacer()
			}
			if let rankName {
				HStack {
					VStack(alignment: .leading, spacing: 2) {
						Text(rankName)
							.font(.title3.bold())
						Text("\(rr) RR")
							.font(.subheadline.monospacedDigit())
							.foregroundStyle(.secondary)
					}
					Spacer()
					if let lastDelta {
						let text = lastDelta > 0 ? "+\(lastDelta) RR" : "\(lastDelta) RR"
						let color: Color = lastDelta > 0 ? .green : .red
						Text(text)
							.font(.subheadline.bold().monospacedDigit())
							.foregroundStyle(color)
							.padding(.horizontal, 10)
							.padding(.vertical, 4)
							.background(color.opacity(Double(0.16)), in: Capsule())
					}
				}
			} else {
				Text("Open Recon Bolt to sync your career.")
					.font(.subheadline)
					.foregroundStyle(.secondary)
			}
		}
		.padding(14)
	}
}

@available(iOS 17.0, *)
struct ReconBoltShortcuts: AppShortcutsProvider {
	static var appShortcuts: [AppShortcut] {
		AppShortcut(
			intent: CheckDailyShopIntent(),
			phrases: [
				"Check my Valorant shop in \(.applicationName)",
				"Daily shop in \(.applicationName)",
			],
			shortTitle: "Daily Shop",
			systemImageName: "bag.fill"
		)
		AppShortcut(
			intent: CheckRankIntent(),
			phrases: [
				"Check my Valorant rank in \(.applicationName)",
				"Check my RR in \(.applicationName)",
			],
			shortTitle: "Rank & RR",
			systemImageName: "shield.lefthalf.filled"
		)
		AppShortcut(
			intent: CopySavedCrosshairIntent(),
			phrases: [
				"Copy my crosshair in \(.applicationName)",
				"Copy saved crosshair in \(.applicationName)",
			],
			shortTitle: "Copy Crosshair",
			systemImageName: "scope"
		)
	}
}

struct WidgetRefreshButton: View {
	let kind: WidgetKind
	var accountScope: String = ""
	
	var body: some View {
		if #available(iOS 17.0, *) {
			Button(intent: RefreshReconWidgetIntent(kind: kind, accountScope: accountScope)) {
				Image(systemName: "arrow.clockwise")
					.font(.system(size: 8.5, weight: .bold))
					.foregroundStyle(.secondary)
					.frame(width: 17, height: 17)
					.background(Color.primary.opacity(Double(0.08)), in: Circle())
			}
			.buttonStyle(.plain)
		}
	}
}
