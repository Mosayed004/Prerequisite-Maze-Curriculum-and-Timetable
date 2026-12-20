# Solution Document
## The Prerequisite Maze · Idea 5

**Information Modeling V6 · Curriculum and Timetable**

## 1. Business problem and scope

A faculty needs to change its courses and degree plans while honoring the plan each student entered under. The registrar needs to determine whether a student can join a section, and the scheduler needs to allocate instructors, rooms and times without double booking. Advisors need to see missing requirements and determine whether a missing or cancelled offering would affect progress toward graduation.

The database covers course and curriculum versions, prerequisites, co-requisites, equivalencies, terms, sections, rooms, meetings, instructors, registrations, grades and retakes. It uses waivers and elective credit pools where they affect academic decisions. Payments, attendance, a learning management system and application interfaces are outside this model.

The three required SQL reports find missing prerequisites for a section (Q1), unavailable offerings that can block graduation (Q2), and room/time double bookings (Q3). Q11 compares graduation feasibility before and after a hypothetical cancellation. The reports and their additional cases are in `Database/03_queries.sql`.

## 2. Client interview questions and working assumptions

These are proposed interview questions with the assumptions used for V6. They are not evidence of a client interview or of client approval. The assignment explicitly fixes the student's original admission curriculum. Team choices refine the remaining policies.

| Question | Rule used in V6 |
| --- | --- |
| 1. What happens to a continuing student when the faculty adopts a new plan? | The student keeps the admission edition. Each new edition has a separate identity, and the requirements of an edition already used for admission are protected. |
| 2. Can a student receive a prerequisite or co-requisite waiver? | An approved waiver names the student and course version and may specify one term. Approval must be effective at the relevant date. |
| 3. Does any passing grade satisfy a prerequisite? | A rule can specify a minimum passing grade. Without one, D or a passing P satisfies the default scale. |
| 4. Can a student choose between prerequisites? | The student must satisfy one option in each alternative group, plus every mandatory prerequisite. |
| 5. What happens if a student withdraws from a co-requisite? | A supporting enrolment must be taken concurrently or an earlier qualifying pass must exist. A withdrawal that would leave an unmet co-requisite needs paired withdrawal or an approved waiver. A posted outcome for a companion in the same term records participation. |
| 6. Can an instructor teach several sections? | Yes, with no time overlap within the same term. |
| 7. Can two sections use the same room on the same day? | Yes, at nonoverlapping times. A meeting may start when the preceding meeting ends. |
| 8. Can a student join overlapping sections? | Enrolled sections in the same term must not overlap. A waitlist place consumes no seat and promotion rechecks enrolment. |
| 9. When may a different version or course satisfy a requirement? | A passing result for the named version counts directly. Any other version needs a direct approved mapping from the completed version to the required version. |
| 10. What makes a student academically eligible to graduate? | Satisfy every compulsory requirement and the minimum credits in each applicable elective category under the admission edition. Count only effective passing results. |
| 11. How should electives contribute credit? | Each category lists permitted course versions. Within the pool count one completed course once at its earned credit value. A completion source cannot count in two independent requirements of the same plan. |
| 12. What happens when a section is cancelled or a student repeats a course? | Cancel active enrolments and waitlist places while retaining their records; preserve completed results. A resolved failure, drop, withdrawal or administrative cancellation can permit a later attempt. An unresolved Incomplete blocks a repeat. |
| 13. When is a section ready to open? | It needs an effective approved course version, a meeting and an instructor. A section may have several instructors and meetings. |
| 14. Can a section or room capacity be reduced? | A section limit cannot fall below enrolment or exceed room capacity. A room cannot be reduced below the capacity of an effective reservation it serves. |
| 15. When is enrolment available and how far ahead are reports evaluated? | Each term has a registration window with an exclusive closing date. Planning uses an explicit reporting date and inclusive horizon. The supplied examples use 12 December 2026 and 15 June 2027. |

## 3. Approved rules and where they take effect

