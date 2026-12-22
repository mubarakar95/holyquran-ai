# HolyQuran AI

[![CI](https://github.com/mubarakar95/holyquran-ai/actions/workflows/ci.yml/badge.svg)](https://github.com/mubarakar95/holyquran-ai/actions/workflows/ci.yml)
![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)

A self-paced hifz app: set a plan, learn a few ayahs a day, recite them from memory to a checker that runs on the
phone, and review them before they fade. It is also a full mushaf reader with translations in 25 languages,
word-by-word meanings, synchronized audio and an AI question service.

> **Status:** in development, not on the app stores. The redesign and recitation check (this README) live on the
> `feat/ui-redesign` branch, stacked on the unmerged Ask the Quran work (`feat/ask-quran-ai`, PR 1).

## Screens

Taken on the iPhone 17 simulator. Full-size versions are not stored in the repository.

| Hifz home | Your hifz plan | Learning path |
| --- | --- | --- |
| <img src="docs/screenshots/02-hifz.jpg" width="240"> | <img src="docs/screenshots/21-hifz-plan.jpg" width="240"> | <img src="docs/screenshots/15-journey-path.jpg" width="240"> |
| **Listen and repeat** (Urdu) | **Lesson question** | **Recite from memory** |
| <img src="docs/screenshots/23-lesson-listen.jpg" width="240"> | <img src="docs/screenshots/16-journey-lesson.jpg" width="240"> | <img src="docs/screenshots/24-recite-hidden.jpg" width="240"> |
| **Welcome** | **Language** | **Hifz home, dark** |
| <img src="docs/screenshots/20-welcome.jpg" width="240"> | <img src="docs/screenshots/22-language.jpg" width="240"> | <img src="docs/screenshots/25-hifz-dark.jpg" width="240"> |
| **Read** | **Word by word** (English) | **Mushaf reader** |
| <img src="docs/screenshots/01-read.jpg" width="240"> | <img src="docs/screenshots/26-word-by-word.jpg" width="240"> | <img src="docs/screenshots/03-mushaf-reader.jpg" width="240"> |
| **Reciting** (top bar hides) | **Surah picker** | **Ask the Quran** |
| <img src="docs/screenshots/04-recite-listening.jpg" width="240"> | <img src="docs/screenshots/05-surah-picker.jpg" width="240"> | <img src="docs/screenshots/06-ask.jpg" width="240"> |
| **You** | **Membership (preview)** | **Reading options** |
| <img src="docs/screenshots/07-you.jpg" width="240"> | <img src="docs/screenshots/11-plans.jpg" width="240"> | <img src="docs/screenshots/12-reading-options.jpg" width="240"> |
| **Page frame** | **Surah header** | **Ayah marker** |
| <img src="docs/screenshots/08-ornaments-page-frame.jpg" width="240"> | <img src="docs/screenshots/09-ornaments-surah-header.jpg" width="240"> | <img src="docs/screenshots/10-ornaments-ayah-marker.jpg" width="240"> |
| **Dark theme** | **Tab bar hidden** | |
| <img src="docs/screenshots/13-reader-dark.jpg" width="240"> | <img src="docs/screenshots/14-reader-tabbar-hidden.jpg" width="240"> | |
| **What comes next?** | **Lesson, from memory** | **Tajweed hints** |
| <img src="docs/screenshots/17-journey-recite-next.jpg" width="240"> | <img src="docs/screenshots/18-journey-recite-memory.jpg" width="240"> | <img src="docs/screenshots/19-tajweed-notice.jpg" width="240"> |

## Features

**Hifz (memorisation training)**

- **A plan you set:** Juz Amma, any juz, any surah, or the whole Quran from either end; 1 to 5 new lessons a day, on
  the days you choose. The app works out the finish date as you change it. What you learn under one plan counts
  under the next.
- **Today's training** follows the three strands hifz is taught in: **new** (sabaq), **recent** (sabqi) and **older**
  (manzil). At most five reviews of each kind come up in a day, and nothing new is given until the last lesson is
  passed.
- **Already memorised?** Mark surahs you know. They join the review cycle, spread over two weeks.
- **Progress:** a streak, the week's training days, ayahs held, and a 30-juz map filled by how much of each is held.
- **Drills:** recite from memory with the page hidden, listen and repeat, weak spots, similar ayahs, tajweed and
  vocabulary. The first two open at the lesson being learned and keep your reading place.

**Languages**

- One choice sets translations, word meanings, translation audio, vocabulary and lesson questions. It starts from the
  phone's language, or English. The app's own labels are in English for now.
- **25 translations:** English, Albanian, Bengali, Bosnian, Chinese, Dutch, French, German, Hausa, Hindi, Indonesian,
  Italian, Malay, Malayalam, Pashto, Persian, Portuguese, Russian, Somali, Spanish, Swahili, Tamil, Turkish, Urdu and
  Uzbek, each naming its translator.
- **Word meanings** in English, Urdu, Indonesian, Bengali, Turkish, Persian, Hindi, Tamil and Malayalam; the other
  languages show English ones. **Spoken translation** where a recording exists.
- Each surah is fetched once per language from [Quran.com](https://api-docs.quran.com/) (words) or
  [Al Quran Cloud](https://alquran.cloud/api) (translations) and then kept for offline use. Malayalam word meanings
  ship with the app.

**Reading**

- **Mushaf reader** with page-accurate rendering (604 pages) from precomputed vector data, so text stays crisp
  at any size. The page keeps its full size; the top bar and the toolbar float over its margins.
- **Page turn** that folds like paper (drag right for the next page), with a two-page spread for tablets.
- **Bars that get out of the way:** the tab bar hides a few seconds after you arrive and comes back on a tap.
- **Mushaf style:** choose the page frame (shown cropped to its top in the picker), surah header and ayah marker,
  with a live preview of a real page.
- **Themes:** light, creme and dark. Surah and juz picker with search by name, number or page.
- **Translation** list, **word-by-word** meanings, and **swipe mode** with ayah-by-ayah word cards.

**Listening**

- Several reciters, with Arabic, the translation or both, and word highlighting that follows the audio. Malayalam
  also plays clause by clause.
- Offline audio: download whole surahs and manage them from the downloads screen.
- Gemini-assisted word timing alignment, using your own key.

**Recite (check your reading)**

- Tap **Recite** and read aloud. Words tint as they are heard. Wrong, missing and extra words and skipped
  passages are flagged, and a review sheet lists them afterwards. **Hide text** mode helps recall.
- Runs entirely on the phone; audio is not saved or sent anywhere. See [Recitation check](#recitation-check).

**Tajweed hints (on-device AI)**

- A second model listens to how each letter sounds. After a take it points out **madd held too short or too long**
  (with the count heard and the count expected), a **missing qalqala or ghunna**, **ikhfa, idgham and iqlab**
  not applied, and **wrong vowels**, each tied to its word. Works in the Mushaf reader and in Journey lessons.
- Hints only: they never change a lesson's score. Free for everyone. The 121 MB model downloads once, from the
  Tajweed hints screen, and then works offline. See [Tajweed hints](#tajweed-hints).

**Lessons**

- The whole Quran is laid out in 1,703 lessons. Juz Amma has 124, starting from An-Nas and working back towards
  An-Naba; elsewhere a lesson is at most seven ayahs or about 60 words, and never crosses into another juz.
- A new lesson opens by **listening**: each ayah is read one, three or five times, with its translation beneath.
- About six steps follow, built from the ayahs themselves, with wrong answers drawn from the same
  surah: **fill the missing word**, **match the word to its meaning**, **put the ayah in order**.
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
  engine, the plan, the day's session, the lesson builder and the recitation scoring are pure Dart with no Flutter
  imports, and are covered by tests.

**Also**

- Daily reading goal and pages read, quizzes and flashcards, mushtabihat (similar verses) browsing, bookmarks.

**Ask the Quran (AI)**

- Ask in your language and get short points that cite ayahs quoted verbatim. Answers for Urdu, Persian and Pashto
  come in English, because the service rejects Arabic script outside quoted ayahs. See [Ask the Quran](#ask-the-quran-ai).

**Membership (preview only)**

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

- It checks **words**: wrong, omitted and added words and skipped passages. Tajweed is the separate model's
  job (see [Tajweed hints](#tajweed-hints)). It can be wrong. The model authors report 91.9% precision and 81.4% recall on 388 learner
  clips; that is their figure, not one measured here.
- Tested on the iOS simulator with test audio. Not yet tried with a real voice on a physical phone or on Android.
  Needs iOS 16.4 or later.
- The model and engine are not in the repository. Build them once, and again before a release (needs Node.js):

```bash
sh tool/fetch_recite_assets.sh
```

Without them the app still builds, and Recite says the checker is not part of the build. Credits and licences are
in [`assets/recite/README.md`](assets/recite/README.md).

## Tajweed hints

The model is [Quran Muaalem](https://huggingface.co/obadx/muaalem-fastconformer-base-v1) by obadx, a streaming
FastConformer that writes down what it hears in a phonetic alphabet built for Quran recitation (43 symbols, with
letters for madd length, qalqala, ikhfa and the like). Its int8 LiteRT build runs through LiteRT.js in the same
hidden WebView as the word checker, fed the same microphone audio, about half a second at a time.

```mermaid
flowchart LR
  mic[Microphone] --> web[Hidden WebView]
  web --> tilawa[Tilawa: which words]
  web --> muaalem[Muaalem: which sounds]
  muaalem -->|phonemes heard| dart[Dart: compare with<br/>expected sounds]
  ref[tajweed-reference.json<br/>6,236 ayahs] --> dart
  tilawa -->|words marked wrong| dart
  dart --> hints[Hints by word and rule]
```

- **What a correct recitation should sound like** is worked out ahead of time for every ayah by
  [quran-transcript](https://pypi.org/project/quran-transcript/) (MIT, same author) and stored in
  `assets/data/tajweed-reference.json` (5 MB). Settings: Hafs, moderate pace, 4-count madd for munfasil,
  muttasil and aarid, stopping at the end of each ayah. Rebuild with
  `python tool/tajweed/build_reference.py` (Python 3.10+, `quran-transcript==0.11.0`).
- **The comparison** is a Dart port of quran-transcript's `explain_error`: sounds are grouped, aligned by
  Levenshtein distance and each difference is named after the tajweed rule at that place. A test runs it on 715
  made-up slips across Juz Amma and requires the same answer as the Python original for every one
  (`tool/tajweed/build_test_cases.py` makes them). quran-transcript's extra noon and meem patterns are not ported.
- Words the word checker already marked, and anything past where the reciter stopped, get no tajweed hints.
- **Accuracy:** the model's author reports a phoneme error rate of about 6% on their benchmark. The ten letter
  quality outputs (sifat) are not trained in this release, so the app does not use them.
- **Speed:** on a Mac, through the iPhone simulator's web engine, it loads in about 3 s and finishes 0.2 s after
  the reciter stops. Not yet measured on a phone.

**Licence and AI notice.** The model is under the Quran Muaalem License (QML) 1.0: Apache 2.0 with added
conditions. This app meets them as follows:

- The AI notice is shown before first use (the model can't be downloaded until it is accepted) and stays reachable
  from **You → AI notice**. It appears in the phone's language when the licensor has a translation (22 languages),
  plus English, Malayalam (the app's own translation) and always Arabic, which controls. In short: this is an AI
  model that may make mistakes, it is for help only and must not be relied on, and it does not replace a
  proficient, authorised teacher, because the Quran is received by oral transmission (mushafahah). The full text
  is in [`assets/tajweed/NOTICE`](assets/tajweed/NOTICE) and the licence in
  [`assets/tajweed/LICENSE`](assets/tajweed/LICENSE).
- No advertising or ad tracking anywhere in the app.
- If a paid plan is ever charged, Plus is free automatically in World Bank Low and Lower-middle income economies
  (judged from the phone's region) and for anyone who says they can't afford it, with nothing to prove. Both are
  shown above the payment button. The country list is in `lib/core/access/free_access.dart`; update it each July.

## Ask the Quran (AI)

A question-answering service in [`ai/`](ai/README.md): Python, FastAPI, a LangGraph agent over Gemini, keyword
and optional pgvector search, answers that cite ayahs quoted verbatim, and a 30-question evaluation set. Readers
use their own Gemini key. The app shows it in debug builds, or in release builds given
`--dart-define=QURAN_AI_URL`. Safeguards, evaluation results and limits are in the service README.

## Architecture

```mermaid
flowchart TD
  shell[App shell<br/>5 tabs, glass tab bar] --> reader[Reader<br/>page turner, bars, toolbar]
  shell --> other[Hifz, Read, Ask, You]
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
| Tajweed hints | Quran Muaalem (LiteRT int8), LiteRT.js, quran-transcript (build time) |
| AI service | Python, FastAPI, LangGraph, Gemini, optional pgvector |
| Backend | Supabase |
| Local storage | sqflite, shared_preferences |

## Project structure

```
lib/
  core/        models, services (incl. recite_server), theme, utils
    journey/   lessons, plan, daily session, reviews and questions (pure Dart)
    tajweed/   tajweed comparison, hints and AI notice (pure Dart)
    access/    free route to paid features
  providers/   Riverpod providers (audio, pages, settings, downloads, recite, progress, tabs)
  ui/
    shell/     app shell and floating tab bar
    explore/ practice/ profile/ ask/    the tabs (explore is Read, practice is Hifz)
    journey/   the learning path and its lessons
    onboarding/ the welcome screen
    mushaf/    reader, page turner, book page, pages and ornaments
    recite/    recite host and panel
    tajweed/   tajweed screen, AI notice and hints list
    audio/ downloads/ learn/ mushtabihat/ settings/ common/
ai/            Ask the Quran service (own README)
assets/        fonts, page data, ornaments, images; recite/ is built locally
scripts/       Python helpers for precomputing audio segments
tool/          builds the recitation checker; tajweed/ builds the tajweed reference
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
- Tajweed hints have only been run on the simulator: with synthetic speech in the browser, and with room noise in
  the app. They need trying with real recitation on a phone, and their 6% phoneme error rate means some hints will
  be wrong. Expected sounds assume Hafs at a moderate pace with 4-count madd; a reciter using 2 or 6 counts for
  munfasil will be told it is off.
- Lessons before Juz Amma are split by length, not by meaning. A teacher would sometimes divide them elsewhere.
- The translations were chosen from what Al Quran Cloud offers and have not been reviewed by speakers of each
  language.
- Grading of real recitation has only been tested with silence on the
  simulator, which has no microphone input; it needs checking on a phone. The word-by-word data folds particles
  into the word beside them, so meaning questions skip those words and a few pairings are looser than a teacher
  would make them.
- The Membership screen is a preview; nothing is charged.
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
