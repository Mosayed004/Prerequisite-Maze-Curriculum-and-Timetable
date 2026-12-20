-- Permission tests for 05_roles_and_security.sql. Run as the owner (postgres) after 01, 02, 05. Self-contained and rolled back.
SET app.as_of = '2026-12-12';
RESET app.user_email;   -- tests must not depend on a value left over in this session (R21 expects it to be unset)

-- ======================================================================
-- PREFLIGHT. These tests switch into each role with SET ROLE. That is only possible for a superuser, or for a session that is a
-- member of the role WITH SET OPTION; and the roles must have the grants/policies created by 05_roles_and_security.sql.
-- If any precondition is missing the tests cannot be meaningful (denial tests would "pass" for the wrong reason), so we STOP here
-- with the exact reason instead of printing a misleading pass/fail count.
-- ======================================================================
DO $$
DECLARE r text; bad text := ''; v_super boolean; n int;
BEGIN
  SELECT rolsuper INTO v_super FROM pg_roles WHERE rolname = current_user;
  FOREACH r IN ARRAY ARRAY['r_admin','r_registrar','r_coordinator','r_advisor','r_instructor','r_report'] LOOP
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r) THEN
      bad := bad || format(E'\n  - role %s does not exist: run 05_roles_and_security.sql first', r); CONTINUE;
    END IF;
    BEGIN
      EXECUTE format('SET LOCAL ROLE %I', r); EXECUTE 'RESET ROLE';
    EXCEPTION WHEN OTHERS THEN
      bad := bad || format(E'\n  - this session may not SET ROLE %s (%s)', r, SQLERRM);
    END;
    IF NOT has_schema_privilege(r, 'public', 'USAGE') THEN
      bad := bad || format(E'\n  - role %s has no USAGE on schema public: re-run 05_roles_and_security.sql completely', r);
    END IF;
  END LOOP;
  IF to_regclass('public.registration') IS NULL THEN
    bad := bad || E'\n  - table registration is missing: run 01_schema.sql and 02_seed.sql first';
  ELSE
    IF NOT (SELECT relrowsecurity FROM pg_class WHERE oid = 'public.registration'::regclass) THEN
      bad := bad || E'\n  - row-level security is not enabled on registration: 05_roles_and_security.sql stopped before its end; re-run it completely';
    END IF;
    SELECT count(*) INTO n FROM pg_policies WHERE schemaname='public' AND tablename='registration';
    IF n < 3 THEN bad := bad || format(E'\n  - only %s of 3 row-level-security policies exist on registration: re-run 05_roles_and_security.sql completely', n); END IF;
    IF (SELECT array_agg(polname::text ORDER BY polname) FROM pg_policy WHERE polrelid='public.registration'::regclass) IS DISTINCT FROM ARRAY['p_registration_instr_sel','p_registration_instr_upd','p_registration_staff'] THEN
      bad := bad || E'\n  - the policies on registration are not exactly p_registration_staff / p_registration_instr_sel / p_registration_instr_upd: re-run 05_roles_and_security.sql completely';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname IN ('r_admin','r_registrar','r_coordinator','r_advisor','r_instructor','r_report') AND (rolbypassrls OR rolsuper OR rolcanlogin)) THEN
      bad := bad || E'\n  - a group role has BYPASSRLS, SUPERUSER or LOGIN: re-run 05_roles_and_security.sql (it restores the intended attributes)';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_trigger WHERE tgrelid='public.registration'::regclass AND tgname='trg_a_instructor_guard') THEN
      bad := bad || E'\n  - trigger trg_a_instructor_guard is missing: re-run 05_roles_and_security.sql completely';
    END IF;
  END IF;
  IF bad <> '' THEN
    RAISE EXCEPTION E'06_role_tests.sql cannot run meaningfully. session_user=%, current_user=%, superuser=%.%\nFix: run this script as a superuser (e.g. postgres) with no connection-level role, or as an owner that 05_roles_and_security.sql could grant SET membership to.',
      session_user, current_user, v_super, bad;
  END IF;
  RAISE NOTICE 'preflight ok: session_user=%, superuser=%, server %', session_user, v_super, current_setting('server_version');
