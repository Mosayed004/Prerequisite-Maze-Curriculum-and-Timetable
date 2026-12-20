# V6 core implementation handoff

The SQL and prototype in this working copy supersede the V5 implementation. The copied solution, logical model, diagrams, bonus, archived outputs and PDF guides still describe V5. Use this directory's observed V6 logs for current execution evidence.

## Decisions for the Information Modeling phase

- Student has a mandatory, immutable admission curriculum reference. Program is derived through Curriculum Version. The former Student Curriculum Assignment table, period attributes and assignment audit trigger are gone. Admission is checked against intake dates and existing compulsory requirements. The rules of an in-use curriculum are frozen.
- A completion satisfies the same Course Version directly. Another version or course counts only with a direct approved mapping effective at evaluation. The seed explicitly approves CS201 v2 toward v1, and does not approve the reverse. Degree credit sources are disjoint across independent requirements. Within an elective pool, count a stable course once and use actual credits earned.
- Section Meeting holds a section reference, room, weekday and start/end time. Its term follows through Section. The physical table has neither the copied term nor stored minute values. Use section/weekday/start as a minimal alternate key, subject to the schedule invariant. Timetable mutations serialize via actual term and room row-version writes. Under Repeatable Read a stale writer must retry on serialization failure. Q3 checks the same business invariant independently.
- Registration keeps one attempt per student/section. Attempt display order is derived by view. A transfer changes two records atomically, with failure preserving the source seat. Incomplete has its own lifecycle status. Appointment of an instructor may be changed only where it does not conflict. Occupied sections retain meetings. Cancellation releases future room use and keeps administrative cancellation outcomes.
- Published sections require a meeting, an instructor and a valid course version. The term-wide window is date-based with an exclusive closing date and uses the faculty date for normal write sessions. The deterministic test-date setting is honored by the write path for the isolated superuser fixture session.
- Q2 distinguishes unavailable routes, a full current-only offering and insufficient scheduled elective credits. Q11 uses an explicit inclusive horizon. Feasible means a compatible section set was found, conditional on admission to those sections and passing. A prerequisite chain or alternate combination without a demonstrated path stays uncertain. It is not a long-horizon optimizer or a seat guarantee.
- Management is granted term aggregates. The instructor path continues to assume a trusted application supplies the identity context. Core permissions are implemented and tested; gateway and distributed identity remain bonus design.

## Artifacts to update after approval for the next phase

| Area | Affected copies |
|---|---|
| Business policies, definitions and paired relationship sentences | Source/Documentation_md/Solution_Document.md and Documentation/Solution_Document.pdf |
| Logical notation, keys and normalization reasoning | Source/Documentation_md/Relational_Model.md and Normalization.md, plus their PDFs |
| Conceptual and physical diagrams | Source/Diagrams/Conceptual_ERD.dot, Physical_ERD.dot and ERD.dbml, and outputs in Diagrams/ |
| Submission and evidence explanations | README.md, Source/Documentation_md/Submission_Guide.md and Problems_Faced.md, their PDFs, Evidence/Final_Submission_Audit.md and Evidence/Role_Test_Report.md |
| Bonus ownership, architecture, sequence and patterns | Source/tools/service_ownership.json and build_bonus_pdf.py, Source/Diagrams/architecture*.{puml,dot}, sequence_register.puml, applicable class diagram sources and Bonus/ design deliverables |

F13–F14, the documentation aspects of F15–F17, F18, the documentation aspects of F19–F21, and design F22–F26 remain for their approved phases. The F25 core SQL permissions are complete. The updated normalization demo is a tuple check on independent fixtures. A formal decomposition argument belongs in the next phase.

## Evidence and reproduction

- native_run_all.txt records the complete native V6 SQL run. The native process consumed all eleven reports, 70 core cases, 68 role cases and two reconstruction probes.
- native_acceptance.txt records V5 baselines and V6 acceptance by finding, followed by eight actual overlapping-session outcomes.
- native_prototype.txt records read-only native eligibility and status parity. native_environment.txt identifies the engine.
- This run used PostgreSQL 18.6 on Windows, a newly initialized localhost cluster on a separate port, with a dedicated temporary data directory and fresh databases for V5 comparison, V6 verification and committed concurrency fixtures. Existing databases and the V5 archive were outside the test target. PGlite evidence from the V5 review is separate. No V6 PGlite run is claimed.
- Run Database/run_all.sql with native psql from the Database directory on a fresh disposable database. Database/Verification/verify_core.py takes the exact expected disposable cluster data directory and connection port. It rolls ordinary cases back and commits selected concurrency fixtures only in the separately named fresh concurrency database. The Python verifier and prototype use psycopg v3. Neither is required to run the core SQL.

