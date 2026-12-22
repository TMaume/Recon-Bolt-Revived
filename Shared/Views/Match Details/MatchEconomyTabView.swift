import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct MatchEconomyTabView: View {
	let data: MatchViewData
	let analytics: MatchAnalytics
	let focusedPlayer: Player
	
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		let stats = analytics.byPlayer[focusedPlayer.id]
		
		if let econ = analytics.economyAnalytics(for: focusedPlayer.teamID) {
			let comparison = econ.playerComparisons[focusedPlayer.id]
			
			VStack(alignment: .leading, spacing: 16) {
				headerSection
				
				if let comparison {
					overviewSection(econ: econ, comparison: comparison, stats: stats)
				}
				
				MoneyPerRoundSection(
					rounds: econ.roundEntries,
					playerEntries: stats?.roundEntries ?? []
				)
				
				if let comparison {
					youVsLobbySection(comparison)
					
					buysAndResultsSection(econ: econ, comparison: comparison)
					
					if !comparison.damageForMoney.isEmpty {
						damageForMoneySection(comparison.damageForMoney)
					}
				}
			}
		} else {
			Text("Economy analysis is available in 2-team round matches.")
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.frame(maxWidth: .infinity)
				.padding(24)
				.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
				.cardStroke(AppRadius.card, colorScheme: colorScheme)
		}
	}
	
	private var headerSection: some View {
		VStack(alignment: .leading, spacing: 6) {
			Text("Economy Analysis")
				.font(.title2.bold())
			Text("Master the money game: compare your spending against the lobby, follow both teams' economy round by round, and see how every credit converted into damage and round wins.")
				.font(.subheadline)
				.foregroundStyle(.secondary)
		}
		.padding(.horizontal, 2)
	}
	
	private func overviewSection(
		econ: MatchAnalytics.EconomyAnalytics,
		comparison: MatchAnalytics.PlayerEconomyComparison,
		stats: MatchAnalytics.PlayerMatchAnalytics?
	) -> some View {
		let totalSpent = stats?.totalSpent ?? 0
		let roundCount = max(1, stats?.roundEntries.count ?? econ.roundEntries.count)
		let loadoutDelta = Int((comparison.playerAvgLoadout - comparison.otherAvgLoadout).rounded())
		let dmgDelta = Int((comparison.playerDmgPer1kSpent - comparison.otherDmgPer1kSpent).rounded())
		let spendDelta = Int((comparison.playerAvgSpend - comparison.otherAvgSpend).rounded())
		
		return VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("OVERVIEW", systemImage: "creditcard")
			
			LazyVGrid(
				columns: [
					GridItem(.flexible(), spacing: 10),
					GridItem(.flexible(), spacing: 10),
				],
				spacing: 10
			) {
				overviewTile(
					title: "Avg Loadout",
					value: "\(Int(comparison.playerAvgLoadout.rounded()).formatted())",
					detail: deltaLabel(loadoutDelta, suffix: String(localized: "vs lobby")),
					detailColor: loadoutDelta > 0 ? .valorantPositive : (loadoutDelta < 0 ? .valorantRed : .secondary)
				)
				overviewTile(
					title: "Avg Spend / Rd",
					value: "\(Int(comparison.playerAvgSpend.rounded()).formatted())",
					detail: deltaLabel(spendDelta, suffix: String(localized: "vs lobby")),
					detailColor: .secondary
				)
				overviewTile(
					title: "Dmg / 1k Spent",
					value: "\(Int(comparison.playerDmgPer1kSpent.rounded()))",
					detail: deltaLabel(dmgDelta, suffix: String(localized: "vs lobby")),
					detailColor: dmgDelta > 0 ? .valorantPositive : (dmgDelta < 0 ? .valorantRed : .secondary)
				)
				overviewTile(
					title: "Total Spent",
					value: formattedCredits(totalSpent),
					detail: roundCount == 1 ? String(localized: "1 round") : String(localized: "\(roundCount) rounds"),
					detailColor: .secondary
				)
			}
			.padding(12)
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
			.cardStroke(AppRadius.card, colorScheme: colorScheme)
		}
	}
	
	private func overviewTile(
		title: LocalizedStringKey,
		value: String,
		detail: String,
		detailColor: Color
	) -> some View {
		VStack(alignment: .leading, spacing: 3) {
			Text(title)
				.font(.caption2.weight(.semibold))
				.foregroundStyle(.secondary)
			Text(value)
				.font(.title3.weight(.bold).monospacedDigit())
				.foregroundStyle(.primary)
				.lineLimit(1)
				.minimumScaleFactor(0.8)
			Text(detail)
				.font(.caption2.weight(.medium).monospacedDigit())
				.foregroundStyle(detailColor)
				.lineLimit(1)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.padding(.horizontal, 10)
		.padding(.vertical, 8)
		.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
	}
	
	private func deltaLabel(_ delta: Int, suffix: String) -> String {
		if delta == 0 { return "0 \(suffix)" }
		return delta > 0 ? "+\(delta.formatted()) \(suffix)" : "\(delta.formatted()) \(suffix)"
	}
	
	private func formattedCredits(_ value: Int) -> String {
		if value >= 1_000 {
			return String(format: "%.1fk", Double(value) / Double(1_000))
		}
		return "\(value)"
	}
	
	private func youVsLobbySection(_ comparison: MatchAnalytics.PlayerEconomyComparison) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			Text("YOU VS. THE LOBBY")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.secondary)
				.padding(.horizontal, 4)
			
			VStack(spacing: 0) {
				CollapsibleEconomyComparisonRow(
					title: "Average Spend",
					playerValue: comparison.playerAvgSpend,
					otherValue: comparison.otherAvgSpend,
					higherIsBetter: nil
				)
				Divider().opacity(Double(0.25)).padding(.horizontal, 14)
				CollapsibleEconomyComparisonRow(
					title: "Average Loadout",
					playerValue: comparison.playerAvgLoadout,
					otherValue: comparison.otherAvgLoadout,
					higherIsBetter: true
				)
				Divider().opacity(Double(0.25)).padding(.horizontal, 14)
				CollapsibleEconomyComparisonRow(
					title: "Damage per 1,000 Spent",
					playerValue: comparison.playerDmgPer1kSpent,
					otherValue: comparison.otherDmgPer1kSpent,
					higherIsBetter: true
				)
				Divider().opacity(Double(0.25)).padding(.horizontal, 14)
				CollapsibleEconomyComparisonRow(
					title: "Died Holding",
					playerValue: comparison.playerDiedHolding,
					otherValue: comparison.otherDiedHolding,
					higherIsBetter: false
				)
			}
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
			.cardStroke(AppRadius.card, colorScheme: colorScheme)
			
			Text("Against the mean of the other 9 players.")
				.font(.caption)
				.foregroundStyle(.secondary)
				.padding(.horizontal, 4)
		}
	}
	
	private func buysAndResultsSection(
		econ: MatchAnalytics.EconomyAnalytics,
		comparison: MatchAnalytics.PlayerEconomyComparison
	) -> some View {
		let rows = comparison.playerBuyTypes.isEmpty ? econ.allyBuyTypes : comparison.playerBuyTypes
		
		return VStack(alignment: .leading, spacing: 8) {
			Text("BUYS AND RESULTS")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.secondary)
				.padding(.horizontal, 4)
			
			VStack(alignment: .leading, spacing: 14) {
				Text("Your buys")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
				
				ForEach(rows) { item in
					VStack(alignment: .leading, spacing: 6) {
						HStack {
							Text(item.type.localizedTitle)
								.font(.subheadline.weight(.semibold))
							Spacer()
							Text("\(item.wins)–\(item.losses)")
								.font(.subheadline.weight(.bold).monospacedDigit())
						}
						
						HStack(spacing: 4) {
							ForEach(Array(item.roundResults.enumerated()), id: \.offset) { _, won in
								RoundedRectangle(cornerRadius: 3, style: .continuous)
									.fill(won ? Color.accentColor : Color.clear)
									.overlay {
										if !won {
											RoundedRectangle(cornerRadius: 3, style: .continuous)
												.strokeBorder(Color.accentColor, lineWidth: 1.4)
										}
									}
									.frame(width: 11, height: 11)
							}
						}
					}
				}
				
				Divider().opacity(Double(0.25))
				
				VStack(alignment: .leading, spacing: 3) {
					HStack {
						Text("Won at a disadvantage")
							.font(.subheadline.weight(.semibold))
						Spacer()
						Text("\(econ.disadvantageWon) of \(econ.disadvantageTotal)")
							.font(.subheadline.weight(.bold).monospacedDigit())
					}
					Text("Rounds your team won with at least 1,000 credits per player less loadout than the enemy team.")
						.font(.caption)
						.foregroundStyle(.secondary)
				}
				
				VStack(alignment: .leading, spacing: 3) {
					HStack {
						Text("Lost with the advantage")
							.font(.subheadline.weight(.semibold))
						Spacer()
						Text("\(econ.advantageLost) of \(econ.advantageTotal)")
							.font(.subheadline.weight(.bold).monospacedDigit())
					}
					Text("Rounds your team lost with at least 1,000 credits per player more loadout than the enemy team.")
						.font(.caption)
						.foregroundStyle(.secondary)
				}
			}
			.padding(14)
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
			.cardStroke(AppRadius.card, colorScheme: colorScheme)
		}
	}
	
	private func damageForMoneySection(_ rows: [MatchAnalytics.DamageForMoneyRow]) -> some View {
		let maxVal = max(Double(1), rows.flatMap { [$0.playerDmgPer1k, $0.lobbyDmgPer1k] }.max() ?? Double(1))
		
		return VStack(alignment: .leading, spacing: 8) {
			Text("DAMAGE FOR THE MONEY")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.secondary)
				.padding(.horizontal, 4)
			
			VStack(alignment: .leading, spacing: 14) {
				ForEach(rows) { row in
					let playerFrac = min(Double(1), max(Double(0), row.playerDmgPer1k / maxVal))
					let lobbyFrac = min(Double(1), max(Double(0), row.lobbyDmgPer1k / maxVal))
					
					HStack(spacing: 12) {
						Text(row.type.localizedTitle)
							.font(.subheadline.weight(.medium))
							.frame(width: 74, alignment: .leading)
						
						GeometryReader { geo in
							let w = geo.size.width
							ZStack(alignment: .leading) {
								if playerFrac > Double(0) {
									RoundedRectangle(cornerRadius: 4, style: .continuous)
										.fill(Color.accentColor)
										.frame(width: max(6, w * CGFloat(playerFrac)), height: 14)
								}
								
								RoundedRectangle(cornerRadius: 1, style: .continuous)
									.fill(Color.primary)
									.frame(width: 2.5, height: 20)
									.offset(x: max(0, min(w - 2.5, w * CGFloat(lobbyFrac) - 1.25)))
							}
							.frame(height: 20)
						}
						.frame(height: 20)
						
						VStack(alignment: .trailing, spacing: 1) {
							Text("\(Int(row.playerDmgPer1k.rounded()))")
								.font(.subheadline.bold().monospacedDigit())
							Text("Lobby \(Int(row.lobbyDmgPer1k.rounded()))")
								.font(.caption2.monospacedDigit())
								.foregroundStyle(.secondary)
						}
						.frame(width: 66, alignment: .trailing)
					}
				}
				
				HStack(spacing: 14) {
					HStack(spacing: 5) {
						RoundedRectangle(cornerRadius: 2, style: .continuous)
							.fill(Color.accentColor)
							.frame(width: 10, height: 10)
						Text("You")
					}
					HStack(spacing: 5) {
						RoundedRectangle(cornerRadius: 1, style: .continuous)
							.fill(Color.primary)
							.frame(width: 2.5, height: 10)
						Text("Lobby on the same buy")
					}
				}
				.font(.caption)
				.foregroundStyle(.secondary)
				.padding(.top, 2)
			}
			.padding(14)
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
			.cardStroke(AppRadius.card, colorScheme: colorScheme)
			
			Text("Damage you dealt to enemies per 1,000 credits of loadout you carried, by your buy type.")
				.font(.caption)
				.foregroundStyle(.secondary)
				.padding(.horizontal, 4)
		}
	}
}

