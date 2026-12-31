import ReconBoltWidgetCore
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
				state = .failed(String(localized: "Riot Support returned HTTP \(status).\n\(String(body.prefix(200)))"))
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

private struct PreparedPayment: Identifiable, Equatable {
	let id: String
	let title: String
	let dateText: String
	let currency: String
	let paymentMethodID: String
	let amount: Decimal
	let amountText: String
	let searchIndex: String
}

private struct CurrencyTotal: Identifiable, Equatable {
	var id: String { currency }
	let currency: String
	let totalText: String
}

private struct PreparedWalletDelta: Identifiable, Equatable {
	let id: Int
	let currencyID: Currency.ID
	let amountText: String?
	let isPositive: Bool
}

private struct PreparedWalletTransaction: Identifiable, Equatable {
	let id: String
	let dateText: String
	let deltas: [PreparedWalletDelta]
	let searchIndex: String
}

private enum GroupedRowPosition {
	case single
	case first
	case middle
	case last
	
	static func forIndex(_ index: Int, count: Int) -> GroupedRowPosition {
		if count <= 1 { return .single }
		if index == 0 { return .first }
		if index == count - 1 { return .last }
		return .middle
	}
	
	var roundedCorners: UIRectCorner {
		switch self {
		case .single: return .allCorners
		case .first: return [.topLeft, .topRight]
		case .middle: return []
		case .last: return [.bottomLeft, .bottomRight]
		}
	}
	
	var showsDivider: Bool {
		self == .middle || self == .last
	}
}

private struct GroupedRowBackgroundShape: Shape {
	let corners: UIRectCorner
	let radius: CGFloat
	
	func path(in rect: CGRect) -> Path {
		guard !corners.isEmpty else { return Path(rect) }
		let path = UIBezierPath(
			roundedRect: rect,
			byRoundingCorners: corners,
			cornerRadii: CGSize(width: radius, height: radius)
		)
		return Path(path.cgPath)
	}
}

struct PurchaseHistoryView: View {
	enum Tab: String, CaseIterable, Identifiable {
		case payments = "Payments"
		case transactions = "Wallet Deltas"
		
		var id: String { rawValue }
		
		var localizedTitle: String {
			switch self {
			case .payments: return String(localized: "Payments")
			case .transactions: return String(localized: "Wallet Deltas")
			}
		}
	}
	
	@EnvironmentObject private var accountManager: AccountManager
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var tab: Tab = .payments
	@State private var search = ""
	@State private var debouncedSearch = ""
	@StateObject private var loader = RiotSupportPurchaseLoader()
	
	@State private var allPayments: [PreparedPayment] = []
	@State private var filteredPayments: [PreparedPayment] = []
	@State private var currencyTotals: [CurrencyTotal] = []
	@State private var showsRiotAccessCurrencyNote = false
	@State private var allWalletTransactions: [PreparedWalletTransaction] = []
	@State private var filteredWalletTransactions: [PreparedWalletTransaction] = []
	
	private var history: PurchaseHistory? { loader.history }
	private var isLoading: Bool { loader.state == .loading || loader.state == .idle }
	private var errorMessage: String? {
		if case .failed(let message) = loader.state { return message }
		return nil
	}
	
