import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct ProfileStudioAssetCache {
	var playerCards: [PlayerCardInfo] = []
	var cardsByRawID: [String: PlayerCardInfo] = [:]
	var agents: [AgentInfo] = []
	var agentsByRawID: [String: AgentInfo] = [:]
	var weapons: [WeaponInfo] = []
	var weaponsByRawID: [String: WeaponInfo] = [:]
	var skinsByWeaponID: [Weapon.ID: [WeaponSkin]] = [:]
	var skinsByRawID: [String: WeaponSkin] = [:]
	var buddies: [BuddyInfo] = []
	var buddiesByRawID: [String: BuddyInfo] = [:]
	var maps: [MapInfo] = []
	var mapsByRawID: [String: MapInfo] = [:]
	var ranks: [CompetitiveTier] = []
	var ranksByNumber: [Int: CompetitiveTier] = [:]
	
	static func build(assets: AssetCollection?, seasons: SeasonCollection.Accessor?) -> ProfileStudioAssetCache {
		let playerCards = assets?.playerCards.values.sorted { $0.displayName < $1.displayName } ?? []
		let cardsByRawID = Dictionary(uniqueKeysWithValues: playerCards.map { ($0.id.description, $0) })
		let agents = assets?.agents.values.filter(\.isPlayableCharacter).sorted { $0.displayName < $1.displayName } ?? []
		let agentsByRawID = Dictionary(uniqueKeysWithValues: agents.map { ($0.id.description, $0) })
		let allWeapons = assets.map { Array($0.weapons.values) } ?? []
		let orderedWeapons = Weapon.ID.orderInCollection.compactMap { assets?.weapons[$0] }
		let weapons = orderedWeapons.isEmpty ? allWeapons.sorted { $0.displayName < $1.displayName } : orderedWeapons
		let weaponsByRawID = Dictionary(uniqueKeysWithValues: weapons.map { ($0.id.description, $0) })
		var skinsByWeaponID: [Weapon.ID: [WeaponSkin]] = Dictionary(minimumCapacity: weapons.count)
		var skinsByRawID: [String: WeaponSkin] = [:]
		for weapon in weapons {
			let filtered = weapon.skins
				.filter { !$0.displayName.lowercased().contains("random") }
				.sorted { $0.displayName < $1.displayName }
			skinsByWeaponID[weapon.id] = filtered
			for skin in filtered {
				skinsByRawID[skin.id.description] = skin
			}
		}
		let buddies = assets?.buddies.values.sorted { $0.displayName < $1.displayName } ?? []
		let buddiesByRawID = Dictionary(uniqueKeysWithValues: buddies.map { ($0.id.description, $0) })
		let maps = assets?.maps.values.sorted { $0.displayName < $1.displayName } ?? []
		let mapsByRawID = Dictionary(uniqueKeysWithValues: maps.map { ("\($0.id)", $0) })
		let ranks = (seasons?.currentTiers()?.tiers.values.filter { $0.number >= 3 } ?? [])
			.sorted { $0.number < $1.number }
		let ranksByNumber = Dictionary(uniqueKeysWithValues: ranks.map { ($0.number, $0) })
		return ProfileStudioAssetCache(
			playerCards: playerCards,
			cardsByRawID: cardsByRawID,
			agents: agents,
			agentsByRawID: agentsByRawID,
			weapons: weapons,
			weaponsByRawID: weaponsByRawID,
			skinsByWeaponID: skinsByWeaponID,
			skinsByRawID: skinsByRawID,
			buddies: buddies,
			buddiesByRawID: buddiesByRawID,
			maps: maps,
			mapsByRawID: mapsByRawID,
			ranks: ranks,
			ranksByNumber: ranksByNumber
		)
	}
	
	struct SnapshotRequest {
		let design: ProfileStudioDesign
		let data: ProfileCardData
		let selectedCard: PlayerCardInfo?
		let selectedAgent: AgentInfo?
		let selectedBuddy: BuddyInfo?
		let selectedMap: MapInfo?
		let assets: AssetCollection?
	}
	
	static func snapshotTargets(for req: SnapshotRequest) -> [SnapshotImageTarget] {
		var targets: [SnapshotImageTarget] = []
		let design = req.design
		if design.layoutMode == .compact || design.layoutMode == .centered, let small = req.selectedCard?.smallArt {
			targets.append(.init(asset: small, bucket: .icon))
		}
		if design.layoutMode == .banner || design.cardTheme == .blurredBanner, let wide = req.selectedCard?.wideArt {
			targets.append(.init(asset: wide, bucket: .banner))
		}
		if design.layoutMode == .poster || design.cardTheme == .blurredBanner, let large = req.selectedCard?.largeArt {
			targets.append(.init(asset: large, bucket: .full))
		}
		targets.append(contentsOf: cosmeticTargets(for: req))
		if design.showCurrencies {
			let cur = req.assets?.currencies
			if design.showVP, let vp = cur?[.valorantPoints]?.displayIcon { targets.append(.init(asset: vp, bucket: .icon)) }
			if design.showRP, let rp = cur?[.radianitePoints]?.displayIcon { targets.append(.init(asset: rp, bucket: .icon)) }
			if design.showKC, let kc = cur?[.kingdomCredits]?.displayIcon { targets.append(.init(asset: kc, bucket: .icon)) }
		}
		return targets
	}
	
	private static func cosmeticTargets(for req: SnapshotRequest) -> [SnapshotImageTarget] {
		var targets: [SnapshotImageTarget] = []
		let design = req.design
		let data = req.data
		let rankIcons = [
			design.showCurrentRank ? data.currentRankIcon : nil,
			design.showTargetRank ? data.targetRankIcon : nil,
			design.showPeakRank ? data.peakRankIcon : nil,
		].compactMap { $0 }
		targets.append(contentsOf: rankIcons.map { .init(asset: $0, bucket: .icon) })
		if design.showFavoriteAgent {
			if let icon = data.favoriteAgentIcon { targets.append(.init(asset: icon, bucket: .icon)) }
			let needsFull = design.agentStyle == .encyclopedia
				|| design.agentStyle == .brightPortrait
				|| design.agentStyle == .encyclopediaGradient
			if needsFull {
				if let full = req.selectedAgent?.fullPortrait { targets.append(.init(asset: full, bucket: .full)) }
				if let bg = req.selectedAgent?.background { targets.append(.init(asset: bg, bucket: .full)) }
			}
		}
		if design.skinMode != .none, let icon = data.favoriteSkinIcon { targets.append(.init(asset: icon, bucket: .banner)) }
		if design.skinMode == .dual, let icon = data.secondarySkinIcon { targets.append(.init(asset: icon, bucket: .banner)) }
		if let icon = req.selectedBuddy?.displayIcon { targets.append(.init(asset: icon, bucket: .icon)) }
		if let icon = req.selectedMap?.listViewIcon { targets.append(.init(asset: icon, bucket: .banner)) }
		if design.showTopAgents {
			targets.append(contentsOf: data.topRankedAgents.compactMap(\.icon).map { .init(asset: $0, bucket: .icon) })
		}
		return targets
	}
	
	static func activeBlocks(
		design: ProfileStudioDesign,
		hasAgent: Bool,
		hasBuddy: Bool,
		hasCrosshair: Bool,
		hasMap: Bool,
		rankedPerformance: ProfileRankedPerformance?
	) -> [ProfileStudioBlock] {
		let stored = design.blockOrder + ProfileStudioBlock.allCases.filter { !design.blockOrder.contains($0) }
		return stored.filter { block in
			switch block {
			case .badges: return !design.badges.isEmpty
			case .ranks: return design.showCurrentRank || design.showPeakRank || design.showTargetRank
			case .agent: return design.showFavoriteAgent && hasAgent
			case .skins: return design.skinMode != .none
			case .buddy: return hasBuddy
			case .crosshair: return hasCrosshair
			case .map: return hasMap
			case .performance: return design.showPerformance && rankedPerformance != nil
			case .recentForm:
				let hasForm = design.showRecentForm && !(rankedPerformance?.recentWins.isEmpty ?? true)
				let hasAgents = design.showTopAgents && !(rankedPerformance?.topAgents.isEmpty ?? true)
				return hasForm || hasAgents
			case .stats: return design.showActStats || design.showCareerTotals
			case .currencies: return design.showCurrencies && (design.showVP || design.showRP || design.showKC)
			case .collection: return design.collectionMode != .none
			}
		}
	}
}

