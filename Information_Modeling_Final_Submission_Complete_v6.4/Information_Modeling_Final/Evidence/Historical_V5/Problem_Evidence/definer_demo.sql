-- Why the registration trigger function is SECURITY DEFINER (problem P8 in the problems log).
-- It locks the section and student rows with FOR UPDATE; PostgreSQL requires UPDATE privilege on those tables for that,
-- and the registrar (least privilege) has none. Everything is rolled back.
BEGIN;
\echo '--- trigger function switched to SECURITY INVOKER: a registrar dropping a registration fails ---'
ALTER FUNCTION validate_registration() SECURITY INVOKER;
SET LOCAL ROLE r_registrar;
SAVEPOINT s;
UPDATE registration SET registration_status='Dropped' WHERE student_id=2 AND section_id=21;
ROLLBACK TO s;
RESET ROLE;
\echo '--- SECURITY DEFINER (as shipped in 05_roles_and_security.sql): the same UPDATE works ---'
ALTER FUNCTION validate_registration() SECURITY DEFINER;
SET LOCAL ROLE r_registrar;
UPDATE registration SET registration_status='Dropped' WHERE student_id=2 AND section_id=21;
RESET ROLE;
ROLLBACK;
