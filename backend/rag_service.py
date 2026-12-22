import asyncio

import local_index
from brochure_lists import focus_contacts
from embedding_service import generate_embedding
from supabase_service import supabase

MATCH_COUNT = 5
MATCH_THRESHOLD = 0.45


async def retrieve_documents(question):
    embedding = await generate_embedding(question)

    def search():
        if supabase is None:
            return local_index.search(embedding, MATCH_COUNT)
        return supabase.rpc(
            "match_documents",
            {"query_embedding": embedding, "match_count": MATCH_COUNT},
        ).execute().data

    results = await asyncio.to_thread(search)
    return focus_contacts(question, [
        doc for doc in (results or [])
        if doc["similarity"] >= MATCH_THRESHOLD
    ])


def build_context(documents):
    return "\n\n".join(
        f"Document : {doc['source']}\n"
        f"Page : {doc['page_number']}\n"
        f"Contenu : {doc['content']}"
        for doc in documents
    )
