"""Build the eight-page V6 bonus PDF from ownership data and rendered SVG diagrams.

Render the editable class/sequence PlantUML sources and architecture_render.dot
to SVG first. The architecture uses the editable layout SVG, checked against DOT and PlantUML. Set PDFIMG to that directory and run this file using Python with
ReportLab, svglib and pypdfium2. The standalone architecture and sequence PNGs
are rendered from the corresponding PDF pages to preserve labels and captions.
"""
import json
import os
from pathlib import Path
from html import escape

from reportlab.pdfgen import canvas
from reportlab.lib import colors
from reportlab.lib.pagesizes import A4, landscape
from reportlab.lib.styles import ParagraphStyle
from reportlab.platypus import Paragraph, Table, TableStyle
from reportlab.graphics import renderPDF
from svglib.svglib import svg2rlg
import pypdfium2

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
IMG = Path(os.environ['PDFIMG'])
OUT = Path(os.environ.get('BONUS_OUT', str(ROOT / 'Bonus' / 'Bonus_Design.pdf')))
SERVICES = json.loads((HERE / 'service_ownership.json').read_text(encoding='utf8'))['services']

INK = colors.HexColor('#213247')
BLUE = colors.HexColor('#214e73')
PALE = colors.HexColor('#eef4f8')
LINE = colors.HexColor('#ccd9e3')
M = 34
pdf = canvas.Canvas(str(OUT))
pdf.setTitle('The Prerequisite Maze | V6 bonus system design')
pdf.setAuthor('Information Modeling project team')
page_number = 0


def page(title, wide=False):
    global W, H, Y, page_number
    if page_number:
        pdf.showPage()
    page_number += 1
    W, H = landscape(A4) if wide else A4
    pdf.setPageSize((W, H))
    pdf.setStrokeColor(LINE)
    pdf.line(M, H-27, W-M, H-27)
    pdf.setFillColor(BLUE)
    pdf.setFont('Helvetica-Bold', 8)
    pdf.drawString(M, H-20, 'INFORMATION MODELING / V6')
    pdf.setFont('Helvetica', 8)
    pdf.drawRightString(W-M, H-20, 'Idea 5 | Proposed application design')
    pdf.line(M, 31, W-M, 31)
    pdf.drawString(M, 19, 'The Prerequisite Maze')
    pdf.drawRightString(W-M, 19, f'{page_number} / 8')
    Y = H-42
    paragraph(title, size=17, bold=True, color=BLUE, space=10)


def paragraph(text, size=10, bold=False, color=INK, space=5, x=None, width=None):
    global Y
    style = ParagraphStyle('p', fontName='Helvetica-Bold' if bold else 'Helvetica',
                           fontSize=size, leading=size*1.27, textColor=color, splitLongWords=True)
    x = M if x is None else x
    width = W-2*M if width is None else width
    item = Paragraph(text, style)
    _, height = item.wrap(width, H)
    item.drawOn(pdf, x, Y-height)
    Y -= height+space
    if Y < 36:
        raise ValueError(f'Page {page_number} overflow at {text[:85]}')


def table(rows, fractions, size=9):
    global Y
    data = []
    for i, row in enumerate(rows):
        style = ParagraphStyle('cell', fontName='Helvetica-Bold' if i==0 else 'Helvetica',
            fontSize=size, leading=size*1.27, textColor=colors.white if i==0 else INK)
        data.append([Paragraph(str(x), style) for x in row])
    item = Table(data, colWidths=[(W-2*M)*f for f in fractions], hAlign='LEFT')
    item.setStyle(TableStyle([
        ('BACKGROUND',(0,0),(-1,0),BLUE),
        ('ROWBACKGROUNDS',(0,1),(-1,-1),[PALE,colors.white]),
        ('VALIGN',(0,0),(-1,-1),'TOP'),
        ('TOPPADDING',(0,0),(-1,-1),6),
        ('BOTTOMPADDING',(0,0),(-1,-1),6),
        ('LEFTPADDING',(0,0),(-1,-1),7),
        ('RIGHTPADDING',(0,0),(-1,-1),7),
        ('LINEBELOW',(0,-1),(-1,-1),0.5,LINE)
    ]))
    _, height = item.wrap(W-2*M,H)
    item.drawOn(pdf,M,Y-height)
    Y -= height+8
    if Y < 36:
        raise ValueError(f'Table overflow on page {page_number}')


