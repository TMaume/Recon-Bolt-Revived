import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct SessionRecapView: View {
	var userID: User.ID
	var mergedUserIDs: Set<User.ID>?
	private let lazySource: (matches: [CompetitiveUpdate], detailsByID: [Match.ID: MatchDetails])?
	
	@LocalData var user: User?
	@LocalData var identity: Player.Identity?
	
	@Environment(\.assets) private var assets
	
	@State private var sessions: [PlaySession]
	@State private var tiltReportsBySessionID: [Date: TiltFatigueReport] = [:]
	@State private var isBuildingSessions: Bool
	@State private var selectedIndex = 0
	@State private var sharingSession: PlaySession?
	@StateObject private var warmupStore = WarmupRoutineStore.shared
	
	init(userID: User.ID, sessions: [PlaySession]) {
		self.userID = userID
		self.mergedUserIDs = nil
		self.lazySource = nil
		self._sessions = State(initialValue: sessions)
		self._isBuildingSessions = State(initialValue: false)
		self._user = .init(id: userID)
		self._identity = .init(id: userID)
	}
	
	init(
		userID: User.ID,
		mergedUserIDs: Set<User.ID>? = nil,
		matches: [CompetitiveUpdate],
		detailsByID: [Match.ID: MatchDetails]
	) {
		self.userID = userID
		self.mergedUserIDs = mergedUserIDs
		self.lazySource = (matches, detailsByID)
		self._sessions = State(initialValue: [])
		self._isBuildingSessions = State(initialValue: true)
		self._user = .init(id: userID)
		self._identity = .init(id: userID)
	}

	private var activeUserIDs: Set<User.ID> {
		let ids = mergedUserIDs ?? [userID]
		return ids.isEmpty ? [userID] : ids
	}
	
	private var activeSession: PlaySession? {
		guard !sessions.isEmpty else { return nil }
		let clamped = min(max(0, selectedIndex), sessions.count - 1)
		return sessions[clamped]
	}
	
	var body: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 18) {
				Group {
					if isBuildingSessions {
						SessionRecapSkeletonView()
							.transition(.opacity)
					} else if sessions.isEmpty {
						VStack(spacing: 10) {
							Image(systemName: "clock.badge.checkmark")
								.font(.system(size: 38, weight: .light))
								.foregroundStyle(.secondary)
							Text("No Session Activity Yet")
								.font(.headline.weight(.bold))
							Text("Open recent matches to cache their details and generate play-session recaps.")
								.font(.subheadline)
								.foregroundStyle(.secondary)
								.multilineTextAlignment(.center)
						}
						.frame(maxWidth: .infinity)
						.padding(28)
						.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
						.transition(.opacity)
					} else {
						Group {
							if sessions.count > 1 {
								sessionSelectorBar
							}
							
							if let session = activeSession {
								SessionRecapCard(
									session: session,
									user: user,
									cardID: identity?.cardID,
									assets: assets
								)
								
								if let tiltReport = tiltReportsBySessionID[session.id] {
									SessionTiltCoachCard(
										report: tiltReport,
										warmupLog: warmupStore.warmupLog(for: session)
									)
								}
								
								WarmupRoutineCard(sessions: sessions, store: warmupStore)
								
								Button {
									sharingSession = session
								} label: {
									Label("Share Session Recap", systemImage: "square.and.arrow.up")
										.font(.headline)
										.foregroundStyle(.white)
										.frame(maxWidth: .infinity)
										.padding(.vertical, 14)
										.background(.tint, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
								}
								.buttonStyle(.plain)
								
								matchesSection(for: session)
							}
						}
						.transition(.opacity)
					}
				}
				.skeletonCrossfade(value: !isBuildingSessions)
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground)
		.navigationTitle("Session Recap")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			if let session = activeSession {
				ToolbarItem(placement: .navigationBarTrailing) {
					Button {
						sharingSession = session
					} label: {
						Image(systemName: "square.and.arrow.up")
							.foregroundStyle(.tint)
					}
				}
			}
		}
		.sheet(item: $sharingSession) { session in
			SessionRecapShareSheet(
				session: session,
				user: user,
				cardID: identity?.cardID
			)
		}
		.withLocalData($user, id: userID)
		.withLocalData($identity, id: userID)
		.task {
			let ids = activeUserIDs
			if let lazySource {
				let matches = lazySource.matches
				let detailsByID = lazySource.detailsByID
				let result = await Task.detached(priority: .userInitiated) {
					let built = SessionRecapBuilder.buildSessions(userIDs: ids, matches: matches, detailsByID: detailsByID)
					let tiltReports = TiltFatigueAnalyzer.analyzeAll(sessions: built, userIDs: ids)
					return (built, tiltReports)
				}.value
				guard !Task.isCancelled else { return }
				sessions = result.0
				tiltReportsBySessionID = result.1
				isBuildingSessions = false
			} else if !sessions.isEmpty && tiltReportsBySessionID.isEmpty {
				let currentSessions = sessions
				let tiltReports = await Task.detached(priority: .userInitiated) {
					TiltFatigueAnalyzer.analyzeAll(sessions: currentSessions, userIDs: ids)
				}.value
				guard !Task.isCancelled else { return }
				tiltReportsBySessionID = tiltReports
			}
		}
	}
	
	private var sessionSelectorBar: some View {
		ScrollView(.horizontal, showsIndicators: false) {
			HStack(spacing: 8) {
				ForEach(Array(sessions.enumerated()), id: \.element.id) { index, session in
					let isSelected = min(selectedIndex, sessions.count - 1) == index
					Button {
						withAnimation(.easeInOut(duration: Double(0.2))) {
							selectedIndex = index
						}
					} label: {
						VStack(alignment: .leading, spacing: 2) {
							Text(session.startTime.formatted(.dateTime.day().month(.abbreviated)))
								.font(.caption.weight(.bold))
							Group {
								if session.items.count == 1 {
									Text("1 match · \(session.wins)W-\(session.losses)L")
								} else {
									Text("\(session.items.count) matches · \(session.wins)W-\(session.losses)L")
								}
							}
							.font(.caption2.monospacedDigit())
							.foregroundStyle(isSelected ? .white.opacity(Double(0.85)) : .secondary)
						}
						.padding(.horizontal, 12)
						.padding(.vertical, 8)
						.background(
							isSelected ? Color.accentColor : Color.secondaryGroupedBackground,
							in: RoundedRectangle(cornerRadius: 12, style: .continuous)
						)
						.foregroundStyle(isSelected ? .white : .primary)
					}
					.buttonStyle(.plain)
				}
			}
		}
	}
	
	private func matchesSection(for session: PlaySession) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			Text("MATCHES IN SESSION")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.secondary)
				.padding(.horizontal, 4)
			
			VStack(spacing: 0) {
				ForEach(Array(session.items.enumerated()), id: \.element.id) { index, item in
					let match = item.details
					let player = match.players.first(where: { activeUserIDs.contains($0.id) })
					let subjectID = player?.id ?? userID
					let winner = match.teams.first(where: \.won)
					let won = winner?.id == player?.teamID
					let isDraw = winner == nil
					
					NavigationLink {
						MatchDetailsContainer(matchID: match.id, userID: subjectID)
					} label: {
						HStack(spacing: 10) {
							if let player, let agentID = player.agentID {
								let isOVariant = Team.ID.isGauntletOVariant(
									for: player.id,
									teamID: player.teamID,
									in: match.players
								)
								AgentImage.icon(agentID, teamID: player.teamID, isOVariant: isOVariant)
									.frame(width: 36, height: 36)
									.background(Color.tertiaryGroupedBackground)
									.clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
							}
							
							VStack(alignment: .leading, spacing: 2) {
								HStack(spacing: 6) {
									Text(assets?.maps[match.matchInfo.mapID]?.displayName ?? String(localized: "Map"))
										.font(.subheadline.weight(.semibold))
										.foregroundStyle(.primary)
									match.matchInfo.queueLabel
										.font(.caption2)
										.foregroundStyle(.secondary)
								}
								
								if let s = player?.stats {
									let acs = s.roundsPlayed > 0 ? s.score / s.roundsPlayed : 0
									Text("\(s.kills) / \(s.deaths) / \(s.assists) · \(acs) ACS")
										.font(.caption.monospacedDigit())
										.foregroundStyle(.secondary)
								}
							}
							
							Spacer()
							
							if let upd = item.update, upd.isRanked {
								Text(upd.ratingEarned > 0 ? String(localized: "+\(upd.ratingEarned) RR") : String(localized: "\(upd.ratingEarned) RR"))
									.font(.caption.bold().monospacedDigit())
									.foregroundStyle(upd.ratingEarned > 0 ? Color.valorantPositive : (upd.ratingEarned < 0 ? Color.valorantRed : Color.secondary))
							} else {
								Text(isDraw ? LocalizedStringKey("DRAW") : (won ? LocalizedStringKey("WIN") : LocalizedStringKey("LOSS")))
									.font(.caption2.bold())
									.foregroundStyle(isDraw ? Color.secondary : (won ? Color.valorantPositive : Color.valorantRed))
							}
							
							Image(systemName: "chevron.right")
								.font(.caption2.weight(.semibold))
								.foregroundStyle(.secondary)
						}
						.padding(14)
						.contentShape(Rectangle())
					}
					.buttonStyle(.plain)
					
					if index < session.items.count - 1 {
						Divider().opacity(Double(0.22)).padding(.leading, 60)
					}
				}
			}
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
		}
	}
}

