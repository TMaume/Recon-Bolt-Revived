import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

// MARK: - Slide 0: Overview, Persona & Badges

struct ActWrappedOverviewSlide: View {
	let report: ActWrappedReport
	let user: User?
	let identity: Player.Identity?
	let tone: ActWrappedTone
	@AppStorage(AppSettings.PrivacyKeys.streamerMode) private var streamerMode = false

	var body: some View {
		ScrollView(showsIndicators: false) {
			VStack(alignment: .leading, spacing: 16) {
				heroCardBanner

				VStack(alignment: .leading, spacing: 4) {
					wrappedSectionLabel("Time in Action")

					HStack(alignment: .firstTextBaseline, spacing: 8) {
						Text(String(format: "%.1f", report.totalHours))
							.font(.system(size: 56, weight: .black, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(.white)
						Text("HOURS")
							.font(.title3.weight(.black))
							.foregroundStyle(.white.opacity(Double(0.6)))
					}

					Text("Across \(report.totalMatches) matches and \(report.totalRounds.formatted()) rounds played.")
						.font(.subheadline)
						.foregroundStyle(.white.opacity(Double(0.74)))
				}

				HStack(spacing: 10) {
					wrappedStatChip(title: "RECORD", value: "\(report.wins)W–\(report.losses)L", tint: .white)
					wrappedStatChip(
						title: "WIN RATE",
						value: String(format: "%.1f%%", report.winRate),
						tint: report.winRate >= Double(50) ? Color.valorantPositive : Color.valorantRed
					)
					wrappedStatChip(
						title: "K/D",
						value: String(format: "%.2f", report.kd),
						tint: report.kd >= Double(1) ? Color.valorantGold : .white
					)
				}

				personaCard

				if report.isMergedAccounts && report.chronotype.accountBreakdown.count > 1 {
					multiAccountCard
				}

				if !report.badges.isEmpty {
					badgesSection
				}
			}
			.padding(.horizontal, 20)
			.padding(.vertical, 12)
		}
	}

	private var heroCardBanner: some View {
		ZStack(alignment: .bottomLeading) {
			Color.white.opacity(Double(0.06))
				.frame(height: 120)
				.overlay {
					if let cardID = identity?.cardID {
						PlayerCardImage.wide(cardID)
							.scaledToFill()
					}
				}
				.clipped()
				.overlay {
					LinearGradient(
						colors: [.black.opacity(Double(0.15)), .black.opacity(Double(0.88))],
						startPoint: .top,
						endPoint: .bottom
					)
				}

			VStack(alignment: .leading, spacing: 3) {
				HStack(spacing: 6) {
					Text(report.actTitle.uppercased())
						.font(.system(size: 11, weight: .black))
						.tracking(1.3)
						.foregroundStyle(.tint)
					if report.isMergedAccounts {
						Text("MERGED")
							.font(.system(size: 9, weight: .black))
							.foregroundStyle(.black)
							.padding(.horizontal, 6)
							.padding(.vertical, 2)
							.background(Color.valorantGold, in: Capsule())
					}
				}
				if let user {
					Text(streamerMode ? "•••••#••••" : "\(user.gameName)#\(user.tagLine)")
						.font(.title3.weight(.black))
						.foregroundStyle(.white)
				}
				if let ep = report.episodeSubtitle {
					Text(ep)
						.font(.caption.weight(.semibold))
						.foregroundStyle(.white.opacity(Double(0.68)))
				}
			}
			.padding(14)
		}
		.clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: 18, style: .continuous)
				.strokeBorder(.white.opacity(Double(0.14)), lineWidth: 1)
		}
	}

