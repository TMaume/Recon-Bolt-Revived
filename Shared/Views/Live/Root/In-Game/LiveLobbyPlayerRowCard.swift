import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct LiveLobbyPlayerRowModel: Equatable, Identifiable {
	let id: Player.ID
	let teamColor: Color
	let isSelf: Bool
	let isAlly: Bool
	let isUnknownEnemy: Bool
	let agentID: Agent.ID?
	let isOVariant: Bool
	let isLockedIn: Bool
	let isPregame: Bool
	let isIncognito: Bool
	let accountLevel: Int
	let cardID: PlayerCard.ID?
	let partyGroup: LiveLobbyIntelligence.PartyGroup?
	let overviewState: LiveLobbyIntelligence.OverviewLoadState
	let tags: [LobbyPlayerTag]
	let threatLevel: LobbyThreatLevel?
	let isExpanded: Bool
}

struct LiveLobbyPlayerRowCard: View, Equatable {
	let model: LiveLobbyPlayerRowModel
	let onToggleExpand: () -> Void
	let onLoadOverview: (_ force: Bool) -> Void
	let onInspectLoadout: () -> Void
	
	@LocalData private var playerUser: User?
	@LocalData private var summary: CareerSummary?
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.shouldAnonymize) private var shouldAnonymize
	@Environment(\.appAccent) private var appAccent
	
	init(
		model: LiveLobbyPlayerRowModel,
		onToggleExpand: @escaping () -> Void,
		onLoadOverview: @escaping (_ force: Bool) -> Void,
		onInspectLoadout: @escaping () -> Void
	) {
		self.model = model
		self.onToggleExpand = onToggleExpand
		self.onLoadOverview = onLoadOverview
		self.onInspectLoadout = onInspectLoadout
		self._playerUser = .init(id: model.id)
		self._summary = .init(id: model.id)
	}
	
	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.model == rhs.model
	}
	
	private var isAnonymized: Bool {
		shouldAnonymize(model.id)
	}
	
	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			mainRow
				.contentShape(Rectangle())
				.onTapGesture(perform: onToggleExpand)
			
			if model.isExpanded {
				LiveLobbyPlayerDrawer(
					playerID: model.id,
					partyGroup: model.partyGroup,
					overviewState: model.overviewState,
					tags: model.tags,
					threatLevel: model.threatLevel,
					onRequestLoad: onLoadOverview
				)
			}
		}
		.padding(10)
		.reconSurface(
			radius: AppRadius.card,
			colorScheme: colorScheme,
			accentTint: model.isSelf ? appAccent : nil
		)
		.withLocalData($playerUser, id: model.id)
		.withLocalData($summary, id: model.id, shouldAutoUpdate: true)
	}
	
	private var mainRow: some View {
		HStack(spacing: 10) {
			Capsule()
				.fill(model.teamColor)
				.frame(width: 3, height: 42)
			
			leadingAvatar
			
			VStack(alignment: .leading, spacing: 3) {
				HStack(spacing: 5) {
					if model.isUnknownEnemy && isAnonymized {
						Text("Enemy Player")
							.font(.subheadline.weight(.bold))
							.lineLimit(1)
					} else {
						UserLabel(userID: model.id, shouldAutoUpdate: false)
							.font(.subheadline.weight(.bold))
							.lineLimit(1)
						if model.isIncognito && !isAnonymized {
							Image(systemName: "eye.slash.fill")
								.font(.caption2)
								.foregroundStyle(.secondary)
								.accessibilityLabel("Hidden in-game")
						}
					}
					
					if model.isSelf {
						Text("YOU")
							.scaledFont(size: 8.5, weight: .black, relativeTo: .caption2, maxSize: 10)
							.foregroundStyle(.white)
							.padding(.horizontal, 5)
							.padding(.vertical, 1.5)
							.background(appAccent, in: Capsule())
					}
				}
				
				HStack(spacing: 5) {
					if model.accountLevel > 0 {
						Text("Lv. \(model.accountLevel)")
							.scaledFont(size: 10, weight: .semibold, relativeTo: .caption2, maxSize: 12, monospacedDigit: true)
							.foregroundStyle(.secondary)
					}
					if let partyGroup = model.partyGroup {
						LiveLobbyPartyBadge(group: partyGroup)
					} else if let firstTag = model.tags.first {
						LobbyPlayerTagBadge(tag: firstTag)
					}
				}
			}
			.frame(maxWidth: .infinity, alignment: .leading)
			
			inlineStatsView
			
			RankInfoView(summary: summary, size: 32)
			
			LiveLobbyPlayerMenuButton(
				isDrawerExpanded: model.isExpanded,
				overviewState: model.overviewState,
				onToggleDrawer: onToggleExpand,
				onLoadOverview: onLoadOverview,
				onInspectLoadout: onInspectLoadout
			)
		}
	}
	
	private var leadingAvatar: some View {
		ZStack(alignment: .bottomTrailing) {
			Group {
				if let agentID = model.agentID {
					AgentImage.icon(
						agentID,
						outlineRadius: 0,
						teamID: model.isAlly ? .blue : .red,
						isOVariant: model.isOVariant
					)
					.background(model.teamColor.opacity(Double(0.22)))
				} else if let cardID = model.cardID {
					PlayerCardImage.small(cardID)
				} else {
					ZStack {
						Color.tertiaryGroupedBackground
						Image(systemName: model.isUnknownEnemy ? "eye.slash.fill" : "person.fill")
							.font(.subheadline)
							.foregroundStyle(.secondary)
					}
				}
			}
			.frame(width: 44, height: 44)
			.clipShape(RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
			.overlay {
				RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
					.strokeBorder(
						model.isLockedIn ? Color.valorantPositive.opacity(Double(0.85)) : model.teamColor.opacity(Double(0.45)),
						lineWidth: model.isLockedIn ? 1.5 : 0.75
					)
			}
			
			if model.isPregame && model.isAlly {
				Image(systemName: model.isLockedIn ? "lock.fill" : "clock.fill")
					.font(.system(size: 8.5, weight: .bold))
					.foregroundStyle(.white)
					.frame(width: 16, height: 16)
					.background(model.isLockedIn ? Color.valorantPositive : Color.valorantGold, in: Circle())
					.offset(x: 3, y: 3)
			}
		}
	}
	
	@ViewBuilder
	private var inlineStatsView: some View {
		if case .loaded(let stats) = model.overviewState, stats.matchesAnalyzed > 0 {
			let kdTint: Color = {
				if stats.avgKD >= Double(1.15) { return .valorantPositive }
				if stats.avgKD < Double(0.85) { return .valorantRed }
				return .primary
			}()
			VStack(alignment: .trailing, spacing: 1) {
				Text("\(String(format: "%.2f", stats.avgKD)) KD")
					.font(.system(size: 11.5, weight: .bold, design: .rounded).monospacedDigit())
					.foregroundStyle(kdTint)
				Text("\(Int(stats.winRate.rounded()))% · \(Int(stats.avgACS.rounded())) ACS")
					.font(.system(size: 9.5, weight: .semibold).monospacedDigit())
					.foregroundStyle(.secondary)
			}
			.fixedSize(horizontal: true, vertical: false)
		} else if case .loading = model.overviewState {
			ProgressView()
				.controlSize(.mini)
		}
	}
}

