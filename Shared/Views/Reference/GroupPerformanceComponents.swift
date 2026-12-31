import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

// MARK: - Preformatted 120fps Row Models

enum GroupRoleBadgeKind: Equatable, Hashable {
	case friend
	case party
	case mixed
	case ally
	case enemy
	
	var text: LocalizedStringKey {
		switch self {
		case .friend: return "FRIEND"
		case .party: return "PARTY"
		case .mixed: return "MIXED"
		case .ally: return "ALLY"
		case .enemy: return "ENEMY"
		}
	}
	
	var color: Color {
		switch self {
		case .friend: return .valorantBlue
		case .party: return Color.accentColor
		case .mixed: return .orange
		case .ally: return .valorantBlue
		case .enemy: return .valorantRed
		}
	}
}

struct PreparedPlayerRowModel: Identifiable, Equatable {
	let id: User.ID
	let cardID: PlayerCard.ID?
	let hasResolvedName: Bool
	let gameName: String
	let tagLine: String
	let isStreamerMode: Bool
	let isLoadingName: Bool
	let roleBadge: GroupRoleBadgeKind
	let recordSubtitle: String
	let kdText: String
	let acsText: String
	let hsText: String
	let winRateFraction: Double
	let decidedMatches: Int
	let winRateText: String
	let deltaRounded: Int
	let deltaText: String
	let hasRankedMatches: Bool
	let netRR: Int
	let rrText: String
	let searchIndex: String
	
	static func make(
		from player: PlayerSynergyReport,
		showEncounterSplit: Bool,
		isResolvingNames: Bool,
		isStreamerMode: Bool
	) -> PreparedPlayerRowModel {
		let stats = player.stats
		let roleBadge: GroupRoleBadgeKind
		if player.isRiotFriend {
			roleBadge = .friend
		} else if player.isPremade {
			roleBadge = .party
		} else if player.teammateMatches > 0 && player.opponentMatches > 0 {
			roleBadge = .mixed
		} else if player.teammateMatches > 0 {
			roleBadge = .ally
		} else {
			roleBadge = .enemy
		}
		
		let base = String(localized: "\(stats.matches)G · \(stats.recordText)")
		let recordSubtitle: String
		if showEncounterSplit && player.teammateMatches > 0 && player.opponentMatches > 0 {
			recordSubtitle = String(localized: "\(base) · \(player.teammateMatches)A/\(player.opponentMatches)E")
		} else if !showEncounterSplit && player.opponentMatches > 0 {
			recordSubtitle = String(localized: "\(base) · \(player.opponentMatches) vs")
		} else {
			recordSubtitle = base
		}
		
		let deltaRounded = Int(player.winRateDeltaVsOverall.rounded())
		let searchParts = [player.displayName, player.friendNote ?? ""].joined(separator: " ").lowercased()
		
		return PreparedPlayerRowModel(
			id: player.id,
			cardID: player.cardID,
			hasResolvedName: player.hasResolvedName,
			gameName: player.gameName,
			tagLine: player.tagLine,
			isStreamerMode: isStreamerMode,
			isLoadingName: !player.hasResolvedName && isResolvingNames,
			roleBadge: roleBadge,
			recordSubtitle: recordSubtitle,
			kdText: "K/D \(GroupFormatters.kdText(stats.kd))",
			acsText: "ACS \(Int(stats.avgACS.rounded()))",
			hsText: "HS \(Int(stats.hsPercent.rounded()))%",
			winRateFraction: stats.winRate,
			decidedMatches: stats.decidedMatches,
			winRateText: GroupFormatters.percentText(stats.winRate),
			deltaRounded: deltaRounded,
			deltaText: GroupFormatters.deltaPercentText(player.winRateDeltaVsOverall),
			hasRankedMatches: stats.rankedMatches > 0,
			netRR: stats.netRR,
			rrText: stats.rankedMatches > 0 ? GroupFormatters.rrText(stats.netRR) : "— RR",
			searchIndex: searchParts
		)
	}
}