	private var personaCard: some View {
		let tint = wrappedTintColor(report.persona.tintName)
		return wrappedCard {
			HStack(spacing: 12) {
				Image(systemName: report.persona.icon)
					.font(.title2.weight(.bold))
					.foregroundStyle(tint)
					.frame(width: 46, height: 46)
					.background(tint.opacity(Double(0.18)), in: RoundedRectangle(cornerRadius: 12, style: .continuous))

				VStack(alignment: .leading, spacing: 3) {
					Text("YOUR ACT PERSONA")
						.font(.system(size: 10, weight: .black))
						.tracking(1.1)
						.foregroundStyle(tint)
					Text(report.persona.title)
						.font(.headline.weight(.bold))
						.foregroundStyle(.white)
					Text(report.persona.subtitle(for: tone))
						.font(.caption)
						.foregroundStyle(.white.opacity(Double(0.76)))
						.fixedSize(horizontal: false, vertical: true)
				}
			}
		}
	}

	private var multiAccountCard: some View {
		wrappedCard {
			VStack(alignment: .leading, spacing: 8) {
				wrappedSectionLabel("Multi-Account Split", tint: Color.valorantGold)
				ForEach(report.chronotype.accountBreakdown) { acc in
					HStack {
						Text(acc.displayName)
							.font(.caption.weight(.bold))
							.foregroundStyle(.white)
						Spacer()
						Text("\(acc.matches)G · \(wrappedFormatDuration(acc.playtimeSeconds)) · \(Int(acc.sharePercent.rounded()))%")
							.font(.caption.weight(.semibold).monospacedDigit())
							.foregroundStyle(.white.opacity(Double(0.75)))
					}
				}
			}
		}
	}

	private var badgesSection: some View {
		VStack(alignment: .leading, spacing: 8) {
			wrappedSectionLabel("Unlocked Titles (\(report.badges.count))", tint: Color.valorantGold)
			LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
				ForEach(report.badges) { badge in
					let tint = wrappedTintColor(badge.tintName)
					VStack(alignment: .leading, spacing: 4) {
						HStack(spacing: 6) {
							Image(systemName: badge.icon)
								.font(.caption.weight(.bold))
								.foregroundStyle(tint)
							Text(badge.title)
								.font(.caption.weight(.bold))
								.foregroundStyle(.white)
								.lineLimit(1)
								.minimumScaleFactor(0.78)
						}
						Text(badge.detail(for: tone))
							.font(.caption2)
							.foregroundStyle(.white.opacity(Double(0.68)))
							.lineLimit(2)
							.minimumScaleFactor(0.85)
					}
					.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
					.padding(10)
					.background(tint.opacity(Double(0.11)), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
					.overlay {
						RoundedRectangle(cornerRadius: 12, style: .continuous)
							.strokeBorder(tint.opacity(Double(0.28)), lineWidth: 0.75)
					}
				}
			}
		}
	}
}

// MARK: - Slide 1: Chronotype & Endurance

struct ActWrappedChronotypeSlide: View {
	let report: ActWrappedReport
	let tone: ActWrappedTone

