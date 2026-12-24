import ReconBoltWidgetCore
import SwiftUI
@preconcurrency import ValorantAPI

struct AccountOverviewView: View {
	@ObservedObject var accountManager: AccountManager
	
	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons
	@Environment(\.colorScheme) private var colorScheme
	@EnvironmentObject private var progressTimelineStore: ProgressTimelineStore
	
	@State private var snapshots: [User.ID: AccountSnapshot] = [:]
	@State private var isRefreshing = false
	@State private var lastUpdatedAt: Date?
	@State private var switchError: Error?
	
	struct AccountSnapshot {
		var user: User?
		var accountXP: AccountXP?
		var resolvedContracts: ResolvedContracts?
		var battlePassSummaryText: String?
		var summary: CareerSummary?
		var loadError: String?
		var isAuthError = false
		var isLoading = false
	}
	
	var body: some View {
		ScrollView {
			VStack(spacing: 14) {
				if accountManager.storedAccounts.isEmpty {
					emptyState
				} else {
					AcrossAccountsSummaryCard(
						accountIDs: accountManager.storedAccounts,
						snapshots: snapshots,
						isRefreshing: isRefreshing
					)
					
					ForEach(accountManager.storedAccounts, id: \.self) { accountID in
						AccountOverviewCard(
							accountID: accountID,
							isActive: accountManager.activeAccount?.id == accountID,
							snapshot: snapshots[accountID]
						) {
							switchToAccount(accountID)
						}
					}
					
					if let lastUpdatedAt {
						Text("Last updated \(lastUpdatedAt.formatted(date: .abbreviated, time: .shortened))")
							.font(.footnote)
							.foregroundStyle(.secondary)
							.frame(maxWidth: .infinity, alignment: .center)
							.padding(.top, 4)
					} else if isRefreshing {
						Text("Updating accounts…")
							.font(.footnote)
							.foregroundStyle(.secondary)
							.frame(maxWidth: .infinity, alignment: .center)
							.padding(.top, 4)
					}
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Account Overview")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .navigationBarTrailing) {
				if isRefreshing {
					ProgressView()
				}
			}
		}
		.task(id: accountManager.storedAccounts) {
			await refreshAllAccounts()
		}
		.refreshable {
			await refreshAllAccounts()
		}
		.alert(Text("Could Not Switch Account!"), for: $switchError)
	}
	
	private var emptyState: some View {
		VStack(spacing: 8) {
			Image(systemName: "person.2.slash")
				.font(.title2)
				.foregroundStyle(.secondary)
			Text("No Stored Accounts")
				.font(.headline)
			Text("Add an account in Settings to compare your rank, level, and missions across all your accounts.")
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.multilineTextAlignment(.center)
		}
		.frame(maxWidth: .infinity)
		.padding(24)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
	}
	
	@MainActor
	private func switchToAccount(_ accountID: User.ID) {
		do {
			try withAnimation {
				try accountManager.setActive(accountID)
			}
		} catch {
			switchError = error
		}
	}
	
	@MainActor
	private func refreshAllAccounts() async {
		let accounts = accountManager.storedAccounts
		guard !accounts.isEmpty, !isRefreshing else { return }
		isRefreshing = true
		defer { isRefreshing = false }
		
		for accountID in accounts {
			var existing = snapshots[accountID] ?? AccountSnapshot()
			existing.isLoading = true
			existing.loadError = nil
			snapshots[accountID] = existing
		}
		
		let accountClients: [(User.ID, ValorantClient?)] = accounts.map { accountID in
			let client: ValorantClient? = (accountManager.activeAccount?.id == accountID)
				? accountManager.activeAccount?.client
				: accountManager.makeReadOnlyClient(for: accountID)
			return (accountID, client)
		}
		let currentAssets = assets
		let currentSeasons = seasons
		
		await withTaskGroup(of: (User.ID, AccountSnapshot).self) { group in
			for (accountID, client) in accountClients {
				group.addTask { @MainActor in
					let result = await Self.fetchSnapshot(
						for: accountID,
						using: client,
						assets: currentAssets,
						seasons: currentSeasons
					)
					return (accountID, result)
				}
			}
			for await (accountID, result) in group {
				snapshots[accountID] = result
				if let summary = result.summary {
					LocalDataProvider.shared.careerSummaryManager.store(summary, asOf: .now)
				}
				if result.summary != nil || result.accountXP != nil {
					progressTimelineStore.recordBatch(
						accountXP: result.accountXP,
						summary: result.summary,
						seasons: currentSeasons,
						for: accountID
					)
				}
			}
		}
		lastUpdatedAt = Date()
	}
	
	private static func fetchSnapshot(
		for accountID: User.ID,
		using client: ValorantClient?,
		assets: AssetCollection?,
		seasons: SeasonCollection.Accessor?
	) async -> AccountSnapshot {
		let cachedUser = await LocalDataProvider.shared.userManager.cachedObject(for: accountID)
		guard let client else {
			return AccountSnapshot(
				user: cachedUser,
				loadError: String(localized: "Session missing — switch to sign in."),
				isAuthError: true,
				isLoading: false
			)
		}
		
		async let xpResult: Result<AccountXP, Error> = {
			do { return .success(try await client.getAccountXP()) }
			catch { return .failure(error) }
		}()
		async let contractsResult: Result<ContractsProgress, Error> = {
			do { return .success(try await client.getContractsProgress()) }
			catch { return .failure(error) }
		}()
		async let summaryResult: Result<CareerSummary, Error> = {
			do { return .success(try await client.getCareerSummary(userID: accountID)) }
			catch { return .failure(error) }
		}()
		async let identityTask: ()? = try? client.fetchIdentity(for: accountID, forceFetch: false)
		async let userTask: ()? = try? client.fetchUsers(for: [accountID])
		
		let (xpRes, contractsRes, summaryRes, _, _) = await (
			xpResult,
			contractsResult,
			summaryResult,
			identityTask,
			userTask
		)
		let xp = try? xpRes.get()
		let contracts = try? contractsRes.get()
		let summary = try? summaryRes.get()
		let resolvedUser = await LocalDataProvider.shared.userManager.cachedObject(for: accountID) ?? cachedUser
		
		var loadError: String?
		var isAuthError = false
		if xp == nil && contracts == nil && summary == nil {
			var failures: [Error] = []
			if case .failure(let err) = xpRes { failures.append(err) }
			if case .failure(let err) = contractsRes { failures.append(err) }
			if case .failure(let err) = summaryRes { failures.append(err) }
			let hasAuthFailure = failures.contains { err in
				(err as? APIError)?.recommendsReauthentication == true
			}
			let hasOfflineFailure = failures.contains { $0 is URLError }
			if hasAuthFailure {
				isAuthError = true
				loadError = String(localized: "Session expired — switch to sign in.")
			} else if hasOfflineFailure {
				loadError = String(localized: "Offline — could not refresh.")
			} else {
				loadError = failures.first?.localizedDescription ?? String(localized: "Could not refresh account.")
			}
		}
		
		let resolvedContracts = contracts.map {
			ResolvedContracts(progress: $0, assets: assets, seasons: seasons)
		}
		let battlePassSummaryText: String? = resolvedContracts.flatMap {
			guard let (bpInfo, bpContract) = Self.currentBattlePass(
				from: $0,
				assets: assets,
				seasons: seasons
			) else {
				return nil
			}
			let progress = PassPlanner.levelProgress(
				contract: bpInfo,
				details: bpContract,
				includeEpilogue: true
			)
			return String(localized: "Level \(progress.currentLevel) / \(progress.totalLevels)")
		}
		
		return AccountSnapshot(
			user: resolvedUser,
			accountXP: xp,
			resolvedContracts: resolvedContracts,
			battlePassSummaryText: battlePassSummaryText,
			summary: summary,
			loadError: loadError,
			isAuthError: isAuthError,
			isLoading: false
		)
	}
	
	private static func currentBattlePass(
		from resolved: ResolvedContracts,
		assets: AssetCollection?,
		seasons: SeasonCollection.Accessor?
	) -> (ContractInfo, Contract?)? {
		guard let assets else { return nil }
		let contractsList = resolved.details.contracts
		func progress(for id: Contract.ID) -> Contract? {
			contractsList.first { $0.id == id }
		}
		if let currentActID = seasons?.currentAct()?.id,
		   let active = assets.contracts.values.first(where: {
			   $0.content.relationType == .season && $0.content.seasonID == currentActID
		   }) {
			return (active, progress(for: active.id))
		}
		if let specialID = resolved.details.activeSpecialContract,
		   let special = assets.contracts[specialID],
		   special.content.relationType == .season {
			return (special, progress(for: specialID))
		}
		var matched: (ContractInfo, Contract?)?
		var fallback: ContractInfo?
		for contract in assets.contracts.values where contract.content.relationType == .season {
			fallback = contract
			if let p = progress(for: contract.id) {
				matched = (contract, p)
				break
			}
		}
		if let matched { return matched }
		return fallback.map { ($0, nil) }
	}
}

private struct AcrossAccountsSummaryCard: View {
	let accountIDs: [User.ID]
	let snapshots: [User.ID: AccountOverviewView.AccountSnapshot]
	let isRefreshing: Bool
	
