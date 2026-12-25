import Foundation
import Combine
import ValorantAPI
import UserDefault
import HandyOperators
import WidgetKit

@MainActor
public final class AccountManager: ObservableObject {
	public let keychain: any Keychain
	@Published public var multifactorPrompt: MultifactorPrompt?
	
	@Published public var activeAccount: StoredAccount? = nil {
		didSet {
			if oldValue !== activeAccount {
				oldValue?.invalidate()
			}
			linkActiveAccount()
			storage.activeAccount = activeAccount?.id
			updateClientVersion()
			syncOwnAccountsToNameHistory()
		}
	}
	
	public var storedAccounts: [User.ID] {
		get { storage.storedAccounts }
		set {
			storage.storedAccounts = newValue
			syncOwnAccountsToNameHistory()
		}
	}
	
	public var clientVersion: String? {
		get { storage.clientVersion }
		set {
			guard storage.clientVersion != newValue else { return }
			storage.clientVersion = newValue
			updateClientVersion()
		}
	}
	
	public var shouldReauthAutomatically: Bool {
		get { storage.shouldReauthAutomatically }
		set {
			storage.shouldReauthAutomatically = newValue
			activeAccount?.setReauthBehavior(reauthBehavior)
		}
	}
	
	public var requiresAction: Bool {
		activeAccount?.session.hasExpired != false
	}
	
	// only set initially, for widget diagnostics
	public private(set) var accountLoadError: String?
	
	@Published private var storage: Storage
	
	public init() {
		self.keychain = .standard
		
		let storage = Storage()
		self.storage = storage // can't use @Published's value before self is initialized, so we'll go this way instead
		
		if !RuntimeEnvironment.isWidgetExtension {
			let keysToMirror = storage.storedAccounts.map(\.rawID.description)
			if !keysToMirror.isEmpty {
				Task.detached(priority: .utility) {
					OSKeychain.mirrorExistingEntriesIfNeeded(keys: keysToMirror)
				}
			}
		}
		
		if let accountID = storage.activeAccount {
			do {
				self.activeAccount = try loadAccount(for: accountID)
				linkActiveAccount()
			} catch {
				AppLogger.auth.error("could not load active account: \(error.localizedDescription, privacy: .private)")
				accountLoadError = error.localizedDescription
			}
		}
		syncOwnAccountsToNameHistory()
	}
	
#if DEBUG
	public static let mocked = AccountManager(mockAccounts: [.init()], activeAccount: .mocked)
	public static let mockEmpty = AccountManager(mockAccounts: [])
	
	@_disfavoredOverload
	public init(mockAccounts: [User.ID] = [], activeAccount: StoredAccount? = nil) {
		self.keychain = MockKeychain()
		self.storage = .init()
		self.activeAccount = activeAccount
		self.storedAccounts = mockAccounts
		if let activeAccount, !self.storedAccounts.contains(activeAccount.id) {
			self.storedAccounts.append(activeAccount.id)
		}
	}
#endif
	
	private struct ActiveSessionSummary: Equatable {
		let userID: User.ID
		let hasExpired: Bool
		let location: Location
	}
	
	private var accountChangeForwarding: AnyCancellable?
	private func linkActiveAccount() {
		guard let activeAccount else {
			accountChangeForwarding = nil
			return
		}
		let summaries: AnyPublisher<ActiveSessionSummary, Never> = activeAccount.$session
			.map { session in
				ActiveSessionSummary(
					userID: session.userID,
					hasExpired: session.hasExpired,
					location: session.location
				)
			}
			.removeDuplicates()
			.dropFirst()
			.eraseToAnyPublisher()
		accountChangeForwarding = summaries.sink { [weak self] _ in
			self?.objectWillChange.send()
		}
	}
	
	public static var onOwnAccountIDsChanged: (@MainActor (Set<User.ID>) -> Void)?
	public static var onOwnAccountsChanged: (@MainActor (Set<User.ID>, User.ID?) -> Void)?
	
