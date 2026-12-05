#!/usr/bin/env python3
"""Export a local DCC SQLite snapshot to an owner-only JSON file.

Run on your own computer; no network access or repository data writes.
Use DCC's verified snapshot/backup procedure first, not a copied live WAL DB.
"""
import argparse
import json
import os
from pathlib import Path
import sqlite3

def export(source: Path, destination: Path) -> int:
    source = source.resolve(strict=True)
    destination = destination.resolve()
    if source == destination:
        raise ValueError("Source and destination must differ.")
    # Avoid storing training data inside any Git checkout.
    if any((p / ".git").exists() for p in [destination.parent, *destination.parents]):
        raise ValueError("Choose a destination outside Git worktrees.")
    with sqlite3.connect(source.as_uri() + "?mode=ro", uri=True) as db:
        db.execute("PRAGMA query_only=ON")
        records = [json.loads(row[0]) for row in db.execute("SELECT json FROM sessions ORDER BY rowid")]
    if not all(isinstance(row, dict) and row.get("schema") == 2 for row in records):
        raise ValueError("Unexpected DCC session schema. Source was not modified.")
    # Exclusive create: never overwrite an existing backup/export.
    fd = os.open(destination, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as out:
            json.dump(records, out, ensure_ascii=False, allow_nan=False)
            out.flush()
            os.fsync(out.fileno())
    except BaseException:
        destination.unlink(missing_ok=True)
        raise
    return len(records)

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("snapshot", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    print(f"Exported {export(args.snapshot, args.output)} sessions to a private local file.")
