import Foundation
import ValorantAPI

final class LiveDebugURLProtocol: URLProtocol {
	private static let passthroughSession = URLSession(configuration: .ephemeral)
	private static let resourceNotFoundBody: [String: Any] = [
		"errorCode": "RESOURCE_NOT_FOUND",
		"message": "Simulated resource not found"
	]
	private var activeTask: URLSessionDataTask?

	override static func canInit(with request: URLRequest) -> Bool {
		guard LiveDebugSimulator.isEnabledSnapshot,
			  let url = request.url else {
			return false
		}
		let path = url.path.lowercased()
		if path.hasPrefix("/parties/v1/")
			|| path.hasPrefix("/pregame/v1/")
			|| path.hasPrefix("/core-game/v1/") {
			return true
		}
		if path.hasPrefix("/mmr/v1/players/") || path.hasPrefix("/match-history/v1/history/") {
			return path.contains(LiveDebugSimulator.syntheticPlayerPrefix)
		}
		if path.hasPrefix("/match-details/v1/matches/") {
			return path.contains(LiveDebugSimulator.syntheticMatchPrefix)
		}
		if path == "/name-service/v2/players",
		   let body = readBodyData(from: request),
		   let text = String(data: body, encoding: .utf8)?.lowercased() {
			return text.contains(LiveDebugSimulator.syntheticPlayerPrefix)
		}
		return false
	}

	override static func canonicalRequest(for request: URLRequest) -> URLRequest {
		request
	}

	override func startLoading() {
		guard let url = request.url else {
			client?.urlProtocol(self, didFailWithError: URLError(.badURL))
			return
		}
		let path = url.path
		let method = request.httpMethod?.uppercased() ?? "GET"
		let bodyData = Self.readBodyData(from: request)

		if path.lowercased() == "/name-service/v2/players" {
			handleMixedNameService(url: url, bodyData: bodyData)
			return
		}

		let (status, payload) = routeRequest(path: path, method: method, bodyData: bodyData)
		respond(url: url, statusCode: status, jsonObject: payload)
	}

	override func stopLoading() {
		activeTask?.cancel()
		activeTask = nil
	}

	private func respond(url: URL, statusCode: Int, jsonObject: Any?) {
		let data: Data
		if let jsonObject {
			data = (try? JSONSerialization.data(withJSONObject: jsonObject, options: [])) ?? Data()
		} else {
			data = Data()
		}
		let response = HTTPURLResponse(
			url: url,
			statusCode: statusCode,
			httpVersion: "HTTP/1.1",
			headerFields: ["Content-Type": "application/json"]
		)!
		client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
		if !data.isEmpty {
			client?.urlProtocol(self, didLoad: data)
		}
		client?.urlProtocolDidFinishLoading(self)
	}

