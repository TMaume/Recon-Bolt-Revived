import XCTest
import ValorantAPI
#if canImport(ReconBoltCore)
@testable import ReconBoltCore
#else
@testable import Recon_Bolt
#endif

final class AnalyticsAndVetoTests: XCTestCase {
	private func decodeGuide(
		id: String,
		agent: String = "Sova",
		side: String = "Attack",
		x: Double,
		y: Double
	) throws -> LineupGuide {
		let json = """
		{
			"id": "\(id)",
			"title": "Lineup \(id)",
			"agent": "\(agent)",
			"side": "\(side)",
			"endPosition": { "x": \(x), "y": \(y) }
		}
		"""
		return try JSONDecoder().decode(LineupGuide.self, from: Data(json.utf8))
	}
	
	private func makeRound(number: Int, winningTeam: String, winningTeamRole: String? = nil) throws -> RoundResult {
		let roleFragment = winningTeamRole.map { "\"winningTeamRole\":\"\($0)\"," } ?? ""
		let json = """
		{
			"roundNum": \(number),
			"roundResult": "Eliminated",
			"roundResultCode": "Eliminated",
			"roundCeremony": "CeremonyDefault",
			"winningTeam": "\(winningTeam)",
			\(roleFragment)
			"playerStats": []
		}
		"""
		return try JSONDecoder().decode(RoundResult.self, from: Data(json.utf8))
	}
	
	private func makeMatchSummary(
		matchID: Match.ID = Match.ID(),
		mapID: MapID,
		queueID: QueueID? = .competitive,
		modeID: GameMode.ID = .standard,
		seasonID: Season.ID,
		won: Bool,
		userAgentID: Agent.ID? = nil,
		participants: [CachedGroupParticipant] = []
	) -> CachedGroupMatchSummary {
		CachedGroupMatchSummary(
			matchID: matchID,
			gameStart: Date(timeIntervalSince1970: 1_760_000_000),
			gameLength: 2_100,
			mapID: mapID,
			queueID: queueID,
			modeID: modeID,
			seasonID: seasonID,
			isRanked: queueID == .competitive,
			isCompleted: true,
			won: won,
			tied: false,
			roundsWon: won ? 13 : 8,
			roundsLost: won ? 8 : 13,
			userAgentID: userAgentID,
			userKills: 18,
			userDeaths: 12,
			userAssists: 5,
			userScore: 4_200,
			userRoundsPlayed: 21,
			userDamage: 3_000,
			userHeadshots: 10,
			userBodyshots: 30,
			userLegshots: 5,
			participants: participants
		)
	}
	
	func testLineupsClusterEngineZoomQuantizationAndFiltering() throws {
		XCTAssertEqual(LineupsClusterEngine.quantizedZoomBucket(for: 0.4), 1.0)
		XCTAssertEqual(LineupsClusterEngine.quantizedZoomBucket(for: 9.0), 6.0)
		XCTAssertEqual(LineupsClusterEngine.quantizedZoomBucket(for: 2.13), 2.2)
		
		let empty = LineupsClusterEngine.buildClusters(from: [], canvasSide: 300, zoomScale: 1)
		XCTAssertTrue(empty.isEmpty)
		
		let invalid = try decodeGuide(id: "oob", x: 120, y: 50)
		let valid = try decodeGuide(id: "in", x: 50, y: 50)
		let filtered = LineupsClusterEngine.buildClusters(from: [invalid, valid], canvasSide: 300, zoomScale: 1)
		XCTAssertEqual(filtered.count, 1)
		XCTAssertEqual(filtered.first?.lineups.first?.id, "in")
	}
	
	func testLineupsClusterEngineMergesAndSplitsWithZoom() throws {
		let g1 = try decodeGuide(id: "1", agent: "sova", side: "Attack", x: 50, y: 50)
		let g2 = try decodeGuide(id: "2", agent: "Sova", side: "Defense", x: 55, y: 50)
		let g3 = try decodeGuide(id: "3", agent: "brimstone", side: "Attack", x: 50.5, y: 50.5)
		
		let zoomedOut = LineupsClusterEngine.buildClusters(from: [g1, g2, g3], canvasSide: 300, zoomScale: 1)
		XCTAssertEqual(zoomedOut.count, 1)
		let cluster = try XCTUnwrap(zoomedOut.first)
		XCTAssertEqual(cluster.count, 3)
		XCTAssertEqual(cluster.distinctAgents, ["Sova", "Brimstone"])
		XCTAssertEqual(cluster.dominantSide, .all)
		XCTAssertFalse(cluster.isCompactTargetSpot)
		
		let zoomedIn = LineupsClusterEngine.buildClusters(from: [g1, g2], canvasSide: 300, zoomScale: 5)
		XCTAssertEqual(zoomedIn.count, 2)
		XCTAssertTrue(zoomedIn.allSatisfy(\.isCompactTargetSpot))
		XCTAssertEqual(zoomedIn.first?.dominantSide, .attack)
		XCTAssertEqual(zoomedIn.last?.dominantSide, .defense)
	}
	
