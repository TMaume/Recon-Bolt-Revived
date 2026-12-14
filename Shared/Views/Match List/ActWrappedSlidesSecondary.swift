import SwiftUI
import ValorantAPI

// MARK: - Slide 4: Maps Spotlight

struct ActWrappedMapsSlide: View {
	let report: ActWrappedReport
	@Environment(\.assets) private var assets

	var body: some View {
		ScrollView(showsIndicators: false) {
			VStack(alignment: .leading, spacing: 16) {
				VStack(alignment: .leading, spacing: 4) {
					Text("BATTLEGROUNDS")
						.font(.system(size: 11, weight: .black))
						.tracking(1.3)
						.foregroundStyle(Color.valorantPositive)
					Text("Where You Dominated")
						.font(.title.weight(.black))
						.foregroundStyle(.white)
				}

				if let best = report.bestMap {
					mapSpotlightCard(label: "YOUR PLAYGROUND", mapStat: best, tint: .valorantPositive)
				}

				if let worst = report.worstMap {
					mapSpotlightCard(label: "KRYPTONITE MAP", mapStat: worst, tint: .valorantRed)
				}

				if report.mapBreakdown.count > 2 {
					VStack(alignment: .leading, spacing: 8) {
						Text("FULL ROTATION")
							.font(.system(size: 10.5, weight: .black))
							.tracking(1.1)
							.foregroundStyle(.white.opacity(Double(0.6)))

						ForEach(report.mapBreakdown.prefix(5)) { stat in
							mapBarRow(stat)
						}
					}
				}
			}
			.padding(.horizontal, 20)
			.padding(.vertical, 12)
		}
	}

	private func mapSpotlightCard(label: String, mapStat: ActWrappedMapStat, tint: Color) -> some View {
		let name = assets?.maps[mapStat.mapID]?.displayName ?? "Map"
		return ZStack(alignment: .bottomLeading) {
			MapImage.splash(mapStat.mapID)
				.scaledToFill()
				.frame(height: 118)
				.frame(maxWidth: .infinity)
				.clipped()
				.overlay {
					LinearGradient(
						colors: [.black.opacity(Double(0.25)), .black.opacity(Double(0.88))],
						startPoint: .top,
						endPoint: .bottom
					)
				}

			HStack(alignment: .bottom) {
				VStack(alignment: .leading, spacing: 2) {
					Text(label)
						.font(.system(size: 10, weight: .black))
						.tracking(1.1)
						.foregroundStyle(tint)
					Text(name)
						.font(.title2.weight(.black))
						.foregroundStyle(.white)
					Text("\(mapStat.wins)W–\(mapStat.losses)L · \(mapStat.avgACS) avg ACS")
						.font(.caption.weight(.semibold).monospacedDigit())
						.foregroundStyle(.white.opacity(Double(0.8)))
				}
				Spacer()
				Text(String(format: "%.0f%% WR", mapStat.winRate))
					.font(.title3.weight(.black).monospacedDigit())
					.foregroundStyle(tint)
			}
			.padding(14)
		}
		.clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: 18, style: .continuous)
				.strokeBorder(tint.opacity(Double(0.35)), lineWidth: 0.9)
		}
	}

	private func mapBarRow(_ stat: ActWrappedMapStat) -> some View {
		let name = assets?.maps[stat.mapID]?.displayName ?? "Map"
		return HStack(spacing: 10) {
			Text(name)
				.font(.caption.weight(.bold))
				.foregroundStyle(.white)
				.frame(width: 74, alignment: .leading)
				.lineLimit(1)

			GeometryReader { proxy in
				let fraction = min(max(CGFloat(stat.winRate) / 100, 0.06), 1)
				ZStack(alignment: .leading) {
					Capsule().fill(Color.white.opacity(Double(0.1)))
					Capsule()
						.fill(stat.winRate >= Double(50) ? Color.valorantPositive : Color.valorantRed)
						.frame(width: proxy.size.width * fraction)
				}
			}
			.frame(height: 8)

			Text(String(format: "%.0f%%", stat.winRate))
				.font(.caption.weight(.bold).monospacedDigit())
				.foregroundStyle(.white.opacity(Double(0.85)))
				.frame(width: 40, alignment: .trailing)
		}
	}
}

