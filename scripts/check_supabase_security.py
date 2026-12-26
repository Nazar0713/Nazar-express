#!/usr/bin/env python3
"""Read-only static security checks for Supabase migration SQL.

This does not connect to or modify any Supabase project.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MIGRATIONS = ROOT / "supabase" / "migrations"


def main() -> int:
    if not MIGRATIONS.is_dir():
        print("ERROR: supabase/migrations directory is missing.")
        return 1

    files = sorted(MIGRATIONS.glob("*.sql"))
    failures: list[str] = []
    versions: dict[str, str] = {}

    for path in files:
        match = re.match(r"^(\d{14})_", path.name)
        if not match:
            failures.append(f"{path.relative_to(ROOT)}: migration filename must start with a 14-digit version and underscore")
        else:
            version = match.group(1)
            if version in versions:
                failures.append(
                    f"duplicate migration version {version}: {versions[version]} and {path.name}"
                )
            versions[version] = path.name

        sql = path.read_text(encoding="utf-8")
        for found in re.finditer(r"\bSECURITY\s+DEFINER\b", sql, re.IGNORECASE):
            start = max(0, found.start() - 300)
            end = min(len(sql), found.end() + 500)
            function_header = sql[start:end]
            if not re.search(
                r"\bSET\s+search_path\s*(?:=|TO)\s*(['\"])\s*\1",
                function_header,
                re.IGNORECASE,
            ):
                line = sql.count("\n", 0, found.start()) + 1
                failures.append(
                    f"{path.relative_to(ROOT)}:{line}: SECURITY DEFINER needs an explicit empty search_path"
                )

        unsafe_grant = re.search(
            r"\bGRANT\s+EXECUTE\s+ON\s+FUNCTION\b[\s\S]{0,500}?\bTO\s+(?:anon|PUBLIC)\b",
            sql,
            re.IGNORECASE,
        )
        if unsafe_grant:
            line = sql.count("\n", 0, unsafe_grant.start()) + 1
            failures.append(
                f"{path.relative_to(ROOT)}:{line}: function EXECUTE must not be granted to anon or PUBLIC"
            )

    if failures:
        print("Supabase static security checks FAILED:")
        for failure in failures:
            print(f" - {failure}")
        return 1

    print(f"Supabase static security checks passed ({len(files)} migration files).")
    print("Checked migration version uniqueness, SECURITY DEFINER search_path, and public function grants.")
    print("No Supabase connection or database changes were performed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
