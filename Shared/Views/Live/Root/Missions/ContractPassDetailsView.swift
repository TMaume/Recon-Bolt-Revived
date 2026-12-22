import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct ContractPassDetailsView: View {
	var contractInfo: ContractInfo
	var progress: Contract?
	
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		let chapters = contractInfo.content.chapters
		let flatBeforeChapter = chapters.indices.map { idx in
			chapters.prefix(idx).reduce(0) { $0 + $1.levels.count }
		}
		
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 18) {
				if let cost = contractInfo.content.premiumVPCost {
					HStack {
						HStack(spacing: 10) {
							Image(systemName: "star.circle.fill")
								.font(.system(size: 16, weight: .bold))
								.foregroundStyle(Color.accentColor)
								.frame(width: 32, height: 32)
								.background(Color.accentColor.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
							
							Text("Upgrade Cost")
								.font(.body.weight(.semibold))
						}
						Spacer()
						CurrencyLabel(amount: cost, currencyID: .valorantPoints)
							.font(.subheadline.weight(.bold))
					}
					.padding(14)
					.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: .accentColor)
				}
				
				ForEach(chapters.indices, id: \.self) { chapterIndex in
					let chapter = chapters[chapterIndex]
					let startTier = flatBeforeChapter[chapterIndex]
					let freeRewards = chapter.freeRewards ?? []
					
					VStack(alignment: .leading, spacing: 8) {
						ReconSectionHeader(
							chapter.isEpilogue ? LocalizedStringKey("Epilogue") : LocalizedStringKey("Chapter \(chapterIndex + 1)"),
							systemImage: chapter.isEpilogue ? "sparkles" : "flag.fill"
						)
						
						VStack(spacing: 0) {
							ForEach(chapter.levels.indices, id: \.self) { levelOffset in
								if levelOffset > 0 {
									SettingsRowDivider(leadingInset: 72)
								}
								let level = chapter.levels[levelOffset]
								let tierNumber = startTier + levelOffset + 1
								let reached = (progress?.levelReached ?? 0) >= tierNumber
								ContractPassRewardRow(
									tierNumber: tierNumber,
									reward: level.reward,
									xp: level.xp,
									vpCost: level.isPurchasableWithVP ? level.vpCost : nil,
									doughCost: level.isPurchasableWithDough == true ? level.doughCost : nil,
									isUnlocked: reached
								)
								.padding(.horizontal, 14)
								.padding(.vertical, 10)
							}
							
							ForEach(freeRewards.indices, id: \.self) { idx in
								if idx > 0 || !chapter.levels.isEmpty {
									SettingsRowDivider(leadingInset: 72)
								}
								ContractPassRewardRow(
									tierNumber: nil,
									reward: freeRewards[idx],
									xp: nil,
									vpCost: nil,
									doughCost: nil,
									isUnlocked: false,
									badgeText: "FREE"
								)
								.padding(.horizontal, 14)
								.padding(.vertical, 10)
							}
						}
						.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
					}
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle(contractInfo.displayName)
		.navigationBarTitleDisplayMode(.inline)
	}
}

private struct ContractPassRewardRow: View {
	let tierNumber: Int?
	let reward: ContractInfo.Reward
	let xp: Int?
	let vpCost: Int?
	let doughCost: Int?
	let isUnlocked: Bool
	var badgeText: LocalizedStringKey? = nil
	
	@Environment(\.assets) private var assets
	
