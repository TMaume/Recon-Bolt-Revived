import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct AgentMasteryDetailView: View {
	var summary: AgentMasterySummary
	var actEndDate: Date?
	
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	private var portraitTierLevel: Int {
		max(summary.currentActLevel, summary.lastActLevel)
	}
	
	private let milestoneColumns = [
		GridItem(.flexible(), spacing: 10),
		GridItem(.flexible(), spacing: 10),
	]
	
	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 16) {
				AgentMasteryHeroCard(summary: summary, showProgressBar: false)
				
				actLevelsCard
				
				rewardTrackSection
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle(summary.displayName)
		.navigationBarTitleDisplayMode(.inline)
	}
	
	private var actLevelsCard: some View {
		VStack(alignment: .leading, spacing: 14) {
			HStack {
				ReconSectionHeader("Act Levels", systemImage: "chart.bar.fill", tint: appAccent)
				if let actEndDate, actEndDate > Date() {
					HStack(spacing: 4) {
						CountdownText(target: actEndDate)
						Image(systemName: "clock")
					}
					.font(.caption2.weight(.semibold).monospacedDigit())
					.foregroundStyle(.secondary)
					.padding(.horizontal, 8)
					.padding(.vertical, 3)
					.background(Color.tertiaryGroupedBackground, in: Capsule())
				}
			}
			
			HStack(alignment: .firstTextBaseline) {
				Text("Act Level \(summary.currentActLevel)")
					.font(.title3.weight(.bold))
				Spacer()
				Text("\(summary.xpInCurrentLevel.formatted()) / \(summary.nextLevelMPNeeded.formatted()) MP")
					.font(.subheadline.weight(.semibold).monospacedDigit())
					.foregroundStyle(appAccent)
			}
			
			MasterySegmentedBar(
				actLevel: summary.currentActLevel,
				inLevelProgress: summary.levelProgress,
				fillColor: appAccent
			)
			
			LazyVGrid(columns: milestoneColumns, spacing: 10) {
				ForEach(AgentMasteryCalculator.portraitUpgradeMilestones) { milestone in
					portraitMilestoneTile(milestone)
				}
			}
			
			Text("Act Levels 1, 4, 7, and 10 each unlock a Portrait Upgrade. Upgrades reached last Act stay on the portrait.")
				.font(.caption)
				.foregroundStyle(.secondary)
			
			SettingsRowDivider(leadingInset: 0)
			
			HStack {
				Label("Last Act's Level", systemImage: "clock.arrow.circlepath")
					.font(.subheadline)
					.foregroundStyle(.secondary)
				Spacer()
				Text("\(summary.lastActLevel)")
					.font(.subheadline.weight(.bold).monospacedDigit())
			}
		}
		.padding(14)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	private func portraitMilestoneTile(_ milestone: AgentMasteryPortraitMilestone) -> some View {
		let unlocked = portraitTierLevel >= milestone.level
		let accent = MasteryTierStyle.color(for: milestone.level)
		return HStack(spacing: 10) {
			ZStack(alignment: .topLeading) {
				AgentImage.icon(summary.agentID)
					.frame(width: 48, height: 48)
					.saturation(unlocked ? 1 : 0.45)
					.opacity(unlocked ? 1 : Double(0.5))
					.background(Color.tertiaryGroupedBackground)
					.clipShape(RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
					.overlay {
						RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
							.strokeBorder(accent.opacity(unlocked ? Double(0.9) : Double(0.35)), lineWidth: 1.5)
					}
				
				Group {
					if unlocked {
						Image(systemName: "checkmark.circle.fill")
							.foregroundStyle(appAccent, .white)
							.font(.system(size: 16))
					} else {
						Image(systemName: "lock.fill")
							.font(.system(size: 9, weight: .bold))
							.foregroundStyle(.white)
							.frame(width: 18, height: 18)
							.background(Color.black.opacity(Double(0.72)), in: Circle())
					}
				}
				.offset(x: -4, y: -4)
			}
			
			VStack(alignment: .leading, spacing: 2) {
				Text("Lv. \(milestone.level)")
					.font(.subheadline.weight(.bold).monospacedDigit())
					.foregroundStyle(unlocked ? .primary : .secondary)
				Text("\(milestone.cumulativeMP.formatted()) MP")
					.font(.caption2.monospacedDigit())
					.foregroundStyle(.secondary)
					.lineLimit(1)
					.minimumScaleFactor(0.8)
			}
			Spacer(minLength: 0)
		}
		.padding(10)
		.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
	}
	
	private var rewardTrackSection: some View {
		VStack(alignment: .leading, spacing: 10) {
			ReconSectionHeader("Reward Track", systemImage: "gift.fill", tint: appAccent) {
				LaurelBadge(level: summary.lifetimeLevel, tint: .primary, fontSize: 13)
			}
			
			ForEach(AgentMasteryCalculator.rewardTrackTiers) { tier in
				let isUnlocked = summary.lifetimeLevel >= tier.level
				VStack(alignment: .leading, spacing: 0) {
					HStack {
						Text("\(tier.level)")
							.font(.caption.weight(.bold).monospacedDigit())
							.frame(width: 24, height: 24)
							.background(isUnlocked ? appAccent : Color.tertiaryGroupedBackground, in: Circle())
							.foregroundStyle(isUnlocked ? .white : .secondary)
						
						Text("Lifetime Level \(tier.level)")
							.font(.subheadline.weight(.bold))
						
						Spacer()
						
						Label(
							isUnlocked ? LocalizedStringKey("Unlocked") : LocalizedStringKey("Locked"),
							systemImage: isUnlocked ? "checkmark.circle.fill" : "lock.fill"
						)
						.font(.caption.weight(.semibold))
						.foregroundStyle(isUnlocked ? Color.valorantPositive : Color.secondary)
					}
					.padding(14)
					
					SettingsRowDivider(leadingInset: 14)
					
					ForEach(Array(tier.items.enumerated()), id: \.element.id) { index, item in
						if index > 0 {
							SettingsRowDivider(leadingInset: 58)
						}
						HStack(spacing: 12) {
							Image(systemName: item.iconName)
								.font(.subheadline)
								.foregroundStyle(isUnlocked ? .primary : .secondary)
								.frame(width: 32, height: 32)
								.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
							
							Text(item.title)
								.font(.subheadline.weight(.medium))
								.foregroundStyle(isUnlocked ? .primary : .secondary)
							
							Spacer()
							
							HStack(spacing: 4) {
								(assets?.currencies[.kingdomCredits]?.displayIcon).view()
									.frame(width: 12, height: 12)
								Text(item.costKC.formatted())
									.font(.caption.monospacedDigit())
									.foregroundStyle(.secondary)
							}
						}
						.padding(.horizontal, 14)
						.padding(.vertical, 9)
					}
				}
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
		}
	}
}

struct AgentMasteryListView: View {
	var summaries: [AgentMasterySummary]
	var actEndDate: Date? = nil
	
	@State private var playedSummaries: [AgentMasterySummary] = []
	@State private var unplayedSummaries: [AgentMasterySummary] = []
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 12) {
				ForEach(playedSummaries) { item in
					NavigationLink {
						AgentMasteryDetailView(summary: item, actEndDate: actEndDate)
					} label: {
						playedCard(for: item)
					}
					.buttonStyle(.reconCardPress)
				}
				
				if !unplayedSummaries.isEmpty {
					ReconSectionHeader("Not Played Yet", systemImage: "person.slash")
						.padding(.top, 8)
					
					LazyVGrid(
						columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
						spacing: 10
					) {
						ForEach(unplayedSummaries) { item in
							NavigationLink {
								AgentMasteryDetailView(summary: item, actEndDate: actEndDate)
							} label: {
								unplayedCard(for: item)
							}
							.buttonStyle(.reconCardPress)
						}
					}
				}
			}
			.padding(.horizontal, 16)
			.padding(.top, 12)
			.padding(.bottom, 24)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Agent Mastery")
		.navigationBarTitleDisplayMode(.inline)
		.task(id: summaries) {
			let source = summaries
			let partitioned = await Task.detached(priority: .userInitiated) {
				let played = source.filter(\.hasMasteryActivity)
				let unplayed = source
					.filter { !$0.hasMasteryActivity }
					.sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
				return (played, unplayed)
			}.value
			guard !Task.isCancelled else { return }
			playedSummaries = partitioned.0
			unplayedSummaries = partitioned.1
		}
	}
	
	private func playedCard(for item: AgentMasterySummary) -> some View {
		let hasCurrentActProgress = item.currentActLevel > 0 || item.currentActMP > 0
		
		return VStack(alignment: .leading, spacing: 12) {
			HStack(alignment: .center, spacing: 12) {
				MasteryAgentIcon(
					agentID: item.agentID,
					actLevel: item.currentActLevel,
					size: 50,
					cornerRadius: AppRadius.nested
				)
				
				VStack(alignment: .leading, spacing: 3) {
					Text(item.displayName)
						.font(.headline)
						.foregroundStyle(.primary)
					Text(hasCurrentActProgress ? String(localized: "Act Level \(item.currentActLevel)") : String(localized: "Not played this Act"))
						.font(.subheadline)
						.foregroundStyle(.secondary)
				}
				
				Spacer(minLength: 8)
				
				HStack(spacing: 8) {
					VStack(alignment: .trailing, spacing: 2) {
						LaurelBadge(level: item.lifetimeLevel, tint: .primary, fontSize: 15)
						Text("Lifetime")
							.font(.caption2)
							.foregroundStyle(.secondary)
					}
					
					Image(systemName: "chevron.right")
						.font(.caption.weight(.bold))
						.foregroundStyle(.tertiary)
				}
			}
			
			MasterySegmentedBar(
				actLevel: item.currentActLevel,
				inLevelProgress: item.levelProgress,
				fillColor: appAccent,
				compact: false
			)
			
			if hasCurrentActProgress {
				let nextLv = item.currentActLevel + 1
				Text("\(item.xpInCurrentLevel.formatted()) / \(item.nextLevelMPNeeded.formatted()) MP to Act Level \(nextLv)")
					.font(.caption.monospacedDigit())
					.foregroundStyle(.secondary)
			} else if item.lastActLevel > 0 {
				Text("Last Act: Act Level \(item.lastActLevel)")
					.font(.caption)
					.foregroundStyle(.secondary)
			}
		}
		.padding(14)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	private func unplayedCard(for item: AgentMasterySummary) -> some View {
		HStack(spacing: 10) {
			MasteryAgentIcon(
				agentID: item.agentID,
				actLevel: 0,
				size: 36,
				cornerRadius: AppRadius.thumb
			)
			
			Text(item.displayName)
				.font(.subheadline.weight(.semibold))
				.foregroundStyle(.primary)
				.lineLimit(1)
			
			Spacer(minLength: 0)
		}
		.padding(10)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
	}
}
