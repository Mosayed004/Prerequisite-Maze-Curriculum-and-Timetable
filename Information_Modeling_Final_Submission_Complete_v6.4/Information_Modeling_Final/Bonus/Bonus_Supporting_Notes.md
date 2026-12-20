# Bonus supporting notes — V6

The five services and all interfaces, caches, messaging, separate databases and coordination records described here are proposed application design. V6 actually runs as one PostgreSQL database, with a read-only Python domain prototype used to compare the eligibility rules and allowed status changes. The 24 business and administration tables are those of the V6 physical model. Internal technical records in the target design have owners but do not change that model.

## 1. Services and ownership

The authoritative list of responsibilities, operations and table owners is `Source/tools/service_ownership.json`. SCS owns six tables; CCS seven; SCH seven; REG one; GOV three. The Student table has one immutable admission curriculum reference; the program follows through its curriculum version. There is no curriculum-reassignment workflow. Domain IDs crossing a service boundary are logical references: validate them against the owner and retain referenced identities. SQL foreign keys in the single core database remain actual constraints.

- SCH owns the timetable and desired section definition, including the capacity and offering/term schedule. REG owns the effective admission capacity, effective registration status, seat count derived from enrolments and the transaction controlling them. The effective capacity is a coordinated policy revision, not a second independently writable Section table. A revision distinguishes proposed, paused and effective control.
- REG owns internal section-control, student-coordination, scoped request-result and outbox records, plus a display/query copy of section revisions. SCH owns its proposed change record and outbox. GOV owns processed event IDs for audit/notification deduplication. These are architectural technical records.
- SCS and SCH validate new curriculum requirements/sections against course versions through CCS. GOV checks effective scope and approver when deciding an exception. CCS owns approved equivalencies; version satisfaction is exact or by a direct effective approved mapping in the recorded direction.

## 2. Communication inventory

The architecture diagram uses solid blue for synchronous request/response and local data access, dashed orange for messages. All arrows carry these labels. Requests and responses are summarized on the same synchronous edge. Each service accesses only its own datastore.

| From | To | Label | Contract |
|---|---|---|---|
| Web, Mobile, Admin | Gateway | HTTPS / JWT | Route authenticated requests; keep the registration request key. |
| Gateway | Identity provider | OIDC / keys | Authenticate and verify token issuer/signature. |
| Gateway | SCS | students / plans | Admissions, profiles and immutable curriculum. |
| Gateway | CCS | courses / rules | Catalog and rule operations. |
| Gateway | SCH | schedule | Drafts, publication, capacity, cancellation. |
| Gateway | REG | register / results | Enrolment commands, academic record and Q1. |
| Gateway | GOV | waivers / audit | Authorized exception and audit operations. |
| SCS, SCH | CCS | version validation | Verify referenced version exists/is appropriate. |
| REG | SCS | students / status | Student identity, admission date and active status at decision/report cutoff; list active admitted candidates for Q1. |
| REG | CCS | rules / equivalents | Published target rules; currently effective, directed equivalencies. |
| REG | GOV | waivers | Effective student/course/optional-term approvals if needed; batch scopes for Q1. |
| SCH | REG | pause / apply / cancel | Versioned synchronous change and final acknowledgement for authoritative controls. |
| REG | SCH | schedule / assigned instructor | Obtain authoritative section/version/term dates and meeting schedule for reports when the copy is too old; verify staff grading scope. |
| REG | cache | version rules | Cache immutable published rule editions only. Effective equivalencies and waivers still require the authoritative response. |
| GOV | SCS | student contact | Contact lookup for notifications. |
| GOV | Email / SMS | notify | Send notifications after committed registration outcomes. |
| Each service | Its database | SQL | Local facts and applicable local technical records. |
| SCH via broker | REG | SectionControlChanged | Publish committed acknowledged schedule/control revision for read-side reporting. Consumer ignores old revisions. |
| REG via broker | GOV | RegistrationChanged | Registration ID, action, actor, before/after record snapshots and event ID; GOV records change and handles notification. |

Payment, maps and file storage are outside this model: there is no fee, geospatial or file-based evidence workflow. No external system is needed for seat allocation.

## 3. Cross-service Q1

