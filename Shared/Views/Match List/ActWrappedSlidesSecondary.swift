import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

// MARK: - Slide 4: Spatial Heatmap & Attack/Defense

struct ActWrappedSpatialSlide: View {
	let report: ActWrappedReport
	let tone: ActWrappedTone

	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons
	@State private var isMapQuizRevealed = false
	@State private var showKillsLayer = true
	@State private var showDeathsLayer = true

	var body: some View {
		let spatial = report.spatial
		ScrollView(showsIndicators: false) {
			VStack(alignment: .leading, spacing: 16) {
				VStack(alignment: .leading, spacing: 4) {
					wrappedSectionLabel("Maps & Heatmap", tint: Color.valorantPositive)
					Text("Territory & Side Split")
						.font(.system(size: 28, weight: .black, design: .rounded))
						.foregroundStyle(.white)
				}

				if let topMapID = spatial.topMapID {
					heatmapCard(mapID: topMapID, spatial: spatial)
				}

				if let quiz = report.mapQuiz {
					ActWrappedQuizCard(question: quiz, isRevealed: $isMapQuizRevealed) {
						bestWorstMapsRow
					}
				} else {
					bestWorstMapsRow
				}

				attackDefenseCard(spatial)
			}
			.padding(.horizontal, 20)
			.padding(.vertical, 12)
		}
	}

	private func heatmapCard(mapID: MapID, spatial: ActWrappedSpatial) -> some View {
		let mapName = assets?.maps[mapID]?.displayName ?? String(localized: "Top Map")
		return wrappedCard {
			VStack(alignment: .leading, spacing: 10) {
				HStack {
					VStack(alignment: .leading, spacing: 2) {
						wrappedSectionLabel("Heatmap · \(mapName) (\(spatial.topMapMatches)G)", tint: .accentColor)
						if let cem = spatial.cemeteryCallout {
							Group {
								if tone == .hype {
									Text("Hotspot: \(spatial.topKillCallout ?? mapName) · Cemetery: \(cem)")
								} else {
									Text("Your personal cemetery: died \(spatial.cemeteryDeathCount)x near \(cem).")
								}
							}
							.font(.caption)
							.foregroundStyle(.white.opacity(Double(0.76)))
						}
					}
					Spacer()
				}

				ActWrappedHeatmapCanvas(
					mapID: mapID,
					killPoints: spatial.killPoints,
					deathPoints: spatial.deathPoints,
					showKills: showKillsLayer,
					showDeaths: showDeathsLayer
				)
				.aspectRatio(1, contentMode: .fit)
				.frame(maxHeight: 230)
				.frame(maxWidth: .infinity)

				HStack(spacing: 10) {
					Button {
						showKillsLayer.toggle()
					} label: {
						Label("Kills (\(spatial.killPoints.count))", systemImage: "scope")
							.font(.caption.weight(.bold))
							.foregroundStyle(showKillsLayer ? Color.valorantPositive : .white.opacity(Double(0.45)))
							.padding(.horizontal, 10)
							.padding(.vertical, 5)
							.background(Color.white.opacity(Double(showKillsLayer ? 0.14 : 0.05)), in: Capsule())
					}
					.buttonStyle(.plain)

					Button {
						showDeathsLayer.toggle()
					} label: {
						Label("Cemetery (\(spatial.deathPoints.count))", systemImage: "xmark.circle")
							.font(.caption.weight(.bold))
							.foregroundStyle(showDeathsLayer ? Color.valorantRed : .white.opacity(Double(0.45)))
							.padding(.horizontal, 10)
							.padding(.vertical, 5)
							.background(Color.white.opacity(Double(showDeathsLayer ? 0.14 : 0.05)), in: Capsule())
					}
					.buttonStyle(.plain)
				}
			}
		}
	}

	private var bestWorstMapsRow: some View {
		HStack(spacing: 10) {
			if let best = report.bestMap {
				wrappedMetricTile(
					title: "Best Map",
					value: assets?.maps[best.mapID]?.displayName ?? best.mapID.rawValue,
					subtitle: "\(Int(best.winRate.rounded()))% WR · \(best.wins)W–\(best.losses)L",
					tint: Color.valorantPositive
				)
			}
			if let worst = report.worstMap {
				wrappedMetricTile(
					title: "Toughest Map",
					value: assets?.maps[worst.mapID]?.displayName ?? worst.mapID.rawValue,
					subtitle: "\(Int(worst.winRate.rounded()))% WR · \(worst.wins)W–\(worst.losses)L",
					tint: Color.valorantRed
				)
			}
		}
	}

