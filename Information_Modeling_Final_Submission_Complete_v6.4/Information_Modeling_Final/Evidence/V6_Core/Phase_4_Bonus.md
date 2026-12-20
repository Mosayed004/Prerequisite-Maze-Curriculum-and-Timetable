# V6 Phase 4 bonus verification and handoff

## Observed checks

- The service ownership JSON was compared with the 24-table Phase 3 native catalog inventory, DDL and DBML. There are five services and exactly one owner per table (SCS 6, CCS 7, SCH 7, REG 1, GOV 3). Nine of 31 foreign keys cross the proposed service boundaries.
- The architecture DOT and PlantUML were parsed and matched on all 28 labeled edges. The editable layout SVG contains a corresponding route for each edge. Solid synchronous arrows and dashed asynchronous arrows have payload labels and a key. All six class diagrams and the registration sequence rendered successfully with PlantUML. All eight pages of the bonus PDF were checked visually. Standalone architecture and sequence PNGs are renders of their PDF pages.
- Q1 was checked against Database/03_queries.sql and fn_prerequisite_blockers in Database/01_schema.sql. The design describes the current active/admitted cohort, date-effective grade and predecessor rules, explicit equivalencies and waivers, and only missing mandatory/alternative reason codes.
- Roles were checked against Database/05_roles_and_security.sql. Management reads aggregates, instructor RLS requires a trusted application identity, and administrator history/truncate privileges are restricted. The existing 70 core, 68 role, eight concurrent scenarios and 780/49 prototype comparison counts refer to Phase 2 native executions.
- The Phase 3 V6 archive was compared with the current copy. No database scripts or prototype files changed in Phase 4. V5 still matched all 76 files in its ZIP.

## Design walkthroughs (not deployed tests)

| Finding | Scenario | Expected design behavior |
|---|---|---|
| F22 | One remaining seat; concurrent SCH capacity reduction; a delayed SectionControlChanged arrives. | Ordered REG control locks serialize admission with pause and apply. Reject capacity below enrolled count; event updates only the query copy. An older revision cannot authorize enrollment. |
| F22 | SCH or REG fails after pause, before apply or acknowledgement. | Durable pending revision stays paused; retry/query by the same revision, never reopen from a stale event. Finalize the cancellation and room release after acknowledgement. |
| F23 | Same student requests two sections with overlapping meetings. | REG's local unique student-coordination record serializes both requests. The second sees the first committed enrollment and rejects the conflict. No Student row is locked in SCS. |
| F24 | Duplicate key in flight, lost response, changed payload, deterministic rejection, transient outage. | One local transaction performs the effect; identical key/payload replays stored response, changed payload conflicts, rejection saves only response, transient error rolls back for retry. |
| F25 | Student requests another student's record; management requests individual grades; instructor lacks a trusted identity. | Gateway/service scope denies other-student requests. SQL aggregate-only management privileges and scoped registration RLS support the role specification. |
| F26 | Compare event names, communication sources and roles across all diagrams and notes. | Both architecture graph sources and SVG routes match; two canonical event names appear in the pattern and sequence descriptions. |

F22–F26 are resolved in the bonus design scope. The distributed protocol, event transport, gateway, caches, service DBs and durable request result remain proposals. There was no new native or PGlite SQL execution during Phase 4.

## Phase 5 review items

- Audit Log has the documented technical redundancy from Phase 3: its record_id is recoverable from the source table and old/new snapshots on trigger-generated events. The Relational Model's 3NF conclusion covers 23 domain relations and excludes this technical table. Evaluate this against the official all-tables 3NF wording before final submission; GOV owns it once. No schema change was made in this phase.
- Rerun the independent Q11 feasible-to-blocked fixture and retain end-to-end query output as recorded in Phase_3_Modeling.md.
- Reconcile historical problems/evidence, README and the academic submission guide's Phase 3 bonus status with the current V6 outputs during final validation. Phase 5 awaits explicit approval.

