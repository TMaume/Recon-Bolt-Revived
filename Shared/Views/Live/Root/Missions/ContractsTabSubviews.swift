import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct BattlePassTabState {
	let contractInfo: ContractInfo
	let progress: Contract?
	let endDate: Date?
	let currentLevel: Int
	let totalLevels: Int
	let levelXP: Int
	let levelTotalXP: Int
	let nextReward: ContractInfo.Reward?
	let planner: PassPlanner
	let plannerSummary: PassPlanner.Summary
}

struct RecruitmentTabState: Equatable {
	let agentID: Agent.ID
	let earned: Int
	let threshold: Int
	let endDate: Date
}

struct BattlePassTabCard: View {
	let state: BattlePassTabState
	@Binding var includeEpilogue: Bool
	
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	var body: some View {
		let ratio = Double(state.levelXP) / Double(max(1, state.levelTotalXP))
		let pct = Int((ratio * Double(100)).rounded())
		let rem = max(0, state.levelTotalXP - state.levelXP)
		
		VStack(spacing: 14) {
			VStack(alignment: .leading, spacing: 14) {
				HStack(alignment: .center) {
					ReconSectionHeader(LocalizedStringKey(state.contractInfo.displayName), systemImage: "star.circle.fill", tint: appAccent)
					if let endDate = state.endDate, endDate > Date() {
						HStack(spacing: 4) {
							CountdownText(target: endDate)
							Image(systemName: "clock")
						}
						.font(.caption2.weight(.semibold).monospacedDigit())
						.foregroundStyle(.secondary)
						.padding(.horizontal, 8)
						.padding(.vertical, 3)
						.background(Color.tertiaryGroupedBackground, in: Capsule())
					}
				}
				
				if let reward = state.nextReward {
					HStack(spacing: 12) {
						rewardIcon(for: reward)
							.frame(width: 48, height: 48)
							.background(
								Color.tertiaryGroupedBackground,
								in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
							)
							.clipShape(RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
						
						VStack(alignment: .leading, spacing: 3) {
							Text(PassPlanner.rewardTitle(for: reward, assets: assets))
								.font(.subheadline.weight(.bold))
								.foregroundStyle(.primary)
								.lineLimit(2)
							Text("Level \(state.currentLevel) / \(state.totalLevels)")
								.font(.caption.monospacedDigit())
								.foregroundStyle(.secondary)
						}
						Spacer()
					}
				} else {
					HStack(spacing: 8) {
						Image(systemName: "checkmark.seal.fill")
							.foregroundStyle(Color.valorantPositive)
						Text("Level \(state.currentLevel) / \(state.totalLevels) Completed")
							.font(.subheadline.weight(.bold))
							.foregroundStyle(Color.valorantPositive)
					}
				}
				
				VStack(spacing: 6) {
					Capsule()
						.fill(Color.primary.opacity(Double(0.10)))
						.overlay(alignment: .leading) {
							if ratio > Double(0) {
								HorizontalFillCapsuleShape(fraction: ratio, minWidth: 6)
									.fill(appAccent)
							}
						}
						.clipShape(Capsule())
						.frame(height: 7)
					
					HStack {
						Text("\(pct)% · \(state.levelXP.formatted()) / \(state.levelTotalXP.formatted()) XP")
							.font(.caption2.weight(.semibold).monospacedDigit())
							.foregroundStyle(.secondary)
						Spacer()
						Text("\(rem.formatted()) XP left")
							.font(.caption2.monospacedDigit())
							.foregroundStyle(.secondary)
					}
				}
			}
			.padding(16)
			.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme, accentTint: appAccent)
			
			PassPlannerCard(
				planner: state.planner,
				precomputedSummary: state.plannerSummary,
				includeEpilogue: $includeEpilogue
			)
			
			NavigationLink {
				ContractPassDetailsView(contractInfo: state.contractInfo, progress: state.progress)
			} label: {
				HStack {
					Text("View \(state.contractInfo.displayName)")
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.primary)
					Spacer()
					Image(systemName: "chevron.right")
						.font(.caption.weight(.bold))
						.foregroundStyle(.tertiary)
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 13)
				.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
			}
			.buttonStyle(.reconCardPress)
		}
	}
	
	@ViewBuilder
	private func rewardIcon(for reward: ContractInfo.Reward) -> some View {
		if let image = PassPlanner.rewardIcon(for: reward, assets: assets) {
			image.view(bucket: .icon)
				.clipShape(RoundedRectangle(cornerRadius: reward.type == .playerCard ? 6 : 0, style: .continuous))
		} else {
			Image(systemName: "gift.fill")
				.foregroundStyle(.secondary)
		}
	}
}