END $$;

BEGIN;
CREATE TEMP TABLE results(seq serial, test_id text, purpose text, expected text, actual text, detail text);

-- as_role: run ONE statement under SET LOCAL ROLE <role>; optional app.user_email; always rolled back.
-- kind 'q' => statement is a SELECT returning one text value; kind 'd' => DML (returns 'OK' or rowcount)
-- can_set: SET LOCAL ROLE in its own block, so a role-switch failure is a SETUP error and never looks like a denial of the tested statement.
CREATE FUNCTION pg_temp.can_set(p_role text) RETURNS boolean LANGUAGE plpgsql AS $$
BEGIN
  BEGIN
    EXECUTE format('SET LOCAL ROLE %I', p_role); EXECUTE 'RESET ROLE'; RETURN true;
  EXCEPTION WHEN OTHERS THEN
    PERFORM set_config('tst.last_msg', 'SETUP: cannot SET ROLE '||p_role||': '||SQLERRM, false); RETURN false;
  END;
END $$;
CREATE FUNCTION pg_temp.as_role(p_role text, p_sql text, p_kind text DEFAULT 'q', p_email text DEFAULT NULL) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text; n bigint;
BEGIN
  IF NOT pg_temp.can_set(p_role) THEN RETURN 'SETUP ERROR: cannot SET ROLE '||p_role; END IF;
  BEGIN
    EXECUTE format('SET LOCAL ROLE %I', p_role);
    IF p_email IS NOT NULL THEN PERFORM set_config('app.user_email', p_email, true); END IF;
    IF p_kind='q' THEN EXECUTE p_sql INTO v; ELSE EXECUTE p_sql; GET DIAGNOSTICS n = ROW_COUNT; v := 'rows='||n; END IF;
    RAISE EXCEPTION USING ERRCODE='ZZ001', MESSAGE=COALESCE(v,'<null>');
  EXCEPTION WHEN SQLSTATE 'ZZ001' THEN RETURN SQLERRM;
            WHEN OTHERS THEN PERFORM set_config('tst.last_msg', SQLERRM, false); RETURN 'ERR '||SQLSTATE;
  END;
