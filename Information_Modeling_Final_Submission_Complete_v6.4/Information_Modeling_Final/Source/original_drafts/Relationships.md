# Entity Relationships and Cardinalities

## Prerequisite Maze: Curriculum and Timetable Management System

## 1. Student — Academic Program

A student must belong to one academic program at a time, while an academic program may have zero or many students.

Cardinality: Program (1) — Student (0..N)

## 2. Academic Program — Curriculum Version

An academic program may have multiple curriculum versions, while each curriculum version must belong to exactly one academic program.

Cardinality: Program (1) — Curriculum Version (0..N)

## 3. Curriculum Version — Student Curriculum Assignment

A curriculum version may be assigned to many students, while each assignment references exactly one curriculum version.

Cardinality: Curriculum Version (1) — Assignment (0..N)

## 4. Student — Student Curriculum Assignment

A student may have multiple historical curriculum assignments, while each assignment belongs to exactly one student.

Cardinality: Student (1) — Assignment (1..N)

Business rule: A student may have only one active curriculum assignment at a time.

## 5. Curriculum Version — Curriculum Requirement

A curriculum version must contain one or more requirements, while each requirement belongs to exactly one curriculum version.

Cardinality: Curriculum Version (1) — Requirement (1..N)

## 6. Course — Curriculum Requirement

A course may appear in multiple curriculum versions, while each requirement references exactly one course.

Cardinality: Course (1) — Requirement (0..N)

## 7. Course — Course Prerequisite

A course may have multiple prerequisite relationships, while each prerequisite relationship identifies one target course.

Cardinality: Course (1) — Prerequisite (0..N)

## 8. Required Course — Course Prerequisite

A course may be required by many other courses, while each prerequisite relationship identifies one required course.

Cardinality: Course (1) — Prerequisite (0..N)

Business rule: A course cannot be its own prerequisite, and prerequisite cycles must be prevented.

## 9. Course — Course Section

A course may have many sections across academic terms, while each section represents exactly one course.

Cardinality: Course (1) — Section (0..N)

## 10. Academic Term — Course Section

An academic term may contain many course sections, while each section belongs to exactly one academic term.

Cardinality: Term (1) — Section (0..N)

## 11. Course Section — Section Meeting

A section may have one or more scheduled meetings, while each meeting belongs to exactly one section.

Cardinality: Section (1) — Meeting (1..N)

## 12. Classroom — Section Meeting

A classroom may host many meetings at different times, while each meeting uses exactly one classroom.

Cardinality: Classroom (1) — Meeting (0..N)

Business rule: Meetings assigned to the same classroom must not overlap.

## 13. Student — Registration

A student may have many registrations, while each registration belongs to exactly one student.

Cardinality: Student (1) — Registration (0..N)

## 14. Course Section — Registration

A section may have many registrations, while each registration refers to exactly one section.

Cardinality: Section (1) — Registration (0..N)

Business rule: A student must not have duplicate active registrations for the same section.

## 15. Instructor — Section Instructor Assignment

An instructor may teach multiple sections, while each assignment references exactly one instructor.

Cardinality: Instructor (1) — Assignment (0..N)

## 16. Course Section — Section Instructor Assignment

A section may have one or more instructor assignments, while each assignment belongs to exactly one section.

Cardinality: Section (1) — Assignment (1..N)

## 17. Course — Course Equivalency

A course may participate in multiple equivalency relationships as either the source or equivalent course.

Cardinality: Course (1) — Equivalency (0..N)

Business rule: Equivalencies must be approved before they are used to satisfy academic requirements.

## 18. Curriculum Version — Program Elective Category

A curriculum version may define multiple elective categories, while each elective category belongs to exactly one curriculum version.

Cardinality: Curriculum Version (1) — Elective Category (0..N)

## 19. Student — Academic Exception

A student may have multiple academic exceptions, while each exception belongs to exactly one student.

Cardinality: Student (1) — Exception (0..N)

## 20. Course — Academic Exception

A course may be associated with multiple academic exceptions, while each exception references one course.

Cardinality: Course (1) — Exception (0..N)

## 21. Course — Course Offering Availability

A course may have availability records across multiple academic terms, while each availability record references one course.

Cardinality: Course (1) — Availability (0..N)

## 22. Academic Term — Course Offering Availability

An academic term may contain availability records for many courses, while each availability record references one term.

Cardinality: Term (1) — Availability (0..N)

## 23. Prerequisite Alternative Group — Prerequisite Alternative

An alternative group may contain multiple alternatives, while each alternative belongs to exactly one group.

Cardinality: Alternative Group (1) — Alternative (1..N)

## 24. Course — Prerequisite Alternative Group

A target course may have multiple alternative prerequisite groups, while each group belongs to one target course.

Cardinality: Course (1) — Alternative Group (0..N)

## 25. Course — Prerequisite Alternative

A course may appear in multiple prerequisite alternatives, while each alternative identifies one required course.

Cardinality: Course (1) — Alternative (0..N)