	private func syncOwnAccountsToNameHistory() {
		var ids = Set(storedAccounts)
		let activeID = activeAccount?.id
		if let activeID {
			ids.insert(activeID)
		}
		Self.onOwnAccountIDsChanged?(ids)
		Self.onOwnAccountsChanged?(ids, activeID)
	}
	
	public func loadAccount(for id: User.ID) throws -> StoredAccount {
		try .init(loadingFor: id, using: context)
	}
	
	private static let sharedDecoder = JSONDecoder()
	
	private struct RegisteredClient {
		var client: ValorantClient
		var sessionSubscription: AnyCancellable?
	}
	private var clientRegistry: [User.ID: RegisteredClient] = [:]

	public var allKnownAccountIDs: [User.ID] {
		var seen: Set<User.ID> = []
		var result: [User.ID] = []
		if let activeID = activeAccount?.id, seen.insert(activeID).inserted {
			result.append(activeID)
		}
		for id in storedAccounts where seen.insert(id).inserted {
			result.append(id)
		}
		return result
	}
	
	public func client(for id: User.ID) -> ValorantClient? {
		if id == activeAccount?.id, let client = activeAccount?.client {
			return client
		}
		if var registered = clientRegistry[id] {
			if let clientVersion, registered.client.clientVersion != clientVersion {
				registered.client.clientVersion = clientVersion
				clientRegistry[id] = registered
			}
			return registered.client
		}
		guard let stored = try? keychain.loadData(forKey: id.rawID.description),
			  let session = try? Self.sharedDecoder.decode(APISession.self, from: stored) else {
			return nil
		}
		var client = ValorantClient(session: session, urlSessionOverride: StoredAccount.sharedURLSession)
		if let clientVersion {
			client.clientVersion = clientVersion
		}
		var subscription: AnyCancellable?
		if !RuntimeEnvironment.isWidgetExtension, keychain is OSKeychain {
			let accountKey = id.rawID.description
			subscription = client.onSessionUpdate { updatedSession in
				guard let data = try? StoredAccount.sharedEncoder.encode(updatedSession) else { return }
				try? OSKeychain.instance.store(data, forKey: accountKey)
			}
		}
		clientRegistry[id] = RegisteredClient(client: client, sessionSubscription: subscription)
		return client
	}
	
	public func makeReadOnlyClient(for id: User.ID) -> ValorantClient? {
		client(for: id)
	}
	
	public func makeSessionUpdatingClient(
		for id: User.ID,
		cancellables: inout [AnyCancellable]
	) -> ValorantClient? {
		client(for: id)
	}
	
	public func addAccount(using credentials: Credentials) async throws {
		let activeSession = activeAccount?.session
		let session = try await APISession(
			credentials: credentials,
			withCookiesFrom: activeSession?.credentials.username == credentials.username ? activeSession : nil,
			multifactorHandler: { @MainActor [weak self] info in
				guard let self else { throw MultifactorPromptError.cancelled }
				return try await self.handleMultifactor(info: info)
			}
		)
		if !storedAccounts.contains(session.userID) {
			storedAccounts.append(session.userID)
		}
		clientRegistry.removeValue(forKey: session.userID)
		activeAccount = try StoredAccount(session: session, context: context)
		SharedAppGroup.reloadAllWidgets()
	}
	
	public func addAccount(redirectURL: URL, cookies: [HTTPCookie]) async throws {
		let session = try await APISession(redirectURL: redirectURL, cookies: cookies)
		if !storedAccounts.contains(session.userID) {
			storedAccounts.append(session.userID)
		}
		clientRegistry.removeValue(forKey: session.userID)
		activeAccount = try StoredAccount(session: session, context: context)
		SharedAppGroup.reloadAllWidgets()
	}
	
