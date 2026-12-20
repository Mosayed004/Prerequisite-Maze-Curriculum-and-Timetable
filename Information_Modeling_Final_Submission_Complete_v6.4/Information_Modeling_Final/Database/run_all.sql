-- Master script: runs the whole project in the documented order on an EMPTY database.
-- Usage (psql only; run it from this Database folder):   psql -d im_v6_disposable -f run_all.sql
-- It is NOT destructive: 01_schema.sql refuses to run if the public schema already has tables.
-- pgAdmin cannot execute \i: run the files 01 .. 07 one by one in this order instead.
\set ON_ERROR_STOP on
\echo '##### 01_schema.sql'
\i 01_schema.sql
\echo '##### 02_seed.sql'
\i 02_seed.sql
\echo '##### 03_queries.sql (11 queries)'
\i 03_queries.sql
\echo '##### 04_tests.sql (core tests)'
\i 04_tests.sql
\echo '##### 05_roles_and_security.sql'
\i 05_roles_and_security.sql
\echo '##### 06_role_tests.sql (permission tests)'
\i 06_role_tests.sql
\echo '##### 07_normalization_demo.sql'
\i 07_normalization_demo.sql
\echo '##### done. Native acceptance and concurrency checks are run separately.'
