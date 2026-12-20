"""Rebuild academic PDFs and ERD PDF/PNG from editable sources. Run from project root. Requires markdown-it-py, reportlab, svglib and pypdfium2; set PDFIMG to rendered ERD SVG directory and IM_FONT_DIR to font directory if needed."""
from pathlib import Path
import os,sys,re
from html import escape
from markdown_it import MarkdownIt
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.lib import colors
from reportlab.lib.enums import TA_LEFT
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.platypus import SimpleDocTemplate, Paragraph, Spacer, LongTable, TableStyle, Preformatted, PageBreak
from reportlab.graphics import renderPDF
from svglib.svglib import svg2rlg
import pypdfium2

# Run from the V6 root with dependencies installed. PDFIMG points to
# the directory containing Graphviz SVG renders of both *ERD.dot files.
temp = Path(os.environ['PDFIMG'])

font_dir=Path(os.environ.get('IM_FONT_DIR', str(Path(os.environ.get('WINDIR','C:/Windows'))/'Fonts')))
for name,file in [('Segoe','segoeui.ttf'),('Segoe-Bold','segoeuib.ttf'),('Segoe-Italic','segoeuii.ttf'),
                  ('Segoe-BoldItalic','segoeuiz.ttf'),('Consolas','consola.ttf')]:
    pdfmetrics.registerFont(TTFont(name,str(font_dir/file)))
pdfmetrics.registerFontFamily('Segoe',normal='Segoe',bold='Segoe-Bold',italic='Segoe-Italic',boldItalic='Segoe-BoldItalic')
ink='#1b2939'
muted='#40566f'
blue='#184b77'
styles={
    'h1':ParagraphStyle('title',fontName='Segoe-Bold',fontSize=24,leading=29,textColor=colors.HexColor('#173857'),spaceAfter=10,keepWithNext=True),
    'h2':ParagraphStyle('heading',fontName='Segoe-Bold',fontSize=15,leading=19,textColor=colors.HexColor(blue),spaceBefore=11,spaceAfter=5,keepWithNext=True),
    'h3':ParagraphStyle('subheading',fontName='Segoe-Bold',fontSize=11.5,leading=15,textColor=colors.HexColor(blue),spaceBefore=8,spaceAfter=4,keepWithNext=True),
    'body':ParagraphStyle('body',fontName='Segoe',fontSize=10.1,leading=13.4,textColor=colors.HexColor(ink),spaceAfter=4.0,splitLongWords=True),
    'bullet':ParagraphStyle('bullet',fontName='Segoe',fontSize=9.9,leading=14,textColor=colors.HexColor(ink),spaceAfter=4,leftIndent=13,bulletIndent=2),
    'thead':ParagraphStyle('table head',fontName='Segoe-Bold',fontSize=9.6,leading=12.2,textColor=colors.white),
    'cell':ParagraphStyle('cell',fontName='Segoe',fontSize=9.3,leading=12.2,textColor=colors.HexColor(ink),splitLongWords=True),
    'mono':ParagraphStyle('raw form',fontName='Consolas',fontSize=9.2,leading=12.4,backColor=colors.HexColor('#edf3f9'),borderPadding=8,leftIndent=8,rightIndent=8,spaceBefore=9,spaceAfter=10)
}
md = MarkdownIt('commonmark',{'html':True}).enable('table')

def rich(inline):
    txt=md.renderer.renderInline(inline.children or [],md.options,{})
    return (txt.replace('<strong>','<b>').replace('</strong>','</b>').replace('<em>','<i>').replace('</em>','</i>')
               .replace('<code>', '<font name="Consolas" size="9">').replace('</code>','</font>')
               .replace('<br>','<br/>'))

def footer(canvas, doc):
    w,h=A4
    canvas.setStrokeColor(colors.HexColor('#c8d7e7'))
    canvas.line(48,h-35,w-48,h-35)
    canvas.setFont('Segoe-Bold',8)
    canvas.setFillColor(colors.HexColor(blue))
    canvas.drawString(48,h-26,'INFORMATION MODELING  /  V6')
    canvas.setFont('Segoe',8)
    canvas.setFillColor(colors.HexColor(muted))
    canvas.drawRightString(w-48,h-26,doc.title)
    canvas.line(48,39,w-48,39)
    canvas.drawString(48,25,'Idea 5  |  The Prerequisite Maze')
    canvas.drawRightString(w-48,25,str(doc.page))

