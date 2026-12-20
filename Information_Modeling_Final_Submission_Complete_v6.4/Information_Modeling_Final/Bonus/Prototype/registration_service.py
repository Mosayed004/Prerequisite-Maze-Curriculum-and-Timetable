"""Reference implementation of the Registration service's domain model (Bonus design, patterns section).
It is a PROTOTYPE used to demonstrate and cross-check the design patterns; it is not a deployed service.

Patterns in this file
  Strategy   : GradeScale / LetterGradeScale        (how a grade is compared with a minimum)
  Composite  : RegistrationRule / CompositeRule     (eligibility = a tree of rules; every leaf returns violations)
  State      : RegistrationState and subclasses     (legal registration status transitions)
  Repository : AcademicRepository                    (read access to the data the rules need; hides SQL)
"""
from __future__ import annotations
from abc import ABC, abstractmethod
from dataclasses import dataclass, field
from psycopg.rows import dict_row

# ---------------------------------------------------------------- Strategy
class GradeScale(ABC):
    @abstractmethod
    def rank(self, grade): ...
    def passes(self, grade, minimum=None):
        return self.rank(grade) >= (self.rank(minimum) if minimum else self.pass_rank)
    pass_rank = 4
class LetterGradeScale(GradeScale):
    _R = {'A':13,'A-':12,'B+':11,'B':10,'B-':9,'C+':8,'C':7,'C-':6,'D+':5,'D':4,'P':4,'F':0,'NP':0}
    def rank(self, grade): return self._R.get(grade, -1)

# ---------------------------------------------------------------- Repository
class AcademicRepository:
    """Loads the rows the rules need. In the target architecture each method is a call to the owning service or a local read model."""
    def __init__(self, connection):
        cur = connection.cursor(row_factory=dict_row)
        def all_(sql): cur.execute(sql); return cur.fetchall()
        self.as_of = all_('select fn_as_of() as date')[0]['date']
        self.terms = {r['term_id']: r for r in all_('select * from academic_term')}
        self.student = {r['student_id']: r for r in all_("select * from student")}
        self.section = {r['section_id']: r for r in all_("select s.*, v.course_id from course_section s join course_version v using (course_version_id)")}
        self.cv_course = {r['course_version_id']: r['course_id'] for r in all_("select course_version_id, course_id from course_version")}
        self.reg = all_("select r.*, s.course_version_id, s.term_id, v.course_id from registration r join course_section s using (section_id) join course_version v using (course_version_id)")
        self.prereq = all_("select * from course_prerequisite")
        self.groups = all_("select * from prerequisite_alternative_group")
        self.alts = all_("select * from prerequisite_alternative")
        self.coreq = all_("select * from course_corequisite")
        self.equiv = [r for r in all_("select * from course_equivalency") if r['approval_status']=='Approved']
        self.waivers = [r for r in all_("select * from academic_exception") if r['approval_status']=='Approved']
        self.avail = all_("select * from course_offering_availability")
        self.meetings = all_("select * from section_meeting")
        self.code = {r['course_version_id']: r['code'] for r in all_("select cv.course_version_id, c.course_code as code from course_version cv join course c using (course_id)")}
    def has_waiver(self, student, cv, term, kind):
        return any(w['student_id']==student and w['course_version_id']==cv and w['exception_type']==kind and w['approval_date']<=self.as_of and (w['term_id'] in (None, term)) for w in self.waivers)

@dataclass
class Ctx:
    student_id: int; section_id: int; repo: AcademicRepository; scale: GradeScale
    sec: dict = field(init=False); stu: dict = field(init=False)
    def __post_init__(self): self.sec = self.repo.section[self.section_id]; self.stu = self.repo.student[self.student_id]
    def version_satisfies(self, source, target):
        return source==target or any(
            e['source_course_version_id']==source and e['satisfies_course_version_id']==target
            and e['approval_date']<=self.repo.as_of for e in self.repo.equiv
        )

    def satisfied(self, required_cv, minimum):
        for r in self.repo.reg:
            if r['student_id']!=self.student_id or r['registration_status']!='Completed':
                continue
            if r['outcome_date']>self.repo.as_of:
                continue
            if self.repo.terms[r['term_id']]['end_date']>=self.repo.terms[self.sec['term_id']]['start_date']:
                continue
            if self.version_satisfies(r['course_version_id'], required_cv) and self.scale.passes(r['final_grade'], minimum):
                return True
        return False

# ---------------------------------------------------------------- Composite
class RegistrationRule(ABC):
    @abstractmethod
    def check(self, ctx: Ctx) -> list[str]: ...          # list of violation codes (empty = satisfied)
class CompositeRule(RegistrationRule):
    def __init__(self, *rules): self.rules = list(rules)
    def check(self, ctx): return [v for r in self.rules for v in r.check(ctx)]
class StudentActiveRule(RegistrationRule):
    def check(self, c): return [] if c.stu['academic_status']=='Active' else ['STUDENT_NOT_ACTIVE']
