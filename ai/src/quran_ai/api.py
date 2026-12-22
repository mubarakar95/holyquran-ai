"""HTTP API. The caller's Gemini key is used for that request and never stored or logged."""

import json
import logging
import time
from collections import defaultdict, deque
from collections.abc import AsyncIterator, Callable

from fastapi import FastAPI, Header, HTTPException, Request
from fastapi.responses import StreamingResponse
from pydantic import BaseModel, Field

from . import agent, vectors
from .config import Settings
from .corpus import Corpus
from .llm import gemini
from .search import MALAYALAM, Retriever

log = logging.getLogger("quran_ai")


class Ask(BaseModel):
    question: str = Field(min_length=3, max_length=500)
    # A language code; answers fall back to English where it is not supported.
    language: str = Field(default="auto", max_length=8, pattern="^[a-z]+$")


def failure(error: Exception) -> tuple[int, str]:
    """A safe message: provider errors are never echoed to the caller."""
    text = str(error)
    log.warning("Model call failed: %s", type(error).__name__)
    if "API_KEY_INVALID" in text or "API key not valid" in text or "PERMISSION_DENIED" in text:
        return 401, "Gemini rejected this API key."
    if "RESOURCE_EXHAUSTED" in text or "429" in text:
        return 429, "This Gemini key has used up its quota for now. Try again later."
    return 502, "The AI service could not answer. Try again shortly."


def create_app(
    settings: Settings | None = None,
    retriever: Retriever | None = None,
    model_for: Callable[[str], object] | None = None,
) -> FastAPI:
    settings = settings or Settings()
    retriever = retriever or Retriever(
        Corpus.load(settings.arabic_file, settings.data_dir), vectors.from_settings(settings)
    )
    model_for = model_for or (lambda key: gemini(settings, key))
    recent: dict[str, deque[float]] = defaultdict(deque)
    app = FastAPI(title="HolyQuran AI service")

    def prepare(body: Ask, request: Request, header_key: str | None) -> tuple[str, str]:
        client = request.client.host if request.client else "unknown"
        calls, now = recent[client], time.monotonic()
        while calls and now - calls[0] > 60:
            calls.popleft()
        if len(calls) >= settings.requests_per_minute:
            raise HTTPException(429, "Too many questions. Wait a minute.")
        calls.append(now)
        key = (header_key or "").strip() or (settings.gemini_api_key if settings.use_server_key else "")
        if not key:
            raise HTTPException(401, "Add your Gemini API key.")
        language = body.language
        if MALAYALAM.search(body.question):
            language = "ml"
        elif language == "auto":
            language = "en"
        return key, language

    def events(body: Ask, key: str, language: str) -> AsyncIterator[tuple[str, dict]]:
        return agent.run(model_for(key), retriever, key, body.question.strip(), language)

    @app.get("/health")
    def health():
        return {"status": "ok", "ayahs": len(retriever.corpus.ayahs), "vector_search": bool(retriever.vectors)}

    @app.post("/ask")
    async def ask(body: Ask, request: Request, x_gemini_key: str | None = Header(default=None)):
        key, language = prepare(body, request, x_gemini_key)
        try:
            async for kind, data in events(body, key, language):
                if kind == "answer":
                    return data
        except Exception as error:  # noqa: BLE001
            raise HTTPException(*failure(error)) from None

    @app.post("/ask/stream")
    async def ask_stream(body: Ask, request: Request, x_gemini_key: str | None = Header(default=None)):
        key, language = prepare(body, request, x_gemini_key)

        async def lines():
            try:
                async for kind, data in events(body, key, language):
                    yield f"event: {kind}\ndata: {json.dumps(data, ensure_ascii=False)}\n\n"
            except Exception as error:  # noqa: BLE001
                status, message = failure(error)
                yield f"event: error\ndata: {json.dumps({'status': status, 'detail': message})}\n\n"

        return StreamingResponse(lines(), media_type="text/event-stream")

    return app
