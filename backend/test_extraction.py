import sys
from pathlib import Path

import pymupdf

sys.stdout.reconfigure(encoding="utf-8")

PDF_PATH = Path(__file__).parent / "documents" / "Brochure-EMSI.pdf"

# Page affichée : 4 par défaut, ou celle passée en argument.
page_number = int(sys.argv[1]) if len(sys.argv) > 1 else 4

with pymupdf.open(PDF_PATH) as document:
    print("Nombre de pages :", len(document))
    page = document[page_number - 1]
    print(page.get_text(sort=True))
