import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct MatchPerformanceTabView: View {
	let data: MatchViewData
	let analytics: MatchAnalytics
	let focusedPlayer: Player
	var resolvedUsers: [Player.ID: User] = [:]
	
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	@State private var expandedMatchups: Set<Player.ID> = []
	@State private var expandedSites: Set<String> = []
	
	var body: some View {
		let stats = analytics.byPlayer[focusedPlayer.id]
		
		VStack(alignment: .leading, spacing: 14) {
			if data.isDeathmatch, let dm = analytics.deathmatch, let dmSummary = dm.summary(for: focusedPlayer.id) {
				dmMinuteChartCard(dm: dm, dmSummary: dmSummary)
				
				dmPaceAndRangeCard(dm: dm, dmSummary: dmSummary)
				
				opponentMatchupsSection
				
				dmWeaponsUsedSection(dmSummary: dmSummary)
			} else if data.isTeamDeathmatch, let tdm = analytics.tdm, let tdmSummary = tdm.summary(for: focusedPlayer.id) {
				tdmMinuteChartCard(tdm: tdm, tdmSummary: tdmSummary)
				
				tdmStagesCard(tdmSummary: tdmSummary)
				
				if let stats {
					hitDistributionSection(stats: stats)
				}
				
				opponentMatchupsSection
				
				weaponsUsedSection(stats: stats)
			} else {
				RoundByRoundSection(
					data: data,
					analytics: analytics,
					focusedPlayer: focusedPlayer,
					entries: stats?.roundEntries ?? [],
					resolvedUsers: resolvedUsers
				)
				
				if data.isGauntlet, let build = analytics.gauntlet?.build(for: focusedPlayer.id) {
					gauntletBuildCastsSection(build: build)
				}
				
				if data.isGauntlet, let stats {
					hitDistributionSection(stats: stats)
				}
				
				opponentMatchupsSection
				
				sitePreferenceSection
				
				weaponsUsedSection(stats: stats)
			}
		}
	}
	
	private func roundDetailMetric(_ title: LocalizedStringKey, _ value: String) -> some View {
		VStack(alignment: .leading, spacing: 1) {
			Text(title)
				.scaledFont(size: 10, weight: .medium, relativeTo: .caption2, maxSize: 14)
				.foregroundStyle(.secondary)
			Text(value)
				.font(.caption.weight(.bold).monospacedDigit())
		}
	}
	
	@ViewBuilder
	private var opponentMatchupsSection: some View {
		let rows = analytics.opponentMatchups(for: focusedPlayer.id)
		if !rows.isEmpty {
			VStack(alignment: .leading, spacing: 8) {
				Text("OPPONENT MATCHUPS")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
					.padding(.horizontal, 4)
				
				VStack(spacing: 0) {
					ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
						let isExpanded = expandedMatchups.contains(row.id)
						VStack(spacing: 0) {
							Button {
								withAnimation(.easeInOut(duration: Double(0.2))) {
									if isExpanded {
										expandedMatchups.remove(row.id)
									} else {
										expandedMatchups.insert(row.id)
									}
								}
							} label: {
								HStack(spacing: 10) {
									Group {
										if let agentID = row.opponent.agentID {
											AgentImage.icon(
												agentID,
												teamID: row.opponent.teamID,
												isOVariant: data.isGauntletOVariant(for: row.opponent)
											)
										} else {
											Image(systemName: "person.fill")
												.foregroundStyle(.secondary)
										}
									}
									.frame(width: 28, height: 28)
									.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
									.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
									
									Text(AppSettings.isStreamerModeEnabled
										? row.opponent.streamerDisplayName(in: data, assets: assets)
										: row.opponent.resolvedDisplayName(using: resolvedUsers))
										.font(.subheadline.weight(.semibold))
										.foregroundStyle(.primary)
										.lineLimit(1)
									
									Spacer()
									
									HStack(spacing: 4) {
										Text("\(row.myKills)")
											.foregroundStyle(
												row.myKills > row.theirKills
												? Color.valorantBlue
												: (row.myKills < row.theirKills ? Color.valorantRed : .primary)
											)
										Text(":")
											.foregroundStyle(.secondary)
										Text("\(row.theirKills)")
											.foregroundStyle(.primary)
									}
									.font(.subheadline.weight(.bold).monospacedDigit())
									
									Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
										.font(.caption2.weight(.semibold))
										.foregroundStyle(.secondary)
								}
								.padding(.vertical, 12)
								.contentShape(Rectangle())
							}
							.buttonStyle(.plain)
							
							if isExpanded {
								HStack(spacing: 16) {
									if data.isDeathmatch {
										let decided = row.myKills + row.theirKills
										let wr = decided > 0 ? "\(Int((Double(row.myKills) * Double(100) / Double(decided)).rounded()))%" : "—"
										let ranges = row.events.compactMap(\.rangeMeters)
										let avgRangeStr = ranges.isEmpty
											? "—"
											: String(format: "%.1fm", ranges.reduce(Double(0), +) / Double(ranges.count))
										roundDetailMetric("Kills", "\(row.myKills)")
										roundDetailMetric("Deaths", "\(row.theirKills)")
										roundDetailMetric("Duel WR", wr)
										roundDetailMetric("Avg Range", avgRangeStr)
									} else {
										roundDetailMetric("Dmg Dealt", "\(row.damageDealt)")
										roundDetailMetric("Dmg Taken", "\(row.damageTaken)")
										roundDetailMetric("HS Dealt", "\(row.headshotsDealt)")
										if data.isTeamDeathmatch {
											let decided = row.myKills + row.theirKills
											let wr = decided > 0 ? "\(Int((Double(row.myKills) * Double(100) / Double(decided)).rounded()))%" : "—"
											roundDetailMetric("Duel WR", wr)
										} else {
											roundDetailMetric("FK / FD", "\(row.firstBloodsWon) / \(row.firstBloodsLost)")
										}
									}
									Spacer()
								}
								.padding(.bottom, 12)
							}
						}
						.padding(.horizontal, 14)
						
						if index < rows.count - 1 {
							Divider()
								.opacity(Double(0.25))
								.padding(.leading, 14)
						}
					}
				}
				.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
			}
		}
	}
	
	@ViewBuilder
	private var sitePreferenceSection: some View {
		let sites = analytics.sitePreferences(for: focusedPlayer.teamID, focusedPlayerID: focusedPlayer.id)
		if !sites.isEmpty {
			VStack(alignment: .leading, spacing: 8) {
				Text("SITE PREFERENCE")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
					.padding(.horizontal, 4)
				
				VStack(spacing: 0) {
					ForEach(Array(sites.enumerated()), id: \.element.id) { index, site in
						let isExpanded = expandedSites.contains(site.id)
						VStack(spacing: 0) {
							Button {
								withAnimation(.easeInOut(duration: Double(0.2))) {
									if isExpanded {
										expandedSites.remove(site.id)
									} else {
										expandedSites.insert(site.id)
									}
								}
							} label: {
								HStack(spacing: 12) {
									Text(site.site)
										.font(.title3.weight(.bold))
										.foregroundStyle(.primary)
										.frame(width: 24, alignment: .leading)
									
									if site.plants == 1 {
										Text("1 plant")
											.font(.subheadline)
											.foregroundStyle(.secondary)
									} else {
										Text("\(site.plants) plants")
											.font(.subheadline)
											.foregroundStyle(.secondary)
									}
									
									Spacer()
									
									VStack(alignment: .trailing, spacing: 1) {
										Text("\(Int((site.conversionRate * Double(100)).rounded()))%")
											.font(.subheadline.weight(.bold).monospacedDigit())
											.foregroundStyle(.primary)
										Text("Conversion")
											.scaledFont(size: 10, weight: .medium, relativeTo: .caption2, maxSize: 14)
											.foregroundStyle(.secondary)
									}
									
									Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
										.font(.caption2.weight(.semibold))
										.foregroundStyle(.secondary)
								}
								.padding(.vertical, 12)
								.contentShape(Rectangle())
							}
							.buttonStyle(.plain)
							
							if isExpanded {
								HStack(spacing: 16) {
									roundDetailMetric("Converted", "\(site.wins)")
									roundDetailMetric("Lost", "\(site.losses)")
									if site.focusedPlayerPlants > 0 {
										roundDetailMetric("Your Plants", "\(site.focusedPlayerPlants)")
									}
									Spacer()
								}
								.padding(.bottom, 12)
							}
						}
						.padding(.horizontal, 14)
						
						if index < sites.count - 1 {
							Divider()
								.opacity(Double(0.25))
								.padding(.leading, 14)
						}
					}
				}
				.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
				.cardStroke(AppRadius.card, colorScheme: colorScheme)
			}
		}
	}
	
	@ViewBuilder
	private func weaponsUsedSection(stats: MatchAnalytics.PlayerMatchAnalytics?) -> some View {
		let weapons = stats?.weaponsUsed ?? []
		if !weapons.isEmpty {
			VStack(alignment: .leading, spacing: 8) {
				Text("WEAPONS USED")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
					.padding(.horizontal, 4)
				
				VStack(spacing: 0) {
					ForEach(Array(weapons.enumerated()), id: \.element.id) { index, weapon in
						HStack(spacing: 12) {
							WeaponImage.killStreamIcon(weapon.weaponID)
								.scaledToFit()
								.foregroundStyle(.secondary)
								.frame(width: 56, height: 22)
							
							Text(weaponDisplayName(for: weapon.weaponID))
								.font(.subheadline.weight(.semibold))
								.foregroundStyle(.primary)
								.lineLimit(1)
							
							Spacer()
							
							VStack(spacing: 1) {
								Text("\(weapon.kills)")
									.font(.subheadline.weight(.bold).monospacedDigit())
								Text("KILLS")
									.scaledFont(size: 9, weight: .semibold, relativeTo: .caption2, maxSize: 13)
									.foregroundStyle(.secondary)
							}
							.frame(minWidth: 42)
							
							VStack(spacing: 1) {
								Text("\(weapon.damage)")
									.font(.subheadline.weight(.bold).monospacedDigit())
								Text("DMG")
									.scaledFont(size: 9, weight: .semibold, relativeTo: .caption2, maxSize: 13)
									.foregroundStyle(.secondary)
							}
							.frame(minWidth: 50)
						}
						.padding(.horizontal, 14)
						.padding(.vertical, 12)
						
						if index < weapons.count - 1 {
							Divider()
								.opacity(Double(0.25))
								.padding(.leading, 14)
						}
					}
				}
				.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
				.cardStroke(AppRadius.card, colorScheme: colorScheme)
			}
		}
	}
	
	private func weaponDisplayName(for id: Weapon.ID) -> String {
		if let name = assets?.weapons[id]?.displayName, !name.isEmpty {
			return name
		}
		if id == .melee {
			return String(localized: "Melee")
		}
		return String(localized: "Weapon")
	}
	
	private func gauntletBuildCastsSection(build: GauntletPlayerBuild) -> some View {
		let maxCasts = max(1, build.slots.map(\.totalCasts).max() ?? 1)
		return VStack(alignment: .leading, spacing: 8) {
			Text("DRAFTED POWER-UP CASTS")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.secondary)
				.padding(.horizontal, 4)
			
			VStack(spacing: 10) {
				ForEach(build.slots) { slot in
					HStack(spacing: 10) {
						Text(slot.slot.keyLabel)
							.scaledFont(size: 10, weight: .black, relativeTo: .caption2, maxSize: 14, monospaced: true)
							.foregroundStyle(.white)
							.frame(width: 20, height: 20)
							.background(slot.isEmpty ? Color.secondary.opacity(Double(0.4)) : slot.slot.accentColor, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
						
						VStack(alignment: .leading, spacing: 3) {
							HStack(spacing: 6) {
								Text(slot.displayTitle)
									.font(.caption.weight(.semibold))
									.lineLimit(1)
								
								if slot.primaryVariant != .base, !slot.isEmpty {
									Text(slot.primaryVariant.displayName)
										.scaledFont(size: 9, weight: .bold, relativeTo: .caption2, maxSize: 13)
										.foregroundStyle(slot.primaryVariant.tintColor)
										.padding(.horizontal, 5)
										.padding(.vertical, 1)
										.background(slot.primaryVariant.tintColor.opacity(Double(0.15)), in: Capsule())
								}
								
								if slot.currentLevel > 0 {
									Text("Lv.\(slot.currentLevel)")
										.scaledFont(size: 9, weight: .bold, relativeTo: .caption2, maxSize: 13, monospacedDigit: true)
										.foregroundStyle(.secondary)
								}
							}
							
							GeometryReader { geo in
								let fraction = min(Double(1), max(Double(0), Double(slot.totalCasts) / Double(maxCasts)))
								ZStack(alignment: .leading) {
									Capsule().fill(Color.tertiaryGroupedBackground)
									if slot.totalCasts > 0 {
										Capsule()
											.fill(slot.primaryVariant != .base ? slot.primaryVariant.tintColor : slot.slot.accentColor)
											.frame(width: max(6, geo.size.width * CGFloat(fraction)))
									}
								}
							}
							.frame(height: 6)
						}
						
						Text("\(slot.totalCasts)")
							.font(.subheadline.weight(.bold).monospacedDigit())
							.frame(width: 32, alignment: .trailing)
					}
				}
			}
			.padding(14)
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
			.cardStroke(AppRadius.card, colorScheme: colorScheme)
		}
	}
	
	private func dmMinuteChartCard(
		dm: DeathmatchAnalytics,
		dmSummary: DMPlayerSummary
	) -> some View {
		let buckets = dmSummary.minuteBuckets
		let maxCount = max(1, buckets.map { max($0.kills, $0.deaths) }.max() ?? 1)
		
		return VStack(alignment: .leading, spacing: 8) {
			HStack {
				Text("KILLS & DEATHS PER MINUTE")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
				Spacer()
				Text("\(String(format: "%.2f", dmSummary.killsPerMinute)) K/min · Streak \(dmSummary.bestKillStreak)")
					.font(.caption2.weight(.semibold).monospacedDigit())
					.foregroundStyle(.secondary)
			}
			.padding(.horizontal, 4)
			
			VStack(spacing: 12) {
				HStack(alignment: .bottom, spacing: 8) {
					ForEach(buckets) { bucket in
						VStack(spacing: 4) {
							Text("\(bucket.kills)")
								.scaledFont(size: 10, weight: .bold, relativeTo: .caption2, maxSize: 14, monospacedDigit: true)
								.foregroundStyle(Color.valorantBlue)
							
							GeometryReader { geo in
								let maxH = max(12, geo.size.height)
								HStack(alignment: .bottom, spacing: 3) {
									RoundedRectangle(cornerRadius: 3, style: .continuous)
										.fill(Color.valorantBlue)
										.frame(height: max(3, maxH * CGFloat(bucket.kills) / CGFloat(maxCount)))
									RoundedRectangle(cornerRadius: 3, style: .continuous)
										.fill(Color.valorantRed.opacity(Double(0.75)))
										.frame(height: max(3, maxH * CGFloat(bucket.deaths) / CGFloat(maxCount)))
								}
								.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
							}
							.frame(height: 92)
							
							Text(bucket.label)
								.scaledFont(size: 10, weight: .medium, relativeTo: .caption2, maxSize: 14, monospacedDigit: true)
								.foregroundStyle(.secondary)
						}
						.frame(maxWidth: .infinity)
					}
				}
				
				HStack(spacing: 16) {
					HStack(spacing: 5) {
						Circle().fill(Color.valorantBlue).frame(width: 7, height: 7)
						Text("Kills (\(dmSummary.kills))")
					}
					HStack(spacing: 5) {
						Circle().fill(Color.valorantRed.opacity(Double(0.75))).frame(width: 7, height: 7)
						Text("Deaths (\(dmSummary.deaths))")
					}
					Spacer()
					Text(DeathmatchAnalytics.formatMatchTime(dm.durationMillis))
						.monospacedDigit()
				}
				.font(.caption2.weight(.semibold))
				.foregroundStyle(.secondary)
			}
			.padding(14)
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
			.cardStroke(AppRadius.card, colorScheme: colorScheme)
		}
	}
	
	private func dmPaceAndRangeCard(
		dm: DeathmatchAnalytics,
		dmSummary: DMPlayerSummary
	) -> some View {
		let totalRangeKills = dmSummary.closeRangeKills + dmSummary.midRangeKills + dmSummary.longRangeKills
		let multiBadges: [String] = dmSummary.rapidMultiKills.keys.sorted().compactMap { size in
			guard let count = dmSummary.rapidMultiKills[size], count > 0 else { return nil }
			let title: String
			switch size {
			case 2: title = String(localized: "DOUBLE")
			case 3: title = String(localized: "TRIPLE")
			case 4: title = String(localized: "QUAD")
			default: title = String(localized: "PENTA")
			}
			return count > 1 ? String(localized: "\(title) ×\(count)") : title
		}
		
		return VStack(alignment: .leading, spacing: 8) {
			Text("COMBAT PACE & RANGE")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.secondary)
				.padding(.horizontal, 4)
			
			VStack(alignment: .leading, spacing: 12) {
				HStack(spacing: 0) {
					dmCompactMetricColumn(title: "BEST STREAK", value: "\(dmSummary.bestKillStreak)")
					dmCompactMetricColumn(
						title: "KILL PACE",
						value: dmSummary.avgSecondsBetweenKills.map { String(format: "%.1fs", $0) } ?? "—"
					)
					dmCompactMetricColumn(
						title: "LONGEST KILL",
						value: dmSummary.longestKillRangeMeters.map { String(format: "%.0fm", $0) } ?? "—"
					)
				}
				
				if totalRangeKills > 0 {
					let closeFraction = Double(dmSummary.closeRangeKills) / Double(totalRangeKills)
					let midFraction = Double(dmSummary.midRangeKills) / Double(totalRangeKills)
					let longFraction = Double(dmSummary.longRangeKills) / Double(totalRangeKills)
					
					Divider().opacity(Double(0.25))
					
					VStack(alignment: .leading, spacing: 6) {
						GeometryReader { geo in
							HStack(spacing: 2) {
								RoundedRectangle(cornerRadius: 3, style: .continuous)
									.fill(Color.valorantBlue)
									.frame(width: max(0, geo.size.width * CGFloat(closeFraction)))
								RoundedRectangle(cornerRadius: 3, style: .continuous)
									.fill(.tint).opacity(Double(0.75))
									.frame(width: max(0, geo.size.width * CGFloat(midFraction)))
								RoundedRectangle(cornerRadius: 3, style: .continuous)
									.fill(Color.valorantGold)
									.frame(width: max(0, geo.size.width * CGFloat(longFraction)))
							}
						}
						.frame(height: 8)
						
						HStack {
							dmRangeLegend(color: .valorantBlue, title: String(localized: "Close <15m"), count: dmSummary.closeRangeKills, pct: Int((closeFraction * Double(100)).rounded()))
							Spacer()
							dmRangeLegend(color: Color.accentColor.opacity(Double(0.75)), title: String(localized: "Mid 15–30m"), count: dmSummary.midRangeKills, pct: Int((midFraction * Double(100)).rounded()))
							Spacer()
							dmRangeLegend(color: .valorantGold, title: String(localized: "Long 30m+"), count: dmSummary.longRangeKills, pct: Int((longFraction * Double(100)).rounded()))
						}
					}
				}
				
				if !multiBadges.isEmpty {
					Divider().opacity(Double(0.25))
					
					HighlightFlowLayout(spacing: 6) {
						ForEach(multiBadges, id: \.self) { label in
							Text(label)
								.font(.caption2.weight(.bold).monospacedDigit())
								.foregroundStyle(Color.valorantGold)
								.padding(.horizontal, 9)
								.padding(.vertical, 4)
								.background(Color.valorantGold.opacity(Double(0.14)), in: Capsule())
								.overlay(
									Capsule().stroke(Color.valorantGold.opacity(Double(0.28)), lineWidth: 1)
								)
						}
					}
					.frame(maxWidth: .infinity, alignment: .leading)
				}
			}
			.padding(14)
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
			.cardStroke(AppRadius.card, colorScheme: colorScheme)
		}
	}
	
	@ViewBuilder
	private func dmWeaponsUsedSection(dmSummary: DMPlayerSummary) -> some View {
		if !dmSummary.weapons.isEmpty {
			VStack(alignment: .leading, spacing: 8) {
				Text("WEAPONS USED")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
					.padding(.horizontal, 4)
				
				VStack(spacing: 0) {
					ForEach(Array(dmSummary.weapons.enumerated()), id: \.element.id) { index, weapon in
						HStack(spacing: 12) {
							WeaponImage.killStreamIcon(weapon.weaponID)
								.scaledToFit()
								.foregroundStyle(.secondary)
								.frame(width: 56, height: 22)
							
							Text(weaponDisplayName(for: weapon.weaponID))
								.font(.subheadline.weight(.semibold))
								.foregroundStyle(.primary)
								.lineLimit(1)
							
							Spacer()
							
							VStack(spacing: 1) {
								Text("\(weapon.kills)")
									.font(.subheadline.weight(.bold).monospacedDigit())
								Text("KILLS")
									.scaledFont(size: 9, weight: .semibold, relativeTo: .caption2, maxSize: 13)
									.foregroundStyle(.secondary)
							}
							.frame(minWidth: 38)
							
							VStack(spacing: 1) {
								Text("\(Int(weapon.killSharePercent.rounded()))%")
									.font(.subheadline.weight(.bold).monospacedDigit())
								Text("SHARE")
									.scaledFont(size: 9, weight: .semibold, relativeTo: .caption2, maxSize: 13)
									.foregroundStyle(.secondary)
							}
							.frame(minWidth: 42)
							
							VStack(spacing: 1) {
								Text(weapon.avgRangeMeters.map { String(format: "%.0fm", $0) } ?? "—")
									.font(.subheadline.weight(.bold).monospacedDigit())
								Text("AVG RNG")
									.scaledFont(size: 9, weight: .semibold, relativeTo: .caption2, maxSize: 13)
									.foregroundStyle(.secondary)
							}
							.frame(minWidth: 48)
						}
						.padding(.horizontal, 14)
						.padding(.vertical, 12)
						
						if index < dmSummary.weapons.count - 1 {
							Divider()
								.opacity(Double(0.25))
								.padding(.leading, 14)
						}
					}
				}
				.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
				.cardStroke(AppRadius.card, colorScheme: colorScheme)
			}
		}
	}
	
	private func dmCompactMetricColumn(title: LocalizedStringKey, value: String) -> some View {
		VStack(spacing: 2) {
			Text(value)
				.font(.subheadline.weight(.bold).monospacedDigit())
			Text(title)
				.scaledFont(size: 9, weight: .semibold, relativeTo: .caption2, maxSize: 13)
				.foregroundStyle(.secondary)
		}
		.frame(maxWidth: .infinity)
	}
	
	private func dmRangeLegend(color: Color, title: String, count: Int, pct: Int) -> some View {
		HStack(spacing: 4) {
			Circle().fill(color).frame(width: 7, height: 7)
			Text("\(title) · \(count) (\(pct)%)")
				.font(.caption2.weight(.medium).monospacedDigit())
				.foregroundStyle(.secondary)
		}
	}
	
	private func tdmMinuteChartCard(
		tdm: TeamDeathmatchAnalytics,
		tdmSummary: TDMPlayerSummary
	) -> some View {
		let buckets = tdmSummary.minuteBuckets
		let maxCount = max(1, buckets.map { max($0.kills, $0.deaths) }.max() ?? 1)
		
		return VStack(alignment: .leading, spacing: 8) {
			HStack {
				Text("KILLS & DEATHS PER MINUTE")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
				Spacer()
				Text("\(String(format: "%.2f", tdmSummary.killsPerMinute)) K/min · \(Int(tdmSummary.damagePerMinute.rounded())) DMG/min")
					.font(.caption2.weight(.semibold).monospacedDigit())
					.foregroundStyle(.secondary)
			}
			.padding(.horizontal, 4)
			
			VStack(spacing: 12) {
				HStack(alignment: .bottom, spacing: 8) {
					ForEach(buckets) { bucket in
						VStack(spacing: 4) {
							Text("\(bucket.kills)")
								.scaledFont(size: 10, weight: .bold, relativeTo: .caption2, maxSize: 14, monospacedDigit: true)
								.foregroundStyle(Color.valorantBlue)
							
							GeometryReader { geo in
								let maxH = max(12, geo.size.height)
								HStack(alignment: .bottom, spacing: 3) {
									RoundedRectangle(cornerRadius: 3, style: .continuous)
										.fill(Color.valorantBlue)
										.frame(height: max(3, maxH * CGFloat(bucket.kills) / CGFloat(maxCount)))
									RoundedRectangle(cornerRadius: 3, style: .continuous)
										.fill(Color.valorantRed.opacity(Double(0.75)))
										.frame(height: max(3, maxH * CGFloat(bucket.deaths) / CGFloat(maxCount)))
								}
								.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
							}
							.frame(height: 92)
							
							Text(bucket.label)
								.scaledFont(size: 10, weight: .medium, relativeTo: .caption2, maxSize: 14, monospacedDigit: true)
								.foregroundStyle(.secondary)
						}
						.frame(maxWidth: .infinity)
					}
				}
				
				HStack(spacing: 16) {
					HStack(spacing: 5) {
						Circle().fill(Color.valorantBlue).frame(width: 7, height: 7)
						Text("Kills (\(tdmSummary.kills))")
					}
					HStack(spacing: 5) {
						Circle().fill(Color.valorantRed.opacity(Double(0.75))).frame(width: 7, height: 7)
						Text("Deaths (\(tdmSummary.deaths))")
					}
					Spacer()
					Text(TeamDeathmatchAnalytics.formatMatchTime(tdm.durationMillis))
						.monospacedDigit()
				}
				.font(.caption2.weight(.semibold))
				.foregroundStyle(.secondary)
			}
			.padding(14)
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
			.cardStroke(AppRadius.card, colorScheme: colorScheme)
		}
	}
	
	private func tdmStagesCard(tdmSummary: TDMPlayerSummary) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			Text("STAGE PERFORMANCE")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.secondary)
				.padding(.horizontal, 4)
			
			VStack(spacing: 0) {
				ForEach(Array(tdmSummary.stages.enumerated()), id: \.element.id) { index, stage in
					HStack(spacing: 10) {
						Text("S\(stage.stageNumber)")
							.font(.caption.weight(.black).monospacedDigit())
							.foregroundStyle(.tint)
							.frame(width: 28, height: 28)
							.background { RoundedRectangle(cornerRadius: 7, style: .continuous).fill(.tint).opacity(Double(0.14)) }
						
						VStack(alignment: .leading, spacing: 2) {
							Text("Stage \(stage.stageNumber) · \(stage.timeRangeLabel)")
								.font(.subheadline.weight(.semibold))
							HStack(spacing: 4) {
								Text("Team +\(stage.ownTeamPointsDelta)")
									.foregroundStyle(Color.valorantBlue)
								Text("vs")
									.foregroundStyle(.tertiary)
								Text("+\(stage.enemyTeamPointsDelta)")
									.foregroundStyle(Color.valorantRed)
							}
							.font(.caption2.weight(.semibold).monospacedDigit())
						}
						
						Spacer()
						
						if let wid = stage.topWeaponID {
							WeaponImage.killStreamIcon(wid)
								.scaledToFit()
								.frame(maxWidth: 40, maxHeight: 16)
								.foregroundStyle(.secondary)
						}
						
						Text("\(stage.kills)/\(stage.deaths)/\(stage.assists)")
							.font(.subheadline.weight(.bold).monospacedDigit())
							.frame(minWidth: 46, alignment: .trailing)
					}
					.padding(.horizontal, 14)
					.padding(.vertical, 11)
					
					if index < tdmSummary.stages.count - 1 {
						Divider().opacity(Double(0.24)).padding(.leading, 14)
					}
				}
			}
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
			.cardStroke(AppRadius.card, colorScheme: colorScheme)
		}
	}
	
	private func hitDistributionSection(stats: MatchAnalytics.PlayerMatchAnalytics) -> some View {
		let totalHits = stats.headshots + stats.bodyshots + stats.legshots
		return Group {
			if totalHits > 0 {
				VStack(alignment: .leading, spacing: 8) {
					Text("HIT DISTRIBUTION")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.secondary)
						.padding(.horizontal, 4)
					
					VStack(spacing: 10) {
						GeometryReader { geo in
							HStack(spacing: 2) {
								RoundedRectangle(cornerRadius: 4, style: .continuous)
									.fill(Color.valorantBlue)
									.frame(width: max(0, geo.size.width * CGFloat(stats.headshots) / CGFloat(totalHits)))
								RoundedRectangle(cornerRadius: 4, style: .continuous)
									.fill(.tint).opacity(Double(0.75))
									.frame(width: max(0, geo.size.width * CGFloat(stats.bodyshots) / CGFloat(totalHits)))
								RoundedRectangle(cornerRadius: 4, style: .continuous)
									.fill(Color.secondary.opacity(Double(0.45)))
									.frame(width: max(0, geo.size.width * CGFloat(stats.legshots) / CGFloat(totalHits)))
							}
						}
						.frame(height: 10)
						
						HStack {
							roundDetailMetric("Headshots", "\(stats.headshots) (\(Int((Double(stats.headshots) * Double(100) / Double(totalHits)).rounded()))%)")
							Spacer()
							roundDetailMetric("Bodyshots", "\(stats.bodyshots) (\(Int((Double(stats.bodyshots) * Double(100) / Double(totalHits)).rounded()))%)")
							Spacer()
							roundDetailMetric("Legshots", "\(stats.legshots) (\(Int((Double(stats.legshots) * Double(100) / Double(totalHits)).rounded()))%)")
						}
					}
					.padding(14)
					.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
					.cardStroke(AppRadius.card, colorScheme: colorScheme)
				}
			}
		}
	}
}

