import ReconBoltWidgetCore
import SwiftUI
import Combine
import WidgetKit
import ValorantAPI
import HandyOperators
import UserDefault
import AudioToolbox

struct LiveView: View {
	let userID: User.ID
	var isTabActive: Bool = true
	
	@State var contractsProgress: ContractsProgress? {
		didSet {
			if let oldValue, let contractsProgress, contractsProgress.contracts != oldValue.contracts {
				SharedAppGroup.reloadWidget(.viewMissions)
				SharedAppGroup.reloadWidget(.viewBattlePass)
			}
		}
	}
	@State fileprivate var loadoutInfo: LoadoutInfo?
	@State private var accountXP: AccountXP?
	@State private var activeRecruitment: ActiveRecruitmentEvent?
	@State private var agentMastery: AgentMastery?
	@State private var resolvedContracts: ResolvedContracts?
	@State private var contractsGeneration = 0
	@State private var resolvedContractsKey: ContractRefreshKey?
	@State private var selectedContractTab: ContractDetailsView.SectionTab = .missions
	
	@State private var lastContractsRefresh: Date?
	@State private var isRefreshingContracts = false
	@State private var lastLoadoutRefresh: Date?
	@State private var isRefreshingLoadout = false
	
	@StateObject private var liveSession = LivePartySession()
	@ObservedObject private var activityManager = LiveMatchActivityManager.shared
	@Environment(\.socialManagerRef) private var socialManager
	@SceneStorage("LiveView.segment") private var selectedSegment: MissionControlSegment = .contracts
	@AppStorage("LiveGameBox.shouldAutoShow") private var shouldAutoShowMatch = false
	@AppStorage("vibrateOnMatchFound") private var vibrateOnMatchFound = true
	@State private var lastAutoShownMatch: ActiveMatch?
	@State private var lastPresenceStatus: XMPPFriendStatus?
	@State private var isAutoShowingMatch = false
	@State private var isViewingMatch = false
	
	@LocalData var user: User?
	
