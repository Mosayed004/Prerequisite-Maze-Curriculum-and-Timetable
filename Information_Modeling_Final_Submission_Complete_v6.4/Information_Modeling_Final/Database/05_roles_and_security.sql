-- Database roles, least-privilege GRANTs, row-level security, guard triggers.
-- Run AFTER 01_schema.sql and 02_seed.sql, IN THE SAME DATABASE, as a superuser (e.g. postgres) or as the owner of the schema objects (with CREATEROLE).
--
-- ALL-OR-NOTHING: the whole script is ONE transaction. A preflight (section 0) fails before anything is changed; a self-verification (section 11)
-- reads the catalog back at the end and aborts the whole transaction if any intended security setting is missing. The database is therefore either
-- completely configured or exactly as it was before; it can never be left with "roles created but no RLS policies".
-- If an error stops the script nothing was applied: fix the reported problem and run it again. It is idempotent (no duplicate roles, policies or
-- triggers; a second run changes nothing). Roles are CLUSTER-wide, everything else is per DATABASE: run it in the database that holds the tables
-- (the first message prints the database name).
-- Model: NOLOGIN "group" roles = job functions. Create real login roles per person/service account and GRANT a group role to them, e.g.
--        CREATE ROLE svc_registration LOGIN PASSWORD '...'; GRANT r_registrar TO svc_registration;
-- Students never get database logins: students are served only through the application/API (see the Bonus design).

BEGIN;

-- 0. PREFLIGHT: fail fast, with the reason, before changing anything.
DO $$
DECLARE bad text := ''; t text; v_super boolean; v_createrole boolean; n int;
BEGIN
  RAISE NOTICE '05_roles_and_security.sql: configuring database "%" as user "%"', current_database(), current_user;
  SELECT rolsuper, rolcreaterole INTO v_super, v_createrole FROM pg_roles WHERE rolname = current_user;
  IF NOT (v_super OR v_createrole) THEN bad := bad || format(E'\n  - user %s is neither superuser nor CREATEROLE (cannot create the roles)', current_user); END IF;
  FOREACH t IN ARRAY ARRAY['student','course_section','registration','section_instructor_assignment','instructor','academic_exception','academic_user','audit_log','v_audit_details',
                           'v_active_enrollment_counts','v_course_term_section_status','v_student_current_curriculum','v_registration_eligibility'] LOOP
    IF to_regclass('public.'||t) IS NULL THEN bad := bad || format(E'\n  - public.%s does not exist in database "%s"', t, current_database()); END IF;
  END LOOP;
  FOREACH t IN ARRAY ARRAY['fn_register(bigint,bigint)','fn_register_bundle(bigint,bigint[])','fn_check_eligibility(bigint,bigint,bigint,boolean,date)','fn_audit()','fn_as_of()'] LOOP
    IF to_regprocedure('public.'||t) IS NULL THEN bad := bad || format(E'\n  - function public.%s does not exist', t); END IF;
  END LOOP;
  IF to_regclass('public.registration') IS NOT NULL AND NOT v_super THEN
    SELECT count(*) INTO n FROM pg_class c WHERE c.relnamespace = 'public'::regnamespace AND c.relkind IN ('r','v','S') AND NOT pg_has_role(current_user, c.relowner, 'USAGE');
    IF n > 0 THEN bad := bad || format(E'\n  - %s objects in schema public are owned by someone else; run as their owner or as a superuser', n); END IF;
  END IF;
  IF bad <> '' THEN
    RAISE EXCEPTION E'05_roles_and_security.sql cannot run in database "%": %\nNothing was changed. Run 01_schema.sql and 02_seed.sql in THIS database first.', current_database(), bad;
  END IF;
END $$;

