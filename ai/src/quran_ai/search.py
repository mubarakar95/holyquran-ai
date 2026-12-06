"""Keyword search (BM25) over the translations. Needs no key, index or database."""

import math
import re
from collections import Counter

from .corpus import Corpus

# Malayalam vowel signs are combining marks, which \w does not match.
WORD = re.compile(r"[\wഀ-ൿ]+")
MALAYALAM = re.compile(r"[ഀ-ൿ]")
STOPWORDS = frozenset(
    "a about all an and any are as at be by do does for from give has have he her him his how i in is it its me my "
    "not of on or our say says shall she so tell that the thee their them then there they this thou thy to unto us "
    "was we what when which who whom why will with ye you your quran verse verses ayah ayahs".split()
)


def stem(word: str) -> str:
    """Light English stemming, including Pickthall's -eth and -est."""
    if MALAYALAM.search(word):
        return word
    for suffix in ("ingly", "ing", "eth", "est", "ers", "ed", "er", "es", "s"):
        if word.endswith(suffix) and len(word) - len(suffix) >= 3:
            word = word[: -len(suffix)]
            break
    return word[:-1] if word.endswith("e") and len(word) > 3 else word


def tokenize(text: str) -> list[str]:
    text = text.lower().replace("‌", "").replace("‍", "")
    return [stem(w) for w in WORD.findall(text) if w not in STOPWORDS]


class Bm25:
    def __init__(self, documents: dict[str, str], k1: float = 1.4, b: float = 0.6):
        self.k1, self.b = k1, b
        self.counts = {key: Counter(tokenize(text)) for key, text in documents.items()}
        self.lengths = {key: sum(c.values()) for key, c in self.counts.items()}
        self.average = sum(self.lengths.values()) / max(len(self.lengths), 1) or 1
        self.postings: dict[str, list[str]] = {}
        for key, counts in self.counts.items():
            for term in counts:
                self.postings.setdefault(term, []).append(key)

    def search(self, query: str, limit: int) -> list[str]:
        scores: Counter[str] = Counter()
        total = len(self.counts)
        for term in set(tokenize(query)):
            holders = self.postings.get(term, [])
            if not holders:
                continue
            idf = math.log(1 + (total - len(holders) + 0.5) / (len(holders) + 0.5))
            for key in holders:
                f = self.counts[key][term]
                norm = self.k1 * (1 - self.b + self.b * self.lengths[key] / self.average)
                scores[key] += idf * f * (self.k1 + 1) / (f + norm)
        return [key for key, _ in scores.most_common(limit)]


def fuse(rankings: list[list[str]], limit: int) -> list[str]:
    """Reciprocal rank fusion: rewards results that several searches agree on."""
    scores: Counter[str] = Counter()
    for ranking in rankings:
        for rank, key in enumerate(ranking):
            scores[key] += 1 / (60 + rank)
    return [key for key, _ in scores.most_common(limit)]


class Retriever:
    """Keyword search, joined with vector search when an index is available."""

    def __init__(self, corpus: Corpus, vectors=None):
        self.corpus = corpus
        self.vectors = vectors
        self.indexes = {
            lang: Bm25({k: a.text(lang) for k, a in corpus.ayahs.items()}) for lang in ("en", "ml")
        }

    async def search(self, query: str, api_key: str, limit: int = 8) -> list[str]:
        language = "ml" if MALAYALAM.search(query) else "en"
        rankings = [self.indexes[language].search(query, limit * 3)]
        if self.vectors:
            rankings.append(await self.vectors.search(query, language, api_key, limit * 3))
        return fuse(rankings, limit)