	@Environment(\.valorantLoad) private var load
	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.favoritesManagerRef) private var favoritesManager
	@Environment(\.progressTimelineStoreRef) private var progressTimelineStore
	
	private struct LiveContractsCacheSnapshot: Codable {
		var contracts: ContractDetails
		var daily: DailyTicketProgress
		var fetchTime: Date
		var accountXP: AccountXP?
		var activeRecruitment: ActiveRecruitmentEvent?
		var agentMastery: AgentMastery?
	}
	
	private static func contractsCacheFilename(for userID: User.ID) -> String {
		"LiveContractsCache.\(userID.rawID.description).v1.json"
	}
	
	private let refreshCooldown: TimeInterval = 60
	
	private enum MissionControlSegment: String, CaseIterable, Identifiable {
		case contracts = "Contracts"
		case party = "Party"
		case loadout = "Loadout"
		
		var id: String { rawValue }
		
		var localizedTitle: String {
			switch self {
			case .contracts: return String(localized: "Contracts")
			case .party: return String(localized: "Party")
			case .loadout: return String(localized: "Loadout")
			}
		}
		
		var symbol: String {
			switch self {
			case .contracts: return "checklist"
			case .party: return "person.2.fill"
			case .loadout: return "scope"
			}
		}
	}
	
	private struct ContractRefreshKey: Hashable {
		let generation: Int
		let assetsVersion: AssetVersion?
		let currentActID: Act.ID?
	}
	
	private struct SegmentLoadTrigger: Equatable {
		let userID: User.ID
		let segment: MissionControlSegment
		let isTabActive: Bool
	}
	
	private var contractRefreshKey: ContractRefreshKey {
		ContractRefreshKey(
			generation: contractsGeneration,
			assetsVersion: assets?.version,
			currentActID: seasons?.currentAct()?.id
		)
	}
	
	var body: some View {
		ScrollView {
			VStack(spacing: 16) {
				livePresenceBanner
				
				ReconSegmentedBar(
					options: MissionControlSegment.allCases,
					selection: $selectedSegment,
					label: \.localizedTitle,
					icon: \.symbol,
					badgeDotColor: { segment in
						guard segment == .party else { return nil }
						if liveSession.activeMatch != nil {
							return .valorantGold
						}
						if liveSession.party != nil {
							return .valorantPositive
						}
						return nil
					}
				)
				
				segmentContent
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Live")
		.toolbar {
			ToolbarItem(placement: .navigationBarTrailing) {
				AsyncButton {
					await refreshActiveSegment(force: true)
				} label: {
					Image(systemName: "arrow.clockwise")
				}
			}
		}
		.refreshable {
			await refreshActiveSegment(force: true)
		}
		.navigationDestination(isPresented: $isAutoShowingMatch) {
			if let match = liveSession.shownMatch ?? liveSession.activeMatch {
				liveGameDestination(for: match)
			}
		}
		.deepLinkHandler { handle($0) }
		.withLocalData($user, id: userID)
		.id(userID)
		.updatingGameConfig()
		.onAppear {
			if isTabActive {
				Task {
					await load { try await liveSession.refresh(using: $0) }
				}
			}
		}
		.onChange(of: isAutoShowingMatch) { isShowing in
			if !isShowing {
				liveSession.shownMatch = nil
				Task {
					await load { try await liveSession.refresh(using: $0) }
				}
			}
		}
		.onChange(of: liveSession.activeMatch) { [previousMatch = liveSession.activeMatch] newMatch in
			if let newMatch {
				if shouldAutoShowMatch, lastAutoShownMatch != newMatch {
					lastAutoShownMatch = newMatch
					if !isViewingMatch && !isAutoShowingMatch {
						liveSession.shownMatch = newMatch
						isAutoShowingMatch = true
					}
				}
			} else {
				lastAutoShownMatch = nil
				liveSession.shownMatch = nil
				isAutoShowingMatch = false
				activityManager.endAllActivities()
			}
			if vibrateOnMatchFound, AppSettings.isHapticsEnabled, previousMatch == nil, newMatch != nil {
				AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
				AppHaptics.notification(.success)
			}
		}
		.onReceive(socialManager?.$myPresence.eraseToAnyPublisher() ?? Empty(completeImmediately: false).eraseToAnyPublisher()) { presence in
			let status = presence?.status
			guard status != lastPresenceStatus else { return }
			lastPresenceStatus = status
			guard isTabActive, !isViewingMatch else { return }
			Task {
				await load { try await liveSession.refresh(using: $0) }
			}
		}
		.task(id: liveSession.activeMatch) {
			guard let activeMatch = liveSession.activeMatch else {
				activityManager.updateFromParty(liveSession.party, assets: assets, accountName: user?.gameName)
				return
			}
			await load { await syncLiveActivity(for: activeMatch, using: $0) }
		}
		.onChange(of: liveSession.party) { newParty in
			guard liveSession.activeMatch == nil else { return }
			activityManager.updateFromParty(newParty, assets: assets, accountName: user?.gameName)
		}
		.task(id: SegmentLoadTrigger(userID: userID, segment: selectedSegment, isTabActive: isTabActive)) {
			guard isTabActive else { return }
			switch selectedSegment {
			case .contracts:
				await hydrateContractsSnapshotIfNeeded()
				await refreshContracts(force: false)
			case .loadout:
				await refreshLoadout(force: false)
			case .party:
				break
			}
		}
		.onSceneActivation {
			guard isTabActive else { return }
			await refreshActiveSegment(force: true)
		}
		.task(id: contractRefreshKey) {
			let key = contractRefreshKey
			guard let progress = contractsProgress, resolvedContractsKey != key else { return }
			let assetsSnapshot = assets
			let seasonsSnapshot = seasons
			let resolved = await Task.detached(priority: .userInitiated) {
				ResolvedContracts(progress: progress, assets: assetsSnapshot, seasons: seasonsSnapshot)
			}.value
			guard !Task.isCancelled else { return }
			resolvedContracts = resolved
			resolvedContractsKey = key
		}
	}
	
	// MARK: - Live Presence Banner
	
	@ViewBuilder
	private var livePresenceBanner: some View {
		let isTransitioning = liveSession.activeMatch != nil
			|| liveSession.party?.state == .inMatchmaking
			|| liveSession.party?.state == .startingMatchmaking
		let refresher = AutoRefresher(
			isPaused: isViewingMatch || !isTabActive,
			refreshInterval: isTransitioning ? Double(2.5) : Double(5)
		) {
			await load { try await liveSession.refresh(using: $0) }
		}
		
		if let activeMatch = liveSession.activeMatch {
			let tint: Color = activeMatch.inPregame ? .valorantGold : .valorantPositive
			VStack(spacing: 12) {
				HStack(spacing: 10) {
					Circle()
						.fill(tint)
						.frame(width: 9, height: 9)
					
					VStack(alignment: .leading, spacing: 2) {
						Text(activeMatch.inPregame ? LocalizedStringKey("AGENT SELECT ACTIVE") : LocalizedStringKey("LIVE MATCH ACTIVE"))
							.font(.system(size: 11, weight: .bold))
							.tracking(1.1)
							.foregroundStyle(tint)
						Text(activeMatch.inPregame ? LocalizedStringKey("Lock in your agent or inspect teammates.") : LocalizedStringKey("View live lobby ranks, skins, and status."))
							.font(.caption)
							.foregroundStyle(.secondary)
							.lineLimit(1)
					}
					
					Spacer(minLength: 8)
					
					if activityManager.isEnabledInSettings {
						Button {
							if activityManager.isActivityActive {
								activityManager.endAllActivities(immediately: true)
							} else {
								Task { await load { await syncLiveActivity(for: activeMatch, using: $0) } }
							}
						} label: {
							HStack(spacing: 4) {
								Image(systemName: "platter.filled.top.iphone")
								Text(activityManager.isActivityActive ? LocalizedStringKey("Island On") : LocalizedStringKey("Pin Island"))
									.lineLimit(1)
							}
							.font(.caption2.weight(.semibold))
							.foregroundStyle(activityManager.isActivityActive ? tint : Color.secondary)
							.padding(.horizontal, 9)
							.padding(.vertical, 5)
							.background(
								(activityManager.isActivityActive ? tint : Color.secondary).opacity(Double(0.14)),
								in: Capsule()
							)
							.fixedSize(horizontal: true, vertical: false)
						}
						.buttonStyle(.plain)
						.layoutPriority(1)
					}
					
					refresher
						.contentShape(Rectangle())
						.onTapGesture {
							Task { await load { try await liveSession.refresh(using: $0) } }
						}
				}
				
				NavigationLink {
					liveGameDestination(for: activeMatch)
				} label: {
					HStack(spacing: 8) {
						Image(systemName: activeMatch.inPregame ? "person.fill.viewfinder" : "list.bullet.below.rectangle")
						Text(activeMatch.inPregame ? LocalizedStringKey("Open Agent Select") : LocalizedStringKey("Open Live Match"))
					}
					.font(.headline)
					.foregroundStyle(.white)
					.frame(maxWidth: .infinity)
					.padding(.vertical, 12)
					.background(tint, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
				}
				.buttonStyle(.reconCardPress)
			}
			.padding(14)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: tint)
		} else if let currentParty = liveSession.party {
			HStack(spacing: 12) {
				Circle()
					.fill(Color.valorantPositive)
					.frame(width: 8, height: 8)
				
				VStack(alignment: .leading, spacing: 2) {
					HStack(spacing: 6) {
						QueueLabel(queue: currentParty.isCustomGame ? .custom : currentParty.matchmakingData.queueID)
							.font(.subheadline.weight(.bold))
						Text("• \(currentParty.members.count)/5")
							.font(.caption.weight(.semibold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
					Text(partyStatusSubtitle(for: currentParty))
						.font(.caption)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
				
				Spacer(minLength: 8)
				
				if selectedSegment != .party {
					Button {
						withAnimation(.spring(response: Double(0.28), dampingFraction: Double(0.84))) {
							selectedSegment = .party
						}
					} label: {
						Text("Party")
							.font(.caption.weight(.semibold))
							.foregroundStyle(Color.accentColor)
							.padding(.horizontal, 10)
							.padding(.vertical, 5)
							.background(Color.accentColor.opacity(Double(0.14)), in: Capsule())
					}
					.buttonStyle(.plain)
				}
				
				refresher
					.contentShape(Rectangle())
					.onTapGesture {
						Task { await load { try await liveSession.refresh(using: $0) } }
					}
			}
			.padding(.horizontal, 14)
			.padding(.vertical, 12)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: .valorantBlue)
		} else {
			HStack(spacing: 10) {
				Circle()
					.fill(Color.secondary.opacity(Double(0.45)))
					.frame(width: 8, height: 8)
				
				Text("VALORANT OFFLINE")
					.font(.system(size: 11, weight: .bold))
					.tracking(1.1)
					.foregroundStyle(.secondary)
				
				Spacer()
				
				refresher
					.contentShape(Rectangle())
					.onTapGesture {
						Task { await load { try await liveSession.refresh(using: $0) } }
					}
			}
			.padding(.horizontal, 14)
			.padding(.vertical, 12)
			.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme)
		}
	}
	
	private func partyStatusSubtitle(for party: Party) -> LocalizedStringKey {
		switch party.state {
		case .inMatchmaking, .startingMatchmaking:
			return "In Queue"
		case .customGameStarting:
			return "Starting Custom Game"
		default:
			return party.accessibility == .open ? LocalizedStringKey("Open Party") : LocalizedStringKey("Closed Party")
		}
	}
	
	// MARK: - Segment Content
	
	@ViewBuilder
	private var segmentContent: some View {
		switch selectedSegment {
		case .contracts:
			if let resolved = resolvedContracts {
				ContractDetailsView(
					contracts: resolved,
					userID: userID,
					accountXP: accountXP,
					activeRecruitment: activeRecruitment,
					agentMastery: agentMastery,
					selectedTab: $selectedContractTab
				)
				.groupBoxStyle(MissionNestedGroupBoxStyle())
				.padding(.bottom, 6)
				.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme)
			} else {
				loadingOrEmptySegmentCard(
					icon: "checklist",
					title: "Contracts not loaded",
					subtitle: "Daily checkpoints, weekly missions, Battle Pass, and Agent Mastery.",
					isLoading: isRefreshingContracts || contractsProgress != nil
				) {
					await refreshContracts(force: true)
				}
			}
			
		case .party:
			if let currentParty = liveSession.party {
				PartyInfoBox(
					userID: userID,
					party: Binding(
						get: { liveSession.party ?? currentParty },
						set: { liveSession.party = $0 }
					),
					partyPlayer: liveSession.partyPlayer,
					shouldAutoShow: $shouldAutoShowMatch,
					onPartyChanged: {
						await load { try await liveSession.loadParty(using: $0) }
					},
					onStartPracticeRange: {
						await load { try await liveSession.startPracticeRange(using: $0) }
					},
					isInActiveMatch: liveSession.activeMatch != nil
				)
				.padding(14)
				.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme)
			} else if let activeMatch = liveSession.activeMatch {
				VStack(spacing: 12) {
					Text(activeMatch.inPregame ? LocalizedStringKey("Currently in Agent Select") : LocalizedStringKey("Currently In-Game"))
						.font(.headline)
					Text("Open the live screen to view players, loadouts, and match details.")
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.multilineTextAlignment(.center)
					NavigationLink {
						liveGameDestination(for: activeMatch)
					} label: {
						HStack(spacing: 8) {
							Image(systemName: activeMatch.inPregame ? "person.fill.viewfinder" : "list.bullet.below.rectangle")
							Text(activeMatch.inPregame ? LocalizedStringKey("Open Agent Select") : LocalizedStringKey("Open Live Match"))
						}
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.white)
						.padding(.horizontal, 18)
						.padding(.vertical, 10)
						.background(Color.accentColor, in: Capsule())
					}
					.buttonStyle(.reconCardPress)
				}
				.frame(maxWidth: .infinity)
				.padding(28)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			} else {
				loadingOrEmptySegmentCard(
					icon: "person.2",
					title: "Game is not running",
					subtitle: "Launch VALORANT to view party members, switch queues, invite friends, and configure servers.",
					isLoading: liveSession.isRefreshing
				) {
					await load { try await liveSession.refresh(using: $0) }
				}
			}
			
		case .loadout:
			if let info = loadoutInfo {
				LoadoutDetailsView(loadout: info.loadout, inventory: info.inventory)
					.padding(.horizontal, -14)
			} else {
				loadingOrEmptySegmentCard(
					icon: "scope",
					title: "Loadout not loaded",
					subtitle: "View and swap equipped weapon skins, player card, title, and sprays.",
					isLoading: isRefreshingLoadout
				) {
					await refreshLoadout(force: true)
				}
			}
		}
	}
	
	private func loadingOrEmptySegmentCard(
		icon: String,
		title: LocalizedStringKey,
		subtitle: LocalizedStringKey,
		isLoading: Bool,
		action: @escaping @Sendable () async -> Void
	) -> some View {
		VStack(spacing: 12) {
			if isLoading {
				VStack(alignment: .leading, spacing: 10) {
					ForEach(0..<3, id: \.self) { _ in
						HStack(spacing: 12) {
							RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
								.fill(Color.secondary.opacity(Double(0.16)))
								.frame(width: 40, height: 40)
							VStack(alignment: .leading, spacing: 4) {
								Text("Placeholder Title")
									.font(.subheadline.weight(.semibold))
								Text("Placeholder Subtitle Value")
									.font(.caption)
									.foregroundStyle(.secondary)
							}
							Spacer(minLength: 0)
						}
					}
				}
				.redacted(reason: .placeholder)
				.accessibilityLabel("Loading")
			} else {
				Image(systemName: icon)
					.font(.system(size: 26, weight: .semibold))
					.foregroundStyle(.tint)
					.frame(width: 52, height: 52)
					.background(Color.accentColor.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
				
				Text(title)
					.font(.headline)
				
				Text(subtitle)
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.multilineTextAlignment(.center)
				
				AsyncButton(action: action) {
					Label("Refresh", systemImage: "arrow.clockwise")
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.white)
						.padding(.horizontal, 18)
						.padding(.vertical, 9)
						.background(Color.accentColor, in: Capsule())
				}
				.buttonStyle(.plain)
			}
		}
		.frame(maxWidth: .infinity)
		.padding(.vertical, 32)
		.padding(.horizontal, 20)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
}

private extension LiveView {
	@ViewBuilder
	func liveGameDestination(for match: ActiveMatch) -> some View {
		LiveGameContainer(
			userID: userID,
			activeMatch: match,
			onActiveMatchChanged: { updated in
				if liveSession.activeMatch != updated {
					liveSession.activeMatch = updated
				}
				if updated == nil {
					liveSession.shownMatch = nil
					isAutoShowingMatch = false
				}
			}
		)
		.onAppear {
			isViewingMatch = true
		}
		.onDisappear {
			isViewingMatch = false
			Task {
				await load { try await liveSession.refresh(using: $0) }
			}
		}
	}
	
	// MARK: - Refresh Logic
	
	@Sendable
	func refreshActiveSegment(force: Bool) async {
		async let presenceTask: Void = load { try await liveSession.refresh(using: $0) }
		switch selectedSegment {
		case .contracts:
			async let segmentTask: Void = refreshContracts(force: force)
			_ = await (presenceTask, segmentTask)
		case .loadout:
			async let segmentTask: Void = refreshLoadout(force: force)
			_ = await (presenceTask, segmentTask)
		case .party:
			await presenceTask
		}
	}
	
	func hydrateContractsSnapshotIfNeeded() async {
		guard contractsProgress == nil else { return }
		let filename = Self.contractsCacheFilename(for: userID)
		guard let snapshot = await LocalJSONStore.loadAsync(
			LiveContractsCacheSnapshot.self,
			from: filename,
			qos: .userInitiated
		), !Task.isCancelled, contractsProgress == nil else {
			return
		}
		var progress = ContractsProgress(contracts: snapshot.contracts, daily: snapshot.daily)
		progress.fetchTime = snapshot.fetchTime
		let assetsSnapshot = assets
		let seasonsSnapshot = seasons
		let nextGeneration = contractsGeneration &+ 1
		let key = ContractRefreshKey(
			generation: nextGeneration,
			assetsVersion: assetsSnapshot?.version,
			currentActID: seasonsSnapshot?.currentAct()?.id
		)
		let resolved = await Task.detached(priority: .userInitiated) {
			ResolvedContracts(progress: progress, assets: assetsSnapshot, seasons: seasonsSnapshot)
		}.value
		guard !Task.isCancelled, contractsProgress == nil else { return }
		contractsProgress = progress
		contractsGeneration = nextGeneration
		resolvedContracts = resolved
		resolvedContractsKey = key
		accountXP = snapshot.accountXP
		activeRecruitment = snapshot.activeRecruitment
		agentMastery = snapshot.agentMastery
	}
	
	func refreshContracts(force: Bool) async {
		guard !isRefreshingContracts else { return }
		if !force, contractsProgress != nil,
		   let lastContractsRefresh, Date.now.timeIntervalSince(lastContractsRefresh) < refreshCooldown {
			return
		}
		isRefreshingContracts = true
		defer { isRefreshingContracts = false }
		let signpostState = PerformanceSignpost.begin("LiveContractsRefresh")
		defer { PerformanceSignpost.end("LiveContractsRefresh", signpostState) }
		await load { client in
			guard client.userID == userID, !Task.isCancelled else { return }
			async let progressTask = client.getContractsProgress()
			async let xpTask = try? client.getAccountXP()
			async let recruitmentTask = try? client.getActiveRecruitmentEvent()
			async let masteryTask = try? client.getAgentMastery()
			let (progress, xp, recruitment, mastery) = try await (progressTask, xpTask, recruitmentTask, masteryTask)
			guard client.userID == userID, !Task.isCancelled else { return }
			let assetsSnapshot = assets
			let seasonsSnapshot = seasons
			let nextGeneration = contractsGeneration &+ 1
			let key = ContractRefreshKey(
				generation: nextGeneration,
				assetsVersion: assetsSnapshot?.version,
				currentActID: seasonsSnapshot?.currentAct()?.id
			)
			let resolved = await Task.detached(priority: .userInitiated) {
				ResolvedContracts(progress: progress, assets: assetsSnapshot, seasons: seasonsSnapshot)
			}.value
			contractsProgress = progress
			contractsGeneration = nextGeneration
			resolvedContracts = resolved
			resolvedContractsKey = key
			accountXP = xp
			if let xp {
				progressTimelineStore?.record(accountXP: xp, for: userID)
			}
			activeRecruitment = recruitment
			agentMastery = mastery
			lastContractsRefresh = .now
			
			LocalJSONStore.save(
				LiveContractsCacheSnapshot(
					contracts: progress.contracts,
					daily: progress.daily,
					fetchTime: progress.fetchTime,
					accountXP: xp,
					activeRecruitment: recruitment,
					agentMastery: mastery
				),
				to: Self.contractsCacheFilename(for: userID)
			)
			
			let missionsSnap = WidgetSnapshotStore.buildMissionsSnapshot(
				contracts: resolved,
				accountID: client.userID,
				assets: assetsSnapshot,
				fetchDate: .now
			)
			WidgetSnapshotStore.saveMissions(missionsSnap, reloadWidget: true)
			if let bpSnap = WidgetSnapshotStore.buildBattlePassSnapshot(
				contracts: resolved,
				accountID: client.userID,
				assets: assetsSnapshot,
				seasons: seasonsSnapshot,
				includeEpilogue: true,
				fetchDate: .now
			) {
				WidgetSnapshotStore.saveBattlePass(bpSnap, reloadWidget: true)
				await StoreNotificationManager.shared.processObservedBattlePass(
					for: client.userID,
					name: bpSnap.title,
					endDate: bpSnap.actEndDate,
					currentTier: bpSnap.currentLevel,
					totalTiers: bpSnap.totalLevels
				)
			}
		}
	}
	
	func syncLiveActivity(for activeMatch: ActiveMatch, using client: ValorantClient) async {
		guard activityManager.isEnabledInSettings else { return }
		let accountName = user?.gameName
		if activeMatch.inPregame {
			if let info = try? await client.getLivePregameInfo(activeMatch.id) {
				activityManager.updateFromPregame(info, userID: userID, assets: assets, accountName: accountName)
			}
		} else if let info = try? await client.getLiveGameInfo(activeMatch.id) {
			activityManager.updateFromLiveGame(
				info,
				userID: userID,
				assets: assets,
				presence: socialManager?.myPresence,
				accountName: accountName
			)
		}
	}
	
	func refreshLoadout(force: Bool) async {
		guard !isRefreshingLoadout else { return }
		if !force, loadoutInfo != nil,
		   let lastLoadoutRefresh, Date.now.timeIntervalSince(lastLoadoutRefresh) < refreshCooldown {
			return
		}
		isRefreshingLoadout = true
		defer { isRefreshingLoadout = false }
		await load { client in
			guard client.userID == userID, !Task.isCancelled else { return }
			do {
				let loaded = try await LoadoutInfo(using: client)
				guard client.userID == userID, !Task.isCancelled else { return }
				loadoutInfo = loaded
				favoritesManager?.cacheInventory(loaded.inventory, for: client.userID)
				await favoritesManager?.refresh(using: client)
				lastLoadoutRefresh = .now
			} catch Loadout.FetchError.uninitialized {
				throw WrongAccountError(user: user)
			}
		}
	}
	
	func handle(_ link: DeepLink) {
		switch link {
		case .widget(let link):
			switch link.destination {
			case .missions:
				selectedSegment = .contracts
				selectedContractTab = .missions
			case .battlePass:
				selectedSegment = .contracts
				selectedContractTab = .battlePass
			default:
				break
			}
		default:
			break
		}
	}
	
	enum Box: String, Hashable, DefaultsValueConvertible {
		typealias DefaultsRepresentation = String
		
		case party
		case missions
		case loadout
		case store
	}
}

private struct MissionNestedGroupBoxStyle: GroupBoxStyle {
	func makeBody(configuration: Configuration) -> some View {
		VStack(spacing: 16) {
			configuration.content
		}
		.frame(maxWidth: .infinity)
		.padding()
		.background(
			Color.tertiaryGroupedBackground,
			in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous)
		)
	}
}

