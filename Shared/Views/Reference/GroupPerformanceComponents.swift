import ReconBoltWidgetCore
import SwiftUI
import Algorithms
import ValorantAPI

// MARK: - Equatable Row Components

struct PlayerSynergyRow: View, Equatable {
	let player: PlayerSynergyReport
	let showEncounterSplit: Bool
	let isResolvingNames: Bool
	
	static func == (lhs: PlayerSynergyRow, rhs: PlayerSynergyRow) -> Bool {
		lhs.player == rhs.player
			&& lhs.showEncounterSplit == rhs.showEncounterSplit
			&& (lhs.player.hasResolvedName ? true : lhs.isResolvingNames == rhs.isResolvingNames)
	}
	
	private var roleBadge: (text: LocalizedStringKey, color: Color) {
		if player.isRiotFriend {
			return ("FRIEND", .valorantBlue)
		} else if player.isPremade {
			return ("PARTY", Color.accentColor)
		} else if player.teammateMatches > 0 && player.opponentMatches > 0 {
			return ("MIXED", .orange)
		} else if player.teammateMatches > 0 {
			return ("ALLY", .valorantBlue)
		} else {
			return ("ENEMY", .valorantRed)
		}
	}
	
	private var recordSubtitle: String {
		let base = String(localized: "\(player.stats.matches)G · \(player.stats.recordText)")
		if showEncounterSplit && player.teammateMatches > 0 && player.opponentMatches > 0 {
			return String(localized: "\(base) · \(player.teammateMatches)A/\(player.opponentMatches)E")
		} else if !showEncounterSplit && player.opponentMatches > 0 {
			return String(localized: "\(base) · \(player.opponentMatches) vs")
		}
		return base
	}
	
