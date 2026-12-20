"""Acceptance and concurrency checks for explicitly identified disposable native PostgreSQL databases."""
import argparse
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import re
import time

import psycopg


def scalar(db, sql, params=()):
    return db.execute(sql, params).fetchone()[0]


def require(condition, description):
    if not condition:
        raise AssertionError(description)


def connect(args, name):
    if not re.fullmatch(r'im_v[56]_[a-z0-9_]+', name):
        raise ValueError('Expected an im_v5_ or im_v6_ disposable database name')
    db = psycopg.connect(host='127.0.0.1', port=args.port, dbname=name,
                         user=args.user, connect_timeout=5)
    if Path(scalar(db, 'SHOW data_directory')).resolve() != Path(args.directory).resolve():
        db.close()
        raise RuntimeError('Wrong PostgreSQL data directory')
    db.execute("SET lock_timeout='7s'")
    db.execute("SET statement_timeout='20s'")
    db.execute("SET app.as_of='2026-12-12'")
    db.commit()
    return db


def rejected(db, sql, *, hint=None, state=None):
    try:
        with db.transaction():
            db.execute(sql)
            db.execute('SET CONSTRAINTS ALL IMMEDIATE')
    except psycopg.Error as exc:
        require(hint is None or exc.diag.message_hint == hint, f'{sql}: {exc}')
        require(state is None or exc.sqlstate == state, f'{sql}: {exc}')
        return
    raise AssertionError(f'Expected rejection: {sql}')


def section(db, version, term, label, capacity=10):
    return scalar(db, """INSERT INTO course_section(course_version_id,term_id,section_number,capacity)
                      VALUES (%s,%s,%s,%s) RETURNING section_id""", (version,term,label,capacity))


def schedule(db, sid, *, instructor=8, room=4, day='Friday', start=13):
    db.execute("""INSERT INTO section_meeting(section_id,classroom_id,day_of_week,start_time,end_time)
                  VALUES (%s,%s,%s,%s::time,%s::time)""", (sid,room,day,f'{start}:00',f'{start+1}:00'))
    db.execute("""INSERT INTO section_instructor_assignment(section_id,instructor_id,teaching_role)
                  VALUES (%s,%s,'Lecturer')""", (sid,instructor))


def admission_fixture(db, label='Acceptance'):
    cv = scalar(db, """INSERT INTO curriculum_version(program_id,version_name,effective_start_date)
                       VALUES (1,%s,'2024-08-01') RETURNING curriculum_version_id""",(label,))
    db.execute("INSERT INTO curriculum_requirement(curriculum_version_id,course_version_id,requirement_category) VALUES (%s,1,'Core')",(cv,))
    return cv


def admit(db, cv, label):
    return scalar(db, """INSERT INTO student(admission_curriculum_id,full_name,email,admission_date)
                         VALUES (%s,%s,%s,'2024-09-01') RETURNING student_id""", (cv,label,label+'@test.example'))


def admission(db, v6):
    if v6:
        require(scalar(db,'SELECT admission_curriculum_id FROM student WHERE student_id=4')==1,'Original edition')
        rejected(db,'UPDATE student SET admission_curriculum_id=2 WHERE student_id=4',hint='ADMISSION_IMMUTABLE')
        rejected(db,'UPDATE curriculum_version SET program_id=2 WHERE curriculum_version_id=2',hint='CURRICULUM_IMMUTABLE')
        rejected(db,'DELETE FROM curriculum_requirement WHERE curriculum_version_id=1 AND course_version_id=8',hint='CURRICULUM_IMMUTABLE')
        require(admit(db,admission_fixture(db),'Intake')>20,'New intake succeeds')
    else:
        require(scalar(db,'SELECT curriculum_version_id FROM v_student_current_curriculum WHERE student_id=4')==2,'V5 migration')
        db.execute('UPDATE curriculum_version SET program_id=2 WHERE curriculum_version_id=2')


