-- SQL queries and reports. Run after 01_schema.sql and 02_seed.sql.
-- 'Today' is pinned for reproducible output; remove the next line to use the real date.
SET app.as_of = '2026-12-12';

-- Explicit inclusive horizon for degree planning. This does not promise a seat or a pass.
SET app.planning_horizon='2027-06-15';
SET app.cancel_course='CS302';

\echo '=== Q1 Students blocked by prerequisites for section 22 ==='
SELECT * FROM fn_prerequisite_blockers(22,fn_as_of()) ORDER BY student_id,code,detail;

\echo '=== Q2 Graduation blockers with no usable scheduled route by the planning horizon ==='
SELECT b.label,b.blocker,count(DISTINCT b.student_id) AS students_blocked,
       string_agg(DISTINCT st.full_name,', ' ORDER BY st.full_name) AS students
FROM fn_graduation_blockers(fn_as_of(),current_setting('app.planning_horizon')::date) b
JOIN student st USING(student_id)
GROUP BY b.label,b.blocker ORDER BY students_blocked DESC,b.label;

\echo '=== Q3 Active room/time double bookings ==='
SELECT * FROM v_room_double_bookings ORDER BY academic_year,term_name,building,room_number,section_a,section_b;

\echo '=== Q4 Instructor timetable conflicts ==='
SELECT i.full_name, t.academic_year, t.term_name, m1.day_of_week, a1.section_id AS section_a, m1.start_time AS a_start, m1.end_time AS a_end,
       a2.section_id AS section_b, m2.start_time AS b_start, m2.end_time AS b_end
FROM section_instructor_assignment a1
JOIN section_instructor_assignment a2 ON a2.instructor_id=a1.instructor_id AND a1.section_id<a2.section_id
JOIN section_meeting m1 ON m1.section_id=a1.section_id JOIN section_meeting m2 ON m2.section_id=a2.section_id
     AND (SELECT term_id FROM course_section WHERE section_id=m1.section_id)=(SELECT term_id FROM course_section WHERE section_id=m2.section_id) AND m1.day_of_week=m2.day_of_week AND m1.start_time<m2.end_time AND m2.start_time<m1.end_time
JOIN instructor i ON i.instructor_id=a1.instructor_id JOIN academic_term t ON t.term_id=(SELECT term_id FROM course_section WHERE section_id=m1.section_id)
WHERE EXISTS (SELECT FROM course_section WHERE section_id=a1.section_id AND section_status<>'Cancelled')
  AND EXISTS (SELECT FROM course_section WHERE section_id=a2.section_id AND section_status<>'Cancelled');

\echo '=== Q5 Student timetable conflicts (two Enrolled sections overlapping in the same term) ==='
SELECT st.full_name, t.academic_year, t.term_name, m1.day_of_week, r1.section_id AS section_a, r2.section_id AS section_b,
       m1.start_time AS a_start, m1.end_time AS a_end, m2.start_time AS b_start, m2.end_time AS b_end
FROM registration r1
JOIN registration r2 ON r2.student_id=r1.student_id AND r1.section_id<r2.section_id
JOIN section_meeting m1 ON m1.section_id=r1.section_id JOIN section_meeting m2 ON m2.section_id=r2.section_id
     AND (SELECT term_id FROM course_section WHERE section_id=m1.section_id)=(SELECT term_id FROM course_section WHERE section_id=m2.section_id) AND m1.day_of_week=m2.day_of_week AND m1.start_time<m2.end_time AND m2.start_time<m1.end_time
JOIN student st ON st.student_id=r1.student_id JOIN academic_term t ON t.term_id=(SELECT term_id FROM course_section WHERE section_id=m1.section_id)
WHERE r1.registration_status='Enrolled' AND r2.registration_status='Enrolled';

