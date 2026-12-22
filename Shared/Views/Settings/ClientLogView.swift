import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI
import HandyOperators
import UniformTypeIdentifiers
import Protoquest

struct ClientLogView: View {
	var client: ValorantClient
	@State var log: ClientLog?
	@Environment(\.colorScheme) private var colorScheme
	
    var body: some View {
		UnwrappingView(
			value: log,
			placeholder: "Loading request log…"
		) { log in
			ScrollView {
				LazyVStack(alignment: .leading, spacing: 14) {
					SettingsCard {
						HStack(spacing: 12) {
							Image(systemName: "waveform.path.ecg")
								.font(.title3)
								.foregroundStyle(.tint)
							Text("These are the last \(log.exchanges.count) requests sent by the app, along with their responses.")
								.font(.subheadline)
								.foregroundStyle(.secondary)
								.frame(maxWidth: .infinity, alignment: .leading)
						}
						.padding(16)
					}
					
					ReconSectionHeader("Requests", systemImage: "network")
						.padding(.top, 4)
					
					ForEach(log.exchanges.reversed()) { exchange in
						NavigationLink {
							ExchangeView(exchange: exchange)
						} label: {
							HStack(spacing: 12) {
								VStack(alignment: .leading, spacing: 8) {
									HStack(spacing: 8) {
										Text(exchange.request.httpMethod ?? "GET")
											.font(.caption.weight(.bold))
											.foregroundStyle(.primary)
											.padding(.horizontal, 8)
											.padding(.vertical, 3)
											.background(Color.tertiaryGroupedBackground, in: Capsule())
										
										if let code = exchange.statusCode {
											Text("\(code)")
												.font(.caption.weight(.bold).monospacedDigit())
												.foregroundStyle(statusColor(for: code))
												.padding(.horizontal, 8)
												.padding(.vertical, 3)
												.background(statusColor(for: code).opacity(Double(0.14)), in: Capsule())
										} else {
											Text("ERROR", comment: "Request Log: shown in place of a status code (like 200 or 404) when sending failed.")
												.font(.caption.weight(.bold))
												.foregroundStyle(Color.valorantRed)
												.padding(.horizontal, 8)
												.padding(.vertical, 3)
												.background(Color.valorantRed.opacity(Double(0.14)), in: Capsule())
										}
										
										Spacer()
										
										Text(exchange.time, format: .dateTime)
											.font(.caption.monospacedDigit())
											.foregroundStyle(.secondary)
									}
									
									Text(exchange.request.url?.description ?? "")
										.font(.footnote.monospaced())
										.foregroundStyle(.secondary)
										.frame(maxWidth: .infinity, alignment: .leading)
										.lineLimit(3)
								}
								
								Image(systemName: "chevron.right")
									.font(.caption.weight(.semibold))
									.foregroundStyle(.tertiary)
							}
							.padding(14)
							.contentShape(Rectangle())
							.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
						}
						.buttonStyle(.reconCardPress)
					}
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 12)
			}
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
		.background(Color.groupedBackground.ignoresSafeArea())
		.task {
			guard !isInSwiftUIPreview else { return }
			log = await client.getLog()
		}
		.navigationTitle(Text("Request Log", comment: "Request Log: title"))
		.navigationBarTitleDisplayMode(.inline)
    }
	
	private func statusColor(for code: Int) -> Color {
		switch code {
		case 200..<300: return .valorantPositive
		case 400..<500: return .orange
		case 500...: return .valorantRed
		default: return .primary
		}
	}
	
	struct ExchangeView: View {
		var exchange: ClientLog.Exchange
		@Environment(\.openURL) private var openURL
		@Environment(\.colorScheme) private var colorScheme
		
		var body: some View {
			ScrollView {
				VStack(alignment: .leading, spacing: 20) {
					SettingsCard {
						HStack(spacing: 10) {
							Image(systemName: "clock")
								.foregroundStyle(.tint)
							Text(exchange.time, format: .dateTime)
								.font(.subheadline.monospacedDigit())
							Spacer()
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 14)
					}
					
					VStack(alignment: .leading, spacing: 8) {
						SettingsSectionHeader("Request")
						SettingsCard {
							LabeledRow(Text("Method", comment: "Request Log"), describing: exchange.request.httpMethod ?? "GET")
								.padding(.horizontal, 16)
								.padding(.vertical, 14)
							
							SettingsRowDivider(leadingInset: 16)
							
							LabeledRow(Text("URL", comment: "Request Log"), describing: exchange.request.url?.description ?? "")
								.padding(.horizontal, 16)
								.padding(.vertical, 14)
							
							SettingsRowDivider(leadingInset: 16)
							
							bodyDetailsView(for: exchange.request.httpBody)
						}
					}
					
					VStack(alignment: .leading, spacing: 8) {
						SettingsSectionHeader("Response")
						SettingsCard {
							switch exchange.result {
							case .success(let response):
								LabeledRow("Response Code", describing: response.httpMetadata?.statusCode ?? 0)
									.padding(.horizontal, 16)
									.padding(.vertical, 14)
								
								SettingsRowDivider(leadingInset: 16)
								
								bodyDetailsView(for: response.body)
							case .failure(let error):
								NavigationLink {
									ScrollView {
										Text(error.localizedDescription)
											.font(.body.monospaced())
											.frame(maxWidth: .infinity, alignment: .leading)
											.padding(16)
											.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
											.padding(16)
									}
									.background(Color.groupedBackground.ignoresSafeArea())
									.navigationTitle("Error Details")
									.navigationBarTitleDisplayMode(.inline)
								} label: {
									HStack(spacing: 8) {
										LabeledRow(Text("Error", comment: "Request Log"), describing: error.localizedDescription.prefix(1000))
											.lineLimit(1)
										Image(systemName: "chevron.right")
											.font(.caption.weight(.semibold))
											.foregroundStyle(.tertiary)
									}
									.padding(.horizontal, 16)
									.padding(.vertical, 14)
									.contentShape(Rectangle())
								}
								.buttonStyle(.reconCardPress)
							}
						}
					}
					
					VStack(alignment: .leading, spacing: 8) {
						SettingsSectionHeader("Actions")
						SettingsCard {
							Button {
								guard let encodedInfo = try? JSONEncoder().encode(ExchangeInfo(exchange)) else { return }
								UIPasteboard.general.setData(
									encodedInfo,
									forPasteboardType: UTType.json.identifier
								)
							} label: {
								HStack {
									SettingsIconLabel(icon: "doc.on.doc", title: "Copy to Clipboard")
									Spacer()
								}
								.padding(.horizontal, 16)
								.padding(.vertical, 14)
								.contentShape(Rectangle())
							}
							.buttonStyle(.reconCardPress)
							
							SettingsRowDivider(leadingInset: 54)
							
							Button {
								guard
									let encodedInfo = try? JSONEncoder().encode(ExchangeInfo(exchange)),
									let infoString = String(bytes: encodedInfo, encoding: .utf8),
									let url = mailtoLink(body: String(
										localized: "Feedback Email Body",
										defaultValue: """
										What went wrong? Tell me about the error you just encountered:

										YOUR BUG REPORT HERE

										\(infoString)
										""", comment: "Request Log: placeholder is replaced by error dump."
									))
								else { return }
								openURL(url)
							} label: {
								HStack {
									SettingsIconLabel(icon: "envelope", title: "Send to Developer")
									Spacer()
								}
								.padding(.horizontal, 16)
								.padding(.vertical, 14)
								.contentShape(Rectangle())
							}
							.buttonStyle(.reconCardPress)
						}
					}
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 12)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle(Text("Exchange", comment: "Request Log: title for an exchange"))
			.navigationBarTitleDisplayMode(.inline)
		}
		
		func mailtoLink(body: String) -> URL? {
			(URLComponents() <- {
				$0.scheme = "mailto"
				$0.queryItems = [
					.init(name: "to", value: "reconboltrevived@gmail.com"),
					.init(name: "subject", value: "Recon Bolt Exchange"),
					.init(name: "body", value: body),
				]
			})
			.url
		}
		
		func bodyDetailsView(for data: Data?) -> some View {
			let body = data ?? .init()
			return NavigationLink {
				BodyDetailView(data: body)
			} label: {
				HStack(spacing: 8) {
					LabeledRow(Text(String(
						localized: "Exchange Body", defaultValue: "Body",
						comment: "Request Log: entry for request body/contents"
					)), value: Text(Int64(body.count), format: .byteCount(style: .file)).monospacedDigit())
					
					if !body.isEmpty {
						Image(systemName: "chevron.right")
							.font(.caption.weight(.semibold))
							.foregroundStyle(.tertiary)
					}
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 14)
				.contentShape(Rectangle())
			}
			.buttonStyle(.reconCardPress)
			.disabled(body.isEmpty)
		}
	}
	
	private struct BodyDetailView: View {
		let data: Data
		@Environment(\.colorScheme) private var colorScheme
		
		var body: some View {
			let string = String(bytes: data, encoding: .utf8)
			ScrollView {
				Group {
					if let string {
						Text(string)
							.font(.footnote.monospaced())
							.textSelection(.enabled)
							.frame(maxWidth: .infinity, alignment: .leading)
					} else {
						Text("Binary Data", comment: "Request Log: shown for bodies that are not decodable to text")
							.foregroundStyle(.secondary)
					}
				}
				.padding(16)
				.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle(String(
				localized: "Exchange Body", defaultValue: "Body",
				comment: "Request Log: title for detailed view of request body/contents"
			))
			.toolbar {
				Button {
					if let string {
						UIPasteboard.general.string = string
					} else {
						UIPasteboard.general.setData(data, forPasteboardType: UTType.data.identifier)
					}
				} label: {
					Label(String(localized: "Copy Body", comment: "Request Log: button to copy the request's body/contents (accessibility label)"), systemImage: "doc.on.doc")
				}
			}
		}
	}
}

struct ExchangeInfo: Encodable {
	var time: Date
	var request: Request
	var result: Result
	
	init(_ exchange: ClientLog.Exchange) {
		time = exchange.time
		request = .init(exchange.request)
		result = .init(exchange.result)
	}
	
	struct Request: Encodable {
		var method: String
		var url: URL?
		var headers: [String: String]
		var body: Data
		
		init(_ raw: URLRequest) {
			method = raw.httpMethod ?? "GET"
			url = raw.url
			headers = raw.allHTTPHeaderFields ?? [:]
			body = raw.httpBody ?? .init()
		}
	}
	
	enum Result: Encodable {
		case response(Response)
		case error(ErrorInfo)
		
		init(_ raw: Protoresult) {
			switch raw {
			case .success(let response):
				self = .response(.init(response))
			case .failure(let error):
				self = .error(.init(error))
			}
		}
	}
	
	struct Response: Encodable {
		var statusCode: Int
		var headers: [String: String]
		var body: Data
		
		init(_ raw: Protoresponse) {
			statusCode = raw.httpMetadata?.statusCode ?? 0
			let rawHeaders = raw.httpMetadata?.allHeaderFields ?? [:]
			headers = .init(uniqueKeysWithValues: rawHeaders.map {
				(String(describing: $0), String(describing: $1))
			})
			body = raw.body
		}
	}
	
	struct ErrorInfo: Encodable {
		var description: String
		var dumped: String
		
		init(_ error: any Error) {
			description = error.localizedDescription
			dumped = "" <- { dump(error, to: &$0) }
		}
	}
}

#if DEBUG
struct ClientLogView_Previews: PreviewProvider {
    static var previews: some View {
		let url = URL(string: "https://example.com/api/v1/test/stuff")!
		let log = ClientLog() <- {
			$0.logExchange(
				request: .init(url: url) <- {
					$0.httpMethod = "GET"
				},
				result: .success(.init(
					body: Data(),
					metadata: HTTPURLResponse(
						url: url,
						statusCode: 200,
						httpVersion: nil,
						headerFields: nil
					)!
				))
			)
			$0.logExchange(
				request: .init(url: url) <- {
					$0.httpMethod = "POST"
					$0.httpBody = try? JSONEncoder().encode(APISession.mocked)
				},
				result: .success(.init(
					body: Data(),
					metadata: HTTPURLResponse(
						url: url,
						statusCode: 404,
						httpVersion: nil,
						headerFields: nil
					)!
				))
			)
			$0.logExchange(
				request: .init(url: url) <- {
					$0.httpMethod = "GET"
				},
				result: .init {
					let response = Protoresponse(
						body: Data(),
						metadata: HTTPURLResponse(
							url: url,
							statusCode: 200,
							httpVersion: nil,
							headerFields: nil
						)!
					)
					_ = try response.decodeJSON(as: User.self)
					throw CancellationError()
				}
			)
		}
		
		NavigationStack {
			ClientLogView(client: .mocked, log: log)
		}
		
		NavigationStack {
			ClientLogView.ExchangeView(exchange: log.exchanges[1])
		}
		.previewDisplayName("Exchange View")
    }
}
#endif
