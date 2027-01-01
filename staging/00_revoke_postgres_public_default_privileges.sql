-- STAGING ONLY: run before restoring the schema-only dump.
-- This does not change existing objects or their explicit grants.
-- The schema dump must also have its broad ALTER DEFAULT PRIVILEGES GRANT
-- statements removed, otherwise those statements would reintroduce the grants.

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE ALL ON TABLES FROM anon, authenticated, service_role;

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE ALL ON SEQUENCES FROM anon, authenticated, service_role;

ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE ALL ON FUNCTIONS FROM anon, authenticated, service_role;

-- Verify after running:
-- SELECT defaclobjtype, defaclacl
-- FROM pg_default_acl d
-- JOIN pg_namespace n ON n.oid = d.defaclnamespace
-- JOIN pg_roles r ON r.oid = d.defaclrole
-- WHERE n.nspname = 'public' AND r.rolname = 'postgres';
