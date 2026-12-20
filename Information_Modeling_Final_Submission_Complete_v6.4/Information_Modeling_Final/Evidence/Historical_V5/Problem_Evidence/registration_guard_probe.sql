-- Behaviour probe of the registration-guard patch (INDEPENDENT sandbox observation; it changes no schema objects permanently).
-- Each scenario prepares data as the owner, runs ONE statement under the named role, prints ALLOWED / BLOCKED and rolls everything back.
-- Run on a freshly seeded database (01, 02, 05). Output captured in Evidence/Problem_Evidence/registration_guard_probe_*_version.txt (PostgreSQL 16.16, Ubuntu sandbox).
SET app.as_of = '2026-12-12';
\pset pager off
-- temporary open CS310 section (cap 10) with one weekly meeting in LAB1; returns its id as text (rolled back with the scenario)
CREATE FUNCTION pg_temp.mk_sec(d text, t1 text, t2 text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE id bigint;
BEGIN
  INSERT INTO course_section(course_version_id,term_id,section_number,capacity,section_status) VALUES (11,5,'9',10,'Open') RETURNING section_id INTO id;
  INSERT INTO section_meeting(section_id,classroom_id,day_of_week,start_time,end_time) VALUES (id,4,d,t1::time,t2::time);
  RETURN id::text;
END $$;
CREATE FUNCTION pg_temp.scn(p_kind text, p_role text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE n bigint := 0; v text;
BEGIN
  BEGIN
    IF p_kind='student_change' THEN        -- move student 17's active registration (CS302) to student 3, who lacks the prerequisite
      PERFORM fn_register(17,22);
      EXECUTE format('SET LOCAL ROLE %I', p_role);
      UPDATE registration SET student_id=3 WHERE student_id=17 AND section_id=22;
    ELSIF p_kind='to_full_section' THEN     -- Mona's CS301 registration -> CS310 section 14 which is full (3/3)
      EXECUTE format('SET LOCAL ROLE %I', p_role);
      UPDATE registration SET section_id=14 WHERE student_id=2 AND section_id=21;
    ELSIF p_kind='to_unmet_prereq' THEN     -- Mona (no CS302) -> CS330 section 15 which requires CS302
      EXECUTE format('SET LOCAL ROLE %I', p_role);
      UPDATE registration SET section_id=15 WHERE student_id=2 AND section_id=21;
    ELSIF p_kind='to_timetable_conflict' THEN  -- Jana (eligible for CS301/CS302/CS310): in s21 (Wed 11-12:30) and s22; temp CS310 section overlaps s21
      PERFORM fn_register(17,21); PERFORM fn_register(17,22); v := pg_temp.mk_sec('Wednesday','11:30','12:00');
      EXECUTE format('SET LOCAL ROLE %I', p_role);
      EXECUTE format('UPDATE registration SET section_id=%s WHERE student_id=17 AND section_id=22', v);
    ELSIF p_kind='completed_row_student_change' THEN  -- rewrite a transcript row: Ahmed's passed CS101 (section 1) given to student 15
      EXECUTE format('SET LOCAL ROLE %I', p_role);
      UPDATE registration SET student_id=15 WHERE student_id=1 AND section_id=1;
    ELSIF p_kind='legit_section_move' THEN  -- Jana s22 -> temp CS310 section, eligible and conflict-free (owner/admin only)
      PERFORM fn_register(17,22); v := pg_temp.mk_sec('Friday','09:00','10:30');
      EXECUTE format('SET LOCAL ROLE %I', p_role);
      EXECUTE format('UPDATE registration SET section_id=%s WHERE student_id=17 AND section_id=22', v);
    ELSIF p_kind='insert_completed' THEN
      EXECUTE format('SET LOCAL ROLE %I', p_role);
      INSERT INTO registration(student_id,section_id,registration_status,final_grade) VALUES (15,1,'Completed','A');
    ELSIF p_kind='legit_drop_and_grade' THEN  -- ordinary registrar work: grade a registration, drop another
      EXECUTE format('SET LOCAL ROLE %I', p_role);
      UPDATE registration SET registration_status='Completed', final_grade='B' WHERE student_id=1 AND section_id=16;
    ELSIF p_kind='drop_only' THEN
      EXECUTE format('SET LOCAL ROLE %I', p_role);
      UPDATE registration SET registration_status='Dropped' WHERE student_id=2 AND section_id=21;
    ELSIF p_kind='legit_transfer_by_function' THEN  -- transfer = drop + fn_register of the other section (revalidated, idempotent)
      PERFORM fn_register(17,22); v := pg_temp.mk_sec('Friday','09:00','10:30');
      EXECUTE format('SET LOCAL ROLE %I', p_role);
      UPDATE registration SET registration_status='Dropped' WHERE student_id=17 AND section_id=22;
      SELECT outcome INTO v FROM fn_register(17, v::bigint);
      IF v<>'REGISTERED' THEN RAISE EXCEPTION 'transfer outcome %', v; END IF;
    END IF;
    GET DIAGNOSTICS n = ROW_COUNT;
    RAISE EXCEPTION USING ERRCODE='ZZ001', MESSAGE='ALLOWED (rows='||n||')';
  EXCEPTION WHEN SQLSTATE 'ZZ001' THEN RETURN SQLERRM;
            WHEN OTHERS THEN RETURN 'BLOCKED '||SQLSTATE||': '||left(SQLERRM,90);
  END;
END $$;
SELECT k AS scenario, r AS role, pg_temp.scn(k,r) AS outcome
FROM (VALUES ('student_change'),('to_full_section'),('to_unmet_prereq'),('to_timetable_conflict'),('completed_row_student_change'),('insert_completed')) a(k)
CROSS JOIN (VALUES ('r_registrar'),('r_admin')) b(r)
UNION ALL SELECT k, r, pg_temp.scn(k,r) FROM (VALUES ('legit_section_move','r_admin'),('legit_drop_and_grade','r_registrar'),('drop_only','r_registrar'),('legit_transfer_by_function','r_registrar')) c(k,r)
ORDER BY 1,2;