struct StudioFlowLayout: Layout {
	var spacing: CGFloat = 6
	
	func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
		let maxWidth = proposal.width ?? .infinity
		var posX: CGFloat = 0
		var posY: CGFloat = 0
		var rowHeight: CGFloat = 0
		var usedWidth: CGFloat = 0
		
		for subview in subviews {
			let size = subview.sizeThatFits(.unspecified)
			if posX > 0 && posX + size.width > maxWidth {
				posX = 0
				posY += rowHeight + spacing
				rowHeight = 0
			}
			posX += size.width + spacing
			usedWidth = max(usedWidth, posX - spacing)
			rowHeight = max(rowHeight, size.height)
		}
		return CGSize(width: proposal.width ?? usedWidth, height: posY + rowHeight)
	}
	
	func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
		var posX = bounds.minX
		var posY = bounds.minY
		var rowHeight: CGFloat = 0
		
		for subview in subviews {
			let size = subview.sizeThatFits(.unspecified)
			if posX > bounds.minX && posX + size.width > bounds.maxX {
				posX = bounds.minX
				posY += rowHeight + spacing
				rowHeight = 0
			}
			subview.place(at: CGPoint(x: posX, y: posY), proposal: ProposedViewSize(size))
			posX += size.width + spacing
			rowHeight = max(rowHeight, size.height)
		}
	}
}

struct StudioTileChrome: ViewModifier {
	let style: ProfileStudioTileStyle
	let radius: CGFloat
	
	func body(content: Content) -> some View {
		switch style {
		case .softRounded, .tacticalSharp:
			content
				.background(Color.white.opacity(Double(0.055)), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
				.overlay {
					RoundedRectangle(cornerRadius: radius, style: .continuous)
						.stroke(.white.opacity(Double(0.08)), lineWidth: 1)
				}
		case .outline:
			content
				.overlay {
					RoundedRectangle(cornerRadius: radius, style: .continuous)
						.stroke(.white.opacity(Double(0.18)), lineWidth: 1)
				}
		case .minimalist:
			content
				.background(Color.white.opacity(Double(0.03)), in: RoundedRectangle(cornerRadius: radius, style: .continuous))
		}
	}
}
