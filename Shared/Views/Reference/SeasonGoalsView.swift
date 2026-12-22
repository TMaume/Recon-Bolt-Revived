import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct SeasonGoalsView: View {
	@EnvironmentObject private var goalStore: SeasonGoalStore
	@EnvironmentObject private var accountManager: AccountManager
	@Environment(\.seasons) private var seasons
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@LocalData var summary: CareerSummary?
	@LocalData var matchList: MatchList?
	
	@State private var showingPickerSheet = false
	@State private var showingRemoveAlert = false
	
	private var userID: User.ID? {
		accountManager.activeAccount?.id
	}
	
	var body: some View {
		let currentAct = seasons?.currentAct()
		let activeGoal = userID.flatMap { goalStore.goal(for: $0, actID: currentAct?.id) }
		
		Group {
			if userID != nil, let activeGoal {
				let trajectory = SeasonGoalStore.compute(
					goal: activeGoal,
					summary: summary,
					matchList: matchList,
					currentAct: currentAct,
					seasons: seasons
				)
				
				ScrollView {
					VStack(spacing: 14) {
						if trajectory.isPreviousAct {
							previousActBanner(currentAct: currentAct)
						}
						
						if trajectory.gamesNeededForRating > 0 && trajectory.currentTier < 3 {
							placementsNoticeCard(gamesNeeded: trajectory.gamesNeededForRating)
						}
						
						heroCard(goal: activeGoal, trajectory: trajectory, currentAct: currentAct)
						statsSummaryCard(goal: activeGoal, trajectory: trajectory)
						SeasonGoalClimbCard(
							trajectory: trajectory,
							currentAct: currentAct,
							rankColor: tierColor(for: trajectory.targetTier)
						)
						paceCard(trajectory: trajectory)
						
						if !trajectory.recentChanges.isEmpty {
							recentFormCard(trajectory: trajectory)
						}
						
						if !trajectory.actRankedMatches.isEmpty {
							rankRatingCard(trajectory: trajectory)
						}
						
						let lowestImm = SeasonGoalStore.lowestImmortalTier(in: seasons?.currentTiers())
						if activeGoal.targetTier > lowestImm {
							Text("Immortal+ milestones use standard 100 / 200 RR steps and a 450 RR baseline for Radiant.")
								.font(.caption)
								.foregroundStyle(.secondary)
								.frame(maxWidth: .infinity, alignment: .leading)
								.padding(.horizontal, 4)
						}
					}
					.padding(.horizontal, 16)
					.padding(.vertical, 12)
				}
			} else if let userID {
				let rank = SeasonGoalStore.currentRank(summary: summary, matchList: matchList, act: currentAct)
				SeasonGoalPickerContent(
					accountID: userID,
					currentAct: currentAct,
					currentTier: rank.tier,
					currentRR: rank.rr,
					initialTargetTier: defaultTargetTier(above: rank.tier),
					isSheet: false,
					onSaved: {}
				)
			} else {
				ScrollView {
					signedOutCard
						.padding(.horizontal, 16)
						.padding(.vertical, 12)
				}
			}
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Season Goals")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			if userID != nil, let activeGoal {
				ToolbarItem(placement: .primaryAction) {
					Menu {
						Button {
							showingPickerSheet = true
						} label: {
							Label("Change Target Rank", systemImage: "arrow.triangle.2.circlepath")
						}
						
						Button {
							goalStore.toggleShowOnProfile(id: activeGoal.id)
						} label: {
							if activeGoal.showsOnProfile {
								Label("Shown on Profile", systemImage: "checkmark")
							} else {
								Label("Show on Profile", systemImage: "person.crop.square")
							}
						}
						
						Divider()
						
						Button(role: .destructive) {
							showingRemoveAlert = true
						} label: {
							Label("Remove Goal", systemImage: "trash")
						}
					} label: {
						Image(systemName: "ellipsis.circle")
					}
				}
			}
		}
		.sheet(isPresented: $showingPickerSheet) {
			if let userID {
				let rank = SeasonGoalStore.currentRank(summary: summary, matchList: matchList, act: currentAct)
				NavigationStack {
					SeasonGoalPickerContent(
						accountID: userID,
						currentAct: currentAct,
						currentTier: rank.tier,
						currentRR: rank.rr,
						initialTargetTier: activeGoal?.targetTier ?? defaultTargetTier(above: rank.tier),
						isSheet: true,
						onSaved: { showingPickerSheet = false }
					)
					.background(Color.groupedBackground.ignoresSafeArea())
					.navigationTitle("Edit Season Goal")
					.navigationBarTitleDisplayMode(.inline)
					.toolbar {
						ToolbarItem(placement: .cancellationAction) {
							Button("Cancel") { showingPickerSheet = false }
						}
					}
				}
			}
		}
		.alert("Remove Season Goal?", isPresented: $showingRemoveAlert) {
			Button("Remove", role: .destructive) {
				if let id = activeGoal?.id {
					goalStore.removeGoal(id: id)
				}
			}
			Button("Cancel", role: .cancel) {}
		} message: {
			Text("Your saved progress baseline for this act will be cleared.")
		}
		.modifier(GoalLocalDataBinder(userID: userID, summary: $summary, matchList: $matchList))
	}
	
	private func defaultTargetTier(above currentTier: Int) -> Int {
		let sorted = (seasons?.currentTiers()?.tiers.values.filter { $0.number >= 3 }.map(\.number).sorted()) ?? Array(3...27)
		if let next = sorted.first(where: { $0 >= max(15, currentTier + 2) }) {
			return next
		}
		return sorted.last ?? 24
	}
	
	private func tierColor(for tier: Int) -> Color {
		let info = seasons?.currentTierInfo(number: tier)
		return info?.backgroundColor?.opaque() ?? info?.color?.opaque() ?? Color.accentColor
	}
	
	private var signedOutCard: some View {
		VStack(spacing: 12) {
			Image(systemName: "person.crop.circle.badge.exclamationmark")
				.font(.largeTitle)
				.foregroundStyle(Color.accentColor)
			Text("Not Signed In")
				.font(.headline)
			Text("Sign in to set a rank goal for the current act.")
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.multilineTextAlignment(.center)
		}
		.frame(maxWidth: .infinity)
		.padding(24)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
		.cardStroke(AppRadius.card, colorScheme: colorScheme)
	}
	
	private func previousActBanner(currentAct: Act?) -> some View {
		HStack(spacing: 12) {
			Image(systemName: "clock.arrow.circlepath")
				.font(.title3)
				.foregroundStyle(.orange)
			VStack(alignment: .leading, spacing: 2) {
				Text("Goal From Previous Act")
					.font(.subheadline.weight(.semibold))
				Text("Update your goal for \(currentAct?.shortDisplayLabel ?? String(localized: "the current act")).")
					.font(.caption)
					.foregroundStyle(.secondary)
			}
			Spacer()
			Button("Update") {
				showingPickerSheet = true
			}
			.buttonStyle(.borderedProminent)
			.controlSize(.small)
		}
		.padding(14)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
		.cardStroke(AppRadius.compactCard, colorScheme: colorScheme)
	}
	
	private func placementsNoticeCard(gamesNeeded: Int) -> some View {
		HStack(spacing: 10) {
			Image(systemName: "info.circle.fill")
				.foregroundStyle(Color.accentColor)
			(gamesNeeded == 1
				? Text("Complete 1 more placement match to lock your starting rank for this act.")
				: Text("Complete \(gamesNeeded) more placement matches to lock your starting rank for this act."))
				.font(.caption)
				.foregroundStyle(.secondary)
			Spacer()
		}
		.padding(12)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
		.cardStroke(AppRadius.nested, colorScheme: colorScheme)
	}
	
	private func heroCard(goal: SeasonGoal, trajectory: SeasonGoalTrajectory, currentAct: Act?) -> some View {
		let rankColor = tierColor(for: goal.targetTier)
		let actTitle = currentAct?.shortDisplayLabel ?? String(localized: "CURRENT ACT")
		let endText = currentAct?.timeSpan.end.formatted(.dateTime.day().month(.abbreviated)) ?? "—"
		let setText = goal.createdAt.formatted(.dateTime.day().month(.abbreviated))
		
		return VStack(spacing: 0) {
			HStack(alignment: .center, spacing: 14) {
				VStack(alignment: .leading, spacing: 6) {
					Text("GOAL · \(actTitle)")
						.font(.caption.weight(.bold))
						.foregroundStyle(.white.opacity(Double(0.75)))
					
					Text(trajectory.targetTierName.uppercased())
						.font(.title.weight(.heavy))
						.foregroundStyle(.white)
						.lineLimit(1)
						.minimumScaleFactor(0.75)
					
					HStack(spacing: 6) {
						Image(systemName: "hourglass")
							.font(.subheadline.weight(.semibold))
						(trajectory.daysLeft == 1 ? Text("1 day left") : Text("\(trajectory.daysLeft) days left"))
							.font(.headline.weight(.bold).monospacedDigit())
					}
					.foregroundStyle(.white)
					
					Text("Act ends \(endText) · Goal set \(setText)")
						.font(.caption)
						.foregroundStyle(.white.opacity(Double(0.75)))
				}
				
				Spacer(minLength: 8)
				
				SeasonGoalRingIcon(
					tier: goal.targetTier,
					progress: trajectory.progress,
					ringColor: .white,
					size: 84
				)
			}
			.padding(18)
			
			statusStrip(trajectory: trajectory)
		}
		.background(
			LinearGradient(
				colors: [
					rankColor.opacity(Double(0.62)),
					rankColor.opacity(Double(0.32)),
					Color(red: 0.10, green: 0.11, blue: 0.14),
				],
				startPoint: .topTrailing,
				endPoint: .bottomLeading
			)
		)
		.clipShape(RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
				.strokeBorder(rankColor.opacity(Double(0.38)), lineWidth: 1)
		}
		.environment(\.colorScheme, .dark)
	}
	
	@ViewBuilder
	private func statusStrip(trajectory: SeasonGoalTrajectory) -> some View {
		let info: (icon: String, color: Color, title: String, subtitle: String) = {
			switch trajectory.status {
			case .reached:
				return (
					"checkmark.seal.fill",
					.valorantPositive,
					String(localized: "Goal Reached"),
					String(localized: "You hit \(trajectory.targetTierName)!")
				)
			case .onTrack(let date):
				let d = date.formatted(.dateTime.day().month(.abbreviated))
				return (
					"calendar.badge.checkmark",
					.valorantPositive,
					String(localized: "On Track"),
					String(localized: "At this pace you'd reach it around \(d).")
				)
			case .behindPace(let date):
				let sub: String = {
					if let date {
						return String(localized: "At this pace you'd reach it around \(date.formatted(.dateTime.day().month(.abbreviated))).")
					}
					return String(localized: "Pick up your pace slightly to hit the goal before the act ends.")
				}()
				return ("exclamationmark.triangle.fill", .orange, String(localized: "Behind Pace"), sub)
			case .negativePace:
				return (
					"exclamationmark.triangle.fill",
					.orange,
					String(localized: "Behind Pace"),
					String(localized: "You're not gaining RR on average right now. Turn the trend around and the projection will update.")
				)
			case .needsMoreData(let played, let needed):
				let rem = max(1, needed - played)
				let msg = rem == 1
					? String(localized: "Play 1 more ranked match this act to project a finish date.")
					: String(localized: "Play \(rem) more ranked matches this act to project a finish date.")
				return (
					"chart.line.uptrend.xyaxis",
					.white.opacity(Double(0.75)),
					String(localized: "Needs More Matches"),
					msg
				)
			}
		}()
		
		HStack(alignment: .top, spacing: 10) {
			Image(systemName: info.icon)
				.font(.body.weight(.semibold))
				.foregroundStyle(info.color)
				.padding(.top, 1)
			
			VStack(alignment: .leading, spacing: 2) {
				Text(info.title)
					.font(.subheadline.weight(.bold))
					.foregroundStyle(info.color)
				Text(info.subtitle)
					.font(.caption)
					.foregroundStyle(.white.opacity(Double(0.85)))
			}
			Spacer()
		}
		.padding(.horizontal, 18)
		.padding(.vertical, 12)
		.background(Color.black.opacity(Double(0.28)))
	}
	
	private func statsSummaryCard(goal: SeasonGoal, trajectory: SeasonGoalTrajectory) -> some View {
		let setShort = goal.createdAt.formatted(.dateTime.day().month(.abbreviated))
		let pct = Int(round(trajectory.progress * Double(100)))
		let sinceText = trajectory.rrSinceSet >= 0 ? "+\(trajectory.rrSinceSet)" : "\(trajectory.rrSinceSet)"
		
		return HStack(spacing: 0) {
			statColumn(title: "To Go", value: "\(trajectory.rrToGo)", subtitle: "RR", valueColor: .primary)
			Divider().frame(height: 46).opacity(Double(0.35))
			statColumn(title: "Progress", value: "\(pct)%", subtitle: String(localized: "since \(setShort)"), valueColor: .primary)
			Divider().frame(height: 46).opacity(Double(0.35))
			statColumn(
				title: "Since Set",
				value: sinceText,
				subtitle: "RR",
				valueColor: trajectory.rrSinceSet > 0 ? .valorantPositive : trajectory.rrSinceSet < 0 ? .valorantRed : .primary
			)
		}
		.padding(.vertical, 14)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
		.cardStroke(AppRadius.card, colorScheme: colorScheme)
	}
	
	private func statColumn(title: LocalizedStringKey, value: String, subtitle: String, valueColor: Color) -> some View {
		VStack(spacing: 4) {
			Text(title)
				.font(.caption)
				.foregroundStyle(.secondary)
			Text(value)
				.font(.title2.bold().monospacedDigit())
				.foregroundStyle(valueColor)
			Text(subtitle)
				.font(.caption2)
				.foregroundStyle(.secondary)
		}
		.frame(maxWidth: .infinity)
	}
	
	private func paceCard(trajectory: SeasonGoalTrajectory) -> some View {
		let matchesPerDayActual = trajectory.matchesPlayed > 0
			? String(format: "%.1f", trajectory.matchesPerDay)
			: "—"
		let matchesPerDayNeeded = trajectory.requiredMatchesPerDay.map {
			String(localized: "needed \(String(format: "%.1f", $0))")
		}
		let matchesPerDaySub: String = {
			let daysText = trajectory.daysLeft == 1
				? String(localized: "1 day left")
				: String(localized: "\(trajectory.daysLeft) days left")
			if let left = trajectory.matchesLeft {
				return left == 1
					? String(localized: "≈ 1 match to go · \(daysText)")
					: String(localized: "≈ \(left) matches to go · \(daysText)")
			}
			return daysText
		}()
		
		let hasDecided = (trajectory.wins + trajectory.losses) > 0
		let winRateActual = hasDecided
			? String(format: "%.0f%%", trajectory.winRate * Double(100))
			: "—"
		let winRateNeeded = trajectory.requiredWinRate.map {
			String(localized: "needed \(String(format: "%.0f%%", $0 * Double(100)))")
		}
		
		let avgRRFormatted = trajectory.avgRRPerMatch >= Double(0)
			? String(format: "+%.1f", trajectory.avgRRPerMatch)
			: String(format: "%.1f", trajectory.avgRRPerMatch)
		let avgRRActual = trajectory.matchesPlayed > 0 ? avgRRFormatted : "—"
		let avgRRNeeded = trajectory.requiredAvgRRPerMatch.map {
			String(localized: "needed +\(String(format: "%.1f", $0))")
		}
		let netText = trajectory.netRRThisAct >= 0 ? "+\(trajectory.netRRThisAct)" : "\(trajectory.netRRThisAct)"
		let avgRRSub: String = {
			if let left = trajectory.matchesLeft {
				return left == 1
					? String(localized: "Net \(netText) RR this act · ≈ 1 match at this average")
					: String(localized: "Net \(netText) RR this act · ≈ \(left) matches at this average")
			}
			return String(localized: "Net \(netText) RR this act")
		}()
		
		let mpdScale = max(Double(1), max(trajectory.matchesPerDay, trajectory.requiredMatchesPerDay ?? Double(0)) * Double(1.25))
		let avgRRScale = max(Double(1), max(max(Double(0), trajectory.avgRRPerMatch), trajectory.requiredAvgRRPerMatch ?? Double(0)) * Double(1.25))
		
		return VStack(alignment: .leading, spacing: 16) {
			Text("Pace")
				.font(.headline)
			
			paceComparisonRow(
				title: "Matches per Day",
				actualText: matchesPerDayActual,
				neededText: matchesPerDayNeeded,
				actualFraction: trajectory.matchesPlayed > 0 ? trajectory.matchesPerDay / mpdScale : Double(0),
				neededFraction: trajectory.requiredMatchesPerDay.map { $0 / mpdScale },
				isMeetingTarget: trajectory.requiredMatchesPerDay.map { trajectory.matchesPerDay >= $0 } ?? (trajectory.matchesPerDay > Double(0)),
				subtitle: matchesPerDaySub
			)
			
			paceComparisonRow(
				title: "Win Rate",
				actualText: winRateActual,
				neededText: winRateNeeded,
				actualFraction: hasDecided ? trajectory.winRate : Double(0),
				neededFraction: trajectory.requiredWinRate,
				isMeetingTarget: trajectory.requiredWinRate.map { trajectory.winRate >= $0 } ?? (trajectory.winRate >= Double(0.5)),
				subtitle: String(localized: "Needed to arrive in time at your current play rate and your average gain and loss.")
			)
			
			paceComparisonRow(
				title: "Avg RR / Match",
				actualText: avgRRActual,
				neededText: avgRRNeeded,
				actualFraction: trajectory.matchesPlayed > 0 ? max(Double(0), trajectory.avgRRPerMatch) / avgRRScale : Double(0),
				neededFraction: trajectory.requiredAvgRRPerMatch.map { $0 / avgRRScale },
				isMeetingTarget: trajectory.requiredAvgRRPerMatch.map { trajectory.avgRRPerMatch >= $0 } ?? (trajectory.avgRRPerMatch > Double(0)),
				subtitle: avgRRSub
			)
			
			(trajectory.matchesPlayed == 1
				? Text("Based on 1 ranked match this act.")
				: Text("Based on \(trajectory.matchesPlayed) ranked matches this act."))
				.font(.caption)
				.foregroundStyle(.secondary)
		}
		.padding(16)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
		.cardStroke(AppRadius.card, colorScheme: colorScheme)
	}
	
	private func paceComparisonRow(
		title: LocalizedStringKey,
		actualText: String,
		neededText: String?,
		actualFraction: Double,
		neededFraction: Double?,
		isMeetingTarget: Bool,
		subtitle: String
	) -> some View {
		let clampedActual = min(Double(1), max(Double(0), actualFraction))
		let clampedNeeded = neededFraction.map { min(Double(1), max(Double(0), $0)) }
		let fillColor: Color = isMeetingTarget ? .valorantPositive : .orange
		
		return VStack(alignment: .leading, spacing: 6) {
			HStack(alignment: .firstTextBaseline, spacing: 8) {
				Text(title)
					.font(.subheadline.weight(.medium))
				Spacer()
				Text(actualText)
					.font(.subheadline.bold().monospacedDigit())
				if let neededText {
					Text(neededText)
						.font(.caption.monospacedDigit())
						.foregroundStyle(.secondary)
				}
			}
			
			GeometryReader { geo in
				let width = geo.size.width
				ZStack(alignment: .leading) {
					Capsule()
						.fill(Color.secondary.opacity(Double(0.22)))
						.frame(height: 6)
					
					if clampedActual > Double(0) {
						Capsule()
							.fill(fillColor)
							.frame(width: max(6, width * CGFloat(clampedActual)), height: 6)
					}
					
					if let clampedNeeded {
						RoundedRectangle(cornerRadius: 1, style: .continuous)
							.fill(Color.primary)
							.frame(width: 2.5, height: 12)
							.offset(x: max(0, min(width - 2.5, width * CGFloat(clampedNeeded) - 1.25)))
					}
				}
				.frame(height: 12)
			}
			.frame(height: 12)
			
			Text(subtitle)
				.font(.caption)
				.foregroundStyle(.secondary)
				.fixedSize(horizontal: false, vertical: true)
		}
	}
	
	private func recentFormCard(trajectory: SeasonGoalTrajectory) -> some View {
		let chronological = Array(trajectory.recentChanges.reversed())
		let windowCount = chronological.count
		let gainText = (trajectory.wins > 0) ? String(format: "+%.1f", trajectory.avgGain) : "—"
		let lossText = (trajectory.losses > 0) ? String(format: "-%.1f", trajectory.avgLoss) : "—"
		let momentumText: String = {
			guard let m = trajectory.momentumAvgRR else { return "—" }
			return m >= Double(0) ? String(format: "+%.1f", m) : String(format: "%.1f", m)
		}()
		let actAvgText = trajectory.avgRRPerMatch >= Double(0)
			? String(format: "+%.1f", trajectory.avgRRPerMatch)
			: String(format: "%.1f", trajectory.avgRRPerMatch)
		
		return VStack(alignment: .leading, spacing: 14) {
			HStack {
				Text("Recent Form")
					.font(.headline)
				Spacer()
				if trajectory.currentStreak != 0 {
					let isWin = trajectory.currentStreak > 0
					let count = abs(trajectory.currentStreak)
					let label = isWin ? String(localized: "\(count)-win streak") : String(localized: "\(count)-loss streak")
					HStack(spacing: 4) {
						Image(systemName: isWin ? "flame.fill" : "arrow.down.right")
						Text(label)
					}
					.font(.caption.weight(.semibold).monospacedDigit())
					.foregroundStyle(isWin ? Color.orange : Color.valorantRed)
				}
			}
			
			recentFormDivergingBars(changes: chronological)
			
			HStack(spacing: 0) {
				statColumn(title: "Avg RR Gain", value: gainText, subtitle: String(localized: "Per won match"), valueColor: .primary)
				Divider().frame(height: 44).opacity(Double(0.35))
				statColumn(title: "Avg RR Loss", value: lossText, subtitle: String(localized: "Per lost match"), valueColor: .primary)
				Divider().frame(height: 44).opacity(Double(0.35))
				statColumn(
					title: "Momentum",
					value: momentumText,
					subtitle: windowCount == 1 ? String(localized: "last 1 match") : String(localized: "last \(windowCount) matches"),
					valueColor: .primary
				)
			}
			.padding(.top, 2)
			
			VStack(alignment: .leading, spacing: 4) {
				(windowCount == 1
					? Text("Momentum: Avg RR over the last 1 match, vs \(actAvgText) act-wide")
					: Text("Momentum: Avg RR over the last \(windowCount) matches, vs \(actAvgText) act-wide"))
					.font(.caption)
					.foregroundStyle(.secondary)
				Text("\(trajectory.wins)W – \(trajectory.losses)L · Best run: \(trajectory.bestWinStreak)")
					.font(.caption.monospacedDigit())
					.foregroundStyle(.secondary)
			}
		}
		.padding(16)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
		.cardStroke(AppRadius.card, colorScheme: colorScheme)
	}
	
	private func recentFormDivergingBars(changes: [Int]) -> some View {
		let maxAbs = max(1, changes.map { abs($0) }.max() ?? 1)
		let halfHeight: CGFloat = 28
		
		return VStack(spacing: 6) {
			ZStack(alignment: .center) {
				Rectangle()
					.fill(Color.secondary.opacity(Double(0.25)))
					.frame(height: 1)
				
				HStack(alignment: .center, spacing: 6) {
					ForEach(Array(changes.enumerated()), id: \.offset) { _, delta in
						let ratio = CGFloat(abs(delta)) / CGFloat(maxAbs)
						let barHeight = delta == 0 ? CGFloat(2) : max(6, halfHeight * ratio)
						let color: Color = delta > 0 ? .valorantPositive : delta < 0 ? .valorantRed : .secondary
						
						VStack(spacing: 0) {
							if delta >= 0 {
								Spacer(minLength: 0)
								RoundedRectangle(cornerRadius: 3, style: .continuous)
									.fill(color)
									.frame(height: barHeight)
								Color.clear.frame(height: halfHeight)
							} else {
								Color.clear.frame(height: halfHeight)
								RoundedRectangle(cornerRadius: 3, style: .continuous)
									.fill(color)
									.frame(height: barHeight)
								Spacer(minLength: 0)
							}
						}
						.frame(maxWidth: .infinity)
						.frame(height: halfHeight * 2)
					}
				}
			}
			.frame(height: halfHeight * 2)
			
			HStack(spacing: 6) {
				ForEach(Array(changes.enumerated()), id: \.offset) { _, delta in
					Text(delta > 0 ? "+\(delta)" : "\(delta)")
						.font(.caption2.weight(.semibold).monospacedDigit())
						.foregroundStyle(.primary)
						.lineLimit(1)
						.minimumScaleFactor(0.7)
						.frame(maxWidth: .infinity)
				}
			}
			
			if changes.count > 1 {
				HStack {
					Text("Earlier")
					Spacer()
					Text("Latest")
				}
				.font(.caption2)
				.foregroundStyle(.secondary)
			}
		}
	}
	
	private func rankRatingCard(trajectory: SeasonGoalTrajectory) -> some View {
		VStack(alignment: .leading, spacing: 12) {
			Text("Rank Rating")
				.font(.headline)
			
			RankRatingChart(matches: trajectory.actRankedMatches)
		}
		.padding(16)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
		.cardStroke(AppRadius.card, colorScheme: colorScheme)
	}
}