The official query asks for students blocked from a section by missing prerequisites. In V6 `fn_prerequisite_blockers(section, day)` selects active students admitted by the date and returns only `PREREQ_MISSING` and `ALT_PREREQ_GROUP_UNSATISFIED` (with reasons). It does not filter for capacity or co-requisite failure. REG answers it by obtaining the target course version, term dates and identity from SCH (versioned read copy if current, otherwise synchronous refresh). Retrieve the eligible candidate population from SCS, the target version's mandatory and alternative rules and effective direct equivalencies from CCS, and batched effective prerequisite waiver scopes from GOV. From local registration history, REG obtains completed passing outcomes effective by the date from a prior completed academic period. A minimum grade applies when specified; satisfy every mandatory prerequisite and one option per alternative group, unless an effective in-scope waiver applies. Return candidate student ID, name and each missing-rule reason. This is a report at an explicit cutoff, so a provisional read copy is labeled with its revision; if essential facts cannot be obtained, signal an unavailable/incomplete report. It does not promise admission. No distributed SQL joins are proposed.

## 4. Effective section control and critical flow

1. For publication or material changes to the window, section, term-wide availability, capacity or cancellation affecting enrollment, SCH creates a pending revision and sends a synchronous pause for each affected section. The REG transaction locks the section control, persists Paused and acknowledges. This serializes with registrations. No proposed capacity or cancellation is presented as effective yet. A new section starts closed.
2. SCH validates schedule, approved version, room capacity, instructor assignments and any occupied-section restrictions. While controls are paused, REG checks a reduction against committed enrolled count. Cancellation is coordinated with affected co-requisite registrations: all necessary cancellation outcomes must be recorded in the same REG transaction, or an effective waiver must justify remaining enrollment. If the operation cannot preserve the rules, reject and keep the previous revision effective once coordination has restored it.
3. SCH stages the approved schedule revision durably, then calls REG to apply that exact revision. The REG transaction verifies the pause and revision, rechecks capacity/cancellation conditions, applies the effective controls, records any cancellation outcomes and returns an acknowledgement. A section cannot admit students under an older revision after that revision is paused. SCH records acknowledgement before finalizing its displayed effective state and releases a cancelled reservation after the acknowledgement. Only then can the committed schedule/control event be published. A failed or timed-out change is retried with the same revision. A durable paused record is recovered by querying and retrying that revision; it is not silently reopened. Replaying a successful apply returns the existing acknowledgement.
4. SectionControlChanged carries the section and effective revision. REG's consumer refreshes a reporting copy only and discards stale revisions. Events have at-least-once delivery. They do not apply seat or status changes. If SCH is down after a pause, enrollment stays paused. If it is down while an earlier effective revision is still in force, the design permits registration under that committed revision using REG's authoritative effective data; SCH cannot make a new effective change without REG's acknowledgement.

For enrollment, authentication and authorization precede an idempotency reservation keyed by caller, operation and client key. Compare canonical payload hash. A matching completed request returns the saved response, while the same key with a different payload returns conflict. Concurrent duplicate requests wait on the same unique row or retry; they cannot both perform the operation. For a new request REG locks its local coordination record for the student, then section controls in sorted ID order for the bundle. It gathers required current facts over service APIs at the decision cutoff and evaluates all academic rules against local history plus the requested bundle. Facts that may change, including student status, effective equivalents and relevant waivers, are obtained from the owner. The cutoff is the evaluation time; this design does not promise a global distributed snapshot of mutable facts.

Check Active status, Open and unpaused effective control, inclusive opening and exclusive closing, offering availability, effective approved course version, prior results/grade/alternative groups, direct approved equivalents, co-requisite bundle, retake status, timetable, and authoritative capacity. Waitlisted rows consume no seats. For each section count Enrolled records under the lock. Every enrollment admission, promotion, withdrawal, transfer, grade and capacity/control change touching these facts uses the same local transaction discipline. Persist each Registration and the stored response and outbox event together. No stored attempt number is needed. Save a deterministic rejection response alone; do not keep attempted business writes or events. For a transient service/database error roll back, so the same key may retry. A timeout after commit replays the saved outcome; a later withdrawal does not make the old key a new request.

## 5. Six patterns

| Pattern | Kind | V6 reason and UML source |
|---|---|---|
| API Gateway | Architectural | A single authenticated entry point for student registration and staff operations, routing by service and forwarding the request key. `class_1_api_gateway.puml` |
| Database per Service | Architectural | The student and section owners remain SCS and SCH; REG can serialize enrollment using its own coordination and effective control records and its registration history. `class_2_database_per_service.puml` |
| Publish–Subscribe with Transactional Outbox | Architectural | Confirmed registration changes produce audit/notification events and acknowledged section changes refresh reports. Producers save events with local facts, relay asynchronously; consumers remember event IDs. `class_3_publish_subscribe.puml` |
| Composite | Object-oriented | REG combines the nine rule checks (including RegistrationWindowRule) and reports their violations, supporting alternatives/co-requisites and seat limits. `class_4_composite_rules.puml` |
| State | Object-oriented | Registration context delegates allowed state changes to seven state classes. Enrolled may become Dropped, Withdrawn, Incomplete, Completed or Cancelled; Waitlisted may become Enrolled, Dropped or Cancelled; Dropped may re-enrol; Incomplete may become Completed. Completed, Withdrawn and Cancelled are terminal. A legal transition still requires the policy/seat guards. `class_5_state_registration.puml` |
| Strategy | Object-oriented | Ctx uses GradeScale for ranking and passing checks, with LetterGradeScale as the implemented policy. A different scale would be another implementation if later required. `class_6_strategy_grade_scale.puml` |