def future_supply(db, v6):
    sid = section(db,8,6,'probe')
    if v6:
        schedule(db,sid)
        query = """SELECT EXISTS (SELECT FROM fn_graduation_blockers('2026-12-12','2027-06-15')
                     WHERE label='CS210' AND student_id=2 AND blocker='NO_SCHEDULED_OFFERING')"""
        require(scalar(db,query),'Unavailable section must not hide blocker')
        require(scalar(db,"""SELECT EXISTS (SELECT FROM fn_graduation_blockers('2026-12-12','2027-06-15')
                       WHERE student_id=2 AND label='CS310' AND blocker='ONLY_CURRENT_OFFERING_FULL')"""),'Full current only offering is identified separately')
        db.execute("UPDATE course_offering_availability SET availability_status='Available' WHERE course_version_id=8 AND term_id=6")
        require(not scalar(db,query),'Usable Spring section removes blocker')
        require(scalar(db,"""SELECT EXISTS(SELECT FROM fn_check_eligibility(2,22,NULL,false,'2026-12-25')
                                     WHERE code='REGISTRATION_WINDOW_CLOSED')"""),'Closing date is exclusive')
    else:
        require(scalar(db,"""SELECT EXISTS(SELECT FROM course_section s JOIN course_version v USING(course_version_id)
            JOIN academic_term t USING(term_id) WHERE v.course_id=8 AND s.section_status IN ('Open','Planned')
            AND t.end_date>=fn_as_of())"""),'V5 counts unavailable section')


def graduation(db, v6):
    if not v6:
        require(not scalar(db,'SELECT student_has_satisfied_course(17,8,NULL) OR student_has_satisfied_course(17,10,NULL)'),
                'V5 cancellation list includes already-blocked student')
        return
    cv=admission_fixture(db)
    eligible, candidate, holder = (admit(db,cv,name) for name in ('Eligible','Candidate','Holder'))
    db.execute("""INSERT INTO registration(student_id,section_id,registration_date,registration_status,final_grade,outcome_date)
               VALUES(%s,1,'2024-09-05','Completed','A','2025-01-15')""",(eligible,))
    def status(st,horizon='2027-06-15',cancel=None):
        return scalar(db,'SELECT fn_graduation_status(%s,%s,%s,%s)',(st,'2026-12-12',horizon,cancel))
    require(status(eligible,cancel=1)=='eligible','Completed credit survives')
    require((status(candidate), status(candidate,cancel=1))==('feasible','blocked'),'Newly blocked')
    require(status(candidate,'2027-01-15')=='blocked','Already blocked in shorter horizon')
    db.execute("UPDATE course_section SET capacity=1,section_status='Open' WHERE section_id=30")
    db.execute("SET LOCAL app.as_of='2027-02-02'")
    require(scalar(db,'SELECT outcome FROM fn_register(%s,30)',(holder,))=='REGISTERED','Seat holder')
    require(status(candidate)=='uncertain','Full planned route is not a guaranteed blocker or available seat')


def history(db, v6):
    parent='UPDATE course_section SET course_version_id=15 WHERE section_id=1'
    combined="UPDATE registration SET section_id=18,registration_status='Completed',final_grade='A' WHERE student_id=5 AND section_id=14"
    db.execute('SET LOCAL ROLE r_coordinator')
    if v6:
        rejected(db,parent,hint='SECTION_IMMUTABLE')
        db.execute('RESET ROLE')
        rejected(db,combined,hint='REGISTRATION_IDENTITY_IMMUTABLE')
        require(scalar(db,'SELECT outcome FROM fn_register(17,22)')=='REGISTERED','Transfer fixture')
        require(scalar(db,'SELECT fn_transfer_registration(17,22,18)')=='PREREQ_MISSING','Transfer rejection')
        require(scalar(db,'SELECT registration_status FROM registration WHERE student_id=17 AND section_id=22')=='Enrolled','Source restored')
    else:
        db.execute(parent)
        require(scalar(db,'SELECT student_has_satisfied_course(1,15,NULL)'),'V5 old grade reinterpreted')
        db.execute('SET LOCAL ROLE r_admin')
        db.execute(combined)
        require(scalar(db,'SELECT final_grade FROM registration WHERE student_id=5 AND section_id=18')=='A','V5 combined edit')


def capacity(db,v6):
    a='UPDATE course_section SET capacity=1 WHERE section_id=14'
    b='UPDATE classroom SET capacity=1 WHERE classroom_id=2'
    db.execute('SET LOCAL ROLE r_coordinator')
    if v6:
        rejected(db,a,hint='ENROLMENT_CAPACITY')
        rejected(db,b,hint='ROOM_CAPACITY')
        db.execute('UPDATE course_section SET capacity=4 WHERE section_id=14')
        require(scalar(db,'SELECT seats_remaining FROM v_active_enrollment_counts WHERE section_id=14')==1,'Valid resize')
    else:
        db.execute(a)
        db.execute(b)
        require(scalar(db,'SELECT seats_remaining FROM v_active_enrollment_counts WHERE section_id=14')==-2,'V5 negative seats')


