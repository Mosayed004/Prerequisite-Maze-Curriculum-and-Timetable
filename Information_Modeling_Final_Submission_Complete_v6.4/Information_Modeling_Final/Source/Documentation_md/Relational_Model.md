# Relational Model

## The Prerequisite Maze · Information Modeling V6

This is the logical relational model with its physical trace to the implemented base relations. Each schema uses **<u>bold underlined primary keys</u>**. An asterisk marks a foreign key and a question mark marks a nullable attribute. The FK target is listed under the relation. Column names match the implemented relations. The physical ERD adds PostgreSQL types and the DBML includes implemented keys and FK actions.

## Dependency criterion

The dependency review uses the approved business rules and declared alternate identities. In the key list, “each key → remaining attributes” stands for the dependency from each listed minimal key to all other facts in its relation. It does not imply that every declared index is a key. Minimal means that no proper subset still identifies a row under the stated rules. For a dependency with a non-prime right side, 3NF requires the determinant to be a superkey. The course shorthand is that facts depend on the key, the whole key and nothing but the key.

All 24 academic and administrative base relations have atomic attributes at their chosen grain. Each listed alternative key is non-null and minimal under the stated facts. The descriptions below identify why there is no additional partial or transitive dependency in those relations. Foreign references can determine facts in another relation without duplicating those facts in the referring row. These conclusions are conditional on the stated domain rules.

Audit Event is a technical history store. Its two optional attributes hold whole serialized source-row evidence snapshots, each a single document value. V6 stores the actor and event time separately. Subject and action are calculated in a view from snapshot keys and presence. The technical note below gives the dependency analysis and the correction.
## Admission and degree plan

### Academic Program

**academic_program**(**<u>program_id</u>**, program_name, degree_type, department)

**Minimal keys.** `(program_id)`, `(program_name, degree_type, department)`. **FK targets.** None.

**Dependencies and 3NF.** Each listed key determines the remaining attributes. The full name–degree–department combination distinguishes programs. No component alone determines the other components.

### Curriculum Version

**curriculum_version**(**<u>curriculum_version_id</u>**, program_id\*, version_name, effective_start_date, effective_end_date?)

**Minimal keys.** `(curriculum_version_id)`, `(program_id, version_name)`. **FK targets.** `program_id → academic_program.program_id`.

**Dependencies and 3NF.** Each listed key determines the remaining attributes. Edition and intake dates describe the whole version. A version name can recur across programs.

### Student

**student**(**<u>student_id</u>**, admission_curriculum_id\*, full_name, email, admission_date, academic_status)

**Minimal keys.** `(student_id)`, `(email)`. **FK targets.** `admission_curriculum_id → curriculum_version.curriculum_version_id`.

**Dependencies and 3NF.** Each listed key determines the remaining attributes. The name, immutable admission edition, admission date and status describe the student. Program is reached through the admission edition.

### Curriculum Requirement

**curriculum_requirement**(**<u>requirement_id</u>**, curriculum_version_id\*, course_version_id\*, requirement_category)

**Minimal keys.** `(requirement_id)`, `(curriculum_version_id, course_version_id)`. **FK targets.** `course_version_id → course_version.course_version_id`, `curriculum_version_id → curriculum_version.curriculum_version_id`.

**Dependencies and 3NF.** Each listed key determines the remaining attributes. The classification belongs to the curriculum–required-version pair. Neither foreign key alone determines it.

### Elective Category

**program_elective_category**(**<u>elective_category_id</u>**, curriculum_version_id\*, category_name, minimum_required_credits)

**Minimal keys.** `(elective_category_id)`, `(curriculum_version_id, category_name)`. **FK targets.** `curriculum_version_id → curriculum_version.curriculum_version_id`.

**Dependencies and 3NF.** Each listed key determines the remaining attributes. The curriculum–category-name pair determines the minimum. A name shared by other editions does not determine the minimum.

### Elective Category Course

**elective_category_course**(**<u>elective_category_course_id</u>**, elective_category_id\*, course_version_id\*)

**Minimal keys.** `(elective_category_course_id)`, `(elective_category_id, course_version_id)`. **FK targets.** `course_version_id → course_version.course_version_id`, `elective_category_id → program_elective_category.elective_category_id`.

**Dependencies and 3NF.** Each listed key determines the remaining attributes. The category–allowed-version pair identifies the membership. No course title or credit is copied to it.

## Course catalog and rules

### Course

**course**(**<u>course_id</u>**, course_code)

**Minimal keys.** `(course_id)`, `(course_code)`. **FK targets.** None.

**Dependencies and 3NF.** Each listed key determines the remaining attributes. The stable code and the course identifier each identify the same subject.

### Course Version

**course_version**(**<u>course_version_id</u>**, course_id\*, version_label, course_title, credit_hours, course_description?, effective_start_date, effective_end_date?, version_status)