struct PregameCountdownBadge: View {
	let nanosecondsRemainingInPhase: Int
	let isProvisioned: Bool
	
	@State private var phaseAnchorDate = Date()
	@State private var phaseAnchorSeconds: TimeInterval = 0
	
	var body: some View {
		Group {
			if isProvisioned {
				Text("Starting…")
					.font(.subheadline.weight(.bold))
					.foregroundStyle(Color.valorantPositive)
			} else {
				TimelineView(.periodic(from: .now, by: Double(1.0))) { context in
					let elapsed = context.date.timeIntervalSince(phaseAnchorDate)
					let remaining = max(0, Int((phaseAnchorSeconds - elapsed).rounded()))
					let isUrgent = remaining <= 10
					HStack(spacing: 4) {
						Image(systemName: "timer")
							.font(.caption.weight(.bold))
						Text("\(remaining)s")
							.font(.headline.weight(.heavy).monospacedDigit())
					}
					.foregroundStyle(isUrgent ? Color.valorantRed : Color.white)
					.padding(.horizontal, 10)
					.padding(.vertical, 5)
					.background(
						(isUrgent ? Color.valorantRed.opacity(Double(0.28)) : Color.black.opacity(Double(0.5))),
						in: Capsule()
					)
				}
			}
		}
		.onAppear {
			phaseAnchorDate = Date()
			phaseAnchorSeconds = TimeInterval(nanosecondsRemainingInPhase) / Double(1e9)
		}
		.onChange(of: nanosecondsRemainingInPhase) { newValue in
			phaseAnchorDate = Date()
			phaseAnchorSeconds = TimeInterval(newValue) / Double(1e9)
		}
	}
}

