# Normalization
## The Prerequisite Maze · Information Modeling V6

Section 4 teaches the order used here. First separate repeating groups and mixed values. Then remove dependencies on part of a candidate key. Finally remove dependencies through a non-key determinant. A candidate key must determine all attributes and be minimal.

The two worksheets below are representative forms for this business. Their structure is illustrative. The project did not receive original client forms. Identifiers in the examples are ordinary references needed to unambiguously reconstruct the forms.

**Notation.** Braces enclose repeating groups. A dependency written as “X → Y” means that any two valid rows agreeing on X agree on Y. S, T, V, C, I and R stand for Section, Term, Course Version, Course, Instructor and Classroom identifiers. P and CV stand for Program and Curriculum Version identifiers. Composite keys are shown in parentheses. Full V6 relations, types and FK targets are in the companion Relational Model.

## Form A. Section timetable worksheet

### UNF · Sections with independent meeting and teaching lists

A worksheet shows each section's term, course edition and capacity. It lists meeting slots and teaching assignments separately. A section can have two meetings and two instructors without indicating that a particular instructor leads a particular meeting.

```text
SECTION SHEET
Section S, SectionNumber, Capacity, SectionStatus
Term T, Year, TermName, Starts, Ends, Opens, Closes
Version V, VersionLabel, Title, Credits, Course C, CourseCode
{ SlotText (Weekday + Start + End), Room R, RoomLabel (Building + RoomNumber), RoomCapacity }
{ Instructor I, Email, Name, Department, TeachingRole }
```

**Seed example.** Section 15 offers CS330 v1, Compilers, in Fall 2026/2027. Its worksheet lists a Tuesday meeting at 09:00–10:30 in R101 and an instructor assignment to Dr. Amal Wagdy. The meeting and the assignment stay separate.

### 1NF · Atomic relations, one fact per row at each grain

Split RoomLabel into building and room number, and SlotText into weekday, start and end. Store one occurrence per independent repeating group. Repeating S is the link back to the section.

| Relation | Attributes | Candidate key used |
| --- | --- | --- |
| SectionHeader1 | S, SectionNumber, Capacity, SectionStatus, T, Year, TermName, Starts, Ends, Opens, Closes, V, VersionLabel, Title, Credits, C, CourseCode | S; also (V, T, SectionNumber) |
| Meeting1 | S, Weekday, Start, End, R, Building, RoomNumber, RoomCapacity | (S, Weekday, Start) |
| Teaching1 | S, I, Email, Name, Department, TeachingRole | (S, I); also (S, Email) |

Dependencies include T → term details, V → course-version details and C → CourseCode. In Meeting1, its key determines End and R; R determines the room details. In Teaching1, I and Email independently determine the instructor's details, while the assignment key determines TeachingRole.

### 2NF · Remove facts dependent on part of a key

- In SectionHeader1, T and V are each a proper subset of the natural key (V, T, SectionNumber). Extract **Academic Term** by T. Extract course version facts by V and separate **Course** by C, since C determines CourseCode and is part of the version's natural key (C, VersionLabel). The remaining **Course Section** records S, V, T, SectionNumber, Capacity and SectionStatus.
- In Teaching1, I alone determines Email, Name and Department, which repeat for every Section. Extract **Instructor**, keeping one I and Email per person. **Instructor Assignment** keeps (S, I) and TeachingRole.
- Meeting1 has no partial dependency under the stated facts. Room cannot be determined from S, Weekday, Start or any proper subset of that triple. The room can have meetings for several sections and the section can use several rooms.

### 3NF · Remove the room's facts from the meeting

The meeting key determines R, then R determines Building, RoomNumber and RoomCapacity. These room facts move to **Classroom**. **Section Meeting** has S, Weekday, Start, End and the FK R. The physical meeting identifier and the uniqueness of (S, Weekday, Start) coexist. The Section's term follows the Section relationship. Minutes derived from the time values are absent from the table.

**Final mapping.** The form uses `course_section`, `academic_term`, `course_version`, `course`, `instructor`, `section_instructor_assignment`, `section_meeting` and `classroom`. Each relation retains its original grouping key or has an equivalent declared key alongside its identifier. Model attributes beyond this worksheet, such as a course description, remain in their own relation.

### Why the decomposition preserves the form

For a binary split, the natural join is lossless under the stated dependencies if the shared attributes determine every attribute on at least one side.

| Split | Shared attributes and determining side |
| --- | --- |
| SectionHeader1 to section and term | T determines the Term fragment. |
| Header remainder to section and course details | V determines the course-version fragment. |
| Course details to Course Version and Course | C determines the Course fragment. |
| Teaching1 to assignment and instructor | I determines the Instructor fragment. |
| Meeting1 to meeting and room | R determines the Classroom fragment. |