// MARK: - Money Per Round & Round Inspector (Isolated State)

private struct MoneyPerRoundSection: View {
	let rounds: [MatchAnalytics.RoundTeamEconomy]
	let playerEntries: [MatchAnalytics.PlayerRoundEntry]
	
	@Environment(\.colorScheme) private var colorScheme
	@State private var selectedIndex: Int = 0
	
	private var byRound: [Int: MatchAnalytics.PlayerRoundEntry] {
		Dictionary(uniqueKeysWithValues: playerEntries.map { ($0.roundNumber, $0) })
	}
	
	var body: some View {
		let safeIndex = min(max(0, selectedIndex), max(0, rounds.count - 1))
		let selectedRound = rounds.isEmpty ? nil : rounds[safeIndex]
		let maxPerPlayer = max(
			1_000,
			rounds.flatMap { [$0.allyAvgLoadout + $0.allyAvgBank, $0.enemyAvgLoadout + $0.enemyAvgBank] }.max() ?? 9_000
		)
		let chartCeiling = max(9_000, ((maxPerPlayer + 999) / 1_000) * 1_000)
		
		VStack(alignment: .leading, spacing: 12) {
			VStack(alignment: .leading, spacing: 8) {
				Text("MONEY PER ROUND")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
					.padding(.horizontal, 4)
				
				VStack(alignment: .leading, spacing: 10) {
					legendRow
					
					Text("\(chartCeiling / 1_000)k")
						.font(.caption2.monospacedDigit())
						.foregroundStyle(.secondary)
					
					divergingBarsChart(maxCeiling: chartCeiling, selectedIndex: safeIndex)
					
					Text("\(chartCeiling / 1_000)k")
						.font(.caption2.monospacedDigit())
						.foregroundStyle(.secondary)
					
					roundSelectorStrip(selectedIndex: safeIndex)
				}
				.padding(14)
				.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
				.cardStroke(AppRadius.card, colorScheme: colorScheme)
			}
			
			if let selectedRound {
				selectedRoundCard(round: selectedRound, index: safeIndex)
			}
		}
	}
	
