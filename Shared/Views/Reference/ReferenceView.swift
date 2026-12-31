import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct ReferenceView: View {
	@EnvironmentObject private var accountManager: AccountManager
	@EnvironmentObject private var wishlistManager: WishlistManager
	@EnvironmentObject private var favoritesManager: FavoritesManager
	@Environment(\.colorScheme) private var colorScheme
	@State private var isShowingSeasonGoalsDeepLink = false
	@State private var isShowingTopAgentsDeepLink = false
	@State private var isShowingGroupStatsDeepLink = false
	@State private var isShowingFriendsDeepLink = false
	@State private var cachedOwnedSkinCount: Int?
	@State private var cachedOwnedSkinUserID: User.ID?
	@State private var cachedShowcase: HubShowcaseData?
	
	private struct HubShowcaseData {
		let featuredAgents: [AgentInfo]
		let playableAgentCount: Int
		let featuredMap: MapInfo?
		let mapCount: Int
		let featuredWeapon: WeaponInfo?
		let weaponCount: Int
	}
	
	private let cardPairSpacing: CGFloat = 10
	
	var body: some View {
		AssetsUnwrappingView {
			HubLoadingSkeletonView(hasActiveAccount: accountManager.activeAccount != nil)
		} content: { assets in
			let userID = accountManager.activeAccount?.id
			let ver = assets.version.riotClientVersion.isEmpty
				? assets.version.version
				: assets.version.riotClientVersion
			
			ScrollView {
				VStack(alignment: .leading, spacing: 20) {
					socialHeroGrid
					
					encyclopediaShowcase(in: assets)
					
					analyticsGrid(userID: userID)
					
					storeAndCollectionSection(in: assets, userID: userID)
					
					toolsAndArchivesSection(userID: userID)
					
					Text("VALORANT Assets \(ver)", comment: "Hub")
						.font(.footnote)
						.foregroundStyle(.secondary)
						.frame(maxWidth: .infinity, alignment: .leading)
						.padding(.horizontal, 4)
				}
				.padding(16)
			}
			.task(id: assets.version) {
				let playable = assets.agents.values
					.filter(\.isPlayableCharacter)
					.sorted(on: \.displayName)
				cachedShowcase = HubShowcaseData(
					featuredAgents: showcaseAgents(from: playable),
					playableAgentCount: playable.count,
					featuredMap: showcaseMap(in: assets),
					mapCount: assets.maps.count,
					featuredWeapon: showcaseWeapon(in: assets),
					weaponCount: assets.weapons.count
				)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.background {
				HubDeepLinkDestinations(
					userID: userID,
					isShowingSeasonGoals: $isShowingSeasonGoalsDeepLink,
					isShowingTopAgents: $isShowingTopAgentsDeepLink,
					isShowingGroupStats: $isShowingGroupStatsDeepLink,
					isShowingFriends: $isShowingFriendsDeepLink
				)
			}
		}
		.deepLinkHandler { link in
			guard case .widget(let widgetLink) = link else { return }
			switch widgetLink.destination {
			case .seasonGoal:
				isShowingSeasonGoalsDeepLink = true
			case .topAgents:
				isShowingTopAgentsDeepLink = true
			case .groupStats:
				isShowingGroupStatsDeepLink = true
			case .friends:
				isShowingFriendsDeepLink = true
			default:
				break
			}
		}
		.onChange(of: accountManager.activeAccount?.id) { newID in
			if cachedOwnedSkinUserID != newID {
				cachedOwnedSkinCount = nil
				cachedOwnedSkinUserID = nil
			}
		}
		.navigationTitle("Hub")
	}
	
	// MARK: - Social & Competitive Hero
	
	private var socialHeroGrid: some View {
		HStack(spacing: cardPairSpacing) {
			NavigationLink {
				FriendsView()
			} label: {
				heroActionCard(
					icon: "person.2.fill",
					tint: .blue,
					title: "Friends",
					subtitle: "Social & Party"
				) {
					FriendsOnlineCountPill()
				}
			}
			.buttonStyle(.reconCardPress)
			
			NavigationLink {
				LeaderboardView()
			} label: {
				heroActionCard(
					icon: "trophy.fill",
					tint: .yellow,
					title: "Leaderboard",
					subtitle: "Top Radiant Ranks"
				)
			}
			.buttonStyle(.reconCardPress)
		}
	}
	
	// MARK: - Visual Encyclopedia
	
	private func encyclopediaShowcase(in assets: AssetCollection) -> some View {
		let showcase = cachedShowcase ?? {
			let playable = assets.agents.values
				.filter(\.isPlayableCharacter)
				.sorted(on: \.displayName)
			return HubShowcaseData(
				featuredAgents: showcaseAgents(from: playable),
				playableAgentCount: playable.count,
				featuredMap: showcaseMap(in: assets),
				mapCount: assets.maps.count,
				featuredWeapon: showcaseWeapon(in: assets),
				weaponCount: assets.weapons.count
			)
		}()
		
		return VStack(alignment: .leading, spacing: 10) {
			ReconSectionHeader("Encyclopedia", systemImage: "book.closed.fill")
			
			NavigationLink {
				AgentListView()
			} label: {
				agentsShowcaseBanner(agents: showcase.featuredAgents, totalCount: showcase.playableAgentCount)
			}
			.buttonStyle(.reconCardPress)
			
			HStack(spacing: cardPairSpacing) {
				NavigationLink {
					MapListView()
				} label: {
					mapsVisualCard(map: showcase.featuredMap, totalCount: showcase.mapCount)
				}
				.buttonStyle(.reconCardPress)
				
				NavigationLink {
					WeaponListView()
				} label: {
					weaponsVisualCard(weapon: showcase.featuredWeapon, totalCount: showcase.weaponCount)
				}
				.buttonStyle(.reconCardPress)
			}
		}
	}
	
	// MARK: - Store & Collection
	
	private func storeAndCollectionSection(in assets: AssetCollection, userID: User.ID?) -> some View {
		VStack(alignment: .leading, spacing: 10) {
			ReconSectionHeader("Store & Collection", systemImage: "bag.fill")
			
			NavigationLink {
				CollectionView(userID: userID)
			} label: {
				collectionShowcaseBanner(ownedCount: cachedOwnedSkinUserID == userID ? cachedOwnedSkinCount : nil)
			}
			.buttonStyle(.reconCardPress)
			.task(id: "\(userID?.description ?? "none")|\(favoritesManager.inventory(for: userID) != nil)|\(assets.version)") {
				guard let userID, let inv = favoritesManager.inventory(for: userID) else {
					if cachedOwnedSkinUserID != userID {
						cachedOwnedSkinCount = nil
						cachedOwnedSkinUserID = nil
					}
					return
				}
				if cachedOwnedSkinUserID != userID {
					cachedOwnedSkinCount = nil
					cachedOwnedSkinUserID = nil
				}
				let computedCount = await Task.detached(priority: .utility) {
					var total = 0
					for weapon in assets.weapons.values {
						for skin in weapon.skins where !skin.themeID.isFree {
							if skin.levels.contains(where: { inv.owns($0.id) }) {
								total += 1
							}
						}
					}
					return total
				}.value
				guard !Task.isCancelled, accountManager.activeAccount?.id == userID else { return }
				cachedOwnedSkinCount = computedCount
				cachedOwnedSkinUserID = userID
			}
			
			SettingsCard {
				NavigationLink {
					WishlistView()
				} label: {
					hubRow(icon: "heart.fill", tint: .pink, title: "Wishlist") {
						if !wishlistManager.entries.isEmpty {
							Text("\(wishlistManager.entries.count)")
								.font(.caption.weight(.bold).monospacedDigit())
								.foregroundStyle(.pink)
								.padding(.horizontal, 7)
								.padding(.vertical, 2)
								.background(Color.pink.opacity(Double(0.14)), in: Capsule())
						}
					}
				}
				.buttonStyle(.reconCardPress)
				SettingsRowDivider(leadingInset: 56)
				
				NavigationLink {
					MultiAccountStoreRadarView()
				} label: {
					hubRow(icon: "square.stack.3d.up.fill", tint: .cyan, title: "Store Radar")
				}
				.buttonStyle(.reconCardPress)
				SettingsRowDivider(leadingInset: 56)
				
				NavigationLink {
					ShopHistoryView()
				} label: {
					hubRow(icon: "clock.arrow.circlepath", tint: .orange, title: "Shop History")
				}
				.buttonStyle(.reconCardPress)
				SettingsRowDivider(leadingInset: 56)
				
				NavigationLink {
					PurchaseHistoryView()
				} label: {
					hubRow(icon: "creditcard.fill", tint: .valorantPositive, title: "Purchase History")
				}
				.buttonStyle(.reconCardPress)
			}
		}
	}
	
	private func collectionShowcaseBanner(ownedCount: Int?) -> some View {
		
		return HStack(spacing: 12) {
			Image(systemName: "square.stack.3d.up.fill")
				.font(.system(size: 16, weight: .bold))
				.foregroundStyle(Color.purple)
				.frame(width: 36, height: 36)
				.background(Color.purple.opacity(Double(0.16)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
			
			VStack(alignment: .leading, spacing: 2) {
				Text("Collection")
					.font(.headline.weight(.bold))
					.foregroundStyle(.primary)
				Text("Owned Skins & Value")
					.font(.caption.weight(.medium))
					.foregroundStyle(.secondary)
			}
			
			Spacer()
			
			if let ownedCount {
				Text("\(ownedCount) Skins")
					.font(.caption2.weight(.bold).monospacedDigit())
					.foregroundStyle(Color.purple)
					.padding(.horizontal, 8)
					.padding(.vertical, 4)
					.background(Color.purple.opacity(Double(0.16)), in: Capsule())
			}
			
			Image(systemName: "chevron.right")
				.font(.caption2.weight(.semibold))
				.foregroundStyle(.tertiary)
		}
		.padding(14)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: .purple)
	}
	
	private func agentsShowcaseBanner(agents: [AgentInfo], totalCount: Int) -> some View {
		HStack(alignment: .center, spacing: 12) {
			VStack(alignment: .leading, spacing: 6) {
				HStack(spacing: 8) {
					Image(systemName: "person.2.crop.square.stack.fill")
						.font(.system(size: 13, weight: .bold))
						.foregroundStyle(.indigo)
						.frame(width: 28, height: 28)
						.background(Color.indigo.opacity(Double(0.16)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
					
					Text("Agents")
						.font(.headline.weight(.bold))
						.foregroundStyle(.primary)
				}
				
				Text("Abilities & Roles")
					.font(.caption.weight(.medium))
					.foregroundStyle(.secondary)
				
				Text("\(totalCount) Playable", comment: "Hub: playable agents count")
					.font(.caption2.weight(.bold).monospacedDigit())
					.foregroundStyle(.indigo)
					.padding(.horizontal, 8)
					.padding(.vertical, 3)
					.background(Color.indigo.opacity(Double(0.14)), in: Capsule())
			}
			.padding(.vertical, 14)
			.padding(.leading, 14)
			
			Spacer(minLength: 4)
			
			HStack(spacing: -24) {
				ForEach(agents.indexed(), id: \.element.id) { index, agent in
					AgentImage.fullPortrait(agent.id, bucket: .medium)
						.scaledToFill()
						.frame(width: 68, height: 112)
						.offset(y: 6)
						.zIndex(Double(agents.count - index))
				}
			}
			.padding(.trailing, 4)
		}
		.frame(height: 116)
		.frame(maxWidth: .infinity)
		.clipShape(RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: .indigo)
	}
	
	private func mapsVisualCard(map: MapInfo?, totalCount: Int) -> some View {
		Color.secondaryGroupedBackground
			.frame(height: 118)
			.frame(maxWidth: .infinity)
			.overlay {
				if let map {
					map.splash.view(bucket: .banner)
						.scaledToFill()
				}
			}
			.clipped()
			.overlay {
				LinearGradient(
					colors: [.black.opacity(Double(0.12)), .black.opacity(Double(0.32)), .black.opacity(Double(0.84))],
					startPoint: .top,
					endPoint: .bottom
				)
			}
			.overlay(alignment: .topTrailing) {
				HStack(spacing: 4) {
					Image(systemName: "map.fill")
						.font(.caption2.weight(.bold))
					Image(systemName: "chevron.right")
						.font(.caption2.weight(.semibold))
				}
				.foregroundStyle(.white.opacity(Double(0.88)))
				.padding(.horizontal, 8)
				.padding(.vertical, 5)
				.background(.black.opacity(Double(0.45)), in: Capsule())
				.padding(10)
			}
			.overlay(alignment: .bottomLeading) {
				VStack(alignment: .leading, spacing: 2) {
					Text("Maps")
						.font(.headline.weight(.bold))
						.foregroundStyle(.white)
					Text("\(totalCount) Locations", comment: "Hub: map count")
						.font(.caption.monospacedDigit())
						.foregroundStyle(.white.opacity(Double(0.78)))
				}
				.padding(12)
			}
			.clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
			.cardStroke(AppRadius.card, colorScheme: colorScheme)
	}
	
	private func weaponsVisualCard(weapon: WeaponInfo?, totalCount: Int) -> some View {
		VStack(alignment: .leading, spacing: 6) {
			HStack {
				Image(systemName: "scope")
					.font(.system(size: 12, weight: .bold))
					.foregroundStyle(.tint)
					.frame(width: 24, height: 24)
					.background { RoundedRectangle(cornerRadius: 6, style: .continuous).fill(.tint).opacity(Double(0.14)) }
				
				Spacer()
				
				Image(systemName: "chevron.right")
					.font(.caption2.weight(.semibold))
					.foregroundStyle(.tertiary)
			}
			
			if let weapon {
				weapon.displayIcon.view(bucket: .medium)
					.scaledToFit()
					.frame(maxWidth: .infinity, maxHeight: 42)
			} else {
				Spacer()
			}
			
			VStack(alignment: .leading, spacing: 1) {
				Text("Weapons")
					.font(.subheadline.weight(.bold))
					.foregroundStyle(.primary)
				Text("\(totalCount) Arsenal", comment: "Hub: weapon count")
					.font(.caption2.monospacedDigit())
					.foregroundStyle(.secondary)
			}
		}
		.padding(12)
		.frame(height: 118)
		.frame(maxWidth: .infinity, alignment: .leading)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: .accentColor)
	}
	
	// MARK: - Performance & Career Bento Grid
	
	private func analyticsGrid(userID: User.ID?) -> some View {
		HubAnalyticsSection(
			userID: userID,
			accountCount: accountManager.allKnownAccountIDs.count,
			cardPairSpacing: cardPairSpacing
		)
	}
	
	// MARK: - Tools & Progression
	
	private func toolsAndArchivesSection(userID: User.ID?) -> some View {
		VStack(alignment: .leading, spacing: 20) {
			VStack(alignment: .leading, spacing: 10) {
				ReconSectionHeader("Tools", systemImage: "wrench.and.screwdriver.fill")
				
				SettingsCard {
					if let userID {
						NavigationLink {
							ProfileStudioView(userID: userID)
						} label: {
							hubRow(icon: "person.text.rectangle.fill", tint: .purple, title: "Profile Studio")
						}
						.buttonStyle(.reconCardPress)
						SettingsRowDivider(leadingInset: 56)
					}
					
					NavigationLink {
						CrosshairStudioView()
					} label: {
						hubRow(icon: "scope", tint: .red, title: "Crosshairs")
					}
					.buttonStyle(.reconCardPress)
					SettingsRowDivider(leadingInset: 56)
					
					NavigationLink {
						LineupsView()
					} label: {
						hubRow(icon: "location.north.line", tint: .blue, title: "Line-Ups")
					}
					.buttonStyle(.reconCardPress)
					SettingsRowDivider(leadingInset: 56)
					
					NavigationLink {
						PlayerSettingsSnapshotsView()
					} label: {
						hubRow(icon: "gearshape.arrow.triangle.2.circlepath", tint: .cyan, title: "Player Settings")
					}
					.buttonStyle(.reconCardPress)
					
					if let userID {
						SettingsRowDivider(leadingInset: 56)
						NavigationLink {
							BookmarkListView(userID: userID)
						} label: {
							hubRow(icon: "bookmark.fill", tint: .orange, title: "Bookmarks")
						}
						.buttonStyle(.reconCardPress)
					}
				}
			}
			
			VStack(alignment: .leading, spacing: 10) {
				ReconSectionHeader("Progression & History", systemImage: "clock.arrow.circlepath")
				
				SettingsCard {
					NavigationLink {
						ProgressTimelinesView()
					} label: {
						hubRow(icon: "chart.xyaxis.line", tint: .green, title: "Progress Timelines")
					}
					.buttonStyle(.reconCardPress)
					SettingsRowDivider(leadingInset: 56)
					
					NavigationLink {
						ContractArchiveView()
					} label: {
						hubRow(icon: "archivebox", tint: .yellow, title: "Contracts")
					}
					.buttonStyle(.reconCardPress)
					SettingsRowDivider(leadingInset: 56)
					
					NavigationLink {
						UsernameHistoryView()
					} label: {
						hubRow(icon: "person.text.rectangle", tint: .indigo, title: "Name History")
					}
					.buttonStyle(.reconCardPress)
				}
			}
		}
	}
	
	private func heroActionCard<Badge: View>(
		icon: String,
		tint: Color,
		title: LocalizedStringKey,
		subtitle: LocalizedStringKey,
		@ViewBuilder badge: () -> Badge = { EmptyView() }
	) -> some View {
		VStack(alignment: .leading, spacing: 10) {
			HStack {
				Image(systemName: icon)
					.font(.system(size: 16, weight: .bold))
					.foregroundStyle(tint)
					.frame(width: 34, height: 34)
					.background(tint.opacity(Double(0.16)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
				
				Spacer(minLength: 4)
				
				badge()
			}
			
			VStack(alignment: .leading, spacing: 2) {
				HStack(spacing: 4) {
					Text(title)
						.font(.headline.weight(.bold))
						.foregroundStyle(.primary)
						.lineLimit(1)
					Spacer(minLength: 2)
					Image(systemName: "chevron.right")
						.font(.caption2.weight(.semibold))
						.foregroundStyle(.tertiary)
				}
				
				Text(subtitle)
					.font(.caption)
					.foregroundStyle(.secondary)
					.lineLimit(1)
			}
		}
		.padding(14)
		.frame(maxWidth: .infinity, alignment: .leading)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: tint)
	}
	
	private func quickCard<Badge: View>(
		icon: String,
		tint: Color,
		title: LocalizedStringKey,
		@ViewBuilder badge: () -> Badge = { EmptyView() }
	) -> some View {
		VStack(alignment: .leading, spacing: 10) {
			HStack {
				Image(systemName: icon)
					.font(.system(size: 14, weight: .semibold))
					.foregroundStyle(tint)
					.frame(width: 30, height: 30)
					.background(tint.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
				
				Spacer(minLength: 4)
				
				badge()
			}
			
			HStack(spacing: 4) {
				Text(title)
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.primary)
					.lineLimit(1)
				Spacer(minLength: 2)
				Image(systemName: "chevron.right")
					.font(.caption2.weight(.semibold))
					.foregroundStyle(.tertiary)
			}
		}
		.padding(12)
		.frame(maxWidth: .infinity, alignment: .leading)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: tint)
	}
	
	private func hubRow<Trailing: View>(
		icon: String,
		tint: Color,
		title: LocalizedStringKey,
		@ViewBuilder trailing: () -> Trailing = { EmptyView() }
	) -> some View {
		HStack(spacing: 12) {
			Image(systemName: icon)
				.font(.system(size: 14, weight: .semibold))
				.foregroundStyle(tint)
				.frame(width: 30, height: 30)
				.background(tint.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
			
			Text(title)
				.font(.body.weight(.medium))
				.foregroundStyle(.primary)
			
			Spacer()
			
			trailing()
			
			Image(systemName: "chevron.right")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.tertiary)
		}
		.padding(.horizontal, 14)
		.padding(.vertical, 11)
		.contentShape(Rectangle())
	}
	
	private func showcaseAgents(from playableAgents: [AgentInfo]) -> [AgentInfo] {
		let preferredNames = ["Jett", "Omen", "Reyna"]
		var chosen: [AgentInfo] = preferredNames.compactMap { name in
			playableAgents.first { $0.displayName.localizedCaseInsensitiveCompare(name) == .orderedSame }
		}
		for agent in playableAgents where chosen.count < 3 {
			if !chosen.contains(where: { $0.id == agent.id }) {
				chosen.append(agent)
			}
		}
		return chosen
	}
	
	private func showcaseMap(in assets: AssetCollection) -> MapInfo? {
		assets.maps.values.first { $0.displayName.localizedCaseInsensitiveCompare("Ascent") == .orderedSame }
			?? assets.maps.values.sorted(on: \.displayName).first
	}
	
	private func showcaseWeapon(in assets: AssetCollection) -> WeaponInfo? {
		assets.weapons[.vandal] ?? assets.weapons.values.sorted(on: \.displayName).first
	}
}

private struct HubDeepLinkDestinations: View {
	let userID: User.ID?
	@Binding var isShowingSeasonGoals: Bool
	@Binding var isShowingTopAgents: Bool
	@Binding var isShowingGroupStats: Bool
	@Binding var isShowingFriends: Bool
	
	var body: some View {
		Group {
			TransparentNavigationLink(isActive: $isShowingSeasonGoals) {
				SeasonGoalsView()
			} label: {
				EmptyView()
			}
			
			TransparentNavigationLink(isActive: $isShowingTopAgents) {
				AgentListView()
			} label: {
				EmptyView()
			}
			
			TransparentNavigationLink(isActive: $isShowingGroupStats) {
				if let userID {
					GroupPerformanceView(userID: userID)
				}
			} label: {
				EmptyView()
			}
			
			TransparentNavigationLink(isActive: $isShowingFriends) {
				FriendsView()
			} label: {
				EmptyView()
			}
		}
		.hidden()
	}
}

private struct HubAnalyticsSection: View {
	let userID: User.ID?
	let accountCount: Int
	let cardPairSpacing: CGFloat
	
	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			ReconSectionHeader("Stats & Career", systemImage: "chart.bar.fill")
			
			if let userID {
				VStack(spacing: cardPairSpacing) {
					HubAnalyticsStatsRow(userID: userID, cardPairSpacing: cardPairSpacing)
					HubAnalyticsRecapRow(userID: userID, cardPairSpacing: cardPairSpacing)
					HubAnalyticsGroupRow(userID: userID, accountCount: accountCount, cardPairSpacing: cardPairSpacing)
				}
			}
			
			if userID == nil || accountCount > 0 {
				HubSeasonGoalsRow()
			}
		}
	}
}

private struct HubAnalyticsStatsRow: View {
	let userID: User.ID
	let cardPairSpacing: CGFloat
	
	var body: some View {
		HStack(spacing: cardPairSpacing) {
			NavigationLink {
				HubStatisticsLoaderView(userID: userID)
			} label: {
				HubQuickCardSurface(icon: "chart.bar.fill", tint: .green, title: "Stats")
			}
			.buttonStyle(.reconCardPress)
			
			NavigationLink {
				MapRatingsView(userID: userID)
			} label: {
				HubQuickCardSurface(icon: "map.fill", tint: .blue, title: "Map Ranks")
			}
			.buttonStyle(.reconCardPress)
		}
	}
}

private struct HubAnalyticsRecapRow: View {
	let userID: User.ID
	let cardPairSpacing: CGFloat
	
	var body: some View {
		HStack(spacing: cardPairSpacing) {
			NavigationLink {
				HubSessionRecapLoaderView(userID: userID)
			} label: {
				HubQuickCardSurface(icon: "clock.badge.checkmark", tint: .indigo, title: "Session Recap")
			}
			.buttonStyle(.reconCardPress)
			
			HubActWrappedTile(userID: userID)
		}
	}
}

private struct HubAnalyticsGroupRow: View {
	let userID: User.ID
	let accountCount: Int
	let cardPairSpacing: CGFloat
	
	var body: some View {
		HStack(spacing: cardPairSpacing) {
			NavigationLink {
				GroupPerformanceView(userID: userID)
			} label: {
				HubQuickCardSurface(icon: "person.3.fill", tint: .cyan, title: "Group Stats")
			}
			.buttonStyle(.reconCardPress)
			
			if accountCount > 0 {
				NavigationLink {
					UnifiedCareerView()
				} label: {
					HubAllAccountsCardLabel(accountCount: accountCount)
				}
				.buttonStyle(.reconCardPress)
			} else {
				NavigationLink {
					SeasonGoalsView()
				} label: {
					HubQuickCardSurface(icon: "target", tint: .yellow, title: "Season Goals")
				}
				.buttonStyle(.reconCardPress)
			}
		}
	}
}

private struct HubAllAccountsCardLabel: View {
	let accountCount: Int
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			HStack {
				Image(systemName: "person.2.crop.square.stack.fill")
					.font(.system(size: 14, weight: .semibold))
					.foregroundStyle(Color.orange)
					.frame(width: 30, height: 30)
					.background(Color.orange.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
				
				Spacer(minLength: 4)
				
				if accountCount > 1 {
					Text("\(accountCount)")
						.font(.caption.weight(.bold).monospacedDigit())
						.foregroundStyle(.orange)
						.padding(.horizontal, 7)
						.padding(.vertical, 2)
						.background(Color.orange.opacity(Double(0.14)), in: Capsule())
				}
			}
			
			HStack(spacing: 4) {
				Text("All Accounts")
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.primary)
					.lineLimit(1)
				Spacer(minLength: 2)
				Image(systemName: "chevron.right")
					.font(.caption2.weight(.semibold))
					.foregroundStyle(.tertiary)
			}
		}
		.padding(12)
		.frame(maxWidth: .infinity, alignment: .leading)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: .orange)
	}
}