def drawing(name, x, top, maxw, maxh):
    source = ROOT / 'Source/Diagrams/architecture_layout.svg' if name == 'architecture' else IMG / (name+'.svg')
    item = svg2rlg(str(source))
    scale = min(maxw/item.width, maxh/item.height)
    used = item.height*scale
    pdf.saveState()
    pdf.translate(x+(maxw-item.width*scale)/2,top-used)
    pdf.scale(scale,scale)
    renderPDF.draw(item,pdf,0,0)
    pdf.restoreState()
    return used


def pattern(title, desc, name, maxh):
    global Y
    paragraph(title,12,True,BLUE,3)
    paragraph(desc,9.8,space=6)
    Y -= drawing(name,M,Y,W-2*M,maxh)+9
    if Y < 36:
        raise ValueError(f'Pattern overflow: {title}')


page('1. Services and table ownership')
paragraph('<b>Business problem.</b> Preserve each student’s admission curriculum; teach versioned courses; '
          'schedule rooms and instructors; admit students only after academic and seat checks; keep grades and retakes.')
paragraph('<b>Implementation boundary.</b> The V6 SQL database has 24 tables and tested rules/roles. '
          'The Python prototype evaluates domain rules. The five services, APIs, separate data stores and message infrastructure are the proposed design.',space=12)
rows=[['Service / responsibility','Owned domain tables','Main operations']]
short_ops={
 'SCS':'Admit student; create edition; maintain requirements and electives; get student and original curriculum.',
 'CCS':'Create version; define prerequisites and groups; define co-requisite; approve equivalent; read rules.',
 'SCH':'Define term window; draft and publish section; schedule room/instructor; coordinate capacity and cancellation.',
 'REG':'Register bundle; waitlist/promote; transfer; withdraw; record outcome; prerequisite blockers; apply controls.',
 'GOV':'Request/decide waiver; read effective approvals; audit changes; notify.'
}
for key,data in SERVICES.items():
    rows.append([f'<b>{key} · {escape(data["name"])}</b><br/>{escape(data["responsibility"])}',
                 '<br/>'.join(data['tables'])+f'<br/><b>{len(data["tables"])} '+('table' if len(data['tables'])==1 else 'tables')+'</b>',short_ops[key]])
table(rows,[.36,.33,.31],size=9.1)
paragraph('<b>Ownership rule.</b> Each domain table appears once (6 + 7 + 7 + 1 + 3 = 24). '
          'Foreign keys crossing services become logical ID references in the distributed design. '
          'Owner APIs validate references; identities persist for history. REG owns internal seat controls, student locks and request/results; '
          'SCH and REG own their outboxes; GOV owns consumed-event IDs. These records are proposed technical storage.',9.7)
paragraph('Detailed operations and ownership are in Source/tools/service_ownership.json. The physical relation inventory is in the V6 Relational Model.',8.5,color=BLUE)

page('2. Architecture and communication',wide=True)
paragraph('Solid blue arrows carry synchronous request/response or local datastore access. Dashed orange arrows carry asynchronous messages via the broker. Labels below identify each arrow payload.',9.5,space=5)
# Draw the compact architecture with labels matching the editable DOT.
Y -= drawing('architecture',M,Y,W-2*M,310)+4
table([['Client and gateway','Inter-service calls / cache','Coordination and messages'],
       ['H · HTTPS / JWT<br/>I · OIDC / signing keys<br/>G1 · students/plans<br/>G2 · courses/rules<br/>G3 · schedule<br/>G4 · register/results<br/>G5 · waivers/audit',
        'V · version validation (SCS/SCH → CCS)<br/>Q1 · student/status (REG → SCS)<br/>Q2 · rules/equivalents (REG → CCS)<br/>Q3 · waivers (REG → GOV)<br/>Q4 · schedule/assigned instructor (REG → SCH)<br/>C · immutable version rules',
        'P · pause/apply/cancel (SCH → REG)<br/>E1 · SectionControlChanged (SCH → broker → REG)<br/>E2 · RegistrationChanged (REG → broker → GOV)<br/>N1 · student contact<br/>N2 · notify<br/>SQL · own data store']],
        [.30,.37,.33],size=8.2)
paragraph('Payment, maps and file storage have no corresponding workflow in this model. Editable architecture: architecture_layout.svg / architecture_render.dot / architecture.puml.',8.1,color=BLUE,space=2)

