-- Database roles, least-privilege GRANTs, row-level security.   Run AFTER 01_schema.sql and 02_seed.sql, as the table owner (postgres).
-- Idempotent: safe to re-run. Does not drop anything.
-- Model: NOLOGIN "group" roles = job functions. Create real login roles per person/service account and GRANT a group role to them, e.g.
--        CREATE ROLE svc_registration LOGIN PASSWORD '...'; GRANT r_registrar TO svc_registration;
-- Students never get database logins: students are served only through the application/API (see bonus design).

DO $$
DECLARE r text;
BEGIN
  FOREACH r IN ARRAY ARRAY['r_admin','r_registrar','r_coordinator','r_advisor','r_instructor','r_report'] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname=r) THEN EXECUTE format('CREATE ROLE %I NOLOGIN', r); END IF;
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
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA public FROM PUBLIC;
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

-- Audit must record the real login (session_user), not the definer (owner).
CREATE OR REPLACE FUNCTION fn_audit() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public, pg_temp AS $$
DECLARE v_id bigint;
BEGIN
  v_id := (to_jsonb(COALESCE(NEW,OLD)) ->> TG_ARGV[0])::bigint;
  INSERT INTO audit_log(table_name,record_id,action,changed_by,old_data,new_data)
  VALUES (TG_TABLE_NAME, v_id, TG_OP, session_user, CASE WHEN TG_OP<>'INSERT' THEN to_jsonb(OLD) END, CASE WHEN TG_OP<>'DELETE' THEN to_jsonb(NEW) END);
  RETURN NULL;
END $$;
REVOKE ALL ON FUNCTION fn_audit() FROM PUBLIC;

-- 3. Read helpers (invoker rights: caller must be able to read the underlying tables).
GRANT EXECUTE ON FUNCTION fn_as_of(), grade_rank(varchar), fn_has_waiver(bigint,integer,integer,text),
      student_has_satisfied_course(bigint,integer,varchar), fn_check_eligibility(bigint,bigint,bigint,boolean)
  TO r_admin, r_registrar, r_coordinator, r_advisor, r_report;
GRANT EXECUTE ON FUNCTION fn_register(bigint,bigint), fn_register_bundle(bigint,bigint[]) TO r_admin, r_registrar;

-- 4. r_admin: full control (break-glass / DBA delegate).
GRANT ALL ON ALL TABLES IN SCHEMA public TO r_admin;
GRANT ALL ON ALL SEQUENCES IN SCHEMA public TO r_admin;
GRANT SELECT ON audit_log TO r_admin;
-- The audit trail is append-only for every role: it is written only by the definer trigger fn_audit().
REVOKE INSERT, UPDATE, DELETE, TRUNCATE ON audit_log FROM r_admin;

-- 5. r_report (management/analytics): read-only, no personal contact data, no audit trail, no accounts.
GRANT SELECT ON academic_program, curriculum_version, curriculum_requirement, program_elective_category, elective_category_course,
      course, course_version, course_prerequisite, course_corequisite, prerequisite_alternative_group, prerequisite_alternative,
      course_equivalency, academic_term, course_section, section_meeting, classroom, course_offering_availability,
      registration, student_curriculum_assignment, section_instructor_assignment, academic_exception TO r_report;
GRANT SELECT (student_id, program_id, admission_date, academic_status) ON student TO r_report;
GRANT SELECT (instructor_id, department) ON instructor TO r_report;
GRANT SELECT ON v_active_enrollment_counts, v_course_term_section_status, v_student_current_curriculum TO r_report;

-- 6. r_advisor: read academic data, request (not approve) exceptions.
GRANT SELECT ON academic_program, curriculum_version, curriculum_requirement, program_elective_category, elective_category_course,
      course, course_version, course_prerequisite, course_corequisite, prerequisite_alternative_group, prerequisite_alternative,
      course_equivalency, academic_term, course_section, section_meeting, classroom, course_offering_availability,
      registration, student, student_curriculum_assignment, section_instructor_assignment, instructor, academic_exception TO r_advisor;
GRANT SELECT (academic_user_id, full_name, user_role) ON academic_user TO r_advisor;
GRANT SELECT ON v_active_enrollment_counts, v_course_term_section_status, v_student_current_curriculum, v_registration_eligibility TO r_advisor;
GRANT INSERT (student_id, course_version_id, exception_type, term_id, reason) ON academic_exception TO r_advisor;   -- status defaults to Pending
GRANT USAGE ON SEQUENCE academic_exception_exception_id_seq TO r_advisor;

-- 7. r_registrar: student records, registrations, curriculum assignment, exception decisions. No deletes (history is preserved).
GRANT SELECT ON ALL TABLES IN SCHEMA public TO r_registrar;
REVOKE SELECT ON audit_log FROM r_registrar;
GRANT SELECT ON v_active_enrollment_counts, v_course_term_section_status, v_student_current_curriculum, v_registration_eligibility TO r_registrar;
-- Column-level, least privilege (see Documentation/Problems_Faced.pdf P11): a registrar can maintain student records and finish/close registrations,
-- but can NOT rewrite the identity of a registration (student_id, section_id), cannot create registrations except through fn_register(_bundle)
-- (which runs every eligibility rule), and cannot edit the program or admission date of a student.
GRANT INSERT ON student TO r_registrar;
GRANT UPDATE (full_name, email, academic_status) ON student TO r_registrar;
GRANT INSERT ON student_curriculum_assignment TO r_registrar;
GRANT UPDATE (end_date) ON student_curriculum_assignment TO r_registrar;
GRANT UPDATE (registration_status, final_grade) ON registration TO r_registrar;
GRANT INSERT ON academic_exception TO r_registrar;
GRANT UPDATE (approval_status, approved_by_user_id, approval_date, reason) ON academic_exception TO r_registrar;
GRANT USAGE ON SEQUENCE student_student_id_seq, student_curriculum_assignment_assignment_id_seq,
      academic_exception_exception_id_seq TO r_registrar;   -- registrations are created by fn_register_bundle (definer), no direct sequence use

-- 8. r_coordinator: curriculum, catalog rules, scheduling, exception decisions.
GRANT SELECT ON ALL TABLES IN SCHEMA public TO r_coordinator;
REVOKE SELECT ON audit_log FROM r_coordinator;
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
CREATE POLICY p_registration_staff ON registration TO r_admin, r_registrar, r_coordinator, r_advisor, r_report USING (true) WITH CHECK (true);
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
    IF NOT (OLD.registration_status='Enrolled' AND NEW.registration_status='Completed') THEN
      RAISE EXCEPTION 'Instructors may only record a final grade (Enrolled -> Completed)' USING ERRCODE='P0001', HINT='INSTRUCTOR_GRADE_ONLY';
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
