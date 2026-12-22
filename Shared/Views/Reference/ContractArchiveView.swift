import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct ContractArchiveView: View {
	enum Category: String, CaseIterable, Identifiable {
		case battlePasses = "Battle Passes"
		case agents = "Agents"
		case events = "Events"
		case all = "All"
		
		var id: String { rawValue }
		
		var localizedTitle: String {
			switch self {
			case .battlePasses: return String(localized: "Battle Passes")
			case .agents: return String(localized: "Agents")
			case .events: return String(localized: "Events")
			case .all: return String(localized: "All")
			}
		}
	}
	
	@EnvironmentObject private var accountManager: AccountManager
	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var category: Category = .agents
	@State private var search = ""
	@State private var debouncedSearch = ""
	@State private var agentMastery: AgentMastery?
	@State private var contractDetails: ContractDetails?
	@State private var computedMasteries: [AgentMasterySummary] = []
	@State private var sortedContracts: [ContractInfo] = []
	@State private var contractsByCategory: [Category: [ContractInfo]] = [:]
	@State private var contractsByID: [Contract.ID: Contract] = [:]
	@State private var levelCountByContractID: [Contract.ID: Int] = [:]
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
		let query = debouncedSearch.trimmingCharacters(in: .whitespacesAndNewlines)
		
		VStack(spacing: 0) {
			ReconSegmentedBar(
				options: Category.allCases,
				selection: $category,
				isScrollable: true,
				label: \.localizedTitle
			)
			.padding(.horizontal, 16)
			.padding(.top, 8)
			.padding(.bottom, 6)
			
			ScrollView {
				LazyVStack(alignment: .leading, spacing: 18) {
					if assets != nil {
						if category == .agents {
							agentsDualDropdownSections(query: query)
						} else {
							let baseContracts = contractsByCategory[category] ?? []
							let contracts = query.isEmpty
								? baseContracts
								: baseContracts.filter { $0.displayName.localizedCaseInsensitiveContains(query) }
							
							VStack(alignment: .leading, spacing: 8) {
								ReconSectionHeader("Contracts", systemImage: "archivebox.fill") {
									Text("\(contracts.count)")
										.font(.caption.weight(.bold).monospacedDigit())
										.foregroundStyle(.secondary)
								}
								
								if contracts.isEmpty {
									VStack(spacing: 6) {
										Text("No matching contracts")
											.font(.headline)
										Text("Try adjusting your search or category filter.")
											.font(.subheadline)
											.foregroundStyle(.secondary)
									}
									.frame(maxWidth: .infinity)
									.padding(.vertical, 28)
									.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
								} else {
									LazyVStack(spacing: 10) {
										ForEach(contracts) { contract in
											contractNavigationRow(contract)
										}
									}
								}
							}
						}
					}
				}
				.padding(16)
				.transaction { $0.animation = nil }
			}
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.searchable(text: $search, prompt: Text("Search agents or contracts"))
		.task(id: search) {
			if search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
				debouncedSearch = ""
				return
			}
			try? await Task.sleep(nanoseconds: 120_000_000)
			guard !Task.isCancelled else { return }
			debouncedSearch = search
		}
		.navigationTitle("Contracts")
		.navigationBarTitleDisplayMode(.inline)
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
		
		let baseLegacy = contractsByCategory[.agents] ?? []
		let legacyContracts = query.isEmpty
			? baseLegacy
			: baseLegacy.filter { $0.displayName.localizedCaseInsensitiveContains(query) }
		
		VStack(alignment: .leading, spacing: 10) {
			collapsibleHeader(
				title: "Agent Masteries",
				icon: "star.circle.fill",
				tint: .accentColor,
				count: summaries.count,
				isExpanded: $masteriesExpanded
			)
			
			if masteriesExpanded {
				LazyVStack(spacing: 10) {
					ForEach(summaries) { item in
						NavigationLink {
							AgentMasteryDetailView(summary: item, actEndDate: currentAct?.timeSpan.end)
						} label: {
							HStack(spacing: 12) {
								ZStack(alignment: .bottomTrailing) {
									AgentImage.icon(item.agentID)
										.frame(width: 46, height: 46)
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
											.foregroundStyle(.primary)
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
								
								Image(systemName: "chevron.right")
									.font(.caption.weight(.semibold))
									.foregroundStyle(.tertiary)
							}
							.padding(12)
							.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
						}
						.buttonStyle(.reconCardPress)
					}
				}
			}
		}
		
		VStack(alignment: .leading, spacing: 10) {
			collapsibleHeader(
				title: "Legacy Agent Contracts",
				icon: "archivebox.fill",
				tint: .secondary,
				count: legacyContracts.count,
				isExpanded: $legacyContractsExpanded
			)
			
			if legacyContractsExpanded {
				LazyVStack(spacing: 10) {
					ForEach(legacyContracts) { contract in
						contractNavigationRow(contract)
					}
				}
			}
		}
	}
	
	private func collapsibleHeader(
		title: LocalizedStringKey,
		icon: String,
		tint: Color,
		count: Int,
		isExpanded: Binding<Bool>
	) -> some View {
		Button {
			withAnimation(.spring(response: Double(0.28), dampingFraction: Double(0.84))) {
				isExpanded.wrappedValue.toggle()
			}
		} label: {
			HStack(spacing: 10) {
				Image(systemName: icon)
					.font(.system(size: 14, weight: .bold))
					.foregroundStyle(tint)
					.frame(width: 28, height: 28)
					.background(tint.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
				
				Text(title)
					.font(.headline.weight(.bold))
					.foregroundStyle(.primary)
				
				Spacer()
				
				Text("\(count)")
					.font(.caption.weight(.bold).monospacedDigit())
					.foregroundStyle(.secondary)
					.padding(.horizontal, 8)
					.padding(.vertical, 3)
					.background(Color.tertiaryGroupedBackground, in: Capsule())
				
				Image(systemName: isExpanded.wrappedValue ? "chevron.up" : "chevron.down")
					.font(.caption.weight(.bold))
					.foregroundStyle(.secondary)
			}
			.padding(.horizontal, 14)
			.padding(.vertical, 11)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		}
		.buttonStyle(.reconCardPress)
	}
	
	private func contractNavigationRow(_ contract: ContractInfo) -> some View {
		let progress = contractsByID[contract.id]
		let levelCount = levelCountByContractID[contract.id] ?? 0
		return NavigationLink {
			ContractPassDetailsView(contractInfo: contract, progress: progress)
		} label: {
			HStack(spacing: 12) {
				Group {
					if let agentID = contract.content.agentID {
						AgentImage.icon(agentID)
					} else if let icon = contract.displayIcon {
						icon.view(bucket: .icon)
					} else {
						Image(systemName: "archivebox")
							.foregroundStyle(Color.accentColor)
					}
				}
				.frame(width: 40, height: 40)
				.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
				.clipShape(RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
				
				VStack(alignment: .leading, spacing: 5) {
					HStack {
						Text(contract.displayName)
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(.primary)
							.lineLimit(1)
						Spacer()
						if let progress {
							Text("Tier \(progress.levelReached) / \(levelCount)")
								.font(.caption.weight(.bold).monospacedDigit())
								.foregroundStyle(Color.accentColor)
						} else {
							Text("\(levelCount) tiers")
								.font(.caption.monospacedDigit())
								.foregroundStyle(.secondary)
						}
					}
					
					if let progress, levelCount > 0 {
						let fraction = min(max(Double(progress.levelReached) / Double(levelCount), Double(0)), Double(1))
						ZStack(alignment: .leading) {
							Capsule()
								.fill(Color.tertiaryGroupedBackground)
							if fraction > 0 {
								HorizontalFillCapsuleShape(fraction: fraction, minWidth: 6)
									.fill(Color.accentColor)
							}
						}
						.frame(height: 5)
					}
				}
				
				Image(systemName: "chevron.right")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.tertiary)
			}
			.padding(12)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		}
		.buttonStyle(.reconCardPress)
	}
	
	private func recomputeArchiveData() {
		guard let assets else {
			computedMasteries = []
			sortedContracts = []
			contractsByCategory = [:]
			contractsByID = [:]
			levelCountByContractID = [:]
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
		let sorted = assets.contracts.values
			.sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
		sortedContracts = sorted
		contractsByCategory = [
			.battlePasses: sorted.filter { $0.content.relationType == .season },
			.agents: sorted.filter { $0.content.relationType == .agent },
			.events: sorted.filter { $0.content.relationType == .event },
			.all: sorted,
		]
		contractsByID = Dictionary(
			(contractDetails?.contracts ?? []).map { ($0.id, $0) },
			uniquingKeysWith: { first, _ in first }
		)
		levelCountByContractID = Dictionary(
			sorted.map { ($0.id, $0.content.chapters.reduce(0) { $0 + $1.levels.count }) },
			uniquingKeysWith: { first, _ in first }
		)
	}
	
	private func loadLiveAgentData() async {
		guard let account = accountManager.activeAccount else { return }
		let expectedAccountID = account.id
		let client = account.client
		async let masteryTask = try? client.getAgentMastery()
		async let detailsTask = try? client.getContractDetails()
		let (m, d) = await (masteryTask, detailsTask)
		guard !Task.isCancelled, accountManager.activeAccount?.id == expectedAccountID else { return }
		agentMastery = m
		contractDetails = d
		dataRevision &+= 1
	}
}