	private func attackDefenseCard(_ spatial: ActWrappedSpatial) -> some View {
		wrappedCard {
			VStack(alignment: .leading, spacing: 10) {
				wrappedSectionLabel("Attack vs Defense Split", tint: Color.valorantGold)
				HStack(spacing: 10) {
					VStack(alignment: .leading, spacing: 2) {
						Text("ATTACK")
							.font(.system(size: 10, weight: .black))
							.foregroundStyle(Color.valorantRed)
						Text("\(Int(spatial.attackWinRate.rounded()))% WR")
							.font(.title3.weight(.black).monospacedDigit())
							.foregroundStyle(.white)
						Text("\(String(format: "%.2f", spatial.attackKD)) K/D · \(spatial.attackRounds) rds")
							.font(.caption2)
							.foregroundStyle(.white.opacity(Double(0.65)))
					}
					.frame(maxWidth: .infinity, alignment: .leading)

					VStack(alignment: .trailing, spacing: 2) {
						Text("DEFENSE")
							.font(.system(size: 10, weight: .black))
							.foregroundStyle(Color.valorantPositive)
						Text("\(Int(spatial.defenseWinRate.rounded()))% WR")
							.font(.title3.weight(.black).monospacedDigit())
							.foregroundStyle(.white)
						Text("\(String(format: "%.2f", spatial.defenseKD)) K/D · \(spatial.defenseRounds) rds")
							.font(.caption2)
							.foregroundStyle(.white.opacity(Double(0.65)))
					}
					.frame(maxWidth: .infinity, alignment: .trailing)
				}

				if !report.mapBreakdown.isEmpty {
					Divider().overlay(.white.opacity(Double(0.12)))
					ForEach(report.mapBreakdown.prefix(4)) { m in
						let name = assets?.maps[m.mapID]?.displayName ?? m.mapID.rawValue
						HStack {
							Text(name)
								.font(.caption.weight(.bold))
								.foregroundStyle(.white)
							Spacer()
							Text("ATK \(Int(m.attackWinRate.rounded()))% · DEF \(Int(m.defenseWinRate.rounded()))%")
								.font(.caption2.weight(.semibold).monospacedDigit())
								.foregroundStyle(.white.opacity(Double(0.72)))
						}
					}
				}
			}
		}
	}
}

// MARK: - Slide 5: Economy, Clutches & Wild Scenarios

struct ActWrappedEconomySlide: View {
	let report: ActWrappedReport
	let tone: ActWrappedTone

	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons

	var body: some View {
		let eco = report.economy
		ScrollView(showsIndicators: false) {
			VStack(alignment: .leading, spacing: 16) {
				VStack(alignment: .leading, spacing: 4) {
					wrappedSectionLabel("Economy & Clutch", tint: Color.valorantGold)
					Text("Nerves of Steel")
						.font(.system(size: 28, weight: .black, design: .rounded))
						.foregroundStyle(.white)
				}

				HStack(spacing: 10) {
					let pistolName = eco.favoritePistolID.flatMap { assets?.weapons[$0]?.displayName }
					wrappedMetricTile(
						title: "Pistol Rounds",
						value: "\(Int(eco.pistolWinRate.rounded()))% WR",
						subtitle: pistolName.map { String(localized: "\($0) · \(eco.pistolWins)/\(eco.pistolTotal)") } ?? String(localized: "\(eco.pistolWins)/\(eco.pistolTotal) won"),
						tint: eco.pistolWinRate >= Double(50) ? Color.valorantPositive : Color.valorantRed
					)
					wrappedMetricTile(
						title: "Clutches",
						value: "\(report.clutchesCount)",
						subtitle: report.biggestClutchSize > 0 ? String(localized: "Best: 1v\(report.biggestClutchSize)") : String(localized: "Rounds saved"),
						tint: Color.valorantGold
					)
				}

				wrappedCard {
					VStack(alignment: .leading, spacing: 10) {
						wrappedSectionLabel("Buy Tier Impact", tint: .accentColor)
						HStack(spacing: 8) {
							wrappedStatChip(title: "ECO / THRIFTY", value: "\(Int(eco.ecoWinRate.rounded()))%", tint: Color.valorantGold)
							wrappedStatChip(title: "FULL BUY", value: "\(Int(eco.fullBuyWinRate.rounded()))%", tint: Color.valorantPositive)
						}
						HStack(spacing: 8) {
							wrappedStatChip(title: "5v4 CONVERT", value: "\(Int(eco.fiveVFourRate.rounded()))%", tint: Color.valorantPositive)
							wrappedStatChip(title: "4v5 SAVED", value: "\(Int(eco.fourVFiveRate.rounded()))%", tint: Color.valorantRed)
						}
					}
				}

				wrappedCard {
					VStack(alignment: .leading, spacing: 6) {
						wrappedSectionLabel("Spike Master", tint: Color.valorantPositive)
						HStack {
							Text("\(eco.plantsCount) Plants · \(eco.defusesCount) Defuses")
								.font(.subheadline.weight(.bold))
								.foregroundStyle(.white)
							Spacer()
							if let site = eco.topPlantSite {
								Text("Fav: Site \(site)")
									.font(.caption.weight(.black))
									.foregroundStyle(Color.valorantGold)
							}
						}
						if eco.postPlantTotal > 0 {
							Text("Post-plant win rate: \(Int(eco.postPlantWinRate.rounded()))% (\(eco.postPlantWins)/\(eco.postPlantTotal))")
								.font(.caption)
								.foregroundStyle(.white.opacity(Double(0.72)))
						}
					}
				}

				if let comeback = eco.biggestComeback {
					let mapName = assets?.maps[comeback.mapID]?.displayName ?? comeback.mapID.rawValue
					wrappedCard {
						VStack(alignment: .leading, spacing: 4) {
							wrappedSectionLabel("Biggest Comeback · \(mapName)", tint: Color.valorantPositive)
							Text("Down \(comeback.scoreAtDeficit) → Won \(comeback.finalScore)")
								.font(.headline.weight(.black))
								.foregroundStyle(.white)
							Text("Overcame a \(comeback.maxDeficit)-round deficit.")
								.font(.caption)
								.foregroundStyle(.white.opacity(Double(0.72)))
						}
					}
				}

				if let longest = eco.longestMatch {
					let mapName = assets?.maps[longest.mapID]?.displayName ?? longest.mapID.rawValue
					wrappedCard {
						VStack(alignment: .leading, spacing: 4) {
							wrappedSectionLabel("Longest Match · \(mapName)", tint: Color.valorantGold)
							Text("\(longest.finalScore) (\(longest.totalRounds) rounds · \(wrappedFormatDuration(longest.durationSeconds)))")
								.font(.headline.weight(.bold))
								.foregroundStyle(.white)
							Group {
								if longest.won {
									Text("Endured to take the win.")
								} else if tone == .hype {
									Text("Fought to the bitter end.")
								} else {
									Text("All that overtime just to lose.")
								}
							}
							.font(.caption)
							.foregroundStyle(.white.opacity(Double(0.72)))
						}
					}
				}
			}
			.padding(.horizontal, 20)
			.padding(.vertical, 12)
		}
	}
}

// MARK: - Slide 6: Season Narrative & Comparison

struct ActWrappedNarrativeSlide: View {
	let report: ActWrappedReport
	let tone: ActWrappedTone

	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons

	var body: some View {
		let nar = report.narrative
		ScrollView(showsIndicators: false) {
			VStack(alignment: .leading, spacing: 16) {
				VStack(alignment: .leading, spacing: 4) {
					wrappedSectionLabel("Season Narrative", tint: .accentColor)
					Text("The Climb & Momentum")
						.font(.system(size: 28, weight: .black, design: .rounded))
						.foregroundStyle(.white)
				}

				if let journey = report.rankJourney {
					wrappedCard {
						VStack(alignment: .leading, spacing: 10) {
							HStack {
								VStack(alignment: .leading, spacing: 2) {
									Text("RANK JOURNEY")
										.font(.system(size: 10, weight: .black))
										.foregroundStyle(Color.valorantGold)
									Text(wrappedRankName(for: journey.currentTier, seasons: seasons, actID: report.actID))
										.font(.title3.weight(.black))
										.foregroundStyle(.white)
									if let peak = journey.peakTier {
										let sign = journey.netRR >= 0 ? "+" : ""
										Text("Peak: \(wrappedRankName(for: peak, seasons: seasons, actID: report.actID)) · Net \(sign)\(journey.netRR) RR")
											.font(.caption)
											.foregroundStyle(.white.opacity(Double(0.72)))
									}
								}
								Spacer()
								if let tier = journey.currentTier {
									CompetitiveTierImage(tier: tier)
										.frame(width: 48, height: 48)
								}
							}
							if nar.rrTimeline.count >= 2 {
								ActWrappedRRChart(points: nar.rrTimeline)
								Text("Green dots: Promotions · Red dots: Deranks")
									.font(.caption2)
									.foregroundStyle(.white.opacity(Double(0.55)))
							}
						}
					}
				}

				HStack(spacing: 10) {
					wrappedMetricTile(
						title: "Streaks",
						value: "\(nar.longestWinStreak)W / \(nar.longestLossStreak)L",
						subtitle: nar.bounceBackTotal > 0 ? String(localized: "Bounce-back: \(Int(nar.bounceBackRate.rounded()))%") : String(localized: "Best & worst runs"),
						tint: Color.valorantGold
					)
					wrappedMetricTile(
						title: "Stolen vs Carried",
						value: "\(nar.stolenLosses) / \(nar.carriedWins)",
						subtitle: tone == .hype ? String(localized: "MVP losses vs team carries") : String(localized: "\(nar.stolenLosses) robbed · \(nar.carriedWins) backpacked"),
						tint: nar.stolenLosses > nar.carriedWins ? Color.valorantRed : Color.valorantPositive
					)
				}

				if let delta = nar.previousActDelta {
					wrappedCard {
						VStack(alignment: .leading, spacing: 8) {
							wrappedSectionLabel("vs \(delta.previousActLabel)", tint: Color.valorantPositive)
							HStack(spacing: 8) {
								wrappedStatChip(
									title: "HS %",
									value: String(format: "%+.1f%%", delta.hsDelta),
									tint: delta.hsDelta >= Double(0) ? Color.valorantPositive : Color.valorantRed
								)
								wrappedStatChip(
									title: "ACS",
									value: "\(delta.acsDelta >= 0 ? "+" : "")\(delta.acsDelta)",
									tint: delta.acsDelta >= 0 ? Color.valorantPositive : Color.valorantRed
								)
								wrappedStatChip(
									title: "WIN RATE",
									value: String(format: "%+.1f%%", delta.winRateDelta),
									tint: delta.winRateDelta >= Double(0) ? Color.valorantPositive : Color.valorantRed
								)
							}
						}
					}
				}

				if let goal = nar.goalSummary {
					wrappedCard {
						VStack(alignment: .leading, spacing: 8) {
							HStack {
								wrappedSectionLabel("Season Goal", tint: goal.isReached ? Color.valorantPositive : Color.valorantGold)
								Spacer()
								Text("\(Int((goal.progress * Double(100)).rounded()))%")
									.font(.caption.weight(.black).monospacedDigit())
									.foregroundStyle(goal.isReached ? Color.valorantPositive : Color.valorantGold)
							}
							Group {
								if goal.isReached {
									Text("Goal Reached: \(wrappedRankName(for: goal.targetTier, seasons: seasons, actID: report.actID))!")
								} else {
									Text("Target: \(wrappedRankName(for: goal.targetTier, seasons: seasons, actID: report.actID))")
								}
							}
							.font(.subheadline.weight(.bold))
							.foregroundStyle(.white)
							ProgressView(value: goal.progress)
								.tint(goal.isReached ? Color.valorantPositive : Color.valorantGold)
						}
					}
				}
			}
			.padding(.horizontal, 20)
			.padding(.vertical, 12)
		}
	}
}