private struct HubQuickCardSurface: View {
	let icon: String
	let tint: Color
	let title: LocalizedStringKey
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			HStack {
				Image(systemName: icon)
					.font(.system(size: 14, weight: .semibold))
					.foregroundStyle(tint)
					.frame(width: 30, height: 30)
					.background(tint.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
				Spacer(minLength: 4)
			}
			
			HStack(spacing: 4) {
				Text(title)
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.primary)
					.lineLimit(1)
				Spacer(minLength: 2)
				Image(systemName: "chevron.right")
					.font(.caption2.weight(.semibold))
					.foregroundStyle(.tertiary)
			}
		}
		.padding(12)
		.frame(maxWidth: .infinity, alignment: .leading)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: tint)
	}
}

private struct HubSeasonGoalsRow: View {
	var body: some View {
		SettingsCard {
			NavigationLink {
				SeasonGoalsView()
			} label: {
				HStack(spacing: 12) {
					Image(systemName: "target")
						.font(.system(size: 14, weight: .semibold))
						.foregroundStyle(Color.yellow)
						.frame(width: 30, height: 30)
						.background(Color.yellow.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
					
					Text("Season Goals")
						.font(.body.weight(.medium))
						.foregroundStyle(.primary)
					
					Spacer()
					
					Image(systemName: "chevron.right")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.tertiary)
				}
				.padding(.horizontal, 14)
				.padding(.vertical, 11)
				.contentShape(Rectangle())
			}
			.buttonStyle(.reconCardPress)
		}
	}
}

