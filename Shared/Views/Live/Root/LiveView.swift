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
	var isInitialTab: Bool = false
	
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
	@State private var hasAttemptedContractsLoad = false
	@State private var lastLoadoutRefresh: Date?
	@State private var isRefreshingLoadout = false
	@State private var hasAttemptedLoadoutLoad = false
	
	@StateObject private var liveSession = LivePartySession()
	@ObservedObject private var activityManager = LiveMatchActivityManager.shared
	@Environment(\.socialManagerRef) private var socialManager
	@SceneStorage("LiveView.segment") private var selectedSegment: MissionControlSegment = .loadout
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
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	
	init(
		userID: User.ID,
		isTabActive: Bool = true,
		isInitialTab: Bool = false,
		contractsProgress: ContractsProgress? = nil
	) {
		self.userID = userID
		self.isTabActive = isTabActive
		self.isInitialTab = isInitialTab
		self._user = LocalData(id: userID)
		
		if let contractsProgress {
			self._contractsProgress = State(initialValue: contractsProgress)
			self._loadoutInfo = State(initialValue: nil)
			self._accountXP = State(initialValue: nil)
			self._activeRecruitment = State(initialValue: nil)
			self._agentMastery = State(initialValue: nil)
		} else {
			// Load lightweight Loadout snapshot only (never decode heavy Inventory synchronously on main thread).
			let loadoutSnap: LiveLoadoutSnapshot? = {
				if let preloaded = StartupPreloadCache.shared.takeLiveLoadout(for: userID) {
					return preloaded
				}
				if isInitialTab,
				   let disk = LocalJSONStore.load(
					LiveLoadoutSnapshot.self,
					from: LiveLoadoutSnapshot.filename(for: userID)
				   ),
				   disk.userID == userID {
					return disk
				}
				return nil
			}()
			self._loadoutInfo = State(initialValue: loadoutSnap.map { LoadoutInfo(loadout: $0.loadout, inventory: nil) })
			
			let contractSnap: LiveContractsCacheSnapshot? = {
				if let preloaded = StartupPreloadCache.shared.takeLiveContracts(for: userID) {
					return preloaded
				}
				if isInitialTab,
				   let disk = LocalJSONStore.load(
					LiveContractsCacheSnapshot.self,
					from: LiveContractsCacheSnapshot.filename(for: userID)
				   ),
				   disk.matches(userID: userID) {
					return disk
				}
				return nil
			}()
			if let contractSnap {
				var progress = ContractsProgress(contracts: contractSnap.contracts, daily: contractSnap.daily)
				progress.fetchTime = contractSnap.fetchTime
				self._contractsProgress = State(initialValue: progress)
				self._accountXP = State(initialValue: contractSnap.accountXP)
				self._activeRecruitment = State(initialValue: contractSnap.activeRecruitment)
				self._agentMastery = State(initialValue: contractSnap.agentMastery)
			} else {
				self._contractsProgress = State(initialValue: nil)
				self._accountXP = State(initialValue: nil)
				self._activeRecruitment = State(initialValue: nil)
				self._agentMastery = State(initialValue: nil)
			}
		}
	}
	
	private let refreshCooldown: TimeInterval = 60
	
	private enum MissionControlSegment: String, CaseIterable, Identifiable {
		case loadout = "Loadout"
		case party = "Party"
		case contracts = "Contracts"
		
		var id: String { rawValue }
		
		var localizedTitle: String {
			switch self {
			case .loadout: return String(localized: "Loadout")
			case .party: return String(localized: "Party")
			case .contracts: return String(localized: "Contracts")
			}
		}
		
		var symbol: String {
			switch self {
			case .loadout: return "scope"
			case .party: return "person.2.fill"
			case .contracts: return "checklist"
			}
		}
	}
	
	private struct ContractRefreshKey: Hashable {
		let generation: Int
		let assetsVersion: AssetVersion?
		let currentActID: Act.ID?
	}
	
	private struct PresenceLoadTrigger: Equatable {
		let userID: User.ID
		let isTabActive: Bool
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
					.animation(
						reduceMotion ? nil : .easeOut(duration: Double(0.18)),
						value: liveSession.hasCompletedInitialRefresh
					)
				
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
		.task(id: PresenceLoadTrigger(userID: userID, isTabActive: isTabActive)) {
			guard isTabActive else { return }
			await load { try await liveSession.refresh(using: $0, expectedUserID: userID) }
		}
		.onChange(of: isAutoShowingMatch) { isShowing in
			if !isShowing {
				liveSession.shownMatch = nil
				Task {
					await load { try await liveSession.refresh(using: $0, expectedUserID: userID) }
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
				await load { try await liveSession.refresh(using: $0, expectedUserID: userID) }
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
			case .loadout:
				await hydrateLoadoutSnapshotIfNeeded()
				await refreshLoadout(force: false)
			case .contracts:
				await hydrateContractsSnapshotIfNeeded()
				await refreshContracts(force: false)
			case .party:
				if !liveSession.hasCompletedInitialRefresh {
					await load { try await liveSession.refresh(using: $0, expectedUserID: userID) }
				}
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
			await load { try await liveSession.refresh(using: $0, expectedUserID: userID) }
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
							Task { await load { try await liveSession.refresh(using: $0, expectedUserID: userID) } }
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
			.transition(.opacity)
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
							.foregroundStyle(.tint)
							.padding(.horizontal, 10)
							.padding(.vertical, 5)
							.background { Capsule().fill(.tint).opacity(Double(0.14)) }
					}
					.buttonStyle(.plain)
				}
				
				refresher
					.contentShape(Rectangle())
					.onTapGesture {
						Task { await load { try await liveSession.refresh(using: $0, expectedUserID: userID) } }
					}
			}
			.padding(.horizontal, 14)
			.padding(.vertical, 12)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: .valorantBlue)
			.transition(.opacity)
		} else if !liveSession.hasCompletedInitialRefresh {
			HStack(spacing: 10) {
				Circle()
					.fill(Color.secondary.opacity(Double(0.3)))
					.frame(width: 8, height: 8)
				
				Text("VALORANT STATUS")
					.font(.system(size: 11, weight: .bold))
					.tracking(1.1)
					.foregroundStyle(.secondary)
				
				Spacer()
				
				ProgressView()
					.controlSize(.mini)
			}
			.padding(.horizontal, 14)
			.padding(.vertical, 12)
			.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme)
			.redacted(reason: .placeholder)
			.accessibilityLabel("Checking live status")
			.transition(.opacity)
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
						Task { await load { try await liveSession.refresh(using: $0, expectedUserID: userID) } }
					}
			}
			.padding(.horizontal, 14)
			.padding(.vertical, 12)
			.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme)
			.transition(.opacity)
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
		case .loadout:
			Group {
				if let info = loadoutInfo {
					LoadoutDetailsView(loadout: info.loadout, inventory: info.inventory)
						.padding(.horizontal, -14)
						.transition(.opacity)
				} else if !hasAttemptedLoadoutLoad || isRefreshingLoadout {
					LoadoutLoadingSkeletonView()
						.padding(.horizontal, -14)
						.transition(.opacity)
				} else {
					emptySegmentCard(
						icon: "scope",
						title: "Loadout not loaded",
						subtitle: "View and swap equipped weapon skins, player card, title, and sprays."
					) {
						await refreshLoadout(force: true)
					}
					.transition(.opacity)
				}
			}
			.animation(reduceMotion ? nil : .easeOut(duration: Double(0.18)), value: loadoutInfo != nil)
			
		case .party:
			let partyStateReady = liveSession.party != nil || liveSession.activeMatch != nil || liveSession.hasCompletedInitialRefresh
			Group {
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
							await load { try await liveSession.loadParty(using: $0, expectedUserID: userID) }
						},
						onStartPracticeRange: {
							await load { try await liveSession.startPracticeRange(using: $0) }
						},
						isInActiveMatch: liveSession.activeMatch != nil
					)
					.padding(14)
					.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme)
					.transition(.opacity)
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
							.background(.tint, in: Capsule())
						}
						.buttonStyle(.reconCardPress)
					}
					.frame(maxWidth: .infinity)
					.padding(28)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
					.transition(.opacity)
				} else if !liveSession.hasCompletedInitialRefresh || liveSession.isRefreshing {
					PartyLoadingSkeletonView()
						.transition(.opacity)
				} else {
					emptySegmentCard(
						icon: "person.2",
						title: "Game is not running",
						subtitle: "Launch VALORANT to view party members, switch queues, invite friends, and configure servers."
					) {
						await load { try await liveSession.refresh(using: $0, expectedUserID: userID) }
					}
					.transition(.opacity)
				}
			}
			.animation(reduceMotion ? nil : .easeOut(duration: Double(0.18)), value: partyStateReady)
			
		case .contracts:
			Group {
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
					.transition(.opacity)
				} else if !hasAttemptedContractsLoad || isRefreshingContracts || contractsProgress != nil {
					ContractsLoadingSkeletonView()
						.transition(.opacity)
				} else {
					emptySegmentCard(
						icon: "checklist",
						title: "Contracts not loaded",
						subtitle: "Daily checkpoints, weekly missions, Battle Pass, and Agent Mastery."
					) {
						await refreshContracts(force: true)
					}
					.transition(.opacity)
				}
			}
			.animation(reduceMotion ? nil : .easeOut(duration: Double(0.18)), value: resolvedContracts != nil)
		}
	}
	
	private func emptySegmentCard(
		icon: String,
		title: LocalizedStringKey,
		subtitle: LocalizedStringKey,
		action: @escaping @Sendable () async -> Void
	) -> some View {
		VStack(spacing: 12) {
			Image(systemName: icon)
				.font(.system(size: 26, weight: .semibold))
				.foregroundStyle(.tint)
				.frame(width: 52, height: 52)
				.background { RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous).fill(.tint).opacity(Double(0.14)) }
			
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
					.background(.tint, in: Capsule())
			}
			.buttonStyle(.plain)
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
				await load { try await liveSession.refresh(using: $0, expectedUserID: userID) }
			}
		}
	}
	
	// MARK: - Refresh Logic
	
	@Sendable
	func refreshActiveSegment(force: Bool) async {
		async let presenceTask: Void = load { try await liveSession.refresh(using: $0, expectedUserID: userID) }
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
	
	func hydrateLoadoutSnapshotIfNeeded() async {
		if loadoutInfo == nil {
			let loadoutFilename = LiveLoadoutSnapshot.filename(for: userID)
			if let snapshot = await LocalJSONStore.loadAsync(
				LiveLoadoutSnapshot.self,
				from: loadoutFilename,
				qos: .userInitiated
			), !Task.isCancelled, loadoutInfo == nil, snapshot.userID == userID {
				loadoutInfo = LoadoutInfo(
					loadout: snapshot.loadout,
					inventory: favoritesManager?.inventory(for: userID)
				)
			}
		}
		
		guard !Task.isCancelled, loadoutInfo?.inventory == nil else { return }
		if let cachedInventory = favoritesManager?.inventory(for: userID) {
			loadoutInfo?.inventory = cachedInventory
			return
		}
		let inventoryFilename = LiveInventorySnapshot.filename(for: userID)
		guard let invSnapshot = await LocalJSONStore.loadAsync(
			LiveInventorySnapshot.self,
			from: inventoryFilename,
			qos: .utility
		), !Task.isCancelled, invSnapshot.userID == userID else {
			return
		}
		favoritesManager?.cacheInventory(invSnapshot.inventory, for: userID)
		if loadoutInfo?.inventory == nil {
			loadoutInfo?.inventory = invSnapshot.inventory
		}
	}
	
	func hydrateContractsSnapshotIfNeeded() async {
		guard contractsProgress == nil else { return }
		let filename = LiveContractsCacheSnapshot.filename(for: userID)
		guard let snapshot = await LocalJSONStore.loadAsync(
			LiveContractsCacheSnapshot.self,
			from: filename,
			qos: .userInitiated
		), !Task.isCancelled, contractsProgress == nil, snapshot.matches(userID: userID) else {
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
		var didAttemptForUser = false
		await load { client in
			guard client.userID == userID, !Task.isCancelled else { return }
			didAttemptForUser = true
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
					userID: userID,
					contracts: progress.contracts,
					daily: progress.daily,
					fetchTime: progress.fetchTime,
					accountXP: xp,
					activeRecruitment: recruitment,
					agentMastery: mastery
				),
				to: LiveContractsCacheSnapshot.filename(for: userID)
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
		if didAttemptForUser && !Task.isCancelled {
			hasAttemptedContractsLoad = true
		} else if contractsProgress != nil {
			hasAttemptedContractsLoad = true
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
		var didAttemptForUser = false
		await load { client in
			guard client.userID == userID, !Task.isCancelled else { return }
			didAttemptForUser = true
			do {
				let loaded = try await LoadoutInfo(using: client)
				guard client.userID == userID, !Task.isCancelled else { return }
				loadoutInfo = loaded
				if let loadedInventory = loaded.inventory {
					favoritesManager?.cacheInventory(loadedInventory, for: client.userID)
					LocalJSONStore.save(
						LiveInventorySnapshot(
							userID: userID,
							inventory: loadedInventory,
							fetchTime: .now
						),
						to: LiveInventorySnapshot.filename(for: userID)
					)
				}
				LocalJSONStore.save(
					LiveLoadoutSnapshot(
						userID: userID,
						loadout: loaded.loadout,
						fetchTime: .now
					),
					to: LiveLoadoutSnapshot.filename(for: userID)
				)
				await favoritesManager?.refresh(using: client)
				lastLoadoutRefresh = .now
			} catch Loadout.FetchError.uninitialized {
				throw WrongAccountError(user: user)
			}
		}
		if didAttemptForUser && !Task.isCancelled {
			hasAttemptedLoadoutLoad = true
		} else if loadoutInfo != nil {
			hasAttemptedLoadoutLoad = true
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
	var inventory: Inventory?
	
	init(loadout: Loadout, inventory: Inventory?) {
		self.loadout = loadout
		self.inventory = inventory
	}
	
	init(using client: ValorantClient) async throws {
		async let loadout = client.getLoadout()
		async let inventory = client.getInventory()
		self.loadout = try await loadout <- LocalDataProvider.dataFetched
		self.inventory = try await inventory
	}
}

private struct LoadoutLoadingSkeletonView: View {
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		let gridCols = [
			GridItem(.flexible(), spacing: 8),
			GridItem(.flexible(), spacing: 8),
		]
		let bentoCols = [
			GridItem(.flexible(), spacing: 10),
			GridItem(.flexible(), spacing: 10),
		]
		
		VStack(spacing: 16) {
			// Wide player card banner
			Color.secondary.opacity(Double(0.14))
				.aspectRatio(452.0 / 128.0, contentMode: .fit)
				.overlay(alignment: .bottomTrailing) {
					Circle()
						.fill(Color.secondary.opacity(Double(0.24)))
						.frame(width: 30, height: 30)
						.padding(8)
				}
				.clipShape(RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
				.cardStroke(AppRadius.compactCard, colorScheme: colorScheme)
			
			// Arsenal quick strip
			VStack(alignment: .leading, spacing: 12) {
				HStack(spacing: 10) {
					RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
						.fill(Color.secondary.opacity(Double(0.16)))
						.frame(width: 28, height: 28)
					VStack(alignment: .leading, spacing: 2) {
						Text("Weapon Loadout")
							.font(.headline)
						Text("00 equipped weapons")
							.font(.caption.monospacedDigit())
							.foregroundStyle(.secondary)
					}
					Spacer()
					Text("Customize")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.secondary)
				}
				
				LazyVGrid(columns: gridCols, spacing: 8) {
					ForEach(0..<4, id: \.self) { _ in
						VStack(alignment: .leading, spacing: 6) {
							Text("WEAPON")
								.font(.system(size: 10, weight: .bold))
								.tracking(0.8)
								.foregroundStyle(.secondary)
							RoundedRectangle(cornerRadius: 6, style: .continuous)
								.fill(Color.secondary.opacity(Double(0.12)))
								.frame(height: 36)
								.frame(maxWidth: .infinity)
						}
						.padding(10)
						.reconSurface(radius: AppRadius.nested, colorScheme: colorScheme, isElevated: true)
					}
				}
			}
			.padding(14)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			
			// Identity & Privacy block card
			VStack(spacing: 0) {
				skeletonActionRow(title: "Change Title")
				Divider().padding(.leading, 50)
				skeletonActionRow(title: "Level Border")
				Divider().padding(.leading, 50)
				skeletonActionRow(title: "Privacy Settings")
			}
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			
			// 2x2 Action Bento Grid
			LazyVGrid(columns: bentoCols, spacing: 10) {
				skeletonBentoTile(title: "Loadout Presets", subtitle: "Full gun sets")
				skeletonBentoTile(title: "Favorites Presets", subtitle: "In-game favorites")
				skeletonBentoTile(title: "Randomize", subtitle: "Shuffle skin pool")
				skeletonBentoTile(title: "Share", subtitle: "Profile & cards")
			}
			
			// Expressions / Spray wheel
			VStack(spacing: 10) {
				ReconSectionHeader("Expressions") {
					Text("Tap a slot to change")
						.font(.caption)
						.foregroundStyle(.tertiary)
				}
				
				Circle()
					.strokeBorder(Color.secondary.opacity(Double(0.16)), lineWidth: 52)
					.aspectRatio(1, contentMode: .fit)
					.frame(maxWidth: 280)
					.frame(maxWidth: .infinity)
					.padding(.vertical, 4)
			}
		}
		.padding(14)
		.redacted(reason: .placeholder)
		.accessibilityLabel("Loading Loadout")
	}
	
	private func skeletonActionRow(title: LocalizedStringKey) -> some View {
		HStack(spacing: 12) {
			RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
				.fill(Color.secondary.opacity(Double(0.14)))
				.frame(width: 24, height: 24)
			Text(title)
				.font(.body.weight(.medium))
			Spacer()
			Text("Value")
				.font(.subheadline)
				.foregroundStyle(.secondary)
		}
		.padding(.horizontal, 14)
		.padding(.vertical, 13)
	}
	
	private func skeletonBentoTile(title: LocalizedStringKey, subtitle: LocalizedStringKey) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
				.fill(Color.secondary.opacity(Double(0.14)))
				.frame(width: 30, height: 30)
			VStack(alignment: .leading, spacing: 2) {
				Text(title)
					.font(.subheadline.weight(.semibold))
					.lineLimit(1)
				Text(subtitle)
					.font(.caption2)
					.foregroundStyle(.secondary)
					.lineLimit(1)
			}
		}
		.padding(12)
		.frame(maxWidth: .infinity, alignment: .leading)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
	}
}

private struct PartyLoadingSkeletonView: View {
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		VStack(spacing: 14) {
			VStack(spacing: 10) {
				ForEach(0..<3, id: \.self) { _ in
					HStack(spacing: 12) {
						RoundedRectangle(cornerRadius: 10, style: .continuous)
							.fill(Color.secondary.opacity(Double(0.16)))
							.frame(width: 48, height: 48)
						VStack(alignment: .leading, spacing: 4) {
							Text("Player Name#TAG")
								.font(.subheadline.weight(.semibold))
							Text("Competitive Rank")
								.font(.caption)
								.foregroundStyle(.secondary)
						}
						Spacer()
						Capsule()
							.fill(Color.secondary.opacity(Double(0.14)))
							.frame(width: 58, height: 24)
					}
					.padding(8)
					.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
				}
			}
			
			Divider()
				.opacity(Double(0.45))
			
			HStack(spacing: 10) {
				Capsule()
					.fill(Color.secondary.opacity(Double(0.16)))
					.frame(width: 104, height: 38)
				Spacer(minLength: 4)
				Capsule()
					.fill(Color.secondary.opacity(Double(0.16)))
					.frame(width: 112, height: 38)
				Spacer(minLength: 4)
				Circle()
					.fill(Color.secondary.opacity(Double(0.16)))
					.frame(width: 42, height: 42)
				Circle()
					.fill(Color.secondary.opacity(Double(0.16)))
					.frame(width: 42, height: 42)
			}
		}
		.padding(14)
		.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme)
		.redacted(reason: .placeholder)
		.accessibilityLabel("Loading Party")
	}
}