-- Roles (cluster-wide): create them, or force an already existing role back to the intended attributes. Group roles must not be members of other
-- roles (that would silently hand out privileges); any such membership is removed.
DO $$
DECLARE r text; m record;
BEGIN
  FOREACH r IN ARRAY ARRAY['r_admin','r_registrar','r_coordinator','r_advisor','r_instructor','r_report'] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
      EXECUTE format('CREATE ROLE %I NOLOGIN', r);
    ELSE
      EXECUTE format('ALTER ROLE %I NOLOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION', r);
      IF (SELECT rolbypassrls FROM pg_roles WHERE rolname = r) THEN EXECUTE format('ALTER ROLE %I NOBYPASSRLS', r); END IF;   -- a BYPASSRLS role ignores every policy
    END IF;
  END LOOP;
  FOR m IN SELECT roleid::regrole AS parent, member::regrole AS child FROM pg_auth_members
           WHERE member::regrole::text IN ('r_admin','r_registrar','r_coordinator','r_advisor','r_instructor','r_report') LOOP
    EXECUTE format('REVOKE %s FROM %s', m.parent, m.child);
  END LOOP;
END $$;

-- Installer access (PostgreSQL 16+). A superuser can always SET ROLE into these roles. A NON-superuser installer (for example a database
-- owner with CREATEROLE) cannot, unless it is a member WITH SET: since PostgreSQL 16 the creator of a role is NOT automatically allowed to
-- switch into it. 06_role_tests.sql needs SET ROLE, so grant the installer that right. INHERIT FALSE = no extra privileges are inherited.
-- Failure is only a NOTICE (e.g. roles created earlier by another user): then run 06_role_tests.sql as a superuser.
DO $$
DECLARE r text;
BEGIN
  IF NOT COALESCE((SELECT rolsuper FROM pg_roles WHERE rolname = current_user), false) THEN
    FOREACH r IN ARRAY ARRAY['r_admin','r_registrar','r_coordinator','r_advisor','r_instructor','r_report'] LOOP
      BEGIN
        EXECUTE format('GRANT %I TO %I WITH INHERIT FALSE, SET TRUE', r, current_user);
      EXCEPTION WHEN OTHERS THEN
        RAISE NOTICE 'could not let % switch into %: % (run 06_role_tests.sql as a superuser instead)', current_user, r, SQLERRM;
      END;
    END LOOP;
  END IF;
END $$;

-- 1. Start closed.
REVOKE ALL ON SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM PUBLIC;
-- Application functions only. Functions that belong to an EXTENSION (btree_gist's index support functions live in schema public and are owned by the
-- bootstrap superuser) are not application code, are invoked internally by index access methods and cannot be revoked by a non-superuser installer;
-- they are left at their default so that the result is identical for every installer.
DO $$
DECLARE f record;
BEGIN
  FOR f IN SELECT p.oid::regprocedure AS sig FROM pg_proc p
           WHERE p.pronamespace = 'public'::regnamespace
             AND NOT EXISTS (SELECT 1 FROM pg_depend d WHERE d.classid = 'pg_proc'::regclass AND d.objid = p.oid AND d.deptype = 'e') LOOP
    EXECUTE format('REVOKE ALL ON FUNCTION %s FROM PUBLIC', f.sig);
  END LOOP;
END $$;
GRANT USAGE ON SCHEMA public TO r_admin, r_registrar, r_coordinator, r_advisor, r_instructor, r_report;

-- 2. Trigger functions only READ other tables or lock rows; run them with owner rights so that low-privilege
--    callers need no UPDATE privilege on tables merely locked by FOR UPDATE. search_path is pinned (definer-safety).
DO $$
DECLARE f record;
BEGIN
  FOR f IN SELECT p.oid::regprocedure AS sig FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
           WHERE n.nspname='public' AND p.prorettype='trigger'::regtype LOOP
    EXECUTE format('ALTER FUNCTION %s SECURITY DEFINER SET search_path = public, pg_temp', f.sig);
  END LOOP;
END $$;
-- The registration entry point is the controlled API of the registration service: definer + pinned search_path.
ALTER FUNCTION fn_register_bundle(bigint, bigint[]) SECURITY DEFINER SET search_path = public, pg_temp;
ALTER FUNCTION fn_waitlist(bigint,bigint) SECURITY DEFINER SET search_path = public, pg_temp;
ALTER FUNCTION fn_transfer_registration(bigint,bigint,bigint) SECURITY DEFINER SET search_path = public, pg_temp;