private struct HubActWrappedTile: View {
	let userID: User.ID
	@Environment(\.colorScheme) private var colorScheme
	private let wrappedTint = Color(red: Double(1.0), green: Double(0.27), blue: Double(0.34))

	var body: some View {
		NavigationLink {
			HubActWrappedLoaderView(userID: userID)
		} label: {
			VStack(alignment: .leading, spacing: 10) {
				HStack {
					Image(systemName: "sparkles")
						.font(.system(size: 14, weight: .semibold))
						.foregroundStyle(wrappedTint)
						.frame(width: 30, height: 30)
						.background(wrappedTint.opacity(Double(0.16)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))

					Spacer(minLength: 4)
				}

				HStack(spacing: 4) {
					Text("Act Wrapped")
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.primary)
						.lineLimit(1)
					Spacer(minLength: 2)
					Image(systemName: "chevron.right")
						.font(.caption2.weight(.semibold))
						.foregroundStyle(.tertiary)
				}
			}
			.padding(12)
			.frame(maxWidth: .infinity, alignment: .leading)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: wrappedTint)
		}
		.buttonStyle(.reconCardPress)
	}
}

private struct HubStatisticsLoaderView: View {
	let userID: User.ID
	
	@LocalData var user: User?
	@LocalData var matchList: MatchList?
	