	private func handleMixedNameService(url: URL, bodyData: Data?) {
		let requestedIDs = (try? JSONSerialization.jsonObject(with: bodyData ?? Data())) as? [String] ?? []
		let snap = LiveDebugSimulator.currentSnapshot()
		let simLookup = Dictionary(
			uniqueKeysWithValues: (snap.partyMembers + snap.allyFillPlayers + snap.enemyPlayers)
				.map { ($0.id.uuidString.lowercased(), $0) }
		)
		var syntheticResults: [[String: Any]] = []
		var realIDs: [String] = []
		for rawID in requestedIDs {
			let lower = rawID.lowercased()
			if let simPlayer = simLookup[lower] {
				syntheticResults.append([
					"Subject": simPlayer.id.uuidString.lowercased(),
					"GameName": simPlayer.gameName,
					"TagLine": simPlayer.tagLine
				])
			} else if lower.hasPrefix(LiveDebugSimulator.syntheticPlayerPrefix) {
				syntheticResults.append([
					"Subject": lower,
					"GameName": "SimPlayer",
					"TagLine": "000"
				])
			} else {
				realIDs.append(rawID)
			}
		}
		guard !realIDs.isEmpty,
			  let forwardBody = try? JSONSerialization.data(withJSONObject: realIDs) else {
			respond(url: url, statusCode: 200, jsonObject: syntheticResults)
			return
		}
		var forwardReq = request
		forwardReq.httpBody = forwardBody
		activeTask = Self.passthroughSession.dataTask(with: forwardReq) { [weak self] data, _, _ in
			guard let self else { return }
			var merged = syntheticResults
			if let data,
			   let realUsers = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
				merged.append(contentsOf: realUsers)
			}
			self.respond(url: url, statusCode: 200, jsonObject: merged)
		}
		activeTask?.resume()
	}

	private func routeRequest(path: String, method: String, bodyData: Data?) -> (Int, Any?) {
		let lower = path.lowercased()
		if lower.hasPrefix("/parties/v1/") {
			return routeParty(path: path, lower: lower, method: method, bodyData: bodyData)
		}
		if lower.hasPrefix("/pregame/v1/") {
			return routePregame(lower: lower, method: method)
		}
		if lower.hasPrefix("/core-game/v1/") {
			return routeCoreGame(lower: lower)
		}
		if lower.hasPrefix("/mmr/v1/players/") {
			let idStr = String(lower.dropFirst("/mmr/v1/players/".count))
			return (200, LiveDebugPayloads.careerSummaryJSON(for: idStr))
		}
		if lower.hasPrefix("/match-history/v1/history/") {
			let idStr = String(lower.dropFirst("/match-history/v1/history/".count))
			return (200, LiveDebugPayloads.matchHistoryJSON(for: idStr))
		}
		if lower.hasPrefix("/match-details/v1/matches/") {
			let idStr = String(lower.dropFirst("/match-details/v1/matches/".count))
			return (200, LiveDebugPayloads.matchDetailsJSON(for: idStr))
		}
		return (404, nil)
	}

	private func routeParty(path: String, lower: String, method: String, bodyData: Data?) -> (Int, Any?) {
		let sim = LiveDebugSimulator.shared
		let snap = LiveDebugSimulator.currentSnapshot()
		if lower == "/parties/v1/parties/customgameconfigs" {
			return (200, LiveDebugPayloads.customGameConfigsJSON())
		}
		if lower.hasPrefix("/parties/v1/players/") {
			return routePartyPlayer(path: path, lower: lower, method: method, sim: sim, snap: snap)
		}
		guard snap.phase != .idle else { return (404, Self.resourceNotFoundBody) }
		let bodyDict = (try? JSONSerialization.jsonObject(with: bodyData ?? Data())) as? [String: Any] ?? [:]

		if let earlyStatus = applyPartyMutation(path: path, lower: lower, method: method, bodyDict: bodyDict, snap: snap) {
			return earlyStatus
		}
		let updated = LiveDebugSimulator.currentSnapshot()
		let localID = Self.extractUUID(after: "/members/", in: lower)
		return (200, LiveDebugPayloads.partyJSON(snapshot: updated, localPlayerID: localID))
	}

	private func applyPartyMutation(
		path: String,
		lower: String,
		method: String,
		bodyDict: [String: Any],
		snap: LiveDebugSimulator.Snapshot
	) -> (Int, Any?)? {
		let sim = LiveDebugSimulator.shared
		if lower.hasSuffix("/setready") {
			let ready = bodyDict["ready"] as? Bool ?? !snap.localReady
			sim.mutateFromProtocol { $0.localReady = ready }
		} else if lower.hasSuffix("/queue"), let queueRaw = bodyDict["queueID"] as? String {
			sim.mutateFromProtocol {
				$0.queueID = QueueID(queueRaw)
				$0.isCustomGame = false
			}
		} else if lower.hasSuffix("/matchmaking/join") {
			sim.mutateFromProtocol { $0.launchMatchmaking() }
		} else if lower.hasSuffix("/matchmaking/leave") {
			sim.mutateFromProtocol { $0.cancelMatchmaking() }
		} else if lower.hasSuffix("/accessibility"), let acc = bodyDict["accessibility"] as? String {
			sim.mutateFromProtocol { $0.accessibility = acc == "CLOSED" ? .closed : .open }
		} else if lower.hasSuffix("/invitecode") {
			sim.mutateFromProtocol {
				$0.inviteCode = method == "DELETE" ? "" : "RBV-\(Int.random(in: 1000...9999))"
			}
		} else if lower.hasSuffix("/preferredgamepods"), let pods = bodyDict["GamePodIDS"] as? [String] {
			sim.mutateFromProtocol { $0.preferredServers = pods }
		} else if lower.contains("/invites/name/") {
			handlePartyNameInvite(path: path, sim: sim)
		} else if lower.hasSuffix("/invites/decline") {
			sim.mutateFromProtocol { $0.clearIncomingInvite() }
			return (200, [:])
		} else {
			applyCustomGameMutation(path: path, lower: lower, bodyDict: bodyDict, sim: sim)
		}
		return nil
	}

	private func handlePartyNameInvite(path: String, sim: LiveDebugSimulator) {
		let comps = path.components(separatedBy: "/")
		guard let nameIdx = comps.firstIndex(of: "name"), comps.count > nameIdx + 3 else { return }
		let name = comps[nameIdx + 1].removingPercentEncoding ?? comps[nameIdx + 1]
		let tag = comps[nameIdx + 3].removingPercentEncoding ?? comps[nameIdx + 3]
		sim.mutateFromProtocol {
			$0.addRandomPlayer(to: .party, archetype: .normal)
			if let lastIdx = $0.partyMembers.indices.last {
				$0.partyMembers[lastIdx].gameName = name
				$0.partyMembers[lastIdx].tagLine = tag
			}
		}
	}

	private func applyCustomGameMutation(path: String, lower: String, bodyDict: [String: Any], sim: LiveDebugSimulator) {
		if lower.hasSuffix("/makecustomgame") {
			sim.mutateFromProtocol { $0.isCustomGame = true }
		} else if lower.hasSuffix("/makedefault") {
			let queue = (bodyDict["queueID"] as? String).map(QueueID.init)
			sim.mutateFromProtocol {
				$0.isCustomGame = false
				if let queue { $0.queueID = queue }
			}
		} else if lower.hasSuffix("/customgamesettings") {
			if let mapRaw = bodyDict["Map"] as? String {
				let mapID = MapID(mapRaw)
				sim.mutateFromProtocol { $0.mapID = mapID }
			}
		} else if lower.contains("/customgamemembership/"),
				  let playerID = (bodyDict["playerToPutOnTeam"] as? String).flatMap(UUID.init(uuidString:)),
				  let team = path.components(separatedBy: "/").last {
			sim.mutateFromProtocol { simulator in
				if let idx = simulator.partyMembers.firstIndex(where: { $0.id == playerID }) {
					simulator.partyMembers[idx].customTeam = team
				} else {
					simulator.localCustomTeam = team
				}
			}
		} else if lower.hasSuffix("/balanceteams") {
			sim.mutateFromProtocol { simulator in
				for idx in simulator.partyMembers.indices {
					simulator.partyMembers[idx].customTeam = idx.isMultiple(of: 2) ? "TeamTwo" : "TeamOne"
				}
			}
		} else if lower.hasSuffix("/startcustomgame") {
			sim.mutateFromProtocol { $0.startPregame() }
		}
	}

	private func routePartyPlayer(
		path: String,
		lower: String,
		method: String,
		sim: LiveDebugSimulator,
		snap: LiveDebugSimulator.Snapshot
	) -> (Int, Any?) {
		let comps = path.components(separatedBy: "/")
		let targetID = comps.count > 4 ? UUID(uuidString: comps[4]) : nil
		if method == "GET" {
			sim.recordObservedLocalPlayerID(targetID)
		}
		if method == "DELETE" {
			sim.mutateFromProtocol { simulator in
				if let targetID, simulator.partyMembers.contains(where: { $0.id == targetID }) {
					simulator.partyMembers.removeAll { $0.id == targetID }
				} else {
					simulator.phase = .idle
				}
			}
			return (200, [:])
		}
		if lower.contains("/joinparty/") {
			sim.mutateFromProtocol { simulator in
				simulator.clearIncomingInvite()
				simulator.phase = .party
			}
			return (200, LiveDebugPayloads.partyJSON(snapshot: LiveDebugSimulator.currentSnapshot(), localPlayerID: targetID))
		}
		if lower.contains("/leaveparty/") {
			sim.mutateFromProtocol { $0.phase = .idle }
			return (200, [:])
		}
		if lower.hasSuffix("/startsoloexperience") {
			sim.mutateFromProtocol { simulator in
				simulator.mapID = .range
				simulator.queueID = .custom
				simulator.startLiveGame()
			}
			return (200, [:])
		}
		if lower.contains("/joinbycode/") {
			sim.mutateFromProtocol { $0.phase = .party }
			let updated = LiveDebugSimulator.currentSnapshot()
			return (200, LiveDebugPayloads.partyPlayerJSON(snapshot: updated, playerID: targetID?.uuidString.lowercased() ?? ""))
		}
		guard snap.phase != .idle else { return (404, Self.resourceNotFoundBody) }
		let pid = targetID?.uuidString.lowercased() ?? comps.last ?? ""
		return (200, LiveDebugPayloads.partyPlayerJSON(snapshot: snap, playerID: pid))
	}
}