	func testTeamCompVetoCalculatorEmptyAndAggregation() {
		let selfID = User.ID()
		let seasonID = Season.ID()
		let emptyPlan = TeamCompVetoCalculator.compute(input: .init(
			userID: selfID,
			selfName: "Self",
			selectedTeammateIDs: [],
			entries: [],
			extraEntriesByTeammate: [:],
			friendHints: [:],
			resolvedNames: [:],
			selectedActID: nil,
			queueScope: .competitive,
			assets: nil,
			manualAgentOverrides: [:]
		))
		XCTAssertEqual(emptyPlan.roster.count, 1)
		XCTAssertTrue(emptyPlan.mapRecommendations.isEmpty)
		
		let agentA = Agent.ID()
		let agentOverride = Agent.ID()
		let entries = [
			makeMatchSummary(mapID: .ascent, seasonID: seasonID, won: true, userAgentID: agentA),
			makeMatchSummary(mapID: .ascent, seasonID: seasonID, won: true, userAgentID: agentA),
			makeMatchSummary(mapID: .bind, seasonID: seasonID, won: false, userAgentID: agentA),
			makeMatchSummary(mapID: .haven, queueID: .deathmatch, modeID: .deathmatch, seasonID: seasonID, won: true, userAgentID: agentA),
		]
		let plan = TeamCompVetoCalculator.compute(input: .init(
			userID: selfID,
			selfName: "Self",
			selectedTeammateIDs: [],
			entries: entries,
			extraEntriesByTeammate: [:],
			friendHints: [:],
			resolvedNames: [:],
			selectedActID: seasonID,
			queueScope: .competitive,
			assets: nil,
			manualAgentOverrides: [.ascent: [selfID: agentOverride]]
		))
		let mapIDs = Set(plan.mapRecommendations.map(\.mapID))
		XCTAssertEqual(mapIDs, [.ascent, .bind])
		XCTAssertEqual(plan.mapRecommendations.first?.mapID, .ascent)
		let ascentAssignment = plan.recommendation(for: .ascent)?.assignments.first(where: \.isSelf)
		XCTAssertEqual(ascentAssignment?.agentID, agentOverride)
		XCTAssertEqual(ascentAssignment?.isManualOverride, true)
	}
	
	func testActWrappedIsAttackRoundLogic() throws {
		let red = Team.ID("Red")
		let blue = Team.ID("Blue")
		
		let explicitWin = try makeRound(number: 15, winningTeam: "Red", winningTeamRole: "Attacker")
		XCTAssertTrue(ActWrappedAnalytics.isAttackRound(round: explicitWin, teamID: red, queueID: .competitive))
		XCTAssertFalse(ActWrappedAnalytics.isAttackRound(round: explicitWin, teamID: blue, queueID: .competitive))
		
		let firstHalf = try makeRound(number: 0, winningTeam: "Red")
		XCTAssertTrue(ActWrappedAnalytics.isAttackRound(round: firstHalf, teamID: red, queueID: .competitive))
		XCTAssertFalse(ActWrappedAnalytics.isAttackRound(round: firstHalf, teamID: blue, queueID: .competitive))
		
		let secondHalf = try makeRound(number: 12, winningTeam: "Red")
		XCTAssertFalse(ActWrappedAnalytics.isAttackRound(round: secondHalf, teamID: red, queueID: .competitive))
		XCTAssertTrue(ActWrappedAnalytics.isAttackRound(round: secondHalf, teamID: blue, queueID: .competitive))
		
		let otEven = try makeRound(number: 24, winningTeam: "Red")
		let otOdd = try makeRound(number: 25, winningTeam: "Red")
		XCTAssertTrue(ActWrappedAnalytics.isAttackRound(round: otEven, teamID: red, queueID: .competitive))
		XCTAssertFalse(ActWrappedAnalytics.isAttackRound(round: otOdd, teamID: red, queueID: .competitive))
		
		let swiftSecondHalf = try makeRound(number: 4, winningTeam: "Red")
		XCTAssertFalse(ActWrappedAnalytics.isAttackRound(round: swiftSecondHalf, teamID: red, queueID: .swiftplay))
	}
	
	func testGroupPerformanceQueueScopeAndCombatStats() {
		XCTAssertTrue(GroupPerformanceQueueScope.competitive.accepts(queueID: .competitive, modeID: .standard))
		XCTAssertTrue(GroupPerformanceQueueScope.competitive.accepts(queueID: .premier, modeID: .standard))
		XCTAssertFalse(GroupPerformanceQueueScope.competitive.accepts(queueID: .unrated, modeID: .standard))
		XCTAssertFalse(GroupPerformanceQueueScope.allTeamModes.accepts(queueID: .deathmatch, modeID: .deathmatch))
		XCTAssertFalse(GroupPerformanceQueueScope.allTeamModes.accepts(queueID: .custom, modeID: .standard))
		XCTAssertFalse(GroupPerformanceQueueScope.allQueues.accepts(queueID: nil, modeID: .practice))
		XCTAssertFalse(GroupPerformanceQueueScope.allQueues.accepts(queueID: nil, modeID: .onboarding))
		XCTAssertTrue(GroupPerformanceQueueScope.teamDeathmatch.accepts(queueID: .teamDeathmatch, modeID: .standard))
		
		let stats = GroupCombatStats(
			matches: 5,
			wins: 3,
			losses: 1,
			draws: 1,
			kills: 40,
			deaths: 20,
			totalScore: 4_000,
			totalRounds: 20,
			totalDamage: 3_200,
			headshots: 10,
			totalHits: 40
		)
		XCTAssertEqual(stats.decidedMatches, 4)
		XCTAssertEqual(stats.winRate, Double(0.75), accuracy: Double(0.0001))
		XCTAssertEqual(stats.kd, Double(2.0), accuracy: Double(0.0001))
		XCTAssertEqual(stats.avgACS, Double(200), accuracy: Double(0.0001))
		XCTAssertEqual(stats.avgADR, Double(160), accuracy: Double(0.0001))
		XCTAssertEqual(stats.hsPercent, Double(25), accuracy: Double(0.0001))
		XCTAssertEqual(stats.recordText, "3W–1L–1D")
	}
}
