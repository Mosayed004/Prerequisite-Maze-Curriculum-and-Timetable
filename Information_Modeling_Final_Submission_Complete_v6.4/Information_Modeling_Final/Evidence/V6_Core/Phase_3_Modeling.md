# V6 Phase 3 verification and handoff

F13–F18 are complete in the academic artifacts. Phase 3 changes are limited to the V6 Solution Document, Relational Model, Normalization and academic guide sources/PDFs, the ERD sources/PDFs/PNGs, the physical DBML, and this verification record. The DDL, seed, reports, tests, prototype, bonus design and historical evidence were not edited in this phase.

## Academic checks

- Chapter 1 Activity 12 distinguishes conceptual, logical and physical modeling. Section 4 Topics 1–4 provide the normalization and candidate-key method. Section 8 Activities 1–2 and 4–10, Section 9 Activities 3 and 6–9, and Section 10 provide the entity-definition, paired-sentence, optionality and resolved-relationship method.
- The two ERDs contain the same 24 classes/tables and the same 31 numbered relationships. Two FK relationships have optional participation at the one end. R30 covers optional term scope for Academic Exception and R31 covers its optional decision maker. The single Audit Event class records technical history without a live subject FK.
- Catalog comparison on the existing disposable native PostgreSQL 18.6 V6 instance matched 24 base tables, 119 columns, 24 primary keys, 21 alternate keys, 31 foreign keys and actions, 31 check constraints and 12 independent indexes to the parsed DBML. DBML parsing, validation and interpretation reported zero errors and warnings. Defaults, nullability and identity flags were compared. PostgreSQL-specific trigger behavior remains in the DDL.
- The logical 3NF assessment covers 23 domain relations under the stated dependencies. The retained technical audit table has a deliberate payload redundancy. In a rolled-back native probe, two no-change Registration updates produced two distinct audit IDs with one distinct combination of source table, old snapshot and new snapshot, and one distinct subject ID. See the dependency note in the Relational Model and `Database/01_schema.sql` at the Audit Event definition and trigger function. No structural modification was made.
- Both UNF through 3NF examples give determining intersections for their binary splits and a reconstruction argument for independent repeating groups. The earlier V6 two-way tuple checks are supplementary example evidence.
- The generated PDFs and ERD images were rendered and visually inspected. All 31 R-numbers were found in each ERD PDF and the Solution Document. The V5 directory still matches the 76 files in its ZIP.

## Phase 5 cancellation acceptance

`Database/Verification/verify_core.py`, function `graduation`, already contains a controlled feasible-to-blocked case. With the same student, as-of date and horizon, the fixture requires `feasible` before cancelling course ID 1 and `blocked` afterward. A completed-credit control remains `eligible`. The earlier native acceptance log recorded F03 passing. Rerun this fixture in Phase 5 and retain the result together with Q11's end-to-end report output. The preview test checks the domain function used by Q11.

## Remaining scope

V5-era documentation outside this phase, including the retained problems log and some README/evidence references, still requires the planned reconciliation. The bonus design and final package remain pending. Phase 3 introduced no blocker for starting Phase 4 after approval.

