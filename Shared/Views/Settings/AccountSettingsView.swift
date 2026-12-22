import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct AccountSettingsView: View {
	@ObservedObject var accountManager: AccountManager
	
	@Binding var loginTarget: LoginTarget?
	var showSignOutButton: Bool = true
	var showLegalFooter: Bool = true
	@State private var isConfirmingSignOut = false
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			if accountManager.storedAccounts.isEmpty {
				signedOutCard
			} else if let activeID = accountManager.activeAccount?.id ?? accountManager.storedAccounts.first {
				ActiveAccountHeroCard(
					accountID: activeID,
					accountManager: accountManager,
					loginTarget: $loginTarget,
					onRemove: { removeAccount(activeID) }
				)
				.id(activeID)
				
				if accountManager.activeAccount?.session.hasExpired == true {
					sessionExpiredCard
				}
				
				if accountManager.storedAccounts.count > 1 {
					accountSwitcherSection(activeID: activeID)
				}
				
				SettingsFooter("Long-press an account to sign out and remove it.")
			}
			
			if showSignOutButton, !accountManager.storedAccounts.isEmpty {
				signOutAllButton
			}
			
			if showLegalFooter {
				Self.legalBoilerplate
					.padding(.horizontal, 10)
			}
		}
	}
	
	private var signedOutCard: some View {
		VStack(alignment: .leading, spacing: 12) {
			SettingsHeroCard(
				icon: "person.badge.key.fill",
				title: "Sign In with Riot",
				subtitle: "Link your VALORANT account to track career matches, live games, store rotations, and mission progress."
			)
			
			Button {
				loginTarget = .firstAccount
			} label: {
				HStack(spacing: 8) {
					Image(systemName: "arrow.right.circle.fill")
						.font(.subheadline.weight(.bold))
					Text("Sign In", comment: "Account Settings: button")
						.font(.body.weight(.semibold))
				}
				.foregroundStyle(.white)
				.frame(maxWidth: .infinity)
				.padding(.vertical, 13)
				.background(Color.accentColor, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
			}
			.buttonStyle(.reconCardPress)
		}
	}
	
	private var sessionExpiredCard: some View {
		HStack(spacing: 12) {
			Image(systemName: "exclamationmark.triangle.fill")
				.font(.system(size: 16, weight: .bold))
				.foregroundStyle(Color.valorantRed)
				.frame(width: 34, height: 34)
				.background(Color.valorantRed.opacity(Double(0.16)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
			
			Text("Session expired!", comment: "Account Settings: shown when the current account's session has expired")
				.font(.subheadline.weight(.semibold))
				.foregroundStyle(.primary)
			
			Spacer(minLength: 8)
			
			Button {
				loginTarget = .sessionRefresh
			} label: {
				Text("Refresh", comment: "Account Settings: button to refresh expired session")
					.font(.subheadline.weight(.bold))
					.foregroundStyle(.white)
					.padding(.horizontal, 14)
					.padding(.vertical, 7)
					.background(Color.valorantRed, in: Capsule())
			}
			.buttonStyle(.reconCardPress)
		}
		.padding(14)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: .valorantRed)
	}
	
	private func accountSwitcherSection(activeID: User.ID) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			SettingsSectionHeader("Accounts")
			
			ScrollView(.horizontal, showsIndicators: false) {
				HStack(spacing: 10) {
					ForEach(accountManager.storedAccounts, id: \.self) { accountID in
						AccountSwitchPill(
							accountID: accountID,
							isActive: accountID == activeID,
							accountManager: accountManager,
							onRemove: { removeAccount(accountID) }
						)
					}
				}
				.padding(.horizontal, 2)
			}
		}
	}
	
	private var signOutAllButton: some View {
		SettingsCard {
			Button {
				isConfirmingSignOut = true
			} label: {
				HStack {
					SettingsIconLabel(
						icon: "rectangle.portrait.and.arrow.right",
						title: "Sign Out of All Accounts",
						isDestructiveStyle: true
					)
					Spacer()
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 13)
				.contentShape(Rectangle())
			}
			.buttonStyle(.reconCardPress)
			.disabled(accountManager.storedAccounts.isEmpty)
			.confirmationDialog(
				Text("Are You Sure?", comment: "Account Settings: title for alert to confirm signing out of all accounts—not always visible; iOS decides when to show this"),
				isPresented: $isConfirmingSignOut
			) {
				Button(role: .destructive) {
					accountManager.clear()
				} label: {
					Text("Sign Out", comment: "Account Settings: button in alert to confirm signing out of all accounts")
				}
			}
		}
	}
	
	private func removeAccount(_ accountID: User.ID) {
		withAnimation {
			if let index = accountManager.storedAccounts.firstIndex(of: accountID) {
				accountManager.removeAccounts(at: IndexSet(integer: index))
			}
		}
	}
	
	static var legalBoilerplate: some View {
		Text(verbatim: "Recon Bolt is not endorsed by Riot Games and does not reflect the views or opinions of Riot Games or anyone officially involved in producing or managing Riot Games properties. Riot Games and all associated properties are trademarks or registered trademarks of Riot Games, Inc.") // legally best not to translate this ig, couldn't find versions in other languages
			.font(.footnote)
			.foregroundStyle(.secondary)
			.frame(maxWidth: .infinity, alignment: .leading)
	}
	
	var legalBoilerplate: some View {
		Self.legalBoilerplate
	}
	
	init(
		accountManager: AccountManager,
		loginTarget: Binding<LoginTarget?> = .constant(nil),
		showSignOutButton: Bool = true,
		showLegalFooter: Bool = true
	) {
		self.accountManager = accountManager
		self._loginTarget = loginTarget
		self.showSignOutButton = showSignOutButton
		self.showLegalFooter = showLegalFooter
	}
	
	enum LoginTarget: Hashable, Identifiable {
		case firstAccount
		case extraAccount
		case sessionRefresh
		
		var shouldRestoreCredentials: Bool {
			self != .extraAccount
		}
		
		var id: Self { self }
	}
	
	private struct ActiveAccountHeroCard: View {
		var accountID: User.ID
		@ObservedObject var accountManager: AccountManager
		@Binding var loginTarget: LoginTarget?
		var onRemove: () -> Void
		
		@LocalData var identity: Player.Identity?
		@LocalData var summary: CareerSummary?
		
		@Environment(\.assets) private var assets
		@Environment(\.seasons) private var seasons
		@Environment(\.colorScheme) private var colorScheme
		
		init(
			accountID: User.ID,
			accountManager: AccountManager,
			loginTarget: Binding<LoginTarget?>,
			onRemove: @escaping () -> Void
		) {
			self.accountID = accountID
			self.accountManager = accountManager
			self._loginTarget = loginTarget
			self.onRemove = onRemove
			self._identity = .init(id: accountID)
			self._summary = .init(id: accountID)
		}
		
		private var resolvedTierInfo: CompetitiveTier? {
			Self.resolveTierInfo(summary: summary, assets: assets, seasons: seasons)
		}
		
		var body: some View {
			VStack(spacing: 0) {
				Color.tertiaryGroupedBackground
					.frame(height: 100)
					.frame(maxWidth: .infinity)
					.overlay {
						PlayerCardImage.wide(identity?.cardID)
							.scaledToFill()
					}
					.clipped()
					.overlay {
						LinearGradient(
							colors: [.black.opacity(Double(0.22)), .black.opacity(Double(0.82))],
							startPoint: .top,
							endPoint: .bottom
						)
					}
					.overlay(alignment: .bottom) {
						HStack(spacing: 12) {
							PlayerCardImage.small(identity?.cardID)
								.frame(width: 52, height: 52)
								.clipShape(RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
								.overlay {
									RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
										.strokeBorder(.white.opacity(Double(0.32)), lineWidth: 1)
								}
							
							VStack(alignment: .leading, spacing: 4) {
								UserLabel(userID: accountID, shouldAutoUpdate: false, allowTapToCopy: false)
									.font(.headline.weight(.bold))
									.foregroundStyle(.white)
									.lineLimit(1)
								
								HStack(spacing: 6) {
									if let level = identity?.accountLevel, level > 0 {
										Text("Level \(level)")
											.font(.caption2.weight(.bold).monospacedDigit())
											.foregroundStyle(.white.opacity(Double(0.9)))
											.padding(.horizontal, 8)
											.padding(.vertical, 3)
											.background(.black.opacity(Double(0.45)), in: Capsule())
									}
									
									Text("Active")
										.font(.caption2.weight(.bold))
										.foregroundStyle(.white)
										.padding(.horizontal, 8)
										.padding(.vertical, 3)
										.background(Color.accentColor.opacity(Double(0.88)), in: Capsule())
								}
							}
							
							Spacer(minLength: 8)
							
							if let tierInfo = resolvedTierInfo {
								CompetitiveTierImage(tierInfo: tierInfo)
									.frame(width: 42, height: 42)
									.shadow(color: .black.opacity(Double(0.4)), radius: 4, y: 2)
							}
						}
						.padding(12)
					}
				
				HStack(spacing: 10) {
					NavigationLink {
						AccountOverviewView(accountManager: accountManager)
					} label: {
						HStack(spacing: 5) {
							Image(systemName: "person.text.rectangle")
								.font(.caption.weight(.bold))
								.foregroundStyle(Color.accentColor)
							Text("Account Overview")
								.font(.footnote.weight(.semibold))
								.foregroundStyle(.primary)
								.lineLimit(1)
								.minimumScaleFactor(0.8)
						}
						.frame(maxWidth: .infinity)
						.padding(.vertical, 10)
						.padding(.horizontal, 8)
						.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
					}
					.buttonStyle(.reconCardPress)
					
					Button {
						loginTarget = .extraAccount
					} label: {
						HStack(spacing: 5) {
							Image(systemName: "plus")
								.font(.caption.weight(.bold))
								.foregroundStyle(Color.accentColor)
							Text("Add Account", comment: "Account Settings")
								.font(.footnote.weight(.semibold))
								.foregroundStyle(.primary)
								.lineLimit(1)
								.minimumScaleFactor(0.8)
						}
						.frame(maxWidth: .infinity)
						.padding(.vertical, 10)
						.padding(.horizontal, 8)
						.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
					}
					.buttonStyle(.reconCardPress)
				}
				.padding(10)
			}
			.clipShape(RoundedRectangle(cornerRadius: AppRadius.hero, style: .continuous))
			.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme)
			.contextMenu {
				Button(role: .destructive, action: onRemove) {
					Label("Sign Out & Remove", systemImage: "rectangle.portrait.and.arrow.right")
				}
			}
			.withLocalData($identity, id: accountID, shouldAutoUpdate: false)
			.withLocalData($summary, id: accountID, shouldAutoUpdate: false)
			.task(id: accountID) {
				guard let client = accountManager.activeAccount?.client else { return }
				async let userTask: ()? = try? client.fetchUsers(for: [accountID])
				async let identityTask: ()? = try? client.fetchIdentity(for: accountID, forceFetch: false)
				async let summaryTask: ()? = try? client.fetchCareerSummary(for: accountID, forceFetch: false)
				_ = await (userTask, identityTask, summaryTask)
			}
		}
		
		static func resolveTierInfo(
			summary: CareerSummary?,
			assets: AssetCollection?,
			seasons: SeasonCollection.Accessor?
		) -> CompetitiveTier? {
			guard let assets, let seasons else { return nil }
			if let currentAct = seasons.currentAct(),
			   let currentInfo = summary?.competitiveInfo?.inSeason(currentAct.id) {
				return assets.seasons.tierInfo(number: currentInfo.competitiveTier, in: currentAct.id)
			}
			if let latestRanked = assets.seasons.actsInOrder.reversed().first(where: {
				(summary?.competitiveInfo?.inSeason($0.id)?.competitiveTier ?? 0) >= 3
			}),
			   let info = summary?.competitiveInfo?.inSeason(latestRanked.id) {
				return assets.seasons.tierInfo(number: info.competitiveTier, in: latestRanked.id)
			}
			if let currentAct = seasons.currentAct() {
				return assets.seasons.tierInfo(number: 0, in: currentAct.id)
			}
			return nil
		}
	}
	
	private struct AccountSwitchPill: View {
		var accountID: User.ID
		var isActive: Bool
		@ObservedObject var accountManager: AccountManager
		var onRemove: () -> Void
		
		@State private var loadError: Error?
		@LocalData var identity: Player.Identity?
		@LocalData var summary: CareerSummary?
		
		@Environment(\.assets) private var assets
		@Environment(\.seasons) private var seasons
		@Environment(\.colorScheme) private var colorScheme
		
		init(
			accountID: User.ID,
			isActive: Bool,
			accountManager: AccountManager,
			onRemove: @escaping () -> Void
		) {
			self.accountID = accountID
			self.isActive = isActive
			self.accountManager = accountManager
			self.onRemove = onRemove
			self._identity = .init(id: accountID)
			self._summary = .init(id: accountID)
		}
		
		var body: some View {
			Button {
				withAnimation {
					do {
						try accountManager.setActive(accountID)
					} catch {
						AppLogger.auth.error("failed setting active account: \(String(describing: error), privacy: .private)")
						loadError = error
					}
				}
			} label: {
				HStack(spacing: 8) {
					PlayerCardImage.small(identity?.cardID)
						.frame(width: 32, height: 32)
						.clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
					
					VStack(alignment: .leading, spacing: 1) {
						UserLabel(userID: accountID, shouldAutoUpdate: false, allowTapToCopy: false)
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(.primary)
							.lineLimit(1)
						
						if let level = identity?.accountLevel, level > 0 {
							Text("Level \(level)")
								.font(.caption2.monospacedDigit())
								.foregroundStyle(.secondary)
						}
					}
					
					if isActive {
						Image(systemName: "checkmark.circle.fill")
							.font(.caption.weight(.bold))
							.foregroundStyle(Color.accentColor)
					} else if let tierInfo = ActiveAccountHeroCard.resolveTierInfo(summary: summary, assets: assets, seasons: seasons) {
						CompetitiveTierImage(tierInfo: tierInfo)
							.frame(width: 24, height: 24)
					}
				}
				.padding(.horizontal, 10)
				.padding(.vertical, 8)
				.reconSurface(
					radius: AppRadius.card,
					colorScheme: colorScheme,
					accentTint: isActive ? .accentColor : nil
				)
				.overlay {
					if isActive {
						RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
							.strokeBorder(Color.accentColor, lineWidth: 1.5)
					}
				}
			}
			.buttonStyle(.reconCardPress)
			.contextMenu {
				Button(role: .destructive, action: onRemove) {
					Label("Sign Out & Remove", systemImage: "rectangle.portrait.and.arrow.right")
				}
			}
			.alert(Text("Could Not Load Account!"), for: $loadError)
			.withLocalData($identity, id: accountID, shouldAutoUpdate: false)
			.withLocalData($summary, id: accountID, shouldAutoUpdate: false)
			.task(id: accountID) {
				let client: ValorantClient? = isActive
					? accountManager.activeAccount?.client
					: accountManager.makeReadOnlyClient(for: accountID)
				guard let client else { return }
				async let userTask: ()? = try? client.fetchUsers(for: [accountID])
				async let identityTask: ()? = try? client.fetchIdentity(for: accountID, forceFetch: false)
				async let summaryTask: ()? = try? client.fetchCareerSummary(for: accountID, forceFetch: false)
				_ = await (userTask, identityTask, summaryTask)
			}
		}
	}
}

struct ProExclusiveBadge: View {
	var body: some View {
		Text("Pro", comment: "Badge applied to buttons that are exclusive to Pro, e.g. in the account settings")
			.font(.caption.weight(.bold).smallCaps())
			.foregroundStyle(.white)
			.padding(.horizontal, 6)
			.padding(.vertical, 2)
			.background(Color.accentColor, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
	}
}

#if DEBUG
struct AccountSettingsView_Previews: PreviewProvider {
	static var previews: some View {
		ScrollView {
			AccountSettingsView(accountManager: .mocked)
				.padding(16)
		}
		.background(Color.groupedBackground)
		.withToolbar()
		
		ScrollView {
			AccountSettingsView(accountManager: .mockEmpty)
				.padding(16)
		}
		.background(Color.groupedBackground)
		.withToolbar()
	}
}
#endif
