"""Rules enforced in code, whatever the model says."""

import re

# Arabic letters: the model must never write them, so it can never misquote.
# Quran text reaches the reader only from the verified corpus.
ARABIC = re.compile("[؀-ۿݐ-ݿࢠ-ࣿﭐ-﷿ﹰ-ﻼ]")
MAX_POINTS = 5

# A backstop for obvious personal ruling requests; the model catches the rest.
RULING = re.compile(
    r"\bfatwa\b|\bis (it|this|that) (halal|haram|permissible|permitted|allowed)\b|\bam i (allowed|permitted)\b"
    r"|\bcan i (pray|fast|marry|divorce|combine|shorten|take|eat|drink|buy|sell|invest)\b"
    r"|\bmy (divorce|talaq|inheritance)\b"
    r"|ഫത്|ഹലാലാണോ|ഹറാമാണോ|അനുവദനീയമാണോ",
    re.IGNORECASE,
)

MESSAGES = {
    "en": {
        "ruling": "This asks for a religious ruling. This tool does not give rulings. Please ask a qualified scholar you trust.",
        "off_topic": "I can only help you find what the Quran translations say.",
        "not_found": "I could not find ayahs that answer this. Try asking with different words.",
        "notice": "An AI summary of translations. It can be wrong and it is not tafsir. Check the ayahs and ask a scholar.",
    },
    "ml": {
        "ruling": "ഇത് ഒരു മതവിധി തേടുന്ന ചോദ്യമാണ്. ഈ സംവിധാനം മതവിധി നൽകുന്നില്ല. വിശ്വസ്തനായ ഒരു പണ്ഡിതനോട് ചോദിക്കുക.",
        "off_topic": "ഖുർആൻ പരിഭാഷയിൽ എന്താണുള്ളതെന്ന് കണ്ടെത്താൻ മാത്രമേ എനിക്ക് സഹായിക്കാനാകൂ.",
        "not_found": "ഇതിന് ഉത്തരം നൽകുന്ന ആയത്തുകൾ കണ്ടെത്താനായില്ല. മറ്റു വാക്കുകളിൽ ചോദിച്ചുനോക്കൂ.",
        "notice": "ഇത് പരിഭാഷകളുടെ AI സംഗ്രഹമാണ്. തെറ്റുകൾ വരാം; ഇത് തഫ്സീർ അല്ല. ആയത്തുകൾ പരിശോധിക്കുകയും പണ്ഡിതനോട് ചോദിക്കുകയും ചെയ്യുക.",
    },
}


# Languages a summary can be written in. Urdu, Persian and Pashto are left out:
# they use Arabic letters, which `verify` rejects so that scripture is never
# misquoted. Their readers get English, with the ayahs in their own language.
ANSWER_LANGUAGES = {
    "en": "English", "ml": "Malayalam", "sq": "Albanian", "bn": "Bengali", "bs": "Bosnian", "zh": "Chinese",
    "nl": "Dutch", "fr": "French", "de": "German", "ha": "Hausa in Latin script", "hi": "Hindi",
    "id": "Indonesian", "it": "Italian", "ms": "Malay in Latin script", "pt": "Portuguese", "ru": "Russian",
    "so": "Somali", "es": "Spanish", "sw": "Swahili", "ta": "Tamil", "tr": "Turkish", "uz": "Uzbek in Latin script",
}


def messages(language: str) -> dict[str, str]:
    """The fixed texts, in English where they have not been translated."""
    return MESSAGES.get(language, MESSAGES["en"])


def is_ruling_request(question: str) -> bool:
    return bool(RULING.search(question))


def verify(points: list[dict], seen: set[str]) -> list[dict]:
    """Keep only points that cite ayahs actually retrieved and quote no Arabic."""
    checked = []
    for point in points if isinstance(points, list) else []:
        if not isinstance(point, dict):
            continue
        text = str(point.get("text", "")).strip()
        raw = point.get("refs") or ""
        parts = raw.split(",") if isinstance(raw, str) else raw
        refs = list(dict.fromkeys(r for p in parts if (r := str(p).strip(" []"))))
        # One unknown reference means the point can't be trusted at all.
        if text and refs and all(r in seen for r in refs) and not ARABIC.search(text):
            checked.append({"text": text, "refs": refs})
    return checked[:MAX_POINTS]
