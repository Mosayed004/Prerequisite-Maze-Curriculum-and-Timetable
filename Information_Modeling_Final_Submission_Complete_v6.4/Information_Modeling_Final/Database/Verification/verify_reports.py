"""Independent expected-result checks on the actual 11 report statements.

Use the same verified disposable-cluster identity as verify_core.py.
Every deliberate invalid observation is scoped to one rolled-back transaction.
"""
import argparse
from pathlib import Path
import re
from datetime import date
from collections import Counter

from verify_core import connect, scalar, require, rejected, section, schedule, admission_fixture, admit

ROOT = Path(__file__).resolve().parents[1]
DAY = date(2026, 12, 12)
HORIZON = date(2027, 6, 15)
ACTIVE = {1,2,3,4,5,6,7,8,9,10,13,14,17,18,19,20}


def report_sql():
    source = (ROOT / '03_queries.sql').read_text(encoding='utf8')
    blocks = re.split(r"(?m)^\\echo '=== Q(\d+) [^\n]*\n", source)
    assert len(blocks)==23
    return blocks[0], {int(blocks[i]): blocks[i+1].strip() for i in range(1,len(blocks),2)}


def run_report(db, queries, n):
    return db.execute(queries[n]).fetchall()


def expected_seed(db, queries):
    names = dict(db.execute('SELECT student_id,full_name FROM student').fetchall())
    # CS302 needs CS201 v2. The eight named IDs below have no effective
    # CS201 v2 pass (approval v2 -> v1 is one-way); their waivers do not qualify.
    missing = {3,5,6,7,8,9,10,14}
    expected1 = [(i,names[i],'PREREQ_MISSING','Missing prerequisite CS201') for i in sorted(missing)]
    require(run_report(db,queries,1)==expected1,'Q1 exact rows')
    print('Q1 PASS: 8 independent student IDs:', sorted(missing))

    # Hand-derived from the original curricula, seeded completed credit and
    # the only offerings through June 15. CS210 is missing; CS310 has three
    # enrolled (1,4,5) and no later offering; CE has only CS411 in its pool,
    # with no scheduled route. The other remaining compulsory courses have
    # an enrolled or open/planned reachable section supply.
    blocker_groups = [
        ('CS210','NO_SCHEDULED_OFFERING',{2,3,5,6,7,8,17,18,19,20}),
        ('CS310','ONLY_CURRENT_OFFERING_FULL',{2,3,6,7,8,17,18,19,20}),
        ('Engineering Electives','INSUFFICIENT_SCHEDULED_ELECTIVE_CREDITS',{13,14}),
    ]
    expected2=[(label,reason,len(ids),', '.join(sorted(names[i] for i in ids))) for label,reason,ids in blocker_groups]
    require(run_report(db,queries,2)==expected2,'Q2 exact grouped rows and student lists')
    print('Q2 PASS: CS210 10; CS310 9 (full current only); Engineering Electives 2')
    for n in (3,4,5,9):
        require(run_report(db,queries,n)==[],f'Q{n} clean seed')
    print('Q3,Q4,Q5,Q9 PASS: clean seed contains zero conflicts/violations')

    # Current sections and capacities are read directly from the timetable
    # sheet; the seven live enrollments have the following frequencies.
    capacities = {14:3,15:30,16:25,17:40,18:25,19:30,20:30,21:30,22:2,23:40,24:25,**{k:40 for k in range(30,41)}}
    live = {14:3,15:1,16:1,17:1,21:1}
    actual6=run_report(db,queries,6)
    require({r[0] for r in actual6}==set(capacities),'Q6 section IDs')
    for sid,_,_,status,cap,n,left,state in actual6:
        require((cap,n,left)==(capacities[sid],live.get(sid,0),capacities[sid]-live.get(sid,0)),f'Q6 seats {sid}')
        expected_state='FULL' if sid==14 else 'OPEN' if sid<=22 else 'CANCELLED' if sid==24 else 'PLANNED'
        require(state==expected_state,f'Q6 state {sid}')
    print('Q6 PASS: 22 exact capacities, occupied counts, remaining seats and registration labels')

    # The written curriculum requirements and grades give these compulsory
    # completion counts. The only elective-credit holders are 1 and 4.
    completed={1:9,2:6,3:2,4:7,5:2,6:2,7:2,8:1,9:4,10:1,13:7,14:1,17:3,18:3,19:3,20:3}
    editions={1:'CS-2019',2:'CS-2019',4:'CS-2019',9:'IS-2021',10:'IS-2021',13:'CE-2022',14:'CE-2022'}
    rows7=run_report(db,queries,7)
    require({r[0] for r in rows7}==ACTIVE,'Q7 population')
    for i,name,edition,done,total,missing_credits,state in rows7:
        require((name,edition,done,total,missing_credits,state)==(names[i],editions.get(i,'CS-2023'),completed[i],
            7 if i in {9,10,13,14} else 13,0 if i in {1,4} else 3,'OUTSTANDING'),f'Q7 {i}')
    print('Q7 PASS: 16 complete degree-progress records')
    rows8=run_report(db,queries,8)
    require({(r[0],r[2]) for r in rows8}=={(i,s) for i in ACTIVE for s in (15,22)},'Q8 coverage')
    require({(r[0],r[2]) for r in rows8 if r[3]}=={(i,22) for i in (2,17,18,19,20)},'Q8 eligibility')
    require(all((r[3] and r[4]=='-') or (not r[3] and r[4]!='-') for r in rows8),'Q8 reasons')
    print('Q8 PASS: 32 student-section pairs; exactly 5 eligible; rejection reasons present')
    categories={1:'Technical Electives',2:'Technical Electives',4:'Technical Electives',9:'Business Electives',10:'Business Electives',
                13:'Engineering Electives',14:'Engineering Electives'}
    rows10=run_report(db,queries,10)
    require({r[0] for r in rows10}==ACTIVE,'Q10 population')
    for i,name,label,credit_min,earned,remaining in rows10:
        want={1:6,4:3}.get(i,0)
        require((name,label,credit_min,earned,remaining)==(names[i],categories.get(i,'Advanced Topics'),3,want,max(0,3-want)),f'Q10 {i}')
    print('Q10 PASS: 16 categories including 14 zero-credit students')
    rows11=run_report(db,queries,11)
    require({r[0] for r in rows11}==ACTIVE,'Q11 population')
    for i,name,day,horizon,before,after,impact in rows11:
        expected='uncertain' if i in (1,4,9,10) else 'blocked'
        require((name,day,horizon,before,after,impact)==(names[i],DAY,HORIZON,expected,expected,
                 'uncertain' if expected=='uncertain' else 'already blocked'),f'Q11 base {i}')
    print('Q11 PASS: 12 already blocked, 4 uncertain in default CS302 report')


