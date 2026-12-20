-- Deterministic seed data. 'Today' is fixed at 2026-12-12 so results are reproducible.
-- Explicit IDs are used on purpose (tests refer to them); sequences are advanced at the end.
SET app.as_of = '2026-12-12';
BEGIN;

INSERT INTO academic_program(program_id,program_name,degree_type,department) VALUES
 (1,'Computer Science','BSc','Faculty of Computing'),
 (2,'Information Systems','BSc','Faculty of Computing'),
 (3,'Computer Engineering','BEng','Faculty of Engineering');

INSERT INTO curriculum_version(curriculum_version_id,program_id,version_name,effective_start_date,effective_end_date) VALUES
 (1,1,'CS-2019','2019-09-01','2023-08-31'),
 (2,1,'CS-2023','2023-09-01',NULL),
 (3,2,'IS-2021','2021-09-01',NULL),
 (4,3,'CE-2022','2022-09-01',NULL);

INSERT INTO course(course_id,course_code) VALUES
 (1,'CS101'),(2,'CS102'),(3,'CS201'),(4,'CS202'),(5,'MATH101'),(6,'MATH102'),(7,'MATH201'),(8,'CS210'),(9,'CS301'),(10,'CS302'),
 (11,'CS310'),(12,'CS320'),(13,'CS330'),(14,'CS331'),(15,'CS401'),(16,'CS250'),(17,'STAT201'),(18,'ENG101'),(19,'CS410'),(20,'CS411');

-- version ids 1..20 = first version of course 1..20; 21 = CS201 v2 (new data-structures syllabus from 2023)
INSERT INTO course_version(course_version_id,course_id,version_label,course_title,credit_hours,course_description,effective_start_date,effective_end_date,version_status) VALUES
 (1,1,'v1','Introduction to Programming',3,'Python basics','2015-01-01',NULL,'Approved'),
 (2,2,'v1','Object-Oriented Programming',3,'Java OOP','2015-01-01',NULL,'Approved'),
 (3,3,'v1','Data Structures (legacy)',3,'Arrays, lists, trees','2015-01-01','2022-12-31','Retired'),
 (4,4,'v1','Algorithms',3,'Design and analysis','2015-01-01',NULL,'Approved'),
 (5,5,'v1','Calculus I',3,NULL,'2015-01-01',NULL,'Approved'),
 (6,6,'v1','Calculus II',3,NULL,'2015-01-01',NULL,'Approved'),
 (7,7,'v1','Linear Algebra',3,NULL,'2015-01-01',NULL,'Approved'),
 (8,8,'v1','Discrete Mathematics',3,NULL,'2015-01-01',NULL,'Approved'),
 (9,9,'v1','Database Systems',3,'Relational model, SQL','2015-01-01',NULL,'Approved'),
 (10,10,'v1','Operating Systems',3,NULL,'2015-01-01',NULL,'Approved'),
 (11,11,'v1','Computer Networks',3,NULL,'2015-01-01',NULL,'Approved'),
 (12,12,'v1','Software Engineering',3,NULL,'2015-01-01',NULL,'Approved'),
 (13,13,'v1','Compilers',3,NULL,'2015-01-01',NULL,'Approved'),
 (14,14,'v1','Compilers Laboratory',1,'Co-requisite lab of CS330','2015-01-01',NULL,'Approved'),
 (15,15,'v1','Capstone Project',4,NULL,'2015-01-01',NULL,'Approved'),
 (16,16,'v1','Database Management (legacy)',3,'Replaced by CS301','2010-01-01','2022-12-31','Retired'),
 (17,17,'v1','Probability and Statistics',3,NULL,'2015-01-01',NULL,'Approved'),
 (18,18,'v1','Academic English',3,NULL,'2015-01-01',NULL,'Approved'),
 (19,19,'v1','Artificial Intelligence',3,NULL,'2015-01-01',NULL,'Approved'),
 (20,20,'v1','Information Security',3,NULL,'2015-01-01',NULL,'Approved'),
 (21,3,'v2','Data Structures',3,'Revised syllabus: adds hashing and graphs','2023-01-01',NULL,'Approved');