	@Environment(\.colorScheme) private var colorScheme
	
	private struct SummaryItem: Identifiable {
		let id: String
		let icon: String
		let iconColor: Color
		let title: LocalizedStringKey
		let detail: String
	}
	
	var body: some View {
		let items = buildItems(now: Date())
		let hasLoadedAnyData = accountIDs.contains { id in
			guard let snap = snapshots[id] else { return false }
			return snap.accountXP != nil || snap.resolvedContracts != nil || snap.loadError != nil
		}
		
		VStack(alignment: .leading, spacing: 12) {
			Text("Today across your accounts")
				.font(.headline)
			
			if !items.isEmpty {
				VStack(alignment: .leading, spacing: 10) {
					ForEach(items) { item in
						HStack(alignment: .top, spacing: 10) {
							Image(systemName: item.icon)
								.font(.subheadline)
								.foregroundStyle(item.iconColor)
								.frame(width: 20, alignment: .center)
								.padding(.top, 1)
							
							VStack(alignment: .leading, spacing: 2) {
								Text(item.title)
									.font(.subheadline.weight(.semibold))
									.foregroundStyle(.primary)
								
								Text(item.detail)
									.font(.subheadline)
									.foregroundStyle(.secondary)
							}
						}
					}
				}
			} else if isRefreshing && !hasLoadedAnyData {
				HStack(spacing: 8) {
					ProgressView()
						.controlSize(.small)
					Text("Checking account progress…")
						.font(.subheadline)
						.foregroundStyle(.secondary)
				}
			} else if hasLoadedAnyData {
				HStack(alignment: .top, spacing: 10) {
					Image(systemName: "checkmark.circle")
						.font(.subheadline)
						.foregroundStyle(Color.valorantPositive)
						.frame(width: 20, alignment: .center)
						.padding(.top, 1)
					
					VStack(alignment: .leading, spacing: 2) {
						Text("All caught up")
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(.primary)
						
						Text("Daily checkpoints, weekly missions, and first wins are complete.")
							.font(.subheadline)
							.foregroundStyle(.secondary)
					}
				}
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(16)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
	}
	
	private func buildItems(now: Date) -> [SummaryItem] {
		var dailyIncomplete: [User.ID] = []
		var firstWinAvailable: [User.ID] = []
		var weeklyIncomplete: [User.ID] = []
		var needsSignIn: [User.ID] = []
		var offlineAccounts: [User.ID] = []
		
		for id in accountIDs {
			guard let snap = snapshots[id] else { continue }
			
			if let resolved = snap.resolvedContracts {
				let totalDaily = resolved.daily.milestones.count
				let completedDaily = resolved.daily.milestones.count(where: \.isComplete)
				if totalDaily > 0 && completedDaily < totalDaily {
					dailyIncomplete.append(id)
				}
				
				if resolved.weeklies.contains(where: { !$0.mission.isComplete }) {
					weeklyIncomplete.append(id)
				}
			}
			
			if let xp = snap.accountXP {
				if xp.nextTimeFirstWinAvailable.map({ $0 <= now }) ?? true {
					firstWinAvailable.append(id)
				}
			}
			
			if snap.loadError != nil {
				if snap.isAuthError {
					needsSignIn.append(id)
				} else {
					offlineAccounts.append(id)
				}
			}
		}
		
		var result: [SummaryItem] = []
		if !dailyIncomplete.isEmpty {
			result.append(SummaryItem(
				id: "daily",
				icon: "checklist",
				iconColor: .secondary,
				title: "Daily Checkpoints not finished",
				detail: formattedAccountList(dailyIncomplete)
			))
		}
		if !firstWinAvailable.isEmpty {
			result.append(SummaryItem(
				id: "first-win",
				icon: "trophy",
				iconColor: .secondary,
				title: "First Win available",
				detail: formattedAccountList(firstWinAvailable)
			))
		}
		if !weeklyIncomplete.isEmpty {
			result.append(SummaryItem(
				id: "weekly",
				icon: "calendar.badge.clock",
				iconColor: .secondary,
				title: "Weekly Missions not finished",
				detail: formattedAccountList(weeklyIncomplete)
			))
		}
		if !needsSignIn.isEmpty {
			result.append(SummaryItem(
				id: "session",
				icon: "exclamationmark.triangle",
				iconColor: .orange,
				title: "Needs sign-in",
				detail: formattedAccountList(needsSignIn)
			))
		}
		if !offlineAccounts.isEmpty {
			result.append(SummaryItem(
				id: "offline",
				icon: "wifi.slash",
				iconColor: .secondary,
				title: "Offline — could not refresh",
				detail: formattedAccountList(offlineAccounts)
			))
		}
		return result
	}
	
	private func formattedAccountList(_ ids: [User.ID]) -> String {
		ids.map(displayName(for:)).joined(separator: ", ")
	}
	
	private func displayName(for id: User.ID) -> String {
		if AppSettings.isStreamerModeEnabled {
			return "•••••#••••"
		}
		if let user = snapshots[id]?.user ?? LocalDataProvider.shared.userManager.loadedObject(for: id),
		   !user.gameName.isEmpty {
			return "\(user.gameName)#\(user.tagLine)"
		}
		return String(localized: "Unknown Player")
	}
}

private struct AccountOverviewCard: View {
	let accountID: User.ID
	let isActive: Bool
	let snapshot: AccountOverviewView.AccountSnapshot?
	let onSwitch: () -> Void
	
	@LocalData var identity: Player.Identity?
	@LocalData var cachedSummary: CareerSummary?
	
	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons
	@Environment(\.colorScheme) private var colorScheme
	
	init(
		accountID: User.ID,
		isActive: Bool,
		snapshot: AccountOverviewView.AccountSnapshot?,
		onSwitch: @escaping () -> Void
	) {
		self.accountID = accountID
		self.isActive = isActive
		self.snapshot = snapshot
		self.onSwitch = onSwitch
		self._identity = .init(id: accountID)
		self._cachedSummary = .init(id: accountID)
	}
	
	var body: some View {
		let activeSummary = snapshot?.summary ?? cachedSummary
		let currentAct = seasons?.currentAct()
		let seasonInfo = currentAct.flatMap { activeSummary?.competitiveInfo?.inSeason($0.id) }
		let tier = seasonInfo?.competitiveTier ?? 0
		let rr = seasonInfo?.adjustedRankedRating ?? 0
		let tierInfo = currentAct.flatMap { assets?.seasons.tierInfo(number: tier, in: $0.id) }
		
		let level = snapshot?.accountXP?.progress.level ?? identity?.accountLevel
		let currentXP = max(0, min(5_000, snapshot?.accountXP?.progress.xp ?? 0))
		let xpRatio = Double(currentXP) / Double(5_000)
		let resolvedContracts = snapshot?.resolvedContracts
		
		VStack(alignment: .leading, spacing: 14) {
			headerRow
			
			rankAndLevelRow(
				tier: tier,
				rr: rr,
				tierInfo: tierInfo,
				level: level,
				xp: snapshot?.accountXP != nil ? currentXP : nil,
				xpRatio: xpRatio
			)
			
			SettingsRowDivider(leadingInset: 0)
			
			progressRows(resolved: resolvedContracts)
			
			if let loadError = snapshot?.loadError {
				Text(loadError)
					.font(.caption)
					.foregroundStyle(.secondary)
			}
		}
		.padding(16)
		.reconSurface(
			radius: AppRadius.card,
			colorScheme: colorScheme,
			accentTint: isActive ? .accentColor : nil
		)
		.withLocalData($identity, id: accountID, shouldAutoUpdate: false)
		.withLocalData($cachedSummary, id: accountID, shouldAutoUpdate: false)
	}
	
	private var headerRow: some View {
		HStack(spacing: 10) {
			PlayerCardImage.small(identity?.cardID)
				.frame(width: 38, height: 38)
				.clipShape(RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
			
			UserLabel(userID: accountID, shouldAutoUpdate: false, allowTapToCopy: false)
				.font(.headline)
				.lineLimit(1)
			
			Spacer(minLength: 8)
			
			if isActive {
				HStack(spacing: 5) {
					Image(systemName: "checkmark.circle.fill")
						.font(.subheadline)
					Text("Active")
						.font(.subheadline.weight(.semibold))
				}
				.foregroundStyle(.tint)
			} else {
				Button(action: onSwitch) {
					Text("Switch")
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.tint)
						.padding(.horizontal, 14)
						.padding(.vertical, 6)
						.background { Capsule().fill(.tint).opacity(Double(0.18)) }
				}
				.buttonStyle(.reconCardPress)
			}
		}
	}
	
	private func rankAndLevelRow(
		tier: Int,
		rr: Int,
		tierInfo: CompetitiveTier?,
		level: Int?,
		xp: Int?,
		xpRatio: Double
	) -> some View {
		HStack(alignment: .center, spacing: 12) {
			HStack(spacing: 10) {
				if let tierInfo {
					CompetitiveTierImage(tierInfo: tierInfo)
						.frame(width: 36, height: 36)
				} else {
					Circle()
						.fill(Color.tertiaryGroupedBackground)
						.overlay {
							Circle()
								.strokeBorder(Color.secondary.opacity(Double(0.35)), lineWidth: 1)
						}
						.frame(width: 36, height: 36)
				}
				
				VStack(alignment: .leading, spacing: 2) {
					if tier >= 3 {
						Text(tierInfo?.name ?? String(localized: "Ranked"))
							.font(.subheadline.weight(.semibold))
					} else {
						Text("Unranked")
							.font(.subheadline.weight(.semibold))
					}
					if tier >= 3 {
						Text("\(rr) RR")
							.font(.caption.monospacedDigit())
							.foregroundStyle(.secondary)
					}
				}
			}
			
			Spacer(minLength: 12)
			
			VStack(alignment: .trailing, spacing: 5) {
				Group {
					if let level {
						Text("Level \(level)")
					} else {
						Text("Level —")
					}
				}
				.font(.subheadline.weight(.semibold).monospacedDigit())
				
				ZStack(alignment: .leading) {
					Capsule()
						.fill(Color.secondary.opacity(Double(0.25)))
					if xp != nil, xpRatio > 0 {
						HorizontalFillCapsuleShape(fraction: xpRatio, minWidth: 4)
							.fill(Color.primary)
					}
				}
				.frame(width: 84, height: 4)
			}
		}
	}
	
	@ViewBuilder
	private func progressRows(resolved: ResolvedContracts?) -> some View {
		VStack(spacing: 10) {
			overviewRow(title: "Daily Checkpoints") {
				if let resolved {
					let completed = resolved.daily.milestones.count(where: \.isComplete)
					let total = resolved.daily.milestones.count
					Text("\(completed)/\(total)")
						.font(.subheadline.monospacedDigit())
						.foregroundStyle(.secondary)
				} else {
					loadingValuePlaceholder
				}
			}
			
			overviewRow(title: "Weekly Missions") {
				if let resolved {
					HStack(spacing: 8) {
						let completed = resolved.weeklies.count(where: \.mission.isComplete)
						let total = resolved.weeklies.count
						Text("\(completed)/\(total)")
							.monospacedDigit()
						if let weeklyRefresh = resolved.weeklyRefresh, weeklyRefresh > Date() {
							HStack(spacing: 3) {
								Image(systemName: "clock")
								CountdownText(target: weeklyRefresh)
							}
						}
					}
					.font(.subheadline.monospacedDigit())
					.foregroundStyle(.secondary)
				} else {
					loadingValuePlaceholder
				}
			}
			
			overviewRow(title: "Battle Pass") {
				if let text = snapshot?.battlePassSummaryText {
					Text(text)
						.font(.subheadline.monospacedDigit())
						.foregroundStyle(.secondary)
				} else {
					loadingValuePlaceholder
				}
			}
			
			overviewRow(title: "First Win of the Day") {
				if let xp = snapshot?.accountXP {
					if let next = xp.nextTimeFirstWinAvailable, next > Date() {
						HStack(spacing: 4) {
							Image(systemName: "clock")
							CountdownText(target: next)
						}
						.font(.subheadline.monospacedDigit())
						.foregroundStyle(.secondary)
					} else {
						Text("Available")
							.font(.subheadline.weight(.medium))
							.foregroundStyle(Color.valorantPositive)
					}
				} else {
					loadingValuePlaceholder
				}
			}
		}
	}
	
	private var loadingValuePlaceholder: some View {
		Group {
			if snapshot?.isLoading == true {
				ProgressView()
					.controlSize(.mini)
			} else {
				Text("—")
					.font(.subheadline)
					.foregroundStyle(.secondary)
			}
		}
	}
	
	private func overviewRow<Value: View>(
		title: LocalizedStringKey,
		@ViewBuilder value: () -> Value
	) -> some View {
		HStack {
			Text(title)
				.font(.subheadline)
				.foregroundStyle(.secondary)
			Spacer(minLength: 8)
			value()
		}
	}
}

#if DEBUG
struct AccountOverviewView_Previews: PreviewProvider {
	static var previews: some View {
		NavigationStack {
			AccountOverviewView(accountManager: .mocked)
		}
		.environmentObject(ProgressTimelineStore())
		.withToolbar()
	}
}
#endif
