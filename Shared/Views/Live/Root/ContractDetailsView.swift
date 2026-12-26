import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct ContractDetailsView: View {
	enum SectionTab: String, CaseIterable, Identifiable {
		case missions = "Missions"
		case battlePass = "Battle Pass"
		case agents = "Agents"
		case account = "Account"
		case newAgent = "New Agent"
		
		var id: String { rawValue }
		
		var localizedTitle: String {
			switch self {
			case .missions: return String(localized: "Missions")
			case .battlePass: return String(localized: "Battle Pass")
			case .agents: return String(localized: "Agents")
			case .account: return String(localized: "Account")
			case .newAgent: return String(localized: "New Agent")
			}
		}
		
		var symbol: String {
			switch self {
			case .missions: return "checklist"
			case .battlePass: return "star.circle.fill"
			case .agents: return "person.crop.rectangle.stack"
			case .account: return "chart.line.uptrend.xyaxis"
			case .newAgent: return "sparkles"
			}
		}
	}
	
	var contracts: ResolvedContracts
	var userID: User.ID? = nil
	var accountXP: AccountXP? = nil
	var activeRecruitment: ActiveRecruitmentEvent? = nil
	var agentMastery: AgentMastery? = nil
	@Binding var selectedTab: SectionTab
	
	init(
		contracts: ResolvedContracts,
		userID: User.ID? = nil,
		accountXP: AccountXP? = nil,
		activeRecruitment: ActiveRecruitmentEvent? = nil,
		agentMastery: AgentMastery? = nil,
		selectedTab: Binding<SectionTab>? = nil
	) {
		self.contracts = contracts
		self.userID = userID
		self.accountXP = accountXP
		self.activeRecruitment = activeRecruitment
		self.agentMastery = agentMastery
		self._selectedTab = selectedTab ?? .constant(.missions)
	}
	
	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	@State private var includeEpilogue = true
	@State private var cachedMasterySummaries: [AgentMasterySummary] = []
	@State private var cachedMasteryActEndDate: Date?
	@State private var cachedRecruitment: RecruitmentTabState?
	@State private var cachedBattlePass: BattlePassTabState?
	@State private var hasComputedRecruitment = false
	
	private struct MasteryCacheKey: Equatable {
		var isAgentsTab: Bool
		var userID: User.ID?
		var mastery: AgentMastery?
		var assetVersion: AssetVersion?
		var currentActID: Season.ID?
		var contractCount: Int
	}
	
	private struct BattlePassCacheKey: Equatable {
		var includeEpilogue: Bool
		var assetVersion: AssetVersion?
		var currentActID: Season.ID?
		var contractDetails: ContractDetails
		var accountXP: AccountXP?
	}
	
	private struct RecruitmentCacheKey: Equatable {
		var activeRecruitment: ActiveRecruitmentEvent?
		var progressCount: Int
		var assetVersion: AssetVersion?
	}
	
	private var visibleTabs: [SectionTab] {
		var tabs: [SectionTab] = [.missions, .battlePass, .agents, .account]
		if cachedRecruitment != nil || selectedTab == .newAgent {
			tabs.append(.newAgent)
		}
		return tabs
	}
	
	var body: some View {
		VStack(spacing: 16) {
			ReconSegmentedBar(
				options: visibleTabs,
				selection: $selectedTab,
				isScrollable: true,
				label: \.localizedTitle,
				icon: \.symbol,
				badgeDotColor: { tab in
					tab == .newAgent ? .valorantGold : nil
				}
			)
			
			Group {
				switch selectedTab {
				case .missions:
					missionsContent
				case .battlePass:
					battlePassContent
				case .agents:
					AgentMasterySectionView(
						summaries: cachedMasterySummaries,
						actEndDate: cachedMasteryActEndDate
					)
				case .account:
					AccountXPView(accountXP: accountXP)
				case .newAgent:
					newAgentContent
				}
			}
			.transaction { $0.animation = nil }
		}
		.task(id: RecruitmentCacheKey(
			activeRecruitment: activeRecruitment,
			progressCount: contracts.details.recruitmentProgress?.count ?? 0,
			assetVersion: assets?.version
		)) {
			cachedRecruitment = resolveRecruitmentInfo()
			hasComputedRecruitment = true
			if selectedTab == .newAgent && cachedRecruitment == nil {
				selectedTab = .missions
			}
		}
		.task(id: BattlePassCacheKey(
			includeEpilogue: includeEpilogue,
			assetVersion: assets?.version,
			currentActID: seasons?.currentAct()?.id,
			contractDetails: contracts.details,
			accountXP: accountXP
		)) {
			let built = await buildBattlePassState()
			guard !Task.isCancelled else { return }
			cachedBattlePass = built
		}
		.task(id: MasteryCacheKey(
			isAgentsTab: selectedTab == .agents,
			userID: userID,
			mastery: agentMastery,
			assetVersion: assets?.version,
			currentActID: seasons?.currentAct()?.id,
			contractCount: contracts.details.contracts.count
		)) {
			guard selectedTab == .agents else { return }
			let computed = await buildMasterySummariesOffMain()
			guard !Task.isCancelled else { return }
			cachedMasterySummaries = computed.summaries
			cachedMasteryActEndDate = computed.actEndDate
		}
	}
	
	// MARK: - Missions
	
	private var missionsContent: some View {
		VStack(spacing: 16) {
			VStack(alignment: .leading, spacing: 8) {
				sectionHeaderWithCountdown(
					title: "Daily Checkpoints",
					icon: "sun.max.fill",
					countdown: contracts.dailyRefresh
				)
				
				DailyTicketView(milestones: contracts.daily.milestones)
					.frame(maxWidth: 420)
					.frame(maxWidth: .infinity)
					.padding(16)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
			
			if !contracts.weeklies.isEmpty {
				VStack(alignment: .leading, spacing: 8) {
					sectionHeaderWithCountdown(
						title: "Weekly Missions",
						icon: "checklist",
						countdown: contracts.weeklyRefresh
					)
					
					VStack(spacing: 0) {
						ForEach(Array(contracts.weeklies.enumerated()), id: \.element.id) { index, mission in
							if index > 0 {
								SettingsRowDivider(leadingInset: 16)
							}
							Group {
								if let info = mission.info {
									MissionView(missionInfo: info, mission: mission.mission)
								} else {
									Text("Unknown mission!")
										.font(.subheadline)
										.foregroundStyle(.secondary)
								}
							}
							.padding(.horizontal, 16)
							.padding(.vertical, 13)
						}
					}
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				}
			}
			
			if let queued = contracts.queuedUpWeeklies, !queued.isEmpty {
				UpcomingMissionsList(missions: queued[...]) {
					Text("\($0) Queued-Up Weeklies", comment: "Missions Box: always at least 3")
				}
			}
			if let future = contracts.futureWeeklies, !future.isEmpty {
				UpcomingMissionsList(missions: future[...]) {
					Text("\($0) Future Weeklies", comment: "Missions Box: always at least 3")
				}
			}
		}
	}
	
	private func sectionHeaderWithCountdown(
		title: LocalizedStringKey,
		icon: String,
		countdown: Date?
	) -> some View {
		ReconSectionHeader(title, systemImage: icon, tint: appAccent) {
			if let countdown {
				HStack(spacing: 4) {
					CountdownText(target: countdown)
					Image(systemName: "clock")
				}
				.font(.caption2.weight(.semibold).monospacedDigit())
				.foregroundStyle(.secondary)
				.padding(.horizontal, 8)
				.padding(.vertical, 3)
				.background(Color.tertiaryGroupedBackground, in: Capsule())
			}
		}
	}
	
	// MARK: - Battle Pass
	
	@ViewBuilder
	private var battlePassContent: some View {
		if let state = cachedBattlePass {
			BattlePassTabCard(state: state, includeEpilogue: $includeEpilogue)
		} else {
			Text("No active Battle Pass contract found in current assets.")
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.frame(maxWidth: .infinity, alignment: .leading)
				.padding(16)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
	
	// MARK: - New Agent Recruitment
	
	@ViewBuilder
	private var newAgentContent: some View {
		if let recruitment = cachedRecruitment {
			NewAgentRecruitmentTabCard(recruitment: recruitment, accountXP: accountXP)
		} else if hasComputedRecruitment {
			VStack(alignment: .leading, spacing: 10) {
				Text("No Active Agent Recruitment")
					.font(.headline.weight(.bold))
				Text("There is no limited-time agent recruitment event running right now. Unlock past agents in-game or browse archived contracts.")
					.font(.caption)
					.foregroundStyle(.secondary)
				NavigationLink {
					ContractArchiveView()
				} label: {
					HStack {
						Text("Browse Contracts Archive")
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(.primary)
						Spacer()
						Image(systemName: "chevron.right")
							.font(.caption.weight(.bold))
							.foregroundStyle(.tertiary)
					}
					.padding(.horizontal, 14)
					.padding(.vertical, 10)
					.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
				}
				.buttonStyle(.reconCardPress)
			}
			.padding(16)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
	
	// MARK: - Off-Main Derivations
	
	private func buildBattlePassState() async -> BattlePassTabState? {
		let contractsSnap = contracts
		let assetsSnap = assets
		let seasonsSnap = seasons
		let includeEp = includeEpilogue
		let accountXPSnap = accountXP
		return await Task.detached(priority: .userInitiated) {
			guard let (info, progress) = PassPlanner.currentBattlePass(
				in: contractsSnap,
				assets: assetsSnap,
				seasons: seasonsSnap
			) else { return nil }
			let act = info.content.seasonID.flatMap { seasonsSnap?.act($0) } ?? seasonsSnap?.currentAct()
			let stats = PassPlanner.levelProgress(contract: info, details: progress, includeEpilogue: includeEp)
			let chapters = includeEp ? info.content.chapters : info.content.chapters.filter { !$0.isEpilogue }
			let levels = chapters.flatMap(\.levels)
			let nextReward = stats.currentLevel < levels.count ? levels[stats.currentLevel].reward : nil
			let planner = PassPlanner(
				totalXPRequired: stats.totalXP,
				currentXP: stats.earnedXP,
				endDate: act?.timeSpan.end,
				contracts: contractsSnap,
				accountXP: accountXPSnap
			)
			let summary = planner.computeSummary()
			return BattlePassTabState(
				contractInfo: info,
				progress: progress,
				endDate: act?.timeSpan.end,
				currentLevel: stats.currentLevel,
				totalLevels: stats.totalLevels,
				levelXP: stats.levelXP,
				levelTotalXP: stats.levelTotalXP,
				nextReward: nextReward,
				planner: planner,
				plannerSummary: summary
			)
		}.value
	}
	
	private func resolveRecruitmentInfo() -> RecruitmentTabState? {
		if let activeRecruitment, activeRecruitment.isActive {
			let earned = contracts.details.recruitmentProgress?
				.first(where: { $0.agentID == activeRecruitment.agentID })?
				.progressionEarned ?? 0
			return RecruitmentTabState(
				agentID: activeRecruitment.agentID,
				earned: earned,
				threshold: max(1, activeRecruitment.milestoneThreshold),
				endDate: activeRecruitment.endDate
			)
		}
		if let progress = contracts.details.recruitmentProgress?.first,
		   let agent = assets?.agents[progress.agentID],
		   let data = agent.recruitmentData {
			return RecruitmentTabState(
				agentID: agent.id,
				earned: progress.progressionEarned,
				threshold: max(1, data.milestoneThreshold),
				endDate: data.endDate
			)
		}
		if let activeAssetAgent = assets?.agents.values.first(where: { ($0.recruitmentData?.endDate ?? .distantPast) > Date() }),
		   let data = activeAssetAgent.recruitmentData {
			return RecruitmentTabState(
				agentID: activeAssetAgent.id,
				earned: 0,
				threshold: max(1, data.milestoneThreshold),
				endDate: data.endDate
			)
		}
		return nil
	}
	
	private func buildMasterySummariesOffMain() async -> (summaries: [AgentMasterySummary], actEndDate: Date?) {
		let uid = userID
		let masterySnap = agentMastery
		let assetsSnap = assets
		let currentAct = seasons?.currentAct()
		let prevAct = assets?.seasons.actBefore(currentAct)
		let contractDetails = contracts.details
		let cachedMatches: [MatchDetails]
		if let uid, let list = await LocalDataProvider.shared.matchListManager.cachedObject(for: uid) {
			let ids = Array(list.matches.prefix(40).map(\.id))
			cachedMatches = await LocalDataProvider.shared.matchDetailsManager.loadFromDiskOnly(for: ids)
		} else {
			cachedMatches = []
		}
		let summaries = await Task.detached(priority: .userInitiated) {
			AgentMasteryCalculator.buildFromRiot(
				masterySnap,
				userID: uid,
				matches: cachedMatches,
				assets: assetsSnap,
				contractsDetails: contractDetails,
				currentAct: currentAct,
				previousAct: prevAct
			)
		}.value
		return (summaries, currentAct?.timeSpan.end)
	}
}

#if DEBUG
struct ContractDetailsView_Previews: PreviewProvider, PreviewProviderWithAssets {
	static func previews(assets: AssetCollection) -> some View {
		ScrollView {
			ContractDetailsView(contracts: PreviewData.resolvedContracts, userID: PreviewData.userID)
				.padding(16)
		}
		.background(Color.groupedBackground)
		.environmentObject(AccountManager.mocked)
	}
}
#endif
