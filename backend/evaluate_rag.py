"""Défis 2 à 5 : mesure l'effet des paramètres du RAG.

Usage : python evaluate_rag.py chunking | search | generation
                                   | memory | questions

La recherche est faite en mémoire, avec la même similarité cosinus exacte que
match_documents : la table document_chunks n'est donc pas modifiée.
"""
import asyncio
import json
import re
import sys
import time

import ingest_documents as ingest
import ollama_service as ollama
from brochure_lists import complete_list
from embedding_service import generate_embedding

sys.stdout.reconfigure(encoding="utf-8")

# question, pages de référence, motif qu'un passage pertinent doit contenir,
# motif attendu dans une réponse correcte.
QUESTIONS = [
    ("En quelle année l'EMSI a-t-elle été créée ?",
     {4, 5}, r"1986", r"1986"),
    ("Combien de campus possède l'EMSI ?",
     {2, 5, 39}, r"19 (campus|sites)", r"\b19\b"),
    ("Quelles sont les spécialisations IIR ?",
     {9, 10, 11}, r"Cybers[ée]curit[ée]",
     r"(?=.*(intelligence artificielle|\bIA\b))(?=.*cybers)(?=.*d[ée]veloppement)"),
    ("Quels métiers puis-je exercer après une spécialisation en IA ?",
     {11}, r"Data Scientist|MLOps", r"data scientist|mlops|big data"),
]
UNANSWERABLE = "Qui sera le directeur de l'EMSI en 2050 ?"
FALSE_PREMISE = "L'EMSI a-t-elle été créée en 1970 ?"


def cosine(a, b):
    dot = sum(x * y for x, y in zip(a, b))
    norm = (sum(x * x for x in a) * sum(y * y for y in b)) ** 0.5
    return dot / norm


async def index(size, overlap):
    start = time.perf_counter()
    records = ingest.extract_records(size, overlap)
    await ingest.embed_records(records)
    return records, round(time.perf_counter() - start, 1)


def search(records, vector, top_k, threshold):
    scored = [
        {**r, "similarity": cosine(vector, r["embedding"])} for r in records
    ]
    scored.sort(key=lambda r: -r["similarity"])
    return [r for r in scored[:top_k] if r["similarity"] >= threshold]


def context_of(documents):
    # Même format que rag_service.build_context.
    return "\n\n".join(
        f"Document : {d['source']}\nPage : {d['page_number']}\n"
        f"Contenu : {d['content']}" for d in documents
    )


async def answer(question, documents):
    text = await ollama.generate_answer(
        [{"role": "user", "content": question}], context=context_of(documents)
    )
    return complete_list(question, text, documents)


async def evaluate(records, vectors, top_k, threshold):
    rows = []
    for (question, pages, relevant, expected), vector in zip(
        QUESTIONS, vectors
    ):
        documents = search(records, vector, top_k, threshold)
        good = [
            d["page_number"] in pages
            and bool(re.search(relevant, d["content"], re.I))
            for d in documents
        ]
        start = time.perf_counter()
        text = await answer(question, documents) if documents else ""
        rows.append({
            "question": question,
            "fragments": len(documents),
            "pages": [d["page_number"] for d in documents],
            "scores": [round(d["similarity"], 3) for d in documents],
            "precision": round(sum(good) / len(good), 2) if good else 0,
            "correct": bool(re.search(expected, text, re.I | re.S)),
            "temps": round(time.perf_counter() - start, 1),
            "reponse": text,
        })
    return rows


def show(name, rows, extra=""):
    precision = sum(r["precision"] for r in rows) / len(rows)
    correct = sum(r["correct"] for r in rows)
    print(f"\n### {name} {extra} | precision@k moyenne {precision:.2f} "
          f"| réponses correctes {correct}/{len(rows)}")
    for r in rows:
        print(json.dumps(r, ensure_ascii=False))


async def question_vectors():
    return [await generate_embedding(q[0]) for q in QUESTIONS]


