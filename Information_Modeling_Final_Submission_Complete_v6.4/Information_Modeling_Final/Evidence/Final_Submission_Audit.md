# V6 final validation record (Phase 5)

This is an execution and deliverable coverage record. Independent academic grading and individual oral assessment remain separate Phase 6/assessment work. No deployment verification is claimed for the proposed bonus architecture.

## Native execution

The final SQL ran from an empty disposable database on Windows, native PostgreSQL 18.6 (64-bit), using psql and Python/psycopg on a separate initialized test cluster. No existing user database was connected to or reset. The saved raw workflow, independent V5/V6 comparisons, eight overlapping-session tests, prototype parity and report-oracle checks are in V6_Final. Earlier PGlite and native results are dated by their retained historical directories. The core data fixture pins the report date to 2026-12-12 and horizon to 2027-06-15.

| Run | Observed result |
| --- | --- |
| Native schema/seed/queries/security/normalization workflow | Completed with ON_ERROR_STOP; eleven reports, 70 core passes, 68 role passes; two worksheet comparisons returned no missing or extra tuples. |
| Independent findings | Fourteen finding groups reproduced on V5 and passed on V6. |
| Native overlapping transactions | Eight passed, including READ COMMITTED room conflict and REPEATABLE READ stale writer rejection. |
| Python domain prototype | 780 eligibility pairs and 49 state pairs; zero mismatches. |
| Independent report checks | Q1 eight exact prerequisite blockers; Q2 three groups (CS210 ten, CS310 nine full current-only, Engineering Electives two); Q3 clean zero and positive observation one; all Q4–Q11 verified with expected seed facts and positive diagnostic cases. |
| Q11 selected cancellation | CS101 fixture: P5Candidate feasible → blocked (newly blocked); P5Eligible eligible → eligible. Q11 statement left data unchanged. Default CS302 report has 12 already blocked and four uncertain. |
| Audit and seed | Derived metadata reconstructed for insert/update/delete, forbidden writes and empty snapshots rejected; no orphan registrations; ordinary seed uses no trigger bypass. |

## Official coverage

| Requirement | Current artifacts / evidence |
| --- | --- |
| Story, entities, assumptions; >=10 questions | Solution document §§1–4; 15 proposed interview questions with assumptions and 24 business classes, immutable admission edition. |
| Two sentences per relationship; alternatives | Solution §§5–6, 31 pairs; conceptual ERD with roles, both ends, conditional participation notes. |
| Conceptual, relational 3NF and physical design | Conceptual/Physical ERD PDFs + PNGs, relational PDF, editable DOT/DBML; catalog matched 24 bases, 116 columns, 24 primary keys, 21 alternate unique keys, 31 FKs, 34 checks, 11 secondary indexes. 3NF reasoning given for all 24 under stated FDs; the audit metadata dependency was corrected by deriving values in a view. |
| Two raw forms UNF–3NF | Normalization PDF, two complete forms and determining intersections/independent group reconstruction; Database/07 and final output. |
| Runnable SQL, sample data >=15 in main tables | 01–02 and run_all.sql; Student 20, Course 20, Course Version 21, Section 39, Registration 70, Curriculum Requirement 40, Section Meeting 28, Course Prerequisite 18. Lookup/association tables have smaller scenario-driven populations. |
| >=8 SQL queries with results, including three mandatory | 03_queries.sql has eleven; native workflow and independently checked report output. |
| ≥5 actual problems with causes/fixes/lessons | Problems_Faced.pdf, 11 observed entries linked to native findings and retained historical evidence; includes harness lesson. |
| Tool disclosure and surprise change | README and Solution sources; live surprise change / understanding awaits team discussion. |
| 4–7 services; each table one owner; responsibilities/operations | Bonus p.1, JSON matches all 24 (6/7/7/1/3). |
| Architecture diagram and required cross-service query | Bonus pp.2–3, 28 labeled arrows; Q1 follows current SQL. |
| >=4 patterns, ≥1 architectural, ≥2 OO, and class diagrams | Bonus pp.4–6, three architectural and three OO patterns. |
| Critical flow, downtime behavior and security | Bonus pp.7–8 (revision protocol p.3); SQL local permissions verified, distributed protocol design walkthrough only. |
| ≤8 bonus pages | Eight-page PDF verified. |
| Individual work and defence | Pending oral examination; no mark awarded. |

## Findings closure for implementation and documentation

| ID | Closure evidence |
| --- | --- |
| F01 | Admission FK fixed, admitted plan protected. Native F01. |
| F02 | Missing/full/elective supply distinctions and expected Q2 lists. F02 + report checks. |
| F03 | Bounded before/after feasibility, actual Q11 controlled report. |
| F04 | Identity and history protected, atomic transfer rollback. F04. |
| F05 | Capacity checks on both directions; native capacity races. |
| F06 | Deferred affected-term co-requisite checks and paired withdrawal. F06. |
| F07 | Term-consistent instructor guard, Q4 excludes cancelled reservations; native conflict race and positive Q4. |
| F08 | Cycle protection and populated group retargeting blocked. F08. |
| F09 | Effective chronology and approved version use. F09. |
| F10 | Zero elective progress and double-credit guard. F10/Q7/Q10. |
| F11 | Incomplete and waitlist lifecycle. F11. |
| F12 | Publication/cancellation, capacity labels and cancelled reservation detection. F12/Q3/Q4/Q6. |
| F13 | Paired must/may sentences. Solution §5. |
| F14 | Correct ERD role and optional participation. Conceptual and physical sources. |
| F15 | Physical Section Meeting normalized; final audit snapshot dependency removed from base storage and metadata reconstructed in view. |
| F16 | Minimal keys and dependencies reviewed, redundant superkeys removed. Relational PDF. |
| F17 | Two lossless decomposition arguments and independent tuple fixtures. |
| F18 | Editable DBML aligned with final catalog and physical diagram. |
| F19 | Valid ordinary seed, independently controlled positive observations and accurate replication-role explanation. |
| F20 | Native concurrent outcomes, report oracles, Q11 end-to-end, completeness and prototype parity. |
| F21 | Problems report reconciled, original evidence preserved by revision. |
| F22 | Authoritative effective controls and pause/ack protocol; design walkthrough. |
| F23 | Local REG student coordination; core native student conflict test. |
| F24 | Keyed request/result design and explicit core duplicate-enrollment distinction. |
| F25 | Aggregate-only Management, restricted writes and trusted instructor identity; role and audit view probes. |
| F26 | Labeled matching architecture sources and diagram review; bonus eight pages. |

Known boundaries: future feasibility is conditional on the published horizon and supported data; uncertain cases remain uncertain. SQL role enforcement relies on trusted service identity for instructor scope. Native verification covers PostgreSQL 18.6; V6 was not executed on the previously reported native PostgreSQL 19 or on PGlite. The bonus design is not deployed. Oral discussion, surprise change and defence cannot be assessed by scripts. No academic mark prediction is part of this validation.