class SectionOpenRule(RegistrationRule):
    def check(self, c): return [] if c.sec['section_status']=='Open' else ['SECTION_NOT_OPEN']
class RegistrationWindowRule(RegistrationRule):
    def check(self, c):
        term = c.repo.terms[c.sec['term_id']]
        return [] if term['registration_opens_on'] <= c.repo.as_of < term['registration_closes_on'] else ['REGISTRATION_WINDOW_CLOSED']

class OfferingAvailableRule(RegistrationRule):
    def check(self, c):
        bad = any(a['course_version_id']==c.sec['course_version_id'] and a['term_id']==c.sec['term_id'] and a['availability_status'] in ('Unavailable','Cancelled') for a in c.repo.avail)
        return ['OFFERING_UNAVAILABLE'] if bad else []
class RetakePolicyRule(RegistrationRule):
    def check(self, c):
        for r in c.repo.reg:
            if r['student_id']==c.student_id and r['course_id']==c.sec['course_id'] and (r['registration_status'] in ('Enrolled','Incomplete') or (r['registration_status']=='Completed' and r['outcome_date']<=c.repo.as_of and c.scale.rank(r['final_grade'])>=4 and c.version_satisfies(r['course_version_id'],c.sec['course_version_id']))):
                return ['ALREADY_ENROLLED_OR_PASSED']
        return []
class PrerequisiteRule(RegistrationRule):                 # mandatory (AND) prerequisites + alternative groups (OR inside, AND across); waivable
    def check(self, c):
        cv, term = c.sec['course_version_id'], c.sec['term_id']
        if c.repo.has_waiver(c.student_id, cv, term, 'Prerequisite Waiver'): return []
        out = [ 'PREREQ_MISSING' for p in c.repo.prereq if p['target_course_version_id']==cv and not c.satisfied(p['required_course_version_id'], p['minimum_required_grade']) ]
        for g in c.repo.groups:
            if g['target_course_version_id']==cv and not any(c.satisfied(a['required_course_version_id'], None) for a in c.repo.alts if a['alternative_group_id']==g['alternative_group_id']):
                out.append('ALT_PREREQ_GROUP_UNSATISFIED')
        return out
class CorequisiteRule(RegistrationRule):
    def check(self, c):
        cv, term = c.sec['course_version_id'], c.sec['term_id']
        if c.repo.has_waiver(c.student_id, cv, term, 'Corequisite Waiver'): return []
        out=[]
        for k in c.repo.coreq:
            if k['course_version_id']!=cv: continue
            kv=k['corequisite_course_version_id']
            if not c.satisfied(kv, None) and not any(r['student_id']==c.student_id and r['term_id']==term and c.version_satisfies(r['course_version_id'],kv) and c.repo.section[r['section_id']]['section_status']!='Cancelled' and r['registration_status'] in ('Enrolled','Incomplete','Completed') for r in c.repo.reg):
                out.append('COREQ_MISSING')
        return out
class TimetableRule(RegistrationRule):
    def check(self, c):
        mine = [m for m in c.repo.meetings if m['section_id']==c.section_id]
        for r in c.repo.reg:
            if r['student_id']==c.student_id and r['registration_status']=='Enrolled' and r['term_id']==c.sec['term_id'] and r['section_id']!=c.section_id:
                for m2 in c.repo.meetings:
                    if m2['section_id']==r['section_id'] and any(m['day_of_week']==m2['day_of_week'] and m['start_time']<m2['end_time'] and m2['start_time']<m['end_time'] for m in mine):
                        return ['TIMETABLE_CONFLICT']
        return []
class CapacityRule(RegistrationRule):
    def check(self, c):
        n = sum(1 for r in c.repo.reg if r['section_id']==c.section_id and r['registration_status']=='Enrolled')
        return ['SECTION_FULL'] if n >= c.sec['capacity'] else []

def default_eligibility() -> CompositeRule:
    return CompositeRule(StudentActiveRule(), SectionOpenRule(), RegistrationWindowRule(), OfferingAvailableRule(), RetakePolicyRule(),
                         PrerequisiteRule(), CorequisiteRule(), TimetableRule(), CapacityRule())

# ---------------------------------------------------------------- State
class RegistrationState(ABC):
    name = ''
    allowed: set = set()
    def can_move_to(self, target): return target==self.name or target in self.allowed
class Enrolled(RegistrationState):  name='Enrolled'; allowed={'Dropped','Withdrawn','Incomplete','Completed','Cancelled'}
class Waitlisted(RegistrationState):name='Waitlisted';allowed={'Enrolled','Dropped','Cancelled'}
class Dropped(RegistrationState):   name='Dropped';   allowed={'Enrolled'}
class Withdrawn(RegistrationState): name='Withdrawn'; allowed=set()
class Completed(RegistrationState): name='Completed'; allowed=set()
class Incomplete(RegistrationState): name='Incomplete'; allowed={'Completed'}
class Cancelled(RegistrationState): name='Cancelled'; allowed=set()
STATES = {s.name: s() for s in (Enrolled, Waitlisted, Dropped, Withdrawn, Completed, Incomplete, Cancelled)}