def withdrawal(db,v6):
    sql="UPDATE registration SET registration_status='Withdrawn' WHERE student_id=1 AND section_id=16"
    db.execute('SET LOCAL ROLE r_registrar')
    if v6:
        rejected(db,sql,hint='COREQ_MISSING')
        db.execute("UPDATE registration SET registration_status='Withdrawn' WHERE student_id=1 AND section_id IN (15,16)")
        db.execute('SET CONSTRAINTS ALL IMMEDIATE')
    else:
        db.execute(sql)
        db.execute('SET CONSTRAINTS ALL IMMEDIATE')
        require(scalar(db,"SELECT EXISTS(SELECT FROM fn_check_eligibility(1,15) WHERE code='COREQ_MISSING')"),'V5 orphan corequisite')


def instructor(db,v6):
    sql="UPDATE section_instructor_assignment SET teaching_role='Changed' WHERE section_id=13"
    if v6:
        db.execute(sql)
        rejected(db,"INSERT INTO section_instructor_assignment(section_id,instructor_id,teaching_role) VALUES (19,3,'Lecturer')",hint='INSTRUCTOR_CONFLICT')
    else:
        rejected(db,sql,state='P0001')


def graph(db,v6):
    sql='UPDATE prerequisite_alternative_group SET target_course_version_id=8 WHERE alternative_group_id=1'
    if v6:
        rejected(db,sql,hint='ALTERNATIVE_GROUP_FIXED')
        course=scalar(db,"INSERT INTO course(course_code) VALUES('PROBE') RETURNING course_id")
        cv=scalar(db,"""INSERT INTO course_version(course_id,version_label,course_title,credit_hours,effective_start_date)
                    VALUES(%s,'v1','Probe',3,'2026-12-01') RETURNING course_version_id""",(course,))
        db.execute('INSERT INTO course_prerequisite(target_course_version_id,required_course_version_id) VALUES(%s,1)',(cv,))
    else:
        db.execute(sql)
        require(scalar(db,'SELECT target_course_version_id FROM prerequisite_alternative_group WHERE alternative_group_id=1')==8,'V5 cycle inserted')


def chronology(db,v6):
    if v6:
        rejected(db,"""INSERT INTO registration(student_id,section_id,registration_date,registration_status,final_grade,outcome_date)
                    VALUES(3,32,'2027-01-01','Completed','A','2027-06-15')""",hint='ACADEMIC_DATE')
        require(not scalar(db,"SELECT student_has_satisfied_course(17,21,NULL,'2025-12-31',5)"),'Result not yet posted')
        require(scalar(db,"SELECT student_has_satisfied_course(17,21,NULL,'2026-12-12',5)"),'Prior passing result')
        require(not scalar(db,"SELECT fn_version_satisfies(3,21,'2026-12-12')"),'No automatic reverse equivalence')
        sid=section(db,3,6,'expired')
        schedule(db,sid)
        rejected(db,f"UPDATE course_section SET section_status='Open' WHERE section_id={sid}",hint='COURSE_VERSION_NOT_EFFECTIVE')
    else:
        db.execute("INSERT INTO registration(student_id,section_id,registration_status,final_grade) VALUES (3,32,'Completed','A')")
        require(scalar(db,'SELECT outcome FROM fn_register(3,22)')=='REGISTERED','V5 future result counted')