	var body: some View {
		HStack(spacing: 12) {
			rewardIcon(for: reward)
				.frame(width: 44, height: 44)
				.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
				.clipShape(RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
			
			VStack(alignment: .leading, spacing: 3) {
				HStack(spacing: 6) {
					if let tierNumber {
						Text("Tier \(tierNumber)")
							.font(.caption.bold().monospacedDigit())
							.foregroundStyle(isUnlocked ? Color.valorantPositive : Color.accentColor)
					}
					if let badgeText {
						Text(badgeText)
							.font(.caption2.bold())
							.padding(.horizontal, 6)
							.padding(.vertical, 2)
							.background(Color.valorantPositive.opacity(Double(0.2)), in: Capsule())
							.foregroundStyle(Color.valorantPositive)
					}
					if reward.isHighlighted {
						Image(systemName: "sparkle")
							.font(.caption2)
							.foregroundStyle(Color.valorantGold)
					}
				}
				
				Text(rewardTitle(for: reward))
					.font(.subheadline.weight(.medium))
				
				if let xp, xp > 0 {
					Text("\(xp.formatted()) XP")
						.font(.caption2.monospacedDigit())
						.foregroundStyle(.secondary)
				}
			}
			
			Spacer()
			
			if isUnlocked {
				Image(systemName: "checkmark.circle.fill")
					.foregroundStyle(Color.valorantPositive)
			} else if let doughCost, doughCost > 0 {
				CurrencyLabel(amount: doughCost, currencyID: .kingdomCredits)
			} else if let vpCost, vpCost > 0 {
				CurrencyLabel(amount: vpCost, currencyID: .valorantPoints)
			}
		}
		.padding(.vertical, 2)
	}
	
	@ViewBuilder
	private func rewardIcon(for reward: ContractInfo.Reward) -> some View {
		switch reward.type {
		case .skin:
			if let id = Weapon.Skin.Level.ID(reward.id), let resolved = assets?.resolveSkin(id) {
				resolved.displayIcon?.view(bucket: .icon)
			} else {
				fallbackIcon("paintpalette")
			}
		case .spray:
			if let id = Spray.ID(reward.id) {
				(assets?.sprays[id]?.bestIcon).view(bucket: .icon)
			} else {
				fallbackIcon("sparkles")
			}
		case .flex:
			if let id = Totem.ID(reward.id) {
				(assets?.flex[id]?.displayIcon).view(bucket: .icon)
			} else {
				fallbackIcon("hand.raised.fingers.spread")
			}
		case .playerCard:
			if let id = PlayerCard.ID(reward.id) {
				(assets?.playerCards[id]?.smallArt).view(bucket: .icon)
					.clipShape(RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
			} else {
				fallbackIcon("person.crop.rectangle")
			}
		case .gunBuddy:
			if let id = Weapon.Buddy.Level.ID(reward.id) {
				(assets?.resolveBuddy(id)?.displayIcon).view(bucket: .icon)
			} else {
				fallbackIcon("tag")
			}
		case .currency:
			if let id = Currency.ID(reward.id) {
				(assets?.currencies[id]?.displayIcon).view(renderingMode: .template, bucket: .icon)
					.foregroundStyle(.primary)
					.frame(width: 28, height: 28)
			} else {
				fallbackIcon("dollarsign.circle")
			}
		case .agent:
			if let id = Agent.ID(reward.id) {
				AgentImage.icon(id)
					.clipShape(RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
			} else {
				fallbackIcon("person.fill")
			}
		case .title:
			Image.bundledAsset("Player Title", renderingMode: .template)
				.resizable()
				.scaledToFit()
				.foregroundStyle(.secondary)
				.padding(6)
		default:
			fallbackIcon("gift")
		}
	}
	
	private func fallbackIcon(_ systemName: String) -> some View {
		Image(systemName: systemName)
			.foregroundStyle(.secondary)
	}
	
	private func rewardTitle(for reward: ContractInfo.Reward) -> String {
		switch reward.type {
		case .skin:
			if let id = Weapon.Skin.Level.ID(reward.id), let resolved = assets?.resolveSkin(id) {
				return resolved.skin.displayName
			}
			return String(localized: "Weapon Skin")
		case .spray:
			if let id = Spray.ID(reward.id), let spray = assets?.sprays[id] {
				return spray.displayName
			}
			return String(localized: "Spray")
		case .flex:
			if let id = Totem.ID(reward.id), let flex = assets?.flex[id] {
				return flex.displayName
			}
			return String(localized: "Flex")
		case .playerCard:
			if let id = PlayerCard.ID(reward.id), let card = assets?.playerCards[id] {
				return card.displayName
			}
			return String(localized: "Player Card")
		case .gunBuddy:
			if let id = Weapon.Buddy.Level.ID(reward.id), let buddy = assets?.resolveBuddy(id) {
				return buddy.displayName
			}
			return String(localized: "Gun Buddy")
		case .currency:
			let name = Currency.ID(reward.id).flatMap { assets?.currencies[$0]?.displayNamePlural } ?? String(localized: "Currency")
			return reward.amount > 1 ? String(localized: "\(reward.amount) \(name)") : name
		case .agent:
			if let id = Agent.ID(reward.id), let agent = assets?.agents[id] {
				return agent.displayName
			}
			return String(localized: "Agent")
		case .title:
			if let id = PlayerTitle.ID(reward.id), let title = assets?.playerTitles[id] {
				return title.titleText ?? title.displayName ?? String(localized: "Player Title")
			}
			return String(localized: "Player Title")
		default:
			return reward.type.rawValue
		}
	}
}