	var body: some View {
		let stats = player.stats
		let wrColor = GroupFormatters.winRateColor(stats.winRate, decided: stats.decidedMatches)
		let badge = roleBadge
		
		HStack(alignment: .center, spacing: 10) {
			VStack(spacing: 5) {
				GroupAvatarTile(cardID: player.cardID, size: 44)
				
				ZStack(alignment: .leading) {
					Capsule()
						.fill(Color.secondary.opacity(Double(0.18)))
					if stats.decidedMatches > 0 {
						HorizontalFillCapsuleShape(fraction: stats.winRate, minWidth: 4)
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
					badgePill(badge.text, color: badge.color)
					
					Text(recordSubtitle)
						.font(.caption.monospacedDigit())
						.foregroundStyle(.secondary)
						.lineLimit(1)
						.minimumScaleFactor(0.85)
				}
				.frame(maxWidth: .infinity, alignment: .leading)
				
				HStack(spacing: 4) {
					Text("K/D \(GroupFormatters.kdText(stats.kd))")
						.frame(maxWidth: .infinity, alignment: .leading)
					Text("ACS \(Int(stats.avgACS.rounded()))")
						.frame(maxWidth: .infinity, alignment: .leading)
					Text("HS \(Int(stats.hsPercent.rounded()))%")
						.frame(maxWidth: .infinity, alignment: .leading)
				}
				.font(.caption2.monospacedDigit())
				.foregroundStyle(.secondary)
				.lineLimit(1)
				.minimumScaleFactor(0.85)
			}
			
			VStack(alignment: .trailing, spacing: 4) {
				Text(GroupFormatters.percentText(stats.winRate))
					.font(.subheadline.weight(.bold).monospacedDigit())
					.foregroundStyle(wrColor)
					.lineLimit(1)
				
				let roundedDelta = Int(player.winRateDeltaVsOverall.rounded())
				if roundedDelta != 0 {
					let dColor = GroupFormatters.deltaColor(player.winRateDeltaVsOverall)
					Text(GroupFormatters.deltaPercentText(player.winRateDeltaVsOverall))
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
				
				Text(stats.rankedMatches > 0 ? GroupFormatters.rrText(stats.netRR) : "— RR")
					.font(.caption2.weight(.semibold).monospacedDigit())
					.foregroundStyle(
						stats.rankedMatches > 0
							? (stats.netRR >= 0 ? Color.valorantBlue : Color.valorantRed)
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
		if player.hasResolvedName {
			(Text(AppSettings.isStreamerModeEnabled ? "•••••" : player.gameName)
				.font(.subheadline.weight(.bold))
				.foregroundColor(.primary)
			+ Text(AppSettings.isStreamerModeEnabled ? " #••••" : (player.tagLine.isEmpty ? "" : " #\(player.tagLine)"))
				.font(.caption)
				.foregroundColor(.secondary))
			.lineLimit(1)
			.minimumScaleFactor(0.88)
			.truncationMode(.tail)
		} else if isResolvingNames {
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
	let squad: SquadPerformanceReport
	let isResolvingNames: Bool
	
	static func == (lhs: SquadRow, rhs: SquadRow) -> Bool {
		lhs.squad == rhs.squad
			&& (lhs.squad.members.allSatisfy(\.hasResolvedName) ? true : lhs.isResolvingNames == rhs.isResolvingNames)
	}
	
	private var hasNamedMember: Bool {
		squad.members.contains(where: \.hasResolvedName)
	}
	
	private var squadDisplayNames: String {
		if !hasNamedMember && isResolvingNames {
			return String(localized: "Loading teammates…")
		}
		return squad.namesSummary
	}
	
	var body: some View {
		let stats = squad.stats
		let wrColor = GroupFormatters.winRateColor(stats.winRate, decided: stats.decidedMatches)
		
		HStack(alignment: .center, spacing: 10) {
			VStack(alignment: .leading, spacing: 6) {
				HStack(spacing: 7) {
					OverlappingSquadAvatars(members: squad.members, size: 26)
					
					Text(squad.stackLabel.uppercased())
						.font(.caption2.weight(.heavy))
						.foregroundStyle(.tint)
						.padding(.horizontal, 6)
						.padding(.vertical, 2)
						.background { Capsule().fill(.tint).opacity(Double(0.14)) }
						.fixedSize()
					
					Text("\(stats.matches)G · \(stats.recordText)")
						.font(.caption.monospacedDigit())
						.foregroundStyle(.secondary)
						.lineLimit(1)
						.minimumScaleFactor(0.85)
				}
				
				Text(squadDisplayNames)
					.font(.subheadline.weight(.bold))
					.foregroundStyle((hasNamedMember || !isResolvingNames) ? .primary : .secondary)
					.lineLimit(2)
					.minimumScaleFactor(0.88)
					.frame(maxWidth: .infinity, minHeight: 20, alignment: .leading)
				
				HStack(spacing: 4) {
					Text("K/D \(GroupFormatters.kdText(stats.kd))")
						.frame(maxWidth: .infinity, alignment: .leading)
					Text("ACS \(Int(stats.avgACS.rounded()))")
						.frame(maxWidth: .infinity, alignment: .leading)
					Text("HS \(Int(stats.hsPercent.rounded()))%")
						.frame(maxWidth: .infinity, alignment: .leading)
				}
				.font(.caption2.monospacedDigit())
				.foregroundStyle(.secondary)
				.lineLimit(1)
				.minimumScaleFactor(0.85)
			}
			
			VStack(alignment: .trailing, spacing: 4) {
				Text(GroupFormatters.percentText(stats.winRate))
					.font(.subheadline.weight(.bold).monospacedDigit())
					.foregroundStyle(wrColor)
					.lineLimit(1)
				
				Text(stats.rankedMatches > 0 ? GroupFormatters.rrText(stats.netRR) : "— RR")
					.font(.caption2.weight(.semibold).monospacedDigit())
					.foregroundStyle(
						stats.rankedMatches > 0
							? (stats.netRR >= 0 ? Color.valorantBlue : Color.valorantRed)
							: Color.secondary.opacity(Double(0.45))
					)
					.lineLimit(1)
				
				Text(squad.lastPlayed.formatted(.dateTime.day().month(.abbreviated)))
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

struct SharedMatchEntryRow: View {
	let entry: GroupSharedMatchEntry
	let mapName: String
	let queueName: String?
	
	var body: some View {
		let outcomeColor: Color = entry.tied ? .secondary : (entry.won ? .valorantBlue : .valorantRed)
		
		HStack(spacing: 10) {
			if let agentID = entry.userAgentID {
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
					Text(mapName)
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.primary)
						.lineLimit(1)
					
					if let queueName {
						Text(queueName)
							.font(.caption2)
							.foregroundStyle(.secondary)
							.lineLimit(1)
					}
					
					if entry.partySize >= 2 {
						Text(GroupPerformanceCalculator.stackLabel(for: entry.partySize))
							.font(.caption2.weight(.bold))
							.foregroundStyle(.tint)
							.padding(.horizontal, 5)
							.padding(.vertical, 1)
							.background { Capsule().fill(.tint).opacity(Double(0.14)) }
					}
				}
				
				HStack(spacing: 6) {
					Text("\(entry.userKills)/\(entry.userDeaths)/\(entry.userAssists) · \(entry.userACS) ACS")
						.monospacedDigit()
					if let pk = entry.partnerKills, let pd = entry.partnerDeaths, let pa = entry.partnerAssists {
						(entry.wasSameTeam ? Text("· Mate \(pk)/\(pd)/\(pa)") : Text("· Enemy \(pk)/\(pd)/\(pa)"))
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
					Text(entry.scoreText)
						.font(.caption.weight(.bold).monospacedDigit())
						.foregroundStyle(outcomeColor)
					if let rr = entry.rrDelta {
						Text(rr >= 0 ? "+\(rr)" : "\(rr)")
							.font(.caption2.weight(.bold).monospacedDigit())
							.foregroundStyle(rr >= 0 ? Color.valorantBlue : Color.valorantRed)
					}
				}
				
				Text(entry.gameStart.formatted(.dateTime.day().month(.abbreviated)))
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

struct GroupAvatarTile: View {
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
	@EnvironmentObject private var socialManager: SocialManager
	@Binding var friendHints: [User.ID: GroupFriendHint]
	
	var body: some View {
		Color.clear
			.frame(width: 0, height: 0)
			.onAppear { syncHints() }
			.onChange(of: socialManager.friends) { _ in syncHints() }
	}
	
	private func syncHints() {
		var updated: [User.ID: GroupFriendHint] = [:]
		for friend in socialManager.friends where !friend.isIncomingRequest && !friend.isOutgoingRequest {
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

struct OverlappingSquadAvatars: View {
	let members: [SquadMemberStat]
	let size: CGFloat
	
	var body: some View {
		let visible = Array(members.prefix(4))
		HStack(spacing: -(size * 0.28)) {
			ForEach(visible) { member in
				GroupAvatarTile(cardID: member.cardID, size: size)
					.overlay(
						RoundedRectangle(cornerRadius: max(7, size * 0.22), style: .continuous)
							.stroke(Color.secondaryGroupedBackground, lineWidth: 2)
					)
			}
		}
	}
}