struct NewAgentRecruitmentTabCard: View {
	let recruitment: RecruitmentTabState
	let accountXP: AccountXP?
	
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	var body: some View {
		let pct = recruitment.threshold > 0
			? Double(min(recruitment.earned, recruitment.threshold)) / Double(recruitment.threshold)
			: Double(0)
		let rem = max(0, recruitment.threshold - recruitment.earned)
		let planner = PassPlanner(
			totalXPRequired: recruitment.threshold,
			currentXP: recruitment.earned,
			endDate: recruitment.endDate,
			accountXP: accountXP
		)
		
		VStack(spacing: 14) {
			VStack(alignment: .leading, spacing: 14) {
				HStack {
					ReconSectionHeader("Agent Recruitment", systemImage: "sparkles", tint: .valorantGold)
					if recruitment.endDate > Date() {
						HStack(spacing: 4) {
							CountdownText(target: recruitment.endDate)
							Image(systemName: "clock")
						}
						.font(.caption2.weight(.semibold).monospacedDigit())
						.foregroundStyle(.secondary)
						.padding(.horizontal, 8)
						.padding(.vertical, 3)
						.background(Color.tertiaryGroupedBackground, in: Capsule())
					}
				}
				
				HStack(spacing: 12) {
					AgentImage.icon(recruitment.agentID)
						.frame(width: 48, height: 48)
						.clipShape(RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
					AgentLabel(agent: recruitment.agentID)
						.font(.headline.weight(.bold))
					Spacer()
				}
				
				VStack(spacing: 6) {
					Capsule()
						.fill(Color.primary.opacity(Double(0.10)))
						.overlay(alignment: .leading) {
							if pct > Double(0) {
								HorizontalFillCapsuleShape(fraction: pct, minWidth: 6)
									.fill(appAccent)
							}
						}
						.clipShape(Capsule())
						.frame(height: 7)
					
					HStack {
						Text("\(Int((pct * Double(100)).rounded()))% · \(recruitment.earned.formatted()) / \(recruitment.threshold.formatted()) XP")
							.font(.caption2.weight(.semibold).monospacedDigit())
							.foregroundStyle(.secondary)
						Spacer()
						Text("\(rem.formatted()) XP left")
							.font(.caption2.monospacedDigit())
							.foregroundStyle(.secondary)
					}
				}
			}
			.padding(16)
			.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme, accentTint: .valorantGold)
			
			PassPlannerCard(planner: planner)
		}
	}
}

