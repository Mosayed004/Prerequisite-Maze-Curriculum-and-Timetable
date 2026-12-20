# The Prerequisite Maze · Information Modeling V6

The faculty database preserves each student's admission curriculum, stores course versions and directed approvals, and manages sections, meetings, prerequisites, registrations, grades and withdrawals. V6 contains 24 base tables and 31 foreign keys. The implemented PostgreSQL database and the Python domain prototype are distinct from the proposed five-service bonus architecture.

## Deliverables

- `Documentation/Solution_Document.pdf` — business problem, 15 proposed client questions with assumptions, 24 definitions, 31 pairs of relationship sentences, decisions.
- `Diagrams/Conceptual_ERD.pdf` and `Physical_ERD.pdf` (also PNG), `Documentation/Relational_Model.pdf` and `Normalization.pdf` — models, keys and dependencies, two raw-form decompositions, and physical representation. The final Audit Log derives its subject and action in a view.
- `Documentation/Problems_Faced.pdf` — documented observed issues, corrections and lessons.
- `Database/` — runnable DDL, seed, 11 reports, core/role tests, normalization checks and independent verification.
- `Bonus/Bonus_Design.pdf` — eight-page proposed design, with architecture, ownership, communication, six class diagrams, sequence and security. The editable sources and Python prototype accompany it.
- `Evidence/V6_Final/` — final native logs and report checks. `Evidence/V6_Core/` contains the earlier V6 phase handoffs and results. `Evidence/Historical_V5/` contains V5 reference evidence, clearly separated from the final run.

See `Submission_Guide.pdf` for the assignment mapping and `Evidence/Final_Submission_Audit.md` for the current validation inventory.

## Run on a disposable PostgreSQL installation

Use native PostgreSQL (verified on Windows PostgreSQL 18.6), psql and a newly initialized, separately identified disposable cluster/database. Use the test database owner for the seed's historical outcomes and validation. Role definitions are cluster-wide, so test in a dedicated cluster. Confirm your connection target before running anything.

From the Database directory, with the disposable cluster connected, execute `psql -X -v ON_ERROR_STOP=1 -d im_v6_disposable -f run_all.sql`. The script runs 01 through 07 in order and stops on errors; the DDL refuses a populated public schema. In pgAdmin execute the numbered scripts in order and omit psql-specific meta commands where unsupported. The submission has no reset script. Do not apply it to user data.

| File | Purpose |
| --- | --- |
| 01_schema.sql | 24 base relations, constraints, views and transaction guards |
| 02_seed.sql | Deterministic valid sample, including explicit historical outcomes |
| 03_queries.sql | Q1–Q3 mandatory and Q4–Q11 additional reports |
| 04_tests.sql | 70 core cases |
| 05_roles_and_security.sql | Six group roles, role grants, RLS and audit |
| 06_role_tests.sql | 68 role cases |
| 07_normalization_demo.sql | Two independent worksheet tuple comparisons |
| Verification/verify_core.py | V5/V6 behavior comparison and eight native concurrent scenarios |
| Verification/verify_reports.py | All report statements checked on independent expected results and controlled observations |

Python verification requires Python 3 and psycopg v3. The report verifier takes `--directory <disposable cluster data directory> --port <port> --user <owner> --database im_v6_disposable`. The core verifier accepts separate freshly loaded V5, V6 and concurrency database names through `--v5`, `--v6`, `--concurrency`; usage is printed by `--help`. It verifies the cluster data directory. The concurrency target must be separate because its winning transactions are committed. Run the read-only prototype from the root with `python -B Bonus/Prototype/crosscheck.py "host=127.0.0.1 port=<port> user=<owner> dbname=im_v6_disposable"`.

The reports intentionally pin 12 December 2026 and a planning horizon of 15 June 2027. Q11 defaults to CS302 and allows changing the session cancellation selection to a named course; it is a read-only comparison. For live analysis choose a valid cutoff, horizon and course. Native final checks include an end-to-end CS101 cancellation scenario with one candidate changing from feasible to blocked and an already-eligible control. The bounded planning method returns uncertain when the available evidence cannot establish a path.

## Academic rules and scope

Students retain their immutable admission edition. A different course version satisfies a requirement only through a direct approved mapping. The timetable uses weekday and start/end as the slot on Section Meeting. A section must be scheduled and assigned before opening. Registration uses authoritative locks in the single database; role-granted write paths enforce prerequisite/seat limits, co-requisite and lifecycle rules. The six staff group roles are NOLOGIN. Instructors require a trusted application identity for scoped RLS; management reads aggregate data. A privileged owner may perform fixture/import operations outside ordinary user permissions.

The final normalization assessment covers all 24 base relations under the documented business and event dependencies. Audit snapshots are retained evidence values; derived identity/action are projected by v_audit_details. Two-way worksheet tuple checks supplement the lossless-decomposition reasoning.

## Provenance

Official Information Modeling assignment, Idea 5; Chapter 1 (model separation); Section 4 (normalization); Sections 8–10 (ER relationships); Section 1 (UML). V5 and earlier V6 evidence is preserved by phase. Native final runs are identified in Evidence/V6_Final. PGlite observations in historical review belong to that environment. No service, API, gateway, broker, or GUI is deployed. The project and documentation used AI assistance (V5 historical sources and Codex V6), PostgreSQL/PLpgSQL, Python/psycopg, Graphviz, PlantUML, DBML and ReportLab. Design pattern vocabulary follows the course and the established Gamma et al. pattern catalogue. All editable files are provided for discussion and reproduction. The PDF builders in Source/tools use rendered diagram SVGs via PDFIMG. The academic builder also uses Segoe UI and Consolas font files (IM_FONT_DIR can identify their folder). Every team member must be able to explain the whole model; oral discussion and surprise change remain live assessment.

