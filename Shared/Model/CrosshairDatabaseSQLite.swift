import ReconBoltWidgetCore
import Foundation
import SQLite3
import SwiftUI

private let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

public enum CrosshairTraitFilter: String, CaseIterable, Identifiable, Hashable, Sendable {
	case centerDot = "Center Dot"
	case noOutlines = "No Outlines"
	case cyan = "Cyan"
	case green = "Green"
	case white = "White"
	case red = "Red"
	case thin = "Thin"
	
	public var id: String { rawValue }
	public var localizedTitle: LocalizedStringKey { LocalizedStringKey(rawValue) }
	
	var sqlPredicate: String {
		switch self {
		case .centerDot: return "code LIKE '%;d;1%'"
		case .noOutlines: return "code LIKE '%;h;0%'"
		case .cyan: return "code LIKE '%;c;5%'"
		case .green: return "code LIKE '%;c;1%'"
		case .white: return "(code LIKE '%;c;0%' OR code NOT LIKE '%;c;%')"
		case .red: return "code LIKE '%;c;7%'"
		case .thin: return "code LIKE '%;0t;1%'"
		}
	}
	
	func matches(code: String) -> Bool {
		switch self {
		case .centerDot: return code.contains(";d;1")
		case .noOutlines: return code.contains(";h;0")
		case .cyan: return code.contains(";c;5")
		case .green: return code.contains(";c;1")
		case .white: return code.contains(";c;0") || !code.contains(";c;")
		case .red: return code.contains(";c;7")
		case .thin: return code.contains(";0t;1")
		}
	}
}

// Sendable: SQLite handle and cachedCounts are exclusively accessed on the serial queue.
final class CrosshairSQLiteReader: @unchecked Sendable {
	struct Counts: Sendable {
		var all: Int
		var team: Int
		var fun: Int
	}
	
	private let queue = DispatchQueue(label: "com.reconbolt.crosshairdb", qos: .userInitiated)
	private var dbHandle: OpaquePointer?
	private var cachedCounts: Counts?
	
	init?(url: URL) {
		guard FileManager.default.fileExists(atPath: url.path) else { return nil }
		var handle: OpaquePointer?
		let flags = SQLITE_OPEN_READONLY | SQLITE_OPEN_NOMUTEX
		guard sqlite3_open_v2(url.path, &handle, flags, nil) == SQLITE_OK, let handle else {
			if let handle {
				sqlite3_close_v2(handle)
			}
			return nil
		}
		self.dbHandle = handle
	}
	
	deinit {
		if let dbHandle {
			sqlite3_close_v2(dbHandle)
		}
	}
	
	func counts() -> Counts {
		queue.sync {
			countsLocked()
		}
	}
	
	func queryPage(
		query: String,
		filter: CrosshairDatabaseFilter,
		traits: Set<CrosshairTraitFilter> = [],
		limit: Int,
		offset: Int,
		includeCount: Bool = true
	) -> (entries: [CrosshairDatabaseEntry], totalCount: Int?) {
		queue.sync {
			queryPageLocked(
				query: query,
				filter: filter,
				traits: traits,
				limit: limit,
				offset: offset,
				includeCount: includeCount
			)
		}
	}
	
	private func countsLocked() -> Counts {
		if let cachedCounts {
			return cachedCounts
		}
		guard let db = dbHandle else {
			return Counts(all: 0, team: 0, fun: 0)
		}
		let sql = "SELECT COUNT(*), COALESCE(SUM(is_team), 0), COALESCE(SUM(is_fun), 0) FROM crosshairs;"
		var stmt: OpaquePointer?
		defer { sqlite3_finalize(stmt) }
		guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK,
			  sqlite3_step(stmt) == SQLITE_ROW else {
			return Counts(all: 0, team: 0, fun: 0)
		}
		let counts = Counts(
			all: Int(sqlite3_column_int64(stmt, 0)),
			team: Int(sqlite3_column_int64(stmt, 1)),
			fun: Int(sqlite3_column_int64(stmt, 2))
		)
		cachedCounts = counts
		return counts
	}
	
