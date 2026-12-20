# Bonus traceability — V6

| Official item | Evidence in Bonus_Design.pdf | Editable source / verification |
|---|---|---|
| Four to seven business services and one owner per table | Page 1, five services and all 24 tables | Source/tools/service_ownership.json, compared with V6 DDL and final physical DBML. |
| Responsibilities and operations | Page 1 | Ownership JSON; full operations in JSON. |
| Architecture, clients, gateway, stores, broker, cache and external systems | Page 2 | Source/Diagrams/architecture_layout.svg, architecture_render.dot and architecture.puml; labeled edges and legend; out-of-scope providers explained. |
| One required cross-service query and communication | Page 3 | Q1, Database/03_queries.sql and fn_prerequisite_blockers in 01_schema.sql; supporting notes section 3. |
| Architectural patterns | Pages 4–5 | class_1_api_gateway, class_2_database_per_service and class_3_publish_subscribe. |
| Object-oriented patterns | Pages 5–6 | class_4_composite_rules, class_5_state_registration, class_6_strategy_grade_scale; Bonus/Prototype/registration_service.py. |
| Critical registration sequence and service failure | Pages 7–8; control coordination on page 3 | sequence_register.puml; supporting notes sections 4 and 6. |
| Security roles and enforcement | Page 8 | 05_roles_and_security.sql and 06_role_tests.sql; final native role log. |
| Eight-page maximum, including diagrams | Pages 1–8 | Source/tools/build_bonus_pdf.py. |
| Individual defence | Oral examination | Each member explains ownership, relevant pattern and failure path. Pending individual assessment. |

## Findings

- F22: REG-local authoritative revision and paused-control protocol; SCH publishes only acknowledged revisions. Events update reporting copies, and cannot open a control.
- F23: student coordination is a REG-local technical record; no distributed SQL locks.
- F24: durable request-result key and payload hash, deterministic rejection replay, transient rollback and post-commit retry. The SQL registration function provides duplicate-enrollment prevention, not a request-result store.
- F25: role descriptions reflect the V6 grants, including aggregate-only management, immutable registration identity and no administrative truncate. Trusted app identity is required by instructor RLS.
- F26: DOT and PlantUML describe the same calls/events. The architecture key labels every arrow, with payment/maps/file storage excluded by scope.

The current SQL and the OO reference prototype are implemented. All distributed components and their failure protocols are proposed. See Evidence/V6_Final for final native SQL evidence and Evidence/V6_Core for earlier phase design checks. Audit Log now derives the subject and action in a read view; GOV ownership is unchanged.

