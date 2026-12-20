#!/usr/bin/env bash
# Rebuild the PDF documents from the Markdown sources (needs pandoc and wkhtmltopdf).  Run from the project root:
#   bash Source/tools/build_documents.sh
set -e; cd "$(dirname "$0")/../.."
mk() { pandoc -f gfm -t html5 -s --metadata pagetitle="$3" --css Source/tools/pdf.css --embed-resources --pdf-engine=wkhtmltopdf \
       --pdf-engine-opt=--enable-local-file-access --pdf-engine-opt=--page-size --pdf-engine-opt=A4 \
       --pdf-engine-opt=--margin-top --pdf-engine-opt=14mm --pdf-engine-opt=--margin-bottom --pdf-engine-opt=14mm \
       --pdf-engine-opt=--margin-left --pdf-engine-opt=12mm --pdf-engine-opt=--margin-right --pdf-engine-opt=12mm \
       "Source/Documentation_md/$1.md" -o "$2"; }
mk Solution_Document Documentation/Solution_Document.pdf "Solution Document"
mk Relational_Model  Documentation/Relational_Model.pdf  "Relational Model"
mk Normalization     Documentation/Normalization.pdf     "Normalization"
mk Problems_Faced    Documentation/Problems_Faced.pdf    "Problems Faced"
mk Submission_Guide  Submission_Guide.pdf                "Submission Guide"
