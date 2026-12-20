\set ON_ERROR_STOP off
\echo '--- v3 draft: same room, same weekday/time, DIFFERENT academic year ---'
INSERT INTO academic_program(program_name,degree_type,department) VALUES('P','BSc','D');
INSERT INTO course(course_code) VALUES('X1');
INSERT INTO course_version(course_id,version_label,course_title,credit_hours,effective_start_date) VALUES(1,'v1','X',3,'2020-01-01');
INSERT INTO academic_term(academic_year,term_name,start_date,end_date) VALUES('2024/2025','Fall','2024-09-01','2025-01-15'),('2025/2026','Fall','2025-09-01','2026-01-15');
INSERT INTO course_section(course_version_id,term_id,section_number,capacity) VALUES(1,1,'1',30),(1,2,'1',30);
INSERT INTO classroom(building,room_number,capacity) VALUES('B','101',10);
INSERT INTO section_meeting(section_id,classroom_id,day_of_week,start_time,end_time) VALUES(1,1,'Monday','09:00','10:30');
INSERT INTO section_meeting(section_id,classroom_id,day_of_week,start_time,end_time) VALUES(2,1,'Monday','09:00','10:30');
\echo '--- v3 draft: 30-seat section placed in a 10-seat room (section 1 above) was ACCEPTED: rows in section_meeting ---'
SELECT count(*) FROM section_meeting;