-- Audit must record the real login (session_user), not the definer (owner).
CREATE OR REPLACE FUNCTION fn_audit() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
BEGIN
  INSERT INTO audit_log(changed_by,old_data,new_data)
  VALUES (session_user, CASE WHEN TG_OP<>'INSERT' THEN to_jsonb(OLD) END, CASE WHEN TG_OP<>'DELETE' THEN to_jsonb(NEW) END);
  RETURN NULL;
END $$;
REVOKE ALL ON FUNCTION fn_audit() FROM PUBLIC;

-- 3. Read helpers (invoker rights: caller must be able to read the underlying tables).
GRANT EXECUTE ON FUNCTION fn_as_of(), grade_rank(varchar), fn_has_waiver(bigint,integer,integer,text,date),
      student_has_satisfied_course(bigint,integer,varchar,date,integer), fn_check_eligibility(bigint,bigint,bigint,boolean,date),
      fn_missing_corequisites(bigint,bigint,date,bigint), fn_version_satisfies(integer,integer,date)
  TO r_admin, r_registrar, r_coordinator, r_advisor;
GRANT EXECUTE ON FUNCTION fn_degree_options(integer,date),fn_degree_progress(bigint,date),
  fn_degree_offerings(bigint,date,date,integer),fn_graduation_status(bigint,date,date,integer),
  fn_graduation_blockers(date,date),fn_prerequisite_blockers(bigint,date)
TO r_admin,r_registrar,r_coordinator,r_advisor;
GRANT EXECUTE ON FUNCTION fn_register(bigint,bigint), fn_register_bundle(bigint,bigint[]),fn_transfer_registration(bigint,bigint,bigint),fn_waitlist(bigint,bigint) TO r_admin, r_registrar;

-- 4. r_admin: full control (break-glass / DBA delegate).
GRANT ALL ON ALL TABLES IN SCHEMA public TO r_admin;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO r_admin;
GRANT SELECT ON audit_log TO r_admin;
-- The audit trail is append-only for every role: it is written only by the definer trigger fn_audit().
REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON audit_log FROM r_admin;
REVOKE INSERT, UPDATE, DELETE ON v_audit_details FROM r_admin;
REVOKE TRUNCATE ON ALL TABLES IN SCHEMA public FROM r_admin;
REVOKE INSERT, UPDATE, DELETE ON registration FROM r_admin;
GRANT UPDATE (registration_status,final_grade) ON registration TO r_admin;

-- 5. Management receives term aggregates only.
GRANT SELECT ON v_management_term_enrolments TO r_report;

-- 6. r_advisor: read academic data, request (not approve) exceptions.
GRANT SELECT ON academic_program, curriculum_version, curriculum_requirement, program_elective_category, elective_category_course,
      course, course_version, course_prerequisite, course_corequisite, prerequisite_alternative_group, prerequisite_alternative,
      course_equivalency, academic_term, course_section, section_meeting, classroom, course_offering_availability,
      registration, student,  section_instructor_assignment, instructor, academic_exception TO r_advisor;
GRANT SELECT (academic_user_id, full_name, user_role) ON academic_user TO r_advisor;
GRANT SELECT ON v_active_enrollment_counts, v_course_term_section_status, v_student_current_curriculum, v_registration_eligibility TO r_advisor;
GRANT INSERT (student_id, course_version_id, exception_type, term_id, reason) ON academic_exception TO r_advisor;   -- status defaults to Pending
GRANT USAGE ON SEQUENCE academic_exception_exception_id_seq TO r_advisor;

