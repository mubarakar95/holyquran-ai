# Needs PostgreSQL with pgvector (CI provides one). Skipped without it.
import os

import pytest

from quran_ai.search import Retriever
from quran_ai.vectors import DIMENSIONS, VectorStore

URL = os.environ.get("TEST_DATABASE_URL")
pytestmark = pytest.mark.skipif(not URL, reason="set TEST_DATABASE_URL to a pgvector database")


def embedder(_key, _task):
    async def embed(texts):
        # Fruit words give each text its own direction.
        return [[float("appl" in t or "ആപ്പിൾ" in t), float("banana" in t), 0.1] + [0.0] * (DIMENSIONS - 3) for t in texts]

    return embed


async def test_indexes_once_then_searches_by_meaning(corpus):
    store = VectorStore(URL, embedder)
    async with await store.connect() as db:
        await db.execute("truncate ayah_embeddings")
    assert await store.index(corpus, "key", pause=0) == 0
    assert await store.index(corpus, "key", pause=0) == 0  # nothing left to do
    assert (await store.search("banana", "en", "key", 1)) == ["1:2"]
    assert "1:2" in await Retriever(corpus, store).search("banana", "key")


async def test_an_unreachable_database_leaves_keyword_search_working(corpus):
    store = VectorStore("postgresql://nobody@127.0.0.1:1/none", embedder)
    assert await Retriever(corpus, store).search("banana", "key") == ["1:2"]