| Area | Implementation |
| --- | --- |
| Admission | The Student holds one permanent link to Curriculum Version. The Program follows from that version. An admission date must be within the intake interval and the version must specify a compulsory requirement. The database protects the rules of versions already used for admission. |
| Offerings and dates | A logical time slot is the weekday, start and end of a Section Meeting. A section belongs to one term. A draft may have no meeting or instructor. Opening checks the timetable, instructor and version requirements; the registration command separately enforces the term window and offering decision. |
| Academic results | A prerequisite is evaluated using effective results from a prior academic period. No later result can authorize earlier registration. Registration identity is fixed. A transfer records the change through a drop and a new or existing destination registration in one transaction. |
| Meeting capacity | Enrolled registrations consume seats. Waitlisted registrations do not. Meeting checks apply the section limit and room limit. Time overlap is checked within a term for rooms, instructors and enrolled students. |
| Cancellation and credit | Section cancellation closes active and waitlisted places while retaining records. Completed results remain credited. Co-requisite checks apply to affected remaining enrolments. |
| Progress and planning | Q7 and Q10 evaluate current credit, including zero elective credit. Q2 distinguishes missing scheduled supply, a full current-only offering, and insufficient scheduled elective credits within the horizon. Q11 distinguishes eligible now, feasible with a compatible path and conditional seats/passes, blocked, and uncertain. A result outside the available planning evidence stays uncertain. |

**Policy boundaries.** A future plan is evaluated within the horizon and does not reserve a seat. The model records an organizational role and an academic exception approver where applicable. It does not model service identities or application authentication in the conceptual ERD.

## 4. Entity classes

Each definition identifies one instance and explains how to distinguish it from other instances of the same class.

### Admission and degree plan

| Entity class | One instance represents | Distinguished by |
| --- | --- | --- |
| Academic Program | A degree pathway offered by an academic department. | The combination of program name, degree type and department. |
| Curriculum Version | A named edition of a program’s degree requirements, with a period during which students may enter it. | Its academic program and edition name. |
| Student | A person admitted to study under one edition of a program’s degree requirements. | The student number. The institutional email also uniquely identifies the student in this model. |
| Curriculum Requirement | A compulsory course requirement of a particular curriculum edition. Its category classifies the requirement. | The curriculum edition and required course version. |
| Elective Category | A named group of permitted choices with a minimum credit total in one curriculum edition. | The curriculum edition and category name. |
| Elective Category Course | Permission to use a particular course version in an elective category. | The category and permitted course version. |

### Course catalog and rules

| Entity class | One instance represents | Distinguished by |
| --- | --- | --- |
| Course | A subject that may be taught under successive editions of its syllabus. | Its course code. |
| Course Version | One edition of a course, with its own title, credit value and period of use. | The course and edition label. |
| Course Prerequisite | A rule requiring prior completion of a particular version, possibly at a specified minimum grade, before taking another version. | The target version and required prior version, in that order. |
| Prerequisite Alternative Group | One group of choices for a target version. Satisfying one item meets that group; all of the target’s groups must be met. | Its group reference. Two groups for the same target can have the same description. |
| Prerequisite Alternative | One course version that can satisfy a particular alternative group. | The group and qualifying course version. |
| Course Co-requisite | A rule permitting a required companion version to have been passed earlier or to be taken in the same term as the target version. | The target version and companion version, in that order. |
| Course Equivalency | A decision that completion of a source version may be recognized toward a named version, subject to approval. | The source and satisfied course versions, in that order. |

### Timetable and enrolment

| Entity class | One instance represents | Distinguished by |
| --- | --- | --- |
| Academic Term | A teaching period with a defined interval and registration window. | The academic year and term name. |
| Course Section | One offering of a particular course version in a term, for a cohort with a seat limit. | The course version, term and section number. |
| Classroom | A room in which teaching can take place, with a seating capacity. | The building and room number. |
| Section Meeting | A weekly time slot in a room reserved for one section. | The section, weekday and starting time. |
| Instructor | A member of the teaching staff who can teach sections. | The staff identifier or unique institutional email. |
| Instructor Assignment | The appointment of an instructor to teach one section in a stated role. | The section and instructor. |
| Offering Availability Decision | A decision on whether a particular course version may be offered in a term. | The course version and term. |
| Registration | A student’s place or recorded attempt in a particular section, with its status and, when completed, its outcome. | The student and section. A retake in another section is a different registration. |

### Academic administration

| Entity class | One instance represents | Distinguished by |
| --- | --- | --- |
| Academic User | An academic staff account authorized for a stated function, such as deciding a waiver. | The account reference or unique email. |
| Academic Exception | A request to waive a prerequisite or co-requisite for one student and one course version, optionally limited to one term. | The request reference. A later request can have the same scope. |
| Audit Event | One recorded change to a registration or academic exception, with the actor, time and available before and after snapshots. | The event reference, even when multiple actions affect the same record. |