-- 7. r_registrar: student records, registrations, admission records, exception decisions. No deletes (history is preserved).
GRANT SELECT ON ALL TABLES IN SCHEMA public TO r_registrar;
REVOKE SELECT ON audit_log, v_audit_details FROM r_registrar;
GRANT SELECT ON v_active_enrollment_counts, v_course_term_section_status, v_student_current_curriculum, v_registration_eligibility TO r_registrar;
-- Column-level, least privilege (see Documentation/Problems_Faced.pdf P11): a registrar can maintain student records and finish/close registrations,
-- but can NOT rewrite the identity of a registration (student_id, section_id), cannot create registrations except through fn_register(_bundle)
-- (which runs every eligibility rule), and cannot edit the program or admission date of a student.
GRANT INSERT ON student TO r_registrar;
GRANT UPDATE (full_name, email, academic_status) ON student TO r_registrar;
GRANT UPDATE (registration_status, final_grade) ON registration TO r_registrar;
GRANT INSERT ON academic_exception TO r_registrar;
GRANT UPDATE (approval_status, approved_by_user_id, approval_date, reason) ON academic_exception TO r_registrar;
GRANT USAGE ON SEQUENCE student_student_id_seq, 
      academic_exception_exception_id_seq TO r_registrar;   -- registrations are created by fn_register_bundle (definer), no direct sequence use

-- 8. r_coordinator: curriculum, catalog rules, scheduling, exception decisions.
GRANT SELECT ON ALL TABLES IN SCHEMA public TO r_coordinator;
REVOKE SELECT ON audit_log, v_audit_details FROM r_coordinator;
GRANT SELECT ON v_active_enrollment_counts, v_course_term_section_status, v_student_current_curriculum, v_registration_eligibility TO r_coordinator;
GRANT INSERT, UPDATE ON academic_program, curriculum_version, curriculum_requirement, program_elective_category, elective_category_course,
      course, course_version, course_prerequisite, course_corequisite, prerequisite_alternative_group, prerequisite_alternative,
      course_equivalency, academic_term, course_section, section_meeting, classroom, instructor, section_instructor_assignment,
      course_offering_availability TO r_coordinator;
GRANT DELETE ON section_meeting, section_instructor_assignment, curriculum_requirement, elective_category_course,
      course_prerequisite, course_corequisite, prerequisite_alternative, prerequisite_alternative_group TO r_coordinator;
GRANT INSERT ON academic_exception TO r_coordinator;
GRANT UPDATE (approval_status, approved_by_user_id, approval_date, reason) ON academic_exception TO r_coordinator;
GRANT USAGE ON ALL SEQUENCES IN SCHEMA public TO r_coordinator;

-- 9. r_instructor: own sections only (row-level security), grade entry only, minimal student data.
GRANT SELECT ON course, course_version, academic_term, course_section, section_meeting, classroom, section_instructor_assignment TO r_instructor;
GRANT SELECT (instructor_id, full_name, email) ON instructor TO r_instructor;
GRANT SELECT (student_id, full_name) ON student TO r_instructor;
GRANT SELECT ON registration TO r_instructor;
GRANT UPDATE (registration_status, final_grade) ON registration TO r_instructor;

ALTER TABLE registration ENABLE ROW LEVEL SECURITY;      -- owner (postgres) is exempt; other roles need a matching policy
DROP POLICY IF EXISTS p_registration_staff ON registration;
DROP POLICY IF EXISTS p_registration_instr_sel ON registration;
DROP POLICY IF EXISTS p_registration_instr_upd ON registration;
CREATE POLICY p_registration_staff ON registration TO r_admin, r_registrar, r_coordinator, r_advisor USING (true) WITH CHECK (true);
-- The application sets app.user_email after authenticating the instructor (JWT). NULL/unset => no rows.
CREATE POLICY p_registration_instr_sel ON registration FOR SELECT TO r_instructor USING (
  EXISTS (SELECT 1 FROM section_instructor_assignment a JOIN instructor i USING (instructor_id)
          WHERE a.section_id = registration.section_id AND i.email = current_setting('app.user_email', true)));
CREATE POLICY p_registration_instr_upd ON registration FOR UPDATE TO r_instructor USING (
  EXISTS (SELECT 1 FROM section_instructor_assignment a JOIN instructor i USING (instructor_id)
          WHERE a.section_id = registration.section_id AND i.email = current_setting('app.user_email', true)))
