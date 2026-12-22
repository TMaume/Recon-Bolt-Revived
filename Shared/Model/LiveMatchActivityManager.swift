import ReconBoltWidgetCore
import Foundation
import SwiftUI
import ValorantAPI
#if canImport(ActivityKit)
import ActivityKit
#endif

@MainActor
public final class LiveMatchActivityManager: ObservableObject {
	public static let shared = LiveMatchActivityManager()
	/// Temporarily disabled while iOS background Live Activity updates require an APNs push backend.
	public static let isFeatureEnabled = false
	
	@Published public private(set) var isActivityActive = false
	
	#if canImport(ActivityKit)
	private var lastMatchID: String?
	private var lastCoreGameUpdateAt: Date?
	private var storedLastState: Any?
	#endif
	
	private init() {
		if Self.isFeatureEnabled {
			syncActiveFlag()
		} else {
			endAllActivities(immediately: true)
		}
	}
	
	public var isEnabledInSettings: Bool {
		Self.isFeatureEnabled && (UserDefaults.standard.object(forKey: AppSettings.LiveActivityKeys.enabled) as? Bool ?? true)
	}
	
	private var currentDetailModeRaw: String {
		UserDefaults.standard.string(forKey: AppSettings.LiveActivityKeys.detailMode) ?? "full"
	}
	