struct SessionRecapSkeletonView: View {
	var body: some View {
		VStack(alignment: .leading, spacing: 18) {
			HStack(alignment: .top) {
				VStack(alignment: .leading, spacing: 3) {
					Text("SESSION RECAP")
						.font(.caption2.weight(.semibold))
						.tracking(0.8)
						.foregroundStyle(.secondary)
					Text("December 25")
						.font(.title3.weight(.bold))
					Text("14:00 – 16:30")
						.font(.caption.monospacedDigit())
						.foregroundStyle(.secondary)
				}
				Spacer()
				VStack(alignment: .trailing, spacing: 3) {
					Text("4 MATCHES")
						.font(.caption2.weight(.bold).monospacedDigit())
					Text("COMPETITIVE")
						.font(.caption2.weight(.semibold))
						.foregroundStyle(.secondary)
				}
			}
			
			Text("3W – 1L")
				.font(.system(size: 36, weight: .black, design: .rounded))
				.monospacedDigit()
			
			HStack(spacing: 12) {
				Circle()
					.fill(Color.secondary.opacity(Double(0.18)))
					.frame(width: 40, height: 40)
				VStack(alignment: .leading, spacing: 2) {
					Text("Player#TAG")
						.font(.subheadline.weight(.bold))
					Text("Net RR gain")
						.font(.caption)
						.foregroundStyle(.secondary)
				}
				Spacer()
				Text("+42 RR")
					.font(.headline.weight(.bold).monospacedDigit())
					.padding(.horizontal, 10)
					.padding(.vertical, 5)
					.background(Color.secondary.opacity(Double(0.14)), in: Capsule())
			}
			
			HStack(spacing: 10) {
				ForEach(0..<3, id: \.self) { _ in
					RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
						.fill(Color.tertiaryGroupedBackground)
						.frame(height: 54)
						.frame(maxWidth: .infinity)
				}
			}
			
			RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
				.fill(Color.tertiaryGroupedBackground)
				.frame(height: 44)
		}
		.padding(20)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
		.overlay(
			RoundedRectangle(cornerRadius: 22, style: .continuous)
				.strokeBorder(Color.primary.opacity(Double(0.10)), lineWidth: 1)
		)
		.redacted(reason: .placeholder)
		.accessibilityLabel("Loading session recap")
	}
}