	private var isShowingSignIn: Binding<Bool> {
		Binding(
			get: { loader.state == .needsSignIn },
			set: {
				if !$0 && loader.state == .needsSignIn {
					loader.state = .failed(String(localized: "Sign in to Riot Support to view your purchase history."))
				}
			}
		)
	}
	
	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 0) {
				ReconSegmentedBar(
					options: Tab.allCases,
					selection: $tab,
					label: \.localizedTitle
				)
				.padding(.bottom, 18)
				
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
								.background(.tint, in: Capsule())
						}
						.buttonStyle(.reconCardPress)
					}
					.frame(maxWidth: .infinity, alignment: .leading)
					.padding(16)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: .valorantRed)
				} else if history != nil {
					if tab == .payments {
						paymentsSections
					} else {
						walletSections
					}
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.searchable(text: $search, prompt: Text("Filter history"))
		.task(id: search) {
			let trimmed = search.trimmingCharacters(in: .whitespacesAndNewlines)
			if trimmed.isEmpty {
				debouncedSearch = ""
				applyFilter(query: "")
				return
			}
			try? await Task.sleep(nanoseconds: 120_000_000)
			guard !Task.isCancelled else { return }
			debouncedSearch = trimmed
			applyFilter(query: trimmed)
		}
		.onChange(of: loader.state) { newState in
			if newState == .loaded {
				rebuildPreparedData()
			}
		}
		.navigationTitle("Purchase History")
		.navigationBarTitleDisplayMode(.inline)
		.background {
			if loader.state == .loading || loader.state == .idle {
				// the web view must be in the hierarchy to run; keep it invisible while it works silently
				RiotSupportWebView(loader: loader)
					.frame(width: 1, height: 1)
					.opacity(Double(0.01))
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
			} else if allPayments.isEmpty && allWalletTransactions.isEmpty {
				rebuildPreparedData()
			}
		}
		.onDisappear { loader.stop() }
	}
	
	private func rebuildPreparedData() {
		guard let history else {
			allPayments = []
			filteredPayments = []
			currencyTotals = []
			showsRiotAccessCurrencyNote = false
			allWalletTransactions = []
			filteredWalletTransactions = []
			return
		}
		
		let sortedPayments = history.account.billing.paymentHistory.sorted { $0.dateCreated > $1.dateCreated }
		allPayments = sortedPayments.map { entry in
			let title = entry.paymentMethodID.isEmpty ? entry.storefrontAccountCode : entry.paymentMethodID
			let dateText = entry.dateCreated.formatted(date: .abbreviated, time: .shortened)
			let amountText = entry.amount.formatted(.currency(code: entry.currency))
			let searchIndex = [
				entry.currency,
				entry.paymentMethodID,
				entry.storefrontAccountCode,
				"\(entry.amount)",
				dateText,
			]
			.joined(separator: " ")
			.lowercased()
			
			return PreparedPayment(
				id: entry.id,
				title: title,
				dateText: dateText,
				currency: entry.currency,
				paymentMethodID: entry.paymentMethodID,
				amount: entry.amount,
				amountText: amountText,
				searchIndex: searchIndex
			)
		}
		
		let hasNonUSD = allPayments.contains { !$0.currency.isEmpty && $0.currency.uppercased() != "USD" }
		let hasRiotAccessUSD = allPayments.contains {
			$0.currency.uppercased() == "USD" && $0.paymentMethodID.lowercased() == "riotaccess"
		}
		showsRiotAccessCurrencyNote = hasNonUSD && hasRiotAccessUSD
		
		let currentAssets = assets
		let sortedTransactions = history.ares.walletTransactions.sorted { $0.createdTime > $1.createdTime }
		allWalletTransactions = sortedTransactions.map { tx in
			let dateText = tx.createdTime.formatted(date: .abbreviated, time: .shortened)
			var searchParts: [String] = [dateText]
			let deltas: [PreparedWalletDelta] = tx.deltas.enumerated().map { idx, delta in
				if let currency = currentAssets?.currencies[delta.type] {
					searchParts.append(currency.displayNamePlural)
					searchParts.append(currency.displayNameSingular)
				}
				searchParts.append(delta.type.description)
				let amountText: String?
				if let amt = delta.amount {
					amountText = amt > 0 ? "+\(amt)" : "\(amt)"
					searchParts.append("\(amt)")
				} else {
					amountText = nil
				}
				return PreparedWalletDelta(
					id: idx,
					currencyID: delta.type,
					amountText: amountText,
					isPositive: (delta.amount ?? 0) > 0
				)
			}
			return PreparedWalletTransaction(
				id: tx.id,
				dateText: dateText,
				deltas: deltas,
				searchIndex: searchParts.joined(separator: " ").lowercased()
			)
		}
		
		applyFilter(query: debouncedSearch)
	}
	
	private func applyFilter(query: String) {
		let lowercased = query.lowercased()
		if lowercased.isEmpty {
			filteredPayments = allPayments
			filteredWalletTransactions = allWalletTransactions
		} else {
			filteredPayments = allPayments.filter { $0.searchIndex.contains(lowercased) }
			filteredWalletTransactions = allWalletTransactions.filter { $0.searchIndex.contains(lowercased) }
		}
		
		var sumsByCurrency: [String: Decimal] = [:]
		for payment in filteredPayments where payment.amount != Decimal(0) {
			sumsByCurrency[payment.currency, default: Decimal(0)] += payment.amount
		}
		currencyTotals = sumsByCurrency.keys.sorted().map { currency in
			let sum = sumsByCurrency[currency, default: Decimal(0)]
			return CurrencyTotal(
				currency: currency,
				totalText: sum.formatted(.currency(code: currency))
			)
		}
	}
	
	@ViewBuilder
	private var paymentsSections: some View {
		if !currencyTotals.isEmpty {
			ReconSectionHeader("Total Spent", systemImage: "creditcard.fill", tint: .valorantPositive)
				.padding(.bottom, 8)
			
			VStack(spacing: 0) {
				ForEach(currencyTotals.indices, id: \.self) { index in
					let total = currencyTotals[index]
					if index > 0 {
						SettingsRowDivider(leadingInset: 16)
					}
					HStack {
						Text(total.currency)
							.font(.headline.weight(.bold))
						Spacer()
						Text(total.totalText)
							.font(.system(.title3, design: .rounded).weight(.heavy))
							.monospacedDigit()
							.foregroundStyle(Color.valorantPositive)
					}
					.padding(14)
				}
			}
			.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme, accentTint: .valorantPositive)
			.padding(.bottom, showsRiotAccessCurrencyNote ? 8 : 18)
			
			if showsRiotAccessCurrencyNote {
				HStack(alignment: .top, spacing: 8) {
					Image(systemName: "info.circle")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.secondary)
						.padding(.top, 1)
					Text("Riot's billing API records some prepaid codes (riotaccess) in USD regardless of your region. Amounts and totals are shown exactly as reported by Riot.")
						.font(.caption)
						.foregroundStyle(.secondary)
						.fixedSize(horizontal: false, vertical: true)
				}
				.padding(.horizontal, 4)
				.padding(.bottom, 16)
			}
		}
		
		ReconSectionHeader("Real-Money Payments", systemImage: "banknote.fill") {
			Text("\(filteredPayments.count)")
				.font(.caption.weight(.bold).monospacedDigit())
				.foregroundStyle(.secondary)
		}
		.padding(.bottom, 8)
		
		if filteredPayments.isEmpty {
			Text(debouncedSearch.isEmpty ? LocalizedStringKey("No recorded real-money payments.") : LocalizedStringKey("No matching payments found."))
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.frame(maxWidth: .infinity, alignment: .leading)
				.padding(16)
				.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		} else {
			ForEach(filteredPayments.indices, id: \.self) { index in
				let entry = filteredPayments[index]
				PaymentRowView(
					entry: entry,
					position: GroupedRowPosition.forIndex(index, count: filteredPayments.count)
				)
				.equatable()
			}
		}
	}
	
	@ViewBuilder
	private var walletSections: some View {
		ReconSectionHeader("Wallet Transactions", systemImage: "arrow.left.arrow.right") {
			Text("\(filteredWalletTransactions.count)")
				.font(.caption.weight(.bold).monospacedDigit())
				.foregroundStyle(.secondary)
		}
		.padding(.bottom, 8)
		
		if filteredWalletTransactions.isEmpty {
			Text(debouncedSearch.isEmpty ? LocalizedStringKey("No wallet delta entries recorded.") : LocalizedStringKey("No matching wallet transactions found."))
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.frame(maxWidth: .infinity, alignment: .leading)
				.padding(16)
				.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		} else {
			ForEach(filteredWalletTransactions.indices, id: \.self) { index in
				let tx = filteredWalletTransactions[index]
				WalletTransactionRowView(
					transaction: tx,
					position: GroupedRowPosition.forIndex(index, count: filteredWalletTransactions.count)
				)
				.equatable()
			}
		}
	}
	
	private func loadHistory() async {
		guard let client = accountManager.activeAccount?.client else {
			loader.state = .failed(String(localized: "Sign in to load purchase history."))
			return
		}
		await loader.start(cookies: await client.getSessionCookies())
	}
}