// MARK: - Slide 5: Highlights & Best Duo

struct ActWrappedHighlightsSlide: View {
	let report: ActWrappedReport

	var body: some View {
		ScrollView(showsIndicators: false) {
			VStack(alignment: .leading, spacing: 18) {
				VStack(alignment: .leading, spacing: 4) {
					Text("HIGHLIGHT REEL")
						.font(.system(size: 11, weight: .black))
						.tracking(1.3)
						.foregroundStyle(Color.valorantGold)
					Text("Moments That Defined Your Act")
						.font(.title.weight(.black))
						.foregroundStyle(.white)
				}

				LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
					highlightTile(icon: "crown.fill", title: "Aces", value: "\(report.acesCount)", tint: .valorantGold)
					highlightTile(
						icon: "shield.checkered",
						title: "Clutches Won",
						value: report.biggestClutchSize >= 2 ? "\(report.clutchesCount) (1v\(report.biggestClutchSize))" : "\(report.clutchesCount)",
						tint: .valorantPositive
					)
					highlightTile(icon: "star.circle.fill", title: "Match MVPs", value: "\(report.mvpCount)", tint: .valorantBlue)
					highlightTile(icon: "bolt.fill", title: "First Bloods", value: "\(report.firstBloodsCount)", tint: .valorantRed)
				}

				if report.longestWinStreak >= 2 {
					HStack(spacing: 12) {
						Image(systemName: "flame.fill")
							.font(.title2.weight(.bold))
							.foregroundStyle(.orange)
						VStack(alignment: .leading, spacing: 2) {
							Text("HOTTEST STREAK")
								.font(.system(size: 10, weight: .black))
								.tracking(1.1)
								.foregroundStyle(.orange)
							Text("\(report.longestWinStreak) Wins in a Row")
								.font(.headline.weight(.heavy))
								.foregroundStyle(.white)
						}
						Spacer()
					}
					.wrappedFrostedCard(tint: .orange)
				}

				duoCard
			}
			.padding(.horizontal, 20)
			.padding(.vertical, 12)
		}
	}

	private func highlightTile(icon: String, title: String, value: String, tint: Color) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			Image(systemName: icon)
				.font(.subheadline.weight(.bold))
				.foregroundStyle(tint)
			Text(value)
				.font(.title2.weight(.black).monospacedDigit())
				.foregroundStyle(.white)
				.minimumScaleFactor(0.7)
				.lineLimit(1)
			Text(title)
				.font(.caption.weight(.semibold))
				.foregroundStyle(.white.opacity(Double(0.68)))
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		.wrappedFrostedCard(tint: tint)
	}

	private var duoCard: some View {
		HStack(spacing: 14) {
			Image(systemName: report.bestDuo != nil ? "person.2.fill" : "person.fill")
				.font(.title2.weight(.bold))
				.foregroundStyle(Color.valorantBlue)
				.frame(width: 46, height: 46)
				.background(Color.valorantBlue.opacity(Double(0.18)), in: RoundedRectangle(cornerRadius: 13, style: .continuous))

			VStack(alignment: .leading, spacing: 2) {
				Text(report.bestDuo != nil ? "MOST TRUSTED DUO" : "SOLO QUEUE WARRIOR")
					.font(.system(size: 10, weight: .black))
					.tracking(1.1)
					.foregroundStyle(Color.valorantBlue)

				if let duo = report.bestDuo {
					Text(duo.displayName)
						.font(.headline.weight(.heavy))
						.foregroundStyle(.white)
					Text("\(duo.matches) games together · \(String(format: "%.0f%%", duo.winRate)) WR")
						.font(.caption.monospacedDigit())
						.foregroundStyle(.white.opacity(Double(0.75)))
				} else {
					Text("Solo Queue Grinder")
						.font(.headline.weight(.heavy))
						.foregroundStyle(.white)
					Text("You queued without a fixed party this Act.")
						.font(.caption)
						.foregroundStyle(.white.opacity(Double(0.75)))
				}
			}
			Spacer(minLength: 0)
		}
		.wrappedFrostedCard(tint: .valorantBlue)
	}
}