// MARK: - Hero Recap Card

private struct SessionRecapCard: View {
	let session: PlaySession
	let user: User?
	let cardID: PlayerCard.ID?
	let assets: AssetCollection?
	var preloadedCardImage: UIImage? = nil
	var preloadedAgentImage: UIImage? = nil
	
	var body: some View {
		ZStack(alignment: .topTrailing) {
			RadialGradient(
				colors: [Color.accentColor.opacity(Double(0.18)), Color.clear],
				center: .topTrailing,
				startRadius: 10,
				endRadius: 240
			)
			
			VStack(alignment: .leading, spacing: 18) {
				headerRow
				
				scoreBlock
				
				playerAndNetRRRow
				
				primaryMetricsStrip
				
				insightsStrip
				
				bottomRow
			}
			.padding(20)
		}
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
		.overlay(
			RoundedRectangle(cornerRadius: 22, style: .continuous)
				.strokeBorder(Color.primary.opacity(Double(0.10)), lineWidth: 1)
		)
		.clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
	}
	
	private var headerRow: some View {
		HStack(alignment: .top) {
			VStack(alignment: .leading, spacing: 3) {
				Text("SESSION RECAP")
					.font(.caption2.weight(.semibold))
					.tracking(0.8)
					.foregroundStyle(.secondary)
				
				Text(session.startTime.formatted(.dateTime.day().month(.wide)))
					.font(.title3.weight(.bold))
					.foregroundStyle(.primary)
				
				Text("\(session.startTime.formatted(date: .omitted, time: .shortened)) – \(session.endTime.formatted(date: .omitted, time: .shortened))")
					.font(.caption.monospacedDigit())
					.foregroundStyle(.secondary)
			}
			
			Spacer()
			
			VStack(alignment: .trailing, spacing: 3) {
				Group {
					if session.items.count == 1 {
						Text("1 MATCH")
					} else {
						Text("\(session.items.count) MATCHES")
					}
				}
				.font(.caption2.weight(.bold).monospacedDigit())
				.foregroundStyle(.primary.opacity(Double(0.85)))
				
				Text(queueDisplayName.uppercased())
					.font(.caption2.weight(.semibold))
					.foregroundStyle(.secondary)
			}
		}
	}
	