private struct ContractsLoadingSkeletonView: View {
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		VStack(spacing: 14) {
			ScrollView(.horizontal, showsIndicators: false) {
				HStack(spacing: 8) {
					ForEach(ContractDetailsView.SectionTab.allCases) { tab in
						Text(tab.localizedTitle)
							.font(.subheadline.weight(.medium))
							.padding(.horizontal, 14)
							.padding(.vertical, 7)
							.background(Color.tertiaryGroupedBackground, in: Capsule())
					}
				}
				.padding(.horizontal, 14)
			}
			
			VStack(alignment: .leading, spacing: 14) {
				// Daily Checkpoints box
				VStack(alignment: .leading, spacing: 10) {
					HStack {
						Text("Daily Checkpoints")
							.font(.subheadline.weight(.semibold))
						Spacer()
						Text("00:00:00")
							.font(.caption.monospacedDigit())
							.foregroundStyle(.secondary)
					}
					HStack(spacing: 8) {
						ForEach(0..<4, id: \.self) { _ in
							RoundedRectangle(cornerRadius: 6, style: .continuous)
								.fill(Color.secondary.opacity(Double(0.14)))
								.frame(height: 36)
								.frame(maxWidth: .infinity)
						}
					}
				}
				.padding(14)
				.background(Color.tertiaryGroupedBackground.opacity(Double(0.6)), in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
				
				Divider()
				
				// Weekly Missions box
				VStack(alignment: .leading, spacing: 14) {
					HStack {
						Text("Weekly Missions")
							.font(.subheadline.weight(.semibold))
						Spacer()
						Text("00:00:00")
							.font(.caption.monospacedDigit())
							.foregroundStyle(.secondary)
					}
					
					ForEach(0..<3, id: \.self) { _ in
						VStack(spacing: 8) {
							HStack {
								Text("Complete weekly mission objective")
									.font(.subheadline)
								Spacer()
								Text("+12,000 XP")
									.font(.caption.weight(.medium))
									.foregroundStyle(.secondary)
							}
							Capsule()
								.fill(Color.secondary.opacity(Double(0.16)))
								.frame(height: 4)
							HStack {
								Text("0/10")
									.font(.caption.monospacedDigit())
									.foregroundStyle(.secondary)
								Spacer()
							}
						}
					}
				}
				.padding(14)
				.background(Color.tertiaryGroupedBackground.opacity(Double(0.6)), in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
			}
			.padding(.horizontal, 12)
		}
		.padding(.top, 8)
		.padding(.bottom, 12)
		.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme)
		.redacted(reason: .placeholder)
		.accessibilityLabel("Loading Contracts")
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