	private var legendRow: some View {
		VStack(alignment: .leading, spacing: 4) {
			HStack(spacing: 14) {
				legendSwatch(color: .valorantBlue, title: "Your team, above")
				legendSwatch(color: .valorantRed, title: "Enemy team, below")
			}
			HStack(spacing: 14) {
				legendSwatch(color: Color.secondary.opacity(Double(0.75)), title: "Loadout")
				legendSwatch(color: Color.secondary.opacity(Double(0.32)), title: "Bank")
				Text("per player")
					.foregroundStyle(.secondary)
			}
		}
		.font(.caption)
	}
	
	private func legendSwatch(color: Color, title: LocalizedStringKey) -> some View {
		HStack(spacing: 5) {
			RoundedRectangle(cornerRadius: 2.5, style: .continuous)
				.fill(color)
				.frame(width: 10, height: 10)
			Text(title)
				.foregroundStyle(.secondary)
		}
	}
	
	private func divergingBarsChart(maxCeiling: Int, selectedIndex: Int) -> some View {
		let halfH: CGFloat = 68
		
		return ScrollView(.horizontal, showsIndicators: false) {
			ZStack(alignment: .center) {
				Rectangle()
					.fill(Color.secondary.opacity(Double(0.25)))
					.frame(height: 1)
				
				HStack(alignment: .center, spacing: 4) {
					ForEach(Array(rounds.enumerated()), id: \.element.id) { idx, r in
						let isSelected = (idx == selectedIndex)
						let allyLoadH = halfH * CGFloat(r.allyAvgLoadout) / CGFloat(maxCeiling)
						let allyBankH = halfH * CGFloat(r.allyAvgBank) / CGFloat(maxCeiling)
						let enemyLoadH = halfH * CGFloat(r.enemyAvgLoadout) / CGFloat(maxCeiling)
						let enemyBankH = halfH * CGFloat(r.enemyAvgBank) / CGFloat(maxCeiling)
						
						Button {
							withAnimation(.easeInOut(duration: Double(0.15))) {
								self.selectedIndex = idx
							}
						} label: {
							VStack(spacing: 0) {
								// Ally (above)
								VStack(spacing: 0) {
									Spacer(minLength: 0)
									if allyBankH > 0 {
										RoundedRectangle(cornerRadius: 2, style: .continuous)
											.fill(Color.valorantBlue.opacity(Double(0.35)))
											.frame(height: allyBankH)
									}
									if allyLoadH > 0 {
										RoundedRectangle(cornerRadius: 2, style: .continuous)
											.fill(Color.valorantBlue)
											.frame(height: max(2, allyLoadH))
									}
								}
								.frame(height: halfH)
								
								// Enemy (below)
								VStack(spacing: 0) {
									if enemyLoadH > 0 {
										RoundedRectangle(cornerRadius: 2, style: .continuous)
											.fill(Color.valorantRed)
											.frame(height: max(2, enemyLoadH))
									}
									if enemyBankH > 0 {
										RoundedRectangle(cornerRadius: 2, style: .continuous)
											.fill(Color.valorantRed.opacity(Double(0.35)))
											.frame(height: enemyBankH)
									}
									Spacer(minLength: 0)
								}
								.frame(height: halfH)
							}
							.frame(width: 18, height: halfH * 2)
							.padding(.horizontal, 2)
							.background(
								isSelected
									? Color.primary.opacity(Double(0.09))
									: Color.clear,
								in: RoundedRectangle(cornerRadius: 4, style: .continuous)
							)
						}
						.buttonStyle(.plain)
					}
				}
			}
			.frame(height: halfH * 2)
		}
	}
	