// MARK: - Round By Round (Isolated Interactive State)

private struct RoundByRoundSection: View {
	enum Metric: String, CaseIterable, Identifiable {
		case acs = "Combat score"
		case damage = "Damage"
		case kills = "Kills"
		
		var id: String { rawValue }
		
		var localizedTitle: LocalizedStringKey {
			switch self {
			case .acs: return "Combat score"
			case .damage: return "Damage"
			case .kills: return "Kills"
			}
		}
	}
	
	enum SideFilter: String, CaseIterable, Identifiable {
		case all = "All Rounds"
		case attack = "Attack"
		case defense = "Defense"
		
		var id: String { rawValue }
		
		var localizedTitle: LocalizedStringKey {
			switch self {
			case .all: return "All Rounds"
			case .attack: return "Attack"
			case .defense: return "Defense"
			}
		}
	}
	
	let data: MatchViewData
	let analytics: MatchAnalytics
	let focusedPlayer: Player
	let entries: [MatchAnalytics.PlayerRoundEntry]
	var resolvedUsers: [Player.ID: User] = [:]
	
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	@State private var metric: Metric = .acs
	@State private var sideFilter: SideFilter = .all
	@State private var selectedRoundNumber: Int?
	
	private var filteredEntries: [MatchAnalytics.PlayerRoundEntry] {
		let activeFilter: SideFilter = data.isMultiTeam ? .all : sideFilter
		switch activeFilter {
		case .all:
			return entries
		case .attack:
			return entries.filter(\.isAttack)
		case .defense:
			return entries.filter { !$0.isAttack }
		}
	}
	
