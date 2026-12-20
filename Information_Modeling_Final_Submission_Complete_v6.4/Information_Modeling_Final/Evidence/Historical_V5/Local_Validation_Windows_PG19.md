# Local validation record: Windows / PostgreSQL 19.0

**Evidence labels used in this package.** `EXECUTED LOCALLY` / `USER-REPORTED` (the owner ran it on the owner's machine; the assistant saw no raw output) · `INDEPENDENTLY VERIFIED` (the assistant ran or inspected it, always in the assistant's own environment, named next to the label) · `HISTORICAL` (from an earlier version of the package) · `NOT TESTED`.

## 1. Environment (USER-REPORTED)
Windows; PostgreSQL 19.0, x86_64-windows, 64-bit; database `academic_management`; pgAdmin 4. Not provided: Windows build, pgAdmin version, exact PostgreSQL build string, date, raw output or screenshots (none are included here). A build string seen in an earlier note ("compiled by msvc-19.44.35230") was never confirmed by the owner and is **not** used as a fact.

## 2. What the owner reported (EXECUTED LOCALLY, USER-REPORTED) and which scripts it applies to
The results below were obtained with the SQL scripts of `Project_Information_Modeling_Final_registration_guard_fix` (the "interim" scripts). **They do not describe the SQL in this final package**, which was changed afterwards (see `Final_Submission_Audit.md` §3).
| Interim script | Reported result |
|---|---|
| schema | executed; 25 tables |
| seed | executed; 20 students, 20 courses, 39 sections, 73 registrations |
| roles | executed; 6 roles |
| queries | executed (output not supplied) |
| core tests | **66 passed, 0 failed** |
| role/permission tests | **39 passed, 0 failed** |
| normalization demo | executed |

## 2b. Later report on the previous version of the final scripts (USER-REPORTED, PostgreSQL 19.0, database `academic_management_clean_test`)
01, 02, 03, 04 and 05 executed successfully; core tests **70 passed, 0 failed**; the six roles exist (`rolcanlogin = false`); after re-running 05 completely, row-level security is enabled on `registration` (not forced) and the policies `p_registration_staff`, `p_registration_instr_sel`, `p_registration_instr_upd` exist; `06_role_tests.sql` gave **28 passed, 34 failed, 63 total**, repeatably. The cause **in that environment is unconfirmed** (the failing test IDs were not supplied). The assistant reproduced the same symptom class in its own sandbox (a session unable to `SET ROLE`: 31/32) and found that the old test harness counted such a session's refusals as passes; see `Documentation/Problems_Faced.pdf` P13 and `Evidence/Role_Test_Report.md`. The scripts were then fixed (see §3).

## 3. Status of the CURRENT scripts on Windows / PostgreSQL 19: NOT TESTED
The final scripts (`Database/01_schema.sql` … `07_normalization_demo.sql`) have **not** been run on PostgreSQL 19 by anyone reporting to the assistant. Their only execution evidence is the assistant's Ubuntu / PostgreSQL 16.16 sandbox (`Final_Submission_Audit.md` §4). Please re-run them locally before submission:

| Step (pgAdmin Query Tool on an empty `academic_management`, or `psql -f run_all.sql`) | Expected result with the final scripts |
|---|---|
| `Database/01_schema.sql` | success; 25 tables |
| `Database/02_seed.sql` | success; 20 students, 20 courses, 39 sections, 73 registrations |
| `Database/03_queries.sql` | 11 result sets; Q2 returns `CS210`; Q3 returns 0 rows |
| `Database/04_tests.sql` | **70 passed, 0 failed** |
| `Database/05_roles_and_security.sql` | success; the messages include `self-verification passed (19 checks) in database "<your database>"`; 6 roles (if that line is missing nothing was applied) |
| `Database/06_role_tests.sql` | **68 passed, 0 failed, "all 68 tests ran"** (preflight notice first; if instead it stops with `cannot run meaningfully`, or any row shows `SETUP ERROR`, send the message and the `failure_detail` column) |
| `Database/07_normalization_demo.sql` | success; lossless check `t` |
| `Database/concurrency_tests.sh` (Git Bash/WSL, optional) | `RESULT A: PASS`, `RESULT B: PASS` |
Keep `SELECT version();` and the result grids as proof for the discussion. If any count differs, treat it as a finding and compare with `Evidence/Outputs/`.