	var body: some View {
		let chrono = report.chronotype
		ScrollView(showsIndicators: false) {
			VStack(alignment: .leading, spacing: 16) {
				VStack(alignment: .leading, spacing: 4) {
					wrappedSectionLabel("Chronotype & Rhythm", tint: .accentColor)
					Group {
						if let peak = chrono.peakWindowLabel {
							Text("Peak Window: \(peak)")
						} else {
							Text("Your Performance Clock")
						}
					}
					.font(.system(size: 28, weight: .black, design: .rounded))
					.foregroundStyle(.white)
					if let peak = chrono.peakWindowLabel {
						let sign = chrono.peakWindowDeltaPercent >= Double(0) ? "+" : ""
						let pct = Int(chrono.peakWindowDeltaPercent.rounded())
						Group {
							if tone == .hype {
								Text("You win \(sign)\(pct)% more during \(peak) compared to your average.")
							} else {
								Text("At \(peak) you somehow lock in (\(sign)\(pct)% WR). Outside that? Questionable.")
							}
						}
						.font(.subheadline)
						.foregroundStyle(.white.opacity(Double(0.75)))
					}
				}

				wrappedCard {
					VStack(alignment: .leading, spacing: 10) {
						Text("WIN RATE BY TIME OF DAY")
							.font(.system(size: 10, weight: .black))
							.tracking(1.0)
							.foregroundStyle(.white.opacity(Double(0.55)))
						ActWrappedHourClockChart(buckets: chrono.hourBuckets)
					}
				}

				HStack(spacing: 10) {
					wrappedMetricTile(
						title: "Day (06h–22h)",
						value: "\(Int(chrono.dayWinRate.rounded()))% WR",
						subtitle: "\(chrono.dayMatches) games",
						tint: chrono.dayWinRate >= Double(50) ? Color.valorantPositive : .white
					)
					wrappedMetricTile(
						title: "Night (22h–06h)",
						value: "\(Int(chrono.nightWinRate.rounded()))% WR",
						subtitle: "\(chrono.nightMatches) games",
						tint: chrono.nightWinRate >= Double(50) ? Color.valorantGold : Color.valorantRed
					)
				}

				if chrono.bestWeekday != nil || chrono.worstWeekday != nil {
					HStack(spacing: 10) {
						if let best = chrono.bestWeekday {
							wrappedMetricTile(
								title: "Lucky Day",
								value: best.name,
								subtitle: "\(Int(best.winRate.rounded()))% WR (\(best.matches)G)",
								tint: Color.valorantPositive
							)
						}
						if let worst = chrono.worstWeekday {
							wrappedMetricTile(
								title: "Cursed Day",
								value: worst.name,
								subtitle: "\(Int(worst.winRate.rounded()))% WR (\(worst.matches)G)",
								tint: Color.valorantRed
							)
						}
					}
				}

				wrappedCard {
					VStack(alignment: .leading, spacing: 8) {
						wrappedSectionLabel("Warm-Up & Stamina", tint: Color.valorantGold)
						HStack(spacing: 12) {
							VStack(alignment: .leading, spacing: 2) {
								Text("1st Game")
									.font(.caption.weight(.bold))
									.foregroundStyle(.white.opacity(Double(0.65)))
								Text("\(Int(chrono.game1WinRate.rounded()))% WR · \(chrono.game1ACS) ACS")
									.font(.subheadline.weight(.black).monospacedDigit())
									.foregroundStyle(.white)
							}
							Spacer()
							VStack(alignment: .trailing, spacing: 2) {
								Text("Game 2+")
									.font(.caption.weight(.bold))
									.foregroundStyle(.white.opacity(Double(0.65)))
								Text("\(Int(chrono.laterWinRate.rounded()))% WR · \(chrono.laterACS) ACS")
									.font(.subheadline.weight(.black).monospacedDigit())
									.foregroundStyle(chrono.laterWinRate >= chrono.game1WinRate ? Color.valorantPositive : Color.valorantGold)
							}
						}
						if let drop = chrono.fatigueDropGameIndex {
							let pre = String(format: "%.2f", chrono.preDropKD)
							let post = String(format: "%.2f", chrono.postDropKD)
							Group {
								if tone == .hype {
									Text("Fatigue alert: after game \(drop - 1) in a session, K/D shifts from \(pre) to \(post).")
								} else {
									Text("Stop queuing at game \(drop): your K/D collapses from \(pre) down to \(post).")
								}
							}
							.font(.caption)
							.foregroundStyle(Color.valorantRed)
						}
					}
				}

				if let marathon = chrono.marathonSession {
					wrappedCard {
						HStack {
							VStack(alignment: .leading, spacing: 3) {
								wrappedSectionLabel("Marathon Record", tint: .accentColor)
								Text("\(marathon.matchCount) matches in \(wrappedFormatDuration(marathon.durationSeconds))")
									.font(.headline.weight(.bold))
									.foregroundStyle(.white)
								Text("\(marathon.wins) wins · \(marathon.netRR >= 0 ? "+" : "")\(marathon.netRR) RR net")
									.font(.caption)
									.foregroundStyle(.white.opacity(Double(0.7)))
							}
							Spacer()
							Image(systemName: "figure.run")
								.font(.title2.weight(.bold))
								.foregroundStyle(.tint)
						}
					}
				}
			}
			.padding(.horizontal, 20)
			.padding(.vertical, 12)
		}
	}
}

