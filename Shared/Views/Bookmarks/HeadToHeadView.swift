import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct HeadToHeadView: View {
	let myUserID: User.ID
	let opponentUserID: User.ID

	@LocalData var myIdentity: Player.Identity?
	@LocalData var mySummary: CareerSummary?
	@LocalData var opponentIdentity: Player.Identity?
	@LocalData var opponentSummary: CareerSummary?

	@Environment(\.valorantLoad) private var load
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme

	@State private var scope: HeadToHeadQueueScope = .all
	@State private var matchLimit = 20
	@State private var myMatches: [MatchDetails] = []
	@State private var opponentMatches: [MatchDetails] = []
	@State private var comparison: HeadToHeadComparison?
	@State private var isLoading = true
	@State private var loadError: String?

	private let matchLimitOptions = [20, 40, 60]

	init(myUserID: User.ID, opponentUserID: User.ID) {
		self.myUserID = myUserID
		self.opponentUserID = opponentUserID
		self._myIdentity = .init(id: myUserID)
		self._mySummary = .init(id: myUserID)
		self._opponentIdentity = .init(id: opponentUserID)
		self._opponentSummary = .init(id: opponentUserID)
	}

	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 18) {
				playersHeaderCard

				VStack(spacing: 8) {
					Picker("Mode", selection: $scope) {
						ForEach(HeadToHeadQueueScope.allCases) { item in
							Text(item.label).tag(item)
						}
					}
					.pickerStyle(.segmented)

					HStack(spacing: 8) {
						Text("Matches")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.secondary)
						Picker("Matches", selection: $matchLimit) {
							ForEach(matchLimitOptions, id: \.self) { count in
								Text("\(count)").tag(count)
							}
						}
						.pickerStyle(.segmented)
						if isLoading && comparison != nil {
							ProgressView()
								.scaleEffect(0.75)
						}
					}
				}

				Group {
					if isLoading && comparison == nil {
						VStack(alignment: .leading, spacing: 16) {
							VStack(alignment: .leading, spacing: 8) {
								ReconSectionHeader("Core Stats", systemImage: "chart.bar.xaxis") {
									Text("10 vs 10 games")
										.font(.caption2.weight(.bold).monospacedDigit())
										.foregroundStyle(.secondary)
								}
								
								VStack(spacing: 12) {
									ForEach(0..<4, id: \.self) { _ in
										VStack(spacing: 6) {
											HStack {
												Text("1.18")
													.font(.subheadline.weight(.bold).monospacedDigit())
												Spacer()
												Text("K/D")
													.font(.system(size: 10.5, weight: .bold))
													.foregroundStyle(.secondary)
												Spacer()
												Text("1.05")
													.font(.subheadline.weight(.bold).monospacedDigit())
											}
											Capsule()
												.fill(Color.secondary.opacity(Double(0.18)))
												.frame(height: 6)
										}
									}
								}
								.padding(14)
								.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
							}
							
							VStack(alignment: .leading, spacing: 8) {
								ReconSectionHeader("Common Maps", systemImage: "map.fill")
								ForEach(0..<3, id: \.self) { _ in
									HStack {
										Text("Ascent")
											.font(.subheadline.weight(.semibold))
										Spacer()
										Text("60% vs 45%")
											.font(.caption.monospacedDigit())
											.foregroundStyle(.secondary)
									}
									.padding(12)
									.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
								}
							}
						}
						.redacted(reason: .placeholder)
						.accessibilityLabel("Loading head-to-head comparison")
						.transition(.opacity)
					} else if let loadError, comparison == nil {
						VStack(spacing: 8) {
							Image(systemName: "exclamationmark.triangle.fill")
								.font(.title2)
								.foregroundStyle(.orange)
							Text("Couldn't compare players")
								.font(.headline.weight(.bold))
							Text(loadError)
								.font(.caption)
								.foregroundStyle(.secondary)
								.multilineTextAlignment(.center)
						}
						.frame(maxWidth: .infinity)
						.padding(24)
						.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
						.transition(.opacity)
					} else if let data = comparison {
						Group {
							coreStatsCard(data)
							commonMapsSection(data.commonMaps)
							commonAgentsSection(data.commonAgents)
						}
						.transition(.opacity)
					}
				}
				.skeletonCrossfade(value: comparison != nil || !isLoading)
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Head-to-Head")
		.navigationBarTitleDisplayMode(.inline)
		.withLocalData($myIdentity, id: myUserID)
		.withLocalData($mySummary, id: myUserID, shouldAutoUpdate: true)
		.withLocalData($opponentIdentity, id: opponentUserID)
		.withLocalData($opponentSummary, id: opponentUserID, shouldAutoUpdate: true)
		.task(id: matchLimit) {
			await loadComparisonData(limit: matchLimit)
		}
		.onChange(of: scope) { newScope in
			recomputeComparison(scope: newScope)
		}
	}

	private var playersHeaderCard: some View {
		HStack(alignment: .center, spacing: 12) {
			playerHeaderColumn(
				userID: myUserID,
				identity: myIdentity,
				summary: mySummary,
				badge: "YOU",
				tint: .accentColor
			)

			Text("VS")
				.font(.caption.weight(.black))
				.foregroundStyle(.secondary)
				.padding(.horizontal, 8)
				.padding(.vertical, 5)
				.background(Color.tertiaryGroupedBackground, in: Capsule())

			playerHeaderColumn(
				userID: opponentUserID,
				identity: opponentIdentity,
				summary: opponentSummary,
				badge: "OPP",
				tint: .valorantRed
			)
		}
		.padding(14)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}

	private func playerHeaderColumn(
		userID: User.ID,
		identity: Player.Identity?,
		summary: CareerSummary?,
		badge: LocalizedStringKey,
		tint: Color
	) -> some View {
		VStack(spacing: 8) {
			ZStack(alignment: .topTrailing) {
				Group {
					if let identity {
						PlayerCardImage.small(identity.cardID)
					} else {
						ZStack {
							Color.primary.opacity(Double(0.08))
							Image(systemName: "person.fill")
								.font(.title2)
								.foregroundStyle(.secondary)
						}
					}
				}
				.frame(width: 60, height: 60)
				.clipShape(RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
				.cardStroke(AppRadius.compactCard, colorScheme: colorScheme)

				Text(badge)
					.font(.system(size: 8.5, weight: .black))
					.foregroundStyle(.white)
					.padding(.horizontal, 5)
					.padding(.vertical, 2)
					.background(tint, in: Capsule())
					.offset(x: 4, y: -4)
			}

			UserLabel(userID: userID, shouldAutoUpdate: false)
				.font(.caption.weight(.bold))
				.lineLimit(1)
				.minimumScaleFactor(0.8)

			RankInfoView(summary: summary, size: 42)
		}
		.frame(maxWidth: .infinity)
	}

	private func coreStatsCard(_ data: HeadToHeadComparison) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("Core Stats", systemImage: "chart.bar.xaxis") {
				Text("\(data.me.matchesAnalyzed) vs \(data.opponent.matchesAnalyzed) games")
					.font(.caption2.weight(.bold).monospacedDigit())
					.foregroundStyle(.secondary)
			}

			VStack(spacing: 12) {
				statComparisonRow(
					title: "K/D",
					myValue: data.me.kd,
					oppValue: data.opponent.kd,
					format: { String(format: "%.2f", $0) }
				)
				statComparisonRow(
					title: "HS%",
					myValue: data.me.hsPercent,
					oppValue: data.opponent.hsPercent,
					format: { "\(Int($0.rounded()))%" }
				)
				statComparisonRow(
					title: "Win Rate",
					myValue: data.me.winRate,
					oppValue: data.opponent.winRate,
					format: { "\(Int($0.rounded()))%" }
				)
				statComparisonRow(
					title: "Avg ACS",
					myValue: data.me.acs.map(Double.init),
					oppValue: data.opponent.acs.map(Double.init),
					format: { "\(Int($0.rounded()))" }
				)
			}
			.padding(14)
			.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		}
	}

	private func statComparisonRow(
		title: LocalizedStringKey,
		myValue: Double?,
		oppValue: Double?,
		format: (Double) -> String
	) -> some View {
		let myText = myValue.map(format) ?? "—"
		let oppText = oppValue.map(format) ?? "—"
		let meLeads = (myValue ?? Double(-1)) > (oppValue ?? Double(-1))
		let oppLeads = (oppValue ?? Double(-1)) > (myValue ?? Double(-1))
		let total = max(Double(0.001), (myValue ?? Double(0)) + (oppValue ?? Double(0)))
		let myFraction = (myValue != nil || oppValue != nil) ? CGFloat((myValue ?? Double(0)) / total) : 0.5

		return VStack(spacing: 6) {
			HStack {
				Text(myText)
					.font(.subheadline.weight(.bold).monospacedDigit())
					.foregroundStyle(meLeads ? Color.valorantPositive : .primary)
				Spacer()
				Text(title)
					.font(.system(size: 10.5, weight: .bold))
					.foregroundStyle(.secondary)
				Spacer()
				Text(oppText)
					.font(.subheadline.weight(.bold).monospacedDigit())
					.foregroundStyle(oppLeads ? Color.valorantRed : .primary)
			}

			GeometryReader { geo in
				let clamped = min(max(myFraction, 0.08), 0.92)
				HStack(spacing: 3) {
					Capsule()
						.fill(meLeads ? Color.valorantPositive : Color.accentColor.opacity(Double(0.45)))
						.frame(width: max(0, geo.size.width * clamped - 1.5))
					Capsule()
						.fill(oppLeads ? Color.valorantRed : Color.secondary.opacity(Double(0.35)))
						.frame(maxWidth: .infinity)
				}
			}
			.frame(height: 6)
		}
	}

	private func commonMapsSection(_ maps: [HeadToHeadCommonMap]) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("Common Maps", systemImage: "map.fill") {
				Text("\(maps.count)")
					.font(.caption2.weight(.bold).monospacedDigit())
					.foregroundStyle(.secondary)
			}

			if maps.isEmpty {
				Text("No shared maps in the analyzed matches.")
					.font(.caption)
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity, alignment: .leading)
					.padding(14)
					.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
			} else {
				VStack(spacing: 8) {
					ForEach(maps) { row in
						commonSplitRow(
							title: assets?.maps[row.mapID]?.displayName ?? String(localized: "Map"),
							myRecord: row.me,
							oppRecord: row.opponent
						) {
							MapImage.splash(row.mapID, bucket: .medium)
								.aspectRatio(contentMode: .fill)
								.frame(width: 48, height: 28)
								.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
						}
					}
				}
				.padding(12)
				.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
			}
		}
	}

	private func commonAgentsSection(_ agents: [HeadToHeadCommonAgent]) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("Common Agents", systemImage: "person.2.fill") {
				Text("\(agents.count)")
					.font(.caption2.weight(.bold).monospacedDigit())
					.foregroundStyle(.secondary)
			}

			if agents.isEmpty {
				Text("No shared agents in the analyzed matches.")
					.font(.caption)
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity, alignment: .leading)
					.padding(14)
					.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
			} else {
				VStack(spacing: 8) {
					ForEach(agents) { row in
						commonSplitRow(
							title: assets?.agents[row.agentID]?.displayName ?? String(localized: "Agent"),
							myRecord: row.me,
							oppRecord: row.opponent
						) {
							AgentImage.icon(row.agentID, teamID: nil)
								.frame(width: 30, height: 30)
								.clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
						}
					}
				}
				.padding(12)
				.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
			}
		}
	}

	private func commonSplitRow<Leading: View>(
		title: String,
		myRecord: HeadToHeadSplitRecord,
		oppRecord: HeadToHeadSplitRecord,
		@ViewBuilder leading: () -> Leading
	) -> some View {
		let myWR = myRecord.winRate.map { "\(Int($0.rounded()))%" } ?? "—"
		let oppWR = oppRecord.winRate.map { "\(Int($0.rounded()))%" } ?? "—"
		let myKD = myRecord.kd.map { String(format: "%.2f", $0) } ?? "—"
		let oppKD = oppRecord.kd.map { String(format: "%.2f", $0) } ?? "—"

		return HStack(spacing: 10) {
			VStack(alignment: .leading, spacing: 1) {
				Text("\(myWR) WR")
					.font(.caption.weight(.bold).monospacedDigit())
					.foregroundStyle(.primary)
				Text("\(myKD) KD · \(myRecord.matches)g")
					.font(.system(size: 10, weight: .medium).monospacedDigit())
					.foregroundStyle(.secondary)
			}
			.frame(width: 78, alignment: .leading)

			Spacer(minLength: 4)

			VStack(spacing: 3) {
				leading()
				Text(title)
					.font(.system(size: 10, weight: .bold))
					.foregroundStyle(.primary)
					.lineLimit(1)
			}

			Spacer(minLength: 4)

			VStack(alignment: .trailing, spacing: 1) {
				Text("\(oppWR) WR")
					.font(.caption.weight(.bold).monospacedDigit())
					.foregroundStyle(.primary)
				Text("\(oppKD) KD · \(oppRecord.matches)g")
					.font(.system(size: 10, weight: .medium).monospacedDigit())
					.foregroundStyle(.secondary)
			}
			.frame(width: 78, alignment: .trailing)
		}
		.padding(9)
		.background(
			Color.tertiaryGroupedBackground.opacity(Double(0.55)),
			in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
		)
	}

	private func loadComparisonData(limit: Int) async {
		isLoading = true
		loadError = nil
		defer { isLoading = false }

		do {
			async let myList = fetchRecentMatchDetails(for: myUserID, limit: limit)
			async let oppList = fetchRecentMatchDetails(for: opponentUserID, limit: limit)
			let (loadedMy, loadedOpp) = try await (myList, oppList)
			guard !Task.isCancelled else { return }
			myMatches = loadedMy
			opponentMatches = loadedOpp
			let built = await buildComparisonAsync(
				myDetails: loadedMy,
				oppDetails: loadedOpp,
				scope: scope
			)
			guard !Task.isCancelled else { return }
			comparison = built
		} catch {
			if !Task.isCancelled {
				loadError = error.localizedDescription
			}
		}
	}

	private func recomputeComparison(scope newScope: HeadToHeadQueueScope) {
		let myDetails = myMatches
		let oppDetails = opponentMatches
		guard !myDetails.isEmpty || !oppDetails.isEmpty else { return }
		Task {
			let built = await buildComparisonAsync(
				myDetails: myDetails,
				oppDetails: oppDetails,
				scope: newScope
			)
			comparison = built
		}
	}

	private func buildComparisonAsync(
		myDetails: [MatchDetails],
		oppDetails: [MatchDetails],
		scope: HeadToHeadQueueScope
	) async -> HeadToHeadComparison {
		let myID = myUserID
		let oppID = opponentUserID
		return await Task.detached(priority: .userInitiated) {
			HeadToHeadBuilder.build(
				myUserID: myID,
				myDetails: myDetails,
				opponentUserID: oppID,
				opponentDetails: oppDetails,
				scope: scope
			)
		}.value
	}

	private func fetchRecentMatchDetails(for userID: User.ID, limit: Int) async throws -> [MatchDetails] {
		let provider = LocalDataProvider.shared
		var list = await provider.matchListManager.cachedObject(for: userID) ?? MatchList(userID: userID)
		if let client = loadClientFromEnvironment() {
			try? await client.loadMatches(for: &list)
			if list.matches.count < limit && list.canLoadOlderMatches {
				try? await client.loadOlderMatches(for: &list)
			}
			provider.matchListManager.store(list, asOf: .now)
			let targetIDs = Array(list.matches.prefix(limit).map(\.id))
			try? await client.fetchMatchDetails(for: targetIDs)
		}

		let targetIDs = Array(list.matches.prefix(limit).map(\.id))
		var loaded: [MatchDetails] = []
		loaded.reserveCapacity(targetIDs.count)
		for id in targetIDs {
			if let details = await provider.matchDetailsManager.cachedObject(for: id) {
				loaded.append(details)
			}
		}
		return loaded
	}

	@EnvironmentObject private var accountManager: AccountManager

	private func loadClientFromEnvironment() -> ValorantClient? {
		accountManager.activeAccount?.client
	}
}