private struct PaymentRowView: View, Equatable {
	let entry: PreparedPayment
	let position: GroupedRowPosition
	
	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.entry == rhs.entry && lhs.position == rhs.position
	}
	
	var body: some View {
		VStack(spacing: 0) {
			if position.showsDivider {
				SettingsRowDivider(leadingInset: 58)
			}
			HStack(spacing: 12) {
				Image(systemName: "creditcard.fill")
					.font(.system(size: 13, weight: .bold))
					.foregroundStyle(.tint)
					.frame(width: 30, height: 30)
					.background { RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous).fill(.tint).opacity(Double(0.14)) }
				
				VStack(alignment: .leading, spacing: 3) {
					Text(entry.title)
						.font(.body.weight(.medium))
					Text(entry.dateText)
						.font(.caption.monospacedDigit())
						.foregroundStyle(.secondary)
				}
				Spacer()
				Text(entry.amountText)
					.font(.subheadline.bold().monospacedDigit())
					.padding(.horizontal, 10)
					.padding(.vertical, 5)
					.background(Color.tertiaryGroupedBackground, in: Capsule())
			}
			.padding(.horizontal, 14)
			.padding(.vertical, 12)
		}
		.background(
			Color.secondaryGroupedBackground,
			in: GroupedRowBackgroundShape(corners: position.roundedCorners, radius: AppRadius.largeCard)
		)
	}
}

private struct WalletTransactionRowView: View, Equatable {
	let transaction: PreparedWalletTransaction
	let position: GroupedRowPosition
	
	@Environment(\.assets) private var assets
	
	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.transaction == rhs.transaction && lhs.position == rhs.position
	}
	
	var body: some View {
		VStack(spacing: 0) {
			if position.showsDivider {
				SettingsRowDivider(leadingInset: 14)
			}
			HStack(alignment: .center) {
				Text(transaction.dateText)
					.font(.caption.monospacedDigit())
					.foregroundStyle(.secondary)
				Spacer()
				VStack(alignment: .trailing, spacing: 4) {
					ForEach(transaction.deltas) { delta in
						let amtColor: Color = delta.isPositive ? .valorantPositive : .valorantRed
						HStack(spacing: 6) {
							if let amountText = delta.amountText {
								Text(amountText)
									.font(.subheadline.bold().monospacedDigit())
									.foregroundStyle(amtColor)
							}
							(assets?.currencies[delta.currencyID]?.displayIcon).view(bucket: .icon)
								.frame(width: 16, height: 16)
						}
						.padding(.horizontal, 8)
						.padding(.vertical, 3)
						.background(amtColor.opacity(Double(0.12)), in: Capsule())
					}
				}
			}
			.padding(.horizontal, 14)
			.padding(.vertical, 11)
		}
		.background(
			Color.secondaryGroupedBackground,
			in: GroupedRowBackgroundShape(corners: position.roundedCorners, radius: AppRadius.largeCard)
		)
	}
}
