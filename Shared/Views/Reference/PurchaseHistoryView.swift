import SwiftUI
import WebKit
import ValorantAPI

/// Riot moved purchase history to support.riotgames.com, which authenticates via XSSO and then calls the Skye API
/// with an `X-Riot-Support-Token`. That token only exists inside a browser session, so we run the official page in a
/// (normally hidden) web view, wait for the token, and call the same endpoint the page uses.
@MainActor
final class RiotSupportPurchaseLoader: NSObject, ObservableObject, WKNavigationDelegate, WKUIDelegate {
	enum State: Equatable {
		case idle
		case loading
		case needsSignIn
		case loaded
		case failed(String)
	}
	
	@Published var state: State = .idle
	@Published var history: PurchaseHistory?
	
	let webView: WKWebView
	private var pollTask: Task<Void, Never>?
	private var isFetching = false
	
	private static let historyEndpoint = "https://skye-production.sgp.riotgames.com/api/v1/sspd/valorant_purchase_history"
	
	override init() {
		let config = WKWebViewConfiguration()
		config.websiteDataStore = .default() // keeps the XSSO session so later loads are silent
		webView = WKWebView(frame: .init(x: 0, y: 0, width: 390, height: 700), configuration: config)
		webView.customUserAgent = RiotLoginWebViewModel.mobileSafariUserAgent
		super.init()
		webView.navigationDelegate = self
		webView.uiDelegate = self
	}
	
	private var supportPageURL: URL {
		let lang = (Locale.preferredLanguages.first ?? "en-US").lowercased()
		let supported = ["en-us", "fr-fr", "de-de", "es-es", "es-mx", "it-it", "pt-br", "pl-pl", "tr-tr", "ru-ru", "ja-jp", "ko-kr"]
		let code = supported.first { lang.hasPrefix($0) } ?? supported.first { lang.hasPrefix($0.prefix(2)) } ?? "en-us"
		return URL(string: "https://support.riotgames.com/\(code)/valorant/billing/checking-your-purchase-history")!
	}
	
	func start(cookies: [HTTPCookie]) async {
		guard !isFetching else { return }
		state = .loading
		let store = webView.configuration.websiteDataStore.httpCookieStore
		for cookie in cookies where cookie.domain.contains("riotgames.com") {
			await store.setCookie(cookie)
		}
		webView.load(URLRequest(url: supportPageURL))
		startPolling()
	}
	
	func reloadPage() {
		webView.load(URLRequest(url: supportPageURL))
		startPolling()
	}
	
	func stop() {
		pollTask?.cancel()
		pollTask = nil
	}
	
	private func startPolling() {
		pollTask?.cancel()
		pollTask = Task { [weak self] in
			let start = Date()
			while !Task.isCancelled {
				try? await Task.sleep(nanoseconds: 800_000_000)
				guard let self, !Task.isCancelled else { return }
				if let token = await self.supportToken() {
					await self.fetchHistory(token: token)
					return
				}
				// no silent session after a few seconds: let the user sign in on Riot's page
				if self.state == .loading, Date().timeIntervalSince(start) > 7 {
					self.state = .needsSignIn
				}
			}
		}
	}
	
	private func supportToken() async -> String? {
		let js = "(() => { const t = sessionStorage.getItem('__support-token'); if (!t) return null; try { const p = JSON.parse(t); return typeof p === 'string' ? p : t } catch (e) { return t } })()"
		guard let token = try? await webView.evaluateJavaScript(js) as? String, !token.isEmpty else { return nil }
		return token
	}
	
