"""Download the two translations into ai/data/ (not committed to Git).

Source: api.alquran.cloud. en.pickthall is M. M. Pickthall's English meaning;
ml.karakunnu is the Malayalam translation by Karakunnu and Elayavoor, the same
edition the app shows. Standard library only.
"""

import json
import urllib.request
from pathlib import Path

DATA = Path(__file__).resolve().parent.parent / "data"
EDITIONS = ("en.pickthall", "ml.karakunnu")
AYAHS = 6236


def fetch(edition: str) -> None:
    request = urllib.request.Request(
        f"https://api.alquran.cloud/v1/quran/{edition}", headers={"User-Agent": "quran-ai-setup"}
    )
    with urllib.request.urlopen(request, timeout=120) as response:
        surahs = json.load(response)["data"]["surahs"]
    texts = {f"{s['number']}:{a['numberInSurah']}": a["text"].strip() for s in surahs for a in s["ayahs"]}
    if len(texts) != AYAHS or not all(texts.values()):
        raise SystemExit(f"{edition}: expected {AYAHS} non-empty ayahs, got {len(texts)}")
    (DATA / f"{edition}.json").write_text(json.dumps(texts, ensure_ascii=False), encoding="utf-8")
    print(f"{edition}: {len(texts)} ayahs")


if __name__ == "__main__":
    DATA.mkdir(exist_ok=True)
    for name in EDITIONS:
        fetch(name)