def elective(db,v6):
    if v6:
        require(db.execute("SELECT minimum,earned FROM fn_degree_progress(13,'2026-12-12') WHERE label='Engineering Electives'").fetchone()==(3,0),'Visible elective deficit')
        require(scalar(db,"SELECT earned FROM fn_degree_progress(1,'2026-12-12') WHERE label='Technical Electives'")==6,'Earned elective credit')
        cv=admission_fixture(db)
        pool=scalar(db,"""INSERT INTO program_elective_category(curriculum_version_id,category_name,minimum_required_credits)
                        VALUES (%s,'Overlap',3) RETURNING elective_category_id""",(cv,))
        db.execute('INSERT INTO elective_category_course(elective_category_id,course_version_id) VALUES(%s,1)',(pool,))
        rejected(db,f"""INSERT INTO student(admission_curriculum_id,full_name,email,admission_date)
                      VALUES({cv},'Overlap','overlap@test','2024-09-01')""",hint='DEGREE_CREDIT_OVERLAP')
    else:
        require(scalar(db,"""SELECT count(*) FROM curriculum_requirement r JOIN v_student_current_curriculum USING(curriculum_version_id)
                         WHERE student_id=13 AND NOT student_has_satisfied_course(13,r.course_version_id,NULL)""")==0,'Compulsory credit complete')
        require(not scalar(db,'SELECT student_has_satisfied_course(13,20,NULL)'),'Elective is missing from completion report')


def lifecycle(db,v6):
    if v6:
        db.execute("UPDATE registration SET registration_status='Incomplete' WHERE student_id=2 AND section_id=21")
        check="SELECT EXISTS(SELECT FROM fn_check_eligibility(2,39,NULL,false,'2027-02-02') WHERE code='ALREADY_ENROLLED_OR_PASSED')"
        require(scalar(db,check),'Unresolved grade blocks a repeat')
        db.execute("UPDATE registration SET registration_status='Completed',final_grade='F' WHERE student_id=2 AND section_id=21")
        require(not scalar(db,check),'A final failure permits a repeat')
        db.execute('SET LOCAL ROLE r_registrar')
        require(scalar(db,'SELECT fn_waitlist(17,22)')=='WAITLISTED','Registrar waitlist command')
        require(scalar(db,'SELECT enrolled_count FROM v_active_enrollment_counts WHERE section_id=22')==0,'Waitlist is seat-neutral')
        require(scalar(db,'SELECT outcome FROM fn_register(17,22)')=='REGISTERED','Normal promotion')
    else:
        db.execute("UPDATE registration SET registration_status='Completed',final_grade='I' WHERE student_id=2 AND section_id=21")
        db.execute("UPDATE course_section SET section_status='Open' WHERE section_id=39")
        require(scalar(db,'SELECT outcome FROM fn_register(2,39)')=='REGISTERED','V5 incomplete repeat')
        db.execute("INSERT INTO registration(student_id,section_id,registration_status) VALUES (17,22,'Waitlisted')")
        require(scalar(db,'SELECT outcome FROM fn_register(17,22)')=='TERMINAL_REGISTRATION','V5 refuses promotion')


def publication(db,v6):
    if v6:
        sid=section(db,18,6,'draft')
        rejected(db,f"UPDATE course_section SET section_status='Open' WHERE section_id={sid}",hint='PUBLICATION_INCOMPLETE')
        schedule(db,sid)
        db.execute(f"UPDATE course_section SET section_status='Open' WHERE section_id={sid}")
    else:
        db.execute("INSERT INTO course_section(course_version_id,term_id,section_number,capacity,section_status) VALUES(18,6,'draft',5,'Open')")
    db.execute("UPDATE course_section SET section_status='Cancelled' WHERE section_id=14")
    db.execute('SET CONSTRAINTS ALL IMMEDIATE')
    require(scalar(db,'SELECT enrolled_count FROM v_active_enrollment_counts WHERE section_id=14')==(0 if v6 else 3),'Cancellation seat count')
    if v6:
        require(scalar(db,"SELECT count(*) FROM registration WHERE section_id=14 AND registration_status='Cancelled'")==3,'Preserved outcomes')
        schedule(db,section(db,18,5,'reuse'),instructor=1,room=2,day='Monday',start=9)


