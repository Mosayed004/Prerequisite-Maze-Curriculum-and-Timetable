# Requirements Analysis

## Prerequisite Maze: Curriculum and Timetable Management System

## 1. Project Overview

The Prerequisite Maze: Curriculum and Timetable Management System is a university academic database project designed to manage academic programs, curriculum versions, courses, prerequisites, course offerings, student registrations, and timetable scheduling.

The system aims to provide a structured and reliable data model that supports academic planning, registration validation, and graduation progress analysis.

## 2. Business Problem

Universities manage complex academic structures involving students, courses, degree programs, curriculum versions, prerequisites, course offerings, and timetables.

These structures evolve over time, creating challenges in maintaining academic records and enforcing registration rules.

Students may attempt to register for courses without satisfying prerequisites, encounter scheduling conflicts, or discover that required courses are unavailable when needed for graduation.

Curriculum updates introduce additional complexity because existing students may need to remain under their original academic requirements while newly admitted students follow updated curricula.

The proposed system addresses these challenges through a well-designed relational database that maintains academic consistency, represents curriculum history, validates registration requirements, and supports graduation planning.

## 3. Business Goals

- Maintain accurate and consistent academic records.
- Organize academic programs and curriculum versions.
- Enforce prerequisite and co-requisite requirements.
- Preserve historical curriculum assignments.
- Support course registration and academic outcome tracking.
- Detect prerequisite violations.
- Identify required courses that lack future offerings.
- Detect room and timetable conflicts.
- Support graduation eligibility analysis.
- Improve academic planning and decision-making.

## 4. Stakeholders

### 4.1 Students

Students register for courses, review academic progress, and complete graduation requirements.

### 4.2 Academic Advisors

Advisors review student progress, prerequisite eligibility, and graduation planning.

### 4.3 Instructors

Instructors teach course sections and contribute to academic outcome records.

### 4.4 Department Administrators

Administrators maintain academic programs, curricula, courses, and scheduling information.

### 4.5 Registrar Staff

Registrar staff manage student academic records, registrations, and official course outcomes.

### 4.6 University Management

Management uses academic information to support planning and operational decisions.

## 5. Functional Requirements

**FR-01: Student Management**

The system shall maintain student identities, academic program assignments, admission information, and academic status.

**FR-02: Academic Program Management**

The system shall manage university academic programs and their associated degree requirements.

**FR-03: Curriculum Version Management**

The system shall support multiple versions of a curriculum and preserve the academic requirements associated with each version.

**FR-04: Course Management**

The system shall maintain course information, including course codes, titles, credits, and academic descriptions.

**FR-05: Prerequisite Management**

The system shall represent prerequisite relationships between courses and support the validation of prerequisite completion.

**FR-06: Co-requisite Management**

The system shall represent courses that must be completed or taken concurrently according to academic rules.

**FR-07: Curriculum Assignment**

The system shall associate each student with an applicable curriculum version and preserve that assignment when newer curriculum versions are introduced.

**FR-08: Course Offering Management**

The system shall manage academic terms, course sections, instructors, classrooms, capacities, and meeting schedules.

**FR-09: Student Registration**

The system shall record student registrations in course sections and maintain registration statuses.

**FR-10: Academic Outcomes**

The system shall record grades, course completion, withdrawals, failures, and retakes where applicable.

**FR-11: Prerequisite Violation Detection**

The system shall identify students who are registered in sections without satisfying the applicable prerequisite requirements.

**FR-12: Graduation Blocking Course Detection**

The system shall identify required courses that have no future scheduled offerings and may prevent students from completing their graduation requirements on time.

**FR-13: Timetable Conflict Detection**

The system shall detect overlapping room bookings and conflicting section schedules.

**FR-14: Course Equivalency Management**

The system shall represent approved course equivalencies across curriculum versions and support academic requirement evaluation.

**FR-15: Academic Progress Analysis**

The system shall support queries that evaluate completed courses and outstanding curriculum requirements.

## 6. Non-Functional Requirements

**NFR-01: Data Integrity**

The database shall enforce appropriate primary keys, foreign keys, unique constraints, check constraints, and other integrity rules.

**NFR-02: Normalization**

The relational schema shall be normalized to at least Third Normal Form (3NF), where applicable, to reduce redundancy and update anomalies.

**NFR-03: Historical Consistency**

Curriculum updates shall not unintentionally alter the academic requirements assigned to existing students.

**NFR-04: Query Reliability**

Academic validation and analysis queries shall produce consistent results based on the stored academic rules and records.