	private func roundSelectorStrip(selectedIndex: Int) -> some View {
		ScrollView(.horizontal, showsIndicators: false) {
			HStack(spacing: 4) {
				ForEach(Array(rounds.enumerated()), id: \.element.id) { idx, r in
					let isSelected = (idx == selectedIndex)
					Button {
						withAnimation(.easeInOut(duration: Double(0.15))) {
							self.selectedIndex = idx
						}
					} label: {
						VStack(spacing: 3) {
							RoundedRectangle(cornerRadius: 3, style: .continuous)
								.fill(r.allyWon ? Color.valorantBlue : Color.clear)
								.overlay {
									RoundedRectangle(cornerRadius: 3, style: .continuous)
										.strokeBorder(
											isSelected ? Color.primary : (r.allyWon ? Color.valorantBlue : Color.valorantRed),
											lineWidth: isSelected ? 2 : 1.2
										)
								}
								.frame(width: 22, height: 12)
							
							Text("\(r.roundNumber + 1)")
								.font(.caption2.monospacedDigit())
								.foregroundStyle(isSelected ? .primary : .secondary)
						}
					}
					.buttonStyle(.plain)
				}
			}
		}
	}
	
	private func selectedRoundCard(round: MatchAnalytics.RoundTeamEconomy, index: Int) -> some View {
		let myEntry = byRound[round.roundNumber]
		let myBuyType = myEntry.map {
			classifyPersonalBuy(roundNumber: round.roundNumber, loadout: $0.loadoutValue, spent: $0.spent)
		}
		let diff = round.allyAvgLoadout - round.enemyAvgLoadout
		
		return VStack(alignment: .leading, spacing: 12) {
			HStack(spacing: 8) {
				Text("Round \(round.roundNumber + 1)")
					.font(.headline)
				
				Text(round.allyWon ? LocalizedStringKey("Won") : LocalizedStringKey("Lost"))
					.font(.caption.weight(.bold))
					.foregroundStyle(round.allyWon ? Color.valorantBlue : Color.valorantRed)
					.padding(.horizontal, 8)
					.padding(.vertical, 2)
					.overlay {
						Capsule()
							.strokeBorder(round.allyWon ? Color.valorantBlue : Color.valorantRed, lineWidth: 1.2)
					}
				
				Spacer()
				
				HStack(spacing: 16) {
					Button {
						withAnimation(.easeInOut(duration: Double(0.15))) {
							selectedIndex = max(0, index - 1)
						}
					} label: {
						Image(systemName: "chevron.left")
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(index > 0 ? Color.accentColor : Color.secondary.opacity(Double(0.4)))
					}
					.disabled(index <= 0)
					.buttonStyle(.plain)
					
					Button {
						withAnimation(.easeInOut(duration: Double(0.15))) {
							selectedIndex = min(rounds.count - 1, index + 1)
						}
					} label: {
						Image(systemName: "chevron.right")
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(index < rounds.count - 1 ? Color.accentColor : Color.secondary.opacity(Double(0.4)))
					}
					.disabled(index >= rounds.count - 1)
					.buttonStyle(.plain)
				}
			}
			
			HStack(spacing: 6) {
				Text(round.allyAttacking ? LocalizedStringKey("Attack") : LocalizedStringKey("Defense"))
				if !round.outcome.isEmpty {
					Text("·")
					Text(LocalizedStringKey(round.outcome))
				}
			}
			.font(.caption)
			.foregroundStyle(.secondary)
			
			if let myEntry {
				VStack(alignment: .leading, spacing: 6) {
					Text("Your buy")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.secondary)
					
					if let myBuyType {
						Text(myBuyType.localizedTitle)
							.font(.subheadline.weight(.semibold))
					}
					
					roundDetailRow(label: "Spent", value: "\(myEntry.spent.formatted())")
					roundDetailRow(label: "Loadout", value: "\(myEntry.loadoutValue.formatted())")
					roundDetailRow(label: "Bank", value: "\(myEntry.remaining.formatted())")
				}
				
				Divider().opacity(Double(0.25))
			}
			
			VStack(alignment: .leading, spacing: 6) {
				Text("Teams, per player")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
				
				HStack {
					Text("Your Team")
						.font(.subheadline)
						.foregroundStyle(Color.valorantBlue)
					Spacer()
					Text(round.allyBuyType.localizedTitle)
						.font(.subheadline)
						.foregroundStyle(.secondary)
					Text("\(round.allyAvgLoadout.formatted())")
						.font(.subheadline.bold().monospacedDigit())
						.frame(width: 58, alignment: .trailing)
				}
				
				HStack {
					Text("Enemy Team")
						.font(.subheadline)
						.foregroundStyle(Color.valorantRed)
					Spacer()
					Text(round.enemyBuyType.localizedTitle)
						.font(.subheadline)
						.foregroundStyle(.secondary)
					Text("\(round.enemyAvgLoadout.formatted())")
						.font(.subheadline.bold().monospacedDigit())
						.frame(width: 58, alignment: .trailing)
				}
				
				HStack {
					Text("Loadout difference")
						.font(.subheadline)
						.foregroundStyle(.secondary)
					Spacer()
					Text(diff >= 0 ? "+\(diff.formatted())" : "\(diff.formatted())")
						.font(.subheadline.bold().monospacedDigit())
						.foregroundStyle(diff > 0 ? Color.valorantPositive : diff < 0 ? Color.valorantRed : .primary)
				}
			}
		}
		.padding(14)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
		.cardStroke(AppRadius.card, colorScheme: colorScheme)
	}
	
	private func roundDetailRow(label: LocalizedStringKey, value: String) -> some View {
		HStack {
			Text(label)
				.font(.subheadline)
				.foregroundStyle(.secondary)
			Spacer()
			Text(value)
				.font(.subheadline.bold().monospacedDigit())
		}
	}
	
	private func classifyPersonalBuy(roundNumber: Int, loadout: Int, spent: Int) -> MatchAnalytics.BuyType {
		if roundNumber == 0 || roundNumber == 12 { return .pistol }
		if (roundNumber == 2 || roundNumber == 14), spent < 1_500, loadout >= 1_500 { return .bonus }
		if loadout < 1_800 { return .eco }
		if loadout < 3_600 { return .semiBuy }
		return .fullBuy
	}
}