	public func removeAccounts(at offsets: IndexSet) {
		let removedIDs = offsets.map { storedAccounts[$0] }
		let isDeletingActive = removedIDs.contains { $0 == activeAccount?.id }
		if isDeletingActive {
			activeAccount = nil
		}
		storedAccounts.remove(atOffsets: offsets)
		for id in removedIDs {
			clientRegistry.removeValue(forKey: id)
			try? keychain.deleteEntry(forKey: id.rawID.description)
		}
		SharedAppGroup.reloadAllWidgets()
	}
	
	public func toggleActive(_ id: User.ID) throws {
		if activeAccount?.id == id {
			activeAccount = nil
		} else {
			try setActive(id)
		}
	}
	
	public func setActive(_ id: User.ID) throws {
		guard activeAccount?.id != id else { return }
		clientRegistry.removeValue(forKey: id)
		activeAccount = try loadAccount(for: id)
		SharedAppGroup.reloadAllWidgets() // some widgets might be based on the active user
	}
	
	public func clear() {
		let allIDs = allKnownAccountIDs
		activeAccount = nil
		storedAccounts = []
		clientRegistry.removeAll()
		for id in allIDs {
			try? keychain.deleteEntry(forKey: id.rawID.description)
		}
		SharedAppGroup.reloadAllWidgets()
	}
	
	private var context: StoredAccount.Context {
		.init(keychain: keychain, reauthBehavior: reauthBehavior)
	}
	
	private var reauthBehavior: ValorantClient.ReauthBehavior {
		shouldReauthAutomatically ? .full({ @MainActor [weak self] info in
			guard let self else { throw MultifactorPromptError.cancelled }
			return try await self.handleMultifactor(info: info)
		}) : .noReauth
	}
	
	public func updateClientVersion() {
		guard let clientVersion else { return }
		activeAccount?.setClientVersion(clientVersion)
		for id in clientRegistry.keys {
			clientRegistry[id]?.client.clientVersion = clientVersion
		}
	}
	
	private struct Storage {
		@UserDefault("AccountManager.activeAccount", migratingTo: .shared)
		var activeAccount: User.ID?
		@UserDefault("AccountManager.storedAccounts", migratingTo: .shared)
		var storedAccounts: [User.ID] = []
		@UserDefault("AccountManager.clientVersion", migratingTo: .shared)
		var clientVersion: String?
		@UserDefault("AccountManager.shouldReauthAutomatically", migratingTo: .shared)
		var shouldReauthAutomatically = false
	}
	
	public func handleMultifactor(info: MultifactorInfo) async throws -> String {
		try Task.checkCancellation()
		if let existing = multifactorPrompt {
			existing.completion(.failure(MultifactorPromptError.cancelled))
			multifactorPrompt = nil
		}
		let promptID = UUID()
		defer {
			if multifactorPrompt?.id == promptID {
				multifactorPrompt = nil
			}
		}
		let code = try await withTaskCancellationHandler {
			try await withRobustThrowingContinuation { completion in
				let prompt = MultifactorPrompt(id: promptID, info: info, completion: completion)
				Task { @MainActor [weak self] in
					guard let self else {
						completion(.failure(MultifactorPromptError.cancelled))
						return
					}
					if Task.isCancelled {
						completion(.failure(CancellationError()))
						return
					}
					self.multifactorPrompt = prompt
				}
			}
		} onCancel: {
			Task { @MainActor [weak self] in
				guard let self, self.multifactorPrompt?.id == promptID else { return }
				let cancelled = self.multifactorPrompt
				self.multifactorPrompt = nil
				cancelled?.completion(.failure(CancellationError()))
			}
		}
		return code
	}
	
	public enum MultifactorPromptError: Error, LocalizedError {
		case cancelled
		
		public var errorDescription: String? {
			switch self {
			case .cancelled:
				return "Multifactor Prompt Cancelled." // never actually shown to users
			}
		}
	}
}

public struct MultifactorPrompt: Identifiable {
	public let id: UUID
	public let info: MultifactorInfo
	public let completion: (Result<String, Error>) -> Void
	