struct PreparedSquadRowModel: Identifiable, Equatable {
	let id: String
	let memberCardIDs: [PlayerCard.ID?]
	let stackLabelUppercased: String
	let matchesRecordText: String
	let namesSummary: String
	let isNamesDimmed: Bool
	let kdText: String
	let acsText: String
	let hsText: String
	let winRateFraction: Double
	let decidedMatches: Int
	let winRateText: String
	let hasRankedMatches: Bool
	let netRR: Int
	let rrText: String
	let lastPlayedText: String
	let stackSize: Int
	let matchesCount: Int
	let searchIndex: String
	
	static func make(from squad: SquadPerformanceReport, isResolvingNames: Bool) -> PreparedSquadRowModel {
		let stats = squad.stats
		let hasNamedMember = squad.members.contains(where: \.hasResolvedName)
		let namesSummary: String
		if !hasNamedMember && isResolvingNames {
			namesSummary = String(localized: "Loading teammates…")
		} else {
			namesSummary = squad.namesSummary
		}
		
		let searchParts = (squad.members.map(\.displayName) + [squad.stackLabel])
			.joined(separator: " ")
			.lowercased()
		
		return PreparedSquadRowModel(
			id: squad.id,
			memberCardIDs: Array(squad.members.prefix(4).map(\.cardID)),
			stackLabelUppercased: squad.stackLabel.uppercased(),
			matchesRecordText: "\(stats.matches)G · \(stats.recordText)",
			namesSummary: namesSummary,
			isNamesDimmed: !hasNamedMember && isResolvingNames,
			kdText: "K/D \(GroupFormatters.kdText(stats.kd))",
			acsText: "ACS \(Int(stats.avgACS.rounded()))",
			hsText: "HS \(Int(stats.hsPercent.rounded()))%",
			winRateFraction: stats.winRate,
			decidedMatches: stats.decidedMatches,
			winRateText: GroupFormatters.percentText(stats.winRate),
			hasRankedMatches: stats.rankedMatches > 0,
			netRR: stats.netRR,
			rrText: stats.rankedMatches > 0 ? GroupFormatters.rrText(stats.netRR) : "— RR",
			lastPlayedText: squad.lastPlayed.formatted(.dateTime.day().month(.abbreviated)),
			stackSize: squad.stackSize,
			matchesCount: stats.matches,
			searchIndex: searchParts
		)
	}
}

struct PreparedSharedMatchRowModel: Identifiable, Equatable {
	let id: Match.ID
	let userAgentID: Agent.ID?
	let mapName: String
	let queueName: String?
	let stackLabel: String?
	let userStatsLine: String
	let partnerStatsLine: String?
	let wasSameTeam: Bool
	let scoreText: String
	let rrText: String?
	let rrPositive: Bool
	let won: Bool
	let tied: Bool
	let dateText: String
	
	static func make(
		from entry: GroupSharedMatchEntry,
		mapName: String,
		queueName: String?
	) -> PreparedSharedMatchRowModel {
		let partnerLine: String?
		if let pk = entry.partnerKills, let pd = entry.partnerDeaths, let pa = entry.partnerAssists {
			partnerLine = entry.wasSameTeam
				? String(localized: "· Mate \(pk)/\(pd)/\(pa)")
				: String(localized: "· Enemy \(pk)/\(pd)/\(pa)")
		} else {
			partnerLine = nil
		}
		
		return PreparedSharedMatchRowModel(
			id: entry.id,
			userAgentID: entry.userAgentID,
			mapName: mapName,
			queueName: queueName,
			stackLabel: entry.partySize >= 2 ? GroupPerformanceCalculator.stackLabel(for: entry.partySize) : nil,
			userStatsLine: "\(entry.userKills)/\(entry.userDeaths)/\(entry.userAssists) · \(entry.userACS) ACS",
			partnerStatsLine: partnerLine,
			wasSameTeam: entry.wasSameTeam,
			scoreText: entry.scoreText,
			rrText: entry.rrDelta.map { $0 >= 0 ? "+\($0)" : "\($0)" },
			rrPositive: (entry.rrDelta ?? 0) >= 0,
			won: entry.won,
			tied: entry.tied,
			dateText: entry.gameStart.formatted(.dateTime.day().month(.abbreviated))
		)
	}
}

// MARK: - Equatable Row Components

struct PlayerSynergyRow: View, Equatable {
	let model: PreparedPlayerRowModel
	