def positive_detectors(db, queries):
    # Independently authored same-room overlapping and adjacent meetings.
    # These observations are deliberately entered with only the timetable
    # validation trigger disabled, never into the ordinary submitted seed.
    with db.transaction(force_rollback=True):
        a,b,c,d,e=(section(db,18,term,label) for term,label in
                   ((6,'p5-room-a'),(6,'p5-room-b'),(6,'p5-adjacent'),(7,'p5-other-term'),(6,'p5-cancelled')))
        schedule(db,a,room=4,start=13)
        schedule(db,c,room=4,start=14,instructor=7)
        schedule(db,d,room=4,start=13)
        db.execute('ALTER TABLE section_meeting DISABLE TRIGGER trg_validate_meeting_conflicts')
        for sid in (b,e):
            db.execute("""INSERT INTO section_meeting(section_id,classroom_id,day_of_week,start_time,end_time)
                          VALUES(%s,4,'Friday','13:30','14:00')""",(sid,))
        db.execute('ALTER TABLE section_meeting ENABLE TRIGGER trg_validate_meeting_conflicts')
        db.execute("UPDATE course_section SET section_status='Cancelled' WHERE section_id=%s",(e,))
        observed=run_report(db,queries,3)
        require(len(observed)==1 and {observed[0][5],observed[0][6]}=={a,b},'Q3 true overlap only')
        print('Q3 positive PASS: one true overlap; adjacent, other term and cancelled controls excluded')
        db.execute('ALTER TABLE section_instructor_assignment DISABLE TRIGGER trg_validate_instructor_assignment')
        db.execute("INSERT INTO section_instructor_assignment(section_id,instructor_id,teaching_role) VALUES(%s,8,'Lecturer'),(%s,8,'Lecturer')",(b,e))
        db.execute('ALTER TABLE section_instructor_assignment ENABLE TRIGGER trg_validate_instructor_assignment')
        result=run_report(db,queries,4)
        require(len(result)==1 and {result[0][4],result[0][7]}=={a,b},'Q4 expected instructor overlap only')
        print('Q4 positive PASS: cancelled and cross-term observations excluded')
    with db.transaction(force_rollback=True):
        # Two conflicting active sections for one student are a diagnostic
        # observation. Section 22 is not a prerequisite-valid enrollment for 3.
        db.execute('ALTER TABLE registration DISABLE TRIGGER trg_validate_registration')
        db.execute('ALTER TABLE registration DISABLE TRIGGER trg_registration_corequisites_deferred')
        db.execute("""INSERT INTO registration(student_id,section_id,registration_date,registration_status)
                      VALUES(3,17,'2026-12-12','Enrolled'),(3,19,'2026-12-12','Enrolled'),(3,22,'2026-12-12','Enrolled')""")
        db.execute('ALTER TABLE registration ENABLE TRIGGER trg_validate_registration')
        db.execute('ALTER TABLE registration ENABLE TRIGGER trg_registration_corequisites_deferred')
        overlaps=run_report(db,queries,5)
        require(len(overlaps)==1 and {overlaps[0][4],overlaps[0][5]}=={17,19},'Q5 independent conflict observation')
        violations=run_report(db,queries,9)
        require(any(r[0]==3 and r[2]==22 and r[3]=='PREREQ_MISSING' and r[4]=='Missing prerequisite CS201' for r in violations),'Q9 positive')
        print('Q5,Q9 positive PASS: diagnostic overlap and missing CS201 returned')
    require(run_report(db,queries,3)==[] and run_report(db,queries,5)==[] and run_report(db,queries,9)==[],'Restored valid fixture state')


