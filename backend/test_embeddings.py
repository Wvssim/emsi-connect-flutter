import asyncio

from embedding_service import generate_embedding

TEXTS = [
    "Intelligence artificielle",
    "EMSI",
    "Quelles sont les spécialisations de la filière IIR à l'EMSI ?",
    "L'EMSI forme des ingénieurs dans plusieurs filières. " * 20,
]


async def main():
    for text in TEXTS:
        vector = await generate_embedding(text)
        print("Texte :", text[:80], f"({len(text)} caractères)")
        print("Dimension :", len(vector))
        print("Vecteur :", vector[:10])


asyncio.run(main())