	var body: some View {
		let wrColor = GroupFormatters.winRateColor(model.winRateFraction, decided: model.decidedMatches)
		
		HStack(alignment: .center, spacing: 10) {
			VStack(spacing: 5) {
				GroupAvatarTile(cardID: model.cardID, size: 44)
				
				ZStack(alignment: .leading) {
					Capsule()
						.fill(Color.secondary.opacity(Double(0.18)))
					if model.decidedMatches > 0 {
						HorizontalFillCapsuleShape(fraction: model.winRateFraction, minWidth: 4)
							.fill(wrColor == .primary ? Color.accentColor : wrColor)
					}
				}
				.frame(width: 44, height: 4)
			}
			.frame(width: 44)
			
			VStack(alignment: .leading, spacing: 4) {
				nameLine
					.frame(maxWidth: .infinity, alignment: .leading)
				
				HStack(spacing: 6) {
					badgePill(model.roleBadge.text, color: model.roleBadge.color)
					
					Text(model.recordSubtitle)
						.font(.caption.monospacedDigit())
						.foregroundStyle(.secondary)
						.lineLimit(1)
						.minimumScaleFactor(0.85)
				}
				.frame(maxWidth: .infinity, alignment: .leading)
				
				HStack(spacing: 4) {
					Text(model.kdText)
						.frame(maxWidth: .infinity, alignment: .leading)
					Text(model.acsText)
						.frame(maxWidth: .infinity, alignment: .leading)
					Text(model.hsText)
						.frame(maxWidth: .infinity, alignment: .leading)
				}
				.font(.caption2.monospacedDigit())
				.foregroundStyle(.secondary)
				.lineLimit(1)
				.minimumScaleFactor(0.85)
			}
			
			VStack(alignment: .trailing, spacing: 4) {
				Text(model.winRateText)
					.font(.subheadline.weight(.bold).monospacedDigit())
					.foregroundStyle(wrColor)
					.lineLimit(1)
				
				if model.deltaRounded != 0 {
					let dColor: Color = model.deltaRounded > 0 ? .valorantBlue : .valorantRed
					Text(model.deltaText)
						.font(.caption2.weight(.bold).monospacedDigit())
						.foregroundStyle(dColor)
						.padding(.horizontal, 6)
						.padding(.vertical, 2)
						.background(dColor.opacity(Double(0.14)), in: Capsule())
						.fixedSize()
				} else {
					Text("0%")
						.font(.caption2.weight(.bold).monospacedDigit())
						.padding(.horizontal, 6)
						.padding(.vertical, 2)
						.hidden()
				}
				
				Text(model.rrText)
					.font(.caption2.weight(.semibold).monospacedDigit())
					.foregroundStyle(
						model.hasRankedMatches
							? (model.netRR >= 0 ? Color.valorantBlue : Color.valorantRed)
							: Color.secondary.opacity(Double(0.45))
					)
					.lineLimit(1)
			}
			.frame(width: 64, alignment: .trailing)
			
			Image(systemName: "chevron.right")
				.font(.caption2.weight(.semibold))
				.foregroundStyle(.tertiary)
				.frame(width: 8)
		}
		.padding(.horizontal, 14)
		.padding(.vertical, 11)
		.contentShape(Rectangle())
	}
	
	@ViewBuilder
	private var nameLine: some View {
		if model.hasResolvedName {
			(Text(model.isStreamerMode ? "•••••" : model.gameName)
				.font(.subheadline.weight(.bold))
				.foregroundColor(.primary)
			+ Text(model.isStreamerMode ? " #••••" : (model.tagLine.isEmpty ? "" : " #\(model.tagLine)"))
				.font(.caption)
				.foregroundColor(.secondary))
			.lineLimit(1)
			.minimumScaleFactor(0.88)
			.truncationMode(.tail)
		} else if model.isLoadingName {
			Text("Loading name…")
				.font(.subheadline.weight(.semibold))
				.foregroundStyle(.secondary)
				.lineLimit(1)
		} else {
			Text("Unknown Player")
				.font(.subheadline.weight(.semibold))
				.foregroundStyle(.secondary)
				.lineLimit(1)
		}
	}
	
