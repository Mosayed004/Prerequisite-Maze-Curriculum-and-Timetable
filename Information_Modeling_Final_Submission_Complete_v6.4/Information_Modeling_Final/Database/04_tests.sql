-- Automated test suite. Everything runs inside one transaction that is ROLLED BACK at the end,
-- and every mutating test additionally rolls itself back, so the seeded database is never altered.
-- Run after 01_schema.sql + 02_seed.sql:  psql -d academic_management -f 04_tests.sql
SET app.as_of = '2026-12-12';
BEGIN;
CREATE TEMP TABLE results(seq serial, test_id text, purpose text, expected text, actual text);

-- run_q: execute one SELECT returning one text value; always rolls back; returns value or 'ERR <state>: <msg>'
CREATE FUNCTION pg_temp.run_q(p_sql text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  BEGIN
    EXECUTE p_sql INTO v;
    RAISE EXCEPTION USING ERRCODE='ZZ001', MESSAGE=COALESCE(v,'<null>');
  EXCEPTION WHEN SQLSTATE 'ZZ001' THEN RETURN SQLERRM;
            WHEN OTHERS THEN RETURN 'ERR '||SQLSTATE||': '||SQLERRM;
  END;
END $$;
-- run_dml: execute one DML/DDL statement; always rolls back; returns 'OK' or 'ERR <state>: <msg>'
CREATE FUNCTION pg_temp.run_dml(p_sql text) RETURNS text LANGUAGE plpgsql AS $$
BEGIN
  BEGIN
    EXECUTE p_sql;
    RAISE EXCEPTION USING ERRCODE='ZZ001', MESSAGE='OK';
  EXCEPTION WHEN SQLSTATE 'ZZ001' THEN RETURN 'OK';
            WHEN OTHERS THEN RETURN 'ERR '||SQLSTATE||': '||SQLERRM;
  END;
END $$;
CREATE FUNCTION pg_temp.rec(p_id text, p_purpose text, p_expected text, p_actual text) RETURNS void LANGUAGE sql AS
$$ INSERT INTO results(test_id,purpose,expected,actual) VALUES (p_id,p_purpose,p_expected,p_actual) $$;
-- scenario helper: offering marked unavailable
CREATE FUNCTION pg_temp.scn_unavailable() RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  BEGIN
    INSERT INTO course_offering_availability(course_version_id,term_id,availability_status) VALUES (11,5,'Unavailable');
    SELECT outcome INTO v FROM fn_register(2,14);
    RAISE EXCEPTION USING ERRCODE='ZZ001', MESSAGE=v;
  EXCEPTION WHEN SQLSTATE 'ZZ001' THEN RETURN SQLERRM; END;
END $$;
-- scenario helper: mutual rejection of a lost seat race simulated sequentially (3rd student after 2 seats taken)
CREATE FUNCTION pg_temp.scn_seats() RETURNS text LANGUAGE plpgsql AS $$
DECLARE o1 text; o2 text; o3 text;
BEGIN
  BEGIN
    SELECT outcome INTO o1 FROM fn_register(17,22); SELECT outcome INTO o2 FROM fn_register(18,22); SELECT outcome INTO o3 FROM fn_register(19,22);
    RAISE EXCEPTION USING ERRCODE='ZZ001', MESSAGE=o1||','||o2||','||o3;
  EXCEPTION WHEN SQLSTATE 'ZZ001' THEN RETURN SQLERRM; END;
END $$;
CREATE FUNCTION pg_temp.scn_retry() RETURNS text LANGUAGE plpgsql AS $$
DECLARE o1 text; o2 text; n int;
BEGIN
  BEGIN
    SELECT outcome INTO o1 FROM fn_register(17,22); SELECT outcome INTO o2 FROM fn_register(17,22);
    SELECT count(*) INTO n FROM registration WHERE student_id=17 AND section_id=22;
    RAISE EXCEPTION USING ERRCODE='ZZ001', MESSAGE=o1||','||o2||',rows='||n;
  EXCEPTION WHEN SQLSTATE 'ZZ001' THEN RETURN SQLERRM; END;
END $$;
CREATE FUNCTION pg_temp.scn_drop_readd() RETURNS text LANGUAGE plpgsql AS $$
DECLARE o1 text; o2 text; a int;
BEGIN
  BEGIN
    PERFORM fn_register(17,22);
    UPDATE registration SET registration_status='Dropped' WHERE student_id=17 AND section_id=22;
    SELECT outcome INTO o1 FROM fn_register(17,22);
    SELECT attempt_number INTO a FROM v_registration_attempts WHERE student_id=17 AND section_id=22;
    RAISE EXCEPTION USING ERRCODE='ZZ001', MESSAGE=o1||',attempt='||a;
  EXCEPTION WHEN SQLSTATE 'ZZ001' THEN RETURN SQLERRM; END;
END $$;
CREATE FUNCTION pg_temp.scn_coreq_bundle() RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  BEGIN
    SELECT string_agg(outcome,',' ORDER BY section_id) INTO v FROM fn_register_bundle(4, ARRAY[15::bigint,16::bigint]);
    RAISE EXCEPTION USING ERRCODE='ZZ001', MESSAGE=v||',rows='||(SELECT count(*) FROM registration WHERE student_id=4 AND section_id IN (15,16));
  EXCEPTION WHEN SQLSTATE 'ZZ001' THEN RETURN SQLERRM; END;
END $$;
CREATE FUNCTION pg_temp.scn_coreq_alone() RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  BEGIN
    SELECT outcome INTO v FROM fn_register(4,15);
    RAISE EXCEPTION USING ERRCODE='ZZ001', MESSAGE=v||',rows='||(SELECT count(*) FROM registration WHERE student_id=4 AND section_id=15);
  EXCEPTION WHEN SQLSTATE 'ZZ001' THEN RETURN SQLERRM; END;
END $$;

CREATE FUNCTION pg_temp.scn_conflict() RETURNS text LANGUAGE plpgsql AS $$
DECLARE v text;
BEGIN
  BEGIN
    UPDATE section_meeting SET day_of_week='Wednesday',start_time='11:30',end_time='12:00' WHERE section_id=19;
    SELECT outcome INTO v FROM fn_register(2,19);
    RAISE EXCEPTION USING ERRCODE='ZZ001', MESSAGE=v;
  EXCEPTION WHEN SQLSTATE 'ZZ001' THEN RETURN SQLERRM; END;
END $$;

-- ---------------- Schema / structure ----------------
SELECT pg_temp.rec('T01','Schema has 24 domain tables','24',(SELECT count(*)::text FROM pg_tables WHERE schemaname='public'));
SELECT pg_temp.rec('T02','FK: student with unknown program rejected','ERR 23503%',
  pg_temp.run_dml($q$INSERT INTO student(admission_curriculum_id,full_name,email,admission_date) VALUES (99,'X','x@x','2025-01-01')$q$));
SELECT pg_temp.rec('T03','UNIQUE: duplicate student email rejected','ERR 23505%',
  pg_temp.run_dml($q$INSERT INTO student(admission_curriculum_id,full_name,email,admission_date) VALUES (2,'X','s01@uni.example','2025-01-01')$q$));
SELECT pg_temp.rec('T04','CHECK: curriculum end before start rejected','ERR 23514%',
  pg_temp.run_dml($q$INSERT INTO curriculum_version(program_id,version_name,effective_start_date,effective_end_date) VALUES (1,'BAD','2025-01-01','2024-01-01')$q$));
SELECT pg_temp.rec('T05','CHECK: non-positive credit hours rejected','ERR 23514%',
  pg_temp.run_dml($q$INSERT INTO course_version(course_id,version_label,course_title,credit_hours,effective_start_date,effective_end_date) VALUES (3,'bad credits','Bad',0,'2000-01-01','2001-01-01')$q$));
SELECT pg_temp.rec('T06','CHECK: invalid grade symbol rejected','ERR 23514%',
  pg_temp.run_dml($q$INSERT INTO registration(student_id,section_id,registration_date,registration_status,final_grade,outcome_date) VALUES (15,1,'2024-09-15','Completed','Z','2025-01-15')$q$));
SELECT pg_temp.rec('T07','CHECK: Completed registration without grade rejected','ERR 23514%',
  pg_temp.run_dml($q$INSERT INTO registration(student_id,section_id,registration_date,registration_status,final_grade,outcome_date) VALUES (15,1,'2024-09-15','Completed',NULL,'2025-01-15')$q$));
SELECT pg_temp.rec('T08','Self-prerequisite rejected','ERR %',
  pg_temp.run_dml($q$INSERT INTO course_prerequisite(target_course_version_id,required_course_version_id) VALUES (4,4)$q$));
SELECT pg_temp.rec('T09','Prerequisite cycle (CS101 <- CS401 <- ... <- CS101) rejected','ERR P0001: Prerequisite graph cycle%',
  pg_temp.run_dml($q$INSERT INTO course_prerequisite(target_course_version_id,required_course_version_id) VALUES (1,15)$q$));
SELECT pg_temp.rec('T10','Cycle through an alternative group rejected','ERR P0001: Prerequisite graph cycle%',
  pg_temp.run_dml($q$INSERT INTO prerequisite_alternative(alternative_group_id,required_course_version_id) VALUES (2,15)$q$));
SELECT pg_temp.rec('T11','Admission outside curriculum intake fails','ERR P0001: Admission date%',
  pg_temp.run_dml($q$INSERT INTO student(admission_curriculum_id,full_name,email,admission_date) VALUES (1,'X','new@x','2025-01-01')$q$));
SELECT pg_temp.rec('T12','An admission must reference a curriculum','ERR 23502%',
  pg_temp.run_dml($q$INSERT INTO student(full_name,email,admission_date) VALUES ('X','new@x','2025-01-01')$q$));
SELECT pg_temp.rec('T13','Student 4 still follows CS-2019','CS-2019',
  (SELECT v.version_name FROM v_student_current_curriculum a JOIN curriculum_version v USING(curriculum_version_id) WHERE a.student_id=4));
SELECT pg_temp.rec('T14','Overlapping versions of the same course rejected','ERR P0001: Course version effective periods overlap%',
  pg_temp.run_dml($q$INSERT INTO course_version(course_id,version_label,course_title,credit_hours,effective_start_date) VALUES (3,'v3','Overlap',3,'2024-01-01')$q$));
SELECT pg_temp.rec('T15','Curriculum change does not alter old student requirements (student 1 still has 13 CS-2019 requirements)','13',
  (SELECT count(*)::text FROM v_student_current_curriculum c JOIN curriculum_requirement r USING (curriculum_version_id) WHERE c.student_id=1));
SELECT pg_temp.rec('T16','Only an explicitly approved version direction is accepted','true,false',
  (SELECT fn_version_satisfies(21,3,fn_as_of())||','||fn_version_satisfies(3,21,fn_as_of())));
SELECT pg_temp.rec('T17','Admission curriculum cannot change','ERR P0001: Admission curriculum%',
  pg_temp.run_dml($q$UPDATE student SET admission_curriculum_id=3 WHERE student_id=17$q$));

-- ---------------- Timetable ----------------
SELECT pg_temp.rec('T18','Room double booking within a term rejected (serialized guard)','ERR 23P01%',
  pg_temp.run_dml($q$INSERT INTO section_meeting(section_id,classroom_id,day_of_week,start_time,end_time) VALUES (20,2,'Monday','09:30','10:00')$q$));
SELECT pg_temp.rec('T19','Same room/day/time in DIFFERENT terms allowed (seed has R101 Mon 09:00 in terms 4 and 5)','2',
  (SELECT count(*)::text FROM section_meeting WHERE classroom_id=2 AND day_of_week='Monday' AND start_time='09:00'));
SELECT pg_temp.rec('T20','Room smaller than section capacity rejected','ERR P0001: Room capacity%',
  pg_temp.run_dml($q$INSERT INTO section_meeting(section_id,classroom_id,day_of_week,start_time,end_time) VALUES (18,6,'Friday','09:00','10:30')$q$));
SELECT pg_temp.rec('T21','Raising section capacity above its room rejected','ERR P0001: Section capacity exceeds%',
  pg_temp.run_dml($q$UPDATE course_section SET capacity=20 WHERE section_id=22$q$));
SELECT pg_temp.rec('T22','Meeting before 07:00 rejected','ERR 23514%',
  pg_temp.run_dml($q$INSERT INTO section_meeting(section_id,classroom_id,day_of_week,start_time,end_time) VALUES (18,1,'Friday','06:00','07:30')$q$));
SELECT pg_temp.rec('T23','Meeting shorter than 30 min rejected','ERR 23514%',
  pg_temp.run_dml($q$INSERT INTO section_meeting(section_id,classroom_id,day_of_week,start_time,end_time) VALUES (18,1,'Friday','09:00','09:15')$q$));
SELECT pg_temp.rec('T24','Overlapping meetings inside one section rejected','ERR P0001: Section has overlapping meetings%',
  pg_temp.run_dml($q$INSERT INTO section_meeting(section_id,classroom_id,day_of_week,start_time,end_time) VALUES (18,1,'Wednesday','14:00','15:30')$q$));
SELECT pg_temp.rec('T25','Instructor double-booking on assignment rejected','ERR P0001: Instructor has an overlapping%',
  pg_temp.run_dml($q$INSERT INTO section_instructor_assignment(section_id,instructor_id,teaching_role) VALUES (19,3,'Lecturer')$q$));

-- ---------------- Registration workflow ----------------
SELECT pg_temp.rec('T26','Eligible student registers (student 17 -> CS302 sec, seats free)','REGISTERED',
  pg_temp.run_q($q$SELECT outcome FROM fn_register(17,22)$q$));
SELECT pg_temp.rec('T27','Idempotent retry: second identical request is ALREADY_REGISTERED, one row','REGISTERED,ALREADY_REGISTERED,rows=1',pg_temp.scn_retry());
SELECT pg_temp.rec('T28','Missing mandatory prerequisite (student 3 -> CS302)','PREREQ_MISSING',pg_temp.run_q($q$SELECT outcome FROM fn_register(3,22)$q$));
SELECT pg_temp.rec('T29','Unsatisfied alternative group (student 17 has CS201 but neither CS210 nor MATH201 -> CS202)','ALT_PREREQ_GROUP_UNSATISFIED',
  pg_temp.run_q($q$SELECT outcome FROM fn_register(17,20)$q$));
SELECT pg_temp.rec('T30','Satisfied alternative group (student 13 has MATH201 -> CS202)','REGISTERED',pg_temp.run_q($q$SELECT outcome FROM fn_register(13,20)$q$));
SELECT pg_temp.rec('T31','Minimum grade enforced: CS201 grade C satisfies CS202 min C (student 2 repeat blocked as already passed)','ALREADY_ENROLLED_OR_PASSED',
  pg_temp.run_q($q$SELECT outcome FROM fn_register(2,20)$q$));
SELECT pg_temp.rec('T32','Approved equivalency CS250=>CS301 satisfies prerequisite group of CS320 for student 4','true',
  (SELECT student_has_satisfied_course(4,9,NULL)::text));
SELECT pg_temp.rec('T33','Rejected equivalency not used (STAT201 does NOT satisfy MATH201 for student 9)','false',(SELECT student_has_satisfied_course(9,7,NULL)::text));
SELECT pg_temp.rec('T34','Pending equivalency not used (CS210 does NOT satisfy MATH201 for student 1)','false',(SELECT student_has_satisfied_course(1,7,NULL)::text));
SELECT pg_temp.rec('T35','Concurrent co-requisite pair registered together (student 4: CS330+CS331 bundle)','REGISTERED,REGISTERED,rows=2',pg_temp.scn_coreq_bundle());
SELECT pg_temp.rec('T36','Co-requisite alone rejected and nothing persisted','COREQ_MISSING,rows=0',pg_temp.scn_coreq_alone());
SELECT pg_temp.rec('T37','Approved waiver exists only for its own student/course/term/type','true,false,false,false,false',
  (SELECT fn_has_waiver(5,11,5,'Prerequisite Waiver')||','||fn_has_waiver(6,11,5,'Prerequisite Waiver')||','||fn_has_waiver(7,10,5,'Prerequisite Waiver')
        ||','||fn_has_waiver(5,10,5,'Prerequisite Waiver')||','||fn_has_waiver(5,11,5,'Corequisite Waiver')));
SELECT pg_temp.rec('T38','Waiver is term-scoped (student 3 CS302 waiver valid term 4 only)','true,false',(SELECT fn_has_waiver(3,10,4,'Prerequisite Waiver')||','||fn_has_waiver(3,10,5,'Prerequisite Waiver')));
SELECT pg_temp.rec('T39','Waived student 5 is enrolled in CS310 without CS201 (seed row passes trigger)','Enrolled',
  (SELECT registration_status FROM registration WHERE student_id=5 AND section_id=14));
SELECT pg_temp.rec('T40','Waiver does not leak to another course (student 5 -> CS302 still blocked)','PREREQ_MISSING',pg_temp.run_q($q$SELECT outcome FROM fn_register(5,22)$q$));
SELECT pg_temp.rec('T41','Rejected waiver gives no access (student 6 -> CS310)','PREREQ_MISSING',pg_temp.run_q($q$SELECT outcome FROM fn_register(6,14)$q$));
SELECT pg_temp.rec('T42','Full section rejected (student 2 eligible but CS310 has 3/3)','SECTION_FULL',pg_temp.run_q($q$SELECT outcome FROM fn_register(2,14)$q$));
SELECT pg_temp.rec('T43','Only capacity seats sold: 3 sequential requests for a 2-seat section','REGISTERED,REGISTERED,SECTION_FULL',pg_temp.scn_seats());
SELECT pg_temp.rec('T44','Student timetable conflict rejected after moving a vacant candidate section','TIMETABLE_CONFLICT',pg_temp.scn_conflict());
SELECT pg_temp.rec('T45','Retake after failure recorded as attempt 2 (student 2 CS301)','2',(SELECT attempt_number::text FROM v_registration_attempts WHERE student_id=2 AND section_id=21));
SELECT pg_temp.rec('T46','Retake after failed CS101 (student 8) and CS102 (student 7) are attempt 2','2,2',
  (SELECT (SELECT attempt_number FROM v_registration_attempts WHERE student_id=8 AND section_id=6)||','||(SELECT attempt_number FROM v_registration_attempts WHERE student_id=7 AND section_id=27)));
SELECT pg_temp.rec('T47','Re-taking a passed course blocked (student 1 -> CS301 sec 2)','ALREADY_ENROLLED_OR_PASSED',pg_temp.run_q($q$SELECT outcome FROM fn_register(1,21)$q$));
SELECT pg_temp.rec('T48','Suspended student cannot register','STUDENT_NOT_ACTIVE',pg_temp.run_q($q$SELECT outcome FROM fn_register(15,22)$q$));
SELECT pg_temp.rec('T49','Planned section inside the window is not open','SECTION_NOT_OPEN',
  pg_temp.run_q($q$WITH staged AS (
    INSERT INTO course_section(course_version_id,term_id,section_number,capacity) VALUES (10,5,'test-draft',20) RETURNING section_id
  ) SELECT (SELECT outcome FROM fn_register(17,staged.section_id)) FROM staged$q$));
SELECT pg_temp.rec('T50','Offering marked Unavailable blocks registration','OFFERING_UNAVAILABLE',pg_temp.scn_unavailable());
SELECT pg_temp.rec('T51','Unknown section reported without crashing','REJECTED',pg_temp.run_q($q$SELECT outcome FROM fn_register(17,9999)$q$));
SELECT pg_temp.rec('T52','Dropped registration can be re-added; attempt number unchanged','REGISTERED,attempt=1',pg_temp.scn_drop_readd());
SELECT pg_temp.rec('T53','Completed registration is immutable','ERR P0001: Registration in terminal status Completed%',
  pg_temp.run_dml($q$UPDATE registration SET registration_status='Enrolled',final_grade=NULL WHERE student_id=1 AND section_id=1$q$));
SELECT pg_temp.rec('T54','Invalid transition Enrolled -> Waitlisted rejected','ERR P0001: Invalid status transition%',
  pg_temp.run_dml($q$UPDATE registration SET registration_status='Waitlisted' WHERE student_id=1 AND section_id=14$q$));

-- ---------------- Exceptions / security-relevant DB rules ----------------
SELECT pg_temp.rec('T55','Instructor cannot approve an exception','ERR P0001: Approver is not an active%',
  pg_temp.run_dml($q$UPDATE academic_exception SET approval_status='Approved',approved_by_user_id=4,approval_date='2026-09-01',reason='r' WHERE exception_id=3$q$));
SELECT pg_temp.rec('T56','Suspended registrar cannot approve','ERR P0001: Approver is not an active%',
  pg_temp.run_dml($q$UPDATE academic_exception SET approval_status='Approved',approved_by_user_id=6,approval_date='2026-09-01',reason='r' WHERE exception_id=3$q$));
SELECT pg_temp.rec('T57','Program coordinator can approve with reason','OK',
  pg_temp.run_dml($q$UPDATE academic_exception SET approval_status='Approved',approved_by_user_id=3,approval_date='2026-09-01',reason='ok' WHERE exception_id=3$q$));
SELECT pg_temp.rec('T58','Approved exception without reason rejected','ERR P0001: Approved exceptions require a reason',
  pg_temp.run_dml($q$UPDATE academic_exception SET approval_status='Approved',approved_by_user_id=3,approval_date='2026-09-01',reason='  ' WHERE exception_id=3$q$));
SELECT pg_temp.rec('T59','Audit trail written for exception changes','true',
  (SELECT (count(*)>=5)::text FROM v_audit_details WHERE table_name='academic_exception' AND action='INSERT'));

-- ---------------- Reports ----------------
SELECT pg_temp.rec('T60','Q2 finds student 2 missing CS210 with no scheduled section','true',
  (SELECT EXISTS (SELECT FROM fn_graduation_blockers('2026-12-12','2027-06-15')
    WHERE student_id=2 AND label='CS210' AND blocker='NO_SCHEDULED_OFFERING')::text));
SELECT pg_temp.rec('T61','Q1: hand-calculated students blocked from CS302','3,5,6,7,8,9,10,14',
  (SELECT string_agg(student_id::text,',' ORDER BY student_id) FROM fn_prerequisite_blockers(22,fn_as_of())));
SELECT pg_temp.rec('T62','Valid seed has no missing prerequisites among current registrations','0',
  (SELECT count(*)::text FROM registration r
   CROSS JOIN LATERAL fn_check_eligibility(r.student_id,r.section_id,r.registration_id,false) e
   WHERE r.registration_status='Enrolled' AND e.code IN ('PREREQ_MISSING','ALT_PREREQ_GROUP_UNSATISFIED')));
SELECT pg_temp.rec('T63','Seed: >=15 rows in every main table','true',
  (SELECT ((SELECT count(*) FROM student)>=15 AND (SELECT count(*) FROM course)>=15 AND (SELECT count(*) FROM course_version)>=15
        AND (SELECT count(*) FROM course_section)>=15 AND (SELECT count(*) FROM registration)>=15 AND (SELECT count(*) FROM curriculum_requirement)>=15
        AND (SELECT count(*) FROM section_meeting)>=15 AND (SELECT count(*) FROM course_prerequisite)>=15)::text));
SELECT pg_temp.rec('T64','Seat accounting view: CS310 section has 0 seats remaining','0',(SELECT seats_remaining::text FROM v_active_enrollment_counts WHERE section_id=14));

SELECT pg_temp.rec('T65','Minimum grade is enforced: student 2 earned C in CS201 -> satisfies min C, not min B','true,false',
  (SELECT student_has_satisfied_course(2,21,'C')||','||student_has_satisfied_course(2,21,'B')));
SELECT pg_temp.rec('T66','A failed attempt never satisfies a requirement (student 2 failed CS301; student 8 failed CS101 then passed the retake)','false,true',
  (SELECT student_has_satisfied_course(2,9,NULL)||','||student_has_satisfied_course(8,1,NULL)));

SELECT pg_temp.rec('T67','Registration student cannot be changed (active Enrolled row)','ERR P0001: Registration identity cannot change%',
  pg_temp.run_dml($q$UPDATE registration SET student_id=3 WHERE student_id=1 AND section_id=14$q$));
SELECT pg_temp.rec('T68','A Completed (history) registration cannot be moved to another section','ERR P0001: Registration identity cannot change%',
  pg_temp.run_dml($q$UPDATE registration SET section_id=2 WHERE student_id=1 AND section_id=1$q$));

SELECT pg_temp.rec('T69','A Completed registration cannot be deleted (academic history)','ERR P0001: Keep the registration%',
  pg_temp.run_dml($q$DELETE FROM registration WHERE student_id=1 AND section_id=1$q$));
SELECT pg_temp.rec('T70','An enrolled attempt is preserved, with a status change used instead of deletion','ERR P0001: Keep the registration%',
  pg_temp.run_dml($q$DELETE FROM registration WHERE student_id=1 AND section_id=14$q$));

-- NULL-safe: a test whose actual value is NULL is a FAIL (and is counted as failed), never silently ignored.
SELECT seq, test_id, purpose, CASE WHEN COALESCE(actual LIKE expected, false) THEN 'PASS' ELSE 'FAIL' END AS result, expected, actual FROM results ORDER BY seq;
SELECT count(*) FILTER (WHERE COALESCE(actual LIKE expected, false)) AS passed, count(*) FILTER (WHERE NOT COALESCE(actual LIKE expected, false)) AS failed, count(*) AS total,
       CASE WHEN count(*) = 70 THEN 'all 70 tests ran' ELSE 'WRONG NUMBER OF TESTS RAN' END AS completeness FROM results;
DO $$ BEGIN
  IF EXISTS (SELECT FROM results WHERE NOT COALESCE(actual LIKE expected,false)) OR (SELECT count(*) FROM results)<>70 THEN
    RAISE EXCEPTION 'V6 core regression suite failed';
  END IF;
END $$;
ROLLBACK;
RESET app.as_of;
