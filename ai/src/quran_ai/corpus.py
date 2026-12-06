"""The Quran text and translations, loaded once and only ever quoted verbatim."""

import json
import re
from dataclasses import dataclass
from pathlib import Path

LANGUAGES = ("en", "ml")
FILES = {"en": "en.pickthall.json", "ml": "ml.karakunnu.json"}
INVISIBLE = re.compile("[‎‏﻿]")
MAX_RANGE = 20


@dataclass(frozen=True)
class Surah:
    number: int
    name: str
    transliteration: str
    type: str
    ayah_count: int


@dataclass(frozen=True)
class Ayah:
    key: str
    surah: int
    number: int
    arabic: str
    en: str
    ml: str

    def text(self, language: str) -> str:
        return self.ml if language == "ml" else self.en


class Corpus:
    def __init__(self, surahs: dict[int, Surah], ayahs: dict[str, Ayah]):
        self.surahs = surahs
        self.ayahs = ayahs

    @classmethod
    def load(cls, arabic_file: Path, data_dir: Path) -> "Corpus":
        missing = [f for f in FILES.values() if not (data_dir / f).exists()]
        if missing:
            raise FileNotFoundError(
                f"Missing {', '.join(missing)}. Run: python scripts/fetch_translations.py"
            )
        translations = {
            lang: json.loads((data_dir / name).read_text(encoding="utf-8")) for lang, name in FILES.items()
        }
        surahs, ayahs = {}, {}
        for s in json.loads(arabic_file.read_text(encoding="utf-8")):
            surahs[s["id"]] = Surah(s["id"], s["name"], s["transliteration"], s["type"], len(s["verses"]))
            for v in s["verses"]:
                key = f"{s['id']}:{v['id']}"
                en, ml = (INVISIBLE.sub("", translations[lang][key]).strip() for lang in LANGUAGES)
                ayahs[key] = Ayah(key, s["id"], v["id"], v["text"], en, ml)
        return cls(surahs, ayahs)

    def resolve(self, reference: str) -> list[Ayah]:
        """'2:255' or '112:1-4' to ayahs. Anything that doesn't exist is ignored."""
        match = re.fullmatch(r"\s*(\d{1,3})\s*:\s*(\d{1,3})(?:\s*-\s*(\d{1,3}))?\s*", reference)
        if not match:
            return []
        surah, first = int(match[1]), int(match[2])
        last = min(int(match[3] or first), first + MAX_RANGE - 1)
        return [a for n in range(first, last + 1) if (a := self.ayahs.get(f"{surah}:{n}"))]