	init(userID: User.ID) {
		self.userID = userID
		self._user = .init(id: userID)
		self._matchList = .init(id: userID)
	}
	
	var body: some View {
		Group {
			if let user, let matchList {
				StatisticsContainer(user: user, matchList: matchList)
					.transition(.opacity)
			} else {
				StatisticsLoaderSkeletonView()
					.navigationTitle("Statistics")
					.navigationBarTitleDisplayMode(.inline)
					.transition(.opacity)
			}
		}
		.skeletonCrossfade(value: user != nil && matchList != nil)
		.withLocalData($user, id: userID, shouldAutoUpdate: true)
		.withLocalData($matchList, id: userID, shouldAutoUpdate: true)
	}
}

private struct StatisticsLoaderSkeletonView: View {
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 20) {
				ForEach(0..<3, id: \.self) { _ in
					VStack(alignment: .leading, spacing: 10) {
						Text("PERFORMANCE")
							.font(.caption.weight(.bold))
							.tracking(0.8)
							.foregroundStyle(.secondary)
						LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
							ForEach(0..<4, id: \.self) { _ in
								VStack(alignment: .leading, spacing: 6) {
									Text("Win Rate")
										.font(.caption)
										.foregroundStyle(.secondary)
									Text("54.2%")
										.font(.title2.weight(.bold).monospacedDigit())
								}
								.frame(maxWidth: .infinity, alignment: .leading)
								.padding(12)
								.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
							}
						}
					}
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.redacted(reason: .placeholder)
		.accessibilityLabel("Loading statistics")
	}
}