def normalization(db,v6):
    size=scalar(db,"""SELECT count(*) FROM information_schema.columns
                 WHERE table_name='section_meeting' AND column_name IN ('term_id','start_minute','end_minute')""")
    keys=scalar(db,"SELECT count(*) FROM pg_constraint WHERE conname IN ('uq_section_term','uq_course_version_course','uq_curriculum_version_program')")
    require((size,keys)==((0,0) if v6 else (3,3)),'Physical key and column checks')
    if v6:
        a,b=section(db,18,6,'room-a'),section(db,18,6,'room-b')
        schedule(db,a)
        overlap=f"INSERT INTO section_meeting(section_id,classroom_id,day_of_week,start_time,end_time) VALUES({b},4,'Friday','13:30','14:00')"
        rejected(db,overlap,state='23P01')
        schedule(db,b,start=14)
        require(scalar(db,'SELECT count(*) FROM v_room_double_bookings')==0,'Adjacent meetings are legal')
        # Positive fixture for the report, in a transaction that is always rolled back.
        db.execute('ALTER TABLE section_meeting DISABLE TRIGGER trg_validate_meeting_conflicts')
        db.execute(overlap)
        require(scalar(db,'SELECT count(*) FROM v_room_double_bookings WHERE section_a=%s AND section_b=%s',(a,b))==1,'Q3 detects contained overlap')


def access(db,v6):
    db.execute('SET LOCAL ROLE r_report')
    if v6:
        require(scalar(db,'SELECT sum(enrolled_count) FROM v_management_term_enrolments')==7,'Aggregates available')
        rejected(db,'SELECT final_grade FROM registration LIMIT 1',state='42501')
        rejected(db,'SELECT reason FROM academic_exception LIMIT 1',state='42501')
        db.execute('SET LOCAL ROLE r_admin')
        require(not scalar(db,"SELECT has_table_privilege('r_admin','registration','TRUNCATE')"),'No history truncation privilege')
    else:
        require(scalar(db,"SELECT final_grade FROM registration WHERE registration_status='Completed' LIMIT 1") is not None,'V5 detailed grade')
        require(scalar(db,"SELECT has_table_privilege('r_admin','registration','TRUNCATE')"),'V5 truncation grant')


CASES = {
 'F01': admission, 'F02': future_supply, 'F03': graduation, 'F04': history, 'F05': capacity,
 'F06': withdrawal, 'F07': instructor, 'F08': graph, 'F09': chronology, 'F10': elective,
 'F11': lifecycle, 'F12': publication, 'F15/F16': normalization, 'F25': access,
}


def acceptance(args,name,v6):
    for finding,check in CASES.items():
        db=connect(args,name)
        try:
            db.execute('BEGIN')
            check(db,v6)
            print(f'{finding} {"V6 acceptance passed" if v6 else "V5 observed behavior reproduced"}')
        finally:
            db.rollback()
            db.close()


def race(args, name, first, second, *, isolation='READ COMMITTED', expected_state=None, expected_result=None):
    left, right, observer = (connect(args,name) for _ in range(3))
    try:
        left_pid=left.info.backend_pid
        right_pid=right.info.backend_pid
        right.execute('BEGIN ISOLATION LEVEL '+isolation)
        right.execute('SELECT count(*) FROM course_section')  # establish the transaction snapshot
        a=left.execute(first)
        left_result=a.fetchone()[0] if a.description else None

        def wait_for_second():
            try:
                result=right.execute(second)
                value=result.fetchone()[0] if result.description else None
                right.commit()
                return None,value
            except psycopg.Error as exc:
                right.rollback()
                return exc.sqlstate,None

        with ThreadPoolExecutor(max_workers=1) as pool:
            future=pool.submit(wait_for_second)
            deadline=time.monotonic()+5
            waiting=False
            while time.monotonic()<deadline and not future.done():
                waiting=scalar(observer,'SELECT %s=ANY(pg_blocking_pids(%s))',(left_pid,right_pid))
                if waiting:
                    break
                time.sleep(0.025)
            left.commit()
            result=future.result(timeout=9)
        require(waiting,'The contender must actually wait for the winning transaction')
        require(result==(expected_state,expected_result),f'Race result {result} differs from expectation')
        return left_result
    finally:
        left.close()
        right.close()
        observer.close()