	public init(id: UUID = UUID(), info: MultifactorInfo, completion: @escaping (Result<String, Error>) -> Void) {
		self.id = id
		self.info = info
		self.completion = completion
	}
}

public final class StoredAccount: ObservableObject, Identifiable {
	public let context: Context
	
	@Published public private(set) var session: APISession {
		didSet { trySave() }
	}
	
	private static let sharedDecoder = JSONDecoder()
	fileprivate static let sharedEncoder = JSONEncoder()
	fileprivate static let sharedURLSession = URLSession(configuration: .ephemeral <- {
		$0.httpAdditionalHeaders = ["User-Agent": ""]
		$0.timeoutIntervalForRequest = 20
		$0.timeoutIntervalForResource = 60
	})

	public private(set) lazy var client = ValorantClient(
		session: session,
		urlSessionOverride: Self.sharedURLSession
	) <- {
		sessionUpdateListener = $0.onSessionUpdate { [weak self] session in
			guard let self else { return }
			AppLogger.auth.debug("storing updated session")
			self.session = session
		}
	}
	private var sessionUpdateListener: AnyCancellable?
	private var isActive = true
	
	public var id: User.ID { session.userID }
	public var location: Location { session.location }
	
	fileprivate init(session: APISession, context: Context) throws {
		self.context = context
		self.session = session
#if DEBUG
		if context.keychain is MockKeychain { return }
#endif
		try save()
		setReauthBehavior(context.reauthBehavior)
	}
	
	fileprivate init(loadingFor id: User.ID, using context: Context) throws {
		self.context = context
		let stored = try context.keychain.loadData(forKey: id.rawID.description)
		??? LoadingError.noStoredSession
		self.session = try Self.sharedDecoder.decode(APISession.self, from: stored)
		setReauthBehavior(context.reauthBehavior)
	}
	
	public func trySave() {
		do {
			try save()
			AppLogger.auth.debug("saved account for \(self.id, privacy: .private)")
		} catch {
			AppLogger.auth.error("error saving account for \(self.id, privacy: .private): \(error.localizedDescription, privacy: .private)")
		}
	}
	
	private func save() throws {
		// don't override from widgets to avoid overwriting new app data with old widgets data
		guard !RuntimeEnvironment.isWidgetExtension else { return }
		guard isActive else { throw SavingError.replaced }
		try context.keychain.store(
			try Self.sharedEncoder.encode(session),
			forKey: id.rawID.description
		)
	}
	
	/// invalidates an account object when it's no longer active, so it doesn't save old data to the keychain
	public func invalidate() {
		isActive = false
	}
	
	public func setClientVersion(_ version: String) {
		guard client.clientVersion != version else { return }
		client.clientVersion = version
	}
	
	public func setReauthBehavior(_ behavior: ValorantClient.ReauthBehavior) {
		Task {
			await client.setReauthBehavior(behavior)
		}
	}
	
	public enum LoadingError: Error, LocalizedError {
		case noStoredSession
		
		public var errorDescription: String? {
			switch self {
			case .noStoredSession:
				return String(localized: "Missing session for account!\nIf you have Pro, add an account using the same credentials to replace the account with a working version.", table: "Errors", comment: #"Should not happen anymore, but you never know ¯\_(ツ)_/¯"#)
			}
		}
	}
	
	public enum SavingError: Error {
		case replaced
	}
	
	#if DEBUG
	public static let mocked = try! StoredAccount( // safety:debug-mock
		session: .mocked,
		context: .init(keychain: MockKeychain(), reauthBehavior: .noReauth)
	)
	#endif
	
	public struct Context {
		public var keychain: any Keychain
		public var reauthBehavior: ValorantClient.ReauthBehavior
	}
}

extension ObjectID: @retroactive DefaultsValueConvertible where RawID: Codable {
	public typealias DefaultsRepresentation = Data // use codable
}