extension LiveDebugURLProtocol {
	private func routePregame(lower: String, method: String) -> (Int, Any?) {
		let sim = LiveDebugSimulator.shared
		let snap = LiveDebugSimulator.currentSnapshot()
		guard snap.phase == .pregame else {
			return (404, Self.resourceNotFoundBody)
		}
		if lower.hasPrefix("/pregame/v1/players/") {
			let pid = String(lower.dropFirst("/pregame/v1/players/".count))
			sim.recordObservedLocalPlayerID(UUID(uuidString: pid))
			return (200, [
				"Subject": pid,
				"MatchID": snap.matchID.uuidString.lowercased(),
				"Version": 1
			])
		}
		if lower.hasSuffix("/loadouts") {
			return (200, LiveDebugPayloads.loadoutsJSON(snapshot: snap, isPregame: true))
		}
		if method == "POST", lower.contains("/select/"),
		   let agentStr = lower.components(separatedBy: "/select/").last,
		   let agentID = UUID(uuidString: agentStr) {
			sim.mutateFromProtocol { $0.localAgentID = agentID }
		} else if method == "POST", lower.contains("/lock/"),
				  let agentStr = lower.components(separatedBy: "/lock/").last,
				  let agentID = UUID(uuidString: agentStr) {
			sim.mutateFromProtocol {
				$0.localAgentID = agentID
				$0.localAgentLocked = true
			}
		} else if method == "POST", lower.hasSuffix("/quit") {
			sim.mutateFromProtocol { $0.endMatchToParty() }
			return (200, [:])
		}
		let updated = LiveDebugSimulator.currentSnapshot()
		return (200, LiveDebugPayloads.pregameInfoJSON(snapshot: updated))
	}

