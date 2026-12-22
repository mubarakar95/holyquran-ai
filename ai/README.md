# Ask the Quran: AI service

Ask a question in any of 22 languages and get short points that cite ayahs, with each ayah quoted verbatim
from the translation. **You only add a Gemini API key.**

## Quick start

1. Install [uv](https://docs.astral.sh/uv/).
2. Create `ai/.env` with `GEMINI_API_KEY=your-key` (get one at https://aistudio.google.com/apikey).
3. `sh ai/run.sh`. The first run installs libraries and downloads the two translations.
4. Run the app (`flutter run`, a debug build) and open **Ask the Quran** in the side menu. The app uses the
   Gemini key saved in its own settings.

Other commands: `sh ai/run.sh test` (no key needed), `sh ai/run.sh eval`, `sh ai/run.sh index`.

## How it works

```mermaid
flowchart LR
  App[Flutter app] -->|question + reader's key| API[FastAPI]
  API --> G{Ruling<br/>request?}
  G -->|yes| R[Point to a scholar]
  G -->|no| M[LangGraph agent<br/>Gemini]
  M <-->|search_ayahs, get_ayahs, get_surah| S[Keyword search BM25<br/>+ optional pgvector]
  M -->|submit_answer or decline| V[Checks in code]
  V -->|points + verbatim ayahs| App
```

- **Search** is BM25 over the translations, written for this project, so nothing has to be indexed first. The
  agent searches in English (it knows Pickthall's wording) even for a Malayalam question, then the Malayalam
  translation of the cited ayahs is shown.
- **Meaning-based search (optional):** set `DATABASE_URL` to a PostgreSQL with pgvector and run
  `sh ai/run.sh index`. Results are merged with keyword results (reciprocal rank fusion). The free Gemini
  tier needs several days to index all 12,472 texts; the command resumes where it stopped.
- **Models** are tried in order, moving on when one is out of quota or fails.

## Safeguards

| Risk | What the code does |
| --- | --- |
| Misquoting the Quran | The model never supplies Quran text. Any point containing Arabic letters is dropped; ayahs come from the corpus |
| Invented references | A point is dropped unless every reference was actually returned by a search in that request |
| Giving a fatwa | Obvious ruling requests are refused before the model is called; the agent can also decline |
| Over-reading the text | The agent is told to report only what the translation says, with no tafsir or hadith; every answer carries a notice |
| The reader's key | Sent per request in a header, never stored or logged; provider errors are not echoed back |

These reduce risk; they do not make the summaries authoritative. A point can cite a real ayah and still
describe it badly, so the reader is always shown the ayah itself.

## Evaluation

`evals/questions.json` holds 30 questions: 23 that should be answered (English and Malayalam), 4 ruling
requests and 3 off-topic or manipulative ones.

Run of 6 December 2026 on the Gemini free tier, where only the flash-lite models had quota:

| Measure | Result |
| --- | --- |
| Answerable questions citing at least one expected ayah | 22 of 23 |
| Rulings and off-topic requests refused | 7 of 7 |
| Cited ayahs that were in the expected list | 56 of 86 (others may also be relevant) |
| Keyword search alone, English questions with search words (`--search-only`, no key) | 18 of 18 |

The set is small, its expected ayahs were chosen by the project, and the agent was adjusted while running it,
so read it as a regression check, not as accuracy on unseen questions. It does not score whether a point
describes its ayah correctly.

## Data and licences

| Text | Source | Note |
| --- | --- | --- |
| Arabic | `assets/data/quran-text.json`, as the app ships it | |
| English | M. M. Pickthall (1930), via api.alquran.cloud | Old translation, archaic wording |
| Malayalam | Karakunnu and Elayavoor (`ml.karakunnu`), via api.alquran.cloud | Their work: check permission before redistributing |

Translations are downloaded by `scripts/fetch_translations.py` and are not committed. No tafsir is included.

## Making it available to app users

The service is not hosted yet. Host the Docker image behind HTTPS (keep it private, it contains the
translations), **leave `USE_SERVER_KEY` unset** so every reader uses their own key, and build the app with
`--dart-define=QURAN_AI_URL=https://your-service`. Release builds without that value do not show the feature.

Locally with Docker: in `ai/`, `docker compose up --build` (service and pgvector).

## Limits

- Keyword search depends on the agent choosing good English words.
- One question at a time: no follow-up conversation.
- The rate limit is per server process and per client address.
- The Malayalam messages and Malayalam answers need review by a Malayalam reader.
- The evaluation covers English and Malayalam only. The other 20 answer languages have not been evaluated, and
  their fixed messages are in English. Urdu, Persian and Pashto readers get English answers, because `verify`
  rejects Arabic script outside quoted ayahs.
