#!/usr/bin/env python3
"""Create a staging-only schema dump without broad default grants or unused extensions.

Usage: python staging/sanitize_schema_dump.py input.sql output.sql

This tool does not execute SQL. It fails closed unless it finds exactly nine
broad default grants and exactly one CREATE EXTENSION statement for each of
pg_cron and pg_net. Those two extensions are unused by the exported schema's
functions and are intentionally not installed as part of this staging restore.
"""
from pathlib import Path
import re
import sys

GRANT = re.compile(
    r'^ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" '
    r'GRANT ALL ON (?:SEQUENCES|FUNCTIONS|TABLES) TO '
    r'"(?:anon|authenticated|service_role)";$'
)
UNUSED_EXTENSION = re.compile(
    r'^CREATE EXTENSION IF NOT EXISTS "(pg_cron|pg_net)" WITH SCHEMA '
    r'"(?:pg_catalog|extensions)";$'
)


def sanitize(source: str) -> tuple[str, int, int]:
    kept = []
    grants_removed = 0
    extensions_removed = 0
    for line in source.splitlines():
        stripped = line.strip()
        if GRANT.fullmatch(stripped):
            grants_removed += 1
        elif UNUSED_EXTENSION.fullmatch(stripped):
            extensions_removed += 1
        else:
            kept.append(line)
    if grants_removed != 9:
        raise ValueError(f"Expected 9 broad default grants; found {grants_removed}.")
    if extensions_removed != 2:
        raise ValueError(f"Expected 2 unused extension statements; found {extensions_removed}.")
    output = "\n".join(kept) + ("\n" if source.endswith("\n") else "")
    if any(GRANT.fullmatch(x.strip()) or UNUSED_EXTENSION.fullmatch(x.strip())
           for x in output.splitlines()):
        raise ValueError("A forbidden statement remains after sanitization.")
    return output, grants_removed, extensions_removed


def main() -> int:
    if len(sys.argv) != 3:
        print("usage: sanitize_schema_dump.py input.sql output.sql", file=sys.stderr)
        return 2
    src, dst = map(Path, sys.argv[1:])
    output, grants, extensions = sanitize(src.read_text(encoding="utf-8"))
    dst.write_text(output, encoding="utf-8")
    print(f"Removed {grants} broad default grants and {extensions} unused extensions.")
    print(f"Wrote {dst}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