// MARK: - Slide 7: Social, Stack & Nemesis

struct ActWrappedSocialSlide: View {
	let report: ActWrappedReport
	let tone: ActWrappedTone

	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons

	var body: some View {
		let social = report.social
		ScrollView(showsIndicators: false) {
			VStack(alignment: .leading, spacing: 16) {
				VStack(alignment: .leading, spacing: 4) {
					wrappedSectionLabel("Squad & Nemesis", tint: .accentColor)
					Text("Who Built Your Act")
						.font(.system(size: 28, weight: .black, design: .rounded))
						.foregroundStyle(.white)
				}

				if !social.stackBreakdown.isEmpty {
					wrappedCard {
						VStack(alignment: .leading, spacing: 8) {
							wrappedSectionLabel("Solo vs Squad", tint: Color.valorantGold)
							ForEach(social.stackBreakdown) { stack in
								HStack {
									Text(stack.label)
										.font(.subheadline.weight(.bold))
										.foregroundStyle(.white)
									Spacer()
									Text("\(stack.matches)G · \(Int(stack.winRate.rounded()))% WR · \(String(format: "%.2f", stack.kd)) K/D")
										.font(.caption.weight(.semibold).monospacedDigit())
										.foregroundStyle(stack.winRate >= Double(50) ? Color.valorantPositive : Color.valorantRed)
								}
							}
						}
					}
				}

				if social.luckyCharm != nil || social.jinxFriend != nil {
					HStack(spacing: 10) {
						if let charm = social.luckyCharm {
							wrappedMetricTile(
								title: "Lucky Charm",
								value: charm.displayName,
								subtitle: "\(Int(charm.winRate.rounded()))% WR (\(charm.matches)G)",
								tint: Color.valorantPositive
							)
						}
						if let jinx = social.jinxFriend {
							wrappedMetricTile(
								title: "Cursed Duo",
								value: jinx.displayName,
								subtitle: "\(Int(jinx.winRate.rounded()))% WR (\(jinx.matches)G)",
								tint: Color.valorantRed
							)
						}
					}
				}

				if let syn = social.bestSynergy {
					wrappedCard {
						HStack {
							VStack(alignment: .leading, spacing: 2) {
								wrappedSectionLabel("Best Synergy", tint: .accentColor)
								Text(syn.displayName)
									.font(.headline.weight(.bold))
									.foregroundStyle(.white)
								Text("\(syn.assistsGivenToYou) assists for you · \(syn.assistsYouGave) returned")
									.font(.caption)
									.foregroundStyle(.white.opacity(Double(0.72)))
							}
							Spacer()
							Image(systemName: "hands.sparkles.fill")
								.font(.title2)
								.foregroundStyle(Color.accentColor)
						}
					}
				}

				if let nemesisAgent = social.nemesisAgentID {
					let agentName = assets?.agents[nemesisAgent]?.displayName ?? String(localized: "Enemy Agent")
					wrappedCard {
						HStack(spacing: 12) {
							AgentImage.icon(nemesisAgent)
								.frame(width: 48, height: 48)
								.clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
							VStack(alignment: .leading, spacing: 2) {
								wrappedSectionLabel("Act Nemesis", tint: Color.valorantRed)
								Text("\(agentName) eliminated you \(social.nemesisAgentDeaths)x")
									.font(.subheadline.weight(.bold))
									.foregroundStyle(.white)
								if let rival = social.nemesisPlayer {
									Text("Repeat rival: \(rival.displayName) (\(rival.matchesFaced) games · \(rival.timesKilledYou)–\(rival.timesYouKilled))")
										.font(.caption)
										.foregroundStyle(.white.opacity(Double(0.72)))
								}
							}
						}
					}
				}
			}
			.padding(.horizontal, 20)
			.padding(.vertical, 12)
		}
	}
}

// MARK: - Slide 8: Store, Records & Custom Share

struct ActWrappedLegacySlide: View {
	let report: ActWrappedReport
	let tone: ActWrappedTone
	let onShareKind: (ActWrappedShareKind) -> Void

