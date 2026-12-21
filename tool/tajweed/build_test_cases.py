"""Writes test/fixtures/tajweed_cases.json: Juz Amma ayahs with made-up
recitation slips (madd too short or long, missing qalqala or ghunna, wrong
vowel, dropped or extra letters), and what quran-transcript's explain_error
says about each. The app's Dart port must say the same.

The error patterns (ERR_PATERNS) are switched off: the app ports the general
comparison only.
"""

import json
import random
import re
from pathlib import Path

from quran_transcript import Aya, MoshafAttributes, quran_phonetizer
from quran_transcript.phonetics import error_explainer
from quran_transcript.phonetics.sifa import chunck_phonemes

error_explainer.ERR_PATERNS = []

MOSHAF = MoshafAttributes(rewaya="hafs", madd_monfasel_len=4, madd_mottasel_len=4, madd_mottasel_waqf=4, madd_aared_len=4)
OUT = Path(__file__).resolve().parents[2] / "test" / "fixtures" / "tajweed_cases.json"
LETTERS = "بتثجحخدذرزسشصضطظعغفقكلمنهوي"
HARAKAT = "َُِ"


def slips(ph: str, rnd: random.Random) -> list[str]:
    out = []
    runs = [m for m in re.finditer(r"(ا|ۥ|ۦ|ں|۾)\1+", ph)]
    if runs:
        m = rnd.choice(runs)
        out.append(ph[: m.start()] + m.group(1) * 2 + ph[m.end():])  # too short
        out.append(ph[: m.start()] + m.group(1) * (len(m.group()) + 2) + ph[m.end():])  # too long
    if "ڇ" in ph:
        out.append(ph.replace("ڇ", "", 1))  # no qalqala
    if "ں" in ph:
        out.append(re.sub("ں+", "ن", ph, count=1))  # ikhfa said clearly
    idx = [i for i, c in enumerate(ph) if c in HARAKAT]
    if idx:
        i = rnd.choice(idx)
        out.append(ph[:i] + rnd.choice([h for h in HARAKAT if h != ph[i]]) + ph[i + 1:])  # wrong vowel
    groups = chunck_phonemes(ph)
    if len(groups) > 2:
        i = rnd.randrange(len(groups))
        out.append("".join(groups[:i] + groups[i + 1:]))  # dropped sound
        j = rnd.randrange(len(groups))
        out.append("".join(groups[:j] + [rnd.choice(LETTERS) + rnd.choice(HARAKAT)] + groups[j:]))  # extra sound
        k = rnd.randrange(len(groups))
        g = groups[k]
        out.append("".join(groups[:k] + [rnd.choice(LETTERS) + g[1:]] + groups[k + 1:]))  # wrong letter
    return out


def main() -> None:
    rnd = random.Random(7)
    cases = []
    for surah in range(78, 115):
        count = Aya(surah, 1).get().num_ayat_in_sura
        for number in rnd.sample(range(1, count + 1), min(3, count)):
            uth = Aya(surah, number).get().uthmani
            ref = quran_phonetizer(uth, MOSHAF, remove_spaces=True, sura_idx=surah)
            for pred in slips(ref.phonemes, rnd):
                errors = error_explainer.explain_error(uth, ref.phonemes, pred, ref.mappings)
                cases.append({
                    "ayah": f"{surah}:{number}",
                    "heard": pred,
                    "errors": [
                        {
                            "type": e.error_type,
                            "op": e.speech_error_type,
                            "ph": list(e.ph_pos),
                            "expected": e.expected_ph,
                            "heard": e.preditected_ph,
                            "expectedLen": e.expected_len,
                            "heardLen": e.predicted_len,
                            "rules": [r.rule_type.name for r in e.ref_tajweed_rules],
                        }
                        for e in errors
                    ],
                })
    OUT.write_text(json.dumps(cases, ensure_ascii=False, indent=0), encoding="utf-8")
    print(f"{len(cases)} cases -> {OUT}")


if __name__ == "__main__":
    main()
