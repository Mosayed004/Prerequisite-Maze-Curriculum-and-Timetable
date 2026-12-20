# Role / permission tests: test-by-test report (all 68 tests)

Produced from three real runs of the role-test script in a PostgreSQL 16.16 sandbox (the assistant's environment; **PostgreSQL 19 was not available**). The table summarises those runs; the raw rows of run B and C are in `Evidence/Problem_Evidence/`.

| Run | Session | Test harness | Tests | Passed | Failed |
|---|---|---|---:|---:|---:|
| **A** | superuser, roles created by `05_roles_and_security.sql` | final `06_role_tests.sql` | 68 | **68** | 0 |
| **B** | ordinary login that **cannot SET ROLE** into the six roles | **original** harness (earlier version of the script) | 63 | **31** | 32 |
| **C** | the same ordinary login | final harness | 68 | 9 | 59 |

## What the comparison shows
* **25 of the 31 passes in run B were vacuous**: tests expecting a denial (`ERR 42501` / `BLOCKED 42501`) passed because the *role switch itself* was refused, not because the role was refused the statement under test. Only 6 of the original 63 tests (catalog checks) were genuine in such a session.
* The 32 failures of run B are the tests that expect something to **succeed** (or a trigger to stop it): without the role switch the statement never ran. The security rules were not the cause.
* In run C the same session reports the cause explicitly: every affected test shows `SETUP ERROR: cannot SET ROLE <role>` and the server's message in `failure_detail`; only the 9 catalog checks pass (the original six plus 5 added: R93, R94, R97).
* 5 tests were added in the final audit (R93, R94, R95, R96, R97): policy definitions, instructor-to-instructor isolation, staff visibility and role attributes. The original 63 tests and their expectations are unchanged.

## Root cause of the original harness defect
`as_role()` and `move()` used one handler (`EXCEPTION WHEN OTHERS THEN RETURN 'ERR '||SQLSTATE`) around **both** `SET LOCAL ROLE` and the tested statement, so a refused role switch (SQLSTATE 42501) looked like the intended denial. The final harness separates the two steps. Other reporting defects fixed in the final audit: the summary counted a test with a NULL actual value as neither passed nor failed (now a failure, plus a completeness check), R02 read a view that only shows privileges visible to the current user (now the catalog ACLs), and R03/R63b looked objects up by name only (now schema-qualified).

## Per-test table
A / B / C = result in run A / B / C ("n/a" = the test did not exist in the original harness). "Role" = the role the test switches into (`catalog` = no role switch).

| Test | Purpose | Role | Kind of expectation | A | B | C | Notes |
|---|---|---|---|---|---|---|---|
| R01 | Six job-function roles exist and cannot log in | catalog | allowed / value check | PASS | PASS | PASS | catalog check, needs no role switch: genuine in every session |
| R02 | PUBLIC has no privileges on any table | catalog | allowed / value check | PASS | PASS | PASS | catalog check, needs no role switch: genuine in every session |
| R03 | RLS enabled on registration | catalog | allowed / value check | PASS | PASS | PASS | catalog check, needs no role switch: genuine in every session |
| R10 | report: may read non-personal student columns | r_report | allowed / value check | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R11 | report: may NOT read student e-mail | r_report | denied: privilege (42501) | PASS | PASS | FAIL | **vacuous in the original harness**: expects a denial, and the refused role switch looked like one |
| R12 | report: may NOT read audit_log | r_report | denied: privilege (42501) | PASS | PASS | FAIL | **vacuous in the original harness**: expects a denial, and the refused role switch looked like one |
| R13 | report: may NOT write | r_report | denied: privilege (42501) | PASS | PASS | FAIL | **vacuous in the original harness**: expects a denial, and the refused role switch looked like one |
| R14 | report: may read registrations through RLS staff policy | r_report | allowed / value check | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R20 | instructor (i3, assigned to sections 12,17,21,23): sees registrations of own sections only (none exist yet for 23) | r_instructor | allowed / value check | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R21 | instructor with no app.user_email sees nothing | r_instructor | allowed / value check | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R22 | instructor may grade own section (student 4, section 17) | r_instructor | allowed / value check | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R23 | instructor may NOT grade a section that is not theirs (RLS hides row) | r_instructor | allowed / value check | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R24 | instructor may NOT change registration student/section columns | r_instructor | denied: privilege (42501) | PASS | PASS | FAIL | **vacuous in the original harness**: expects a denial, and the refused role switch looked like one |
| R25 | instructor may NOT read student e-mail | r_instructor | denied: privilege (42501) | PASS | PASS | FAIL | **vacuous in the original harness**: expects a denial, and the refused role switch looked like one |
| R26 | instructor may NOT create exceptions | r_instructor | denied: privilege (42501) | PASS | PASS | FAIL | **vacuous in the original harness**: expects a denial, and the refused role switch looked like one |
| R30 | advisor may request an exception (status defaults to Pending) | r_advisor | allowed / value check | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R31 | advisor may NOT insert an already-Approved exception | r_advisor | denied: privilege (42501) | PASS | PASS | FAIL | **vacuous in the original harness**: expects a denial, and the refused role switch looked like one |
| R32 | advisor may NOT update/approve exceptions | r_advisor | denied: privilege (42501) | PASS | PASS | FAIL | **vacuous in the original harness**: expects a denial, and the refused role switch looked like one |
| R33 | advisor may NOT register students | r_advisor | denied: privilege (42501) | PASS | PASS | FAIL | **vacuous in the original harness**: expects a denial, and the refused role switch looked like one |
| R34 | advisor sees user name/role but not account e-mail | r_advisor | denied: privilege (42501) | PASS | PASS | FAIL | **vacuous in the original harness**: expects a denial, and the refused role switch looked like one |
| R40 | registrar registers an eligible student through fn_register | r_registrar | allowed / value check | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R41 | registrar request still obeys business rules (missing prerequisite) | r_registrar | allowed / value check | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R42 | registrar may NOT delete registrations (history preserved) | r_registrar | denied: privilege (42501) | PASS | PASS | FAIL | **vacuous in the original harness**: expects a denial, and the refused role switch looked like one |
| R43 | registrar may NOT read audit_log | r_registrar | denied: privilege (42501) | PASS | PASS | FAIL | **vacuous in the original harness**: expects a denial, and the refused role switch looked like one |
| R44 | registrar may NOT edit catalog rules | r_registrar | denied: privilege (42501) | PASS | PASS | FAIL | **vacuous in the original harness**: expects a denial, and the refused role switch looked like one |
| R45 | registrar may decide an exception (approver id must still be an eligible user) | r_registrar | allowed / value check | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R46 | registrar naming an instructor-role user as approver is still blocked by trigger | r_registrar | blocked: trigger (P0001) | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R47 | registrar may NOT rewrite student_id on an existing registration | r_registrar | denied: privilege (42501) | PASS | PASS | FAIL | **vacuous in the original harness**: expects a denial, and the refused role switch looked like one |
| R48 | registrar may NOT rewrite section_id on an existing registration | r_registrar | denied: privilege (42501) | PASS | PASS | FAIL | **vacuous in the original harness**: expects a denial, and the refused role switch looked like one |
| R50 | coordinator may add a course | r_coordinator | allowed / value check | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R51 | coordinator may NOT delete students | r_coordinator | denied: privilege (42501) | PASS | PASS | FAIL | **vacuous in the original harness**: expects a denial, and the refused role switch looked like one |
| R52 | coordinator may NOT write registrations | r_coordinator | denied: privilege (42501) | PASS | PASS | FAIL | **vacuous in the original harness**: expects a denial, and the refused role switch looked like one |
| R53 | coordinator may approve an exception | r_coordinator | allowed / value check | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R60 | admin may read the audit trail | r_admin | allowed / value check | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R64 | audit_log is append-only even for admin (no UPDATE) | r_admin | denied: privilege (42501) | PASS | PASS | FAIL | **vacuous in the original harness**: expects a denial, and the refused role switch looked like one |
| R65 | audit_log is append-only even for admin (no DELETE) | r_admin | denied: privilege (42501) | PASS | PASS | FAIL | **vacuous in the original harness**: expects a denial, and the refused role switch looked like one |
| R61 | trigger-written audit row survives a low-privilege caller (definer trigger) | r_registrar | allowed / value check | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R62 | PUBLIC cannot execute fn_register | catalog | allowed / value check | PASS | PASS | PASS | catalog check, needs no role switch: genuine in every session |
| R63 | All trigger functions except the instructor guard are SECURITY DEFINER with pinned search_path | catalog | allowed / value check | PASS | PASS | PASS | catalog check, needs no role switch: genuine in every session |
| R63b | The instructor guard is the one deliberate SECURITY INVOKER trigger function (it needs the caller identity) and has a pinned search_path | catalog | allowed / value check | PASS | PASS | PASS | catalog check, needs no role switch: genuine in every session |
| R70 | registrar can NOT change the student of a registration (privilege) | r_registrar | denied: privilege (42501) | PASS | PASS | FAIL | **vacuous in the original harness**: expects a denial, and the refused role switch looked like one |
| R71 | registrar can NOT change the section of an active registration (privilege) | r_registrar | denied: privilege (42501) | PASS | PASS | FAIL | **vacuous in the original harness**: expects a denial, and the refused role switch looked like one |
| R72 | registrar can NOT rewrite a Completed transcript row (privilege) | r_registrar | denied: privilege (42501) | PASS | PASS | FAIL | **vacuous in the original harness**: expects a denial, and the refused role switch looked like one |
| R73 | admin (broad grants): changing the student is stopped by the trigger | r_admin | blocked: trigger (P0001) | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R74 | admin: moving an Enrolled registration into a FULL section is rejected | r_admin | blocked: trigger (P0001) | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R75 | admin: moving it to a section with unmet prerequisites is rejected | r_admin | blocked: trigger (P0001) | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R76 | admin: moving it so that it creates a timetable conflict is rejected | r_admin | blocked: trigger (P0001) | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R77 | owner/superuser session: a Completed row cannot be moved to another section | owner/superuser session | blocked: trigger (P0001) | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R78 | owner/superuser session: a Completed row cannot be given to another student | owner/superuser session | blocked: trigger (P0001) | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R79 | a Dropped row keeps its section (cannot be moved) | r_admin | blocked: trigger (P0001) | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R80 | a legitimate, eligible, conflict-free section move (admin) is revalidated and allowed | r_admin | allowed / value check | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R81 | registrar legitimate work still allowed: grade one registration, drop another | r_registrar | allowed / value check | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R82 | registrar transfer = drop + fn_register of the other section still works | r_registrar | allowed / value check | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R83 | registrar can NOT insert a registration directly (e.g. a Completed grade row); only fn_register creates them | r_registrar | denied: privilege (42501) | PASS | PASS | FAIL | **vacuous in the original harness**: expects a denial, and the refused role switch looked like one |
| R84 | registrar can NOT change a student's program | r_registrar | denied: privilege (42501) | PASS | PASS | FAIL | **vacuous in the original harness**: expects a denial, and the refused role switch looked like one |
| R85 | registrar can still update a student's academic status | r_registrar | allowed / value check | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R86 | registrar can NOT re-point a curriculum assignment (only end it) | r_registrar | denied: privilege (42501) | PASS | PASS | FAIL | **vacuous in the original harness**: expects a denial, and the refused role switch looked like one |
| R87 | registrar can still end a curriculum assignment period | r_registrar | allowed / value check | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R88 | instructor may NOT withdraw a student (only Enrolled -> Completed with a grade) | r_instructor | blocked: trigger (P0001) | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R89 | instructor may NOT drop a student | r_instructor | blocked: trigger (P0001) | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R90 | instructor may NOT complete without a grade | r_instructor | denied: constraint/other error | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R91 | admin may NOT delete a Completed (history) registration | r_admin | blocked: trigger (P0001) | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R92 | registrar may still grade and withdraw (official outcomes): Enrolled -> Withdrawn | r_registrar | allowed / value check | PASS | FAIL | FAIL | needs the role switch: fails (original harness expected a success) |
| R93 | RLS policies on registration have exactly the intended names, commands and roles | catalog | allowed / value check | PASS | n/a | PASS | catalog check, needs no role switch: genuine in every session |
| R94 | instructor policies filter on app.user_email (USING, and WITH CHECK for UPDATE); the staff policy is unrestricted | catalog | allowed / value check | PASS | n/a | PASS | catalog check, needs no role switch: genuine in every session |
| R95 | staff roles registrar and advisor see ALL registrations through the staff policy | r_registrar | allowed / value check | PASS | n/a | FAIL | added in the final audit; needs the role switch |
| R96 | instructors are isolated from each other: i3 sees none of section 14 (taught by i1), i1 sees its 3 enrolments | r_instructor | allowed / value check | PASS | n/a | FAIL | added in the final audit; needs the role switch |
| R97 | no group role can bypass row-level security or the privilege system (no BYPASSRLS, SUPERUSER, CREATEROLE, CREATEDB, REPLICATION, LOGIN) | catalog | allowed / value check | PASS | n/a | PASS | catalog check, needs no role switch: genuine in every session |