INSERT INTO curriculum_requirement(curriculum_version_id,course_version_id,requirement_category) VALUES
 (1,1,'Core'),(1,2,'Core'),(1,3,'Core'),(1,4,'Core'),(1,5,'General'),(1,6,'General'),(1,7,'General'),(1,8,'Core'),(1,9,'Major'),(1,10,'Major'),(1,11,'Major'),(1,12,'Major'),(1,15,'Major'),
 (2,1,'Core'),(2,2,'Core'),(2,21,'Core'),(2,4,'Core'),(2,8,'Core'),(2,5,'General'),(2,9,'Major'),(2,10,'Major'),(2,11,'Major'),(2,12,'Major'),(2,13,'Major'),(2,14,'Major'),(2,15,'Major'),
 (3,1,'Core'),(3,2,'Core'),(3,21,'Core'),(3,9,'Major'),(3,17,'General'),(3,18,'General'),(3,12,'Major'),
 (4,1,'Core'),(4,5,'General'),(4,6,'General'),(4,7,'General'),(4,21,'Core'),(4,10,'Major'),(4,18,'General');

INSERT INTO program_elective_category(elective_category_id,curriculum_version_id,category_name,minimum_required_credits) VALUES
 (1,1,'Technical Electives',3),(2,2,'Advanced Topics',3),(3,3,'Business Electives',3),(4,4,'Engineering Electives',3);
INSERT INTO elective_category_course(elective_category_id,course_version_id) VALUES (1,19),(1,20),(2,19),(2,20),(3,19),(4,20);

-- Prerequisites (mandatory, AND semantics)
INSERT INTO course_prerequisite(target_course_version_id,required_course_version_id,minimum_required_grade) VALUES
 (2,1,NULL),(3,2,NULL),(21,2,NULL),(4,21,'C'),(6,5,NULL),(7,5,NULL),(9,21,'C'),(10,21,NULL),(11,21,NULL),(12,2,NULL),
 (13,4,NULL),(13,10,NULL),(14,4,NULL),(15,12,NULL),(15,9,NULL),(19,4,NULL),(20,10,NULL),(17,5,NULL);
-- Alternative groups (OR inside a group, AND across groups)
INSERT INTO prerequisite_alternative_group(alternative_group_id,target_course_version_id,group_description) VALUES
 (1,4,'Discrete Mathematics OR Linear Algebra'),(2,12,'Database Systems OR legacy Database Management');
INSERT INTO prerequisite_alternative(alternative_group_id,required_course_version_id) VALUES (1,8),(1,7),(2,9),(2,16);
-- Co-requisites (both directions)
INSERT INTO course_corequisite(course_version_id,corequisite_course_version_id) VALUES (13,14),(14,13);
-- Equivalency (directed): completing source satisfies 'satisfies'
INSERT INTO course_equivalency(source_course_version_id,satisfies_course_version_id,approval_status,approval_date) VALUES
 (21,3,'Approved','2023-03-01'),(16,9,'Approved','2023-03-01'),(17,7,'Rejected','2023-03-01'),(8,7,'Pending',NULL);

INSERT INTO academic_term(term_id,academic_year,term_name,start_date,end_date,registration_opens_on,registration_closes_on) VALUES
 (1,'2024/2025','Fall','2024-09-01','2025-01-15','2024-07-18','2024-12-25'),(2,'2024/2025','Spring','2025-02-01','2025-06-15','2024-12-18','2025-05-25'),
 (3,'2025/2026','Fall','2025-09-01','2026-01-15','2025-07-18','2025-12-25'),(4,'2025/2026','Spring','2026-02-01','2026-06-15','2025-12-18','2026-05-25'),
 (5,'2026/2027','Fall','2026-09-01','2027-01-15','2026-07-18','2026-12-25'),(6,'2026/2027','Spring','2027-02-01','2027-06-15','2026-12-18','2027-05-25'),
 (7,'2027/2028','Fall','2027-09-01','2028-01-15','2027-07-18','2027-12-25'),(8,'2022/2023','Fall','2022-09-01','2023-01-15','2022-07-18','2022-12-25'),(9,'2025/2026','Summer','2026-06-20','2026-08-15','2026-05-06','2026-07-25');