private struct SeasonGoalClimbCard: View {
	let trajectory: SeasonGoalTrajectory
	let currentAct: Act?
	let rankColor: Color
	
	@Environment(\.colorScheme) private var colorScheme
	@State private var showAllDivisions = false
	
	var body: some View {
		VStack(alignment: .leading, spacing: 14) {
			HStack {
				Text("The Climb")
					.font(.headline)
				Spacer()
				Text("\(trajectory.currentTierName.uppercased())  \(trajectory.currentRR) RR")
					.font(.subheadline.weight(.semibold).monospacedDigit())
					.foregroundStyle(.secondary)
			}
			
			if !trajectory.divisions.isEmpty {
				HStack(spacing: 8) {
					CompetitiveTierImage(tier: trajectory.startDivisionTier, act: currentAct)
						.frame(width: 24, height: 24)
					
					HStack(spacing: 4) {
						ForEach(trajectory.divisions) { step in
							ZStack(alignment: .leading) {
								Capsule()
									.fill(Color.secondary.opacity(Double(0.22)))
								if step.fillFraction > Double(0) {
									HorizontalFillCapsuleShape(fraction: step.fillFraction, minWidth: 6)
										.fill(rankColor)
								}
							}
							.frame(height: 7)
						}
					}
					
					CompetitiveTierImage(tier: trajectory.targetTier, act: currentAct)
						.frame(width: 24, height: 24)
				}
			}
			
			if let next = trajectory.nextDivision {
				HStack(spacing: 12) {
					CompetitiveTierImage(tier: next.tier, act: currentAct)
						.frame(width: 32, height: 32)
					
					VStack(alignment: .leading, spacing: 2) {
						Text("NEXT DIVISION")
							.font(.caption2.weight(.semibold))
							.foregroundStyle(.secondary)
						Text(next.name.uppercased())
							.font(.subheadline.weight(.bold))
						Text("\(next.rrToGo) RR to go")
							.font(.caption.monospacedDigit())
							.foregroundStyle(.secondary)
					}
					
					Spacer()
				}
			}
			
			if trajectory.divisions.count > 1 {
				Divider().opacity(Double(0.35))
				
				Button {
					withAnimation(.easeInOut(duration: Double(0.2))) {
						showAllDivisions.toggle()
					}
				} label: {
					HStack(spacing: 8) {
						Image(systemName: showAllDivisions ? "chevron.down" : "chevron.right")
							.font(.caption.weight(.bold))
							.foregroundStyle(Color.accentColor)
						Text("All \(trajectory.divisions.count) divisions")
							.font(.subheadline.weight(.medium))
							.foregroundStyle(.primary)
						Spacer()
					}
					.contentShape(Rectangle())
				}
				.buttonStyle(.plain)
			}
			
			if showAllDivisions && !trajectory.divisions.isEmpty {
				VStack(spacing: 8) {
					ForEach(trajectory.divisions) { step in
						HStack(spacing: 10) {
							CompetitiveTierImage(tier: step.tier, act: currentAct)
								.frame(width: 24, height: 24)
							Text(step.name)
								.font(.subheadline.weight(.medium))
							Spacer()
							if step.isCompleted {
								Label("Reached", systemImage: "checkmark.circle.fill")
									.font(.caption.weight(.semibold))
									.foregroundStyle(Color.valorantPositive)
							} else {
								Text("\(step.rrToReach) RR to go")
									.font(.caption.monospacedDigit())
									.foregroundStyle(.secondary)
							}
						}
					}
				}
			}
		}
		.padding(16)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
		.cardStroke(AppRadius.card, colorScheme: colorScheme)
	}
}

