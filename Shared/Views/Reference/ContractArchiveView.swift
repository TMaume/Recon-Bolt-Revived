import SwiftUI
import ValorantAPI

struct ContractArchiveView: View {
	enum Category: String, CaseIterable, Identifiable {
		case battlePasses = "Battle Passes"
		case agents = "Agents"
		case events = "Events"
		case all = "All"
		
		var id: String { rawValue }
	}
	
	@EnvironmentObject private var accountManager: AccountManager
	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons
	
	@State private var category: Category = .agents
	@State private var search = ""
	@State private var agentMastery: AgentMastery?
	@State private var contractDetails: ContractDetails?
	@State private var computedMasteries: [AgentMasterySummary] = []
	@State private var sortedContracts: [ContractInfo] = []
	@State private var dataRevision = 0
	@State private var masteriesExpanded = true
	@State private var legacyContractsExpanded = false
	
	private struct ComputeKey: Equatable {
		let accountID: User.ID?
		let assetsCount: Int
		let currentActID: Act.ID?
		let dataRevision: Int
	}
	
	private var computeKey: ComputeKey {
		ComputeKey(
			accountID: accountManager.activeAccount?.id,
			assetsCount: assets?.contracts.count ?? 0,
			currentActID: seasons?.currentAct()?.id,
			dataRevision: dataRevision
		)
	}
	
