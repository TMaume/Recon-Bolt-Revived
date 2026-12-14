import SwiftUI
import ValorantAPI

// MARK: - Slide 1: Overview & Persona

struct ActWrappedOverviewSlide: View {
	let report: ActWrappedReport
	let user: User?
	let identity: Player.Identity?

	var body: some View {
		ScrollView(showsIndicators: false) {
			VStack(alignment: .leading, spacing: 18) {
				heroCardBanner

				VStack(alignment: .leading, spacing: 4) {
					Text("TIME IN ACTION")
						.font(.system(size: 11, weight: .black))
						.tracking(1.3)
						.foregroundStyle(Color.accentColor)

					HStack(alignment: .firstTextBaseline, spacing: 8) {
						Text(String(format: "%.1f", report.totalHours))
							.font(.system(size: 58, weight: .black, design: .rounded))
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
					wrappedStatChip(
						title: "RECORD",
						value: "\(report.wins)W–\(report.losses)L",
						tint: .white
					)
					wrappedStatChip(
						title: "WIN RATE",
						value: String(format: "%.1f%%", report.winRate),
						tint: report.winRate >= Double(50) ? .valorantPositive : .valorantRed
					)
					if report.dailyShopsChecked > 0 {
						wrappedStatChip(
							title: "SHOPS CHECKED",
							value: "\(report.dailyShopsChecked)",
							tint: .valorantGold
						)
					}
				}

				personaCard
			}
			.padding(.horizontal, 20)
			.padding(.vertical, 12)
		}
	}

	private var heroCardBanner: some View {
		ZStack(alignment: .bottomLeading) {
			Color.white.opacity(Double(0.06))
				.frame(height: 126)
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

			VStack(alignment: .leading, spacing: 2) {
				Text(report.episodeSubtitle?.uppercased() ?? "VALORANT")
					.font(.system(size: 10, weight: .black))
					.tracking(1.4)
					.foregroundStyle(.white.opacity(Double(0.7)))
				Text("\(report.actTitle) Wrapped")
					.font(.title2.weight(.black))
					.foregroundStyle(.white)
				if let user {
					Text("\(user.gameName)#\(user.tagLine)")
						.font(.caption.weight(.bold))
						.foregroundStyle(.white.opacity(Double(0.75)))
				}
			}
			.padding(14)
		}
		.clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: 20, style: .continuous)
				.strokeBorder(.white.opacity(Double(0.16)), lineWidth: 0.75)
		}
	}

	private var personaCard: some View {
		let tint = personaColor(report.persona.tintName)
		return HStack(spacing: 14) {
			Image(systemName: report.persona.icon)
				.font(.title2.weight(.bold))
				.foregroundStyle(tint)
				.frame(width: 48, height: 48)
				.background(tint.opacity(Double(0.18)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

			VStack(alignment: .leading, spacing: 3) {
				Text("YOUR ACT PERSONA")
					.font(.system(size: 10, weight: .black))
					.tracking(1.1)
					.foregroundStyle(tint)
				Text(report.persona.title)
					.font(.headline.weight(.heavy))
					.foregroundStyle(.white)
				Text(report.persona.subtitle)
					.font(.caption)
					.foregroundStyle(.white.opacity(Double(0.75)))
			}
			Spacer(minLength: 0)
		}
		.wrappedFrostedCard(tint: tint)
	}
}

// MARK: - Slide 2: Combat & Signature Weapon

struct ActWrappedCombatSlide: View {
	let report: ActWrappedReport
	@Environment(\.assets) private var assets

	var body: some View {
		ScrollView(showsIndicators: false) {
			VStack(alignment: .leading, spacing: 18) {
				VStack(alignment: .leading, spacing: 4) {
					Text("FIREPOWER PROFILE")
						.font(.system(size: 11, weight: .black))
						.tracking(1.3)
						.foregroundStyle(Color.valorantRed)

					HStack(alignment: .firstTextBaseline, spacing: 10) {
						Text(String(format: "%.2f", report.kd))
							.font(.system(size: 56, weight: .black, design: .rounded))
							.monospacedDigit()
							.foregroundStyle(.white)
						Text("K/D RATIO")
							.font(.headline.weight(.black))
							.foregroundStyle(.white.opacity(Double(0.6)))
					}

					Text("\(report.totalKills.formatted()) K · \(report.totalDeaths.formatted()) D · \(report.totalAssists.formatted()) A")
						.font(.subheadline.weight(.semibold).monospacedDigit())
						.foregroundStyle(.white.opacity(Double(0.76)))
				}

				HStack(spacing: 10) {
					wrappedStatChip(title: "AVG ACS", value: "\(report.averageACS)", tint: .valorantBlue)
					wrappedStatChip(title: "AVG ADR", value: "\(report.averageADR)", tint: .white)
					wrappedStatChip(
						title: "HS %",
						value: String(format: "%.1f%%", report.headshotPercent),
						tint: .valorantGold
					)
				}

				if let weapon = report.favoriteWeapon {
					signatureWeaponCard(weapon)
				}

				if let best = report.bestMatch {
					bestMatchCard(best)
				}
			}
			.padding(.horizontal, 20)
			.padding(.vertical, 12)
		}
	}

	private func signatureWeaponCard(_ weapon: ActWrappedWeaponStat) -> some View {
		let name = assets?.weapons[weapon.weaponID]?.displayName ?? "Favorite Weapon"
		return HStack(spacing: 14) {
			WeaponImage.killStreamIcon(weapon.weaponID)
				.scaledToFit()
				.foregroundStyle(.white)
				.frame(width: 84, height: 34)

			VStack(alignment: .leading, spacing: 2) {
				Text("SIGNATURE WEAPON")
					.font(.system(size: 10, weight: .black))
					.tracking(1.1)
					.foregroundStyle(Color.accentColor)
				Text(name)
					.font(.headline.weight(.heavy))
					.foregroundStyle(.white)
				Text("\(weapon.kills) kills · \(Int(weapon.sharePercent.rounded()))% of weapon frags")
					.font(.caption.monospacedDigit())
					.foregroundStyle(.white.opacity(Double(0.75)))
			}
			Spacer(minLength: 0)
		}
		.wrappedFrostedCard(tint: .accentColor)
	}

	private func bestMatchCard(_ best: ActWrappedBestMatch) -> some View {
		let mapName = assets?.maps[best.mapID]?.displayName ?? "Match"
		let agentName = best.agentID.flatMap { assets?.agents[$0]?.displayName }
		return HStack(spacing: 12) {
			if let agentID = best.agentID {
				AgentImage.icon(agentID)
					.frame(width: 44, height: 44)
					.clipShape(Circle())
			}

			VStack(alignment: .leading, spacing: 2) {
				Text("PEAK PERFORMANCE")
					.font(.system(size: 10, weight: .black))
					.tracking(1.1)
					.foregroundStyle(Color.valorantGold)
				Text("\(best.acs) ACS on \(mapName)")
					.font(.headline.weight(.heavy))
					.foregroundStyle(.white)
				Text("\(agentName ?? "Agent") · \(best.kills)/\(best.deaths)/\(best.assists) · \(best.won ? "Victory" : "Defeat")")
					.font(.caption.monospacedDigit())
					.foregroundStyle(.white.opacity(Double(0.75)))
			}
			Spacer(minLength: 0)
		}
		.wrappedFrostedCard(tint: .valorantGold)
	}
}

// MARK: - Slide 3: Most-Played Agent

struct ActWrappedAgentSlide: View {
	let report: ActWrappedReport
	@Environment(\.assets) private var assets

	var body: some View {
		ScrollView(showsIndicators: false) {
			VStack(alignment: .leading, spacing: 16) {
				if let mainAgent = report.topAgent,
				   let agentInfo = assets?.agents[mainAgent.agentID] {
					let tint = agentInfo.backgroundGradientColors?.first?.wrappedValue ?? .valorantBlue

					ZStack(alignment: .bottomLeading) {
						RoundedRectangle(cornerRadius: 22, style: .continuous)
							.fill(
								LinearGradient(
									colors: [tint.opacity(Double(0.45)), Color.black.opacity(Double(0.85))],
									startPoint: .topTrailing,
									endPoint: .bottomLeading
								)
							)
							.frame(height: 220)
							.overlay(alignment: .trailing) {
								AgentImage.fullPortrait(mainAgent.agentID, bucket: .medium)
									.scaledToFit()
									.frame(height: 230)
									.offset(x: 18, y: 10)
							}
							.clipped()

						VStack(alignment: .leading, spacing: 4) {
							Text("PARTNER IN CRIME")
								.font(.system(size: 10, weight: .black))
								.tracking(1.2)
								.foregroundStyle(tint)
							Text(agentInfo.displayName)
								.font(.system(size: 36, weight: .black, design: .rounded))
								.foregroundStyle(.white)
							Text("\(mainAgent.matches) games · \(String(format: "%.1f%%", mainAgent.winRate)) WR · \(mainAgent.avgACS) ACS")
								.font(.caption.weight(.bold).monospacedDigit())
								.foregroundStyle(.white.opacity(Double(0.85)))
						}
						.padding(16)
					}
					.clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
					.overlay {
						RoundedRectangle(cornerRadius: 22, style: .continuous)
							.strokeBorder(tint.opacity(Double(0.4)), lineWidth: 1)
					}
				} else {
					Text("Play detailed matches in this Act to unlock your top Agent breakdown.")
						.font(.subheadline)
						.foregroundStyle(.white.opacity(Double(0.75)))
						.wrappedFrostedCard()
				}

				if report.topAgents.count > 1 {
					VStack(alignment: .leading, spacing: 10) {
						Text("OTHER ROTATION PICKS")
							.font(.system(size: 10.5, weight: .black))
							.tracking(1.1)
							.foregroundStyle(.white.opacity(Double(0.6)))

						ForEach(Array(report.topAgents.dropFirst().prefix(3).enumerated()), id: \.element.id) { idx, stat in
							agentRunnerUpRow(rank: idx + 2, stat: stat)
						}
					}
				}
			}
			.padding(.horizontal, 20)
			.padding(.vertical, 12)
		}
	}

	private func agentRunnerUpRow(rank: Int, stat: ActWrappedAgentStat) -> some View {
		HStack(spacing: 10) {
			Text("#\(rank)")
				.font(.caption.weight(.black).monospacedDigit())
				.foregroundStyle(.white.opacity(Double(0.55)))
				.frame(width: 24)
			AgentImage.icon(stat.agentID)
				.frame(width: 34, height: 34)
				.clipShape(Circle())
			Text(assets?.agents[stat.agentID]?.displayName ?? "Agent")
				.font(.subheadline.weight(.bold))
				.foregroundStyle(.white)
			Spacer()
			VStack(alignment: .trailing, spacing: 1) {
				Text("\(stat.matches) matches · \(String(format: "%.0f%%", stat.winRate)) WR")
					.font(.caption.weight(.bold).monospacedDigit())
					.foregroundStyle(.white)
				Text("\(String(format: "%.2f", stat.kd)) KD · \(stat.avgACS) ACS")
					.font(.caption2.monospacedDigit())
					.foregroundStyle(.white.opacity(Double(0.65)))
			}
		}
		.padding(10)
		.background(Color.white.opacity(Double(0.07)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
	}
}

// MARK: - Shared Helpers

func wrappedStatChip(title: String, value: String, tint: Color) -> some View {
	VStack(alignment: .leading, spacing: 3) {
		Text(title)
			.font(.system(size: 9, weight: .black))
			.tracking(0.9)
			.foregroundStyle(.white.opacity(Double(0.6)))
			.lineLimit(1)
		Text(value)
			.font(.headline.weight(.black).monospacedDigit())
			.foregroundStyle(tint)
			.lineLimit(1)
			.minimumScaleFactor(0.75)
	}
	.frame(maxWidth: .infinity, alignment: .leading)
	.padding(11)
	.background(Color.white.opacity(Double(0.08)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
	.overlay {
		RoundedRectangle(cornerRadius: 14, style: .continuous)
			.strokeBorder(.white.opacity(Double(0.12)), lineWidth: 0.75)
	}
}

private func personaColor(_ tintName: String) -> Color {
	switch tintName {
	case "gold": return .valorantGold
	case "red": return .valorantRed
	case "green": return .valorantPositive
	default: return .valorantBlue
	}
}

extension View {
	func wrappedFrostedCard(tint: Color = .white) -> some View {
		padding(14)
			.frame(maxWidth: .infinity, alignment: .leading)
			.background(Color.white.opacity(Double(0.08)), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
			.overlay {
				RoundedRectangle(cornerRadius: 18, style: .continuous)
					.strokeBorder(tint.opacity(Double(0.26)), lineWidth: 0.9)
			}
	}
}