	private func queryPageLocked(
		query: String,
		filter: CrosshairDatabaseFilter,
		traits: Set<CrosshairTraitFilter>,
		limit: Int,
		offset: Int,
		includeCount: Bool
	) -> (entries: [CrosshairDatabaseEntry], totalCount: Int?) {
		guard let db = dbHandle else { return ([], includeCount ? 0 : nil) }
		let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
		var baseClauses: [String] = []
		switch filter {
		case .all: break
		case .team: baseClauses.append("is_team = 1")
		case .fun: baseClauses.append("is_fun = 1")
		}
		for trait in traits.sorted(by: { $0.rawValue < $1.rawValue }) {
			baseClauses.append(trait.sqlPredicate)
		}
		
		if trimmed.isEmpty {
			if baseClauses.isEmpty {
				let total = includeCount ? countsLocked().all : nil
				let sql = "SELECT id, name, code, tags, copied FROM crosshairs ORDER BY rank ASC LIMIT ? OFFSET ?;"
				let entries = executeEntriesQuery(db: db, sql: sql, bindings: [], limit: limit, offset: offset)
				return (entries, total)
			}
			let whereSQL = " WHERE " + baseClauses.joined(separator: " AND ")
			let selectSQL = "SELECT id, name, code, tags, copied FROM crosshairs\(whereSQL) ORDER BY rank ASC LIMIT ? OFFSET ?;"
			let total: Int? = includeCount
				? (executeCountQuery(db: db, sql: "SELECT COUNT(*) FROM crosshairs\(whereSQL);", bindings: []) ?? 0)
				: nil
			let entries = executeEntriesQuery(db: db, sql: selectSQL, bindings: [], limit: limit, offset: offset)
			return (entries, total)
		}
		
		if let ftsQuery = buildFTSMatchQuery(from: trimmed) {
			var clauses = ["rank IN (SELECT rowid FROM crosshairs_fts WHERE crosshairs_fts MATCH ?)"]
			clauses.append(contentsOf: baseClauses)
			let whereSQL = " WHERE " + clauses.joined(separator: " AND ")
			let selectSQL = "SELECT id, name, code, tags, copied FROM crosshairs\(whereSQL) ORDER BY rank ASC LIMIT ? OFFSET ?;"
			if !includeCount {
				if let entries = executeEntriesQueryOptional(
					db: db,
					sql: selectSQL,
					bindings: [ftsQuery],
					limit: limit,
					offset: offset
				) {
					return (entries, nil)
				}
			} else if let total = executeCountQuery(db: db, sql: "SELECT COUNT(*) FROM crosshairs\(whereSQL);", bindings: [ftsQuery]) {
				let entries = executeEntriesQuery(db: db, sql: selectSQL, bindings: [ftsQuery], limit: limit, offset: offset)
				return (entries, total)
			}
		}
		
		return executeLikeFallback(
			db: db,
			trimmedQuery: trimmed,
			baseClauses: baseClauses,
			limit: limit,
			offset: offset,
			includeCount: includeCount
		)
	}
	