	private var playersByID: [Player.ID: Player] {
		Dictionary(uniqueKeysWithValues: data.details.players.map { ($0.id, $0) })
	}
	
	private func playerValue(for entry: MatchAnalytics.PlayerRoundEntry) -> Int {
		switch metric {
		case .acs: return entry.acs
		case .damage: return entry.damage
		case .kills: return entry.kills
		}
	}
	
	private func lobbyValue(for entry: MatchAnalytics.PlayerRoundEntry) -> Double {
		switch metric {
		case .acs: return entry.lobbyAvgACS
		case .damage: return entry.lobbyAvgDamage
		case .kills: return entry.lobbyAvgKills
		}
	}
	
	private func resolvedSelectedIndex(in list: [MatchAnalytics.PlayerRoundEntry]) -> Int {
		guard !list.isEmpty else { return 0 }
		if let selectedRoundNumber, let idx = list.firstIndex(where: { $0.roundNumber == selectedRoundNumber }) {
			return idx
		}
		return 0
	}
	
	var body: some View {
		let list = filteredEntries
		let selectedIdx = resolvedSelectedIndex(in: list)
		let selectedEntry = list.isEmpty ? nil : list[selectedIdx]
		let playerValues = list.map(playerValue)
		let lobbyValues = list.map(lobbyValue)
		let playerAvg: Double = list.isEmpty ? 0 : Double(playerValues.reduce(0, +)) / Double(list.count)
		let lobbyAvg: Double = list.isEmpty ? 0 : lobbyValues.reduce(0, +) / Double(list.count)
		
		VStack(alignment: .leading, spacing: 14) {
			VStack(alignment: .leading, spacing: 8) {
				ReconSectionHeader("ROUND BY ROUND", systemImage: "waveform.path.ecg")
				
				VStack(spacing: 14) {
					Picker("Metric", selection: $metric) {
						ForEach(Metric.allCases) { item in
							Text(item.localizedTitle).tag(item)
						}
					}
					.pickerStyle(.segmented)
					
					summaryHeaderRow(
						playerAvg: playerAvg,
						lobbyAvg: lobbyAvg
					)
					
					if list.isEmpty {
						Text("No round data for this filter.")
							.font(.caption)
							.foregroundStyle(.secondary)
							.frame(maxWidth: .infinity)
							.frame(height: 170)
					} else {
						PerformanceRoundChart(
							values: playerValues,
							lobbyValues: lobbyValues,
							selectedIndex: selectedIdx,
							onSelect: { idx in
								guard list.indices.contains(idx) else { return }
								selectedRoundNumber = list[idx].roundNumber
							}
						)
						.frame(height: 176)
						
						roundOutcomeStrip(
							list: list,
							selectedIndex: selectedIdx
						)
					}
				}
				.padding(14)
				.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
				.cardStroke(AppRadius.card, colorScheme: colorScheme)
			}
			
			if let selectedEntry {
				SelectedRoundDetailCard(
					data: data,
					analytics: analytics,
					focusedPlayer: focusedPlayer,
					entry: selectedEntry,
					playersByID: playersByID,
					resolvedUsers: resolvedUsers,
					canStepBack: selectedIdx > 0,
					canStepForward: selectedIdx < list.count - 1,
					onStepBack: {
						guard selectedIdx > 0 else { return }
						withAnimation(.easeInOut(duration: Double(0.15))) {
							selectedRoundNumber = list[selectedIdx - 1].roundNumber
						}
					},
					onStepForward: {
						guard selectedIdx < list.count - 1 else { return }
						withAnimation(.easeInOut(duration: Double(0.15))) {
							selectedRoundNumber = list[selectedIdx + 1].roundNumber
						}
					}
				)
			}
		}
		.onChange(of: focusedPlayer.id) { _ in
			selectedRoundNumber = entries.first?.roundNumber
		}
		.onChange(of: sideFilter) { _ in
			if let current = selectedRoundNumber, !filteredEntries.contains(where: { $0.roundNumber == current }) {
				selectedRoundNumber = filteredEntries.first?.roundNumber
			}
		}
	}
	