struct LiveMatchScoreBadge: View, Equatable {
	let allyScore: Int?
	let enemyScore: Int?
	let isInGame: Bool
	
	var body: some View {
		if isInGame, let ally = allyScore, let enemy = enemyScore {
			HStack(spacing: 5) {
				Text("\(ally)")
					.foregroundStyle(Color.valorantBlue)
				Text("–")
					.foregroundStyle(.white.opacity(Double(0.65)))
				Text("\(enemy)")
					.foregroundStyle(Color.valorantRed)
			}
			.font(.title3.weight(.heavy).monospacedDigit())
			.padding(.horizontal, 12)
			.padding(.vertical, 5)
			.background(Color.black.opacity(Double(0.55)), in: Capsule())
		}
	}
}

struct LiveGameLoadingSkeletonView: View {
	let isPregame: Bool
	@Environment(\.colorScheme) private var colorScheme
	
	private let gridColumns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 4)
	
	var body: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 14) {
				RoundedRectangle(cornerRadius: AppRadius.hero, style: .continuous)
					.fill(Color.secondaryGroupedBackground)
					.frame(height: isPregame ? 116 : 136)
					.cardStroke(AppRadius.hero, colorScheme: colorScheme)
				
				if isPregame {
					HStack(spacing: 4) {
						Text("Pick Agent")
							.font(.subheadline.weight(.semibold))
							.frame(maxWidth: .infinity)
							.padding(.vertical, 8)
							.background(Color.elevatedSegmentThumb, in: Capsule())
						Text("Lobby Intel")
							.font(.subheadline.weight(.medium))
							.frame(maxWidth: .infinity)
							.padding(.vertical, 8)
					}
					.padding(4)
					.background(Color.tertiaryGroupedBackground, in: Capsule())
					
					HStack(spacing: 6) {
						ForEach(0..<4, id: \.self) { _ in
							Text("Duelist")
								.font(.caption.weight(.semibold))
								.padding(.horizontal, 12)
								.padding(.vertical, 6)
								.background(Color.secondaryGroupedBackground, in: Capsule())
						}
					}
					
					LazyVGrid(columns: gridColumns, spacing: 10) {
						ForEach(0..<12, id: \.self) { _ in
							RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
								.fill(Color.secondaryGroupedBackground)
								.aspectRatio(1, contentMode: .fit)
						}
					}
				} else {
					RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
						.fill(Color.secondaryGroupedBackground)
						.frame(height: 68)
					
					ForEach(0..<2, id: \.self) { _ in
						ReconSectionHeader("Your Team", systemImage: "shield.fill")
						VStack(spacing: 8) {
							ForEach(0..<5, id: \.self) { _ in
								HStack(spacing: 10) {
									RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
										.fill(Color.secondary.opacity(Double(0.18)))
										.frame(width: 44, height: 44)
									VStack(alignment: .leading, spacing: 4) {
										Text("PlayerName#TAG")
											.font(.subheadline.weight(.bold))
										Text("Lv. 140")
											.font(.caption2)
									}
									Spacer()
									Text("1.18 KD")
										.font(.caption.weight(.bold).monospacedDigit())
								}
								.padding(10)
								.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
							}
						}
					}
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.redacted(reason: .placeholder)
		.accessibilityLabel(isPregame ? "Loading Agent Select" : "Loading Live Match")
	}
}