struct SeasonGoalRingIcon: View {
	var tier: Int
	var progress: Double
	var ringColor: Color = .white
	var size: CGFloat = 84
	
	@Environment(\.seasons) private var seasons
	
	var body: some View {
		let clamped = min(1, max(0, CGFloat(progress)))
		let lineWidth = max(4, size * 0.08)
		
		ZStack {
			Circle()
				.stroke(ringColor.opacity(Double(0.22)), lineWidth: lineWidth)
			
			Circle()
				.trim(from: 0, to: clamped)
				.stroke(
					ringColor,
					style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
				)
				.rotationEffect(.degrees(-90))
			
			CompetitiveTierImage(tier: tier, act: seasons?.currentAct())
				.padding(size * 0.2)
		}
		.frame(width: size, height: size)
	}
}

/// Compact Season Goal card rendered on Career Profile when `showsOnProfile == true`.
struct SeasonGoalProgressModule: View {
	var goal: SeasonGoal
	var trajectory: SeasonGoalTrajectory
	var currentAct: Act?
	
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		NavigationLink {
			SeasonGoalsView()
		} label: {
			HStack(spacing: 12) {
				SeasonGoalRingIcon(
					tier: goal.targetTier,
					progress: trajectory.progress,
					ringColor: .accentColor,
					size: 46
				)
				
				VStack(alignment: .leading, spacing: 3) {
					HStack(spacing: 6) {
						Text("Season Goal")
							.font(.subheadline.weight(.semibold))
						Text("· \(trajectory.targetTierName)")
							.font(.subheadline.weight(.bold))
							.foregroundStyle(Color.accentColor)
					}
					
					Text(subtitleText)
						.font(.caption.monospacedDigit())
						.foregroundStyle(.secondary)
				}
				
				Spacer()
				
				Image(systemName: "chevron.right")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
			}
			.padding(14)
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
			.cardStroke(AppRadius.compactCard, colorScheme: colorScheme)
		}
		.buttonStyle(.tactileRow)
	}
	
	private var subtitleText: String {
		let pct = Int(round(trajectory.progress * Double(100)))
		switch trajectory.status {
		case .reached:
			return String(localized: "Goal reached! (\(pct)%)")
		case .onTrack:
			return String(localized: "\(trajectory.rrToGo) RR to go · \(pct)% · On Track")
		case .behindPace, .negativePace:
			return String(localized: "\(trajectory.rrToGo) RR to go · \(pct)% · Behind Pace")
		case .needsMoreData:
			return String(localized: "\(trajectory.rrToGo) RR to go · \(pct)%")
		}
	}
}