	private func summaryHeaderRow(playerAvg: Double, lobbyAvg: Double) -> some View {
		let playerFormatted = metric == .kills
			? String(format: "%.2f", playerAvg)
			: "\(Int(playerAvg.rounded()))"
		let lobbyFormatted = metric == .kills
			? String(format: "%.2f", lobbyAvg)
			: "\(Int(lobbyAvg.rounded()))"
		
		return HStack(alignment: .top, spacing: 20) {
			VStack(alignment: .leading, spacing: 2) {
				Text(playerFormatted)
					.font(.title2.weight(.bold).monospacedDigit())
					.foregroundStyle(.primary)
				Text("Your average")
					.font(.caption)
					.foregroundStyle(.secondary)
			}
			
			VStack(alignment: .leading, spacing: 2) {
				Text(lobbyFormatted)
					.font(.title2.weight(.bold).monospacedDigit())
					.foregroundStyle(.secondary)
				HStack(spacing: 5) {
					DashedLineIndicator()
						.stroke(Color.secondary.opacity(Double(0.7)), style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
						.frame(width: 14, height: 2)
					Text("Lobby average")
						.font(.caption)
						.foregroundStyle(.secondary)
				}
			}
			
			Spacer(minLength: 8)
			
			if !data.isMultiTeam {
				Menu {
					ForEach(SideFilter.allCases) { side in
						Button {
							sideFilter = side
						} label: {
							if sideFilter == side {
								Label(side.localizedTitle, systemImage: "checkmark")
							} else {
								Text(side.localizedTitle)
							}
						}
					}
				} label: {
					HStack(spacing: 4) {
						Text(sideFilter.localizedTitle)
						Image(systemName: "chevron.up.chevron.down")
							.font(.caption2.weight(.bold))
					}
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.tint)
				}
			}
		}
	}
	
