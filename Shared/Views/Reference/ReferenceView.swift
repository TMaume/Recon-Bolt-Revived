import SwiftUI
import ValorantAPI

struct ReferenceView: View {
	@EnvironmentObject private var accountManager: AccountManager
	@EnvironmentObject private var wishlistManager: WishlistManager
	@Environment(\.colorScheme) private var colorScheme
	
	private let quickColumns = [
		GridItem(.flexible(), spacing: 10),
		GridItem(.flexible(), spacing: 10),
	]
	
	var body: some View {
		AssetsUnwrappingView { assets in
			let userID = accountManager.activeAccount?.id
			let ver = assets.version.riotClientVersion.isEmpty
				? assets.version.version
				: assets.version.riotClientVersion
			
			ScrollView {
				LazyVStack(alignment: .leading, spacing: 20) {
					quickAccessGrid(userID: userID)
					
					hubSection("Social & Account") {
						if let userID {
							NavigationLink {
								BookmarkListView(userID: userID)
							} label: {
								hubRow(icon: "bookmark.fill", tint: .valorantBlue, title: "Bookmarks")
							}
							.buttonStyle(.tactileRow)
							rowDivider
						}
						
						NavigationLink {
							UsernameHistoryView()
						} label: {
							hubRow(icon: "person.text.rectangle", tint: .indigo, title: "Name History")
						}
						.buttonStyle(.tactileRow)
						rowDivider
						
						NavigationLink {
							PurchaseHistoryView()
						} label: {
							hubRow(icon: "creditcard.fill", tint: .valorantPositive, title: "Purchase History")
						}
						.buttonStyle(.tactileRow)
						rowDivider
						
						NavigationLink {
							PlayerSettingsSnapshotsView()
						} label: {
							hubRow(icon: "gearshape.arrow.triangle.2.circlepath", tint: .secondary, title: "Player Settings")
						}
						.buttonStyle(.tactileRow)
					}
					
					hubSection("Progress") {
						if let userID {
							NavigationLink {
								MapRatingsView(userID: userID)
							} label: {
								hubRow(icon: "map.fill", tint: .accentColor, title: "Map Ranks")
							}
							.buttonStyle(.tactileRow)
							rowDivider
							
							NavigationLink {
								HubSessionRecapLoaderView(userID: userID)
							} label: {
								hubRow(icon: "clock.badge.checkmark", tint: .teal, title: "Session Recap")
							}
							.buttonStyle(.tactileRow)
							rowDivider
						}
						
						NavigationLink {
							ProgressTimelinesView()
						} label: {
							hubRow(icon: "chart.xyaxis.line", tint: .valorantBlue, title: "Progress Timelines")
						}
						.buttonStyle(.tactileRow)
					}
					
					hubSection("Shop") {
						NavigationLink {
							ShopHistoryView()
						} label: {
							hubRow(icon: "clock.arrow.circlepath", tint: .orange, title: "Shop History")
						}
						.buttonStyle(.tactileRow)
					}
					
					hubSection("Game Info") {
						NavigationLink {
							MapListView()
						} label: {
							hubRow(icon: "map", tint: .teal, title: "Maps")
						}
						.buttonStyle(.tactileRow)
						rowDivider
						
						NavigationLink {
							AgentListView()
						} label: {
							hubRow(icon: "person", tint: .indigo, title: "Agents")
						}
						.buttonStyle(.tactileRow)
						rowDivider
						
						NavigationLink {
							WeaponListView()
						} label: {
							hubRow(icon: "scope", tint: .accentColor, title: "Weapons")
						}
						.buttonStyle(.tactileRow)
						rowDivider
						
						NavigationLink {
							LineupsView()
						} label: {
							hubRow(icon: "location.north.line", tint: .valorantBlue, title: "Line-Ups")
						}
						.buttonStyle(.tactileRow)
						rowDivider
						
						NavigationLink {
							ContractArchiveView()
						} label: {
							hubRow(icon: "archivebox", tint: .orange, title: "Contracts")
						}
						.buttonStyle(.tactileRow)
					}
					
					Text("VALORANT Assets \(ver)", comment: "Hub")
						.font(.footnote)
						.foregroundStyle(.secondary)
						.frame(maxWidth: .infinity, alignment: .leading)
						.padding(.horizontal, 4)
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
		}
		.navigationTitle("Hub")
	}
	
	@ViewBuilder
	private func quickAccessGrid(userID: User.ID?) -> some View {
		LazyVGrid(columns: quickColumns, spacing: 10) {
			NavigationLink {
				FriendsView()
			} label: {
				quickCard(icon: "person.2.fill", tint: .valorantBlue, title: "Friends") {
					FriendsOnlineCountPill()
				}
			}
			.buttonStyle(.tactileRow)
			
			if let userID {
				NavigationLink {
					HubStatisticsLoaderView(userID: userID)
				} label: {
					quickCard(icon: "chart.bar.fill", tint: .accentColor, title: "Stats")
				}
				.buttonStyle(.tactileRow)
			}
			
			NavigationLink {
				SeasonGoalsView()
			} label: {
				quickCard(icon: "target", tint: .valorantGold, title: "Season Goals")
			}
			.buttonStyle(.tactileRow)
			
			if let userID {
				NavigationLink {
					GroupPerformanceView(userID: userID)
				} label: {
					quickCard(icon: "person.3.fill", tint: .teal, title: "Group Stats")
				}
				.buttonStyle(.tactileRow)
			}
			
			NavigationLink {
				LeaderboardView()
			} label: {
				quickCard(icon: "trophy.fill", tint: .purple, title: "Leaderboard")
			}
			.buttonStyle(.tactileRow)
			
			NavigationLink {
				WishlistView()
			} label: {
				quickCard(icon: "heart.fill", tint: .pink, title: "Wishlist") {
					if !wishlistManager.entries.isEmpty {
						Text("\(wishlistManager.entries.count)")
							.font(.caption.weight(.semibold).monospacedDigit())
							.foregroundStyle(.pink)
							.padding(.horizontal, 7)
							.padding(.vertical, 2)
							.background(Color.pink.opacity(0.14), in: Capsule())
					}
				}
			}
			.buttonStyle(.tactileRow)
		}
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
					.background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
				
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
		.background(
			Color.secondaryGroupedBackground,
			in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
		)
		.cardStroke(AppRadius.card, colorScheme: colorScheme)
	}
	
	private func hubSection<Content: View>(
		_ header: LocalizedStringKey,
		@ViewBuilder content: () -> Content
	) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			Text(header)
				.font(.footnote.weight(.semibold))
				.foregroundStyle(.secondary)
				.textCase(.uppercase)
				.padding(.horizontal, 4)
			
			VStack(spacing: 0) {
				content()
			}
			.background(
				Color.secondaryGroupedBackground,
				in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
			)
			.cardStroke(AppRadius.card, colorScheme: colorScheme)
		}
	}
	