WITH CHECK (
  EXISTS (SELECT 1 FROM section_instructor_assignment a JOIN instructor i USING (instructor_id)
          WHERE a.section_id = registration.section_id AND i.email = current_setting('app.user_email', true)));
-- Instructors need to see the other tables the registration/section data points to only through the grants above;
-- the SELECT policy also needs to read section_instructor_assignment/instructor (granted above).

-- 9b. The instructor grant above is column-level (status, grade) because a grade is recorded by moving Enrolled -> Completed.
--     A column grant cannot say "only this transition", so an INVOKER-rights trigger limits instructors to exactly that move.
--     Superusers, r_admin and r_registrar members are exempt (they may withdraw/drop students, subject to validate_registration).
CREATE OR REPLACE FUNCTION fn_instructor_registration_guard() RETURNS trigger LANGUAGE plpgsql SET search_path = public, pg_temp AS $$
BEGIN
  IF to_regrole('r_instructor') IS NOT NULL AND pg_has_role(current_user,'r_instructor','member')
     AND NOT (COALESCE((SELECT rolsuper FROM pg_roles WHERE rolname=current_user),false)
              OR pg_has_role(current_user,'r_admin','member') OR pg_has_role(current_user,'r_registrar','member')) THEN
    IF NOT ((OLD.registration_status='Enrolled' AND NEW.registration_status IN ('Incomplete','Completed')) OR (OLD.registration_status='Incomplete' AND NEW.registration_status='Completed')) THEN
      RAISE EXCEPTION 'Instructors may only record or finalize a grade' USING ERRCODE='P0001', HINT='INSTRUCTOR_GRADE_ONLY';
    END IF;
  END IF;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION fn_instructor_registration_guard() FROM PUBLIC;
DROP TRIGGER IF EXISTS trg_a_instructor_guard ON registration;
CREATE TRIGGER trg_a_instructor_guard BEFORE UPDATE ON registration FOR EACH ROW EXECUTE FUNCTION fn_instructor_registration_guard();

-- 10. Future objects created by the owner are closed by default.
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON TABLES FROM PUBLIC;
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE ALL ON FUNCTIONS FROM PUBLIC;

-- 11. SELF-VERIFICATION (still inside the transaction). Any gap aborts the WHOLE deployment: nothing is committed.
DO $$
DECLARE
  c record; okv boolean; ok int := 0; bad text := '';
