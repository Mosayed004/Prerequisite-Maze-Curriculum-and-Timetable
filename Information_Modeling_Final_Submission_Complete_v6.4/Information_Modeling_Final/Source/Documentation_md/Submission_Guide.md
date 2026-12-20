# V6 Academic Deliverable Guide

## The Prerequisite Maze · Information Modeling

| Assignment deliverable | Final V6 location |
| --- | --- |
| Solution document | Documentation/Solution_Document.pdf. Problem and scope, 15 proposed interview questions and assumptions, 24 entity definitions, 31 paired relationship sentences and rejected alternatives. |
| Conceptual ER diagram | Diagrams/Conceptual_ERD.pdf and PNG. R-numbers correspond to the relationship sentences. |
| Logical relational model | Documentation/Relational_Model.pdf. Keys and dependencies for 24 relations, including corrected Audit Event. |
| SQL design and physical diagram | Database/01_schema.sql and Diagrams/Physical_ERD.pdf/PNG. Source/Diagrams/ERD.dbml is the editable physical model. |
| Normalization | Documentation/Normalization.pdf. Two worksheets from UNF to 3NF with lossless reconstruction reasoning. |
| Problems faced | Documentation/Problems_Faced.pdf contains supported observed problems, causes, fixes and lessons. |
| Data, required queries and results | Database/02_seed.sql and 03_queries.sql. Evidence/V6_Final contains the native run and independent expected-result checks. |
| Bonus | Bonus/Bonus_Design.pdf contains eight pages, including five services, architecture, required cross-service Q1, six pattern diagrams, critical flow and security. Editable diagrams and ownership are supplied. |

## Final execution evidence

The final native run used disposable PostgreSQL 18.6 on Windows. Evidence/V6_Final/native_run_all.txt records 70 core and 68 role passes, all eleven reports and two worksheet reconstruction checks. The native acceptance log records 14 finding groups on V5 and V6, and eight concurrent-session scenarios. The prototype compared 780 eligibility and 49 state pairs without mismatch. The report verifier independently checked all eleven reports, constructed positive conflict observations, verified Q11's feasible-to-blocked cancellation case and audited the corrected event view. Prior runs are labeled separately.

The seeded main table counts are Student 20, Course 20, Course Version 21, Section 39, Registration 70, Curriculum Requirement 40, Section Meeting 28 and Course Prerequisite 18. Smaller reference and association tables reflect the chosen scenarios.

## Discussion

Explain the business definitions and two-direction relationships first. Then map them to the keys and normalization steps, demonstrate Q1–Q3 and Q11, and discuss registration and failure cases. Prepare each team member for an unscripted change request before changing a database. The remaining individual core and bonus defence marks depend on oral examination.

