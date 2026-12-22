import httpx

EMBEDDING_URL = "http://127.0.0.1:11434/api/embed"
EMBEDDING_MODEL = "bge-m3"


async def generate_embeddings(texts):
    async with httpx.AsyncClient(timeout=120.0) as client:
        response = await client.post(
            EMBEDDING_URL,
            json={"model": EMBEDDING_MODEL, "input": texts},
        )
        response.raise_for_status()
        vectors = response.json()["embeddings"]

    if len(vectors) != len(texts) or any(len(v) != 1024 for v in vectors):
        raise ValueError("Embeddings invalides")
    return vectors


async def generate_embedding(text):
    return (await generate_embeddings([text]))[0]
