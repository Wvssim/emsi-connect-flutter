"""Index de secours, utilisé tant que Supabase n'est pas configuré.

Même recherche que match_documents : similarité cosinus exacte.
"""
import json
from pathlib import Path

INDEX_PATH = Path(__file__).parent / "documents" / "index_local.json"


def save(records):
    INDEX_PATH.write_text(
        json.dumps(records, ensure_ascii=False), encoding="utf-8"
    )


def _cosine(a, b):
    dot = sum(x * y for x, y in zip(a, b))
    norm = (sum(x * x for x in a) * sum(y * y for y in b)) ** 0.5
    return dot / norm


def search(embedding, match_count):
    records = json.loads(INDEX_PATH.read_text(encoding="utf-8"))
    scored = [
        {
            "source": r["source"],
            "page_number": r["page_number"],
            "content": r["content"],
            "similarity": _cosine(embedding, r["embedding"]),
        }
        for r in records
    ]
    scored.sort(key=lambda r: -r["similarity"])
    return scored[:match_count]
