import SwiftUI
import ValorantAPI

struct MatchPerformanceTabView: View {
	enum Metric: String, CaseIterable, Identifiable {
		case acs = "ACS"
		case damage = "Damage"
		case kills = "Kills"
		
		var id: String { rawValue }
		
		var headerTitle: String {
			switch self {
			case .acs: return "ACS PER ROUND"
			case .damage: return "DAMAGE PER ROUND"
			case .kills: return "KILLS PER ROUND"
			}
		}
	}
	
	enum SideFilter: String, CaseIterable, Identifiable {
		case all = "All"
		case attack = "Attack"
		case defense = "Defense"
		
		var id: String { rawValue }
	}
	
	let data: MatchViewData
	let analytics: MatchAnalytics
	let focusedPlayer: Player
	var resolvedUsers: [Player.ID: User] = [:]
	
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	@State private var metric: Metric = .acs
	@State private var sideFilter: SideFilter = .all
	@State private var expandedRounds: Set<Int> = []
	@State private var expandedMatchups: Set<Player.ID> = []
	@State private var expandedSites: Set<String> = []
	
	var body: some View {
		let stats = analytics.byPlayer[focusedPlayer.id]
		let activeSideFilter: SideFilter = data.isMultiTeam ? .all : sideFilter
		let entries = (stats?.roundEntries ?? []).filter { entry in
			switch activeSideFilter {
			case .all: return true
			case .attack: return entry.isAttack
			case .defense: return !entry.isAttack
			}
		}
		let lobbyAvg: Double = {
			switch metric {
			case .acs: return analytics.lobbyAvgACS
			case .damage: return analytics.lobbyAvgADR
			case .kills: return analytics.lobbyAvgKills
			}
		}()
		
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
				HStack {
					Text(metric.headerTitle)
						.font(.caption.weight(.semibold))
						.foregroundStyle(.secondary)
					Spacer()
					Menu {
						ForEach(Metric.allCases) { item in
							Button {
								metric = item
							} label: {
								if metric == item {
									Label(item.rawValue, systemImage: "checkmark")
								} else {
									Text(item.rawValue)
								}
							}
						}
					} label: {
						HStack(spacing: 4) {
							Text(metric.rawValue)
							Image(systemName: "chevron.up.chevron.down")
						}
						.font(.caption.weight(.bold))
						.foregroundStyle(Color.accentColor)
					}
				}
				.padding(.horizontal, 4)
				
				chartCard(entries: entries, lobbyAvg: lobbyAvg)
				
				roundsSection(entries: entries)
				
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
	
	private func metricValue(for entry: MatchAnalytics.PlayerRoundEntry) -> Int {
		switch metric {
		case .acs: return entry.acs
		case .damage: return entry.damage
		case .kills: return entry.kills
		}
	}
	
	private func chartCard(
		entries: [MatchAnalytics.PlayerRoundEntry],
		lobbyAvg: Double
	) -> some View {
		VStack(spacing: 14) {
			if !data.isMultiTeam {
				Picker("Side", selection: $sideFilter) {
					ForEach(SideFilter.allCases) { side in
						Text(side.rawValue).tag(side)
					}
				}
				.pickerStyle(.segmented)
			}
			
			if entries.isEmpty {
				Text("No round data for this filter.")
					.font(.caption)
					.foregroundStyle(.secondary)
					.frame(height: 150)
			} else {
				// Top win/loss round dashes
				HStack(spacing: 3) {
					ForEach(entries) { entry in
						Capsule()
							.fill(entry.won ? Color.valorantBlue : Color.valorantRed)
							.frame(height: 3)
					}
				}
				
				PerformanceRoundChart(
					entries: entries,
					values: entries.map(metricValue),
					lobbyAverage: lobbyAvg,
					lobbyAvgLabel: metric == .kills
						? String(format: "%.2f", lobbyAvg)
						: "\(Int(lobbyAvg.rounded()))"
				)
				.frame(height: 155)
			}
		}
		.padding(14)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
		.cardStroke(AppRadius.card, colorScheme: colorScheme)
	}
	
	private func roundsSection(entries: [MatchAnalytics.PlayerRoundEntry]) -> some View {
		let playersByID = Dictionary(uniqueKeysWithValues: data.details.players.map { ($0.id, $0) })
		return VStack(alignment: .leading, spacing: 8) {
			Text("ROUNDS")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.secondary)
				.padding(.horizontal, 4)
			
			VStack(spacing: 0) {
				ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
					let isExpanded = expandedRounds.contains(entry.roundNumber)
					
					VStack(spacing: 10) {
						Button {
							withAnimation(.easeInOut(duration: 0.2)) {
								if isExpanded {
									expandedRounds.remove(entry.roundNumber)
								} else {
									expandedRounds.insert(entry.roundNumber)
								}
							}
						} label: {
							HStack(spacing: 10) {
								Text("\(entry.roundNumber + 1)")
									.font(.subheadline.weight(.bold).monospacedDigit())
									.foregroundStyle(entry.won ? Color.valorantBlue : Color.valorantRed)
									.frame(width: 24, alignment: .leading)
								
								if data.isGauntlet, let oppTeamID = entry.opponentTeamID {
									if let mascot = oppTeamID.gauntletMascotAssetName {
										Image.bundledAsset(mascot)
											.resizable()
											.scaledToFit()
											.frame(width: 18, height: 18)
									}
									Text(oppTeamID.gauntletDisplayName ?? oppTeamID.rawID)
										.font(.caption.weight(.semibold))
										.foregroundStyle(data.relativeColor(of: oppTeamID) ?? .secondary)
										.lineLimit(1)
										.fixedSize(horizontal: true, vertical: false)
								} else {
									Group {
										if let weaponID = entry.weaponID {
											WeaponImage.killStreamIcon(weaponID)
												.scaledToFit()
												.foregroundStyle(.secondary)
										} else {
											Color.clear
										}
									}
									.frame(width: 48, height: 18)
								}
								
								HStack(spacing: 2) {
									if data.isGauntlet, !entry.killedPlayerIDs.isEmpty {
										ForEach(entry.killedPlayerIDs, id: \.self) { victimID in
											if let victim = playersByID[victimID], let agentID = victim.agentID {
												AgentImage.icon(
													agentID,
													teamID: victim.teamID,
													isOVariant: data.isGauntletOVariant(for: victim)
												)
												.frame(width: 20, height: 20)
												.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
												.clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
											}
										}
									} else {
										ForEach(Array(entry.killedAgentIDs.enumerated()), id: \.offset) { _, agentID in
											AgentImage.icon(agentID)
												.frame(width: 20, height: 20)
												.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
												.clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
										}
									}
								}
								
								Spacer(minLength: 4)
								
								Text("\(entry.kills)/\(entry.deaths)/\(entry.assists)")
									.font(.subheadline.weight(.semibold).monospacedDigit())
									.foregroundStyle(.primary)
									.lineLimit(1)
									.minimumScaleFactor(0.85)
								
								Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
									.font(.caption2.weight(.semibold))
									.foregroundStyle(.secondary)
							}
							.padding(.vertical, 12)
							.contentShape(Rectangle())
						}
						.buttonStyle(.plain)
						
						if isExpanded {
							VStack(alignment: .leading, spacing: 8) {
								HStack(spacing: 16) {
									roundDetailMetric("ACS", "\(entry.acs)")
									roundDetailMetric("Damage", "\(entry.damage)")
									roundDetailMetric("Loadout", "\(entry.loadoutValue)")
									roundDetailMetric("Spent", "\(entry.spent)")
								}
								
								HStack {
									if data.isGauntlet {
										let oppLabel = entry.opponentTeamID?.gauntletDisplayName ?? "Arena"
										Text("vs \(oppLabel) · \(entry.outcome)")
											.font(.caption)
											.foregroundStyle(.secondary)
										
										Spacer()
										
										if let hpState = analytics.gauntlet?.roundSummary(for: entry.roundNumber)?.hpState(for: focusedPlayer.teamID) {
											let hpColor: Color = hpState.delta < 0
												? Color.valorantRed
												: Color(red: Double(0.22), green: Double(0.84), blue: Double(0.56))
											HStack(spacing: 3) {
												Image(systemName: hpState.after == 0 ? "heart.slash.fill" : "heart.fill")
													.font(.system(size: 9, weight: .bold))
												Text("\(hpState.formattedTransition) HP")
													.font(.caption2.weight(.bold).monospacedDigit())
											}
											.foregroundStyle(hpColor)
										}
									} else {
										Text("\(entry.isAttack ? "Attack" : "Defense") · \(entry.outcome)")
											.font(.caption)
											.foregroundStyle(.secondary)
										
										Spacer()
										
										NavigationLink {
											RoundInfoContainer(matchData: data, roundNumber: entry.roundNumber)
										} label: {
											Label("Round Map", systemImage: "map")
												.font(.caption.weight(.semibold))
												.foregroundStyle(Color.accentColor)
										}
										.buttonStyle(.plain)
									}
								}
							}
							.padding(.bottom, 12)
						}
					}
					.padding(.horizontal, 14)
					
					if index < entries.count - 1 {
						Divider()
							.opacity(0.25)
							.padding(.leading, 14)
					}
				}
			}
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
			.cardStroke(AppRadius.card, colorScheme: colorScheme)
		}
	}
	
	private func roundDetailMetric(_ title: String, _ value: String) -> some View {
		VStack(alignment: .leading, spacing: 1) {
			Text(title)
				.font(.system(size: 10, weight: .medium))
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
								withAnimation(.easeInOut(duration: 0.2)) {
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
									
									Text(row.opponent.resolvedDisplayName(using: resolvedUsers))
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
								.opacity(0.25)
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
								withAnimation(.easeInOut(duration: 0.2)) {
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
									
									Text(site.plants == 1 ? "1 plant" : "\(site.plants) plants")
										.font(.subheadline)
										.foregroundStyle(.secondary)
									
									Spacer()
									
									VStack(alignment: .trailing, spacing: 1) {
										Text("\(Int((site.conversionRate * Double(100)).rounded()))%")
											.font(.subheadline.weight(.bold).monospacedDigit())
											.foregroundStyle(.primary)
										Text("Conversion")
											.font(.system(size: 10, weight: .medium))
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
								.opacity(0.25)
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
									.font(.system(size: 9, weight: .semibold))
									.foregroundStyle(.secondary)
							}
							.frame(minWidth: 42)
							
							VStack(spacing: 1) {
								Text("\(weapon.damage)")
									.font(.subheadline.weight(.bold).monospacedDigit())
								Text("DMG")
									.font(.system(size: 9, weight: .semibold))
									.foregroundStyle(.secondary)
							}
							.frame(minWidth: 50)
						}
						.padding(.horizontal, 14)
						.padding(.vertical, 12)
						
						if index < weapons.count - 1 {
							Divider()
								.opacity(0.25)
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
			return "Melee"
		}
		return "Weapon"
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
							.font(.system(size: 10, weight: .black).monospaced())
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
										.font(.system(size: 9, weight: .bold))
										.foregroundStyle(slot.primaryVariant.tintColor)
										.padding(.horizontal, 5)
										.padding(.vertical, 1)
										.background(slot.primaryVariant.tintColor.opacity(Double(0.15)), in: Capsule())
								}
								
								if slot.currentLevel > 0 {
									Text("Lv.\(slot.currentLevel)")
										.font(.system(size: 9, weight: .bold).monospacedDigit())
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
				Text(String(format: "%.2f K/min · Streak %d", dmSummary.killsPerMinute, dmSummary.bestKillStreak))
					.font(.caption2.weight(.semibold).monospacedDigit())
					.foregroundStyle(.secondary)
			}
			.padding(.horizontal, 4)
			
			VStack(spacing: 12) {
				HStack(alignment: .bottom, spacing: 8) {
					ForEach(buckets) { bucket in
						VStack(spacing: 4) {
							Text("\(bucket.kills)")
								.font(.system(size: 10, weight: .bold).monospacedDigit())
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
								.font(.system(size: 10, weight: .medium).monospacedDigit())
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
			case 2: title = "DOUBLE"
			case 3: title = "TRIPLE"
			case 4: title = "QUAD"
			default: title = "PENTA"
			}
			return count > 1 ? "\(title) ×\(count)" : title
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
									.fill(Color.accentColor.opacity(Double(0.75)))
									.frame(width: max(0, geo.size.width * CGFloat(midFraction)))
								RoundedRectangle(cornerRadius: 3, style: .continuous)
									.fill(Color.valorantGold)
									.frame(width: max(0, geo.size.width * CGFloat(longFraction)))
							}
						}
						.frame(height: 8)
						
						HStack {
							dmRangeLegend(color: .valorantBlue, title: "Close <15m", count: dmSummary.closeRangeKills, pct: Int((closeFraction * Double(100)).rounded()))
							Spacer()
							dmRangeLegend(color: Color.accentColor.opacity(Double(0.75)), title: "Mid 15–30m", count: dmSummary.midRangeKills, pct: Int((midFraction * Double(100)).rounded()))
							Spacer()
							dmRangeLegend(color: .valorantGold, title: "Long 30m+", count: dmSummary.longRangeKills, pct: Int((longFraction * Double(100)).rounded()))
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
									.font(.system(size: 9, weight: .semibold))
									.foregroundStyle(.secondary)
							}
							.frame(minWidth: 38)
							
							VStack(spacing: 1) {
								Text("\(Int(weapon.killSharePercent.rounded()))%")
									.font(.subheadline.weight(.bold).monospacedDigit())
								Text("SHARE")
									.font(.system(size: 9, weight: .semibold))
									.foregroundStyle(.secondary)
							}
							.frame(minWidth: 42)
							
							VStack(spacing: 1) {
								Text(weapon.avgRangeMeters.map { String(format: "%.0fm", $0) } ?? "—")
									.font(.subheadline.weight(.bold).monospacedDigit())
								Text("AVG RNG")
									.font(.system(size: 9, weight: .semibold))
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
	
	private func dmCompactMetricColumn(title: String, value: String) -> some View {
		VStack(spacing: 2) {
			Text(value)
				.font(.subheadline.weight(.bold).monospacedDigit())
			Text(title)
				.font(.system(size: 9, weight: .semibold))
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
				Text(String(format: "%.2f K/min · %d DMG/min", tdmSummary.killsPerMinute, Int(tdmSummary.damagePerMinute.rounded())))
					.font(.caption2.weight(.semibold).monospacedDigit())
					.foregroundStyle(.secondary)
			}
			.padding(.horizontal, 4)
			
			VStack(spacing: 12) {
				HStack(alignment: .bottom, spacing: 8) {
					ForEach(buckets) { bucket in
						VStack(spacing: 4) {
							Text("\(bucket.kills)")
								.font(.system(size: 10, weight: .bold).monospacedDigit())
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
								.font(.system(size: 10, weight: .medium).monospacedDigit())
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
							.foregroundStyle(Color.accentColor)
							.frame(width: 28, height: 28)
							.background(Color.accentColor.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
						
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
									.fill(Color.accentColor.opacity(Double(0.75)))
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

private struct PerformanceRoundChart: View {
	let entries: [MatchAnalytics.PlayerRoundEntry]
	let values: [Int]
	let lobbyAverage: Double
	let lobbyAvgLabel: String
	
	var body: some View {
		Canvas { context, size in
			let w = size.width
			let h = size.height
			let topPad: CGFloat = 20
			let botPad: CGFloat = 20
			let plotH = max(20, h - topPad - botPad)
			
			let maxVal = max(CGFloat(values.max() ?? 1), CGFloat(lobbyAverage), 1) * 1.1
			let minVal: CGFloat = 0
			let span = max(1, maxVal - minVal)
			
			let count = values.count
			let points: [CGPoint] = values.enumerated().map { idx, val in
				let x = count > 1 ? w * (CGFloat(idx) / CGFloat(count - 1)) : w * 0.5
				let yNorm = (CGFloat(val) - minVal) / span
				let y = topPad + plotH * (1 - yNorm)
				return CGPoint(x: max(8, min(w - 8, x)), y: y)
			}
			
			let avgYNorm = min(1, max(0, (CGFloat(lobbyAverage) - minVal) / span))
			let avgY = topPad + plotH * (1 - avgYNorm)
			
			let bestIndex = values.enumerated().max { $0.element < $1.element }?.offset
			let lowIndex = values.enumerated().min { $0.element < $1.element }?.offset
			
			var avgPath = Path()
			avgPath.move(to: CGPoint(x: 0, y: avgY))
			avgPath.addLine(to: CGPoint(x: w, y: avgY))
			context.stroke(
				avgPath,
				with: .color(Color.secondary.opacity(0.45)),
				style: StrokeStyle(lineWidth: 1, dash: [4, 4])
			)
			
			let avgResolved = context.resolve(
				Text("Ø Lobby \(lobbyAvgLabel)")
					.font(.caption2.monospacedDigit())
					.foregroundColor(.secondary)
			)
			context.draw(avgResolved, at: CGPoint(x: max(54, w - 48), y: max(10, avgY - 10)))
			
			let curvePath = Path { p in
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
			context.stroke(
				curvePath,
				with: .color(Color.accentColor),
				style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round)
			)
			
			for (idx, pt) in points.enumerated() {
				if idx == bestIndex {
					drawDiamond(in: &context, at: pt, size: 9, color: .valorantGold)
					let bestText = context.resolve(
						Text("BEST")
							.font(.system(size: 9, weight: .bold))
							.foregroundColor(.secondary)
					)
					context.draw(bestText, at: CGPoint(x: min(max(pt.x, 18), w - 18), y: max(8, pt.y - 12)))
				} else if idx == lowIndex, bestIndex != lowIndex {
					drawDiamond(in: &context, at: pt, size: 8, color: .orange)
					let lowText = context.resolve(
						Text("LOW")
							.font(.system(size: 9, weight: .bold))
							.foregroundColor(.secondary)
					)
					context.draw(lowText, at: CGPoint(x: min(max(pt.x, 16), w - 16), y: min(h - 8, pt.y + 12)))
				} else {
					let dotRect = CGRect(x: pt.x - 3, y: pt.y - 3, width: 6, height: 6)
					context.fill(Path(ellipseIn: dotRect), with: .color(Color.accentColor))
				}
			}
		}
	}
	
	private func drawDiamond(in context: inout GraphicsContext, at point: CGPoint, size: CGFloat, color: Color) {
		let half = size * 0.65
		var path = Path()
		path.move(to: CGPoint(x: point.x, y: point.y - half))
		path.addLine(to: CGPoint(x: point.x + half, y: point.y))
		path.addLine(to: CGPoint(x: point.x, y: point.y + half))
		path.addLine(to: CGPoint(x: point.x - half, y: point.y))
		path.closeSubpath()
		context.fill(path, with: .color(color))
	}
}
