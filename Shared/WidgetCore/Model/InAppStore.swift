import StoreKit
import HandyOperators
import UserDefault
import WidgetKit

@MainActor
public final class InAppStore: ObservableObject {
	@UserDefault("ownedProducts", migratingTo: .shared)
	private var storedProducts: Set<Product.ID> = [] {
		didSet {
			if !RuntimeEnvironment.isWidgetExtension, ownedProducts != oldValue {
				SharedAppGroup.reloadAllWidgets()
			}
		}
	}
	
	@Published
	public private(set) var proVersion = ResolvableProduct(id: "ReconBolt.Pro")
	@Published
	public var isPurchasePending = false
	
	public var ownsProVersion: Bool { true }
	
	private var updateListenerTask: Task<Void, Never>? = nil
	
	@Published
	private var ownedProducts: Set<Product.ID> {
		didSet { storedProducts = ownedProducts }
	}
	
	public init(isReadOnly: Bool = false) {
		ownedProducts = _storedProducts.wrappedValue
		
		if !isReadOnly && !ownsProVersion {
			updateListenerTask = listenForTransactions()
			
			Task {
				var owned: Set<Product.ID> = []
				for await existing in Transaction.currentEntitlements {
					guard let transaction = try? existing.payloadValue else { continue }
					AppLogger.iap.info("found existing transaction for \(transaction.productID, privacy: .public)")
					update(&owned, from: transaction)
				}
				if ownedProducts != owned {
					ownedProducts = owned
				}
			}
			
			Task { await fetchProducts() }
		}
	}
	
	deinit {
		updateListenerTask?.cancel()
	}
	
	public func fetchProducts() async {
		do {
			let products = try await Product.products(for: [proVersion.id])
			try proVersion.resolve(from: products)
		} catch {
			AppLogger.iap.error("error fetching products: \(String(describing: error), privacy: .private)")
		}
	}
	
	public func owns(_ product: ResolvableProduct) -> Bool {
		product.id == proVersion.id || ownedProducts.contains(product.id)
	}
	
	public func purchase(_ product: Product) async throws {
		switch try await product.purchase() {
		case .success(let result):
			let transaction = try result.payloadValue
			update(from: transaction)
			await transaction.finish()
		case .pending:
			isPurchasePending = true
		case .userCancelled:
			break
		@unknown default:
			break
		}
	}
	
	public func restorePurchase(for product: ResolvableProduct) async throws {
		let latest = try await Transaction.latest(for: product.id)
		??? PurchaseRestorationError.noTransaction
		
		let transaction: Transaction
		do {
			transaction = try latest.payloadValue
		} catch {
			throw PurchaseRestorationError.errorVerifying(error)
		}
		
		if let reason = transaction.revocationReason {
			throw PurchaseRestorationError.transactionRevoked(reason)
		}
		
		update(from: transaction)
	}
	
	private func listenForTransactions() -> Task<Void, Never> {
		.detached { [weak self] in
			for await result in Transaction.updates {
				do {
					guard let self else { break }
					AppLogger.iap.debug("received transaction update")
					let transaction = try result.payloadValue
					await self.update(from: transaction)
					await transaction.finish()
				} catch {
					AppLogger.iap.error("error processing listened transaction: \(String(describing: error), privacy: .private)")
				}
			}
		}
	}
	
	private func update(from transaction: Transaction) {
		update(&ownedProducts, from: transaction)
	}
	
	private func update(_ products: inout Set<Product.ID>, from transaction: Transaction) {
		if transaction.revocationDate == nil {
			products.insert(transaction.productID)
		} else {
			products.remove(transaction.productID)
		}
	}
}

public enum PurchaseRestorationError: LocalizedError {
	case noTransaction
	case transactionRevoked(Transaction.RevocationReason)
	case errorVerifying(Error)
	
	public var errorDescription: String? {
		switch self {
		case .noTransaction:
			return String(
				localized: "No previous transaction found!",
				table: "Errors",
				comment: "Pro Store: error restoring purchase"
			)
		case .transactionRevoked(let reason):
			let description: String
			if #available(iOS 15.4, *) {
				description = reason.localizedDescription
			} else {
				description = String(
					localized: "Update to iOS 15.4 to see the reason!",
					table: "Errors",
					comment: "Pro Store: error restoring purchase: replacement for revokation reason on outdated iOS where it's not available"
				)
			}
			return String(
				localized: "Previous purchase was revoked! Reason: \(description)",
				table: "Errors",
				comment: "Pro Store: error restoring purchase (placeholder is reason why it was revoked)"
			)
		case .errorVerifying(let error):
			return String(
				localized: "A previous transaction was found, but it could not be verified! \(error.localizedDescription)",
				table: "Errors",
				comment: "Pro Store: error restoring purchase"
			)
		}
	}
}

public struct ResolvableProduct {
	public let id: Product.ID
	public private(set) var resolved: Product?
	
	public mutating func resolve<S>(from products: S) throws where S: Sequence, S.Element == Product {
		if let match = products.first(where: { $0.id == id }) {
			resolved = match
		} else {
			let productID = id
			AppLogger.iap.warning("could not resolve product with id \(productID, privacy: .public)")
		}
	}
	
	public enum ResolutionError: Error {
		case noProductWithID(Product.ID)
	}
}