	private func roundOutcomeStrip(
		list: [MatchAnalytics.PlayerRoundEntry],
		selectedIndex: Int
	) -> some View {
		let showSideDivider = !data.isMultiTeam && sideFilter == .all
		let halfSwitchIdx = showSideDivider ? list.firstIndex(where: { $0.roundNumber == 12 }) : nil
		
		return VStack(spacing: 4) {
			GeometryReader { geo in
				let count = max(1, list.count)
				let totalSpacing = CGFloat(max(0, count - 1)) * 3
				let cellW = max(10, min(18, (geo.size.width - totalSpacing) / CGFloat(count)))
				let needsScroll = (cellW * CGFloat(count) + totalSpacing) > geo.size.width + 1
				
				let stripContent = HStack(spacing: 3) {
					ForEach(Array(list.enumerated()), id: \.element.id) { idx, entry in
						let isSelected = idx == selectedIndex
						let isHalfSwitch = (halfSwitchIdx == idx)
						
						HStack(spacing: 3) {
							if isHalfSwitch && idx > 0 {
								Rectangle()
									.fill(Color.secondary.opacity(Double(0.35)))
									.frame(width: 1, height: 26)
									.padding(.horizontal, 1)
							}
							
							Button {
								withAnimation(.easeInOut(duration: Double(0.12))) {
									selectedRoundNumber = entry.roundNumber
								}
							} label: {
								VStack(spacing: 3) {
									// Top highlight marker (3K+ round)
									Image(systemName: "star.fill")
										.scaledFont(size: 7, weight: .bold, relativeTo: .caption2, maxSize: 9.5)
										.foregroundStyle(Color.valorantGold)
										.opacity(Double(entry.kills >= 3 ? 1 : 0))
										.frame(height: 8)
									
									// Outcome square
									RoundedRectangle(cornerRadius: 3, style: .continuous)
										.fill(entry.won ? Color.valorantBlue : Color.clear)
										.overlay {
											if !entry.won {
												RoundedRectangle(cornerRadius: 3, style: .continuous)
													.strokeBorder(Color.valorantRed, lineWidth: 1.4)
											}
										}
										.overlay {
											if isSelected {
												RoundedRectangle(cornerRadius: 4, style: .continuous)
													.stroke(Color.primary, lineWidth: 1.8)
													.padding(-2)
											}
										}
										.frame(width: cellW, height: cellW)
									
									// Bottom round event marker (defused / detonated)
									bottomMarker(for: entry.outcome)
										.frame(height: 8)
									
									// Round number label (first, half-switch, selected, last)
									if isSelected || idx == 0 || idx == list.count - 1 || isHalfSwitch {
										Text("\(entry.roundNumber + 1)")
											.scaledFont(size: 9, weight: isSelected ? .bold : .medium, relativeTo: .caption2, maxSize: 13, monospacedDigit: true)
											.foregroundStyle(isSelected ? .primary : .secondary)
											.lineLimit(1)
											.fixedSize()
									} else {
										Text(" ")
											.scaledFont(size: 9, relativeTo: .caption2, maxSize: 13)
									}
								}
							}
							.buttonStyle(.plain)
						}
					}
				}
				.frame(maxWidth: .infinity, alignment: .center)
				
				if needsScroll {
					ScrollView(.horizontal, showsIndicators: false) {
						stripContent
							.padding(.horizontal, 2)
					}
				} else {
					stripContent
				}
			}
			.frame(height: 52)
		}
	}
	
