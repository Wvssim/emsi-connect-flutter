import asyncio
import re
import time
from pathlib import Path

import pymupdf

import local_index
from brochure_lists import PASSAGES, career_passages, contact_passages
from embedding_service import generate_embeddings

PDF_PATH = Path(__file__).parent / "documents" / "Brochure-EMSI.pdf"

CHUNK_SIZE = 1200
CHUNK_OVERLAP = 200
BATCH_SIZE = 8


# Infographies : l'extraction sépare les nombres de leurs libellés. Leur contenu
# est donc transcrit à la main depuis les pages de la brochure.
TRANSCRIPTIONS = {
    4: (
        "EMSI, la plus grande institution d'enseignement privée au Maroc. "
        "Chiffres clés de l'EMSI : N°1 des écoles privées au Maroc ; "
        "19 campus au Maroc ; 6 centres de carrières ; "
        "plus de 150 laboratoires de pointe de travaux pratiques ; "
        "plus de 400 recruteurs partenaires ; "
        "plus de 16000 élèves ingénieurs en formation ; "
        "plus de 21000 lauréats, dont plus de 5000 actifs à l'international ; "
        "plus de 800 professeurs hautement qualifiés. "
        "Historique de l'EMSI, depuis près de 40 ans au service d'un Maroc "
        "compétitif : avril 1986, création de l'EMSI à Casablanca ; "
        "1990, première promotion ; 1996, ouverture de l'EMSI Rabat ; "
        "2004, ouverture de l'EMSI Marrakech ; 2008, démarrage des filières "
        "Génie Civil & BTP et Génie Industriel ; 2011, accréditation de "
        "toutes les filières dans l'ensemble des villes."
    ),
    9: (
        "Filières proposées par l'EMSI : Ingénierie Informatique & Réseaux "
        "(IIR), Ingénierie des Automatismes & Informatique Industrielle "
        "(IAII), Génie Industriel (GI), Génie Électrique & Systèmes "
        "Intelligents (GESI), Génie Civil, Bâtiments & Travaux Publics (GC), "
        "Génie Financier (GF). "
        "Cursus : 2 années préparatoires, puis 3 années de cycle d'ingénieur, "
        "pour obtenir le diplôme d'ingénieur d'État. "
        "Spécialisations (options) de la filière Ingénierie Informatique & "
        "Réseaux (IIR) : option 1, Intelligence Artificielle et Sciences des "
        "Données ; option 2, Cybersécurité et Infrastructure Réseaux ; "
        "option 3, Développement Digital et Systèmes d'Information. "
        "Spécialisations (options) de la filière Génie Financier (GF) : "
        "option 1, Actuariat et Finance ; option 2, Ingénierie et Corporate "
        "Finance. Le choix des options se fait en 4ème année."
    ),
}


def clean_page(page, page_number):
    """Texte nettoyé d'une page, lu bloc par bloc pour garder les colonnes."""
    if page_number in TRANSCRIPTIONS:
        return TRANSCRIPTIONS[page_number]

    blocks = []
    for *_, text, _, kind in page.get_text("blocks"):
        # Recolle les mots coupés en fin de ligne, puis réduit les espaces.
        text = re.sub(r"(\w)-\s*\n\s*(?=[a-zà-ÿ])", r"\1", text)
        text = " ".join(text.split()).replace(" • ", "\n• ")
        spaced_header = re.fullmatch(r"(\S ){8,}\S", text)
        if kind != 0 or not text or text.isdigit() or spaced_header:
            continue
        blocks.append(text)
    # Un bloc ou une puce par ligne : chaque liste reste sous son titre.
    return "\n".join(blocks)


def split_text(text, chunk_size=CHUNK_SIZE, chunk_overlap=CHUNK_OVERLAP):
    if not 0 <= chunk_overlap < chunk_size:
        raise ValueError("Chevauchement invalide")

    chunks = []
    start = 0
    while start < len(text):
        end = min(start + chunk_size, len(text))
        chunk = text[start:end].strip()
        if chunk:
            chunks.append(chunk)
        if end == len(text):
            break
        start = end - chunk_overlap
    return chunks


def extract_records(chunk_size=CHUNK_SIZE, chunk_overlap=CHUNK_OVERLAP):
    """Extraction, nettoyage et chunking, page par page."""
    records = []
    with pymupdf.open(PDF_PATH) as document:
        for page_number, page in enumerate(document, 1):
            text = clean_page(page, page_number)
            passages = [p for number, p in PASSAGES if number == page_number]
            passages += career_passages(text, page_number)
            passages += contact_passages(text, page_number)
            # Page 39 : tout son contenu est déjà dans des passages dédiés.
            chunks = (
                [] if page_number == 39
                else split_text(text, chunk_size, chunk_overlap)
            )
            for chunk in passages + chunks:
                records.append({
                    "source": PDF_PATH.name,
                    "page_number": page_number,
                    "content": chunk,
                })
    if not records:
        raise ValueError("Aucun texte extrait")
    return records


async def embed_records(records):
    """Vectorisation par lots."""
    for start in range(0, len(records), BATCH_SIZE):
        batch = records[start:start + BATCH_SIZE]
        vectors = await generate_embeddings([r["content"] for r in batch])
        for record, vector in zip(batch, vectors):
            record["embedding"] = vector
        print("Embeddings :", start + len(batch), "/", len(records))


async def main():
    from supabase_service import supabase

    t0 = time.perf_counter()
    records = extract_records()
    print("Nombre de chunks :", len(records))
    await embed_records(records)

    if supabase is None:
        local_index.save(records)
        print("Supabase non configuré : index local enregistré")
        return

    # Suppression de l'ancienne indexation
    supabase.table("document_chunks").delete().eq(
        "source", PDF_PATH.name
    ).execute()

    # Enregistrement des nouveaux chunks
    for start in range(0, len(records), BATCH_SIZE):
        supabase.table("document_chunks").insert(
            records[start:start + BATCH_SIZE]
        ).execute()

    print(
        "Indexation terminée en",
        round(time.perf_counter() - t0, 2),
        "secondes",
    )


if __name__ == "__main__":
    asyncio.run(main())
