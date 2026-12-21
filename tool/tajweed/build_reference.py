"""Builds assets/data/tajweed-reference.json: for every ayah, the phonemes a
correct Hafs recitation should produce, split into the phoneme groups the
Quran Muaalem model is compared on, with each group's word and tajweed rules.

The app compares what the model heard against this on the phone, so it needs
no Python. Run with Python 3.10 or later and quran-transcript installed:

    uv venv -p 3.12 .venv && uv pip install quran-transcript==0.11.0
    .venv/bin/python tool/tajweed/build_reference.py [first_surah last_surah]

Recitation settings: Hafs, murattal speed, 4-count madd for monfasel,
mottasel and aared, stopping at the end of every ayah.
"""

import json
import sys
from pathlib import Path

from quran_transcript import Aya, MoshafAttributes, quran_phonetizer
from quran_transcript.alphabet import phonetic_groups as phg
from quran_transcript.phonetics.error_explainer import get_ref_phonetic_groups_tajweed_rules
from quran_transcript.phonetics.sifa import chunck_phonemes
from quran_transcript.phonetics.tajweed_rulses import (
    GhonnahRule,
    IdghamKamelRule,
    LeenMaddRule,
    MaddRule,
    TashdeedlRule,
)

MOSHAF = MoshafAttributes(
    rewaya="hafs",
    madd_monfasel_len=4,
    madd_mottasel_len=4,
    madd_mottasel_waqf=4,
    madd_aared_len=4,
)

OUT = Path(__file__).resolve().parents[2] / "assets" / "data" / "tajweed-reference.json"


def kind_of(rule) -> str:
    """How the app checks a rule: by length, by exact sound, or not at all."""
    if rule.correctness == "descriptive":
        return "descriptive"
    if rule.correctness == "match":
        return "match"
    if isinstance(rule, LeenMaddRule):
        return "leen"
    if isinstance(rule, MaddRule):
        return "madd"
    if isinstance(rule, GhonnahRule):
        return "ghonna"
    if isinstance(rule, (IdghamKamelRule, TashdeedlRule)):
        return "merge"
    raise ValueError(f"No checker for {type(rule).__name__}")


def main(first: int, last: int) -> None:
    rules: list[dict] = []
    rule_ids: dict[str, int] = {}
    ayahs: dict[str, dict] = {}

    for surah in range(first, last + 1):
        aya = Aya(surah, 1)
        count = aya.get().num_ayat_in_sura
        for number in range(1, count + 1):
            info = Aya(surah, number).get()
            uthmani = info.uthmani
            out = quran_phonetizer(uthmani, MOSHAF, remove_spaces=True, sura_idx=surah)
            groups = chunck_phonemes(out.phonemes)
            assert "".join(groups) == out.phonemes, f"{surah}:{number} does not chunk cleanly"
            group_rules = get_ref_phonetic_groups_tajweed_rules(out.phonemes, groups, out.mappings)
            ph_to_uth = out.mappings.ph_to_uth

            rows = []
            start = 0
            for text, applied in zip(groups, group_rules):
                word = uthmani[: ph_to_uth[start]].count(" ")
                found = []
                for rule, meta in applied:
                    key = rule.rule_type.name
                    if key not in rule_ids:
                        rule_ids[key] = len(rules)
                        rules.append({"type": key, "en": rule.name.en, "ar": rule.name.ar, "kind": kind_of(rule)})
                    found.append([rule_ids[key], meta.golden_len])
                rows.append([len(text), word, found])
                start += len(text)
            ayahs[f"{surah}:{number}"] = {
                "words": len(uthmani.split()),
                "ph": out.phonemes,
                "g": rows,
            }
        print(f"surah {surah}: {count} ayahs", file=sys.stderr)

    OUT.write_text(
        json.dumps(
            {
                "source": "quran-transcript 0.11.0 (MIT); Hafs, murattal, madd 4, stop at each ayah end",
                "alphabet": {"core": phg.core, "residuals": phg.residuals, "harakat": phg.harakat},
                "rules": rules,
                "ayahs": ayahs,
            },
            ensure_ascii=False,
            separators=(",", ":"),
        ),
        encoding="utf-8",
    )
    print(f"wrote {OUT} ({OUT.stat().st_size // 1024} KB, {len(ayahs)} ayahs)", file=sys.stderr)


if __name__ == "__main__":
    args = [int(a) for a in sys.argv[1:]] or [1, 114]
    main(args[0], args[1])
