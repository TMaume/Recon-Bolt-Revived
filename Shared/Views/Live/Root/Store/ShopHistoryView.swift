import SwiftUI
import ValorantAPI

struct ShopHistoryView: View {
	@EnvironmentObject private var shopHistoryStore: ShopHistoryStore
	@EnvironmentObject private var accountManager: AccountManager
	@EnvironmentObject private var wishlistManager: WishlistManager
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var search = ""
	@State private var showAllFrequencies = false
	@State private var cachedScopeKey: ScopeKey?
	@State private var cachedHistory: [ShopHistoryDay] = []
	@State private var cachedAllFrequencies: [SkinFrequencyStat] = []
	@State private var cachedFiltered: [ShopHistoryDay] = []
	@State private var cachedFilteredFrequencies: [SkinFrequencyStat] = []
	
	private struct ScopeKey: Equatable {
		var days: [ShopHistoryDay]
		var accountID: User.ID?
		var assetVersion: AssetVersion?
	}
	
	private struct FilterKey: Equatable {
		var days: [ShopHistoryDay]
		var accountID: User.ID?
		var search: String
		var assetVersion: AssetVersion?
	}
	
	private var gridColumns: [GridItem] {
		[
			GridItem(.flexible(), spacing: 10),
			GridItem(.flexible(), spacing: 10),
		]
	}
	