\echo '=== Q6 Section enrolment and remaining capacity (current and future terms) ==='
SELECT s.section_id, c.course_code||'-'||s.section_number AS section, t.academic_year||' '||t.term_name AS term, s.section_status,
       s.capacity, v.enrolled_count, v.seats_remaining,
       CASE WHEN s.section_status<>'Open' THEN upper(s.section_status)
             WHEN fn_as_of()<t.registration_opens_on OR fn_as_of()>=t.registration_closes_on THEN 'WINDOW_CLOSED'
             WHEN EXISTS (SELECT FROM course_offering_availability a WHERE a.term_id=s.term_id AND a.course_version_id=s.course_version_id
                           AND a.availability_status IN ('Unavailable','Cancelled')) THEN 'UNAVAILABLE'
             WHEN v.seats_remaining<=0 THEN 'FULL' ELSE 'OPEN' END AS registration_state
FROM course_section s JOIN v_active_enrollment_counts v USING (section_id)
JOIN course_version cv USING (course_version_id) JOIN course c USING (course_id) JOIN academic_term t USING (term_id)
WHERE t.end_date >= fn_as_of() ORDER BY s.section_id;

\echo '=== Q7 Degree progress for active students, including compulsory and elective credit ==='
SELECT st.student_id,st.full_name,c.version_name,
       count(*) FILTER (WHERE p.requirement_key<0 AND p.earned>=p.minimum) AS compulsory_done,
       count(*) FILTER (WHERE p.requirement_key<0) AS compulsory_total,
       COALESCE(sum(greatest(p.minimum-p.earned,0)) FILTER (WHERE p.requirement_key>0),0) AS elective_credits_missing,
       CASE WHEN bool_and(p.earned>=p.minimum) THEN 'ELIGIBLE' ELSE 'OUTSTANDING' END AS degree_status
FROM student st JOIN curriculum_version c ON c.curriculum_version_id=st.admission_curriculum_id
CROSS JOIN LATERAL fn_degree_progress(st.student_id,fn_as_of()) p
WHERE st.academic_status='Active' GROUP BY st.student_id,c.version_name ORDER BY st.student_id;

\echo '=== Q8 Eligibility with reasons for section 15 (CS330) and 22 (CS302), Active students ==='
SELECT st.student_id, st.full_name, e.section_id, e.eligible, COALESCE(e.reasons,'-') AS reasons
FROM v_registration_eligibility e JOIN student st USING (student_id)
WHERE e.section_id IN (15,22) AND st.academic_status='Active' ORDER BY e.section_id, st.student_id;

\echo '=== Q9 Prerequisite violations among current enrolments (FR-11; detective check) ==='
SELECT st.student_id, st.full_name, r.section_id, e.code, e.detail
FROM registration r JOIN student st USING (student_id)
CROSS JOIN LATERAL fn_check_eligibility(r.student_id, r.section_id, r.registration_id, false) e
WHERE r.registration_status='Enrolled' AND e.code IN ('PREREQ_MISSING','ALT_PREREQ_GROUP_UNSATISFIED') ORDER BY st.student_id;

\echo '=== Q10 Elective credit progress including zero earned credits ==='
SELECT st.student_id,st.full_name,p.label,p.minimum,p.earned,greatest(0,p.minimum-p.earned) AS missing
FROM student st CROSS JOIN LATERAL fn_degree_progress(st.student_id,fn_as_of()) p
WHERE st.academic_status='Active' AND p.requirement_key>0 ORDER BY st.student_id,p.label;

\echo '=== Q11 Selected course cancellation within the planning horizon (read-only) ==='
WITH parameters AS (
 SELECT fn_as_of() AS as_of,current_setting('app.planning_horizon')::date AS horizon,
        (SELECT course_id FROM course WHERE course_code=current_setting('app.cancel_course')) AS canceled
), scenario AS (
 SELECT st.student_id,st.full_name,p.as_of,p.horizon,
        fn_graduation_status(st.student_id,p.as_of,p.horizon) AS baseline,
        fn_graduation_status(st.student_id,p.as_of,p.horizon,p.canceled) AS after_cancellation
 FROM student st CROSS JOIN parameters p WHERE st.academic_status='Active' AND st.admission_date<=p.as_of
)
SELECT *,CASE WHEN baseline='eligible' THEN 'already eligible'
              WHEN baseline='blocked' THEN 'already blocked'
              WHEN baseline='feasible' AND after_cancellation='blocked' THEN 'newly blocked'
              WHEN after_cancellation='feasible' THEN 'still feasible'
              ELSE 'uncertain' END AS impact
FROM scenario ORDER BY student_id;