INSERT INTO academic_user(academic_user_id,full_name,email,user_role,account_status) VALUES
 (1,'Sara Admin','sara.admin@uni.example','Admin','Active'),(2,'Rami Registrar','rami.registrar@uni.example','Registrar','Active'),
 (3,'Dr. Nadia Coordinator','nadia.coord@uni.example','ProgramCoordinator','Active'),(4,'Dr. Wael Instructor','wael.instr@uni.example','Instructor','Active'),
 (5,'Mervat Advisor','mervat.advisor@uni.example','Advisor','Active'),(6,'Old Registrar','old.registrar@uni.example','Registrar','Suspended');

INSERT INTO student(student_id,admission_curriculum_id,full_name,email,admission_date,academic_status) VALUES
 (1,1,'Ahmed Hassan','s01@uni.example','2022-09-01','Active'),(2,1,'Mona Ali','s02@uni.example','2022-09-01','Active'),
 (3,2,'Omar Said','s03@uni.example','2023-09-01','Active'),(4,1,'Laila Nabil','s04@uni.example','2021-09-01','Active'),
 (5,2,'Youssef Kamal','s05@uni.example','2023-09-01','Active'),(6,2,'Salma Fathy','s06@uni.example','2023-09-01','Active'),
 (7,2,'Karim Adel','s07@uni.example','2023-09-01','Active'),(8,2,'Nour Ibrahim','s08@uni.example','2024-09-01','Active'),
 (9,3,'Hana Mostafa','s09@uni.example','2022-09-01','Active'),(10,3,'Tarek Samy','s10@uni.example','2023-09-01','Active'),
 (11,3,'Dina Farouk','s11@uni.example','2021-09-01','Graduated'),(12,3,'Mazen Gaber','s12@uni.example','2024-09-01','Withdrawn'),
 (13,4,'Reem Anwar','s13@uni.example','2022-09-01','Active'),(14,4,'Adham Zaki','s14@uni.example','2023-09-01','Active'),
 (15,4,'Farida Lotfy','s15@uni.example','2024-09-01','Suspended'),(16,2,'Bassem Nabil','s16@uni.example','2024-09-01','On Leave'),
 (17,2,'Jana Mahmoud','s17@uni.example','2024-09-01','Active'),(18,2,'Seif Eldin','s18@uni.example','2024-09-01','Active'),
 (19,2,'Malak Reda','s19@uni.example','2024-09-01','Active'),(20,2,'Hossam Wahba','s20@uni.example','2024-09-01','Active');

INSERT INTO instructor(instructor_id,full_name,email,department) VALUES
 (1,'Dr. Hesham Fouad','i1@uni.example','Computer Science'),(2,'Dr. Amal Wagdy','i2@uni.example','Computer Science'),
 (3,'Dr. Tamer Sobhy','i3@uni.example','Computer Science'),(4,'Dr. Rania Mekky','i4@uni.example','Computer Science'),
 (5,'Dr. Khaled Osman','i5@uni.example','Mathematics'),(6,'Dr. Heba Zaghloul','i6@uni.example','Mathematics'),
 (7,'Dr. Sherif Lotfy','i7@uni.example','Information Systems'),(8,'Dr. Mariam Eid','i8@uni.example','Languages');

INSERT INTO classroom(classroom_id,building,room_number,capacity) VALUES
 (1,'Main','A200',100),(2,'Main','R101',60),(3,'Main','R102',40),(4,'Labs','LAB1',30),(5,'Labs','LAB2',30),(6,'Annex','B10',12);