	private var queueDisplayName: String {
		if session.isMixedQueues { return String(localized: "Mixed Queues") }
		if let q = session.primaryQueueID, let name = assets?.queues[q]?.name {
			return name
		}
		if let q = session.primaryQueueID {
			return q.rawValue.replacingOccurrences(of: "_", with: " ")
		}
		return "VALORANT"
	}
	
	private var scoreBlock: some View {
		VStack(alignment: .leading, spacing: 2) {
			HStack(alignment: .firstTextBaseline, spacing: 6) {
				Text("\(session.wins)")
					.font(.system(size: 46, weight: .bold).monospacedDigit())
					.foregroundStyle(.primary)
				Text("–")
					.font(.system(size: 38, weight: .light))
					.foregroundStyle(.secondary)
				Text("\(session.losses)")
					.font(.system(size: 46, weight: .bold).monospacedDigit())
					.foregroundStyle(.secondary)
				if session.draws > 0 {
					Text("– \(session.draws)")
						.font(.system(size: 28, weight: .semibold).monospacedDigit())
						.foregroundStyle(.secondary)
				}
			}
			
			Text(session.draws > 0 ? LocalizedStringKey("WINS – LOSSES – DRAWS") : LocalizedStringKey("WINS – LOSSES"))
				.font(.caption2.weight(.semibold))
				.tracking(0.8)
				.foregroundStyle(.secondary)
		}
	}
	