// MARK: - Slide 2: Micro-Gameplay & Mechanics

struct ActWrappedMechanicsSlide: View {
	let report: ActWrappedReport
	let tone: ActWrappedTone

	@Environment(\.assets) private var assets
	@State private var isWeaponQuizRevealed = false

	var body: some View {
		let mech = report.mechanics
		ScrollView(showsIndicators: false) {
			VStack(alignment: .leading, spacing: 16) {
				VStack(alignment: .leading, spacing: 4) {
					wrappedSectionLabel("Mechanics & Gunplay", tint: Color.valorantRed)
					Text("Every Bullet Counted")
						.font(.system(size: 28, weight: .black, design: .rounded))
						.foregroundStyle(.white)
					Text("\(String(format: "%.2f", report.kd)) K/D · \(report.averageACS) ACS · \(report.averageADR) ADR")
						.font(.subheadline)
						.foregroundStyle(.white.opacity(Double(0.75)))
				}

				bodyMapCard(mech)

				if let quiz = report.weaponQuiz {
					ActWrappedQuizCard(question: quiz, isRevealed: $isWeaponQuizRevealed) {
						weaponsCard(mech)
					}
				} else {
					weaponsCard(mech)
				}

				multiKillAndSpeedCard(mech)
				engagementAndTradesCard(mech)
			}
			.padding(.horizontal, 20)
			.padding(.vertical, 12)
		}
	}

	private func bodyMapCard(_ mech: ActWrappedMechanics) -> some View {
		wrappedCard {
			VStack(alignment: .leading, spacing: 10) {
				wrappedSectionLabel("Body Map (\(mech.totalHits.formatted()) hits)", tint: Color.valorantRed)
				GeometryReader { geo in
					let w = geo.size.width
					let hsW = w * CGFloat(mech.headshotPercent / Double(100))
					let bodyW = w * CGFloat(mech.bodyshotPercent / Double(100))
					let legW = max(0, w - hsW - bodyW)
					HStack(spacing: 2) {
						RoundedRectangle(cornerRadius: 4).fill(Color.valorantRed).frame(width: max(4, hsW))
						RoundedRectangle(cornerRadius: 4).fill(Color.valorantGold).frame(width: max(4, bodyW))
						RoundedRectangle(cornerRadius: 4).fill(Color.white.opacity(Double(0.3))).frame(width: max(4, legW))
					}
				}
				.frame(height: 12)

				HStack {
					Label("\(String(format: "%.1f", mech.headshotPercent))% Head", systemImage: "scope")
						.foregroundStyle(Color.valorantRed)
					Spacer()
					Label("\(String(format: "%.1f", mech.bodyshotPercent))% Body", systemImage: "figure.stand")
						.foregroundStyle(Color.valorantGold)
					Spacer()
					Label("\(String(format: "%.1f", mech.legshotPercent))% Legs", systemImage: "shoeprints.fill")
						.foregroundStyle(.white.opacity(Double(0.7)))
				}
				.font(.caption.weight(.bold).monospacedDigit())
			}
		}
	}