Use the class/operation boxes, generalization/realization, association/dependency and whole-part notation of Section 1 UML. The three object-oriented domain patterns appear in `Bonus/Prototype/registration_service.py`; the Registration context and distributed service/repository classes are proposed. The native Phase 2 prototype comparison recorded 780 seeded eligibility pairs and 49 status pairs with zero mismatches. It is domain parity evidence, not service or protocol execution.

## 6. Security and outage behavior

Students authenticate through the proposed gateway. Scope their own transcript and registration commands to their authenticated ID. No student DB role or login exists in the core SQL. Staff application role and route restrictions are checked by the gateway; the responsible service independently checks ownership and authorizes operations. Staff privileges in the native single-schema V6 implementation are the following.

| Actor | Permissions and enforcement |
|---|---|
| Student | Proposed REG/Gateway checks own records and requests. |
| Advisor | `r_advisor` reads authorized academic data including registration records, requests a waiver through limited insert; no approval or audit access. |
| Instructor | `r_instructor` sees own-section registrations via RLS using trusted `app.user_email`, reads student IDs/names but not email, records Enrolled-to-Completed or Incomplete and finalizes Incomplete-to-Completed. Grant and invoker trigger restrict writes. A trusted application must set the identity transaction-locally after verifying JWT and check the instructor assignment; instructors must not receive direct SQL logins. The core student ID/name grant is not row-scoped. |
| Registrar | `r_registrar` reads academic records (excluding audit), admits students with original curriculum, updates permitted profile/status, calls register/bundle/transfer/waitlist and records grades/withdrawals; decides waivers. No direct registration insert/delete/identity update. |
| Coordinator | `r_coordinator` maintains catalog, curriculum and schedule through constraints/triggers; may decide exceptions and read registrations, cannot write registrations directly. |
| Administrator | `r_admin` has broad academic administration subject to database guards; may record outcomes and use registration functions; cannot directly insert/delete or change registration identity, truncate domain tables, or modify/delete/truncate audit rows. Audit is readable. Owner/superuser remains outside ordinary role restrictions. |
| Management | `r_report` reads term enrollment aggregates using `v_management_term_enrolments`; no direct individual grades or exceptions. |

The core permissions are implemented in `05_roles_and_security.sql` and the final native suite passed 68 role cases. GOV owns Audit Event; `v_audit_details` reconstructs table, record and action from retained snapshots. The audit view follows the base table's access policy. Gateway, scoped service identity, external authentication, and the above per-service storage controls are architectural proposals.

| Failure | Design behavior |
|---|---|
| SCS or required CCS fact unavailable | Roll back and return retryable 503. Cached immutable rule edition may be used; effective mappings must be available when needed. |
| GOV unavailable | If rules pass without waivers, continue; if a required waiver fact cannot be determined, retryable 503. |
| SCH unavailable | Continue only with an unpaused committed effective control and required facts already known; if report or instructor authorization needs fresh schedule, signal unavailable. Paused controls stay closed pending the same revision recovery. |
| REG DB/transaction unavailable | No partial commit; retry same key. If commit result is unknown, replay the stored result when available. |
| Broker or notification endpoint unavailable | Local enrollment/result/outbox commit can succeed. Relay retries; GOV deduplicates event IDs and retries notification without modifying enrollment. |
| Gateway or identity provider unavailable | Cannot accept a new unauthenticated request; return/retry. A previously authenticated request accepted before a timeout uses its same key. |

## 7. Verification scope

The official system design is at most eight pages; it contains service ownership, architecture, Q1 communication, six pattern class diagrams, registration sequence, failure behavior and security. The editable architecture layout SVG, DOT and PlantUML share the arrow inventory. The approved changes are design-only. Final native evidence is in `Evidence/V6_Final/`; earlier V6 phase checks are in `Evidence/V6_Core/`.

The final core Audit Log stores event identity, actor, time and snapshots. The prior derived metadata fields were removed in final validation; the audit read view reconstructs them. GOV still owns this table once. This correction is reflected in the V6 Relational Model and native report checks.