	private var playerAndNetRRRow: some View {
		HStack(spacing: 12) {
			Group {
				if let preloadedCardImage {
					Image(uiImage: preloadedCardImage)
						.resizable()
						.scaledToFill()
				} else {
					PlayerCardImage.small(cardID)
				}
			}
			.frame(width: 44, height: 44)
			.background(Color.tertiaryGroupedBackground)
			.clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
			
			VStack(alignment: .leading, spacing: 1) {
				Text(AppSettings.isStreamerModeEnabled ? "•••••" : (user?.gameName ?? String(localized: "Player")))
					.font(.headline.weight(.bold))
					.foregroundStyle(.primary)
					.lineLimit(1)
				if AppSettings.isStreamerModeEnabled {
					Text(verbatim: "#••••")
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				} else if let tag = user?.tagLine, !tag.isEmpty {
					Text("#\(tag)")
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
			}
			
			Spacer()
			
			if session.hasRankedMatches || session.netRRDelta != 0 {
				VStack(alignment: .trailing, spacing: 2) {
					Text(session.netRRDelta > 0 ? "+\(session.netRRDelta)" : "\(session.netRRDelta)")
						.font(.title3.weight(.bold).monospacedDigit())
						.foregroundStyle(session.netRRDelta > 0 ? Color.valorantPositive : (session.netRRDelta < 0 ? Color.valorantRed : Color.secondary))
					Text("NET RR")
						.font(.caption2.weight(.semibold))
						.foregroundStyle(.secondary)
				}
			}
		}
	}
	
	private var primaryMetricsStrip: some View {
		HStack(spacing: 0) {
			metricCell("\(session.items.count)", label: "MATCHES")
			metricCell("\(Int(session.winRate.rounded()))%", label: "WIN RATE")
			metricCell("\(session.totalKills)/\(session.totalDeaths)/\(session.totalAssists)", label: "K/D/A")
			metricCell(String(format: "%.2f", session.kdRatio), label: "K/D")
		}
		.padding(.vertical, 12)
		.padding(.horizontal, 6)
		.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
	}
	
	private func metricCell(_ value: String, label: LocalizedStringKey) -> some View {
		VStack(spacing: 3) {
			Text(value)
				.font(.subheadline.weight(.bold).monospacedDigit())
				.foregroundStyle(.primary)
				.lineLimit(1)
				.minimumScaleFactor(0.75)
			Text(label)
				.font(.caption2.weight(.semibold))
				.foregroundStyle(.secondary)
		}
		.frame(maxWidth: .infinity)
	}
	
	private var insightsStrip: some View {
		VStack(spacing: 10) {
			HStack(spacing: 10) {
				if let topAgentID = session.topAgentID {
					HStack(spacing: 8) {
						Group {
							if let preloadedAgentImage {
								Image(uiImage: preloadedAgentImage)
									.resizable()
									.scaledToFill()
							} else {
								AgentImage.icon(topAgentID, teamID: nil)
							}
						}
						.frame(width: 28, height: 28)
						.background(Color.secondaryGroupedBackground)
						.clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
						
						VStack(alignment: .leading, spacing: 1) {
							Text("TOP AGENT")
								.font(.caption2.weight(.semibold))
								.foregroundStyle(.secondary)
							HStack(spacing: 4) {
								AgentLabel(agent: topAgentID)
									.font(.caption.weight(.bold))
									.lineLimit(1)
								Text("\(session.topAgentWins)W-\(max(0, session.topAgentMatches - session.topAgentWins))L")
									.font(.caption2.monospacedDigit())
									.foregroundStyle(.secondary)
							}
						}
						Spacer(minLength: 0)
					}
					.padding(10)
					.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
				}
				
				if let topMapID = session.topMapID {
					HStack(spacing: 8) {
						Image(systemName: "map.fill")
							.font(.subheadline)
							.foregroundStyle(.tint)
							.frame(width: 24)
						
						VStack(alignment: .leading, spacing: 1) {
							Text("TOP MAP")
								.font(.caption2.weight(.semibold))
								.foregroundStyle(.secondary)
							HStack(spacing: 4) {
								Text(assets?.maps[topMapID]?.displayName ?? topMapID.rawValue)
									.font(.caption.weight(.bold))
									.lineLimit(1)
								Text("\(session.topMapWins)W-\(max(0, session.topMapMatches - session.topMapWins))L")
									.font(.caption2.monospacedDigit())
									.foregroundStyle(.secondary)
							}
						}
						Spacer(minLength: 0)
					}
					.padding(10)
					.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
				}
			}
			
			HStack {
				Text("ACS \(session.averageACS)")
				Spacer()
				Text("ADR \(session.averageADR)")
				Spacer()
				Text("HS \(String(format: "%.1f%%", session.headshotPercentage))")
			}
			.font(.caption.weight(.semibold).monospacedDigit())
			.foregroundStyle(.secondary)
			.padding(.horizontal, 6)
		}
	}
	
	private var bottomRow: some View {
		HStack(alignment: .bottom, spacing: 8) {
			if !session.highlights.isEmpty {
				ScrollView(.horizontal, showsIndicators: false) {
					HStack(spacing: 6) {
						ForEach(session.highlights) { highlight in
							Text(highlight.pillText)
								.font(.caption2.weight(.bold).monospacedDigit())
								.foregroundStyle(.primary.opacity(Double(0.9)))
								.padding(.horizontal, 10)
								.padding(.vertical, 5)
								.background(Color.tertiaryGroupedBackground, in: Capsule())
								.overlay(
									Capsule()
										.strokeBorder(Color.primary.opacity(Double(0.12)), lineWidth: 1)
								)
						}
					}
				}
			} else {
				Text("\(session.totalRounds) rounds played")
					.font(.caption)
					.foregroundStyle(.secondary)
			}
			
			Spacer(minLength: 4)
			
			Image(systemName: "shield.lefthalf.filled")
				.font(.caption.weight(.semibold))
				.foregroundStyle(Color.accentColor.opacity(Double(0.85)))
		}
	}
}

// MARK: - Share Session Recap Sheet

private struct SessionRecapShareSheet: View {
	let session: PlaySession
	let user: User?
	let cardID: PlayerCard.ID?
	
