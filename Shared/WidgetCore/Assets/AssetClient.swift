import Foundation
import Protoquest
import HandyOperators

public struct AssetClient {
	public let baseURL = URL(string: "https://valorant-api.com")!
	
	public var language: String
	public let networkLayer: Protolayer
	
	public static let sharedSession = URLSession(configuration: .ephemeral <- {
		$0.timeoutIntervalForRequest = Double(15)
		$0.timeoutIntervalForResource = Double(45)
	})
	
	private let shouldTrace = true
	
	public init(language: String, networkLayer: Protolayer = .urlSession(Self.sharedSession)) {
		self.language = language
		self.networkLayer = networkLayer
	}
	
	public func send<R: Request>(_ request: R) async throws -> R.Response {
		let urlRequest = try URLRequest(url: request.url(relativeTo: baseURL))
		<- request.configure(_:)
		<- configureLanguage(of:)
		
		if shouldTrace {
			AppLogger.network.debug("\(String(describing: request), privacy: .public) sending request to \(urlRequest.url?.absoluteString ?? "<nil>", privacy: .private)")
		}
		
		let response = try await networkLayer.send(urlRequest)
		
		if shouldTrace {
			AppLogger.network.debug("\(String(describing: request), privacy: .public) received response")
		}
		
		return try request.decodeResponse(from: response)
	}
	
	private func configureLanguage(of request: inout URLRequest) {
		var components = URLComponents(url: request.url!, resolvingAgainstBaseURL: false)!
		components.queryItems = (components.queryItems ?? [])
		+ [.init(name: "language", value: language)]
		request.url = components.url!
	}
}

private struct AssetResponse<Body>: Decodable where Body: Decodable {
	var status: Int
	var data: Body
}

public protocol AssetDataRequest: GetJSONRequest {}

public extension AssetDataRequest {
	func decodeResponse(from raw: Protoresponse) throws -> Response {
		let decoder = JSONDecoder() <- {
			$0.dateDecodingStrategy = .iso8601
		}
		return try raw
			.decodeJSON(as: AssetResponse<Response>.self, using: decoder)
			.data
	}
}