**Minimal keys.** `(course_version_id)`, `(course_id, version_label)`. **FK targets.** `course_id → course.course_id`.

**Dependencies and 3NF.** Each listed key determines the remaining attributes. Title, description, credits, dates and status describe an edition. Course code alone cannot determine those facts.

### Course Prerequisite

**course_prerequisite**(**<u>prerequisite_id</u>**, target_course_version_id\*, required_course_version_id\*, minimum_required_grade?)

**Minimal keys.** `(prerequisite_id)`, `(target_course_version_id, required_course_version_id)`. **FK targets.** `required_course_version_id → course_version.course_version_id`, `target_course_version_id → course_version.course_version_id`.

**Dependencies and 3NF.** Each listed key determines the remaining attributes. Minimum grade belongs to the ordered target–required pair. Neither version alone determines the threshold.

### Prerequisite Alternative Group

**prerequisite_alternative_group**(**<u>alternative_group_id</u>**, target_course_version_id\*, group_description)

**Minimal keys.** `(alternative_group_id)`. **FK targets.** `target_course_version_id → course_version.course_version_id`.

**Dependencies and 3NF.** Each listed key determines the remaining attributes. The group identifier determines the target and description. A description or target need not be unique.

### Prerequisite Alternative

**prerequisite_alternative**(**<u>alternative_id</u>**, alternative_group_id\*, required_course_version_id\*)

**Minimal keys.** `(alternative_id)`, `(alternative_group_id, required_course_version_id)`. **FK targets.** `alternative_group_id → prerequisite_alternative_group.alternative_group_id`, `required_course_version_id → course_version.course_version_id`.

**Dependencies and 3NF.** Each listed key determines the remaining attributes. The group–qualifying-version pair identifies the membership. There are no additional descriptive facts.

### Course Co-requisite

**course_corequisite**(**<u>corequisite_id</u>**, course_version_id\*, corequisite_course_version_id\*)

**Minimal keys.** `(corequisite_id)`, `(course_version_id, corequisite_course_version_id)`. **FK targets.** `corequisite_course_version_id → course_version.course_version_id`, `course_version_id → course_version.course_version_id`.

**Dependencies and 3NF.** Each listed key determines the remaining attributes. Each ordered pair names one rule. Apart from identification, the relation carries no descriptive facts.

### Course Equivalency

**course_equivalency**(**<u>equivalency_id</u>**, source_course_version_id\*, satisfies_course_version_id\*, approval_status, approval_date?)

**Minimal keys.** `(equivalency_id)`, `(source_course_version_id, satisfies_course_version_id)`. **FK targets.** `satisfies_course_version_id → course_version.course_version_id`, `source_course_version_id → course_version.course_version_id`.

**Dependencies and 3NF.** Each listed key determines the remaining attributes. Approval status and date describe the ordered source–satisfied pair. The reverse direction is a separate decision.

## Timetable and enrolment

### Academic Term

**academic_term**(**<u>term_id</u>**, academic_year, term_name, start_date, end_date, registration_opens_on, registration_closes_on)

**Minimal keys.** `(term_id)`, `(academic_year, term_name)`. **FK targets.** None.

**Dependencies and 3NF.** Each listed key determines the remaining attributes. Year and term name together determine the teaching period and the registration window. Opening and closing dates are stored facts, not fixed computations from term start.

### Course Section

**course_section**(**<u>section_id</u>**, course_version_id\*, term_id\*, section_number, capacity, section_status)

**Minimal keys.** `(section_id)`, `(course_version_id, term_id, section_number)`. **FK targets.** `course_version_id → course_version.course_version_id`, `term_id → academic_term.term_id`.

**Dependencies and 3NF.** Each listed key determines the remaining attributes. The course version, term and section number together identify the offering. Capacity and status describe that offering.

### Classroom

**classroom**(**<u>classroom_id</u>**, building, room_number, capacity)

**Minimal keys.** `(classroom_id)`, `(building, room_number)`. **FK targets.** None.

**Dependencies and 3NF.** Each listed key determines the remaining attributes. The whole building–room number pair determines the room capacity.

### Section Meeting

**section_meeting**(**<u>meeting_id</u>**, section_id\*, classroom_id\*, day_of_week, start_time, end_time)

**Minimal keys.** `(meeting_id)`, `(section_id, day_of_week, start_time)`. **FK targets.** `classroom_id → classroom.classroom_id`, `section_id → course_section.section_id`.

**Dependencies and 3NF.** Each listed key determines the remaining attributes. A section, weekday and start time determine the end and room. Room capacity belongs to Classroom; the term belongs to Course Section.

### Instructor

**instructor**(**<u>instructor_id</u>**, full_name, email, department)

**Minimal keys.** `(instructor_id)`, `(email)`. **FK targets.** None.

**Dependencies and 3NF.** Each listed key determines the remaining attributes. The staff identifier and unique email each determine the instructor’s name and department.

### Instructor Assignment