// MARK: - Collapsible You vs. Lobby Row

private struct CollapsibleEconomyComparisonRow: View {
	let title: LocalizedStringKey
	let playerValue: Double
	let otherValue: Double
	let higherIsBetter: Bool?
	
	@State private var isExpanded = false
	
	var body: some View {
		let delta = Int((playerValue - otherValue).rounded())
		let absDelta = abs(delta)
		let isPositive: Bool? = {
			guard let higherIsBetter, delta != 0 else { return nil }
			return higherIsBetter ? (delta > 0) : (delta < 0)
		}()
		
		VStack(alignment: .leading, spacing: 8) {
			Button {
				withAnimation(.easeInOut(duration: Double(0.18))) {
					isExpanded.toggle()
				}
			} label: {
				HStack(spacing: 10) {
					Text(title)
						.font(.subheadline.weight(.medium))
						.foregroundStyle(.primary)
					
					Spacer()
					
					VStack(alignment: .trailing, spacing: 1) {
						Text("\(Int(playerValue.rounded()).formatted())")
							.font(.subheadline.bold().monospacedDigit())
							.foregroundStyle(.primary)
						
						HStack(spacing: 2) {
							if delta != 0 {
								Image(systemName: delta > 0 ? "arrow.up" : "arrow.down")
									.font(.caption2.weight(.bold))
							}
							Text("\(absDelta.formatted())")
								.font(.caption2.monospacedDigit())
						}
						.foregroundStyle(
							isPositive == true ? Color.valorantPositive :
							isPositive == false ? Color.valorantRed :
							Color.secondary
						)
					}
					
					Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.secondary)
				}
				.contentShape(Rectangle())
			}
			.buttonStyle(.plain)
			
			if isExpanded {
				HStack {
					Text("You: \(Int(playerValue.rounded()).formatted())")
					Spacer()
					Text("Other 9 avg: \(Int(otherValue.rounded()).formatted())")
				}
				.font(.caption.monospacedDigit())
				.foregroundStyle(.secondary)
				.padding(.top, 2)
			}
		}
		.padding(.horizontal, 14)
		.padding(.vertical, 12)
	}
}