def q11_cancellation(db,queries):
    with db.transaction(force_rollback=True):
        cv=admission_fixture(db,'Phase5 cancellation')
        eligible,candidate=(admit(db,cv,name) for name in ('P5Eligible','P5Candidate'))
        db.execute("""INSERT INTO registration(student_id,section_id,registration_date,registration_status,final_grade,outcome_date)
                      VALUES(%s,1,'2024-09-05','Completed','A','2025-01-15')""",(eligible,))
        db.execute("SET LOCAL app.cancel_course='CS101'")
        state_before=db.execute("SELECT section_id,section_status,capacity FROM course_section ORDER BY section_id").fetchall()
        reg_before=scalar(db,'SELECT count(*) FROM registration')
        # Execute the actual Q11 statement, not a second call to the helper.
        results={r[0]:r for r in run_report(db,queries,11)}
        require(results[eligible][4:]==('eligible','eligible','already eligible'),'Q11 completed control')
        require(results[candidate][4:]==('feasible','blocked','newly blocked'),'Q11 cancellation impact')
        require(state_before==db.execute("SELECT section_id,section_status,capacity FROM course_section ORDER BY section_id").fetchall()
                and reg_before==scalar(db,'SELECT count(*) FROM registration'),'Q11 is read-only')
        print('Q11 end-to-end PASS (CS101, same dates and report statement):')
        print(' ',results[eligible])
        print(' ',results[candidate])


def audit(db):
    with db.transaction(force_rollback=True):
        # A prior build exposed redundant record/table/action fields. The
        # corrected storage has exactly these independent event columns.
        cols={r[0] for r in db.execute("SELECT column_name FROM information_schema.columns WHERE table_name='audit_log'")}
        require(cols=={'audit_id','changed_by','changed_at','old_data','new_data'},'Normalized audit structure')
        rid=scalar(db,"SELECT registration_id FROM registration WHERE student_id=1 AND section_id=1")
        count=scalar(db,'SELECT max(audit_id) FROM audit_log')
        db.execute('UPDATE registration SET final_grade=final_grade WHERE registration_id=%s',(rid,))
        db.execute('UPDATE registration SET final_grade=final_grade WHERE registration_id=%s',(rid,))
        events=db.execute("""SELECT audit_id,table_name,record_id,action,old_data,new_data FROM v_audit_details
                           WHERE audit_id>%s ORDER BY audit_id""",(count,)).fetchall()
        require(len(events)==2 and events[0][0]!=events[1][0] and events[0][1:]==events[1][1:],'Distinct events, reconstructed metadata')
        require(events[0][1:4]==('registration',rid,'UPDATE'),'Update audit metadata')
        ex=scalar(db,"INSERT INTO academic_exception(student_id,course_version_id,exception_type,reason) VALUES(17,10,'Prerequisite Waiver','phase5') RETURNING exception_id")
        db.execute('DELETE FROM academic_exception WHERE exception_id=%s',(ex,))
        require(db.execute("SELECT action FROM v_audit_details WHERE table_name='academic_exception' AND record_id=%s ORDER BY audit_id",(ex,)).fetchall()==[('INSERT',),('DELETE',)],'Insert/delete metadata')
        rejected(db,'INSERT INTO audit_log(old_data,new_data) VALUES(NULL,NULL)',state='23514')
        db.execute('SET LOCAL ROLE r_admin')
        require(scalar(db,'SELECT count(*) FROM v_audit_details')>0,'Audit view admin read')
        rejected(db,"UPDATE v_audit_details SET changed_by='forged'",state='42501')
        db.execute('SET LOCAL ROLE r_registrar')
        rejected(db,'SELECT * FROM v_audit_details',state='42501')
        db.execute('SET LOCAL ROLE r_coordinator')
        rejected(db,'SELECT * FROM v_audit_details',state='42501')
        print('F15 audit PASS: repeated, insert/delete/update events reconstruct fields; empty snapshot and unauthorized view access rejected')


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--directory',required=True)
    p.add_argument('--port',type=int,required=True)
    p.add_argument('--user',default='im_v6_runner')
    p.add_argument('--database',required=True)
    args=p.parse_args()
    prefix,queries=report_sql()
    with connect(args,args.database) as db:
        db.execute(prefix)
        expected_seed(db,queries)
        positive_detectors(db,queries)
        q11_cancellation(db,queries)
        audit(db)
        names=[r[0] for r in db.execute("SELECT tablename FROM pg_tables WHERE schemaname='public' ORDER BY tablename")]
        counts={t:scalar(db,f'SELECT count(*) FROM "{t}"') for t in names}
        main_tables=['student','course','course_version','course_section','registration','curriculum_requirement','section_meeting','course_prerequisite']
        require(all(counts[t]>=15 for t in main_tables),'15 rows in each main table')
        print('Sample counts, all base tables:',counts)
        print('PASS: all 11 reports, controlled positive detector cases, Q11 scenario, audit normal form regression, main-table sample density.')


if __name__=='__main__':
    main()