async def chunking():
    vectors = await question_vectors()
    for name, size, overlap in (
        ("A", 400, 50), ("B", 800, 150), ("C", 1200, 200)
    ):
        records, seconds = await index(size, overlap)
        rows = await evaluate(records, vectors, 5, 0.45)
        show(name, rows, f"{size}/{overlap} | {len(records)} chunks "
                         f"| vectorisation {seconds} s")


async def search_parameters():
    vectors = await question_vectors()
    records, _ = await index(ingest.CHUNK_SIZE, ingest.CHUNK_OVERLAP)
    for name, top_k, threshold in (
        ("A", 3, 0.45), ("B", 5, 0.45), ("C", 5, 0.60), ("D", 10, 0.45)
    ):
        rows = await evaluate(records, vectors, top_k, threshold)
        show(name, rows, f"top-k {top_k}, seuil {threshold}")


async def generation():
    records, _ = await index(ingest.CHUNK_SIZE, ingest.CHUNK_OVERLAP)

    async def documents_for(question):
        return search(records, await generate_embedding(question), 5, 0.45)

    cases = [
        (q, await documents_for(q))
        for q in (QUESTIONS[0][0], QUESTIONS[2][0], FALSE_PREMISE,
                  UNANSWERABLE)
    ]

    print("\n## Expérience A : température")
    for value in (0, 0.3, 0.9):
        ollama.TEMPERATURE = value
        for question, documents in cases:
            answers = [await answer(question, documents) for _ in range(3)]
            print(json.dumps({
                "temperature": value, "question": question,
                "reponses_distinctes": len(set(answers)), "reponses": answers,
            }, ensure_ascii=False))

    ollama.TEMPERATURE = 0.3
    print("\n## Expérience B : num_predict")
    question = "Présente la filière Ingénierie Informatique et Réseaux."
    documents = await documents_for(question)
    for value in (64, 256, 512):
        ollama.NUM_PREDICT = value
        text = await answer(question, documents)
        print(json.dumps({"num_predict": value, "caracteres": len(text),
                          "reponse": text}, ensure_ascii=False))
    ollama.NUM_PREDICT = 512


async def questions():
    """Questions des étapes 9 et 13 du TP8, avec la configuration retenue."""
    records, _ = await index(ingest.CHUNK_SIZE, ingest.CHUNK_OVERLAP)
    for question in (
        *(q[0] for q in QUESTIONS),
        "Quand l'EMSI a-t-elle été créée ?",
        "Quelles sont les filières proposées ?",
        "Présente la filière Ingénierie Informatique et Réseaux.",
        FALSE_PREMISE,
        UNANSWERABLE,
    ):
        start = time.perf_counter()
        documents = search(records, await generate_embedding(question),
                           5, 0.45)
        text = (await answer(question, documents) if documents
                else "Aucun passage pertinent trouvé.")
        print(f"\nQ : {question}\nR : {text}")
        print("Pages :", sorted({d["page_number"] for d in documents}),
              "| scores :", [round(d["similarity"], 2) for d in documents],
              f"| {time.perf_counter() - start:.1f} s")


async def memory():
    first = "@emsi Présente la filière {}."
    follow_ups = ("Quelles sont ses spécialisations ?",
                  "Quels sont ses débouchés ?",
                  "Combien de campus possède l'EMSI ?")
    for name in ("Ingénierie Informatique et Réseaux", "Génie Civil"):
        history = [
            {"role": "user", "content": first.format(name)[6:]},
            {"role": "assistant",
             "content": f"La filière {name} forme des ingénieurs d'État."},
        ]
        for question in follow_ups:
            print(f"[{name}] {question} -> "
                  f"{await ollama.rewrite_question(history, question)}")


COMMANDS = {
    "chunking": chunking,
    "search": search_parameters,
    "generation": generation,
    "memory": memory,
    "questions": questions,
}

if __name__ == "__main__":
    if len(sys.argv) != 2 or sys.argv[1] not in COMMANDS:
        sys.exit(__doc__)
    asyncio.run(COMMANDS[sys.argv[1]]())