	public func syncActiveFlag() {
		#if canImport(ActivityKit)
		if #available(iOS 16.1, *) {
			isActivityActive = !Activity<LiveMatchActivityAttributes>.activities.isEmpty
			return
		}
		#endif
		isActivityActive = false
	}
	
	func updateFromPregame(
		_ info: LivePregameInfo,
		userID: User.ID,
		assets: AssetCollection?,
		accountName: String? = nil
	) {
		#if canImport(ActivityKit)
		guard #available(iOS 16.1, *), isEnabledInSettings else { return }
		lastCoreGameUpdateAt = Date()
		let ownPlayer = info.team.players.first { $0.id == userID }
		let agentName = ownPlayer?.agentID.flatMap { assets?.agents[$0]?.displayName }
		let endDate: Date? = info.state == .provisioned || info.timeRemainingInPhase <= Double(0.5)
			? nil
			: Date().addingTimeInterval(info.timeRemainingInPhase)
		let state = LiveMatchActivityAttributes.ContentState(
			phase: .agentSelect,
			mapName: mapName(for: info.mapID, assets: assets),
			queueName: queueName(for: info.queueID, provisioningFlow: info.provisioningFlowID, assets: assets),
			agentName: agentName,
			isLockedIn: ownPlayer?.isLockedIn ?? false,
			allyLocks: info.team.players.count(where: \.isLockedIn),
			allyTotal: max(1, info.team.players.count),
			enemyLocks: info.enemyTeamLockCount,
			enemyTotal: max(1, info.enemyTeamSize),
			teamSide: teamSideName(for: info.team.id),
			phaseEndDate: endDate,
			detailModeRaw: currentDetailModeRaw
		)
		upsert(matchID: info.id.rawID.description, accountName: accountName, state: state)
		#endif
	}
	
	func updateFromLiveGame(
		_ info: LiveGameInfo,
		userID: User.ID,
		assets: AssetCollection?,
		presence: XMPPPresenceUpdate?,
		accountName: String? = nil
	) {
		#if canImport(ActivityKit)
		guard #available(iOS 16.1, *), isEnabledInSettings else { return }
		lastCoreGameUpdateAt = Date()
		let ownPlayer = info.players.first { $0.id == userID }
		let agentName = ownPlayer?.agentID.flatMap { assets?.agents[$0]?.displayName }
		let sameTeamCount = ownPlayer.map { own in info.players.count(where: { $0.teamID == own.teamID }) } ?? 5
		let otherCount = max(0, info.players.count - sameTeamCount)
		let matchIDString = info.id.rawID.description
		let sameMatchExisting = (lastMatchID == matchIDString)
			? (storedLastState as? LiveMatchActivityAttributes.ContentState)
			: nil
		let resolvedAllyScore = (presence?.status == .inGame ? presence?.allyScore : nil) ?? sameMatchExisting?.allyScore
		let resolvedEnemyScore = (presence?.status == .inGame ? presence?.enemyScore : nil) ?? sameMatchExisting?.enemyScore
		let state = LiveMatchActivityAttributes.ContentState(
			phase: .inGame,
			mapName: mapName(for: info.mapID, assets: assets),
			queueName: queueName(for: info.queueID, provisioningFlow: info.provisioningFlowID, assets: assets),
			agentName: agentName,
			isLockedIn: agentName != nil,
			allyLocks: sameTeamCount,
			allyTotal: max(1, sameTeamCount),
			enemyLocks: otherCount,
			enemyTotal: max(1, otherCount),
			teamSide: ownPlayer.flatMap { teamSideName(for: $0.teamID) },
			phaseEndDate: nil,
			allyScore: resolvedAllyScore,
			enemyScore: resolvedEnemyScore,
			detailModeRaw: currentDetailModeRaw
		)
		upsert(matchID: matchIDString, accountName: accountName, state: state)
		#endif
	}
	
	func updateFromXMPPPresence(
		_ presence: XMPPPresenceUpdate?,
		assets: AssetCollection?,
		accountName: String? = nil
	) {
		#if canImport(ActivityKit)
		guard #available(iOS 16.1, *), let presence else { return }
		guard isEnabledInSettings else {
			endAllActivities(immediately: true)
			return
		}
		if presence.status == .offline || presence.status == .away {
			endAllActivities()
			return
		}
		if presence.status == .online {
			if let existingState = storedLastState as? LiveMatchActivityAttributes.ContentState,
			   existingState.phase != .queue {
				let recentCore = lastCoreGameUpdateAt.map { Date().timeIntervalSince($0) < TimeInterval(5) } ?? false
				if !recentCore {
					endAllActivities()
				}
			}
			return
		}
		
		let resolvedMap = mapName(forPath: presence.mapPath, assets: assets)
		let resolvedQueue = queueName(forRaw: presence.queueID, provisioningFlow: presence.provisioningFlow, assets: assets)
		if presence.status == .inGame {
			if let existing = storedLastState as? LiveMatchActivityAttributes.ContentState,
			   existing.phase == .inGame,
			   let existingMatchID = lastMatchID {
				var updated = existing
				if !resolvedMap.isEmpty, existing.mapName == "VALORANT" { updated.mapName = resolvedMap }
				if !resolvedQueue.isEmpty, existing.queueName == String(localized: "Match") { updated.queueName = resolvedQueue }
				updated.allyScore = presence.allyScore ?? existing.allyScore
				updated.enemyScore = presence.enemyScore ?? existing.enemyScore
				updated.detailModeRaw = currentDetailModeRaw
				updated.updatedAt = Date()
				upsert(matchID: existingMatchID, accountName: accountName, state: updated)
			} else {
				let state = LiveMatchActivityAttributes.ContentState(
					phase: .inGame,
					mapName: resolvedMap,
					queueName: resolvedQueue,
					allyScore: presence.allyScore,
					enemyScore: presence.enemyScore,
					detailModeRaw: currentDetailModeRaw
				)
				upsert(matchID: presence.partyID ?? "xmpp-live", accountName: accountName, state: state)
			}
		} else if presence.status == .pregame {
			if let existing = storedLastState as? LiveMatchActivityAttributes.ContentState,
			   existing.phase == .agentSelect {
				return
			}
			let state = LiveMatchActivityAttributes.ContentState(
				phase: .agentSelect,
				mapName: resolvedMap,
				queueName: resolvedQueue,
				detailModeRaw: currentDetailModeRaw
			)
			upsert(matchID: presence.partyID ?? "xmpp-pregame", accountName: accountName, state: state)
		}
		#endif
	}
	
	func updateFromParty(
		_ party: Party?,
		assets: AssetCollection?,
		accountName: String? = nil
	) {
		#if canImport(ActivityKit)
		guard #available(iOS 16.1, *) else { return }
		guard isEnabledInSettings else {
			endAllActivities(immediately: true)
			return
		}
		if let existing = storedLastState as? LiveMatchActivityAttributes.ContentState,
		   existing.phase != .queue {
			return
		}
		guard let party,
			  party.state == .inMatchmaking || party.state == .startingMatchmaking else {
			if let existing = storedLastState as? LiveMatchActivityAttributes.ContentState,
			   existing.phase == .queue {
				endAllActivities(immediately: true)
			}
			return
		}
		let queue = queueName(
			for: party.isCustomGame ? .custom : party.matchmakingData.queueID,
			provisioningFlow: nil,
			assets: assets
		)
		let state = LiveMatchActivityAttributes.ContentState(
			phase: .queue,
			mapName: String(localized: "Searching Match"),
			queueName: queue,
			phaseEndDate: party.queueEntryTime,
			partySize: party.members.count,
			maxPartySize: 5,
			detailModeRaw: currentDetailModeRaw
		)
		upsert(matchID: "party-\(party.id.rawID.description)", accountName: accountName, state: state)
		#endif
	}
	
	public func endAllActivities(immediately: Bool = false) {
		#if canImport(ActivityKit)
		guard #available(iOS 16.1, *) else { return }
		lastMatchID = nil
		storedLastState = nil
		isActivityActive = false
		let policy: ActivityUIDismissalPolicy = immediately ? .immediate : .after(Date().addingTimeInterval(TimeInterval(30)))
		let active = Activity<LiveMatchActivityAttributes>.activities
		guard !active.isEmpty else { return }
		Task {
			for activity in active {
				if #available(iOS 16.2, *) {
					await activity.end(nil, dismissalPolicy: policy)
				} else {
					await activity.end(using: nil, dismissalPolicy: policy)
				}
			}
		}
		#endif
	}
	
	#if canImport(ActivityKit)
	@available(iOS 16.1, *)
	private func upsert(
		matchID: String,
		accountName: String?,
		state: LiveMatchActivityAttributes.ContentState
	) {
		guard Self.isFeatureEnabled, ActivityAuthorizationInfo().areActivitiesEnabled else {
			isActivityActive = false
			return
		}
		let normalizedAccount = (accountName?.isEmpty == false) ? accountName! : "VALORANT"
		if lastMatchID == matchID,
		   let previous = storedLastState as? LiveMatchActivityAttributes.ContentState,
		   previous.isSemanticallyEqual(to: state) {
			return
		}
		lastMatchID = matchID
		storedLastState = state
		isActivityActive = true
		
		let existingActivities = Activity<LiveMatchActivityAttributes>.activities
		if let matching = existingActivities.first(where: { $0.attributes.matchID == matchID }) {
			let stale = state.phaseEndDate ?? Date().addingTimeInterval(TimeInterval(1_800))
			Task {
				if #available(iOS 16.2, *) {
					await matching.update(ActivityContent(state: state, staleDate: stale))
				} else {
					await matching.update(using: state)
				}
			}
			return
		}
		
		if !existingActivities.isEmpty {
			Task {
				for activity in existingActivities {
					if #available(iOS 16.2, *) {
						await activity.end(nil, dismissalPolicy: .immediate)
					} else {
						await activity.end(using: nil, dismissalPolicy: .immediate)
					}
				}
			}
		}
		
		let attributes = LiveMatchActivityAttributes(matchID: matchID, accountName: normalizedAccount)
		do {
			if #available(iOS 16.2, *) {
				let stale = state.phaseEndDate ?? Date().addingTimeInterval(TimeInterval(1_800))
				_ = try Activity.request(
					attributes: attributes,
					content: ActivityContent(state: state, staleDate: stale),
					pushType: nil
				)
			} else {
				_ = try Activity.request(attributes: attributes, contentState: state, pushType: nil)
			}
		} catch {
			isActivityActive = !Activity<LiveMatchActivityAttributes>.activities.isEmpty
		}
	}
	#endif
}