page('3. Cross-service query and effective scheduling')
paragraph('<b>Official Q1:</b> Which students are blocked from section S by missing prerequisites?',11,space=7)
table([['Source / owner','How REG obtains the facts'],
       ['SCH · Section and Term','Versioned section read copy; refresh from SCH for current section, version, term and dates.'],
       ['SCS · Student','Request active students admitted by the cutoff; obtain name and original curriculum.'],
       ['CCS · Course Version and rules','Request mandatory and alternative rules and direct effective approved equivalents; immutable rule editions may be cached.'],
       ['GOV · Academic Exception','Request effective prerequisite waivers for candidate/version/optional term in a batch.'],
       ['REG · Registration','Read completed results, outcome dates and course history locally.']],
      [.34,.66],9.4)
paragraph('At the chosen cutoff, check prior completed academic periods and effective passing outcomes. '
          'Apply minimum grades, all mandatory requirements and one option per alternative group, with effective scoped waivers. '
          'Return each blocked student and missing-prerequisite reason. The SQL Q1 calls fn_prerequisite_blockers and emits PREREQ_MISSING or ALT_PREREQ_GROUP_UNSATISFIED. '
          'Capacity and co-requisite failures are separate from this query.')
paragraph('<b>Coordination of effective seats and status</b>',11,True,BLUE,5)
table([['Step','Authoritative effect'],
       ['1 · Pause','SCH sends a pending revision. REG locks the local section control, persists Paused and acknowledges; no new admission can use that revision.'],
       ['2 · Validate','SCH checks the schedule and room/instructor rules; REG checks enrolled count before a decrease and the required cancellation/co-requisite outcomes.'],
       ['3 · Apply','SCH stages the approved revision, then sends it to REG. REG checks the revision, applies controls and any cancellation outcomes in one transaction, then acknowledges. SCH finalizes the displayed revision and releases cancelled reservations after acknowledgement.'],
       ['4 · Publish or recover','SCH commits SectionControlChanged through its outbox. REG refreshes only the reporting copy, ignores old revisions and retries incomplete commands with the same revision. Rejection restores the prior approved policy; unresolved changes stay paused.']],
      [.22,.78],9.2)
paragraph('REG owns the admission decision and derives occupied seats from its Enrolled records. A pause serializes with enrollment; a late event cannot restore capacity or reopen a section. '
          'Mutable student status, effective equivalents and relevant waivers are read from their owners at the evaluation cutoff; missing required facts make the request retryable. '
          'A cached rule edition cannot establish fresh approval. Reports label their revision and signal unavailable facts.',9.3,color=INK)

page('4. Design patterns · service boundaries')
pattern('API Gateway · architectural','The gateway authenticates callers, applies student-ID/staff route policy and routes to the five owner APIs. The client request key is forwarded to REG.',
        'class_1_api_gateway',210)
pattern('Database per Service · architectural','REG’s repository persists its own domain and internal records; SectionControl and StudentCoordination are local locks. SCS/SCH IDs are validated logical references. Other service facts are read through clients.',
        'class_2_database_per_service',310)

page('5. Design patterns · committed changes and states')
pattern('Publish–Subscribe with Transactional Outbox · architectural',
        'SCH and REG store committed changes with local facts. A relay publishes them to the broker. REG ignores old revisions; GOV deduplicates event IDs for audit and notification work.',
        'class_3_publish_subscribe',270)
pattern('State · object-oriented','The context delegates transition permission to seven states. The V6 prototype implements the state classes; the context class in the diagram is proposed. Academic and seat rules also apply.',
        'class_5_state_registration',230)
paragraph('Enrolled → Dropped, Withdrawn, Incomplete, Completed, Cancelled. Waitlisted → Enrolled, Dropped, Cancelled. '
          'Dropped → Enrolled. Incomplete → Completed. Completed, Withdrawn and Cancelled are terminal. '
          'The native prototype check compared 49 state pairs with zero mismatches.',9.2)

page('6. Design patterns · policy evaluation',wide=True)
top=Y
left=360
x2=M+left+28
begin=Y
paragraph('Composite · object-oriented',12,True,BLUE,3,x=M,width=left)
paragraph('REG combines nine checks and their violation codes. PrerequisiteRule handles mandatory/alternative rules; CorequisiteRule handles concurrent participation. CapacityRule tests the seat limit under the control lock.',9.8,space=5,x=M,width=left)
used=drawing('class_4_composite_rules',M,Y,left,365)
y1=Y-used
Y=begin
paragraph('Strategy · object-oriented',12,True,BLUE,3,x=x2,width=W-M-x2)
paragraph('Ctx uses GradeScale when evaluating prerequisites or retakes. LetterGradeScale implements the current ranking and passing policy, reducing repeated grade comparisons.',9.8,space=5,x=x2,width=W-M-x2)
used=drawing('class_6_strategy_grade_scale',x2,Y,W-M-x2,300)
Y=min(y1,Y-used)-9
paragraph('Course UML (Section 1): class attributes and operations, associations, aggregation, dependency, and generalization/realization. '
          'The final native prototype compared 780 eligibility pairs and 49 transition pairs with zero mismatches. Distributed classes remain design.',8.7,color=BLUE,space=3)