private struct SeasonGoalPickerContent: View {
	var accountID: User.ID
	var currentAct: Act?
	var currentTier: Int
	var currentRR: Int
	var initialTargetTier: Int
	var isSheet: Bool
	var onSaved: () -> Void
	
	@EnvironmentObject private var goalStore: SeasonGoalStore
	@Environment(\.seasons) private var seasons
	@Environment(\.colorScheme) private var colorScheme
	@State private var selectedTier: Int = 18
	@State private var initializedSelection = false
	
	var body: some View {
		let tiersCollection = seasons?.currentTiers()
		let allTiers = (tiersCollection?.tiers.values
			.filter { $0.number >= 3 }
			.sorted { $0.number < $1.number }) ?? []
		let candidateTiers = allTiers.filter { $0.number > currentTier }
		let displayTiers = candidateTiers.isEmpty ? allTiers : candidateTiers
		
		ScrollView {
			VStack(alignment: .leading, spacing: 16) {
				if !isSheet {
					VStack(alignment: .leading, spacing: 8) {
						if let currentAct {
							Text(currentAct.shortDisplayLabel)
								.font(.caption.weight(.bold))
								.foregroundStyle(Color.accentColor)
						}
						Text("Set a Season Goal")
							.font(.title2.bold())
						Text("Pick the rank you want to reach before the act ends. Recon Bolt projects whether you're on track from your ranked history.")
							.font(.subheadline)
							.foregroundStyle(.secondary)
					}
					.frame(maxWidth: .infinity, alignment: .leading)
					.padding(16)
					.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
					.cardStroke(AppRadius.card, colorScheme: colorScheme)
				}
				
				// Current Rank pill
				HStack(spacing: 12) {
					CompetitiveTierImage(tier: currentTier, act: currentAct)
						.frame(width: 36, height: 36)
					VStack(alignment: .leading, spacing: 2) {
						Text("CURRENT RANK")
							.font(.caption2.weight(.semibold))
							.foregroundStyle(.secondary)
						let rankName = tiersCollection?.tier(currentTier)?.name
							?? (currentTier == 0 ? String(localized: "Unranked") : String(localized: "Tier \(currentTier)"))
						Text(currentTier >= 3 ? String(localized: "\(rankName) · \(currentRR) RR") : rankName)
							.font(.subheadline.weight(.bold).monospacedDigit())
					}
					Spacer()
				}
				.padding(14)
				.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
				.cardStroke(AppRadius.compactCard, colorScheme: colorScheme)
				
				Text("TARGET RANK")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
					.padding(.horizontal, 4)
				
				if displayTiers.isEmpty {
					Text("Season rank tiers are still loading.")
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.padding()
				} else {
					LazyVStack(spacing: 8) {
						ForEach(displayTiers.reversed(), id: \.number) { tier in
							let isSelected = selectedTier == tier.number
							let curElo = SeasonGoalStore.elo(tier: currentTier, rr: currentRR, tiers: tiersCollection)
							let tgtElo = SeasonGoalStore.targetThresholdElo(for: tier.number, tiers: tiersCollection)
							let needed = max(0, tgtElo - curElo)
							
							Button {
								selectedTier = tier.number
							} label: {
								HStack(spacing: 12) {
									CompetitiveTierImage(tierInfo: tier)
										.frame(width: 34, height: 34)
									
									VStack(alignment: .leading, spacing: 2) {
										Text(tier.name)
											.font(.body.weight(.semibold))
											.foregroundStyle(.primary)
										if currentTier >= 3 && needed > 0 {
											Text("+\(needed) RR")
												.font(.caption.monospacedDigit())
												.foregroundStyle(.secondary)
										}
									}
									
									Spacer()
									
									Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
										.font(.title3)
										.foregroundStyle(isSelected ? Color.accentColor : Color.secondary.opacity(Double(0.45)))
								}
								.padding(.horizontal, 14)
								.padding(.vertical, 10)
								.background(
									isSelected ? Color.accentColor.opacity(Double(0.14)) : Color.secondaryGroupedBackground,
									in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous)
								)
								.overlay {
									RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous)
										.strokeBorder(
											isSelected ? Color.accentColor : Color.cardBorder(for: colorScheme),
											lineWidth: isSelected ? 1.5 : 0.5
										)
								}
							}
							.buttonStyle(.tactileRow)
						}
					}
				}
			}
			.padding(16)
		}
		.safeAreaInset(edge: .bottom) {
			VStack(spacing: 0) {
				Divider()
					.opacity(Double(0.45))
				Button {
					goalStore.setGoal(
						accountID: accountID,
						actID: currentAct?.id,
						targetTier: selectedTier,
						currentTier: currentTier,
						currentRR: currentRR,
						tiers: tiersCollection
					)
					onSaved()
				} label: {
					Text("Set Season Goal")
						.font(.headline)
						.foregroundStyle(.white)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 14)
						.background(Color.accentColor, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
				}
				.buttonStyle(.tactileRow)
				.disabled(displayTiers.isEmpty)
				.padding(.horizontal, 16)
				.padding(.vertical, 12)
			}
			.background(.bar)
		}
		.onAppear {
			guard !initializedSelection else { return }
			initializedSelection = true
			if displayTiers.contains(where: { $0.number == initialTargetTier }) {
				selectedTier = initialTargetTier
			} else if let mid = displayTiers.dropFirst(min(2, max(0, displayTiers.count - 1))).first {
				selectedTier = mid.number
			} else if let first = displayTiers.first {
				selectedTier = first.number
			}
		}
	}
}

private struct GoalLocalDataBinder: ViewModifier {
	var userID: User.ID?
	var summary: LocalData<CareerSummary>
	var matchList: LocalData<MatchList>
	
	func body(content: Content) -> some View {
		if let userID {
			content
				.withLocalData(summary, id: userID, shouldAutoUpdate: true)
				.withLocalData(matchList, id: userID, shouldAutoUpdate: true)
		} else {
			content
		}
	}
}
