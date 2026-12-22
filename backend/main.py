import json
import re
from pathlib import Path
from typing import Literal

import httpx
from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse, StreamingResponse
from postgrest.exceptions import APIError
from pydantic import BaseModel, Field

from brochure_lists import (
    STANDALONE_TOPIC, complete_list, contact_answer, correct_spelling
)
from ollama_service import generate_answer, rewrite_question, stream_answer
from rag_service import build_context, retrieve_documents

NO_DOCUMENT = "Aucun passage pertinent trouvé."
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


async def prepare(request):
    """Retourne la question, les passages et ce qui est transmis au LLM.

    documents vaut None en mode généraliste, [] si la recherche est vide.
    """
    messages = [m.model_dump() for m in request.messages]
    question = messages[-1]["content"].strip()

    if messages[-1]["role"] != "user" or not question:
        raise HTTPException(400, "Question utilisateur attendue")

    if question.lower() == "@emsi":
        raise HTTPException(400, "Question documentaire manquante")

    if not question.lower().startswith("@emsi "):
        return question, None, messages, None

    question = correct_spelling(question[6:].strip())
    topic = re.fullmatch(r"et (.+?)[ ?]*", question, re.I)
    if topic and STANDALONE_TOPIC.search(topic[1]):
        question = f"Que dit la brochure sur {topic[1]} ?"
    else:
        question = await rewrite_question(
            documentary_history(messages[:-1]), question
        )

    documents = await retrieve_documents(question)
    return (
        question,
        documents,
        [{"role": "user", "content": question}],
        build_context(documents),
    )


def direct_answer(question, documents):
    """Réponse qui ne demande pas de LLM, sinon None."""
    if documents is None:
        return None
    if not documents:
        return NO_DOCUMENT

    contacts = contact_answer(question, documents)
    return contacts and add_pages(contacts, documents)


def finalize(question, answer, documents):
    """Complète les listes et ajoute les pages consultées."""
    if documents is None:
        return answer
    return add_pages(complete_list(question, answer, documents), documents)


def add_pages(answer, documents):
    pages = sorted({d["page_number"] for d in documents})
    return (
        answer
        + "\n\nPages consultées (Brochure-EMSI.pdf) : "
        + ", ".join(map(str, pages))
    )


def to_http_error(error):
    if isinstance(error, HTTPException):
        return error
    if isinstance(error, httpx.TimeoutException):
        return HTTPException(504, "Temps de traitement dépassé")
    if isinstance(error, httpx.ConnectError):
        return HTTPException(503, "Service indisponible")
    if isinstance(error, httpx.HTTPError):
        return HTTPException(502, "Erreur de communication")
    if isinstance(error, APIError):
        # Clé invalide, table ou fonction absente dans Supabase.
        print("Erreur Supabase :", error.code, error.message)
        return HTTPException(503, "Base documentaire non configurée")

    print("Erreur backend :", type(error).__name__)
    return HTTPException(500, "Erreur interne")


@app.post("/chat")
async def chat(request: ChatRequest):
    try:
        question, documents, messages, context = await prepare(request)
        direct = direct_answer(question, documents)
        if direct:
            return {"answer": direct}

        answer = await generate_answer(messages, context)
        return {"answer": finalize(question, answer, documents)}
    except Exception as error:
        raise to_http_error(error)


@app.post("/chat/stream")
async def chat_stream(request: ChatRequest):
    """TP7, partie X : une ligne JSON par événement (NDJSON).

    {"content": fragment}, puis {"answer": réponse complète}
    ou {"error": message}.
    """
    try:
        question, documents, messages, context = await prepare(request)
        direct = direct_answer(question, documents)
    except Exception as error:
        raise to_http_error(error)

    async def events():
        if direct:
            yield event(answer=direct)
            return

        answer = ""
        try:
            async for content in stream_answer(messages, context):
                answer += content
                yield event(content=content)
            yield event(answer=finalize(question, answer, documents))
        except Exception as error:
            # Le code HTTP 200 est déjà envoyé : l'erreur passe dans le flux.
            yield event(error=to_http_error(error).detail)

    return StreamingResponse(events(), media_type="application/x-ndjson")


def event(**data):
    return json.dumps(data, ensure_ascii=False) + "\n"