page('7. Critical flow · register in a section')
paragraph('The request may include a co-requisite bundle. REG uses the key and its local student/section locks; the effective controls include the committed window, version, offering status, meetings and capacity. Check prior grades, exact/directed equivalents, alternatives and scoped waivers, co-requisites, retake and timetable rules. Compare Enrolled count with capacity before saving.',9.4,space=6)
Y -= drawing('sequence_register',M-7,Y,W-2*M+14,633)+5
paragraph('Local success commits registrations, request-result and outbox together. A rejection saves the result alone. '
          'A transient failure rolls back, and a completed request is replayed after a lost response. The original core SQL prevents duplicate enrollments; durable keyed responses are proposed here.',8.8,space=3)

page('8. Roles, security and service failure')
paragraph('Proposed gateway: authenticated student ID must match the request/record; staff routes require the proper role. Services recheck scope and ownership. The current SQL implements local grants, registration RLS, business triggers and audit. No student DB login exists.',9.5,space=6)
table([['Role','Permitted activities and point of enforcement'],
       ['Student','Gateway/REG proposal: own history, register/withdraw/waitlist only as self.'],
       ['Advisor · r_advisor','Read authorized academic records; request waiver only (column-limited insert). No audit.'],
       ['Instructor · r_instructor','Registration RLS for assigned sections with trusted app.user_email; student ID/name read, email restricted. Record/finalize grade or Incomplete via column grant and invoker trigger. The SQL name list is not row-scoped; trusted app enforces authorized lookup.'],
       ['Registrar · r_registrar','Admit student on fixed curriculum, profile/status changes, register/transfer/bundle/waitlist commands, permitted outcome edits and waive decisions. No direct insert/delete or registration identity edit, no audit read.'],
       ['Coordinator · r_coordinator','Maintain curriculum/catalog/scheduling under constraints, decide waivers, read registrations. No direct registration write.'],
       ['Admin · r_admin','Broad administration within guards; register and edit allowed outcomes. No direct registration insert/delete/identity update or truncate. Read audit; no alteration of audit records.'],
       ['Management · r_report','Read v_management_term_enrolments aggregates only; individual grades and exceptions denied.']],
      [.24,.76],8.3)
paragraph('Instructor identities are set transaction-locally only by a trusted service after authentication; no direct instructor SQL login. The database owner/superuser remains outside ordinary role restrictions.',8.6,space=6)
table([['Component unavailable','Expected design behavior'],
       ['SCS / CCS / GOV','Required facts missing: 503 and rollback, same key retries. A waiver lookup is unnecessary when all rules pass without one.'],
       ['SCH','An unpaused effective control can serve registration using its committed facts. Paused revision remains closed until recovery. Fresh report/instructor-scope queries fail when required information is unavailable.'],
       ['REG DB or timeout','If no commit, rollback and retry. Unknown post-commit result can be recovered by the same key; do not enroll twice.'],
       ['Broker / email / SMS','Outbox retains committed event; relay retries, GOV deduplicates event IDs and retries notification. Enrollment remains committed.'],
       ['Gateway / identity','Reject unauthenticated operations; retry with the same key if a response was lost.']],
      [.27,.73],8.3)
paragraph('Evidence: final native V6 SQL checks (70 core, 68 role, 8 concurrent scenarios) and Python parity are recorded in Evidence/V6_Final. '
          'The bonus service protocol and fault scenarios are design walkthroughs. The official security and UML requirements guide the design. '
          'Sources: assignment bonus rubric; Section 1 UML; V6 SQL and prototype; team-approved policies. AI-assisted editing/rendering with PlantUML, Graphviz and ReportLab.',8.5,color=BLUE,space=2)

pdf.save()
doc = pypdfium2.PdfDocument(str(OUT))
assert len(doc)==8, f'Bonus PDF contains {len(doc)} pages'
for index, filename in ((1,'Architecture.png'),(6,'Sequence_Registration.png')):
    p=doc[index]
    p.render(scale=3).to_pil().save(OUT.parent/filename)
print('Bonus_Design.pdf: 8 pages. Architecture and sequence previews updated.')

