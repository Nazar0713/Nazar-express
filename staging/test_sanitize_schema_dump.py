import unittest

from sanitize_schema_dump import sanitize


class SanitizeSchemaDumpTests(unittest.TestCase):
    def test_removes_nine_grants_and_two_unused_extensions(self):
        grants = [
            f'ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON {kind} TO "{role}";'
            for kind in ("SEQUENCES", "FUNCTIONS", "TABLES")
            for role in ("anon", "authenticated", "service_role")
        ]
        extensions = [
            'CREATE EXTENSION IF NOT EXISTS "pg_cron" WITH SCHEMA "pg_catalog";',
            'CREATE EXTENSION IF NOT EXISTS "pg_net" WITH SCHEMA "extensions";',
        ]
        explicit = 'GRANT SELECT ON TABLE public.service_regions TO anon;'
        output, grants_removed, extensions_removed = sanitize("\n".join(grants + extensions + [explicit]) + "\n")
        self.assertEqual(grants_removed, 9)
        self.assertEqual(extensions_removed, 2)
        self.assertEqual(output, explicit + "\n")

    def test_fails_closed_on_unexpected_dump(self):
        with self.assertRaises(ValueError):
            sanitize('ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON TABLES TO "anon";\n')


if __name__ == "__main__":
    unittest.main()