## 5. Relationship sentences

Each numbered pair matches the two ends of one relationship in the conceptual ERD. All are one-to-many in maximum cardinality. “May” indicates optional participation. The diagram uses the ordinary minimum over the entity class. Conditions for admission and publication are stated separately below.

| Relationship | One direction | Other direction |
| --- | --- | --- |
| R01 · offers | Each Academic Program may offer one or more Curriculum Versions. | Each Curriculum Version must be offered by one Academic Program. |
| R02 · admission edition | Each Curriculum Version may be followed by one or more Students as their admission edition. | Each Student must follow one Curriculum Version as the admission edition. |
| R03 · specifies | Each Curriculum Version may specify one or more Curriculum Requirements. | Each Curriculum Requirement must be specified by one Curriculum Version. |
| R04 · required version | Each Course Version may be required by one or more Curriculum Requirements. | Each Curriculum Requirement must require one Course Version. |
| R05 · defines | Each Curriculum Version may define one or more Elective Categories. | Each Elective Category must be defined by one Curriculum Version. |
| R06 · lists | Each Elective Category may list one or more Elective Category Courses. | Each Elective Category Course must be listed in one Elective Category. |
| R07 · permitted version | Each Course Version may be permitted by one or more Elective Category Courses. | Each Elective Category Course must permit one Course Version. |
| R08 · has edition | Each Course may be represented by one or more Course Versions. | Each Course Version must represent one Course. |
| R09 · target version | Each Course Version may be governed by one or more Course Prerequisites. | Each Course Prerequisite must govern one Course Version as its target. |
| R10 · prior version | Each Course Version may be required by one or more Course Prerequisites. | Each Course Prerequisite must require one Course Version as prior study. |
| R11 · governs target | Each Course Version may be governed by one or more Prerequisite Alternative Groups. | Each Prerequisite Alternative Group must govern one Course Version as its target. |
| R12 · lists choice | Each Prerequisite Alternative Group may list one or more Prerequisite Alternatives. | Each Prerequisite Alternative must be listed in one Prerequisite Alternative Group. |
| R13 · qualifying version | Each Course Version may qualify under one or more Prerequisite Alternatives. | Each Prerequisite Alternative must qualify one Course Version. |
| R14 · target version | Each Course Version may be governed by one or more Course Co-requisites. | Each Course Co-requisite must govern one Course Version as its target. |
| R15 · companion version | Each Course Version may be required as a companion by one or more Course Co-requisites. | Each Course Co-requisite must require one Course Version as its companion. |
| R16 · source version | Each Course Version may be recognized as the source of one or more Course Equivalencies. | Each Course Equivalency must recognize one Course Version as its source. |
| R17 · satisfied version | Each Course Version may be satisfied by one or more Course Equivalencies. | Each Course Equivalency must specify one Course Version that it satisfies. |
| R18 · is offered as | Each Course Version may be offered as one or more Course Sections. | Each Course Section must offer one Course Version. |
| R19 · schedules | Each Academic Term may schedule one or more Course Sections. | Each Course Section must be scheduled in one Academic Term. |
| R20 · includes meeting | Each Course Section may include one or more Section Meetings. | Each Section Meeting must be included in one Course Section. |
| R21 · hosts | Each Classroom may host one or more Section Meetings. | Each Section Meeting must be hosted in one Classroom. |
| R22 · has assignment | Each Course Section may be covered by one or more Instructor Assignments. | Each Instructor Assignment must cover one Course Section. |
| R23 · assigns instructor | Each Instructor may be appointed by one or more Instructor Assignments. | Each Instructor Assignment must appoint one Instructor. |
| R24 · covers version | Each Course Version may be covered by one or more Offering Availability Decisions. | Each Offering Availability Decision must cover one Course Version. |
| R25 · applies in term | Each Academic Term may be covered by one or more Offering Availability Decisions. | Each Offering Availability Decision must cover one Academic Term. |
| R26 · holds | Each Student may hold one or more Registrations. | Each Registration must be held by one Student. |
| R27 · receives registration | Each Course Section may receive one or more Registrations. | Each Registration must be received for one Course Section. |
| R28 · beneficiary | Each Student may be named in one or more Academic Exceptions. | Each Academic Exception must name one Student. |
| R29 · waiver scope | Each Course Version may be covered by one or more Academic Exceptions. | Each Academic Exception must cover one Course Version. |
| R30 · optional term scope | Each Academic Term may be covered by one or more Academic Exceptions. | Each Academic Exception may cover one Academic Term. |
| R31 · optional decision maker | Each Academic User may be recorded as decision maker for one or more Academic Exceptions. | Each Academic Exception may record one Academic User as decision maker. |