extension LiveView {
	init(userID: User.ID, isTabActive: Bool = true) {
		self.init(userID: userID, isTabActive: isTabActive, user: .init(id: userID))
	}
}

private struct WrongAccountError: Error, LocalizedError {
	var user: User?
	
	var errorDescription: String? {
		let accountDesc: String
		if let user {
			accountDesc = String(localized: "this one is:\n\n\(user.name)", table: "Errors", comment: "wrong account error")
		} else {
			accountDesc = String(localized: "this one has no Riot ID & Tagline.", table: "Errors", comment: "wrong account error")
		}
		return String(
			localized: """
			It looks like this account has never played Valorant!

			You've probably signed into the wrong account; \(accountDesc)
			""",
			table: "Errors",
			comment: "wrong account error"
		)
	}
}

private struct LoadoutInfo {
	var loadout: Loadout
	var inventory: Inventory
	
	init(using client: ValorantClient) async throws {
		async let loadout = client.getLoadout()
		async let inventory = client.getInventory()
		self.loadout = try await loadout <- LocalDataProvider.dataFetched
		self.inventory = try await inventory
	}
}

private struct StoreInfo {
	var updateTime: Date
	var storefront: Storefront
	var wallet: StoreWallet
}

extension StoreInfo {
	init(using client: ValorantClient) async throws {
		async let storefront = client.getStorefront()
		async let wallet = client.getStoreWallet()
		
		self.storefront = try await storefront
		self.wallet = try await wallet
		self.updateTime = .now
	}
}

struct ActiveMatch: Hashable {
	var id: Match.ID
	var inPregame: Bool
}

extension ValorantClient {
	func getActiveMatch() async throws -> ActiveMatch? {
		async let liveGame = getLiveMatch(inPregame: false)
		async let livePregame = getLiveMatch(inPregame: true)
		
		if let match = try await liveGame {
			return .init(id: match, inPregame: false)
		} else if let match = try await livePregame {
			return .init(id: match, inPregame: true)
		} else {
			return nil
		}
	}
}

#if DEBUG
struct LiveView_Previews: PreviewProvider {
	static var previews: some View {
		LiveView(
			userID: PreviewData.userID,
			contractsProgress: PreviewData.contractsProgress
		)
		.environmentObject(FavoritesManager())
		.environmentObject(ProgressTimelineStore())
		.environmentObject(SocialManager())
		.withToolbar()
	}
}
#endif