END $$;
CREATE FUNCTION pg_temp.rec(p_id text, p_purpose text, p_expected text, p_actual text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO results(test_id,purpose,expected,actual,detail) VALUES (p_id,p_purpose,p_expected,p_actual,NULLIF(current_setting('tst.last_msg',true),''));
  PERFORM set_config('tst.last_msg','',false);
END $$;

-- temp open CS310 section (cap 10) with one meeting in LAB1; returns id as text. Used by the move scenarios (all rolled back).
CREATE FUNCTION pg_temp.mk_sec(d text, t1 text, t2 text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE id bigint;
BEGIN
  INSERT INTO course_section(course_version_id,term_id,section_number,capacity,section_status) VALUES (10,5,'9',10,'Planned') RETURNING section_id INTO id;
  INSERT INTO section_meeting(section_id,classroom_id,day_of_week,start_time,end_time) VALUES (id,4,d,t1::time,t2::time);
  INSERT INTO section_instructor_assignment(section_id,instructor_id,teaching_role) VALUES (id,8,'Lecturer');
  UPDATE course_section SET section_status='Open' WHERE section_id=id;
  RETURN id::text;
END $$;
-- move(kind, role): prepares data as owner, runs ONE statement under SET LOCAL ROLE, returns 'ALLOWED' or 'BLOCKED <sqlstate> <hint>'; always rolled back.
CREATE FUNCTION pg_temp.move(p_kind text, p_role text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text; h text;
BEGIN
  IF NOT pg_temp.can_set(p_role) THEN RETURN 'SETUP ERROR: cannot SET ROLE '||p_role; END IF;
  BEGIN
    IF p_kind='student_change' THEN PERFORM fn_register(17,22); EXECUTE format('SET LOCAL ROLE %I',p_role); UPDATE registration SET student_id=3 WHERE student_id=17 AND section_id=22;
    ELSIF p_kind='section_change' THEN EXECUTE format('SET LOCAL ROLE %I',p_role); UPDATE registration SET section_id=15 WHERE student_id=2 AND section_id=21;
    ELSIF p_kind='to_full' THEN EXECUTE format('SET LOCAL ROLE %I',p_role); UPDATE registration SET section_id=14 WHERE student_id=2 AND section_id=21;
    ELSIF p_kind='to_unmet_prereq' THEN EXECUTE format('SET LOCAL ROLE %I',p_role); UPDATE registration SET section_id=15 WHERE student_id=2 AND section_id=21;
    ELSIF p_kind='to_conflict' THEN PERFORM fn_register(17,21); PERFORM fn_register(17,22); v:=pg_temp.mk_sec('Wednesday','11:30','12:00');
      EXECUTE format('SET LOCAL ROLE %I',p_role); EXECUTE format('UPDATE registration SET section_id=%s WHERE student_id=17 AND section_id=22',v);
    ELSIF p_kind='completed_student' THEN EXECUTE format('SET LOCAL ROLE %I',p_role); UPDATE registration SET student_id=15 WHERE student_id=1 AND section_id=1;
    ELSIF p_kind='completed_section' THEN EXECUTE format('SET LOCAL ROLE %I',p_role); UPDATE registration SET section_id=2 WHERE student_id=1 AND section_id=1;
    ELSIF p_kind='dropped_section' THEN PERFORM fn_register(17,22); UPDATE registration SET registration_status='Dropped' WHERE student_id=17 AND section_id=22; v:=pg_temp.mk_sec('Friday','09:00','10:30');
      EXECUTE format('SET LOCAL ROLE %I',p_role); EXECUTE format('UPDATE registration SET section_id=%s WHERE student_id=17 AND section_id=22',v);
    ELSIF p_kind='legit_move' THEN PERFORM fn_register(17,22); v:=pg_temp.mk_sec('Friday','09:00','10:30');
      EXECUTE format('SET LOCAL ROLE %I',p_role); EXECUTE format('UPDATE registration SET section_id=%s WHERE student_id=17 AND section_id=22',v);
    ELSIF p_kind='legit_grade_drop' THEN EXECUTE format('SET LOCAL ROLE %I',p_role);
      UPDATE registration SET registration_status='Completed', final_grade='B' WHERE student_id=1 AND section_id=16;
      UPDATE registration SET registration_status='Dropped' WHERE student_id=2 AND section_id=21;
    ELSIF p_kind='legit_transfer' THEN PERFORM fn_register(17,22); v:=pg_temp.mk_sec('Friday','09:00','10:30');
      EXECUTE format('SET LOCAL ROLE %I',p_role); UPDATE registration SET registration_status='Dropped' WHERE student_id=17 AND section_id=22;
      IF (SELECT outcome FROM fn_register(17, v::bigint)) <> 'REGISTERED' THEN RAISE EXCEPTION 'transfer failed'; END IF;
    ELSIF p_kind='insert_completed' THEN EXECUTE format('SET LOCAL ROLE %I',p_role);
      INSERT INTO registration(student_id,section_id,registration_status,final_grade) VALUES (15,1,'Completed','A');
    END IF;
    RAISE EXCEPTION USING ERRCODE='ZZ001', MESSAGE='ALLOWED';
  EXCEPTION WHEN SQLSTATE 'ZZ001' THEN RETURN SQLERRM;
            WHEN OTHERS THEN GET STACKED DIAGNOSTICS h = PG_EXCEPTION_HINT; PERFORM set_config('tst.last_msg', SQLERRM, false); RETURN 'BLOCKED '||SQLSTATE||COALESCE(' '||NULLIF(h,''),'');
  END;
END $$;

-- structure
SELECT pg_temp.rec('R01','Six job-function roles exist and cannot log in','6',(SELECT count(*)::text FROM pg_roles WHERE rolname IN ('r_admin','r_registrar','r_coordinator','r_advisor','r_instructor','r_report') AND NOT rolcanlogin));
SELECT pg_temp.rec('R02','PUBLIC has no privileges on any table','0',(SELECT count(*)::text FROM pg_class c, aclexplode(c.relacl) a WHERE c.relnamespace='public'::regnamespace AND c.relkind IN ('r','v','p') AND a.grantee=0));
SELECT pg_temp.rec('R03','RLS enabled on registration','true',(SELECT relrowsecurity::text FROM pg_class WHERE oid='public.registration'::regclass));

-- r_report
SELECT pg_temp.rec('R10','report: may read term enrollment aggregates','7',pg_temp.as_role('r_report','SELECT sum(enrolled_count)::text FROM v_management_term_enrolments'));
SELECT pg_temp.rec('R11','report: may NOT read student e-mail','ERR 42501',pg_temp.as_role('r_report','SELECT count(email)::text FROM student'));
SELECT pg_temp.rec('R12','report: may NOT read audit_log','ERR 42501',pg_temp.as_role('r_report','SELECT count(*)::text FROM audit_log'));
SELECT pg_temp.rec('R13','report: may NOT write','ERR 42501',pg_temp.as_role('r_report',$q$INSERT INTO classroom(building,room_number,capacity) VALUES ('X','1',10)$q$,'d'));
SELECT pg_temp.rec('R14','report: may not read individual grades','ERR 42501',pg_temp.as_role('r_report','SELECT final_grade FROM registration LIMIT 1'));

-- r_instructor
SELECT pg_temp.rec('R20','instructor (i3, assigned to sections 12,17,21,23): sees registrations of own sections only (none exist yet for 23)','12,17,21',
  pg_temp.as_role('r_instructor','SELECT string_agg(DISTINCT section_id::text, '','' ORDER BY section_id::text) FROM registration','q','i3@uni.example'));
SELECT pg_temp.rec('R21','instructor with no app.user_email sees nothing','0',pg_temp.as_role('r_instructor','SELECT count(*)::text FROM registration'));
SELECT pg_temp.rec('R22','instructor may grade own section (student 4, section 17)','rows=1',
  pg_temp.as_role('r_instructor',$q$UPDATE registration SET registration_status='Completed', final_grade='B' WHERE student_id=4 AND section_id=17$q$,'d','i3@uni.example'));
SELECT pg_temp.rec('R23','instructor may NOT grade a section that is not theirs (RLS hides row)','rows=0',
  pg_temp.as_role('r_instructor',$q$UPDATE registration SET registration_status='Completed', final_grade='A' WHERE student_id=1 AND section_id=14$q$,'d','i3@uni.example'));
SELECT pg_temp.rec('R24','instructor may NOT change registration student/section columns','ERR 42501',
  pg_temp.as_role('r_instructor',$q$UPDATE registration SET section_id=21 WHERE student_id=4 AND section_id=17$q$,'d','i3@uni.example'));
SELECT pg_temp.rec('R25','instructor may NOT read student e-mail','ERR 42501',pg_temp.as_role('r_instructor','SELECT count(email)::text FROM student'));
SELECT pg_temp.rec('R26','instructor may NOT create exceptions','ERR 42501',
  pg_temp.as_role('r_instructor',$q$INSERT INTO academic_exception(student_id,course_version_id,exception_type) VALUES (1,10,'Prerequisite Waiver')$q$,'d','i3@uni.example'));

-- r_advisor
SELECT pg_temp.rec('R30','advisor may request an exception (status defaults to Pending)','rows=1',
  pg_temp.as_role('r_advisor',$q$INSERT INTO academic_exception(student_id,course_version_id,exception_type,term_id,reason) VALUES (8,10,'Prerequisite Waiver',5,'advisor request')$q$,'d'));
SELECT pg_temp.rec('R31','advisor may NOT insert an already-Approved exception','ERR 42501',
  pg_temp.as_role('r_advisor',$q$INSERT INTO academic_exception(student_id,course_version_id,exception_type,approval_status,approved_by_user_id,approval_date,reason) VALUES (8,10,'Prerequisite Waiver','Approved',3,'2026-12-12','x')$q$,'d'));
SELECT pg_temp.rec('R32','advisor may NOT update/approve exceptions','ERR 42501',
  pg_temp.as_role('r_advisor',$q$UPDATE academic_exception SET approval_status='Approved' WHERE exception_id=3$q$,'d'));
SELECT pg_temp.rec('R33','advisor may NOT register students','ERR 42501',pg_temp.as_role('r_advisor','SELECT outcome FROM fn_register(17,22)'));
SELECT pg_temp.rec('R34','advisor sees user name/role but not account e-mail','ERR 42501',pg_temp.as_role('r_advisor','SELECT count(email)::text FROM academic_user'));

-- r_registrar
SELECT pg_temp.rec('R40','registrar registers an eligible student through fn_register','REGISTERED',pg_temp.as_role('r_registrar','SELECT outcome FROM fn_register(17,22)'));
SELECT pg_temp.rec('R41','registrar request still obeys business rules (missing prerequisite)','PREREQ_MISSING',pg_temp.as_role('r_registrar','SELECT outcome FROM fn_register(3,22)'));
SELECT pg_temp.rec('R42','registrar may NOT delete registrations (history preserved)','ERR 42501',pg_temp.as_role('r_registrar','DELETE FROM registration WHERE registration_id=1','d'));
SELECT pg_temp.rec('R43','registrar may NOT read audit_log','ERR 42501',pg_temp.as_role('r_registrar','SELECT count(*)::text FROM audit_log'));
SELECT pg_temp.rec('R44','registrar may NOT edit catalog rules','ERR 42501',
  pg_temp.as_role('r_registrar',$q$INSERT INTO course_prerequisite(target_course_version_id,required_course_version_id) VALUES (12,1)$q$,'d'));
SELECT pg_temp.rec('R45','registrar may decide an exception (approver id must still be an eligible user)','rows=1',
  pg_temp.as_role('r_registrar',$q$UPDATE academic_exception SET approval_status='Approved',approved_by_user_id=2,approval_date='2026-12-12',reason='ok' WHERE exception_id=3$q$,'d'));
SELECT pg_temp.rec('R46','registrar naming an instructor-role user as approver is still blocked by trigger','ERR P0001',
  pg_temp.as_role('r_registrar',$q$UPDATE academic_exception SET approval_status='Approved',approved_by_user_id=4,approval_date='2026-12-12',reason='ok' WHERE exception_id=3$q$,'d'));

-- r_coordinator
SELECT pg_temp.rec('R47','registrar may NOT rewrite student_id on an existing registration','ERR 42501',
  pg_temp.as_role('r_registrar',$q$UPDATE registration SET student_id=18 WHERE registration_id=1$q$,'d'));
SELECT pg_temp.rec('R48','registrar may NOT rewrite section_id on an existing registration','ERR 42501',
  pg_temp.as_role('r_registrar',$q$UPDATE registration SET section_id=21 WHERE registration_id=1$q$,'d'));

-- r_coordinator
SELECT pg_temp.rec('R50','coordinator may add a course','rows=1',pg_temp.as_role('r_coordinator',$q$INSERT INTO course(course_code) VALUES ('CS999')$q$,'d'));
SELECT pg_temp.rec('R51','coordinator may NOT delete students','ERR 42501',pg_temp.as_role('r_coordinator','DELETE FROM student WHERE student_id=17','d'));
SELECT pg_temp.rec('R52','coordinator may NOT write registrations','ERR 42501',
  pg_temp.as_role('r_coordinator',$q$UPDATE registration SET final_grade='A' WHERE registration_id=1$q$,'d'));
SELECT pg_temp.rec('R53','coordinator may approve an exception','rows=1',
  pg_temp.as_role('r_coordinator',$q$UPDATE academic_exception SET approval_status='Approved',approved_by_user_id=3,approval_date='2026-12-12',reason='ok' WHERE exception_id=3$q$,'d'));

-- r_admin and audit
SELECT pg_temp.rec('R60','admin may read the audit trail','true',pg_temp.as_role('r_admin','SELECT (count(*)>0)::text FROM audit_log'));
SELECT pg_temp.rec('R64','audit_log is append-only even for admin (no UPDATE)','ERR 42501',pg_temp.as_role('r_admin',$q$UPDATE audit_log SET changed_by='x' WHERE audit_id=1$q$,'d'));
SELECT pg_temp.rec('R65','audit_log is append-only even for admin (no DELETE)','ERR 42501',pg_temp.as_role('r_admin','DELETE FROM audit_log','d'));
SELECT pg_temp.rec('R61','trigger-written audit row survives a low-privilege caller (definer trigger)','true',
  (SELECT (pg_temp.as_role('r_registrar',$q$UPDATE academic_exception SET approval_status='Approved',approved_by_user_id=2,approval_date='2026-12-12',reason='ok' WHERE exception_id=3$q$,'d')='rows=1')::text));
SELECT pg_temp.rec('R62','PUBLIC cannot execute fn_register','false',(SELECT has_function_privilege('public','fn_register(bigint,bigint)','EXECUTE')::text));
SELECT pg_temp.rec('R63','All trigger functions except the instructor guard are SECURITY DEFINER with pinned search_path','0',
  (SELECT count(*)::text FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
   WHERE n.nspname='public' AND p.prorettype='trigger'::regtype AND p.proname<>'fn_instructor_registration_guard'
     AND NOT (p.prosecdef AND p.proconfig::text LIKE '%search_path=public%')));


-- ---- regression: registration identity / "move an Enrolled registration" bypass (see Documentation/Problems_Faced.pdf P11) ----
SELECT pg_temp.rec('R63b','The instructor guard is the one deliberate SECURITY INVOKER trigger function (it needs the caller identity) and has a pinned search_path','false,true',
  (SELECT p.prosecdef::text||','||(p.proconfig::text LIKE '%search_path=public%')::text FROM pg_proc p WHERE p.pronamespace='public'::regnamespace AND p.proname='fn_instructor_registration_guard'));
SELECT pg_temp.rec('R70','registrar can NOT change the student of a registration (privilege)','BLOCKED 42501',pg_temp.move('student_change','r_registrar'));
SELECT pg_temp.rec('R71','registrar can NOT change the section of an active registration (privilege)','BLOCKED 42501',pg_temp.move('section_change','r_registrar'));
SELECT pg_temp.rec('R72','registrar can NOT rewrite a Completed transcript row (privilege)','BLOCKED 42501',pg_temp.move('completed_student','r_registrar'));
SELECT pg_temp.rec('R73','Admin cannot rewrite the registration identity (student_change)','BLOCKED 42501',pg_temp.move('student_change','r_admin'));
SELECT pg_temp.rec('R74','Admin cannot rewrite the registration identity (to_full)','BLOCKED 42501',pg_temp.move('to_full','r_admin'));
SELECT pg_temp.rec('R75','Admin cannot rewrite the registration identity (to_unmet_prereq)','BLOCKED 42501',pg_temp.move('to_unmet_prereq','r_admin'));
SELECT pg_temp.rec('R76','Admin cannot rewrite the registration identity (to_conflict)','BLOCKED 42501',pg_temp.move('to_conflict','r_admin'));
SELECT pg_temp.rec('R77','owner/superuser session: a Completed row cannot be moved to another section','BLOCKED P0001 REGISTRATION_IDENTITY_IMMUTABLE',pg_temp.move('completed_section',session_user));
SELECT pg_temp.rec('R78','owner/superuser session: a Completed row cannot be given to another student','BLOCKED P0001 REGISTRATION_IDENTITY_IMMUTABLE',pg_temp.move('completed_student',session_user));
SELECT pg_temp.rec('R79','Admin cannot rewrite the registration identity (dropped_section)','BLOCKED 42501',pg_temp.move('dropped_section','r_admin'));
SELECT pg_temp.rec('R80','Admin cannot rewrite the registration identity (legit_move)','BLOCKED 42501',pg_temp.move('legit_move','r_admin'));
SELECT pg_temp.rec('R81','registrar legitimate work still allowed: grade one registration, drop another','ALLOWED',pg_temp.move('legit_grade_drop','r_registrar'));
SELECT pg_temp.rec('R82','registrar transfer = drop + fn_register of the other section still works','ALLOWED',pg_temp.move('legit_transfer','r_registrar'));
SELECT pg_temp.rec('R83','registrar can NOT insert a registration directly (e.g. a Completed grade row); only fn_register creates them','BLOCKED 42501',pg_temp.move('insert_completed','r_registrar'));
SELECT pg_temp.rec('R84','Registrar cannot change admission curriculum','ERR 42501',pg_temp.as_role('r_registrar','UPDATE student SET admission_curriculum_id=3 WHERE student_id=17','d'));
SELECT pg_temp.rec('R85','registrar can still update a student''s academic status','rows=1',pg_temp.as_role('r_registrar',$q$UPDATE student SET academic_status='On Leave' WHERE student_id=17$q$,'d'));
SELECT pg_temp.rec('R86','Reporting role cannot read individual exceptions','ERR 42501',pg_temp.as_role('r_report','SELECT reason FROM academic_exception LIMIT 1'));
SELECT pg_temp.rec('R87','Admin lacks TRUNCATE privilege on Registration','false',(SELECT has_table_privilege('r_admin','registration','TRUNCATE')::text));

SELECT pg_temp.rec('R88','instructor may NOT withdraw a student (only Enrolled -> Completed with a grade)','ERR P0001',
  pg_temp.as_role('r_instructor',$q$UPDATE registration SET registration_status='Withdrawn' WHERE student_id=4 AND section_id=17$q$,'d','i3@uni.example'));
SELECT pg_temp.rec('R89','instructor may NOT drop a student','ERR P0001',
  pg_temp.as_role('r_instructor',$q$UPDATE registration SET registration_status='Dropped' WHERE student_id=4 AND section_id=17$q$,'d','i3@uni.example'));
SELECT pg_temp.rec('R90','instructor may NOT complete without a grade','ERR 23514',
  pg_temp.as_role('r_instructor',$q$UPDATE registration SET registration_status='Completed' WHERE student_id=4 AND section_id=17$q$,'d','i3@uni.example'));
SELECT pg_temp.rec('R91','admin may NOT delete a Completed (history) registration','ERR 42501',pg_temp.as_role('r_admin','DELETE FROM registration WHERE student_id=1 AND section_id=1','d'));
SELECT pg_temp.rec('R92','registrar may still grade and withdraw (official outcomes): Enrolled -> Withdrawn','rows=1',
  pg_temp.as_role('r_registrar',$q$UPDATE registration SET registration_status='Withdrawn' WHERE student_id=4 AND section_id=17$q$,'d'));


-- ---- row-level-security definitions and isolation (added in the final audit; the 63 tests above are unchanged) ----
SELECT pg_temp.rec('R93','RLS policies on registration have exactly the intended names, commands and roles',
  'p_registration_instr_sel:r:r_instructor|p_registration_instr_upd:w:r_instructor|p_registration_staff:*:r_admin,r_advisor,r_coordinator,r_registrar',
  (SELECT string_agg(p.polname||':'||p.polcmd::text||':'||(SELECT string_agg(r.rolname,',' ORDER BY r.rolname) FROM pg_roles r WHERE r.oid=ANY(p.polroles)),'|' ORDER BY p.polname)
   FROM pg_policy p WHERE p.polrelid='public.registration'::regclass));
SELECT pg_temp.rec('R94','instructor policies filter on app.user_email (USING, and WITH CHECK for UPDATE); the staff policy is unrestricted','true,true,true',
  (SELECT (bool_and(pg_get_expr(polqual,polrelid) LIKE '%app.user_email%') FILTER (WHERE polname LIKE 'p_registration_instr%'))::text||','||
          (bool_and(pg_get_expr(polwithcheck,polrelid) LIKE '%app.user_email%') FILTER (WHERE polname='p_registration_instr_upd'))::text||','||
          (bool_and(pg_get_expr(polqual,polrelid)='true') FILTER (WHERE polname='p_registration_staff'))::text
   FROM pg_policy WHERE polrelid='public.registration'::regclass));
SELECT pg_temp.rec('R95','staff roles registrar and advisor see ALL registrations through the staff policy','70,70',
  pg_temp.as_role('r_registrar','SELECT count(*)::text FROM registration')||','||pg_temp.as_role('r_advisor','SELECT count(*)::text FROM registration'));
SELECT pg_temp.rec('R96','instructors are isolated from each other: i3 sees none of section 14 (taught by i1), i1 sees its 3 enrolments','0,3',
  pg_temp.as_role('r_instructor','SELECT count(*)::text FROM registration WHERE section_id=14','q','i3@uni.example')||','||
  pg_temp.as_role('r_instructor','SELECT count(*)::text FROM registration WHERE section_id=14','q','i1@uni.example'));

SELECT pg_temp.rec('R97','no group role can bypass row-level security or the privilege system (no BYPASSRLS, SUPERUSER, CREATEROLE, CREATEDB, REPLICATION, LOGIN)','0',
  (SELECT count(*)::text FROM pg_roles WHERE rolname IN ('r_admin','r_registrar','r_coordinator','r_advisor','r_instructor','r_report')
     AND (rolbypassrls OR rolsuper OR rolcreaterole OR rolcreatedb OR rolreplication OR rolcanlogin)));

-- NULL-safe: a test whose actual value is NULL is a FAIL (and is counted as failed), never silently ignored.
SELECT seq,test_id,purpose,CASE WHEN actual IS NOT DISTINCT FROM expected THEN 'PASS' ELSE 'FAIL' END AS result,expected,actual,CASE WHEN actual IS DISTINCT FROM expected THEN detail END AS failure_detail FROM results ORDER BY seq;
SELECT count(*) FILTER (WHERE actual IS NOT DISTINCT FROM expected) AS passed, count(*) FILTER (WHERE actual IS DISTINCT FROM expected) AS failed, count(*) AS total,
       CASE WHEN count(*) = 68 THEN 'all 68 tests ran' ELSE 'WRONG NUMBER OF TESTS RAN' END AS completeness FROM results;
DO $$ BEGIN
  IF EXISTS (SELECT FROM results WHERE actual IS DISTINCT FROM expected) OR (SELECT count(*) FROM results)<>68 THEN
    RAISE EXCEPTION 'V6 role regression suite failed';
  END IF;
END $$;
ROLLBACK;
RESET app.as_of; RESET app.user_email; RESET tst.last_msg;