	@ViewBuilder
	private func bottomMarker(for outcome: String) -> some View {
		switch outcome {
		case "Bomb defused":
			Image(systemName: "scissors")
				.scaledFont(size: 7, weight: .bold, relativeTo: .caption2, maxSize: 9.5)
				.foregroundStyle(.secondary)
		case "Bomb detonated":
			Image(systemName: "flame.fill")
				.scaledFont(size: 7, weight: .bold, relativeTo: .caption2, maxSize: 9.5)
				.foregroundStyle(.secondary)
		default:
			Color.clear
		}
	}
}

private struct DashedLineIndicator: Shape {
	func path(in rect: CGRect) -> Path {
		var p = Path()
		p.move(to: CGPoint(x: 0, y: rect.midY))
		p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
		return p
	}
}

private struct PerformanceRoundChart: View {
	let values: [Int]
	let lobbyValues: [Double]
	let selectedIndex: Int
	let onSelect: (Int) -> Void
	
	var body: some View {
		GeometryReader { geo in
			Canvas { context, size in
				let w = size.width
				let h = size.height
				let topPad: CGFloat = 28
				let botPad: CGFloat = 12
				let sidePad: CGFloat = 10
				let plotH = max(24, h - topPad - botPad)
				let plotW = max(1, w - sidePad * 2)
				
				let maxPlayer = CGFloat(values.max() ?? 1)
				let maxLobby = CGFloat(lobbyValues.max() ?? 1)
				let maxVal = max(maxPlayer, maxLobby, 1) * 1.12
				
				let count = values.count
				func point(at idx: Int, val: CGFloat) -> CGPoint {
					let x = count > 1
						? sidePad + plotW * (CGFloat(idx) / CGFloat(count - 1))
						: w * 0.5
					let yNorm = min(1, max(0, val / maxVal))
					let y = topPad + plotH * (1 - yNorm)
					return CGPoint(x: x, y: y)
				}
				
				let playerPoints = values.enumerated().map { point(at: $0.offset, val: CGFloat($0.element)) }
				let lobbyPoints = lobbyValues.enumerated().map { point(at: $0.offset, val: CGFloat($0.element)) }
				
				// Per-round lobby average dashed curve
				if lobbyPoints.count > 1 {
					let lobbyCurve = smoothCurve(points: lobbyPoints)
					context.stroke(
						lobbyCurve,
						with: .color(Color.secondary.opacity(Double(0.45))),
						style: StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: [4, 4])
					)
				} else if let onlyLobby = lobbyPoints.first {
					var line = Path()
					line.move(to: CGPoint(x: sidePad, y: onlyLobby.y))
					line.addLine(to: CGPoint(x: w - sidePad, y: onlyLobby.y))
					context.stroke(
						line,
						with: .color(Color.secondary.opacity(Double(0.45))),
						style: StrokeStyle(lineWidth: 1.2, dash: [4, 4])
					)
				}
				
				// Area fill under player curve
				if let firstPt = playerPoints.first, let lastPt = playerPoints.last, playerPoints.count > 1 {
					var areaPath = smoothCurve(points: playerPoints)
					areaPath.addLine(to: CGPoint(x: lastPt.x, y: h - botPad))
					areaPath.addLine(to: CGPoint(x: firstPt.x, y: h - botPad))
					areaPath.closeSubpath()
					context.fill(
						areaPath,
						with: .linearGradient(
							Gradient(colors: [
								Color.accentColor.opacity(Double(0.24)),
								Color.accentColor.opacity(Double(0.02)),
							]),
							startPoint: CGPoint(x: 0, y: topPad),
							endPoint: CGPoint(x: 0, y: h - botPad)
						)
					)
				}
				
				// Player curve
				if playerPoints.count > 1 {
					context.stroke(
						smoothCurve(points: playerPoints),
						with: .color(Color.accentColor),
						style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round)
					)
				}
				
				// Selected crosshair & floating value pill
				if playerPoints.indices.contains(selectedIndex) {
					let selPt = playerPoints[selectedIndex]
					let selVal = values[selectedIndex]
					
					var crosshair = Path()
					crosshair.move(to: CGPoint(x: selPt.x, y: 18))
					crosshair.addLine(to: CGPoint(x: selPt.x, y: h - 2))
					context.stroke(
						crosshair,
						with: .color(Color.secondary.opacity(Double(0.45))),
						style: StrokeStyle(lineWidth: 1)
					)
					
					let badgeText = context.resolve(
						Text("\(selVal)")
							.font(.caption2.weight(.bold).monospacedDigit())
							.foregroundColor(.primary)
					)
					let textSize = badgeText.measure(in: size)
					let pillW = max(24, textSize.width + 12)
					let pillH: CGFloat = 18
					let pillX = min(max(pillW * 0.5, selPt.x), w - pillW * 0.5)
					let pillRect = CGRect(x: pillX - pillW * 0.5, y: 0, width: pillW, height: pillH)
					context.fill(
						Path(roundedRect: pillRect, cornerRadius: pillH * 0.5),
						with: .color(Color.tertiaryGroupedBackground)
					)
					context.stroke(
						Path(roundedRect: pillRect, cornerRadius: pillH * 0.5),
						with: .color(Color.separator.opacity(Double(0.6))),
						lineWidth: 0.75
					)
					context.draw(badgeText, at: CGPoint(x: pillX, y: pillH * 0.5))
				}
				
				// Point markers
				for (idx, pt) in playerPoints.enumerated() {
					if idx == selectedIndex {
						let outerRect = CGRect(x: pt.x - 7, y: pt.y - 7, width: 14, height: 14)
						context.stroke(
							Path(ellipseIn: outerRect),
							with: .color(Color.primary),
							lineWidth: 1.8
						)
						let innerRect = CGRect(x: pt.x - 4, y: pt.y - 4, width: 8, height: 8)
						context.fill(Path(ellipseIn: innerRect), with: .color(Color.accentColor))
					} else {
						let dotRect = CGRect(x: pt.x - 3, y: pt.y - 3, width: 6, height: 6)
						context.fill(Path(ellipseIn: dotRect), with: .color(Color.secondaryGroupedBackground))
						context.stroke(Path(ellipseIn: dotRect), with: .color(Color.accentColor), lineWidth: 1.6)
					}
				}
			}
			.contentShape(Rectangle())
			.gesture(
				DragGesture(minimumDistance: 0)
					.onChanged { value in
						let count = values.count
						guard count > 0 else { return }
						if count == 1 {
							onSelect(0)
							return
						}
						let sidePad: CGFloat = 10
						let plotW = max(1, geo.size.width - sidePad * 2)
						let norm = min(1, max(0, (value.location.x - sidePad) / plotW))
						let idx = Int((norm * CGFloat(count - 1)).rounded())
						if idx != selectedIndex {
							onSelect(idx)
						}
					}
			)
		}
	}
	
	private func smoothCurve(points: [CGPoint]) -> Path {
		Path { p in
			for (i, pt) in points.enumerated() {
				if i == 0 {
					p.move(to: pt)
				} else {
					let prev = points[i - 1]
					let midX = (prev.x + pt.x) * 0.5
					p.addCurve(
						to: pt,
						control1: CGPoint(x: midX, y: prev.y),
						control2: CGPoint(x: midX, y: pt.y)
					)
				}
			}
		}
	}
}