### Participation, resolved relationships and transferability

- Draft Course Sections may exist without meetings or instructor assignments. **Each open Course Section must include one or more Section Meetings. Each open Course Section must be covered by one or more Instructor Assignments.** The individual meeting and assignment participation still follows R20–R23.
- **Each Curriculum Version used for a new admission must specify one or more Curriculum Requirements.** Draft editions need not be complete. An empty alternative group has no option that could satisfy it.
- **Each approved Academic Exception must be approved by one authorized Academic User.** The approval relationship across all exception states remains optional. A termless exception is scoped by student and course version.
- Registration resolves Student–Course Section. Instructor Assignment resolves Instructor–Course Section. Curriculum Requirement resolves Curriculum Version–Course Version. Elective Category Course resolves Elective Category–Course Version. Prerequisites, co-requisites and equivalencies distinguish two roles of Course Version.
- Registration is dependent on its Student and Course Section. Neither parent link is transferable on the same registration. Student's admission curriculum is also mandatory and nontransferable. A draft meeting must belong to a section and cannot be moved to another section as the same record. Its room may change when the operation is permitted and the timetable checks pass.
- Audit Event retains the before/after record snapshots and may outlive any live subject row. The audit read view derives source, record ID and action from those snapshots. It has no foreign-key or mandatory live conceptual relationship to either possible source. Registration and Academic Exception are the two sources V6 audits.

## 6. Design decisions and rejected alternatives

| Chosen design | Alternative considered and reason for rejecting it |
| --- | --- |
| Separate Course from Course Version | Overwriting a course's title and credit value would change the meaning of past teaching and results. |
| Attach the original Curriculum Version directly to Student | A separate sequence of curriculum assignments would permit reassignment, which conflicts with the story. Storing Program again on Student would repeat a fact reached through Curriculum Version. |
| Use explicit approved directional mappings | Automatic equivalence between all versions or across a chain can grant credit that nobody approved. |
| Model a prerequisite group and its options | A list inside a single cell would obscure which alternatives belong together and would prevent normal FK checks. |
| Give each Registration one Student and one Course Section | A mutable section reference could rewrite the meaning of an attempt. A later attempt in a different section has its own record. |
| Store the time slot on Section Meeting | A separate fixed slot catalogue would impose a scheduling grid the faculty did not specify. Room and instructor checks use the section's term through the existing relationship. |
| Use compulsory requirements plus separate elective pools | Treating every allowed elective as compulsory would make an elective pool a list of mandatory subjects. |
| Report feasibility within a stated horizon | A claim about all future semesters or about guaranteed seats would depend on information unavailable to the model. |

## 7. Model and evidence guide

The conceptual diagram uses business entities, relationship roles and participation. The logical model uses relation schemas, keys and dependencies. The physical diagram and DBML show the implemented PostgreSQL base tables. The normalization report shows two raw forms and explains why their decompositions can be reconstructed.

The eleven queries and final native execution are saved under `Evidence/V6_Final/`. Historical V5 records are separately archived in `Evidence/Historical_V5/`. The actual Q11 statement was verified on a controlled feasible-to-blocked cancellation case, with an already-eligible control that retained completed credit.

**Surprise change preparation.** For a revised eligibility rule, identify the affected entities, roles, keys and relationship participation before proposing a table or query change. For example, making waivers expire affects the Academic Exception definition and waiver evaluation. It does not by itself add another entity.

**Teaching and tool sources.** Official Information Modeling Project, Idea 5; Chapter 1, Activity 12; Section 4, Topics 1–4; Section 8, Activities 1–2 and 4–10; Section 9, Activities 3 and 6–9, 13; Section 10, entity definition, paired relationships and transferability exercises. The catalog and the team's approved V6 decisions provide implementation facts. Editing, catalog comparison, diagram generation and rendering used AI assistance, Graphviz and ReportLab.
