import ReconBoltWidgetCore
import SwiftUI
import Algorithms
import Charts
import ValorantAPI

@available(iOS 16.0, *)
struct KDRatioView: View {
	var statistics: Statistics
	
	private enum Tab: String, CaseIterable, Identifiable {
		case agents = "Agents"
		case maps = "Maps"
		case weapons = "Weapons"
		case teammates = "Teammates"
		case bestMatches = "Best Matches"
		var id: String { rawValue }
		
		var localizedName: String {
			switch self {
			case .agents: return String(localized: "Agents")
			case .maps: return String(localized: "Maps")
			case .weapons: return String(localized: "Weapons")
			case .teammates: return String(localized: "Teammates")
			case .bestMatches: return String(localized: "Best Matches")
			}
		}
	}
	
	private enum TimelineMetric: String, CaseIterable, Identifiable {
		case kd = "K/D"
		case kad = "KAD"
		var id: String { rawValue }
		
		var localizedName: String {
			switch self {
			case .kd: return String(localized: "K/D")
			case .kad: return String(localized: "KAD")
			}
		}
	}
	
	private struct CachedBreakdowns {
		var byAgent: [(key: Agent.ID, value: Statistics.KDRatio.CombatTally)] = []
		var byMap: [(key: MapID, value: Statistics.KDRatio.CombatTally)] = []
		var byWeapon: [(key: Weapon.ID, value: Statistics.KDRatio.WeaponTally)] = []
		var byPremade: [(key: User.ID, value: Statistics.KDRatio.CombatTally)] = []
		var topMatches: [Statistics.KDRatio.MatchEntry] = []
	}
	
	@State private var activeTab: Tab = .agents
	@State private var timelineMetric: TimelineMetric = .kd
	@State private var showAllBestMatches = false
	@State private var cached = CachedBreakdowns()
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	private var kdStats: Statistics.KDRatio { statistics.kdRatio }
	