	private func weaponsCard(_ mech: ActWrappedMechanics) -> some View {
		wrappedCard {
			VStack(alignment: .leading, spacing: 10) {
				wrappedSectionLabel("Arsenal & Rivalry", tint: Color.valorantGold)
				if let fav = mech.topWeapons.first {
					let weapon = assets?.weapons[fav.weaponID]
					HStack(spacing: 12) {
						WeaponImage.killStreamIcon(fav.weaponID)
							.frame(width: 78, height: 30)
						VStack(alignment: .leading, spacing: 2) {
							Text(weapon?.displayName ?? String(localized: "Top Weapon"))
								.font(.headline.weight(.bold))
								.foregroundStyle(.white)
							Text("\(fav.kills) kills (\(Int(fav.sharePercent.rounded()))% of weapon kills)")
								.font(.caption)
								.foregroundStyle(.white.opacity(Double(0.72)))
						}
						Spacer()
					}
				}

				if mech.vandalKills > 0 || mech.phantomKills > 0 {
					HStack {
						Text("Vandal: \(mech.vandalKills)")
							.foregroundStyle(mech.vandalKills >= mech.phantomKills ? Color.valorantPositive : .white.opacity(Double(0.7)))
						Spacer()
						Text("vs")
							.foregroundStyle(.white.opacity(Double(0.4)))
						Spacer()
						Text("Phantom: \(mech.phantomKills)")
							.foregroundStyle(mech.phantomKills > mech.vandalKills ? Color.valorantPositive : .white.opacity(Double(0.7)))
					}
					.font(.caption.weight(.black).monospacedDigit())
					.padding(.top, 4)
				}

				if let enemyWeapon = mech.deadliestEnemyWeapon {
					let name = assets?.weapons[enemyWeapon.weaponID]?.displayName ?? String(localized: "Enemy Weapon")
					Group {
						if tone == .hype {
							Text("Most killed by: \(name) (\(enemyWeapon.kills) deaths)")
						} else {
							Text("Your personal kryptonite: \(name) ended you \(enemyWeapon.kills) times.")
						}
					}
					.font(.caption)
					.foregroundStyle(Color.valorantRed)
				}
			}
		}
	}

	private func multiKillAndSpeedCard(_ mech: ActWrappedMechanics) -> some View {
		wrappedCard {
			VStack(alignment: .leading, spacing: 10) {
				wrappedSectionLabel("Multi-Kills & Specials", tint: Color.valorantGold)
				HStack(spacing: 8) {
					wrappedStatChip(title: "2K", value: "\(mech.twoKs)", tint: .white)
					wrappedStatChip(title: "3K", value: "\(mech.threeKs)", tint: Color.valorantGold)
					wrappedStatChip(title: "4K", value: "\(mech.fourKs)", tint: .accentColor)
					wrappedStatChip(title: "ACE", value: "\(mech.aces)", tint: Color.valorantPositive)
				}

				HStack(spacing: 10) {
					if let fast = mech.fastestKillSeconds {
						let mapName = mech.fastestKillMapID.flatMap { assets?.maps[$0]?.displayName } ?? ""
						Label("Fastest kill: \(String(format: "%.1f", fast))s \(mapName)", systemImage: "stopwatch.fill")
							.font(.caption.weight(.bold))
							.foregroundStyle(Color.valorantGold)
					}
					Spacer()
				}

				Text("Special kills: \(mech.abilityKills) Abilities · \(mech.secondaryFireKills) Alt-Fire · \(mech.meleeKills) Knife")
					.font(.caption)
					.foregroundStyle(.white.opacity(Double(0.7)))
			}
		}
	}

	private func engagementAndTradesCard(_ mech: ActWrappedMechanics) -> some View {
		HStack(spacing: 10) {
			wrappedMetricTile(
				title: "Entry Impact",
				value: "\(mech.firstBloods) FB / \(mech.firstDeaths) FD",
				subtitle: mech.firstBloods >= mech.firstDeaths ? String(localized: "Opening duel winner") : String(localized: "Aggressive opener"),
				tint: mech.firstBloods >= mech.firstDeaths ? Color.valorantPositive : Color.valorantRed
			)
			wrappedMetricTile(
				title: "Trade Efficiency",
				value: String(localized: "\(mech.tradesGotten) Trades"),
				subtitle: mech.untradedDeaths == 1 ? String(localized: "1 untraded death") : String(localized: "\(mech.untradedDeaths) untraded deaths"),
				tint: .accentColor
			)
		}
	}
}

