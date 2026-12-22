import asyncio
import sys
import time

from rag_service import retrieve_documents

sys.stdout.reconfigure(encoding="utf-8")


async def main():
    question = " ".join(sys.argv[1:]) or input("Votre question : ")
    start = time.perf_counter()
    documents = await retrieve_documents(question)

    for doc in documents:
        print("\nPage :", doc["page_number"])
        print("Similarité :", round(doc["similarity"], 3))
        print(doc["content"])

    if not documents:
        print("Aucun passage pertinent.")

    print(
        "\nTemps de recherche :",
        round(time.perf_counter() - start, 2),
        "secondes",
    )


asyncio.run(main())