	private var availableTabs: [Tab] {
		var tabs: [Tab] = []
		if !cached.byAgent.isEmpty { tabs.append(.agents) }
		if !cached.byMap.isEmpty { tabs.append(.maps) }
		if !cached.byWeapon.isEmpty { tabs.append(.weapons) }
		if !cached.byPremade.isEmpty { tabs.append(.teammates) }
		tabs.append(.bestMatches)
		return tabs
	}
	
	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 18) {
				timelineSection
				
				ReconSegmentedBar(
					options: availableTabs,
					selection: $activeTab,
					isScrollable: true,
					label: { $0.localizedName }
				)
				
				Group {
					switch activeTab {
					case .agents:
						byAgentSection
					case .maps:
						byMapSection
					case .weapons:
						if !cached.byWeapon.isEmpty {
							byWeaponSection
						}
					case .teammates:
						byPremadeSection
					case .bestMatches:
						bestMatchesSection
					}
				}
				.transaction { $0.animation = nil }
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Kill Death Ratio")
		.navigationBarTitleDisplayMode(.inline)
		.onAppear {
			recomputeBreakdowns()
		}
		.task(id: statistics.matches.count) {
			recomputeBreakdowns()
		}
	}
	
	private func recomputeBreakdowns() {
		cached = CachedBreakdowns(
			byAgent: kdStats.byAgent.sorted { $0.value.matches > $1.value.matches },
			byMap: kdStats.byMap.sorted { $0.value.matches > $1.value.matches },
			byWeapon: Array(kdStats.byWeapon.sorted { $0.value.kills > $1.value.kills }.prefix(12)),
			byPremade: Array(kdStats.byPremade.sorted { $0.value.matches > $1.value.matches }.prefix(8)),
			topMatches: kdStats.byMatch.sorted { lhs, rhs in
				if lhs.kd != rhs.kd { return lhs.kd > rhs.kd }
				return lhs.kills > rhs.kills
			}
		)
		if !availableTabs.contains(activeTab), let first = availableTabs.first {
			activeTab = first
		}
	}
	
	// MARK: - Sections
	
	private var timelineSection: some View {
		VStack(alignment: .leading, spacing: 8) {
			HStack {
				Text("PERFORMANCE TIMELINE")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
				Spacer()
				Picker("Metric", selection: $timelineMetric) {
					ForEach(TimelineMetric.allCases) { metric in
						Text(metric.localizedName).tag(metric)
					}
				}
				.pickerStyle(.segmented)
				.frame(width: 130)
			}
			.padding(.horizontal, 4)
			
			VStack(alignment: .leading, spacing: 10) {
				if kdStats.byMatch.isEmpty {
					Text("No match combat data available.")
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.padding(20)
				} else {
					let entries = kdStats.byMatch
					Chart {
						RuleMark(y: .value("Break-even", Double(1.0)))
							.foregroundStyle(.secondary.opacity(Double(0.45)))
							.lineStyle(.init(lineWidth: 1, dash: [4, 3]))
						
						ForEach(entries.indexed(), id: \.element.id) { index, entry in
							let val = timelineMetric == .kd ? entry.kd : entry.kad
							LineMark(
								x: .value("Match", index + 1),
								y: .value(timelineMetric.localizedName, val)
							)
							.foregroundStyle(Color.accentColor)
							.interpolationMethod(.monotone)
							
							AreaMark(
								x: .value("Match", index + 1),
								y: .value(timelineMetric.localizedName, val)
							)
							.foregroundStyle(
								LinearGradient(
									colors: [Color.accentColor.opacity(Double(0.28)), Color.accentColor.opacity(Double(0.02))],
									startPoint: .top,
									endPoint: .bottom
								)
							)
							.interpolationMethod(.monotone)
						}
					}
					.frame(height: 170)
					.chartYAxis {
						AxisMarks(position: .leading)
					}
					.chartXAxis(.hidden)
					
					HStack {
						Label("Overall K/D: \(String(format: "%.2f", statistics.overview.kdRatio))", systemImage: "scope")
						Spacer()
						Text("KAD: \(String(format: "%.2f", statistics.overview.kadRatio))")
					}
					.font(.caption.monospacedDigit())
					.foregroundStyle(.secondary)
				}
			}
			.padding(14)
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
			.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
	
	@ViewBuilder
	private var byAgentSection: some View {
		let rows = cached.byAgent
		if !rows.isEmpty {
			VStack(alignment: .leading, spacing: 8) {
				Text("BY AGENT")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
					.padding(.horizontal, 4)
				
				LazyVStack(spacing: 0) {
					ForEach(rows.indexed(), id: \.element.key) { index, item in
						HStack(spacing: 10) {
							AgentImage.icon(item.key, teamID: nil)
								.frame(width: 34, height: 34)
								.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
								.clipShape(RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
							
							VStack(alignment: .leading, spacing: 2) {
								AgentLabel(agent: item.key)
									.font(.subheadline.weight(.semibold))
								Group {
									if item.value.matches == 1 {
										Text("1 match · \(Int(item.value.winRate.rounded()))% WR")
									} else {
										Text("\(item.value.matches) matches · \(Int(item.value.winRate.rounded()))% WR")
									}
								}
								.font(.caption.monospacedDigit())
								.foregroundStyle(.secondary)
							}
							
							Spacer()
							
							VStack(alignment: .trailing, spacing: 2) {
								Text(String(format: "%.2f K/D", item.value.kd))
									.font(.subheadline.weight(.bold).monospacedDigit())
									.foregroundStyle(item.value.kd >= Double(1.0) ? Color.valorantBlue : Color.valorantRed)
								Text("ACS \(item.value.acs) · HS \(Int(item.value.hsPercent.rounded()))%")
									.font(.caption2.monospacedDigit())
									.foregroundStyle(.secondary)
							}
						}
						.padding(14)
						
						if index < rows.endIndex - 1 {
							Divider().opacity(Double(0.22)).padding(.leading, 58)
						}
					}
				}
				.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
				.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
			}
		}
	}
	
	@ViewBuilder
	private var byMapSection: some View {
		let rows = cached.byMap
		if !rows.isEmpty {
			VStack(alignment: .leading, spacing: 8) {
				Text("BY MAP")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
					.padding(.horizontal, 4)
				
				LazyVStack(spacing: 0) {
					ForEach(rows.indexed(), id: \.element.key) { index, item in
						HStack(spacing: 10) {
							MapImage.splash(item.key, bucket: .icon)
								.aspectRatio(contentMode: .fill)
								.frame(width: 44, height: 30)
								.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
							
							VStack(alignment: .leading, spacing: 2) {
								Text(assets?.maps[item.key]?.displayName ?? item.key.rawValue)
									.font(.subheadline.weight(.semibold))
								Text("\(item.value.wins)W – \(item.value.losses)L · \(Int(item.value.winRate.rounded()))%")
									.font(.caption.monospacedDigit())
									.foregroundStyle(.secondary)
							}
							
							Spacer()
							
							VStack(alignment: .trailing, spacing: 2) {
								Text(String(format: "%.2f K/D", item.value.kd))
									.font(.subheadline.weight(.bold).monospacedDigit())
									.foregroundStyle(item.value.kd >= Double(1.0) ? Color.valorantBlue : Color.valorantRed)
								Text("ADR \(item.value.adr) · KAD \(String(format: "%.2f", item.value.kad))")
									.font(.caption2.monospacedDigit())
									.foregroundStyle(.secondary)
							}
						}
						.padding(14)
						
						if index < rows.endIndex - 1 {
							Divider().opacity(Double(0.22)).padding(.leading, 68)
						}
					}
				}
				.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
				.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
			}
		}
	}
	
	@ViewBuilder
	private var byWeaponSection: some View {
		let rows = cached.byWeapon
		VStack(alignment: .leading, spacing: 8) {
			Text("BY WEAPON")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.secondary)
				.padding(.horizontal, 4)
			
			LazyVStack(spacing: 0) {
				ForEach(rows.indexed(), id: \.element.key) { index, item in
					HStack(spacing: 12) {
						WeaponImage.killStreamIcon(item.key)
							.scaledToFit()
							.foregroundStyle(.secondary)
							.frame(width: 52, height: 20)
						
						Stats.WeaponLabel(weapon: item.key)
							.font(.subheadline.weight(.semibold))
						
						Spacer()
						
						VStack(alignment: .trailing, spacing: 2) {
							Text("\(item.value.kills) kills")
								.font(.subheadline.weight(.bold).monospacedDigit())
							Text("HS \(Int(item.value.hsPercent.rounded()))% · \(item.value.damage) dmg")
								.font(.caption2.monospacedDigit())
								.foregroundStyle(.secondary)
						}
					}
					.padding(14)
					
					if index < rows.endIndex - 1 {
						Divider().opacity(Double(0.22)).padding(.leading, 14)
					}
				}
			}
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
			.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
	
	@ViewBuilder
	private var byPremadeSection: some View {
		let rows = cached.byPremade
		VStack(alignment: .leading, spacing: 8) {
			Text("BY PREMADE TEAMMATE")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.secondary)
				.padding(.horizontal, 4)
			
			if rows.isEmpty {
				Text("No games played with premade teammates.")
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.padding(16)
					.frame(maxWidth: .infinity, alignment: .leading)
					.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
					.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
			} else {
				LazyVStack(spacing: 0) {
					ForEach(rows.indexed(), id: \.element.key) { index, item in
						HStack {
							UserLabel(userID: item.key)
								.font(.subheadline.weight(.semibold))
							Spacer()
							VStack(alignment: .trailing, spacing: 2) {
								Text("\(item.value.matches) games · \(Int(item.value.winRate.rounded()))% WR")
									.font(.caption.weight(.semibold).monospacedDigit())
								Text(String(format: "%.2f K/D", item.value.kd))
									.font(.caption2.monospacedDigit())
									.foregroundStyle(.secondary)
							}
						}
						.padding(14)
						
						if index < rows.endIndex - 1 {
							Divider().opacity(Double(0.22)).padding(.leading, 14)
						}
					}
				}
				.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
				.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
			}
		}
	}
	
	@ViewBuilder
	private var bestMatchesSection: some View {
		let topMatches = cached.topMatches
		if !topMatches.isEmpty {
			let limit = showAllBestMatches ? min(topMatches.count, 30) : 8
			let visible = topMatches.prefix(limit)
			
			VStack(alignment: .leading, spacing: 8) {
				Text("YOUR BEST MATCHES")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
					.padding(.horizontal, 4)
				
				LazyVStack(spacing: 0) {
					ForEach(visible.indexed(), id: \.element.id) { index, entry in
						NavigationLink {
							MatchDetailsContainer(matchID: entry.id, userID: statistics.subjectID(for: entry.id))
						} label: {
							HStack(spacing: 10) {
								if let agentID = entry.agentID {
									AgentImage.icon(agentID, teamID: nil)
										.frame(width: 32, height: 32)
										.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
										.clipShape(RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
								}
								
								VStack(alignment: .leading, spacing: 2) {
									Text(assets?.maps[entry.mapID]?.displayName ?? entry.mapID.rawValue)
										.font(.subheadline.weight(.semibold))
										.foregroundStyle(.primary)
									Text(entry.startTime.formatted(date: .abbreviated, time: .shortened))
										.font(.caption.monospacedDigit())
										.foregroundStyle(.secondary)
								}
								
								Spacer()
								
								VStack(alignment: .trailing, spacing: 2) {
									Text(String(format: "%.2f K/D", entry.kd))
										.font(.subheadline.weight(.bold).monospacedDigit())
										.foregroundStyle(entry.kd >= Double(1.0) ? Color.valorantBlue : Color.valorantRed)
									Text("\(entry.kills)/\(entry.deaths)/\(entry.assists) · \(entry.acs) ACS")
										.font(.caption2.monospacedDigit())
										.foregroundStyle(.secondary)
								}
								
								Image(systemName: "chevron.right")
									.font(.caption2.weight(.semibold))
									.foregroundStyle(.secondary)
							}
							.padding(14)
							.contentShape(Rectangle())
						}
						.buttonStyle(.tactileRow)
						
						if index < visible.endIndex - 1 || topMatches.count > limit {
							Divider().opacity(Double(0.22)).padding(.leading, 56)
						}
					}
					
					if topMatches.count > 8 {
						Button {
							withAnimation(.easeInOut(duration: Double(0.2))) {
								showAllBestMatches.toggle()
							}
						} label: {
							HStack {
								Text(showAllBestMatches ? String(localized: "Show Top 8") : String(localized: "Show All \(min(topMatches.count, 30))"))
									.font(.subheadline.weight(.semibold))
									.foregroundStyle(Color.accentColor)
								Spacer()
								Image(systemName: showAllBestMatches ? "chevron.up" : "chevron.down")
									.font(.caption.weight(.semibold))
									.foregroundStyle(.secondary)
							}
							.padding(14)
							.contentShape(Rectangle())
						}
						.buttonStyle(.tactileRow)
					}
				}
				.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
				.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
			}
		}
	}
	
	// MARK: - Overview Preview
	
	static func overview(statistics: Statistics) -> some View {
		let entries = statistics.kdRatio.byMatch
		return Group {
			if entries.isEmpty {
				Text("Not enough data!")
					.font(.caption)
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity, minHeight: 80)
			} else {
				let plotted = entries.count == 1 ? [entries[0], entries[0]] : entries
				Chart {
					RuleMark(y: .value("Break-even", Double(1.0)))
						.foregroundStyle(.secondary.opacity(Double(0.4)))
						.lineStyle(.init(lineWidth: 1, dash: [3, 3]))
					
					ForEach(plotted.indexed(), id: \.index) { index, entry in
						LineMark(
							x: .value("Match", index),
							y: .value("K/D", entry.kd)
						)
						.foregroundStyle(Color.accentColor)
						.interpolationMethod(.monotone)
						
						AreaMark(
							x: .value("Match", index),
							y: .value("K/D", entry.kd)
						)
						.foregroundStyle(
							LinearGradient(
								colors: [Color.accentColor.opacity(Double(0.26)), Color.accentColor.opacity(Double(0.02))],
								startPoint: .top,
								endPoint: .bottom
							)
						)
						.interpolationMethod(.monotone)
					}
				}
				.frame(height: 110)
			}
		}
	}
}