	var body: some View {
		ScrollView {
			LazyVStack(spacing: 16) {
				if cachedHistory.isEmpty {
					emptyStateCard
				} else {
					summaryCard(history: cachedHistory)
					
					if search.isEmpty, let latest = cachedHistory.first {
						currentShopCard(day: latest)
					}
					
					if !cachedFilteredFrequencies.isEmpty {
						frequencyCard(frequencies: cachedFilteredFrequencies)
					}
					
					let olderDays = search.isEmpty ? Array(cachedFiltered.dropFirst()) : cachedFiltered
					if !olderDays.isEmpty {
						pastRotationsSection(days: olderDays)
					}
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.searchable(text: $search, prompt: Text("Search past offers"))
		.navigationTitle("Shop History")
		.navigationBarTitleDisplayMode(.inline)
		.task(id: FilterKey(
			days: shopHistoryStore.days,
			accountID: accountManager.activeAccount?.id,
			search: search,
			assetVersion: assets?.version
		)) {
			recomputeFiltered()
		}
	}
	
	private func recomputeFiltered() {
		let accountID = accountManager.activeAccount?.id
		let scopeKey = ScopeKey(
			days: shopHistoryStore.days,
			accountID: accountID,
			assetVersion: assets?.version
		)
		if cachedScopeKey != scopeKey {
			cachedScopeKey = scopeKey
			cachedHistory = shopHistoryStore.days(for: accountID)
			cachedAllFrequencies = shopHistoryStore.skinFrequencies(for: accountID, assets: assets)
		}
		
		guard !search.isEmpty else {
			cachedFiltered = cachedHistory
			cachedFilteredFrequencies = cachedAllFrequencies
			return
		}
		
		cachedFiltered = cachedHistory.filter { day in
			day.offerSkinLevelIDs.contains { level in
				guard let resolved = assets?.resolveSkin(level) else { return false }
				return resolved.skin.displayName.localizedCaseInsensitiveContains(search)
					|| resolved.weapon.displayName.localizedCaseInsensitiveContains(search)
			}
		}
		cachedFilteredFrequencies = cachedAllFrequencies.filter { stat in
			stat.skin.displayName.localizedCaseInsensitiveContains(search)
				|| stat.weapon.displayName.localizedCaseInsensitiveContains(search)
		}
	}
	
	private var emptyStateCard: some View {
		VStack(spacing: 10) {
			Image(systemName: "clock.arrow.circlepath")
				.font(.system(size: 36, weight: .light))
				.foregroundStyle(Color.accentColor)
			Text("No Shop History Yet")
				.font(.headline)
			Text("Each time you check your Daily Store in Recon Bolt, today's 4 offers are archived here automatically.")
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.multilineTextAlignment(.center)
		}
		.frame(maxWidth: .infinity)
		.padding(24)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: .accentColor)
	}
	
	private func summaryCard(history: [ShopHistoryDay]) -> some View {
		let nightMarketCount = history.count { !($0.nightMarketLevelIDs ?? []).isEmpty }
		let firstDate = history.last?.date
		
		return HStack(spacing: 14) {
			Image(systemName: "clock.arrow.circlepath")
				.font(.system(size: 18, weight: .bold))
				.foregroundStyle(Color.accentColor)
				.frame(width: 42, height: 42)
				.background(Color.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
			
			VStack(alignment: .leading, spacing: 3) {
				Text("\(history.count) shop\(history.count == 1 ? "" : "s") recorded")
					.font(.title3.weight(.bold).monospacedDigit())
					.foregroundStyle(.primary)
				
				if let firstDate {
					let sinceText = "Since \(firstDate.formatted(.dateTime.day().month(.wide))) · \(history.count) daily"
					Text(nightMarketCount > 0 ? "\(sinceText) · \(nightMarketCount) night market" : sinceText)
						.font(.caption)
						.foregroundStyle(.secondary)
				}
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(16)
		.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme, accentTint: .accentColor)
	}
	
	private func currentShopCard(day: ShopHistoryDay) -> some View {
		VStack(alignment: .leading, spacing: 10) {
			ReconSectionHeader("Current Shop", systemImage: "sparkles") {
				if let remaining = day.dailyRemainingDuration {
					let expiry = day.date.addingTimeInterval(remaining)
					let secondsLeft = expiry.timeIntervalSinceNow
					if secondsLeft > 0 {
						if secondsLeft < 3600 {
							let minsLeft = max(1, Int(ceil(secondsLeft / Double(60))))
							Label("Ends in \(minsLeft) min", systemImage: "clock")
								.font(.caption2.weight(.semibold).monospacedDigit())
								.foregroundStyle(.secondary)
						} else {
							let hoursLeft = max(1, Int(ceil(secondsLeft / Double(3600))))
							Label("Ends in \(hoursLeft) hr\(hoursLeft == 1 ? "" : "s")", systemImage: "clock")
								.font(.caption2.weight(.semibold).monospacedDigit())
								.foregroundStyle(.secondary)
						}
					} else {
						Text(day.rotationDisplayDate.formatted(date: .abbreviated, time: .omitted))
							.font(.caption2)
							.foregroundStyle(.secondary)
					}
				}
			}
			
			LazyVGrid(columns: gridColumns, spacing: 10) {
				ForEach(day.offerSkinLevelIDs, id: \.self) { levelID in
					if let resolved = assets?.resolveSkin(levelID) {
						shopTile(resolved: resolved)
					}
				}
			}
			.padding(12)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
	
	private func shopTile(resolved: ResolvedLevel) -> some View {
		let tier = resolved.skin.contentTierID.flatMap { assets?.contentTiers[$0] }
		let tierColor = tier?.color?.opaque() ?? .accentColor
		let isWishlisted = wishlistManager.contains(resolved.skin.id)
		let image = resolved.skin.chromas.first?.fullRender ?? resolved.displayIcon
		
		return NavigationLink {
			SkinDetailsView(skin: resolved.skin)
		} label: {
			VStack(alignment: .leading, spacing: 8) {
				HStack {
					tier?.displayIcon.view(bucket: .icon)
						.frame(width: 16, height: 16)
					Spacer()
					if isWishlisted {
						Image(systemName: "heart.fill")
							.font(.caption.bold())
							.foregroundColor(tierColor, adjustedFor: colorScheme)
					}
				}
				
				image?.view(bucket: .icon)
					.frame(height: 52)
					.frame(maxWidth: .infinity)
				
				Text(resolved.skin.displayName)
					.font(.caption.weight(.semibold))
					.foregroundColor(tierColor, adjustedFor: colorScheme)
					.lineLimit(2)
					.multilineTextAlignment(.leading)
			}
			.padding(12)
			.frame(maxWidth: .infinity, minHeight: 130, alignment: .topLeading)
			.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme, accentTint: tierColor)
			.overlay {
				RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous)
					.strokeBorder(tierColor.opacity(colorScheme == .dark ? 0.34 : 0.26), lineWidth: 0.75)
			}
		}
		.buttonStyle(.reconCardPress)
	}
	
	private func frequencyCard(frequencies: [SkinFrequencyStat]) -> some View {
		let displayed = showAllFrequencies ? frequencies : Array(frequencies.prefix(6))
		
		return VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("Most Seen Skins", systemImage: "chart.bar.fill")
			
			VStack(spacing: 0) {
				ForEach(Array(displayed.enumerated()), id: \.element.id) { index, stat in
					NavigationLink {
						SkinDetailsView(skin: stat.skin)
					} label: {
						HStack(spacing: 12) {
							(stat.skin.chromas.first?.fullRender ?? stat.skin.displayIcon ?? stat.skin.levels.first?.displayIcon)?
								.view(bucket: .icon)
								.frame(width: 54, height: 28)
							
							VStack(alignment: .leading, spacing: 2) {
								HStack(spacing: 5) {
									if wishlistManager.contains(stat.skin.id) {
										Image(systemName: "heart.fill")
											.font(.caption2)
											.foregroundStyle(Color.valorantGold)
									}
									Text(stat.skin.displayName)
										.font(.subheadline.weight(.medium))
										.foregroundStyle(.primary)
										.lineLimit(1)
								}
								
								if let avgDays = stat.averageIntervalDays {
									Text("Usually every \(avgDays) day\(avgDays == 1 ? "" : "s")")
										.font(.caption)
										.foregroundStyle(.secondary)
								} else {
									Text(stat.weapon.displayName)
										.font(.caption)
										.foregroundStyle(.secondary)
								}
							}
							
							Spacer(minLength: 8)
							
							VStack(alignment: .trailing, spacing: 2) {
								Text("\(stat.count)×")
									.font(.subheadline.weight(.semibold).monospacedDigit())
									.foregroundStyle(.primary)
								
								Text(relativeDayLabel(for: stat.lastSeenDate))
									.font(.caption2)
									.foregroundStyle(.secondary)
							}
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 12)
						.contentShape(Rectangle())
					}
					.buttonStyle(.reconCardPress)
					
					if index < displayed.count - 1 {
						Divider()
							.opacity(0.25)
							.padding(.leading, 82)
					}
				}
				
				if frequencies.count > 6 {
					Divider()
						.opacity(0.25)
					Button {
						withAnimation(.easeInOut(duration: Double(0.2))) {
							showAllFrequencies.toggle()
						}
					} label: {
						Text(showAllFrequencies ? "Show Fewer" : "Show All \(frequencies.count) Seen Skins")
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(.tint)
							.frame(maxWidth: .infinity)
							.padding(.vertical, 12)
							.contentShape(Rectangle())
					}
					.buttonStyle(.reconCardPress)
				}
			}
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
	
	private func pastRotationsSection(days: [ShopHistoryDay]) -> some View {
		LazyVStack(alignment: .leading, spacing: 10) {
			ReconSectionHeader("Past Rotations", systemImage: "calendar")
			
			ForEach(days) { day in
				VStack(alignment: .leading, spacing: 10) {
					HStack {
						Text(day.rotationDisplayDate.formatted(date: .complete, time: .omitted))
							.font(.subheadline.weight(.semibold))
						Spacer()
						if let nm = day.nightMarketLevelIDs, !nm.isEmpty {
							Text("Night Market")
								.font(.caption2.weight(.bold))
								.foregroundStyle(Color.accentColor)
								.padding(.horizontal, 8)
								.padding(.vertical, 3)
								.background(Color.accentColor.opacity(0.15), in: Capsule())
						}
					}
					
					LazyVGrid(columns: gridColumns, spacing: 10) {
						ForEach(day.offerSkinLevelIDs, id: \.self) { levelID in
							if let resolved = assets?.resolveSkin(levelID) {
								shopTile(resolved: resolved)
							}
						}
					}
				}
				.padding(14)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
		}
	}
	
	private func relativeDayLabel(for date: Date) -> String {
		let cal = Calendar.current
		if cal.isDateInToday(date) { return "Today" }
		if cal.isDateInYesterday(date) { return "Yesterday" }
		let days = max(2, cal.dateComponents([.day], from: cal.startOfDay(for: date), to: cal.startOfDay(for: Date())).day ?? 2)
		return "\(days) days ago"
	}
}
