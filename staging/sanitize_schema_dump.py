#!/usr/bin/env python3
"""Build a staging-only application schema restore from a schema-only dump.

Usage: python staging/sanitize_schema_dump.py input.sql output.sql

This tool only transforms SQL text; it never executes SQL. It fails closed
when the reviewed Production dump's expected platform-specific statements
change, so a new dump must be reviewed before this script can be reused.
"""
from pathlib import Path
import re
import sys

EXTENSION = re.compile(r'^CREATE EXTENSION IF NOT EXISTS "[^"]+" WITH SCHEMA "[^"]+";$')
OWNER = re.compile(
    r'^ALTER (?:TYPE|FUNCTION|TABLE|SEQUENCE) .+ OWNER TO "postgres";$'
)
DEFAULT_ACL = re.compile(r'^ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" .+;$')
ANON_SEQUENCE = re.compile(r'^GRANT ALL ON SEQUENCE .+ TO "anon";$')
PUBLICATION_OWNER = 'ALTER PUBLICATION "supabase_realtime" OWNER TO "postgres";'


def sanitize(source: str) -> tuple[str, dict[str, int]]:
    kept: list[str] = []
    removed = {
        "extension_statements": 0,
        "postgres_owner_statements": 0,
        "default_privilege_statements": 0,
        "anon_sequence_grants": 0,
        "publication_owner_statements": 0,
    }
    for line in source.splitlines():
        value = line.strip()
        if EXTENSION.fullmatch(value):
            removed["extension_statements"] += 1
        elif OWNER.fullmatch(value):
            removed["postgres_owner_statements"] += 1
        elif DEFAULT_ACL.fullmatch(value):
            removed["default_privilege_statements"] += 1
        elif ANON_SEQUENCE.fullmatch(value):
            removed["anon_sequence_grants"] += 1
        elif value == PUBLICATION_OWNER:
            removed["publication_owner_statements"] += 1
        else:
            kept.append(line)

    expected = {
        "extension_statements": 6,
        "postgres_owner_statements": 65,
        "default_privilege_statements": 12,
        "anon_sequence_grants": 3,
        "publication_owner_statements": 1,
    }
    if removed != expected:
        raise ValueError(f"Schema dump drift; expected removals {expected}, found {removed}.")

    output = "\n".join(kept) + ("\n" if source.endswith("\n") else "")
    forbidden = (EXTENSION, OWNER, DEFAULT_ACL, ANON_SEQUENCE)
    if any(pattern.fullmatch(line.strip()) for pattern in forbidden for line in output.splitlines()):
        raise ValueError("A platform-specific statement remains after sanitization.")
    if PUBLICATION_OWNER in output:
        raise ValueError("Publication owner statement remains after sanitization.")
    return output, removed


def main() -> int:
    if len(sys.argv) != 3:
        print("usage: python staging/sanitize_schema_dump.py input.sql output.sql", file=sys.stderr)
        return 2
    source_path, output_path = map(Path, sys.argv[1:])
    output, removed = sanitize(source_path.read_text(encoding="utf-8"))
    output_path.write_text(output, encoding="utf-8")
    print(f"Removed platform-specific statements: {removed}")
    print(f"Wrote {output_path} ({output_path.stat().st_size} bytes)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