-- Sections (status Closed for finished terms)
INSERT INTO course_section(section_id,course_version_id,term_id,section_number,capacity,section_status) VALUES
 (25,16,8,'1',40,'Closed'),
 (1,1,1,'1',40,'Closed'),(2,5,1,'1',40,'Closed'),(3,18,1,'1',40,'Closed'),
 (4,2,2,'1',40,'Closed'),(5,6,2,'1',40,'Closed'),(6,1,2,'2',40,'Closed'),(7,8,2,'1',40,'Closed'),(8,7,2,'1',40,'Closed'),
 (9,21,3,'1',40,'Closed'),(10,17,3,'1',40,'Closed'),(27,2,3,'2',40,'Closed'),
 (11,4,4,'1',40,'Closed'),(12,9,4,'1',40,'Closed'),(13,10,4,'1',40,'Closed'),
 (14,11,5,'1',3,'Planned'),(15,13,5,'1',30,'Planned'),(16,14,5,'1',25,'Planned'),(17,12,5,'1',40,'Planned'),(18,15,5,'1',25,'Planned'),
 (19,19,5,'1',30,'Planned'),(20,4,5,'2',30,'Planned'),(21,9,5,'2',30,'Planned'),(22,10,5,'1',2,'Planned'),
 (23,12,6,'2',40,'Planned'),(24,15,6,'2',25,'Cancelled'),
 (28,19,9,'1',30,'Closed'),(29,20,9,'1',30,'Closed'),
 -- Spring 2027 fixture includes concrete offerings and deliberately missing courses.
 (30,1,6,'1',40,'Planned'),(31,2,6,'1',40,'Planned'),(32,21,6,'1',40,'Planned'),(33,5,6,'1',40,'Planned'),(34,6,6,'1',40,'Planned'),
 (35,7,6,'1',40,'Planned'),(36,18,6,'1',40,'Planned'),(37,17,6,'1',40,'Planned'),(38,4,6,'1',40,'Planned'),(39,9,6,'1',40,'Planned'),(40,10,6,'1',40,'Planned');

INSERT INTO course_offering_availability(course_version_id,term_id,availability_status) VALUES
 (12,6,'Planned'),(15,6,'Cancelled'),(20,6,'Unavailable'),(20,7,'Unavailable'),(13,6,'Available'),(8,6,'Unavailable');

INSERT INTO section_instructor_assignment(section_id,instructor_id,teaching_role) VALUES
 (14,1,'Lecturer'),(15,2,'Lecturer'),(16,2,'Lab Instructor'),(17,3,'Lecturer'),(18,1,'Supervisor'),(19,4,'Lecturer'),
 (20,6,'Lecturer'),(21,3,'Lecturer'),(22,5,'Lecturer'),(23,3,'Lecturer'),(24,1,'Supervisor'),
 (11,2,'Lecturer'),(12,3,'Lecturer'),(13,1,'Lecturer'),
(30,8,'Lecturer'),(31,8,'Lecturer'),(32,8,'Lecturer'),(33,8,'Lecturer'),(34,8,'Lecturer'),(35,8,'Lecturer'),(36,8,'Lecturer'),(37,8,'Lecturer'),(38,8,'Lecturer'),(39,8,'Lecturer'),(40,8,'Lecturer');

-- Meetings (room reuse of R101 Monday 09:00 in term 4 and term 5 is legal: different terms)
INSERT INTO section_meeting(section_id,classroom_id,day_of_week,start_time,end_time) VALUES
 (13,2,'Monday','09:00','10:30'),(11,2,'Tuesday','13:00','14:30'),(12,3,'Thursday','11:00','12:30'),
 (14,2,'Monday','09:00','10:30'),(15,2,'Tuesday','09:00','10:30'),(16,4,'Tuesday','11:00','13:00'),
 (17,3,'Monday','11:00','12:30'),(18,1,'Wednesday','13:00','15:00'),(19,5,'Monday','10:30','12:00'),
 (20,2,'Wednesday','09:00','10:30'),(21,3,'Wednesday','11:00','12:30'),(22,6,'Thursday','09:00','10:30'),
 (23,3,'Monday','11:00','12:30'),(24,1,'Wednesday','13:00','15:00'),
 (1,2,'Sunday','09:00','10:30'),(9,3,'Sunday','09:00','10:30'),(4,2,'Sunday','11:00','12:30'),
 (30,2,'Saturday','07:00','08:00'),(31,2,'Saturday','08:00','09:00'),(32,2,'Saturday','09:00','10:00'),(33,2,'Saturday','10:00','11:00'),(34,2,'Saturday','11:00','12:00'),(35,2,'Saturday','12:00','13:00'),(36,2,'Saturday','13:00','14:00'),(37,2,'Saturday','14:00','15:00'),(38,2,'Saturday','15:00','16:00'),(39,2,'Saturday','16:00','17:00'),(40,2,'Saturday','17:00','18:00');