	private func badgePill(_ text: LocalizedStringKey, color: Color) -> some View {
		Text(text)
			.font(.caption2.weight(.heavy))
			.foregroundStyle(color)
			.padding(.horizontal, 6)
			.padding(.vertical, 2)
			.frame(minWidth: 48)
			.background(color.opacity(Double(0.14)), in: Capsule())
			.fixedSize()
	}
}

struct SquadRow: View, Equatable {
	let model: PreparedSquadRowModel
	
	var body: some View {
		let wrColor = GroupFormatters.winRateColor(model.winRateFraction, decided: model.decidedMatches)
		
		HStack(alignment: .center, spacing: 10) {
			VStack(alignment: .leading, spacing: 6) {
				HStack(spacing: 7) {
					OverlappingSquadCardAvatars(cardIDs: model.memberCardIDs, size: 26)
						.equatable()
					
					Text(model.stackLabelUppercased)
						.font(.caption2.weight(.heavy))
						.foregroundStyle(.tint)
						.padding(.horizontal, 6)
						.padding(.vertical, 2)
						.background { Capsule().fill(.tint).opacity(Double(0.14)) }
						.fixedSize()
					
					Text(model.matchesRecordText)
						.font(.caption.monospacedDigit())
						.foregroundStyle(.secondary)
						.lineLimit(1)
						.minimumScaleFactor(0.85)
				}
				
				Text(model.namesSummary)
					.font(.subheadline.weight(.bold))
					.foregroundStyle(model.isNamesDimmed ? .secondary : .primary)
					.lineLimit(2)
					.minimumScaleFactor(0.88)
					.frame(maxWidth: .infinity, minHeight: 20, alignment: .leading)
				
				HStack(spacing: 4) {
					Text(model.kdText)
						.frame(maxWidth: .infinity, alignment: .leading)
					Text(model.acsText)
						.frame(maxWidth: .infinity, alignment: .leading)
					Text(model.hsText)
						.frame(maxWidth: .infinity, alignment: .leading)
				}
				.font(.caption2.monospacedDigit())
				.foregroundStyle(.secondary)
				.lineLimit(1)
				.minimumScaleFactor(0.85)
			}
			
			VStack(alignment: .trailing, spacing: 4) {
				Text(model.winRateText)
					.font(.subheadline.weight(.bold).monospacedDigit())
					.foregroundStyle(wrColor)
					.lineLimit(1)
				
				Text(model.rrText)
					.font(.caption2.weight(.semibold).monospacedDigit())
					.foregroundStyle(
						model.hasRankedMatches
							? (model.netRR >= 0 ? Color.valorantBlue : Color.valorantRed)
							: Color.secondary.opacity(Double(0.45))
					)
					.lineLimit(1)
				
				Text(model.lastPlayedText)
					.font(.caption2.monospacedDigit())
					.foregroundStyle(.secondary)
					.lineLimit(1)
			}
			.frame(width: 64, alignment: .trailing)
			
			Image(systemName: "chevron.right")
				.font(.caption2.weight(.semibold))
				.foregroundStyle(.tertiary)
				.frame(width: 8)
		}
		.padding(.horizontal, 14)
		.padding(.vertical, 12)
		.contentShape(Rectangle())
	}
}

// MARK: - Shared UI Subviews

struct SharedMatchEntryRow: View, Equatable {
	let model: PreparedSharedMatchRowModel
	