	@Environment(\.assets) private var assets
	@Environment(\.dismiss) private var dismiss
	@Environment(\.imageManager) private var imageManager
	
	@State private var renderedImage: UIImage?
	@State private var isRendering = false
	@State private var preloadedCard: UIImage?
	@State private var preloadedAgent: UIImage?
	
	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(spacing: 16) {
					SessionRecapCard(
						session: session,
						user: user,
						cardID: cardID,
						assets: assets,
						preloadedCardImage: preloadedCard,
						preloadedAgentImage: preloadedAgent
					)
					.environment(\.colorScheme, .dark)
					
					if let renderedImage {
						ShareLink(
							item: Image(uiImage: renderedImage),
							preview: SharePreview("Session Recap", image: Image(uiImage: renderedImage))
						) {
							Label("Share Image", systemImage: "square.and.arrow.up")
								.font(.headline)
								.foregroundStyle(.white)
								.frame(maxWidth: .infinity)
								.padding(.vertical, 14)
								.background(.tint, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
						}
					} else if isRendering {
						ProgressView("Rendering recap...")
					}
				}
				.padding(16)
			}
			.background(Color.groupedBackground)
			.navigationTitle("Share Session Recap")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button("Done") { dismiss() }
				}
			}
			.task {
				await renderSnapshot()
			}
		}
		.preferredColorScheme(.dark)
	}
	
	@MainActor
	private func renderSnapshot() async {
		isRendering = true
		if let cardID, let cardAsset = assets?.playerCards[cardID]?.smallArt {
			preloadedCard = await imageManager.awaitImage(for: cardAsset, bucket: .icon)
		}
		if let aid = session.topAgentID, let agentAsset = assets?.agents[aid]?.displayIcon {
			preloadedAgent = await imageManager.awaitImage(for: agentAsset, bucket: .icon)
		}
		
		let renderer = ImageRenderer(
			content: SessionRecapCard(
				session: session,
				user: user,
				cardID: cardID,
				assets: assets,
				preloadedCardImage: preloadedCard,
				preloadedAgentImage: preloadedAgent
			)
			.frame(width: 375)
			.padding(16)
			.background(Color.groupedBackground)
			.environment(\.assets, assets)
			.environment(\.imageManager, imageManager)
			.environment(\.colorScheme, .dark)
		)
		renderer.scale = 3.0
		renderer.isOpaque = true
		renderedImage = renderer.uiImage
		isRendering = false
	}
}
