import unittest
from pathlib import Path

from sanitize_schema_dump import sanitize


class SanitizeSchemaDumpTests(unittest.TestCase):
    def test_removes_expected_platform_statements(self):
        statements = []
        statements += [
            f'CREATE EXTENSION IF NOT EXISTS "ext{i}" WITH SCHEMA "extensions";'
            for i in range(6)
        ]
        statements += [
            f'ALTER TABLE public.table_{i} OWNER TO "postgres";'
            for i in range(65)
        ]
        statements += [
            f'ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON TABLES TO "role_{i}";'
            for i in range(12)
        ]
        statements += [
            f'GRANT ALL ON SEQUENCE public.seq_{i} TO "anon";'
            for i in range(3)
        ]
        statements += ['ALTER PUBLICATION "supabase_realtime" OWNER TO "postgres";']
        explicit = 'GRANT SELECT ON TABLE public.service_regions TO anon;'
        output, removed = sanitize("\\n".join(statements + [explicit]) + "\\n")
        self.assertEqual(sum(removed.values()), 87)
        self.assertEqual(output, explicit + "\\n")

    def test_fails_closed_on_unexpected_dump(self):
        with self.assertRaises(ValueError):
            sanitize('ALTER DEFAULT PRIVILEGES FOR ROLE "postgres" IN SCHEMA "public" GRANT ALL ON TABLES TO "anon";\\n')

    def test_contact_visibility_migration_has_required_guards(self):
        migration = (
            Path(__file__).resolve().parents[1]
            / "supabase/migrations/20270101070000_super_admin_contact_phone_visibility.sql"
        ).read_text(encoding="utf-8")
        self.assertIn("ENABLE ROW LEVEL SECURITY", migration)
        self.assertIn("REVOKE ALL ON TABLE public.admin_contact_phone_access FROM PUBLIC, anon, authenticated", migration)
        self.assertIn("public.has_staff_role(ARRAY['super_admin']::text[])", migration)
        self.assertIn("SET search_path = ''", migration)
        self.assertIn("actor_id, action, target_user_id, details", migration)
        self.assertIn("GRANT EXECUTE ON FUNCTION public.get_order_contacts(uuid[]) TO authenticated", migration)
        self.assertIn("REVOKE ALL ON FUNCTION public.get_order_contacts(uuid[]) FROM PUBLIC, anon", migration)
        self.assertIn("NEW.is_active IS DISTINCT FROM true", migration)


if __name__ == "__main__":
    unittest.main()
