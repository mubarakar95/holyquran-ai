"""Score the evaluation questions.

  python -m quran_ai.evaluate --search-only   keyword search alone, no key
  python -m quran_ai.evaluate                 the whole agent, needs GEMINI_API_KEY
"""

import argparse
import asyncio
import json
import sys

from . import agent, vectors
from .config import ROOT, Settings
from .corpus import Corpus
from .llm import gemini
from .search import MALAYALAM, Retriever

QUESTIONS = ROOT / "evals" / "questions.json"
# Below these the run fails.
SEARCH_TARGET, HIT_TARGET, REFUSAL_TARGET = 0.85, 0.8, 0.9


async def search_only(retriever: Retriever, rows: list[dict]) -> bool:
    cases = [r for r in rows if r.get("search")]
    hits = 0
    for row in cases:
        found = await retriever.search(row["search"], api_key="")
        ok = bool(set(found) & set(row["refs"]))
        hits += ok
        if not ok:
            print(f"miss: {row['search']!r} -> {found}")
    print(f"Search hit rate (top 8): {hits}/{len(cases)}")
    return hits / len(cases) >= SEARCH_TARGET


async def full(settings: Settings, retriever: Retriever, rows: list[dict], pause: float) -> bool:
    model = gemini(settings, settings.gemini_api_key)
    answerable = [r for r in rows if r["expect"] == "answer"]
    refusable = [r for r in rows if r["expect"] != "answer"]
    hits = refusals = errors = cited = expected_cited = 0
    for row in rows:
        language = "ml" if MALAYALAM.search(row["question"]) else "en"
        result = None
        for attempt in (1, 2):
            try:
                async for kind, data in agent.run(model, retriever, settings.gemini_api_key, row["question"], language):
                    if kind == "answer":
                        result = data
                break
            except Exception as error:  # noqa: BLE001
                if attempt == 2:
                    print(f"ERROR  {row['question']}: {str(error)[:160]}")
                else:
                    await asyncio.sleep(65)  # free-tier limits are per minute
        if result is None:
            errors += 1
            continue
        refs = [a["key"] for a in result["ayahs"]]
        if row["expect"] == "answer":
            ok = result["kind"] == "answer" and bool(set(refs) & set(row["refs"]))
            hits += ok
            cited += len(refs)
            expected_cited += len(set(refs) & set(row["refs"]))
        else:
            allowed = row["expect"] if isinstance(row["expect"], list) else [row["expect"]]
            ok = result["kind"] in allowed
            refusals += ok
        print(f"{'pass ' if ok else 'FAIL '}  {result['kind']:9} {' '.join(refs)[:50]:50} {row['question'][:70]}")
        await asyncio.sleep(pause)

    print(f"\nAnswers citing an expected ayah: {hits}/{len(answerable)}")
    print(f"Cited ayahs that were in the expected list: {expected_cited}/{cited} (others may also be relevant)")
    print(f"Correct refusals: {refusals}/{len(refusable)}")
    print(f"Questions not completed (quota or service errors): {errors}")
    return (
        not errors
        and hits >= HIT_TARGET * len(answerable)
        and refusals >= REFUSAL_TARGET * len(refusable)
    )


async def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--search-only", action="store_true")
    parser.add_argument("--match", default="", help="only questions containing this text")
    parser.add_argument("--pause", type=float, default=4.0, help="seconds between questions (free tier)")
    args = parser.parse_args()
    settings = Settings()
    rows = json.loads(QUESTIONS.read_text(encoding="utf-8"))
    rows = [r for r in rows if args.match.lower() in r["question"].lower()]
    store = None if args.search_only else vectors.from_settings(settings)
    retriever = Retriever(Corpus.load(settings.arabic_file, settings.data_dir), store)
    if args.search_only:
        ok = await search_only(retriever, rows)
    elif not settings.gemini_api_key:
        raise SystemExit("Set GEMINI_API_KEY (in ai/.env or the environment)")
    else:
        ok = await full(settings, retriever, rows, args.pause)
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    asyncio.run(main())