// MARK: - Slide 3: Signature Agents

struct ActWrappedAgentSlide: View {
	let report: ActWrappedReport
	let tone: ActWrappedTone

	@Environment(\.assets) private var assets
	@State private var isQuizRevealed = false

	var body: some View {
		ScrollView(showsIndicators: false) {
			VStack(alignment: .leading, spacing: 16) {
				VStack(alignment: .leading, spacing: 4) {
					wrappedSectionLabel("Agent Mastery", tint: .accentColor)
					Text("Your Signature Picks")
						.font(.system(size: 28, weight: .black, design: .rounded))
						.foregroundStyle(.white)
				}

				if let quiz = report.agentQuiz {
					ActWrappedQuizCard(question: quiz, isRevealed: $isQuizRevealed) {
						agentsContent
					}
				} else {
					agentsContent
				}
			}
			.padding(.horizontal, 20)
			.padding(.vertical, 12)
		}
	}

	@ViewBuilder
	private var agentsContent: some View {
		if let top = report.topAgent {
			let agent = assets?.agents[top.agentID]
			wrappedCard {
				HStack(spacing: 14) {
					AgentImage.icon(top.agentID)
						.frame(width: 72, height: 72)
						.clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

					VStack(alignment: .leading, spacing: 4) {
						HStack {
							Text("#1 MOST PLAYED")
								.font(.system(size: 10, weight: .black))
								.tracking(1.0)
								.foregroundStyle(.tint)
							if report.allTimeRecords.isBestACSRecord {
								Text("ALL-TIME PEAK")
									.font(.system(size: 9, weight: .black))
									.foregroundStyle(.black)
									.padding(.horizontal, 5)
									.padding(.vertical, 2)
									.background(Color.valorantGold, in: Capsule())
							}
						}
						Text(agent?.displayName ?? String(localized: "Top Agent"))
							.font(.title2.weight(.black))
							.foregroundStyle(.white)
						Text("\(top.matches) games · \(Int(top.winRate.rounded()))% WR · \(String(format: "%.2f", top.kd)) K/D · \(top.avgACS) ACS")
							.font(.caption.weight(.semibold).monospacedDigit())
							.foregroundStyle(.white.opacity(Double(0.78)))
					}
				}
			}

			VStack(spacing: 8) {
				ForEach(Array(report.topAgents.prefix(5).enumerated()), id: \.element.id) { idx, stat in
					let name = assets?.agents[stat.agentID]?.displayName ?? String(localized: "Agent")
					HStack(spacing: 10) {
						Text("#\(idx + 1)")
							.font(.caption.weight(.black).monospacedDigit())
							.foregroundStyle(.white.opacity(Double(0.5)))
							.frame(width: 22)
						AgentImage.icon(stat.agentID)
							.frame(width: 34, height: 34)
							.clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
						VStack(alignment: .leading, spacing: 1) {
							Text(name)
								.font(.subheadline.weight(.bold))
								.foregroundStyle(.white)
							Text("\(stat.matches) games · \(stat.avgACS) ACS")
								.font(.caption2)
								.foregroundStyle(.white.opacity(Double(0.65)))
						}
						Spacer()
						VStack(alignment: .trailing, spacing: 1) {
							Text("\(Int(stat.winRate.rounded()))% WR")
								.font(.caption.weight(.black).monospacedDigit())
								.foregroundStyle(stat.winRate >= Double(50) ? Color.valorantPositive : Color.valorantRed)
							Text("\(String(format: "%.2f", stat.kd)) K/D")
								.font(.caption2.monospacedDigit())
								.foregroundStyle(.white.opacity(Double(0.7)))
						}
					}
					.padding(10)
					.background(Color.white.opacity(Double(0.06)), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
				}
			}
		} else {
			wrappedCard {
				Text("Play standard matches to unlock your Agent breakdown.")
					.font(.subheadline)
					.foregroundStyle(.white.opacity(Double(0.7)))
			}
		}
	}
}