	var body: some View {
		let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
		
		List {
			Section {
				Picker("Category", selection: $category) {
					ForEach(Category.allCases) { item in
						Text(item.rawValue).tag(item)
					}
				}
				.pickerStyle(.segmented)
				.listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
			}
			
			if assets != nil {
				if category == .agents {
					agentsDualDropdownSections(query: query)
				} else {
					let contracts = sortedContracts
						.filter { contract in
							switch category {
							case .battlePasses: return contract.content.relationType == .season
							case .agents: return contract.content.relationType == .agent
							case .events: return contract.content.relationType == .event
							case .all: return true
							}
						}
						.filter {
							query.isEmpty || $0.displayName.localizedCaseInsensitiveContains(query)
						}
					
					Section {
						ForEach(contracts) { contract in
							contractNavigationRow(contract)
						}
					} header: {
						Text("Contracts (\(contracts.count))")
							.monospacedDigit()
					}
				}
			}
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.searchable(text: $search, prompt: Text("Search agents or contracts"))
		.navigationTitle("Contracts")
		.task(id: accountManager.activeAccount?.id) {
			await loadLiveAgentData()
		}
		.task(id: computeKey) {
			recomputeArchiveData()
		}
		.refreshable {
			await loadLiveAgentData()
		}
	}
	
	@ViewBuilder
	private func agentsDualDropdownSections(query: String) -> some View {
		let currentAct = seasons?.currentAct()
		let summaries = computedMasteries
			.filter { query.isEmpty || $0.displayName.localizedCaseInsensitiveContains(query) }
		
		let legacyContracts = sortedContracts
			.filter { $0.content.relationType == .agent }
			.filter { query.isEmpty || $0.displayName.localizedCaseInsensitiveContains(query) }
		
		Section {
			DisclosureGroup(isExpanded: $masteriesExpanded) {
				ForEach(summaries) { item in
					NavigationLink {
						AgentMasteryDetailView(summary: item, actEndDate: currentAct?.timeSpan.end)
					} label: {
						HStack(spacing: 12) {
							ZStack(alignment: .bottomTrailing) {
								AgentImage.icon(item.agentID)
									.frame(width: 44, height: 44)
									.clipShape(RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
								let badge = max(item.currentActLevel, item.lastActLevel)
								if badge > 0 {
									Text(String(format: "%02d", badge))
										.font(.caption2.weight(.bold).monospacedDigit())
										.padding(.horizontal, 4)
										.padding(.vertical, 1)
										.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
								}
							}
							
							VStack(alignment: .leading, spacing: 4) {
								HStack {
									Text(item.displayName)
										.font(.body.weight(.semibold))
									Spacer()
									LaurelBadge(level: item.lifetimeLevel)
								}
								
								MasterySegmentedBar(
									actLevel: item.currentActLevel,
									inLevelProgress: item.levelProgress,
									compact: true
								)
								
								Text("Act Level \(item.currentActLevel) • \(item.xpInCurrentLevel.formatted()) / \(item.nextLevelMPNeeded.formatted()) MP")
									.font(.caption2.monospacedDigit())
									.foregroundStyle(.secondary)
							}
						}
						.padding(.vertical, 4)
					}
				}
			} label: {
				HStack {
					Image(systemName: "star.circle.fill")
						.foregroundStyle(Color.accentColor)
					Text("Agent Masteries")
						.font(.headline)
					Spacer()
					Text("\(summaries.count)")
						.font(.caption.monospacedDigit())
						.foregroundStyle(.secondary)
				}
			}
		}
		
		Section {
			DisclosureGroup(isExpanded: $legacyContractsExpanded) {
				ForEach(legacyContracts) { contract in
					contractNavigationRow(contract)
				}
			} label: {
				HStack {
					Image(systemName: "archivebox.fill")
						.foregroundStyle(.secondary)
					Text("Legacy Agent Contracts")
						.font(.headline)
					Spacer()
					Text("\(legacyContracts.count)")
						.font(.caption.monospacedDigit())
						.foregroundStyle(.secondary)
				}
			}
		}
	}
	
	private func contractNavigationRow(_ contract: ContractInfo) -> some View {
		let progress = contractDetails?.contracts.first { $0.id == contract.id }
		return NavigationLink {
			ContractPassDetailsView(contractInfo: contract, progress: progress)
		} label: {
			HStack(spacing: 12) {
				if let agentID = contract.content.agentID {
					AgentImage.icon(agentID)
						.frame(width: 36, height: 36)
						.clipShape(RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
				} else if let icon = contract.displayIcon {
					icon.view(bucket: .icon)
						.frame(width: 36, height: 36)
				} else {
					Image(systemName: "archivebox")
						.frame(width: 36, height: 36)
						.foregroundStyle(Color.accentColor)
				}
				
				VStack(alignment: .leading, spacing: 2) {
					Text(contract.displayName)
						.font(.body.weight(.medium))
					let levelCount = contract.content.chapters.reduce(0) { $0 + $1.levels.count }
					if let progress {
						Text("Tier \(progress.levelReached) / \(levelCount)")
							.font(.caption.monospacedDigit())
							.foregroundStyle(.secondary)
					} else {
						Text("\(levelCount) tiers")
							.font(.caption.monospacedDigit())
							.foregroundStyle(.secondary)
					}
				}
			}
			.padding(.vertical, 2)
		}
	}
	
	private func recomputeArchiveData() {
		guard let assets else {
			computedMasteries = []
			sortedContracts = []
			return
		}
		let uid = accountManager.activeAccount?.id
		let cachedMatches: [MatchDetails] = {
			guard let uid,
				  let list = LocalDataProvider.shared.matchListManager.loadedObject(for: uid) else { return [] }
			return list.matches.prefix(40).compactMap {
				LocalDataProvider.shared.matchDetailsManager.loadedObject(for: $0.id)
			}
		}()
		let currentAct = seasons?.currentAct()
		let prevAct = assets.seasons.actBefore(currentAct)
		computedMasteries = AgentMasteryCalculator.buildFromRiot(
			agentMastery,
			userID: uid,
			matches: cachedMatches,
			assets: assets,
			contractsDetails: contractDetails,
			currentAct: currentAct,
			previousAct: prevAct
		)
		sortedContracts = assets.contracts.values
			.sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
	}
	
	private func loadLiveAgentData() async {
		guard let client = accountManager.activeAccount?.client else { return }
		async let masteryTask = try? client.getAgentMastery()
		async let detailsTask = try? client.getContractDetails()
		let (m, d) = await (masteryTask, detailsTask)
		agentMastery = m
		contractDetails = d
		dataRevision &+= 1
	}
}