The original section record carries two separate child collections. Rebuild each collection by joining its own relations and grouping by S, then attach both to the section header. An empty child collection remains empty. Joining all meetings and all instructors into one flattened grid would multiply them and would imply meeting-to-instructor facts the form does not record.

<!-- pagebreak -->

## Form B. Admission and degree-plan worksheet

### UNF · Student and original plan with nested requirements

A degree-plan worksheet displays an admitted student and the rules of the edition attached at admission. It has a list of compulsory requirements and a separate list of elective pools, each containing allowed versions.

```text
DEGREE PLAN SHEET
StudentID, Email, StudentName, AdmittedOn, Status
CV, EditionName, IntakeStart, IntakeEnd
Program P, ProgramName, DegreeType, Department
{ Version V, VersionLabel, Title, Credits, Course C, CourseCode, RequirementCategory }
{ CategoryName, MinimumCredits, { AllowedVersion V } }
```

**Seed example.** Student 1 follows CS-2019, which requires CS201 v1. The later CS-2023 edition requires CS201 v2. V6's separately approved v2-to-v1 equivalency can satisfy the original requirement without changing either edition.

### 1NF · Separate requirements, categories and allowed versions

| Relation | Attributes | Candidate key used |
| --- | --- | --- |
| AdmissionPlan1 | StudentID, Email, StudentName, AdmittedOn, Status, CV, EditionName, IntakeStart, IntakeEnd, P, ProgramName, DegreeType, Department | StudentID; also Email |
| Requirement1 | CV, V, VersionLabel, Title, Credits, C, CourseCode, RequirementCategory | (CV, V); also (CV, C, VersionLabel) |
| Category1 | CV, CategoryName, MinimumCredits | (CV, CategoryName) |
| AllowedVersion1 | CV, CategoryName, V | (CV, CategoryName, V) |

The edition key is not just its printable name. Two programs may have the same edition name. Likewise, the category minimum is determined by (CV, CategoryName), and different editions may reuse a category name with different credit targets.

### 2NF · Separate the qualifying course-version facts

In Requirement1, V determines title, credits and version identity details independently of CV. The key (CV, V) determines the RequirementCategory. Extract **Course Version** and **Course**, using C to retain the course code once, as in Form A. Keep (CV, V, RequirementCategory) in **Curriculum Requirement**. Category1 depends on its full key, and AllowedVersion1 has no facts outside its key. AdmissionPlan1 has two independent single-attribute candidate keys; its duplicated curriculum and program details are transitive dependencies considered in the next step.

### 3NF · Separate admission, curriculum edition and program facts

In AdmissionPlan1, StudentID determines CV. CV determines EditionName, IntakeStart, IntakeEnd and P. P determines ProgramName, DegreeType and Department. Extract **Curriculum Version** and **Academic Program**. In **Student**, keep the original admission edition as one FK. The program is obtained through that edition rather than stored on Student.

**Final mapping.** The form uses `student`, `curriculum_version`, `academic_program`, `curriculum_requirement`, `course_version`, `course`, `program_elective_category` and `elective_category_course`. The implemented category ID replaces the pair (CV, CategoryName) when an AllowedVersion row refers to a category. The pair remains unique, so the original form can be reconstructed unambiguously.

### Why the decomposition preserves the form

| Split | Shared attributes and determining side |
| --- | --- |
| Requirement1 to requirement and version details | V determines the version details. |
| Version details to Course Version and Course | C determines the Course fragment. |
| AdmissionPlan1 to Student and admission edition details | CV determines the edition and its program reference. |
| Edition details to Curriculum Version and Academic Program | P determines the Program fragment. |
| Allowed version membership to Elective Category | (CV, CategoryName) identifies one category. Its implemented identifier has a one-to-one correspondence with that declared candidate key. |

Reconstruct the edition's requirement list independently of its pools. Reconstruct each pool's permitted list through its category key and then attach the pools. Keep the admission header even when there are no elective pools. This preserves the parent and each repeating group without creating false requirement–elective pairs.

## Evidence and limits

- The binary joins above use determining intersections, rather than row-count equality, to justify losslessness. The distinction between the two independent lists applies even when a flattened report happens to show equal counts.
- `Database/07_normalization_demo.sql` compares independently specified tuples with reconstructed tuples using two-way `EXCEPT ALL`. The native V6 run recorded zero missing and zero extra tuples in both examples. Sample agreement is a functional check on those examples.
- The companion Relational Model reviews all 24 final base relations. The earlier stored audit subject and action were removed because the snapshots determine them. The audit read view preserves those derived fields without storing them. Neither PostgreSQL nor a sample dataset establishes that the stated dependencies cover future business policies.