struct HubSessionRecapLoaderView: View {
	let userID: User.ID
	
	@LocalData var matchList: MatchList?
	@State private var detailsByID: [Match.ID: MatchDetails] = [:]
	@State private var loadedUserID: User.ID?
	@State private var hasLoadedDetails = false
	
	private var loadKey: String {
		let count = matchList?.matches.count ?? -1
		let firstID = matchList?.matches.first?.id.description ?? "none"
		return "\(userID.description)|\(count)|\(firstID)"
	}
	
	init(userID: User.ID) {
		self.userID = userID
		self._matchList = .init(id: userID)
	}
	
	var body: some View {
		Group {
			if let matchList, hasLoadedDetails, loadedUserID == userID {
				SessionRecapView(
					userID: userID,
					matches: matchList.matches,
					detailsByID: detailsByID
				)
				.transition(.opacity)
			} else {
				ScrollView {
					SessionRecapSkeletonView()
						.padding(16)
				}
				.background(Color.groupedBackground.ignoresSafeArea())
				.navigationTitle("Session Recap")
				.navigationBarTitleDisplayMode(.inline)
				.transition(.opacity)
			}
		}
		.skeletonCrossfade(value: matchList != nil && hasLoadedDetails && loadedUserID == userID)
		.withLocalData($matchList, id: userID, shouldAutoUpdate: true)
		.task(id: loadKey) {
			if loadedUserID != userID {
				detailsByID = [:]
				hasLoadedDetails = false
				loadedUserID = nil
			}
			guard let matchList else { return }
			let cached = await LocalDataProvider.shared.matchDetailsManager.cachedObjects(for: matchList.matches.map(\.id))
			guard !Task.isCancelled else { return }
			detailsByID = Dictionary(cached.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
			loadedUserID = userID
			hasLoadedDetails = true
		}
	}
}

private struct HubLoadingSkeletonView: View {
	let hasActiveAccount: Bool
	@Environment(\.colorScheme) private var colorScheme
	private let cardPairSpacing: CGFloat = 10
	
