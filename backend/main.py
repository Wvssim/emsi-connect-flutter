import re
from pathlib import Path
from typing import Literal

import httpx
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse
from postgrest.exceptions import APIError
from pydantic import BaseModel, Field

from brochure_lists import (
    STANDALONE_TOPIC, complete_list, correct_spelling
)
from ollama_service import generate_answer, rewrite_question
from rag_service import build_context, retrieve_documents

BROCHURE = Path(__file__).parent / "documents" / "Brochure-EMSI.pdf"

app = FastAPI(title="EMSI Connect AI API")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["http://localhost:3000", "http://127.0.0.1:3000"],
    allow_methods=["GET", "POST"],
    allow_headers=["Content-Type"],
)


class ChatMessage(BaseModel):
    role: Literal["user", "assistant"]
    content: str = Field(min_length=1, max_length=8000)


class ChatRequest(BaseModel):
    messages: list[ChatMessage] = Field(min_length=1, max_length=30)


@app.get("/health")
def health():
    return {"status": "ok"}


@app.get("/documents/Brochure-EMSI.pdf")
def brochure():
    """Bonus : le navigateur ouvre la page voulue avec #page=N."""
    return FileResponse(
        BROCHURE,
        media_type="application/pdf",
        content_disposition_type="inline",
        filename=BROCHURE.name,
    )


def documentary_history(messages):
    """Garde les échanges @emsi, sans préfixe ni liste de pages."""
    history = []
    keep = False
    for message in messages:
        content = message["content"].strip()
        if message["role"] == "user":
            keep = content.lower().startswith("@emsi ")
            content = content[6:].strip()
        else:
            content = content.split("\n\nPages consultées")[0]
        if keep and content:
            history.append({
                "role": message["role"],
                "content": correct_spelling(content),
            })
    return history


async def answer_from_brochure(question):
    documents = await retrieve_documents(question)
    if not documents:
        return "", []

    answer = await generate_answer(
        [{"role": "user", "content": question}],
        context=build_context(documents),
    )
    return complete_list(question, answer, documents), documents


@app.post("/chat")
async def chat(request: ChatRequest):
    try:
        messages = [m.model_dump() for m in request.messages]
        question = messages[-1]["content"].strip()

        if messages[-1]["role"] != "user" or not question:
            raise HTTPException(400, "Question utilisateur attendue")

        if question.lower() == "@emsi":
            raise HTTPException(400, "Question documentaire manquante")

        if question.lower().startswith("@emsi "):
            question = correct_spelling(question[6:].strip())
            topic = re.fullmatch(r"et (.+?)[ ?]*", question, re.I)
            if topic and STANDALONE_TOPIC.search(topic[1]):
                question = f"Qu'est-ce que {topic[1]} ?"
            else:
                question = await rewrite_question(
                    documentary_history(messages[:-1]), question
                )
            answer, documents = await answer_from_brochure(question)
            if not documents:
                return {"answer": "Aucun passage pertinent trouvé."}

            pages = sorted({d["page_number"] for d in documents})
            answer += (
                "\n\nPages consultées (Brochure-EMSI.pdf) : "
                + ", ".join(map(str, pages))
            )
        else:
            answer = await generate_answer(messages)

        return {"answer": answer}

    except HTTPException:
        raise
    except httpx.TimeoutException:
        raise HTTPException(504, "Temps de traitement dépassé")
    except httpx.ConnectError:
        raise HTTPException(503, "Service indisponible")
    except httpx.HTTPError:
        raise HTTPException(502, "Erreur de communication")
    except APIError as error:
        # Clé invalide, table ou fonction absente dans Supabase.
        print("Erreur Supabase :", error.code, error.message)
        raise HTTPException(503, "Base documentaire non configurée")
    except Exception as error:
        print("Erreur backend :", type(error).__name__)
        raise HTTPException(500, "Erreur interne")
