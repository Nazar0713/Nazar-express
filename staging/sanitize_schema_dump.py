#!/usr/bin/env python3
"""Remove only broad public-schema default grants from a schema-only dump.

Usage:
  python staging/sanitize_schema_dump.py input.sql output.sql

This does not execute SQL. It preserves all other dump content and fails closed
if the expected nine grant statements are not present exactly once.
"""
from pathlib import Path
import re
import sys

PATTERN = re.compile(
    r'^ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" '
    r'GRANT ALL ON (?:SEQUENCES|FUNCTIONS|TABLES) TO '
    r'"(?:anon|authenticated|service_role)";$'
)


def sanitize(source: str) -> tuple[str, int]:
    lines = source.splitlines()
    kept = []
    removed = 0
    for line in lines:
        if PATTERN.fullmatch(line.strip()):
            removed += 1
        else:
            kept.append(line)
    if removed != 9:
        raise ValueError(
            f"Expected exactly 9 broad default-grant statements; found {removed}. "
            "Refusing to write an output based on an unexpected dump format."
        )
    output = "\n".join(kept) + ("\n" if source.endswith("\n") else "")
    if any(PATTERN.fullmatch(line.strip()) for line in output.splitlines()):
        raise ValueError("Broad default grants remain after sanitization.")
    return output, removed


def main() -> int:
    if len(sys.argv) != 3:
        print("usage: sanitize_schema_dump.py input.sql output.sql", file=sys.stderr)
        return 2
    source_path, output_path = map(Path, sys.argv[1:])
    sanitized, removed = sanitize(source_path.read_text(encoding="utf-8"))
    output_path.write_text(sanitized, encoding="utf-8")
    print(f"Removed {removed} broad default grants; wrote {output_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
