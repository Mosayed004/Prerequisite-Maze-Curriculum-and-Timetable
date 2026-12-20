# Final V6 database role test record

The final native run of Database/05_roles_and_security.sql completed all 19 deployment self-verification checks. Database/06_role_tests.sql completed 68/68 role cases. See V6_Final/native_run_all.txt for the original case-by-case expected/actual results and V6_Final/native_report_checks.txt for additional isolated audit-view and reporting checks.

The current groups are r_admin, r_registrar, r_coordinator, r_advisor, r_instructor and r_report. Registration's staff and scoped instructor policies apply to the designated groups. Management sees the term enrollment aggregate, not individual grades or exceptions. Admin and registrar use controlled registration entry points and restricted outcome fields. The instructor grade guard allows completion/incomplete and finalization only, with a trusted application identity and own-section scope. The owner/superuser remains privileged.

The normalized audit storage and v_audit_details preserve the event record and derived lookup; admin can read, and registrar/coordinator and management cannot use the view. Administrative audit writes are denied. V5 role reports and raw results are preserved in Historical_V5 and refer to their own scripts and environments.