	var body: some View {
		ScrollView(showsIndicators: false) {
			VStack(alignment: .leading, spacing: 16) {
				VStack(alignment: .leading, spacing: 4) {
					wrappedSectionLabel("Store & Legacy", tint: Color.valorantGold)
					Text("\(report.actTitle) Complete")
						.font(.system(size: 30, weight: .black, design: .rounded))
						.foregroundStyle(.white)
					Group {
						if tone == .hype {
							Text("Pick a custom card to export and flex your Act.")
						} else {
							Text("Export the receipts — even the cursed ones.")
						}
					}
					.font(.subheadline)
					.foregroundStyle(.white.opacity(Double(0.75)))
				}

				wrappedCard {
					VStack(alignment: .leading, spacing: 8) {
						wrappedSectionLabel("Store & Wishlist Radar", tint: Color.valorantGold)
						HStack(spacing: 8) {
							wrappedStatChip(title: "SHOPS", value: "\(report.store.dailyShopsChecked)d", tint: .white)
							wrappedStatChip(title: "WISHLIST", value: "\(report.store.wishlistHitsCount)", tint: Color.valorantGold)
							wrappedStatChip(title: "NIGHT MKT", value: "\(report.store.nightMarketsChecked)d", tint: .accentColor)
						}
						if let topWish = report.store.topWishlistedSeenName {
							Text("Top wishlist sighting: \(topWish) (\(report.store.topWishlistedSeenCount)x)")
								.font(.caption)
								.foregroundStyle(Color.valorantPositive)
						}
					}
				}

				wrappedCard {
					VStack(alignment: .leading, spacing: 8) {
						wrappedSectionLabel("Recon Bolt Archive", tint: .accentColor)
						LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
							wrappedStatChip(title: "SHOPS SAVED", value: "\(report.reconStats.totalShopsRecorded)", tint: Color.valorantGold)
							wrappedStatChip(title: "PROFILES VISITED", value: "\(report.reconStats.profilesVisitedCount)", tint: .white)
							wrappedStatChip(title: "YOUR MATCHES", value: "\(report.reconStats.yourCachedMatchesCount)", tint: Color.valorantPositive)
							wrappedStatChip(title: "GLOBAL CACHED", value: "\(report.reconStats.globalCachedMatchesCount)", tint: .accentColor)
						}
						Group {
							if report.reconStats.linkedAccountsCount == 1 {
								Text("\(report.reconStats.wishlistItemsCount) wishlist items · \(report.reconStats.totalNightMarketsRecorded) Night Markets · 1 linked account")
							} else {
								Text("\(report.reconStats.wishlistItemsCount) wishlist items · \(report.reconStats.totalNightMarketsRecorded) Night Markets · \(report.reconStats.linkedAccountsCount) linked accounts")
							}
						}
						.font(.caption2)
						.foregroundStyle(.white.opacity(Double(0.68)))
					}
				}

				VStack(alignment: .leading, spacing: 8) {
					wrappedSectionLabel("Export 9:16 Cards", tint: .accentColor)
					LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
						shareTile(kind: .fullPoster, title: "Full Poster", icon: "sparkles.rectangle.stack.fill")
						shareTile(kind: .topAgent, title: "Top Agent", icon: "person.crop.rectangle.fill")
						shareTile(kind: .bestDuo, title: "Best Duo", icon: "person.2.fill")
						shareTile(kind: .heatmap, title: "Map Heatmap", icon: "map.fill")
					}
				}
			}
			.padding(.horizontal, 20)
			.padding(.vertical, 12)
		}
	}

	private func shareTile(kind: ActWrappedShareKind, title: LocalizedStringKey, icon: String) -> some View {
		Button {
			onShareKind(kind)
		} label: {
			HStack(spacing: 8) {
				Image(systemName: icon)
					.font(.subheadline.weight(.bold))
					.foregroundStyle(Color.accentColor)
				Text(title)
					.font(.subheadline.weight(.bold))
					.foregroundStyle(.white)
				Spacer()
			}
			.padding(12)
			.background(Color.white.opacity(Double(0.08)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
			.overlay {
				RoundedRectangle(cornerRadius: 14, style: .continuous)
					.strokeBorder(.white.opacity(Double(0.14)), lineWidth: 0.75)
			}
		}
		.buttonStyle(.plain)
	}
}