def convert(source,out,title):
    tokens=md.parse(source.read_text(encoding='utf8'))
    flux=[]
    width=A4[0]-96
    i=0
    in_item=False
    while i<len(tokens):
        token=tokens[i]
        if token.type=='heading_open':
            flux.append(Paragraph(rich(tokens[i+1]),styles[token.tag]))
            i+=3
        elif token.type=='paragraph_open':
            style='bullet' if in_item else 'body'
            flux.append(Paragraph(rich(tokens[i+1]),styles[style],bulletText='•' if in_item else None))
            i+=3
        elif token.type=='list_item_open':
            in_item=True
            i+=1
        elif token.type=='list_item_close':
            in_item=False
            i+=1
        elif token.type in ('fence','code_block'):
            flux.append(Preformatted(token.content.rstrip(),styles['mono']))
            i+=1
        elif token.type=='html_block' and 'pagebreak' in token.content:
            flux.append(PageBreak())
            i+=1
        elif token.type=='table_open':
            rows=[]
            i+=1
            while tokens[i].type!='table_close':
                if tokens[i].type=='tr_open':
                    rows.append([])
                elif tokens[i].type in ('th_open','td_open'):
                    rows[-1].append(Paragraph(rich(tokens[i+1]),styles['thead' if tokens[i].type=='th_open' else 'cell']))
                    i+=2
                i+=1
            count=len(rows[0])
            ratios = ((0.24,0.22,0.33,0.21) if count==4 else (0.22,0.39,0.39) if count==3 else
                      (0.29,0.71) if count==2 and title=='Academic Deliverable Guide' else (0.38,0.62))
            tab=LongTable(rows, colWidths=[width*f for f in ratios], repeatRows=1,hAlign='LEFT',
                style=TableStyle([('BACKGROUND',(0,0),(-1,0),colors.HexColor('#245376')),
                    ('ROWBACKGROUNDS',(0,1),(-1,-1),[colors.HexColor('#edf4fa'),colors.HexColor('#ffffff')]),
                    ('VALIGN',(0,0),(-1,-1),'TOP'),('LEFTPADDING',(0,0),(-1,-1),8),('RIGHTPADDING',(0,0),(-1,-1),8),
                    ('TOPPADDING',(0,0),(-1,-1),5.5),('BOTTOMPADDING',(0,0),(-1,-1),5.5),
                    ('LINEBELOW',(0,-1),(-1,-1),0.5,colors.HexColor('#b5c6d8'))]))
            flux.extend((tab,Spacer(1,7)))
            i+=1
        else:
            i+=1
    doc=SimpleDocTemplate(str(out), pagesize=A4, leftMargin=48,rightMargin=48,topMargin=49,bottomMargin=48,
         title=title,author='Information Modeling Project Team',subject='The Prerequisite Maze | V6 academic modeling')
    doc.build(flux,onFirstPage=footer,onLaterPages=footer)
    print(out,pypdfium2.PdfDocument(str(out)).__len__())

for stem,out,title in [('Solution_Document','Documentation/Solution_Document.pdf','Solution Document'),
                       ('Normalization','Documentation/Normalization.pdf','Normalization'),
                       ('Relational_Model','Documentation/Relational_Model.pdf','Relational Model'),
                       ('Submission_Guide','Submission_Guide.pdf','Academic Deliverable Guide'),
                       ('Problems_Faced','Documentation/Problems_Faced.pdf','Problems Faced')]:
    convert(Path('Source/Documentation_md')/(stem+'.md'),Path(out),title)

for name in ('Conceptual_ERD','Physical_ERD'):
    svg=temp/(name+'.svg')
    drawing=svg2rlg(str(svg))
    title=name.replace('_',' ')+' | The Prerequisite Maze V6'
    pdf=Path('Diagrams')/(name+'.pdf')
    renderPDF.drawToFile(drawing,str(pdf),title=title)
    diagram=pypdfium2.PdfDocument(str(pdf))
    page=diagram[0]
    longest=max(page.get_width(),page.get_height())
    page.render(scale=3600/longest).to_pil().save(Path('Diagrams')/(name+'.png'))
    print(pdf,round(page.get_width()),round(page.get_height()))