	private func fetchHistory(token: String) async {
		isFetching = true
		defer { isFetching = false }
		state = .loading
		let js = """
		const r = await fetch(url, { method: 'GET', credentials: 'omit', headers: { 'X-Riot-Support-Token': token } });
		const body = await r.text();
		return JSON.stringify({ status: r.status, body: body });
		"""
		do {
			let raw = try await webView.callAsyncJavaScript(js, arguments: ["url": Self.historyEndpoint, "token": token], contentWorld: .page)
			guard
				let wrapper = (raw as? String)?.data(using: .utf8),
				let json = try JSONSerialization.jsonObject(with: wrapper) as? [String: Any],
				let status = json["status"] as? Int,
				let body = json["body"] as? String
			else { throw URLError(.cannotParseResponse) }
			guard (200..<300).contains(status) else {
				state = .failed("Riot Support returned HTTP \(status).\n\(body.prefix(200))")
				return
			}
			history = try PurchaseHistory.decode(from: Data(body.utf8))
			state = .loaded
		} catch {
			state = .failed(error.localizedDescription)
		}
	}
	
	nonisolated func webView(
		_ webView: WKWebView,
		createWebViewWith configuration: WKWebViewConfiguration,
		for navigationAction: WKNavigationAction,
		windowFeatures: WKWindowFeatures
	) -> WKWebView? {
		MainActor.assumeIsolated {
			if navigationAction.targetFrame == nil {
				webView.load(navigationAction.request)
			}
			return nil
		}
	}
}

private struct RiotSupportWebView: UIViewRepresentable {
	@ObservedObject var loader: RiotSupportPurchaseLoader
	
	func makeUIView(context: Context) -> WKWebView { loader.webView }
	func updateUIView(_ uiView: WKWebView, context: Context) {}
}

struct PurchaseHistoryView: View {
	enum Tab: String, CaseIterable, Identifiable {
		case payments = "Payments"
		case transactions = "Wallet Deltas"
		
		var id: String { rawValue }
	}
	
	@EnvironmentObject private var accountManager: AccountManager
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var tab: Tab = .payments
	@State private var search = ""
	@State private var debouncedSearch = ""
	@StateObject private var loader = RiotSupportPurchaseLoader()
	
	private var history: PurchaseHistory? { loader.history }
	private var isLoading: Bool { loader.state == .loading || loader.state == .idle }
	private var errorMessage: String? {
		if case .failed(let message) = loader.state { return message }
		return nil
	}
	
	private var isShowingSignIn: Binding<Bool> {
		Binding(
			get: { loader.state == .needsSignIn },
			set: { if !$0 && loader.state == .needsSignIn { loader.state = .failed("Sign in to Riot Support to view your purchase history.") } }
		)
	}
	
