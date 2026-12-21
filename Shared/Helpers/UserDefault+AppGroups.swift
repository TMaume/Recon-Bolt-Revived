import Foundation
import UserDefault

public extension UserDefaults {
	static let shared: UserDefaults = SharedAppGroup.userDefaults
}

extension UserDefault {
	public init(wrappedValue: Value, _ key: String, migratingTo defaults: UserDefaults) {
		self.init(wrappedValue: wrappedValue, key, defaults: defaults)
		
		// swift doesn't call didSets within initializers
		migrateIfNeeded()
	}
	
	private mutating func migrateIfNeeded() {
		@UserDefault<Bool>("UserDefaults.hasMigrated.\(key)", defaults: defaults)
		var hasMigrated = false
		
		// always try to migrate items that aren't present, since the migration clearly failed and this avoids a failed migration from one process preventing a would-be successful migration in another
		guard !wasLoadedSuccessfully || !hasMigrated else { return }
		
		let migrationKey = key
		AppLogger.storage.info("\(migrationKey, privacy: .public) needs migration\(hasMigrated ? " because it failed to load" : "", privacy: .public)")
		
		do {
			let existingValue = try Value(defaultsRepresentation: .init(from: .standard, forKey: migrationKey))
			self.wrappedValue = existingValue
			AppLogger.storage.info("\(migrationKey, privacy: .public) had existing value; migrated")
		} catch {
			AppLogger.storage.error("\(migrationKey, privacy: .public) migration failed: \(String(describing: error), privacy: .private)")
		}
		
		hasMigrated = true
	}
	
	public init(_ key: String, migratingTo defaults: UserDefaults) where Value: ExpressibleByNilLiteral {
		self.init(wrappedValue: nil, key, migratingTo: defaults)
	}
}
