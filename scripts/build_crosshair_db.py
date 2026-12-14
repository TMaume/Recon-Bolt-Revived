#!/usr/bin/env python3
"""Build a read-only, FTS5-indexed SQLite database from vcrdb_crosshairs.json."""

from __future__ import annotations

import argparse
import json
import sqlite3
import sys
from pathlib import Path


def build_database(input_path: Path, output_path: Path) -> tuple[int, int, int]:
	raw_items = json.loads(input_path.read_text(encoding="utf-8"))
	if not isinstance(raw_items, list):
		raise ValueError(f"Expected JSON array in {input_path}")

	output_path.parent.mkdir(parents=True, exist_ok=True)
	tmp_path = output_path.with_suffix(".sqlite.tmp")
	if tmp_path.exists():
		tmp_path.unlink()

	conn = sqlite3.connect(str(tmp_path))
	try:
		conn.execute("PRAGMA page_size = 4096;")
		conn.execute("PRAGMA journal_mode = DELETE;")
		conn.execute("PRAGMA synchronous = OFF;")

		conn.executescript(
			"""
			CREATE TABLE crosshairs (
				rank INTEGER PRIMARY KEY,
				id INTEGER NOT NULL,
				name TEXT NOT NULL,
				code TEXT NOT NULL,
				tags TEXT NOT NULL,
				is_team INTEGER NOT NULL,
				is_fun INTEGER NOT NULL,
				copied INTEGER NOT NULL
			);
			CREATE INDEX idx_crosshairs_team_rank ON crosshairs(is_team, rank);
			CREATE INDEX idx_crosshairs_fun_rank ON crosshairs(is_fun, rank);
			CREATE VIRTUAL TABLE crosshairs_fts USING fts5(
				name, tags,
				content='crosshairs',
				content_rowid='rank',
				tokenize='unicode61'
			);
			"""
		)

		rows = []
		team_count = 0
		fun_count = 0
		for rank, item in enumerate(raw_items):
			tags_list = [str(t).strip() for t in (item.get("tags") or []) if str(t).strip()]
			is_team = 1 if "team" in tags_list else 0
			is_fun = 1 if "fun" in tags_list else 0
			team_count += is_team
			fun_count += is_fun
			rows.append((
				rank,
				int(item["id"]),
				str(item["name"]),
				str(item["code"]),
				" ".join(tags_list),
				is_team,
				is_fun,
				int(item["copied"]),
			))

		conn.executemany(
			"INSERT INTO crosshairs (rank, id, name, code, tags, is_team, is_fun, copied) VALUES (?, ?, ?, ?, ?, ?, ?, ?)",
			rows,
		)
		conn.execute("INSERT INTO crosshairs_fts(crosshairs_fts) VALUES ('rebuild');")
		conn.execute("ANALYZE;")
		conn.commit()
		conn.execute("VACUUM;")
		conn.execute("PRAGMA journal_mode = DELETE;")
		conn.commit()
	finally:
		conn.close()

	tmp_path.replace(output_path)
	return len(rows), team_count, fun_count


def main() -> int:
	repo_root = Path(__file__).resolve().parent.parent
	parser = argparse.ArgumentParser(description="Build pre-indexed SQLite crosshair database.")
	parser.add_argument(
		"--input",
		type=Path,
		default=repo_root / "Resources/Data/vcrdb_crosshairs.json",
		help="Path to source vcrdb_crosshairs.json",
	)
	parser.add_argument(
		"--output",
		type=Path,
		default=repo_root / "Shared/BundledAssets/vcrdb_crosshairs.sqlite",
		help="Output path for vcrdb_crosshairs.sqlite",
	)
	args = parser.parse_args()

	total, team_count, fun_count = build_database(args.input, args.output)
	size_kb = args.output.stat().st_size / 1024
	print(f"Built {args.output} ({size_kb:.1f} KiB): {total} rows ({team_count} team, {fun_count} fun)")
	return 0


if __name__ == "__main__":
	sys.exit(main())