	var body: some View {
		let query = debouncedSearch.trimmingCharacters(in: .whitespacesAndNewlines)
		
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 18) {
				ReconSegmentedBar(
					options: Tab.allCases,
					selection: $tab,
					label: \.rawValue
				)
				
				if isLoading && history == nil {
					VStack(spacing: 10) {
						ProgressView()
						Text("Loading from Riot Support...")
							.font(.subheadline)
							.foregroundStyle(.secondary)
					}
					.frame(maxWidth: .infinity)
					.padding(.vertical, 32)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				} else if let errorMessage {
					VStack(alignment: .leading, spacing: 10) {
						HStack(spacing: 8) {
							Image(systemName: "exclamationmark.triangle.fill")
								.foregroundStyle(Color.valorantRed)
							Text("Could Not Load Purchase History")
								.font(.headline)
						}
						
						Text(errorMessage)
							.font(.subheadline)
							.foregroundStyle(.secondary)
						
						Button {
							Task { await loadHistory() }
						} label: {
							Text("Retry")
								.font(.subheadline.weight(.semibold))
								.foregroundStyle(.white)
								.padding(.horizontal, 16)
								.padding(.vertical, 8)
								.background(Color.accentColor, in: Capsule())
						}
						.buttonStyle(.reconCardPress)
					}
					.frame(maxWidth: .infinity, alignment: .leading)
					.padding(16)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: .valorantRed)
				} else if let history {
					if tab == .payments {
						paymentsSections(history.account.billing.paymentHistory, query: query)
					} else {
						walletSections(history.ares.walletTransactions, query: query)
					}
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.searchable(text: $search, prompt: Text("Filter history"))
		.task(id: search) {
			if search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
				debouncedSearch = ""
				return
			}
			try? await Task.sleep(nanoseconds: 120_000_000)
			guard !Task.isCancelled else { return }
			debouncedSearch = search
		}
		.navigationTitle("Purchase History")
		.navigationBarTitleDisplayMode(.inline)
		.background {
			if loader.state == .loading || loader.state == .idle {
				// the web view must be in the hierarchy to run; keep it invisible while it works silently
				RiotSupportWebView(loader: loader)
					.frame(width: 1, height: 1)
					.opacity(0.01)
					.allowsHitTesting(false)
			}
		}
		.sheet(isPresented: isShowingSignIn) {
			NavigationStack {
				VStack(spacing: 0) {
					Text("Riot Support needs you to sign in once. Tap **Sign In** on the page below; you'll stay signed in afterwards.")
						.font(.footnote)
						.foregroundStyle(.secondary)
						.padding(12)
					RiotSupportWebView(loader: loader)
				}
				.navigationTitle("Riot Support")
				.navigationBarTitleDisplayMode(.inline)
				.toolbar {
					ToolbarItem(placement: .cancellationAction) {
						Button("Cancel") { isShowingSignIn.wrappedValue = false }
					}
					ToolbarItem(placement: .primaryAction) {
						Button { loader.reloadPage() } label: { Image(systemName: "arrow.clockwise") }
					}
				}
			}
		}
		.refreshable {
			await loadHistory()
		}
		.task {
			if history == nil {
				await loadHistory()
			}
		}
		.onDisappear { loader.stop() }
	}
	
	@ViewBuilder
	private func paymentsSections(_ entries: [PurchaseHistory.PaymentHistoryEntry], query: String) -> some View {
		let filtered = entries
			.sorted { $0.dateCreated > $1.dateCreated }
			.filter {
				query.isEmpty
					|| $0.currency.localizedCaseInsensitiveContains(query)
					|| $0.paymentMethodID.localizedCaseInsensitiveContains(query)
					|| $0.storefrontAccountCode.localizedCaseInsensitiveContains(query)
					|| "\($0.amount)".localizedCaseInsensitiveContains(query)
			}
		
		let groupedByCurrency = Dictionary(grouping: filtered, by: \.currency)
		if !groupedByCurrency.isEmpty {
			VStack(alignment: .leading, spacing: 8) {
				ReconSectionHeader("Total Spent", systemImage: "creditcard.fill", tint: .valorantPositive)
				
				VStack(spacing: 0) {
					ForEach(Array(groupedByCurrency.keys.sorted().enumerated()), id: \.element) { index, currency in
						if index > 0 {
							SettingsRowDivider(leadingInset: 16)
						}
						let sum = groupedByCurrency[currency, default: []].reduce(Decimal(0)) { $0 + $1.amount }
						HStack {
							Text(currency)
								.font(.headline.weight(.bold))
							Spacer()
							Text(sum.formatted(.currency(code: currency)))
								.font(.system(.title3, design: .rounded).weight(.heavy))
								.monospacedDigit()
								.foregroundStyle(Color.valorantPositive)
						}
						.padding(14)
					}
				}
				.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme, accentTint: .valorantPositive)
			}
		}
		
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("Real-Money Payments", systemImage: "banknote.fill") {
				Text("\(filtered.count)")
					.font(.caption.weight(.bold).monospacedDigit())
					.foregroundStyle(.secondary)
			}
			
			if filtered.isEmpty {
				Text(query.isEmpty ? "No recorded real-money payments." : "No matching payments found.")
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity, alignment: .leading)
					.padding(16)
					.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
			} else {
				LazyVStack(spacing: 0) {
					ForEach(Array(filtered.enumerated()), id: \.element.id) { index, entry in
						if index > 0 {
							SettingsRowDivider(leadingInset: 58)
						}
						HStack(spacing: 12) {
							Image(systemName: "creditcard.fill")
								.font(.system(size: 13, weight: .bold))
								.foregroundStyle(Color.accentColor)
								.frame(width: 30, height: 30)
								.background(Color.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
							
							VStack(alignment: .leading, spacing: 3) {
								Text(entry.paymentMethodID.isEmpty ? entry.storefrontAccountCode : entry.paymentMethodID)
									.font(.body.weight(.medium))
								Text(entry.dateCreated.formatted(date: .abbreviated, time: .shortened))
									.font(.caption.monospacedDigit())
									.foregroundStyle(.secondary)
							}
							Spacer()
							Text(entry.amount.formatted(.currency(code: entry.currency)))
								.font(.subheadline.bold().monospacedDigit())
								.padding(.horizontal, 10)
								.padding(.vertical, 5)
								.background(Color.tertiaryGroupedBackground, in: Capsule())
						}
						.padding(.horizontal, 14)
						.padding(.vertical, 12)
					}
				}
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
		}
	}
	
	@ViewBuilder
	private func walletSections(_ transactions: [PurchaseHistory.WalletTransaction], query: String) -> some View {
		let filtered = transactions
			.sorted { $0.createdTime > $1.createdTime }
			.filter { tx in
				guard !query.isEmpty else { return true }
				let formattedDate = tx.createdTime.formatted(date: .abbreviated, time: .shortened)
				if formattedDate.localizedCaseInsensitiveContains(query) {
					return true
				}
				return tx.deltas.contains { delta in
					if let currency = assets?.currencies[delta.type],
					   currency.displayNamePlural.localizedCaseInsensitiveContains(query)
						|| currency.displayNameSingular.localizedCaseInsensitiveContains(query) {
						return true
					}
					if delta.type.description.localizedCaseInsensitiveContains(query) {
						return true
					}
					if let amt = delta.amount, "\(amt)".localizedCaseInsensitiveContains(query) {
						return true
					}
					return false
				}
			}
		
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("Wallet Transactions", systemImage: "arrow.left.arrow.right") {
				Text("\(filtered.count)")
					.font(.caption.weight(.bold).monospacedDigit())
					.foregroundStyle(.secondary)
			}
			
			if filtered.isEmpty {
				Text(query.isEmpty ? "No wallet delta entries recorded." : "No matching wallet transactions found.")
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity, alignment: .leading)
					.padding(16)
					.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
			} else {
				LazyVStack(spacing: 0) {
					ForEach(Array(filtered.enumerated()), id: \.element.id) { index, tx in
						if index > 0 {
							SettingsRowDivider(leadingInset: 14)
						}
						HStack(alignment: .center) {
							Text(tx.createdTime.formatted(date: .abbreviated, time: .shortened))
								.font(.caption.monospacedDigit())
								.foregroundStyle(.secondary)
							Spacer()
							VStack(alignment: .trailing, spacing: 4) {
								ForEach(Array(tx.deltas.enumerated()), id: \.offset) { _, delta in
									let amtColor: Color = (delta.amount ?? 0) > 0 ? .valorantPositive : .valorantRed
									HStack(spacing: 6) {
										if let amt = delta.amount {
											Text(amt > 0 ? "+\(amt)" : "\(amt)")
												.font(.subheadline.bold().monospacedDigit())
												.foregroundStyle(amtColor)
										}
										(assets?.currencies[delta.type]?.displayIcon).view(bucket: .icon)
											.frame(width: 16, height: 16)
									}
									.padding(.horizontal, 8)
									.padding(.vertical, 3)
									.background(amtColor.opacity(0.12), in: Capsule())
								}
							}
						}
						.padding(.horizontal, 14)
						.padding(.vertical, 11)
					}
				}
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
		}
	}
	
	private func loadHistory() async {
		guard let client = accountManager.activeAccount?.client else {
			loader.state = .failed("Sign in to load purchase history.")
			return
		}
		await loader.start(cookies: await client.getSessionCookies())
	}
}