BEGIN
  FOR c IN SELECT * FROM (VALUES
    ('the six group roles exist',
     $e$ (SELECT count(*) FROM pg_roles WHERE rolname IN ('r_admin','r_registrar','r_coordinator','r_advisor','r_instructor','r_report')) = 6 $e$),
    ('group roles: NOLOGIN, no superuser/createdb/createrole/replication/bypassrls',
     $e$ NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname IN ('r_admin','r_registrar','r_coordinator','r_advisor','r_instructor','r_report') AND (rolcanlogin OR rolsuper OR rolcreatedb OR rolcreaterole OR rolreplication OR rolbypassrls)) $e$),
    ('group roles are members of no other role',
     $e$ NOT EXISTS (SELECT 1 FROM pg_auth_members m JOIN pg_roles r ON r.oid = m.member WHERE r.rolname IN ('r_admin','r_registrar','r_coordinator','r_advisor','r_instructor','r_report')) $e$),
    ('every group role has USAGE on schema public; PUBLIC cannot CREATE in it',
     $e$ NOT EXISTS (SELECT 1 FROM unnest(ARRAY['r_admin','r_registrar','r_coordinator','r_advisor','r_instructor','r_report']) r WHERE NOT has_schema_privilege(r,'public','USAGE')) AND NOT has_schema_privilege('public','public','CREATE') $e$),
    ('row-level security is ENABLED on public.registration',
     $e$ (SELECT relrowsecurity FROM pg_class WHERE oid = 'public.registration'::regclass) $e$),
    ('exactly three policies exist on public.registration',
     $e$ (SELECT count(*) FROM pg_policy WHERE polrelid = 'public.registration'::regclass) = 3 $e$),
    ('policy p_registration_staff: command ALL, roles admin/advisor/coordinator/registrar, USING true, WITH CHECK true',
     $e$ EXISTS (SELECT 1 FROM pg_policy p WHERE p.polrelid='public.registration'::regclass AND p.polname='p_registration_staff' AND p.polcmd='*'
           AND (SELECT array_agg(rolname::text ORDER BY rolname) FROM pg_roles WHERE oid = ANY(p.polroles)) = ARRAY['r_admin','r_advisor','r_coordinator','r_registrar']
           AND pg_get_expr(p.polqual,p.polrelid)='true' AND pg_get_expr(p.polwithcheck,p.polrelid)='true') $e$),
    ('policy p_registration_instr_sel: command SELECT, role r_instructor, filtered by app.user_email',
     $e$ EXISTS (SELECT 1 FROM pg_policy p WHERE p.polrelid='public.registration'::regclass AND p.polname='p_registration_instr_sel' AND p.polcmd='r'
           AND (SELECT array_agg(rolname::text) FROM pg_roles WHERE oid = ANY(p.polroles)) = ARRAY['r_instructor']
           AND pg_get_expr(p.polqual,p.polrelid) LIKE '%app.user_email%') $e$),
    ('policy p_registration_instr_upd: command UPDATE, role r_instructor, USING and WITH CHECK filtered by app.user_email',
     $e$ EXISTS (SELECT 1 FROM pg_policy p WHERE p.polrelid='public.registration'::regclass AND p.polname='p_registration_instr_upd' AND p.polcmd='w'
           AND (SELECT array_agg(rolname::text) FROM pg_roles WHERE oid = ANY(p.polroles)) = ARRAY['r_instructor']
           AND pg_get_expr(p.polqual,p.polrelid) LIKE '%app.user_email%' AND pg_get_expr(p.polwithcheck,p.polrelid) LIKE '%app.user_email%') $e$),
    ('trigger trg_a_instructor_guard exists and is enabled on registration',
     $e$ EXISTS (SELECT 1 FROM pg_trigger WHERE tgrelid='public.registration'::regclass AND tgname='trg_a_instructor_guard' AND tgenabled='O' AND NOT tgisinternal) $e$),
    ('the instructor guard function is SECURITY INVOKER with a pinned search_path',
     $e$ EXISTS (SELECT 1 FROM pg_proc WHERE oid='public.fn_instructor_registration_guard()'::regprocedure AND NOT prosecdef AND proconfig::text LIKE '%search_path=public%') $e$),
    ('every other trigger function is SECURITY DEFINER with a pinned search_path',
     $e$ NOT EXISTS (SELECT 1 FROM pg_proc p WHERE p.pronamespace='public'::regnamespace AND p.prorettype='trigger'::regtype AND p.proname<>'fn_instructor_registration_guard' AND NOT (p.prosecdef AND p.proconfig::text LIKE '%search_path=public%')) $e$),
    ('fn_register_bundle is SECURITY DEFINER; EXECUTE on fn_register only for registrar and admin (not advisor, not PUBLIC)',
     $e$ (SELECT prosecdef FROM pg_proc WHERE oid='public.fn_register_bundle(bigint,bigint[])'::regprocedure)
         AND has_function_privilege('r_registrar','public.fn_register(bigint,bigint)','EXECUTE') AND has_function_privilege('r_admin','public.fn_register(bigint,bigint)','EXECUTE')
         AND NOT has_function_privilege('r_advisor','public.fn_register(bigint,bigint)','EXECUTE') AND NOT has_function_privilege('public','public.fn_register(bigint,bigint)','EXECUTE') $e$),
    ('PUBLIC holds no privilege on any table, view or sequence in public, and no application function (extension functions excepted) is executable by PUBLIC',
     $e$ NOT EXISTS (SELECT 1 FROM pg_class c, aclexplode(c.relacl) a WHERE c.relnamespace='public'::regnamespace AND c.relkind IN ('r','v','S','p') AND a.grantee = 0)
         AND NOT EXISTS (SELECT 1 FROM pg_proc p WHERE p.pronamespace='public'::regnamespace AND NOT EXISTS (SELECT 1 FROM pg_depend d WHERE d.classid='pg_proc'::regclass AND d.objid=p.oid AND d.deptype='e')
               AND (p.proacl IS NULL OR EXISTS (SELECT 1 FROM aclexplode(p.proacl) a WHERE a.grantee = 0))) $e$),
    ('r_report: aggregate access only',
     $e$ has_table_privilege('r_report','public.v_management_term_enrolments','SELECT')
          AND NOT has_any_column_privilege('r_report','public.registration','SELECT')
          AND NOT has_any_column_privilege('r_report','public.student','SELECT')
          AND NOT has_any_column_privilege('r_report','public.academic_exception','SELECT')
          AND NOT has_table_privilege('r_report','public.audit_log','SELECT') $e$),
    ('r_registrar: UPDATE only (registration_status, final_grade) on registration; no INSERT/DELETE there; cannot change a student''s admission curriculum; no audit_log',
     $e$ has_column_privilege('r_registrar','public.registration','registration_status','UPDATE') AND has_column_privilege('r_registrar','public.registration','final_grade','UPDATE')
         AND NOT has_column_privilege('r_registrar','public.registration','student_id','UPDATE') AND NOT has_column_privilege('r_registrar','public.registration','section_id','UPDATE')
         AND NOT has_any_column_privilege('r_registrar','public.registration','INSERT') AND NOT has_table_privilege('r_registrar','public.registration','DELETE')
         AND NOT has_column_privilege('r_registrar','public.student','admission_curriculum_id','UPDATE') AND NOT has_table_privilege('r_registrar','public.audit_log','SELECT') $e$),
    ('r_instructor: UPDATE only (registration_status, final_grade); no student e-mail; cannot create exceptions',
     $e$ has_column_privilege('r_instructor','public.registration','registration_status','UPDATE') AND has_column_privilege('r_instructor','public.registration','final_grade','UPDATE')
         AND NOT has_column_privilege('r_instructor','public.registration','student_id','UPDATE') AND NOT has_column_privilege('r_instructor','public.student','email','SELECT')
         AND NOT has_any_column_privilege('r_instructor','public.academic_exception','INSERT') $e$),
    ('r_advisor: may request (INSERT) but not decide (UPDATE) exceptions; r_coordinator: may add courses, may not delete students or write registrations',
     $e$ has_any_column_privilege('r_advisor','public.academic_exception','INSERT') AND NOT has_any_column_privilege('r_advisor','public.academic_exception','UPDATE')
         AND has_table_privilege('r_coordinator','public.course','INSERT') AND NOT has_table_privilege('r_coordinator','public.student','DELETE')
         AND NOT has_any_column_privilege('r_coordinator','public.registration','UPDATE') $e$),
    ('r_admin: reads audit_log but cannot INSERT/UPDATE/DELETE/TRUNCATE it (append-only)',
     $e$ has_table_privilege('r_admin','public.audit_log','SELECT') AND NOT has_table_privilege('r_admin','public.audit_log','INSERT') AND NOT has_table_privilege('r_admin','public.audit_log','UPDATE')
         AND NOT has_table_privilege('r_admin','public.audit_log','DELETE') AND NOT has_table_privilege('r_admin','public.audit_log','TRUNCATE') $e$)
  ) AS t(descr, expr) LOOP
    EXECUTE 'SELECT coalesce((' || c.expr || '), false)' INTO okv;
    IF okv THEN ok := ok + 1; ELSE bad := bad || E'\n  - ' || c.descr; END IF;
  END LOOP;
  IF bad <> '' THEN
    RAISE EXCEPTION E'05_roles_and_security.sql: self-verification FAILED in database "%"; the deployment is rolled back and nothing was applied. Failed checks:%', current_database(), bad;
  END IF;
  RAISE NOTICE '05_roles_and_security.sql: self-verification passed (% checks) in database "%"; committing.', ok, current_database();
END $$;

COMMIT;