// MARK: - Slide 6: Rank Journey & Share CTA

struct ActWrappedSummarySlide: View {
	let report: ActWrappedReport
	let onShare: () -> Void

	@Environment(\.seasons) private var seasons

	var body: some View {
		ScrollView(showsIndicators: false) {
			VStack(alignment: .leading, spacing: 18) {
				VStack(alignment: .leading, spacing: 4) {
					Text("RANK JOURNEY")
						.font(.system(size: 11, weight: .black))
						.tracking(1.3)
						.foregroundStyle(Color.accentColor)
					Text("Your \(report.actTitle) Legacy")
						.font(.title.weight(.black))
						.foregroundStyle(.white)
				}

				if let journey = report.rankJourney {
					rankJourneyCard(journey)
				}

				summaryPosterPreview

				Button(action: onShare) {
					Label("Share 9:16 Story Card", systemImage: "square.and.arrow.up")
						.font(.headline.weight(.bold))
						.foregroundStyle(.white)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 15)
						.background(Color.accentColor, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
				}
				.buttonStyle(.reconCardPress)
			}
			.padding(.horizontal, 20)
			.padding(.vertical, 12)
		}
	}

	private func rankJourneyCard(_ journey: ActWrappedRankJourney) -> some View {
		let actObj = report.actID.flatMap { seasons?.act($0) }
		let displayTier = journey.currentTier ?? journey.peakTier ?? 0
		let tierInfo = seasons?.tierInfo(number: displayTier, in: actObj)
		let peakInfo = journey.peakTier.flatMap { seasons?.tierInfo(number: $0, in: actObj) }

		return HStack(spacing: 14) {
			CompetitiveTierImage(tier: displayTier, tierInfo: tierInfo, act: actObj)
				.frame(width: 58, height: 58)

			VStack(alignment: .leading, spacing: 4) {
				Text(tierInfo?.name ?? "Unranked")
					.font(.title3.weight(.black))
					.foregroundStyle(.white)
				if let rr = journey.currentRR, displayTier > 0 {
					Text("\(rr) RR · Net \(journey.netRR >= 0 ? "+\(journey.netRR)" : "\(journey.netRR)") RR")
						.font(.caption.weight(.bold).monospacedDigit())
						.foregroundStyle(journey.netRR >= 0 ? Color.valorantPositive : Color.valorantRed)
				}
				HStack(spacing: 8) {
					Text("\(journey.competitiveWins)W / \(journey.competitiveGames)G")
					if let peakInfo, peakInfo.number != displayTier {
						Text("· Peak \(peakInfo.name)")
					}
				}
				.font(.caption.monospacedDigit())
				.foregroundStyle(.white.opacity(Double(0.7)))
			}
			Spacer(minLength: 0)
		}
		.wrappedFrostedCard(tint: tierInfo?.color ?? .accentColor)
	}

	private var summaryPosterPreview: some View {
		VStack(alignment: .leading, spacing: 10) {
			HStack {
				Text("\(report.actTitle.uppercased()) RECAP")
					.font(.system(size: 10.5, weight: .black))
					.tracking(1.2)
					.foregroundStyle(Color.valorantGold)
				Spacer()
				Text(report.persona.title)
					.font(.caption2.weight(.bold))
					.foregroundStyle(.white)
					.padding(.horizontal, 8)
					.padding(.vertical, 3)
					.background(Color.white.opacity(Double(0.12)), in: Capsule())
			}

			HStack(spacing: 10) {
				wrappedStatChip(title: "HOURS", value: String(format: "%.1f", report.totalHours), tint: .white)
				wrappedStatChip(title: "K/D", value: String(format: "%.2f", report.kd), tint: .valorantBlue)
				wrappedStatChip(title: "ACS", value: "\(report.averageACS)", tint: .valorantGold)
			}
		}
		.wrappedFrostedCard()
	}
}
