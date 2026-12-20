-- Check reconstructed facts against an independently specified source fixture.
-- These tuple comparisons demonstrate the fixture, not a general proof of losslessness.
SET app.as_of='2026-12-12';

\echo '=== N1 Student 1 / CS330 timetable worksheet tuple comparison ==='
WITH source(student_name,course_code,version_label,course_title,section_number,teacher,day,room,start_time,end_time) AS (
 VALUES ('Ahmed Hassan','CS330','v1','Compilers','1','Dr. Amal Wagdy','Tuesday','R101',TIME '09:00',TIME '10:30')
), rebuilt AS (
 SELECT st.full_name,c.course_code,cv.version_label,cv.course_title,s.section_number,i.full_name,
        m.day_of_week,cl.room_number,m.start_time,m.end_time
 FROM registration r JOIN student st USING(student_id) JOIN course_section s USING(section_id)
 JOIN course_version cv USING(course_version_id) JOIN course c USING(course_id)
 JOIN section_meeting m USING(section_id) JOIN classroom cl USING(classroom_id)
 JOIN section_instructor_assignment a USING(section_id) JOIN instructor i USING(instructor_id)
 WHERE st.student_id=1 AND s.section_id=15
)
SELECT (SELECT count(*) FROM (SELECT * FROM source EXCEPT ALL SELECT * FROM rebuilt) missing) AS missing,
       (SELECT count(*) FROM (SELECT * FROM rebuilt EXCEPT ALL SELECT * FROM source) extra) AS extra;

\echo '=== N2 Independent worksheet facts for CS201 in the two CS editions ==='
WITH source(edition,code,version_label,title,credits) AS (
 VALUES ('CS-2019','CS201','v1','Data Structures (legacy)',3.0),('CS-2023','CS201','v2','Data Structures',3.0)
), rebuilt AS (
 SELECT c.version_name,cs.course_code,v.version_label,v.course_title,v.credit_hours
 FROM curriculum_requirement r JOIN curriculum_version c USING(curriculum_version_id)
 JOIN course_version v USING(course_version_id) JOIN course cs USING(course_id)
 WHERE cs.course_code='CS201' AND c.version_name IN ('CS-2019','CS-2023')
)
SELECT (SELECT count(*) FROM (SELECT * FROM source EXCEPT ALL SELECT * FROM rebuilt) missing) AS missing,
       (SELECT count(*) FROM (SELECT * FROM rebuilt EXCEPT ALL SELECT * FROM source) extra) AS extra;