	private var rowDivider: some View {
		Divider()
			.opacity(0.32)
			.padding(.leading, 56)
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
				.background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
			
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
			} else {
				ProgressView("Loading statistics…")
					.frame(maxWidth: .infinity, maxHeight: .infinity)
					.background(Color.groupedBackground.ignoresSafeArea())
					.navigationTitle("Statistics")
					.navigationBarTitleDisplayMode(.inline)
			}
		}
		.withLocalData($user, id: userID, shouldAutoUpdate: true)
		.withLocalData($matchList, id: userID, shouldAutoUpdate: true)
	}
}

private struct HubSessionRecapLoaderView: View {
	let userID: User.ID
	
	@LocalData var matchList: MatchList?
	@State private var detailsByID: [Match.ID: MatchDetails] = [:]
	@State private var hasLoadedDetails = false
	
	init(userID: User.ID) {
		self.userID = userID
		self._matchList = .init(id: userID)
	}
	
	var body: some View {
		Group {
			if let matchList, hasLoadedDetails {
				SessionRecapView(
					userID: userID,
					matches: matchList.matches,
					detailsByID: detailsByID
				)
			} else {
				ProgressView("Loading session recap…")
					.frame(maxWidth: .infinity, maxHeight: .infinity)
					.background(Color.groupedBackground.ignoresSafeArea())
					.navigationTitle("Session Recap")
					.navigationBarTitleDisplayMode(.inline)
			}
		}
		.withLocalData($matchList, id: userID, shouldAutoUpdate: true)
		.task(id: matchList?.matches.count) {
			guard let matchList else { return }
			let cached = await LocalDataProvider.shared.matchDetailsManager.cachedObjects(for: matchList.matches.map(\.id))
			guard !Task.isCancelled else { return }
			detailsByID = Dictionary(cached.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
			hasLoadedDetails = true
		}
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
			.background(Color.valorantPositive.opacity(0.14), in: Capsule())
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
