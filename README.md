# HolyQuran AI

[![CI](https://github.com/mubarakar95/holyquran-ai/actions/workflows/ci.yml/badge.svg)](https://github.com/mubarakar95/holyquran-ai/actions/workflows/ci.yml)
![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)

A Flutter app for reading and studying the Quran on real mushaf pages, with Malayalam translation,
word-by-word meanings, synchronized audio, an AI question service and a recitation check that runs on the phone.

> **Status:** in development, not on the app stores. The redesign and recitation check (this README) live on the
> `feat/ui-redesign` branch, stacked on the unmerged Ask the Quran work (`feat/ask-quran-ai`, PR 1).

## Screens

Taken on the iPhone 17 simulator. Full-size versions are not stored in the repository.

| Explore | Practice | Mushaf reader |
| --- | --- | --- |
| <img src="docs/screenshots/01-explore.jpg" width="240"> | <img src="docs/screenshots/02-practice.jpg" width="240"> | <img src="docs/screenshots/03-mushaf-reader.jpg" width="240"> |
| **Reciting** (top bar hides) | **Surah picker** | **Ask the Quran** |
| <img src="docs/screenshots/04-recite-listening.jpg" width="240"> | <img src="docs/screenshots/05-surah-picker.jpg" width="240"> | <img src="docs/screenshots/06-ask.jpg" width="240"> |
| **You** | **Plans (preview)** | **Reading options** |
| <img src="docs/screenshots/07-you.jpg" width="240"> | <img src="docs/screenshots/11-plans.jpg" width="240"> | <img src="docs/screenshots/12-reading-options.jpg" width="240"> |
| **Page frame** | **Surah header** | **Ayah marker** |
| <img src="docs/screenshots/08-ornaments-page-frame.jpg" width="240"> | <img src="docs/screenshots/09-ornaments-surah-header.jpg" width="240"> | <img src="docs/screenshots/10-ornaments-ayah-marker.jpg" width="240"> |
| **Dark theme** | **Tab bar hidden** | |
| <img src="docs/screenshots/13-reader-dark.jpg" width="240"> | <img src="docs/screenshots/14-reader-tabbar-hidden.jpg" width="240"> | |
| **Journey (path)** | **Journey (lesson)** | **What comes next?** |
| <img src="docs/screenshots/15-journey-path.jpg" width="240"> | <img src="docs/screenshots/16-journey-lesson.jpg" width="240"> | <img src="docs/screenshots/17-journey-recite-next.jpg" width="240"> |
| **Recite from memory** | | |
| <img src="docs/screenshots/18-journey-recite-memory.jpg" width="240"> | | |

## Features

**Reading**

- **Mushaf reader** with page-accurate rendering (604 pages) from precomputed vector data, so text stays crisp
  at any size. The page keeps its full size; the top bar and the toolbar float over its margins.
- **Page turn** that folds like paper (drag right for the next page), with a two-page spread for tablets.
- **Bars that get out of the way:** the tab bar hides a few seconds after you arrive and comes back on a tap.
- **Mushaf style:** choose the page frame (shown cropped to its top in the picker), surah header and ayah marker,
  with a live preview of a real page.
- **Themes:** light, creme and dark. Surah and juz picker with search by name, number or page.
- **Malayalam translation** list, **word-by-word** meanings, and **swipe mode** with ayah-by-ayah word cards.

**Listening**

- Several reciters, Arabic, Malayalam or both, clause-level playback and word highlighting that follows audio.
- Offline audio: download whole surahs and manage them from the downloads screen.
- Gemini-assisted word timing alignment, using your own key.

**Recite (check your reading)**

- Tap **Recite** and read aloud. Words tint as they are heard. Wrong, missing and extra words and skipped
  passages are flagged, and a review sheet lists them afterwards. **Hide text** mode helps recall.
- Runs entirely on the phone; audio is not saved or sent anywhere. See [Recitation check](#recitation-check).

**Journey (guided learning)**

- A path through **Juz Amma**, 124 lessons long, running the way the juz is usually learned: An-Nas first, then
  backwards towards An-Naba. Surahs of seven ayahs or fewer are one lesson; longer ones are split evenly, so no
  lesson is a single stray ayah.
- Each lesson is about six steps built from the app's own data, with wrong answers drawn from the same
  surah: **fill the missing word**, **match the word to its Malayalam meaning**, **put the ayah in order**.
- **Reciting, in the order hifz is taught.** Lessons end at the microphone, checked word by word by the same
  on-device checker as Recite. The first time through, you **read the lesson aloud** with the text shown. After
  that, **"what comes next?"** shows one ayah and hides the next for you to recite, and the lesson ends by
  **reciting it all from memory**: hidden words appear as you say them, and wrong, missing or extra words are
  marked. The recitation checkpoint counts double.
- A silent take ("Nothing heard") is never marked wrong, and **Can't recite now** skips a recitation without
  counting it. Reading and understanding are enough to open the next lesson, but a lesson only rises past level 1
  (counted as memorised) once it has been recited.
- **Mastery, not hearts.** Every lesson carries a level from 0 to 5 that decides when it comes back
  (1, 3, 7, 16 then 35 days, scaled by an SM-2-style ease). A shaky lesson simply returns sooner — nothing is
  ever locked after a mistake, and there are no points that could imply religious reward.
- Progress is kept on the device only. See [`lib/core/journey/`](lib/core/journey): the curriculum, the review
  engine, the lesson builder and the recitation scoring are pure Dart with no Flutter imports, and are covered by
  37 tests.

**Practice and progress**

- Daily goal, reading streak and pages read, quizzes and flashcards, mushtabihat (similar verses) browsing, bookmarks.

**Ask the Quran (AI)**

- Ask in English or Malayalam and get short points that cite ayahs quoted verbatim. See [Ask the Quran](#ask-the-quran-ai).

**Plans (preview only)**

- A mock-up of a free Standard plan and a paid plan. There are no payments and the price is a placeholder.

## Recitation check

The checker is the Tilawa v2 `full` ONNX model (about 68 MB, CC BY 4.0) with its engine, run through ONNX
Runtime Web in a hidden WebView. A small loopback HTTP server inside the app serves the files; the microphone is
read at 16 kHz through the `record` package.

```mermaid
flowchart LR
  mic[Microphone<br/>16 kHz] --> app[Flutter<br/>recite provider]
  app -->|audio chunks| web[Hidden WebView<br/>Tilawa + ONNX WASM]
  web -->|heard word, mistake, done| app
  app --> page[Reader tints words,<br/>flags mistakes, review sheet]
  srv[Loopback HTTP server<br/>serves model files] --> web
```

- It checks **words only**: wrong, omitted and added words and skipped passages. It does not judge tajweed or
  pronunciation, and it can be wrong. The model authors report 91.9% precision and 81.4% recall on 388 learner
  clips; that is their figure, not one measured here.
- Tested on the iOS simulator with test audio. Not yet tried with a real voice on a physical phone or on Android.
  Needs iOS 16.4 or later.
- The model and engine are not in the repository. Build them once, and again before a release (needs Node.js):

```bash
sh tool/fetch_recite_assets.sh
```

Without them the app still builds, and Recite says the checker is not part of the build. Credits and licences are
in [`assets/recite/README.md`](assets/recite/README.md).

## Ask the Quran (AI)

A question-answering service in [`ai/`](ai/README.md): Python, FastAPI, a LangGraph agent over Gemini, keyword
and optional pgvector search, answers that cite ayahs quoted verbatim, and a 30-question evaluation set. Readers
use their own Gemini key. The app shows it in debug builds, or in release builds given
`--dart-define=QURAN_AI_URL`. Safeguards, evaluation results and limits are in the service README.

## Architecture

```mermaid
flowchart TD
  shell[App shell<br/>5 tabs, glass tab bar] --> reader[Reader<br/>page turner, bars, toolbar]
  shell --> other[Explore, Practice, Ask, You]
  reader --> pages[Mushaf pages<br/>QVP vector data + page dressing]
  reader --> audio[Audio player<br/>just_audio, offline downloads]
  reader --> recite[Recite panel]
  recite --> web[WebView checker<br/>ONNX Runtime Web]
  other --> ask[Ask screen] --> ai[ai/ FastAPI service<br/>LangGraph + Gemini]
  reader --> state[(Riverpod providers<br/>sqflite, shared_preferences)]
```

## Tech stack

| Area | Choice |
| --- | --- |
| Framework | Flutter (Dart 3), Riverpod |
| Audio | just_audio, audio_session |
| Recitation check | Tilawa v2 ONNX, onnxruntime-web, webview, `record` |
| AI service | Python, FastAPI, LangGraph, Gemini, optional pgvector |
| Backend | Supabase |
| Local storage | sqflite, shared_preferences |

## Project structure

```
lib/
  core/        models, services (incl. recite_server), theme, utils
    journey/   curriculum, review engine and question builder (pure Dart)
  providers/   Riverpod providers (audio, pages, settings, downloads, recite, progress, tabs)
  ui/
    shell/     app shell and floating tab bar
    explore/ practice/ profile/ ask/    the five tabs (profile holds Plans)
    journey/   the Juz Amma path and its lessons
    mushaf/    reader, page turner, book page, pages and ornaments
    recite/    recite host and panel
    audio/ downloads/ learn/ mushtabihat/ settings/ common/
ai/            Ask the Quran service (own README)
assets/        fonts, page data, ornaments, images; recite/ is built locally
scripts/       Python helpers for precomputing audio segments
tool/          builds the recitation checker
docs/          screenshots
test/          unit and widget tests
```

## Getting started

Requirements: the Flutter stable SDK and a connected device or emulator.

```bash
git clone https://github.com/mubarakar95/holyquran-ai.git
cd holyquran-ai
git checkout feat/ui-redesign
flutter pub get
sh tool/fetch_recite_assets.sh   # optional: enables Recite
flutter run
```

The app talks to a Supabase project configured in `lib/core/services/supabase_service.dart`. To use your own
backend, replace the URL and publishable key there.

## Known limits

- Recitation check: word level only, simulator-tested, iOS 16.4 or later, about 90 MB of extra files.
- Journey covers Juz Amma only. Its recitation steps check **words, not tajweed**: the checker hears which words
  you said, not how you pronounced them. Grading of real recitation has only been tested with silence on the
  simulator, which has no microphone input; it needs checking on a phone. The word-by-word data folds particles
  into the word beside them, so meaning questions skip those words and a few pairings are looser than a teacher
  would make them.
- Plans screen is a preview; nothing is charged.
- Ask the Quran is not hosted; release builds hide it unless a service URL is given.
- On iOS simulators with Xcode 27.x, build with `xcodebuild` rather than `flutter build ios --simulator`.

## Tests

```bash
flutter analyze
flutter test
```

Both commands run on every push and pull request through GitHub Actions (`.github/workflows/ci.yml`).

## Scripts

The Python scripts in `scripts/` precompute word-level audio segments. Install their dependencies with `pip install -r scripts/requirements.txt`.

## License

No license has been specified yet. All rights reserved by the author.