	var body: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 20) {
				// Social & Competitive Hero
				HStack(spacing: cardPairSpacing) {
					heroCardSkeleton(tint: .blue, title: "Friends", subtitle: "Social & Party")
					heroCardSkeleton(tint: .yellow, title: "Leaderboard", subtitle: "Top Radiant Ranks")
				}
				
				// Visual Encyclopedia
				VStack(alignment: .leading, spacing: 10) {
					ReconSectionHeader("Encyclopedia", systemImage: "book.closed.fill")
					
					HStack(alignment: .center, spacing: 12) {
						VStack(alignment: .leading, spacing: 6) {
							HStack(spacing: 8) {
								RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
									.fill(Color.secondary.opacity(Double(0.16)))
									.frame(width: 28, height: 28)
								Text("Agents")
									.font(.headline.weight(.bold))
							}
							Text("Abilities & Roles")
								.font(.caption.weight(.medium))
								.foregroundStyle(.secondary)
							Text("00 Playable")
								.font(.caption2.weight(.bold))
								.padding(.horizontal, 8)
								.padding(.vertical, 3)
								.background(Color.secondary.opacity(Double(0.12)), in: Capsule())
						}
						.padding(.vertical, 14)
						.padding(.leading, 14)
						
						Spacer(minLength: 4)
						
						HStack(spacing: -20) {
							ForEach(0..<3, id: \.self) { _ in
								RoundedRectangle(cornerRadius: 12, style: .continuous)
									.fill(Color.secondary.opacity(Double(0.12)))
									.frame(width: 58, height: 92)
									.offset(y: 12)
							}
						}
						.padding(.trailing, 8)
					}
					.frame(height: 116)
					.frame(maxWidth: .infinity)
					.clipShape(RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
					
					HStack(spacing: cardPairSpacing) {
						VStack(alignment: .leading, spacing: 6) {
							Spacer()
							Text("Maps")
								.font(.headline.weight(.bold))
							Text("00 Locations")
								.font(.caption)
								.foregroundStyle(.secondary)
						}
						.padding(12)
						.frame(height: 118)
						.frame(maxWidth: .infinity, alignment: .leading)
						.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
						
						VStack(alignment: .leading, spacing: 6) {
							HStack {
								RoundedRectangle(cornerRadius: 6, style: .continuous)
									.fill(Color.secondary.opacity(Double(0.16)))
									.frame(width: 24, height: 24)
								Spacer()
							}
							RoundedRectangle(cornerRadius: 8, style: .continuous)
								.fill(Color.secondary.opacity(Double(0.12)))
								.frame(maxWidth: .infinity, maxHeight: 42)
							Spacer()
							Text("Weapons")
								.font(.subheadline.weight(.bold))
							Text("00 Arsenal")
								.font(.caption2)
								.foregroundStyle(.secondary)
						}
						.padding(12)
						.frame(height: 118)
						.frame(maxWidth: .infinity, alignment: .leading)
						.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
					}
				}
				
				// Stats & Career
				VStack(alignment: .leading, spacing: 10) {
					ReconSectionHeader("Stats & Career", systemImage: "chart.bar.fill")
					
					if hasActiveAccount {
						VStack(spacing: cardPairSpacing) {
							HStack(spacing: cardPairSpacing) {
								quickCardSkeleton(title: "Stats")
								quickCardSkeleton(title: "Map Ranks")
							}
							HStack(spacing: cardPairSpacing) {
								quickCardSkeleton(title: "Session Recap")
								quickCardSkeleton(title: "Act Wrapped")
							}
							HStack(spacing: cardPairSpacing) {
								quickCardSkeleton(title: "Group Stats")
								quickCardSkeleton(title: "All Accounts")
							}
						}
					}
					
					SettingsCard {
						hubRowSkeleton(title: "Season Goals")
					}
				}
				
				// Store & Collection
				VStack(alignment: .leading, spacing: 10) {
					ReconSectionHeader("Store & Collection", systemImage: "bag.fill")
					
					HStack(spacing: 12) {
						RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
							.fill(Color.secondary.opacity(Double(0.16)))
							.frame(width: 36, height: 36)
						VStack(alignment: .leading, spacing: 2) {
							Text("Collection")
								.font(.headline.weight(.bold))
							Text("Owned Skins & Value")
								.font(.caption.weight(.medium))
								.foregroundStyle(.secondary)
						}
						Spacer()
					}
					.padding(14)
					.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
					
					SettingsCard {
						hubRowSkeleton(title: "Wishlist")
						SettingsRowDivider(leadingInset: 56)
						hubRowSkeleton(title: "Store Radar")
						SettingsRowDivider(leadingInset: 56)
						hubRowSkeleton(title: "Shop History")
						SettingsRowDivider(leadingInset: 56)
						hubRowSkeleton(title: "Purchase History")
					}
				}
				
				// Tools
				VStack(alignment: .leading, spacing: 10) {
					ReconSectionHeader("Tools", systemImage: "wrench.and.screwdriver.fill")
					
					SettingsCard {
						if hasActiveAccount {
							hubRowSkeleton(title: "Profile Studio")
							SettingsRowDivider(leadingInset: 56)
						}
						hubRowSkeleton(title: "Crosshairs")
						SettingsRowDivider(leadingInset: 56)
						hubRowSkeleton(title: "Line-Ups")
						SettingsRowDivider(leadingInset: 56)
						hubRowSkeleton(title: "Player Settings")
						if hasActiveAccount {
							SettingsRowDivider(leadingInset: 56)
							hubRowSkeleton(title: "Bookmarks")
						}
					}
				}
				
				// Progression & History
				VStack(alignment: .leading, spacing: 10) {
					ReconSectionHeader("Progression & History", systemImage: "clock.arrow.circlepath")
					
					SettingsCard {
						hubRowSkeleton(title: "Progress Timelines")
						SettingsRowDivider(leadingInset: 56)
						hubRowSkeleton(title: "Contracts")
						SettingsRowDivider(leadingInset: 56)
						hubRowSkeleton(title: "Name History")
					}
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.redacted(reason: .placeholder)
		.accessibilityLabel("Loading Hub")
	}
	
	private func heroCardSkeleton(tint: Color, title: LocalizedStringKey, subtitle: LocalizedStringKey) -> some View {
		VStack(alignment: .leading, spacing: 10) {
			RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
				.fill(tint.opacity(Double(0.14)))
				.frame(width: 34, height: 34)
			
			VStack(alignment: .leading, spacing: 2) {
				Text(title)
					.font(.headline.weight(.bold))
					.lineLimit(1)
				Text(subtitle)
					.font(.caption)
					.foregroundStyle(.secondary)
					.lineLimit(1)
			}
		}
		.padding(14)
		.frame(maxWidth: .infinity, alignment: .leading)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	private func quickCardSkeleton(title: LocalizedStringKey) -> some View {
		VStack(alignment: .leading, spacing: 10) {
			RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
				.fill(Color.secondary.opacity(Double(0.14)))
				.frame(width: 30, height: 30)
			Text(title)
				.font(.subheadline.weight(.semibold))
				.lineLimit(1)
		}
		.padding(12)
		.frame(maxWidth: .infinity, alignment: .leading)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
	}
	
	private func hubRowSkeleton(title: LocalizedStringKey) -> some View {
		HStack(spacing: 12) {
			RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
				.fill(Color.secondary.opacity(Double(0.14)))
				.frame(width: 30, height: 30)
			Text(title)
				.font(.body.weight(.medium))
			Spacer()
		}
		.padding(.horizontal, 14)
		.padding(.vertical, 11)
	}
}

private struct FriendsOnlineCountPill: View {
	@EnvironmentObject private var onlineCount: SocialOnlineCount
	
	var body: some View {
		if onlineCount.count > 0 {
			HStack(spacing: 4) {
				Circle()
					.fill(Color.valorantPositive)
					.frame(width: 6, height: 6)
				Text("\(onlineCount.count)")
					.font(.caption.weight(.semibold).monospacedDigit())
					.foregroundStyle(Color.valorantPositive)
			}
			.padding(.horizontal, 7)
			.padding(.vertical, 2)
			.background(Color.valorantPositive.opacity(Double(0.14)), in: Capsule())
		}
	}
}

#if DEBUG
struct ReferenceView_Previews: PreviewProvider {
	static var previews: some View {
		ReferenceView()
			.environmentObject(AccountManager.mocked)
			.environmentObject(SocialManager())
			.environmentObject(SocialOnlineCount())
			.environmentObject(WishlistManager())
			.withToolbar()
	}
}
#endif