private extension LiveMatchActivityManager {
	func mapName(for mapID: MapID, assets: AssetCollection?) -> String {
		if mapID.isShootingRange { return String(localized: "The Range") }
		if let name = assets?.maps[mapID]?.displayName, !name.isEmpty {
			return name
		}
		let short = CustomGameConfigs.mapShortName(from: mapID.rawValue)
		return short.isEmpty ? "VALORANT" : short
	}
	
	func mapName(forPath path: String?, assets: AssetCollection?) -> String {
		guard let path, !path.isEmpty else { return "VALORANT" }
		if let name = assets?.mapInfo(for: path)?.displayName, !name.isEmpty {
			return name
		}
		let short = CustomGameConfigs.mapShortName(from: path)
		return short.isEmpty ? "VALORANT" : short
	}
	
	func queueName(
		for queueID: QueueID?,
		provisioningFlow: ProvisioningFlow.ID?,
		assets: AssetCollection?
	) -> String {
		if provisioningFlow == .customGame { return String(localized: "Custom") }
		if provisioningFlow == .shootingRange { return String(localized: "Range") }
		guard let queueID else { return String(localized: "Match") }
		return assets?.queues[queueID]?.name
			?? queueID.rawValue.replacingOccurrences(of: "_", with: " ").capitalized
	}
	
	func queueName(forRaw queueRaw: String?, provisioningFlow: String?, assets: AssetCollection?) -> String {
		if provisioningFlow == "CustomGame" { return String(localized: "Custom") }
		guard let queueRaw, !queueRaw.isEmpty else { return String(localized: "Match") }
		return assets?.queues[QueueID(queueRaw)]?.name
			?? queueRaw.replacingOccurrences(of: "_", with: " ").capitalized
	}
	
	func teamSideName(for teamID: Team.ID) -> String? {
		if let gauntlet = teamID.gauntletDisplayName {
			return gauntlet
		}
		switch teamID.rawID.lowercased() {
		case "blue": return String(localized: "Defender")
		case "red": return String(localized: "Attacker")
		default: return nil
		}
	}
}

extension LiveMatchActivityManager {
	func syncFromClient(
		_ client: ValorantClient,
		assets: AssetCollection?,
		presence: XMPPPresenceUpdate? = nil,
		accountName: String? = nil
	) async {
		guard isEnabledInSettings else {
			endAllActivities(immediately: true)
			return
		}
		if let activeMatch = try? await client.getActiveMatch() {
			if activeMatch.inPregame, let info = try? await client.getLivePregameInfo(activeMatch.id) {
				updateFromPregame(info, userID: client.userID, assets: assets, accountName: accountName)
				return
			}
			if !activeMatch.inPregame, let info = try? await client.getLiveGameInfo(activeMatch.id) {
				updateFromLiveGame(info, userID: client.userID, assets: assets, presence: presence, accountName: accountName)
				return
			}
		}
		if let party = try? await client.getPartyInfo() {
			updateFromParty(party, assets: assets, accountName: accountName)
			return
		}
		if isActivityActive {
			endAllActivities()
		}
	}
}