UPDATE course_section SET section_status='Open' WHERE section_id BETWEEN 14 AND 22;


-- Academic history: one INSERT per term in chronological order so the attempt history follows chronological order.
INSERT INTO registration(student_id,section_id,registration_date,registration_status,final_grade,outcome_date) VALUES (4,25,'2022-09-05','Completed','B','2023-01-15');
INSERT INTO registration(student_id,section_id,registration_date,registration_status,final_grade,outcome_date) VALUES
 (1,1,'2024-09-03','Completed','A','2025-01-15'),(2,1,'2024-09-03','Completed','B','2025-01-15'),(3,1,'2024-09-03','Completed','B','2025-01-15'),(4,1,'2024-09-03','Completed','A','2025-01-15'),
 (5,1,'2024-09-03','Completed','B+','2025-01-15'),(6,1,'2024-09-03','Completed','C','2025-01-15'),(7,1,'2024-09-03','Completed','C','2025-01-15'),(8,1,'2024-09-03','Completed','F','2025-01-15'),
 (9,1,'2024-09-03','Completed','B','2025-01-15'),(17,1,'2024-09-03','Completed','B','2025-01-15'),(18,1,'2024-09-03','Completed','B+','2025-01-15'),(19,1,'2024-09-03','Completed','A-','2025-01-15'),(20,1,'2024-09-03','Completed','B-','2025-01-15'),
 (1,2,'2024-09-03','Completed','B+','2025-01-15'),(2,2,'2024-09-03','Completed','C','2025-01-15'),(13,2,'2024-09-03','Completed','B','2025-01-15'),(14,2,'2024-09-03','Completed','B-','2025-01-15'),
 (9,3,'2024-09-03','Completed','A-','2025-01-15'),(10,3,'2024-09-03','Completed','B','2025-01-15'),(13,3,'2024-09-03','Completed','B','2025-01-15'),
 (13,1,'2024-09-03','Completed','C+','2025-01-15');
INSERT INTO registration(student_id,section_id,registration_date,registration_status,final_grade,outcome_date) VALUES
 (1,4,'2025-02-03','Completed','A','2025-06-15'),(2,4,'2025-02-03','Completed','B','2025-06-15'),(3,4,'2025-02-03','Completed','B','2025-06-15'),(4,4,'2025-02-03','Completed','A','2025-06-15'),
 (5,4,'2025-02-03','Completed','B','2025-06-15'),(6,4,'2025-02-03','Completed','C+','2025-06-15'),(7,4,'2025-02-03','Completed','F','2025-06-15'),(9,4,'2025-02-03','Completed','B-','2025-06-15'),
 (17,4,'2025-02-03','Completed','B','2025-06-15'),(18,4,'2025-02-03','Completed','B','2025-06-15'),(19,4,'2025-02-03','Completed','A-','2025-06-15'),(20,4,'2025-02-03','Completed','C','2025-06-15'),
 (1,5,'2025-02-03','Completed','B','2025-06-15'),(13,5,'2025-02-03','Completed','B','2025-06-15'),
 (1,7,'2025-02-03','Completed','B','2025-06-15'),(4,7,'2025-02-03','Completed','A-','2025-06-15'),
 (2,8,'2025-02-03','Completed','B','2025-06-15'),(13,8,'2025-02-03','Completed','C+','2025-06-15'),
 (8,6,'2025-02-03','Completed','C+','2025-06-15');