def concurrency(args,name):
    with connect(args,name) as setup:
        require(scalar(setup,'SELECT enrolled_count FROM v_active_enrollment_counts WHERE section_id=22')==0,'Use a freshly seeded concurrency database')
        setup.execute('UPDATE course_section SET capacity=1 WHERE section_id=22')
        a,b,d,e=(section(setup,18,6,label) for label in ('room-a','room-b','room-rr-a','room-rr-b'))
        x,y=(section(setup,v,5,label) for v,label in ((9,'student-a'),(10,'student-b')))
        schedule(setup,x,instructor=7,room=1,day='Saturday')
        schedule(setup,y,instructor=8,room=2,day='Saturday')
        setup.execute("UPDATE course_section SET section_status='Open' WHERE section_id IN (%s,%s)",(x,y))
        exclusive=scalar(setup,"INSERT INTO classroom(building,room_number,capacity) VALUES('Probe','Race',30) RETURNING classroom_id")
        vacant=section(setup,18,6,'capacity-fixture',20)
        i,j=(section(setup,v,6,label) for v,label in ((17,'instructor-a'),(18,'instructor-b')))
        schedule(setup,i,instructor=7,room=1,day='Sunday',start=16)
        schedule(setup,j,instructor=8,room=2,day='Sunday',start=16)
    def meeting(sid,start,room=4):
        return f"""INSERT INTO section_meeting(section_id,classroom_id,day_of_week,start_time,end_time)
                   VALUES({sid},{room},'Friday','{start}:00','{start+1}:00')"""
    require(race(args,name,'SELECT outcome FROM fn_register(17,22)','SELECT outcome FROM fn_register(18,22)',expected_result='SECTION_FULL')=='REGISTERED','Last seat winner')
    print('Native race passed: two students compete for the last seat')
    require(race(args,name,'SELECT outcome FROM fn_register(19,21)','SELECT outcome FROM fn_register(19,21)',expected_result='ALREADY_REGISTERED')=='REGISTERED','Duplicate winner')
    print('Native race passed: duplicate registration returns one enrollment')
    require(race(args,name,f'SELECT outcome FROM fn_register(20,{x})',f'SELECT outcome FROM fn_register(20,{y})',expected_result='TIMETABLE_CONFLICT')=='REGISTERED','Student timetable winner')
    print('Native race passed: same student cannot take overlapping sections')
    race(args,name,meeting(a,13),meeting(b,13),expected_state='23P01')
    print('Native race passed: second overlapping room booking rejected at READ COMMITTED')
    race(args,name,meeting(d,15),meeting(e,15),isolation='REPEATABLE READ',expected_state='40001')
    print('Native race passed: stale room writer receives serialization failure at REPEATABLE READ')
    race(args,name,meeting(vacant,17,exclusive),f'UPDATE classroom SET capacity=15 WHERE classroom_id={exclusive}',expected_state='P0001')
    print('Native race passed: classroom cannot shrink under a concurrent reservation')
    a1=f"INSERT INTO section_instructor_assignment(section_id,instructor_id,teaching_role) VALUES({i},4,'Lecturer')"
    a2=f"INSERT INTO section_instructor_assignment(section_id,instructor_id,teaching_role) VALUES({j},4,'Lecturer')"
    race(args,name,a1,a2,expected_state='P0001')
    print('Native race passed: the same instructor cannot be assigned overlapping meetings')
    with connect(args,name) as resize:
        resize.execute('UPDATE course_section SET capacity=2 WHERE section_id=22')
    require(race(args,name,'SELECT outcome FROM fn_register(18,22)',
                 'UPDATE course_section SET capacity=1 WHERE section_id=22',expected_state='P0001')=='REGISTERED','Concurrent valid enrolment')
    print('Native race passed: section cannot shrink below concurrently committed enrolment')
    with connect(args,name) as db:
        require(scalar(db,'SELECT count(*) FROM v_room_double_bookings')==0,'Committed rooms must not overlap')
        require(scalar(db,'SELECT enrolled_count FROM v_active_enrollment_counts WHERE section_id=22')==2,'Committed enrolment after capacity race')
    return 8


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--directory',required=True,help='Expected disposable cluster data directory')
    parser.add_argument('--port',type=int,required=True)
    parser.add_argument('--user',default='im_v6_runner')
    parser.add_argument('--v5')
    parser.add_argument('--v6')
    parser.add_argument('--concurrency')
    args=parser.parse_args()
    if not any((args.v5,args.v6,args.concurrency)):
        parser.error('provide a disposable V5, V6 or concurrency database')
    if args.concurrency in (args.v5,args.v6) and args.concurrency is not None:
        parser.error('use a separate freshly seeded database for committed concurrency fixtures')
    if args.v5:
        acceptance(args,args.v5,False)
    if args.v6:
        acceptance(args,args.v6,True)
    if args.concurrency:
        concurrency(args,args.concurrency)


if __name__=='__main__':
    main()