**NFR-05: Access Control**

Database access shall be restricted according to suitable privileges and responsibilities.

**NFR-06: Maintainability**

The database structure shall support understandable, maintainable, and extensible academic rules.

**NFR-07: Referential Integrity**

Relationships between students, programs, courses, curricula, sections, and registrations shall remain valid.

## 7. Assumptions

**A1.** Each student belongs to one active academic program at a time.

**A2.** Each student follows a specific curriculum version determined by the applicable admission or enrollment rules.

**A3.** Updating a curriculum does not automatically change the curriculum version assigned to existing students.

**A4.** A course may have one or more prerequisite requirements.

**A5.** Prerequisites must be satisfied before registration unless an authorized academic exception is explicitly recorded.

**A6.** Prerequisite rules may require a minimum passing grade when specified by the academic program.

**A7.** Course sections are offered during defined academic terms.

**A8.** Each scheduled section has a defined meeting time and classroom assignment.

**A9.** Classroom and instructor scheduling conflicts are considered invalid under normal scheduling rules.

**A10.** Students may retake courses according to applicable academic regulations.

**A11.** Approved course equivalencies may satisfy requirements across curriculum versions.

**A12.** Graduation eligibility depends on the student's assigned curriculum and completed academic record.

**A13.** Academic programs may contain required courses and elective requirements.

**A14.** Course availability in future terms is represented through scheduled course offerings.

**A15.** The project models academic policies through database structures and queries rather than implementing a complete university portal.

## 8. Questions for the Client

The following questions would be discussed with university stakeholders before finalizing the database design.

**Q1.** Can students change academic programs after enrollment?

**Q2.** Can prerequisite requirements be waived by authorized academic advisors?

**Q3.** Are prerequisites satisfied by any passing grade, or can each prerequisite specify a minimum grade?

**Q4.** Can a course have alternative prerequisite paths, such as passing either Course A or Course B?

**Q5.** Are co-requisites required to be taken simultaneously, or may they be completed beforehand?

**Q6.** Can instructors teach multiple sections during the same academic term?

**Q7.** Can classrooms host multiple sections at different times on the same day?

**Q8.** Are students ever permitted to register for courses with overlapping schedules?

**Q9.** How are course equivalencies approved and recorded?

**Q10.** What precise academic rules determine graduation eligibility?

**Q11.** Are elective requirements satisfied by a specific list of courses or by a minimum number of credits within categories?

**Q12.** How should cancelled sections and student withdrawals affect academic progress?

## 9. Proposed Decisions for Unanswered Questions

Since actual client responses are not available, the project will use documented assumptions for unresolved questions.

1. Prerequisite rules will be represented explicitly and evaluated using course completion records.
2. Alternative prerequisite paths will be supported where practical.
3. Co-requisite rules will be distinguished from prerequisite rules.
4. Curriculum versions will be maintained independently to preserve historical academic requirements.
5. Course equivalencies will be stored as explicit academic mappings rather than inferred automatically.
6. Registration conflicts will be detected using section schedules and student registrations.
7. Graduation analysis will consider the curriculum version assigned to each student.
8. Any academic exception or prerequisite waiver will require explicit authorization and recording.
9. Future course availability will be evaluated from scheduled offerings rather than assumed.
10. Business rules that cannot be fully enforced through declarative database constraints will be validated through SQL queries, transactions, or application-level logic.

## 10. Project Scope

### Included

- Requirements analysis.
- Conceptual ER modeling.
- Relational database design.
- Normalization through 3NF.
- PostgreSQL DDL implementation.
- Integrity constraints.
- Sample academic data.
- SQL validation and analytical queries.
- Prerequisite violation detection.
- Graduation-blocking course analysis.
- Timetable and room conflict detection.
- Optional service architecture and design-pattern analysis.

### Excluded

- A complete production-ready university web portal.
- Real student personal information.
- Payment processing.
- Learning management functionality.
- Attendance tracking.
- Full integration with external university systems.
- Production deployment and operational infrastructure.

## 11. Success Criteria

The project will be considered successful when:

- The conceptual and relational models represent the stated academic requirements.
- The relational schema satisfies at least 3NF where applicable.
- PostgreSQL can execute the schema without errors.
- Primary keys, foreign keys, and integrity constraints protect academic data.
- Sample data demonstrates normal and exceptional academic scenarios.
- Required SQL queries identify prerequisite violations, unavailable graduation-critical courses, and timetable conflicts.
- The project documentation clearly explains its assumptions, design decisions, and limitations.
