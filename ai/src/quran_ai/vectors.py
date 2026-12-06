"""Optional meaning-based search with Gemini embeddings in PostgreSQL (pgvector).

Build the index with:  python -m quran_ai.vectors
It can be stopped and run again: finished ayahs are skipped. The free Gemini
tier allows 100 texts a minute with a daily cap, so a full index takes several
days there and a few minutes on a paid key.
"""

import asyncio
import logging
from collections.abc import Callable

import psycopg
from pgvector import Vector
from pgvector.psycopg import register_vector_async

from .config import Settings
from .corpus import LANGUAGES, Corpus

DIMENSIONS = 768
BATCH = 100
log = logging.getLogger(__name__)

SCHEMA = f"""
create extension if not exists vector;
create table if not exists ayah_embeddings (
  key       text not null,
  lang      text not null,
  embedding vector({DIMENSIONS}) not null,
  primary key (key, lang)
);
"""


def gemini_embedder(model: str, api_key: str, task: str):
    from langchain_google_genai import GoogleGenerativeAIEmbeddings

    client = GoogleGenerativeAIEmbeddings(model=f"models/{model}", google_api_key=api_key)

    async def embed(texts: list[str]) -> list[list[float]]:
        return await client.aembed_documents(texts, task_type=task, output_dimensionality=DIMENSIONS)

    return embed


class VectorStore:
    def __init__(self, database_url: str, make_embedder: Callable[[str, str], Callable]):
        self.database_url = database_url
        self.make_embedder = make_embedder  # (api_key, task) -> async embed(texts)

    async def connect(self) -> psycopg.AsyncConnection:
        connection = await psycopg.AsyncConnection.connect(self.database_url, autocommit=True)
        await connection.execute(SCHEMA)
        await register_vector_async(connection)
        return connection

    async def search(self, query: str, language: str, api_key: str, limit: int) -> list[str]:
        """Empty when the index is unavailable, so keyword search still answers."""
        try:
            [vector] = await self.make_embedder(api_key, "RETRIEVAL_QUERY")([query])
            async with await self.connect() as db:
                rows = await db.execute(
                    "select key from ayah_embeddings where lang = %s order by embedding <=> %s limit %s",
                    (language, Vector(vector), limit),
                )
                return [row[0] for row in await rows.fetchall()]
        except Exception as error:  # noqa: BLE001 - never fail a question over this
            log.warning("Vector search unavailable: %s", type(error).__name__)
            return []

    async def index(self, corpus: Corpus, api_key: str, pause: float = 61.0) -> int:
        """Embed what is missing. Returns how many ayah texts are still left."""
        embed = self.make_embedder(api_key, "RETRIEVAL_DOCUMENT")
        async with await self.connect() as db:
            rows = await db.execute("select key, lang from ayah_embeddings")
            done = set(await rows.fetchall())
            todo = [(k, lang) for lang in LANGUAGES for k in corpus.ayahs if (k, lang) not in done]
            for start in range(0, len(todo), BATCH):
                batch = todo[start : start + BATCH]
                try:
                    vectors = await embed([corpus.ayahs[k].text(lang) for k, lang in batch])
                except Exception as error:  # noqa: BLE001 - usually the daily quota
                    log.warning("Stopped: %s. Run again later to continue.", str(error)[:200])
                    return len(todo) - start
                async with db.cursor() as cursor:
                    await cursor.executemany(
                        "insert into ayah_embeddings (key, lang, embedding) values (%s, %s, %s) "
                        "on conflict do nothing",
                        [(k, lang, Vector(v)) for (k, lang), v in zip(batch, vectors, strict=True)],
                    )
                log.info("Indexed %d of %d", start + len(batch), len(todo))
                if start + BATCH < len(todo):
                    await asyncio.sleep(pause)
        return 0


def from_settings(settings: Settings) -> VectorStore | None:
    if not settings.database_url:
        return None
    return VectorStore(
        settings.database_url, lambda key, task: gemini_embedder(settings.embedding_model, key, task)
    )


async def main() -> None:
    logging.basicConfig(level=logging.INFO, format="%(message)s")
    settings = Settings()
    store = from_settings(settings)
    if not store or not settings.gemini_api_key:
        raise SystemExit("Set DATABASE_URL and GEMINI_API_KEY in ai/.env")
    left = await store.index(Corpus.load(settings.arabic_file, settings.data_dir), settings.gemini_api_key)
    print("Index complete" if left == 0 else f"{left} ayah texts left; run again later")


if __name__ == "__main__":
    asyncio.run(main())