INSERT INTO registration(student_id,section_id,registration_date,registration_status,final_grade,outcome_date) VALUES
 (1,9,'2025-09-03','Completed','B+','2026-01-15'),(2,9,'2025-09-03','Completed','C','2026-01-15'),(4,9,'2025-09-03','Completed','A','2026-01-15'),(13,9,'2025-09-03','Completed','B','2026-01-15'),
 (17,9,'2025-09-03','Completed','B','2026-01-15'),(18,9,'2025-09-03','Completed','B+','2026-01-15'),(19,9,'2025-09-03','Completed','A','2026-01-15'),(20,9,'2025-09-03','Completed','C+','2026-01-15'),
 (9,10,'2025-09-03','Completed','B','2026-01-15'),(7,27,'2025-09-03','Completed','C','2026-01-15');
INSERT INTO registration(student_id,section_id,registration_date,registration_status,final_grade,outcome_date) VALUES
 (1,11,'2026-02-03','Completed','B','2026-06-15'),(2,11,'2026-02-03','Completed','C','2026-06-15'),(4,11,'2026-02-03','Completed','A','2026-06-15'),
 (1,12,'2026-02-03','Completed','B','2026-06-15'),(2,12,'2026-02-03','Completed','F','2026-06-15'),
 (1,13,'2026-02-03','Completed','B+','2026-06-15'),(4,13,'2026-02-03','Completed','A-','2026-06-15'),(13,13,'2026-02-03','Completed','B-','2026-06-15'),
 (20,12,'2026-02-03','Withdrawn',NULL,NULL);

INSERT INTO registration(student_id,section_id,registration_date,registration_status,final_grade,outcome_date) VALUES
 (1,28,'2026-06-22','Completed','B+','2026-08-15'),(4,28,'2026-06-22','Completed','A-','2026-08-15'),(1,29,'2026-06-22','Completed','B','2026-08-15');

-- Academic exceptions (scope: student + course version + term + type)
INSERT INTO academic_exception(exception_id,student_id,course_version_id,exception_type,term_id,approval_status,approved_by_user_id,approval_date,reason) VALUES
 (1,5,11,'Prerequisite Waiver',5,'Approved',3,'2026-08-20','Transfer credit for data structures pending evaluation'),
 (2,6,11,'Prerequisite Waiver',5,'Rejected',3,'2026-08-21','Insufficient evidence of prior coursework'),
 (3,7,10,'Prerequisite Waiver',5,'Pending',NULL,NULL,'Requested by advisor'),
 (4,20,14,'Corequisite Waiver',5,'Approved',2,'2026-08-25','Lab seat shortage; student takes lab next term'),
 (5,3,10,'Prerequisite Waiver',4,'Approved',3,'2026-01-20','Valid for Spring 2026 only');

-- Current-term enrolments (run through full validation). Pair CS330+CS331 is one deferred co-requisite unit.
INSERT INTO registration(student_id,section_id,registration_date,registration_status) VALUES
 (1,14,'2026-08-25','Enrolled'),(4,14,'2026-08-25','Enrolled'),(5,14,'2026-08-26','Enrolled'),   -- CS310 full (cap 3); Youssef via waiver
 (1,15,'2026-08-26','Enrolled'),(1,16,'2026-08-26','Enrolled'),                                    -- concurrent co-requisites
 (2,21,'2026-08-27','Enrolled'),                                                                   -- Mona retakes CS301 after F
 (4,17,'2026-08-27','Enrolled');                                                                   -- Laila: CS320 via equivalent CS250
COMMIT;

DO $$
DECLARE r record; m bigint;
BEGIN
  FOR r IN SELECT c.table_name t, c.column_name col FROM information_schema.columns c
           WHERE c.table_schema='public' AND c.is_identity='YES' LOOP
    EXECUTE format('SELECT COALESCE(max(%I),0) FROM %I', r.col, r.t) INTO m;
    EXECUTE format('SELECT setval(pg_get_serial_sequence(%L,%L), %s, %s)', r.t, r.col, GREATEST(m,1), (m>0)::text);
  END LOOP;
END $$;