	private func executeLikeFallback(
		db: OpaquePointer,
		trimmedQuery: String,
		baseClauses: [String],
		limit: Int,
		offset: Int,
		includeCount: Bool
	) -> (entries: [CrosshairDatabaseEntry], totalCount: Int?) {
		let escaped = trimmedQuery
			.replacingOccurrences(of: "\\", with: "\\\\")
			.replacingOccurrences(of: "%", with: "\\%")
			.replacingOccurrences(of: "_", with: "\\_")
		let pattern = "%\(escaped)%"
		let likeExpr = "("
			+ "name LIKE ? ESCAPE '\\' COLLATE NOCASE OR "
			+ "tags LIKE ? ESCAPE '\\' COLLATE NOCASE OR "
			+ "code LIKE ? ESCAPE '\\' COLLATE NOCASE"
			+ ")"
		var clauses = [likeExpr]
		clauses.append(contentsOf: baseClauses)
		let whereSQL = " WHERE " + clauses.joined(separator: " AND ")
		let bindings = [pattern, pattern, pattern]
		let selectSQL = "SELECT id, name, code, tags, copied FROM crosshairs\(whereSQL) ORDER BY rank ASC LIMIT ? OFFSET ?;"
		let total: Int? = includeCount
			? (executeCountQuery(db: db, sql: "SELECT COUNT(*) FROM crosshairs\(whereSQL);", bindings: bindings) ?? 0)
			: nil
		let entries = executeEntriesQuery(db: db, sql: selectSQL, bindings: bindings, limit: limit, offset: offset)
		return (entries, total)
	}
	
	private func buildFTSMatchQuery(from trimmed: String) -> String? {
		let requiresSubstringMatch = trimmed.contains { ch in
			!(ch.isLetter || ch.isNumber || ch.isWhitespace)
		}
		guard !requiresSubstringMatch else { return nil }
		
		let tokens = trimmed
			.split(whereSeparator: \.isWhitespace)
			.map { String($0).replacingOccurrences(of: "\"", with: "") }
			.filter { !$0.isEmpty }
		guard !tokens.isEmpty else { return nil }
		return tokens.map { "\"\($0)\"*" }.joined(separator: " ")
	}
	
	private func executeCountQuery(db: OpaquePointer, sql: String, bindings: [String]) -> Int? {
		var stmt: OpaquePointer?
		defer { sqlite3_finalize(stmt) }
		guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return nil }
		for (index, text) in bindings.enumerated() {
			sqlite3_bind_text(stmt, Int32(index + 1), text, -1, sqliteTransient)
		}
		guard sqlite3_step(stmt) == SQLITE_ROW else { return nil }
		return Int(sqlite3_column_int64(stmt, 0))
	}
	
	private func executeEntriesQuery(
		db: OpaquePointer,
		sql: String,
		bindings: [String],
		limit: Int,
		offset: Int
	) -> [CrosshairDatabaseEntry] {
		executeEntriesQueryOptional(db: db, sql: sql, bindings: bindings, limit: limit, offset: offset) ?? []
	}
	
	private func executeEntriesQueryOptional(
		db: OpaquePointer,
		sql: String,
		bindings: [String],
		limit: Int,
		offset: Int
	) -> [CrosshairDatabaseEntry]? {
		var stmt: OpaquePointer?
		defer { sqlite3_finalize(stmt) }
		guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else { return nil }
		var bindIdx: Int32 = 1
		for text in bindings {
			sqlite3_bind_text(stmt, bindIdx, text, -1, sqliteTransient)
			bindIdx += 1
		}
		sqlite3_bind_int64(stmt, bindIdx, Int64(max(0, limit)))
		sqlite3_bind_int64(stmt, bindIdx + 1, Int64(max(0, offset)))
		
		var results: [CrosshairDatabaseEntry] = []
		while sqlite3_step(stmt) == SQLITE_ROW {
			let entryID = Int(sqlite3_column_int64(stmt, 0))
			let name = columnString(stmt, index: 1)
			let code = columnString(stmt, index: 2)
			let tagsRaw = columnString(stmt, index: 3)
			let copied = Int(sqlite3_column_int64(stmt, 4))
			let tags = tagsRaw.isEmpty ? [] : tagsRaw.split(separator: " ").map(String.init)
			results.append(CrosshairDatabaseEntry(
				id: entryID,
				name: name,
				code: code,
				tags: tags,
				copied: copied
			))
		}
		return results
	}
	
	private func columnString(_ stmt: OpaquePointer?, index: Int32) -> String {
		guard let ptr = sqlite3_column_text(stmt, index) else { return "" }
		return String(cString: ptr)
	}
}