**section_instructor_assignment**(**<u>assignment_id</u>**, section_id\*, instructor_id\*, teaching_role)

**Minimal keys.** `(assignment_id)`, `(section_id, instructor_id)`. **FK targets.** `instructor_id → instructor.instructor_id`, `section_id → course_section.section_id`.

**Dependencies and 3NF.** Each listed key determines the remaining attributes. Teaching role belongs to the section–instructor pair. A person can serve in different roles across sections.

### Offering Availability Decision

**course_offering_availability**(**<u>availability_id</u>**, course_version_id\*, term_id\*, availability_status)

**Minimal keys.** `(availability_id)`, `(course_version_id, term_id)`. **FK targets.** `course_version_id → course_version.course_version_id`, `term_id → academic_term.term_id`.

**Dependencies and 3NF.** Each listed key determines the remaining attributes. The course-version–term pair determines the availability decision. Neither version nor term alone determines it.

### Registration

**registration**(**<u>registration_id</u>**, student_id\*, section_id\*, registration_date, registration_status, final_grade?, outcome_date?)

**Minimal keys.** `(registration_id)`, `(student_id, section_id)`. **FK targets.** `section_id → course_section.section_id`, `student_id → student.student_id`.

**Dependencies and 3NF.** Each listed key determines the remaining attributes. The student–section pair determines registration date and the current outcome. Completed status requires a recorded date and grade but does not determine their values. Attempt order is derived in a view.

## Academic administration

### Academic User

**academic_user**(**<u>academic_user_id</u>**, full_name, email, user_role, account_status)

**Minimal keys.** `(academic_user_id)`, `(email)`. **FK targets.** None.

**Dependencies and 3NF.** Each listed key determines the remaining attributes. Account details and role describe the account. Role does not determine the person or the account status.

### Academic Exception

**academic_exception**(**<u>exception_id</u>**, student_id\*, course_version_id\*, exception_type, term_id\*?, approval_status, approved_by_user_id\*?, approval_date?, reason?)

**Minimal keys.** `(exception_id)`. **FK targets.** `approved_by_user_id → academic_user.academic_user_id`, `course_version_id → course_version.course_version_id`, `student_id → student.student_id`, `term_id → academic_term.term_id`.

**Dependencies and 3NF.** Each listed key determines the remaining attributes. Scope, reason and decision describe a particular request. Repeated requests can share the same scope. An Approved status requires an approver but does not determine the approver’s identity.

### Audit Event

**audit_log**(**<u>audit_id</u>**, changed_by, changed_at, old_data?, new_data?)

**Minimal keys.** `(audit_id)`. **FK targets.** None.

**Dependencies and 3NF.** Each event ID determines actor, event time and the two optional snapshots. A subject or snapshot does not determine the actor or time; events may repeat identical evidence. One source-row snapshot does not determine the next snapshot. No other nontrivial domain FD between the stored attributes is imposed. The actor and time are event facts, while each serialized snapshot is one historical evidence value.

## Physical cross-check and audit correction

The final native PostgreSQL 18.6 catalog has **24 base tables, 116 columns, 24 primary keys, 21 alternate unique constraints, 31 foreign keys, 34 checks and 11 secondary indexes**. Report views and derived values are outside the base-relation count. Term follows Section in the Meeting relation; attempt order is a view value.

The earlier Audit Event stored `table_name`, `record_id` and `action` alongside its source snapshots. For trigger-produced events, `(old_data, new_data) → (table_name, record_id, action)`: the available snapshot contains either registration_id or exception_id, and the presence or absence of each snapshot distinguishes insert, update and delete. Two no-change updates were observed with different audit IDs and the same snapshot pair, establishing that the determinant was not a superkey. The dependent fields were not prime. Under the documented event rules this was a genuine 3NF violation; merely using JSON was not the proof.

The final schema removes those three stored derived fields. `v_audit_details` reconstructs the former subject, action and metadata from the retained evidence. A CHECK requires at least one snapshot, another per snapshot verifies the single subject kind, and an update must name the same subject on both sides. The stored event identifier is the sole candidate key; the snapshot pair does not determine the actor or timestamp. The event snapshot is a single serialized row as observed, with its internal attributes already modeled in the corresponding domain relations; it holds no repeating child group. The event store does not require independently updating the subject facts inside an archived document. No other non-key determinant is identified under these stated dependencies.

This yields 3NF for all 24 modeled base relations under the stated business and event dependencies. The derived read view can expose redundant display fields without storing them. The native audit acceptance probe reconstructed distinct update events, inserted and deleted exception events, and rejected empty snapshots and unauthorized audit view access. See `Evidence/V6_Final/native_report_checks.txt`.

**Teaching basis.** Section 4 Topics 1–4, including the candidate-key example. Section 8 Activity 1 for key notation. Chapter 1 Activity 12 for the distinction between logical and physical descriptions. The companion normalization document shows two worked UNF-to-3NF decompositions.