	private func routeCoreGame(lower: String) -> (Int, Any?) {
		let snap = LiveDebugSimulator.currentSnapshot()
		guard snap.phase == .liveGame else {
			return (404, Self.resourceNotFoundBody)
		}
		if lower.hasPrefix("/core-game/v1/players/") {
			let pid = String(lower.dropFirst("/core-game/v1/players/".count))
			LiveDebugSimulator.shared.recordObservedLocalPlayerID(UUID(uuidString: pid))
			return (200, [
				"Subject": pid,
				"MatchID": snap.matchID.uuidString.lowercased(),
				"Version": 1
			])
		}
		if lower.hasSuffix("/loadouts") {
			return (200, LiveDebugPayloads.loadoutsJSON(snapshot: snap, isPregame: false))
		}
		return (200, LiveDebugPayloads.coreGameInfoJSON(snapshot: snap))
	}

	private static func readBodyData(from request: URLRequest) -> Data? {
		if let body = request.httpBody { return body }
		guard let stream = request.httpBodyStream else { return nil }
		stream.open()
		defer { stream.close() }
		var data = Data()
		let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: 4096)
		defer { buffer.deallocate() }
		while stream.hasBytesAvailable {
			let read = stream.read(buffer, maxLength: 4096)
			if read > 0 { data.append(buffer, count: read) } else { break }
		}
		return data
	}

	private static func extractUUID(after marker: String, in path: String) -> UUID? {
		guard let range = path.range(of: marker) else { return nil }
		let rest = path[range.upperBound...]
		let first = rest.split(separator: "/").first.map(String.init) ?? ""
		return UUID(uuidString: first)
	}
}
