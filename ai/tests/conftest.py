# Placeholder texts only: the tests never carry invented "Quran" wording.
import pytest
from langchain_core.messages import AIMessage

from quran_ai.corpus import Ayah, Corpus, Surah
from quran_ai.search import Retriever

TEXTS = {
    "1:1": ("alpha apple orchard", "ആപ്പിൾ തോട്ടം"),
    "1:2": ("beta banana grove", "വാഴത്തോട്ടം"),
    "1:3": ("gamma cherries and apples", "ചെറി പഴങ്ങൾ"),
}


@pytest.fixture
def corpus() -> Corpus:
    ayahs = {k: Ayah(k, 1, int(k.split(":")[1]), f"ar-{k}", en, ml) for k, (en, ml) in TEXTS.items()}
    return Corpus({1: Surah(1, "name", "Sample", "meccan", 3)}, ayahs)


@pytest.fixture
def retriever(corpus) -> Retriever:
    return Retriever(corpus)


class FakeModel:
    """Replies with the given tool calls, one turn at a time."""

    def __init__(self, *turns):
        self.turns = list(turns)
        self.seen_messages = []

    async def ainvoke(self, messages):
        self.seen_messages = messages
        name, args = self.turns.pop(0) if self.turns else ("search_ayahs", {"query": "apple"})
        return AIMessage(content="", tool_calls=[{"name": name, "args": args, "id": f"call-{len(messages)}"}])


def search(query="apple"):
    return ("search_ayahs", {"query": query})


def submit(*points):
    return ("submit_answer", {"points": [{"text": t, "refs": r} for t, r in points]})