struct ContractsLoadingSkeletonView: View {
	var selectedTab: ContractDetailsView.SectionTab = .missions
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		VStack(spacing: 16) {
			tabBarSkeleton
			
			switch selectedTab {
			case .battlePass:
				battlePassSkeleton
			case .agents:
				agentsSkeleton
			case .account:
				accountSkeleton
			default:
				missionsSkeleton
			}
		}
		.redacted(reason: .placeholder)
		.accessibilityLabel("Loading Contracts")
	}
	
	private var tabBarSkeleton: some View {
		HStack(spacing: 4) {
			ForEach(0..<4, id: \.self) { index in
				Text("Missions")
					.font(.subheadline.weight(.semibold))
					.frame(maxWidth: .infinity)
					.padding(.vertical, 8)
					.background(
						index == 0 ? Color.elevatedSegmentThumb : Color.clear,
						in: Capsule()
					)
			}
		}
		.padding(4)
		.background(Color.tertiaryGroupedBackground, in: Capsule())
	}
	
	private var missionsSkeleton: some View {
		VStack(spacing: 16) {
			VStack(alignment: .leading, spacing: 8) {
				skeletonHeader("Daily Checkpoints", trailing: "00:00:00")
				HStack(spacing: 16) {
					ForEach(0..<4, id: \.self) { _ in
						Circle()
							.fill(Color.secondary.opacity(Double(0.18)))
							.frame(width: 32, height: 32)
					}
				}
				.frame(maxWidth: .infinity)
				.padding(16)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
			
			VStack(alignment: .leading, spacing: 8) {
				skeletonHeader("Weekly Missions", trailing: "00:00:00")
				VStack(spacing: 0) {
					ForEach(0..<3, id: \.self) { index in
						if index > 0 {
							SettingsRowDivider(leadingInset: 16)
						}
						VStack(alignment: .leading, spacing: 8) {
							HStack {
								Text("Complete weekly mission objective")
									.font(.subheadline.weight(.medium))
								Spacer()
								Text("+12,000 XP")
									.font(.caption2.weight(.bold))
									.padding(.horizontal, 8)
									.padding(.vertical, 4)
									.background(Color.secondary.opacity(Double(0.14)), in: Capsule())
							}
							Capsule()
								.fill(Color.secondary.opacity(Double(0.16)))
								.frame(height: 6)
							HStack {
								Text("0 / 10")
									.font(.caption2.monospacedDigit())
								Spacer()
								Text("0%")
									.font(.caption2.monospacedDigit())
							}
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 13)
					}
				}
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
		}
	}
	
	private var battlePassSkeleton: some View {
		VStack(spacing: 14) {
			VStack(alignment: .leading, spacing: 14) {
				skeletonHeader("Battle Pass", trailing: "12d")
				HStack(spacing: 12) {
					RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
						.fill(Color.secondary.opacity(Double(0.18)))
						.frame(width: 48, height: 48)
					VStack(alignment: .leading, spacing: 4) {
						Text("Reward Title")
							.font(.subheadline.weight(.bold))
						Text("Level 24 / 55")
							.font(.caption)
					}
					Spacer()
				}
				Capsule()
					.fill(Color.secondary.opacity(Double(0.16)))
					.frame(height: 7)
			}
			.padding(16)
			.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme)
			
			HStack {
				Text("Pass Planner")
					.font(.subheadline.weight(.bold))
				Spacer()
				Text("On Track")
					.font(.caption2.weight(.bold))
			}
			.padding(14)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
	
	private var agentsSkeleton: some View {
		VStack(alignment: .leading, spacing: 8) {
			skeletonHeader("Agent Mastery", trailing: "12d")
			VStack(spacing: 12) {
				RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous)
					.fill(Color.secondary.opacity(Double(0.18)))
					.frame(height: 168)
				ForEach(0..<2, id: \.self) { _ in
					HStack(spacing: 12) {
						RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
							.fill(Color.secondary.opacity(Double(0.18)))
							.frame(width: 48, height: 48)
						VStack(alignment: .leading, spacing: 6) {
							Text("Agent Name").font(.body.weight(.semibold))
							Capsule().fill(Color.secondary.opacity(Double(0.16))).frame(height: 4)
						}
					}
				}
			}
			.padding(14)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
	
	private var accountSkeleton: some View {
		VStack(spacing: 14) {
			VStack(alignment: .leading, spacing: 14) {
				HStack {
					Text("ACCOUNT LEVEL")
						.font(.caption2.weight(.bold))
					Spacer()
					Text("142")
						.font(.system(size: 30, weight: .black, design: .rounded))
				}
				Capsule()
					.fill(Color.secondary.opacity(Double(0.16)))
					.frame(height: 8)
				HStack {
					Text("First Win of the Day").font(.subheadline)
					Spacer()
					Text("Available").font(.caption.weight(.bold))
				}
			}
			.padding(16)
			.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme)
		}
	}
	
	private func skeletonHeader(_ title: LocalizedStringKey, trailing: String) -> some View {
		HStack {
			Text(title)
				.font(.caption2.weight(.bold))
			Spacer()
			Text(trailing)
				.font(.caption2.monospacedDigit())
				.padding(.horizontal, 8)
				.padding(.vertical, 3)
				.background(Color.tertiaryGroupedBackground, in: Capsule())
		}
		.padding(.horizontal, 4)
	}
}