private struct SelectedRoundDetailCard: View {
	let data: MatchViewData
	let analytics: MatchAnalytics
	let focusedPlayer: Player
	let entry: MatchAnalytics.PlayerRoundEntry
	let playersByID: [Player.ID: Player]
	let resolvedUsers: [Player.ID: User]
	let canStepBack: Bool
	let canStepForward: Bool
	let onStepBack: () -> Void
	let onStepForward: () -> Void
	
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			headerRow
			
			subheaderRow
			
			metricsGrid
			
			if !entry.killDetails.isEmpty {
				yourKillsSection
			}
			
			if !entry.opponentDamages.isEmpty {
				damageByOpponentSection
			}
			
			if entry.weaponID != nil || ValorantShieldBadge.displayName(for: entry.armorID) != nil {
				youCarriedSection
			}
			
			footerLinkRow
		}
		.padding(14)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
		.cardStroke(AppRadius.card, colorScheme: colorScheme)
	}
	
	private var headerRow: some View {
		HStack(spacing: 8) {
			Text("Round \(entry.roundNumber + 1)")
				.font(.headline.weight(.bold))
			
			Text(entry.won ? LocalizedStringKey("Won") : LocalizedStringKey("Lost"))
				.font(.caption.weight(.bold))
				.foregroundStyle(entry.won ? .white : Color.valorantRed)
				.padding(.horizontal, 9)
				.padding(.vertical, 2)
				.background {
					if entry.won {
						Capsule().fill(Color.valorantBlue)
					} else {
						Capsule().strokeBorder(Color.valorantRed, lineWidth: 1.2)
					}
				}
			
			Spacer()
			
			HStack(spacing: 16) {
				Button(action: onStepBack) {
					Image(systemName: "chevron.left")
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(canStepBack ? Color.accentColor : Color.secondary.opacity(Double(0.35)))
				}
				.disabled(!canStepBack)
				.buttonStyle(.plain)
				
				Button(action: onStepForward) {
					Image(systemName: "chevron.right")
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(canStepForward ? Color.accentColor : Color.secondary.opacity(Double(0.35)))
				}
				.disabled(!canStepForward)
				.buttonStyle(.plain)
			}
		}
	}
	
	private var subheaderRow: some View {
		HStack(spacing: 6) {
			if data.isGauntlet, let oppTeamID = entry.opponentTeamID {
				Text("vs \(oppTeamID.gauntletDisplayName ?? oppTeamID.rawID)")
			} else {
				Text(entry.isAttack ? LocalizedStringKey("Attack") : LocalizedStringKey("Defense"))
			}
			
			if !entry.outcome.isEmpty {
				Text("·")
				Image(systemName: outcomeSymbol(for: entry.outcome))
					.font(.caption)
				Text(displayOutcome(for: entry.outcome))
			}
			
			if data.isGauntlet, let hpState = analytics.gauntlet?.roundSummary(for: entry.roundNumber)?.hpState(for: focusedPlayer.teamID) {
				Spacer()
				let hpColor: Color = hpState.delta < 0
					? Color.valorantRed
					: Color(red: Double(0.22), green: Double(0.84), blue: Double(0.56))
				HStack(spacing: 3) {
					Image(systemName: hpState.after == 0 ? "heart.slash.fill" : "heart.fill")
						.scaledFont(size: 9, weight: .bold, relativeTo: .caption2, maxSize: 13)
					Text("\(hpState.formattedTransition) HP")
						.font(.caption2.weight(.bold).monospacedDigit())
				}
				.foregroundStyle(hpColor)
			}
		}
		.font(.subheadline)
		.foregroundStyle(.secondary)
	}
	
	private var metricsGrid: some View {
		LazyVGrid(
			columns: [
				GridItem(.flexible(), spacing: 12),
				GridItem(.flexible(), spacing: 12),
			],
			spacing: 12
		) {
			statCell(value: "\(entry.acs)", label: "COMBAT SCORE")
			statCell(value: "\(entry.kills)/\(entry.deaths)/\(entry.assists)", label: "K/D/A")
			statCell(value: "\(entry.damage)", label: "DEALT")
			statCell(value: "\(entry.damageTaken)", label: "TAKEN")
		}
		.padding(.vertical, 2)
	}
	
	private func statCell(value: String, label: LocalizedStringKey) -> some View {
		VStack(spacing: 2) {
			Text(value)
				.font(.title3.weight(.bold).monospacedDigit())
				.foregroundStyle(.primary)
			Text(label)
				.scaledFont(size: 10, weight: .semibold, relativeTo: .caption2, maxSize: 14)
				.tracking(0.6)
				.foregroundStyle(.secondary)
		}
		.frame(maxWidth: .infinity)
	}
	
	private var yourKillsSection: some View {
		VStack(alignment: .leading, spacing: 8) {
			Text("Your kills")
				.font(.subheadline.weight(.medium))
				.foregroundStyle(.secondary)
			
			HighlightFlowLayout(spacing: 8) {
				ForEach(entry.killDetails) { kill in
					HStack(spacing: 6) {
						if let agentID = kill.victimAgentID {
							AgentImage.icon(
								agentID,
								teamID: playersByID[kill.victimID]?.teamID,
								isOVariant: playersByID[kill.victimID].map { data.isGauntletOVariant(for: $0) } ?? false
							)
							.frame(width: 24, height: 24)
							.clipShape(Circle())
						}
						
						if let weaponID = kill.weaponID {
							WeaponImage.killStreamIcon(weaponID)
								.scaledToFit()
								.frame(maxWidth: 44, maxHeight: 14)
								.foregroundStyle(.primary)
							Text(weaponName(for: weaponID))
								.font(.caption.weight(.medium))
								.foregroundStyle(.primary)
						} else if let source = kill.fallbackSource {
							Text(source)
								.font(.caption.weight(.medium))
								.foregroundStyle(.primary)
						}
					}
					.padding(.horizontal, 8)
					.padding(.vertical, 5)
					.background(Color.tertiaryGroupedBackground, in: Capsule())
				}
			}
		}
	}
	
	private var damageByOpponentSection: some View {
		VStack(alignment: .leading, spacing: 8) {
			Text("Damage by opponent")
				.font(.subheadline.weight(.medium))
				.foregroundStyle(.secondary)
			
			HStack {
				Spacer()
				Text("Dealt")
					.frame(width: 56, alignment: .trailing)
				Text("Taken")
					.frame(width: 56, alignment: .trailing)
			}
			.font(.caption)
			.foregroundStyle(.secondary)
			
			VStack(spacing: 10) {
				ForEach(entry.opponentDamages) { row in
					let opponent = playersByID[row.opponentID]
					let oppName = AppSettings.isStreamerModeEnabled
						? (opponent?.streamerDisplayName(in: data, assets: assets) ?? String(localized: "Opponent"))
						: (resolvedUsers[row.opponentID]?.name ?? opponent?.gameName ?? String(localized: "Opponent"))
					let statusText: String? = row.iKilledThem
						? String(localized: "You killed them")
						: (row.theyKilledMe ? String(localized: "Killed you") : (row.iAssisted ? String(localized: "Assisted") : nil))
					
					HStack(spacing: 10) {
						if let agentID = opponent?.agentID {
							AgentImage.icon(
								agentID,
								teamID: opponent?.teamID,
								isOVariant: opponent.map { data.isGauntletOVariant(for: $0) } ?? false
							)
							.frame(width: 30, height: 30)
							.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
							.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
						}
						
						VStack(alignment: .leading, spacing: 1) {
							Text(oppName)
								.font(.subheadline.weight(.semibold))
								.lineLimit(1)
							if let statusText {
								Text(statusText)
									.font(.caption2)
									.foregroundStyle(row.theyKilledMe ? Color.valorantRed : .secondary)
							}
						}
						
						Spacer(minLength: 4)
						
						damageColumn(
							total: row.dealt,
							head: row.dealtHead,
							body: row.dealtBody,
							legs: row.dealtLegs
						)
						.frame(width: 56, alignment: .trailing)
						
						damageColumn(
							total: row.taken,
							head: row.takenHead,
							body: row.takenBody,
							legs: row.takenLegs
						)
						.frame(width: 56, alignment: .trailing)
					}
				}
			}
			
			Text("Hits to the head · body · legs")
				.font(.caption2)
				.foregroundStyle(.secondary)
				.padding(.top, 2)
		}
	}
	
	private func damageColumn(total: Int, head: Int, body: Int, legs: Int) -> some View {
		VStack(alignment: .trailing, spacing: 1) {
			if total > 0 {
				Text("\(total)")
					.font(.subheadline.weight(.bold).monospacedDigit())
				Text("\(head) · \(body) · \(legs)")
					.font(.caption2.monospacedDigit())
					.foregroundStyle(.secondary)
			} else {
				Text("–")
					.font(.subheadline.weight(.medium))
					.foregroundStyle(.secondary)
			}
		}
	}
	
	private var youCarriedSection: some View {
		VStack(alignment: .leading, spacing: 8) {
			Text("You carried")
				.font(.subheadline.weight(.medium))
				.foregroundStyle(.secondary)
			
			HStack(spacing: 14) {
				if let weaponID = entry.weaponID {
					HStack(spacing: 6) {
						WeaponImage.killStreamIcon(weaponID)
							.scaledToFit()
							.frame(maxWidth: 48, maxHeight: 16)
							.foregroundStyle(.primary)
						Text(weaponName(for: weaponID))
							.font(.subheadline.weight(.medium))
					}
				}
				
				if let armorName = ValorantShieldBadge.displayName(for: entry.armorID) {
					HStack(spacing: 6) {
						ValorantShieldBadge(armorID: entry.armorID)
						Text(armorName)
							.font(.subheadline.weight(.medium))
					}
				}
			}
		}
	}
	
	@ViewBuilder
	private var footerLinkRow: some View {
		if !data.isGauntlet {
			NavigationLink {
				RoundInfoContainer(matchData: data, roundNumber: entry.roundNumber)
			} label: {
				HStack(spacing: 4) {
					Text("Round Details")
					Image(systemName: "chevron.right")
						.font(.caption2.weight(.bold))
				}
				.font(.subheadline.weight(.semibold))
				.foregroundStyle(.tint)
			}
			.buttonStyle(.plain)
			.padding(.top, 2)
		}
	}
	
	private func weaponName(for id: Weapon.ID) -> String {
		if id == .melee { return String(localized: "Melee") }
		return assets?.weapons[id]?.displayName ?? String(localized: "Weapon")
	}
	
	private func outcomeSymbol(for outcome: String) -> String {
		switch outcome {
		case "Eliminated": return "scope"
		case "Bomb detonated": return "flame.fill"
		case "Bomb defused": return "scissors"
		case "Round timer expired": return "clock"
		case "Surrendered": return "flag.fill"
		default: return "circle.fill"
		}
	}
	
	private func displayOutcome(for outcome: String) -> LocalizedStringKey {
		switch outcome {
		case "Eliminated": return "Elimination"
		case "Bomb detonated": return "Bomb detonated"
		case "Bomb defused": return "Bomb defused"
		case "Round timer expired": return "Round timer expired"
		case "Surrendered": return "Surrendered"
		default: return LocalizedStringKey(outcome)
		}
	}
}