	var body: some View {
		let outcomeColor: Color = model.tied ? .secondary : (model.won ? .valorantBlue : .valorantRed)
		
		HStack(spacing: 10) {
			if let agentID = model.userAgentID {
				AgentImage.icon(agentID, teamID: nil)
					.frame(width: 38, height: 38)
					.background(Color.tertiaryGroupedBackground)
					.clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
			} else {
				ZStack {
					RoundedRectangle(cornerRadius: 8, style: .continuous)
						.fill(Color.tertiaryGroupedBackground)
						.frame(width: 38, height: 38)
					Image(systemName: "map")
						.foregroundStyle(.secondary)
				}
			}
			
			VStack(alignment: .leading, spacing: 2) {
				HStack(spacing: 6) {
					Text(model.mapName)
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.primary)
						.lineLimit(1)
					
					if let queueName = model.queueName {
						Text(queueName)
							.font(.caption2)
							.foregroundStyle(.secondary)
							.lineLimit(1)
					}
					
					if let stackLabel = model.stackLabel {
						Text(stackLabel)
							.font(.caption2.weight(.bold))
							.foregroundStyle(.tint)
							.padding(.horizontal, 5)
							.padding(.vertical, 1)
							.background { Capsule().fill(.tint).opacity(Double(0.14)) }
					}
				}
				
				HStack(spacing: 6) {
					Text(model.userStatsLine)
						.monospacedDigit()
					if let partnerStatsLine = model.partnerStatsLine {
						Text(partnerStatsLine)
							.monospacedDigit()
					}
				}
				.font(.caption2)
				.foregroundStyle(.secondary)
				.lineLimit(1)
			}
			
			Spacer(minLength: 4)
			
			VStack(alignment: .trailing, spacing: 2) {
				HStack(spacing: 5) {
					Text(model.scoreText)
						.font(.caption.weight(.bold).monospacedDigit())
						.foregroundStyle(outcomeColor)
					if let rrText = model.rrText {
						Text(rrText)
							.font(.caption2.weight(.bold).monospacedDigit())
							.foregroundStyle(model.rrPositive ? Color.valorantBlue : Color.valorantRed)
					}
				}
				
				Text(model.dateText)
					.font(.caption2)
					.foregroundStyle(.secondary)
			}
			
			Image(systemName: "chevron.right")
				.font(.caption2.weight(.semibold))
				.foregroundStyle(.tertiary)
		}
		.padding(.horizontal, 14)
		.padding(.vertical, 10)
		.contentShape(Rectangle())
	}
}

struct GroupAvatarTile: View, Equatable {
	let cardID: PlayerCard.ID?
	let size: CGFloat
	
	var body: some View {
		if let cardID, !cardID.isPseudoNull {
			PlayerCardImage.small(cardID)
				.frame(width: size, height: size)
				.background(Color.tertiaryGroupedBackground)
				.clipShape(RoundedRectangle(cornerRadius: max(7, size * 0.22), style: .continuous))
		} else {
			ZStack {
				RoundedRectangle(cornerRadius: max(7, size * 0.22), style: .continuous)
					.fill(Color.tertiaryGroupedBackground)
					.frame(width: size, height: size)
				Image(systemName: "person.fill")
					.font(.system(size: size * 0.42))
					.foregroundStyle(.secondary)
			}
		}
	}
}

@MainActor
final class NameFetchCollector {
	var users: [User] = []
	var succeededIDs: Set<User.ID> = []
}

struct GroupFriendHintsObserver: View {
	@EnvironmentObject private var rosterModel: SocialRosterModel
	@Binding var friendHints: [User.ID: GroupFriendHint]
	
	var body: some View {
		Color.clear
			.frame(width: 0, height: 0)
			.onAppear { syncHints() }
			.onChange(of: rosterModel.friendsRevision) { _ in syncHints() }
	}
	
	private func syncHints() {
		var updated: [User.ID: GroupFriendHint] = [:]
		for friend in rosterModel.friendsByJID.values where !friend.isIncomingRequest && !friend.isOutgoingRequest {
			guard let uid = friend.resolvedUserID else { continue }
			updated[uid] = GroupFriendHint(
				userID: uid,
				gameName: friend.gameName,
				tagLine: friend.tagLine,
				cardID: friend.playerCardID,
				competitiveTier: friend.competitiveTier,
				note: friend.note
			)
		}
		if updated != friendHints {
			friendHints = updated
		}
	}
}

struct OverlappingSquadCardAvatars: View, Equatable {
	let cardIDs: [PlayerCard.ID?]
	let size: CGFloat
	
	var body: some View {
		HStack(spacing: -(size * 0.28)) {
			ForEach(Array(cardIDs.prefix(4).enumerated()), id: \.offset) { _, cardID in
				GroupAvatarTile(cardID: cardID, size: size)
					.overlay(
						RoundedRectangle(cornerRadius: max(7, size * 0.22), style: .continuous)
							.stroke(Color.secondaryGroupedBackground, lineWidth: 2)
					)
			}
		}
	}
}

struct OverlappingSquadAvatars: View {
	let members: [SquadMemberStat]
	let size: CGFloat
	
	var body: some View {
		OverlappingSquadCardAvatars(cardIDs: members.prefix(4).map(\.cardID), size: size)
	}
}
