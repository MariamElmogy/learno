<div align="center">

# Learno

**Learn English words you'll actually use, and speak them with confidence.**

An AI-powered vocabulary and speaking coach built with Flutter and Google Gemini.

![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3-0175C2?logo=dart&logoColor=white)
![Gemini](https://img.shields.io/badge/Google%20Gemini-AI-8E75B2?logo=googlegemini&logoColor=white)
![State](https://img.shields.io/badge/state-flutter__bloc-blue)
![Tests](https://img.shields.io/badge/tests-unit%20%2B%20integration-success)

<img src="docs/screenshots/showcase.png" alt="Learno screens" width="100%">

</div>

---

## The idea

Most vocabulary apps teach words from a list. Learno starts from **your day**: a
word you heard at work, a phrase from a show. Look it up, keep it, and Learno
brings it back with a short daily quiz right before you'd forget it. Then you
practise **saying it out loud** in realistic conversations with an AI partner
that gently corrects you.

Built for Arabic-speaking learners (short Arabic hints), but the experience is
English-first.

## Features

| | |
|---|---|
| 🔎 **Learn** | Type a word or phrase → simple meaning, Arabic hint, CEFR level, IPA, 3 real-life examples (each tied to an everyday situation), a usage tip and similar words. Typos are fixed automatically (`recieve` → `receive`). |
| 📚 **My words** | Search and filter (due today / learning / mastered), swipe to delete with undo, per-word progress. |
| ⚡ **Daily quiz** | Spaced repetition decides what's due. Each quiz mixes **Fill the gap**, **What does it mean?**, **Write it** and **Say it**: the AI grades your own sentence and suggests a more natural version. Streaks + a daily reminder. |
| 🗣️ **Speak** | Role-play everyday scenarios (coffee shop, job interview, doctor, small talk…). Talk or type; replies are read aloud, mistakes get a "More natural:" correction, and your saved words are woven into the conversation. |
| 🔊 **Natural voice** | Words and replies are read by Google's neural TTS (British or American accent), cached on device for instant offline replay, with an automatic fallback to the best on-device voice. |
| 🤖 **Resilient AI** | A model menu shows each Gemini model's status. When one hits its free limit or is overloaded, Learno switches to the next automatically and tells you, so learning never stops. |

## Screenshots

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/01_home.png" width="200"><br><sub>Home</sub></td>
    <td align="center"><img src="docs/screenshots/02_lookup.png" width="200"><br><sub>Word lookup</sub></td>
    <td align="center"><img src="docs/screenshots/03_lookup_details.png" width="200"><br><sub>Examples, tip & similar words</sub></td>
    <td align="center"><img src="docs/screenshots/04_my_words.png" width="200"><br><sub>My words</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/05_quiz_fill_gap.png" width="200"><br><sub>Quiz: fill the gap</sub></td>
    <td align="center"><img src="docs/screenshots/06_quiz_ai_feedback.png" width="200"><br><sub>Quiz: AI sentence feedback</sub></td>
    <td align="center"><img src="docs/screenshots/07_quiz_results.png" width="200"><br><sub>Results & streak</sub></td>
    <td align="center"><img src="docs/screenshots/08_speak.png" width="200"><br><sub>Conversation scenarios</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/09_chat_correction.png" width="200"><br><sub>Chat with gentle corrections</sub></td>
    <td align="center"><img src="docs/screenshots/10_model_menu.png" width="200"><br><sub>Model menu & auto-switch</sub></td>
    <td align="center"><img src="docs/screenshots/11_ai_models.png" width="200"><br><sub>Manage models & key</sub></td>
    <td align="center"><img src="docs/screenshots/12_settings.png" width="200"><br><sub>Voice & quiz settings</sub></td>
  </tr>
</table>

## Tech stack

| Concern | Choice |
|---|---|
| Architecture | Feature-first **Clean Architecture** (data / domain / presentation) |
| State management | **flutter_bloc** (Cubit) + equatable |
| Dependency injection | **get_it** |
| Error handling | Typed exceptions/failures, **dartz** `Either` for repository results |
| AI | **Google Gemini** REST API via **dio**, with structured JSON output (response schemas) |
| Storage | **Hive** with plain JSON maps (no code generation) |
| Voice | Gemini TTS + `flutter_tts` fallback, `speech_to_text` for the microphone |
| Notifications | `flutter_local_notifications` + `timezone` for the daily reminder |
| Testing | `flutter_test` unit tests, `integration_test` end-to-end flows |

## Engineering highlights

- **Multi-model fallback with cooldowns**: `GeminiClient` classifies failures
  (quota, overload, unavailable, auth, bad response). Model-specific failures
  put that model to rest (until the daily reset for daily quotas) and the request
  retries on the next model, capped per request so the learner never waits
  through the whole list. The UI is notified through a stream and shows a banner.
- **Structured AI output**: every prompt sends a JSON schema, and responses are
  parsed defensively, so a garbled answer becomes a typed error, not a crash.
- **Offline-first quiz**: if the AI is unavailable, quizzes are built from the
  saved examples and sentences are checked locally for the target word.
- **Spaced repetition**: a small, pure-Dart SRS schedules each word's next
  review; fully unit-tested.
- **Voice caching**: each TTS clip downloads once, is stored on device and
  replays instantly, even offline. Voice models rotate to stretch the free tier.
- **Testable by design**: the clock, HTTP client and storage are injected, so
  fallback, cooldown and SRS logic are tested without the network.

## Project structure

```
lib/
  core/            config, DI (get_it), theme, errors, services (voice, speech, notifications), shared widgets
  features/
    ai/            GeminiClient (fallback + cooldowns), model catalog, model menu, Gemini voice
    vocabulary/    word lookup (AI + cache), saved words, spaced repetition
    quiz/          quiz builder (AI material + offline fallback), grading, quiz UI
    conversation/  scenarios, AI conversation partner, chat UI
    progress/      streaks
    settings/      accent, speech speed, quiz size, reminder, translation
test/              unit tests (SRS, quiz builder, Gemini client, voice)
integration_test/  end-to-end app and voice flows (capture the screenshots above)
```

## Getting started

**Requirements:** Flutter 3.x (Dart 3) and a free Google AI key from
[Google AI Studio](https://aistudio.google.com/apikey).

```bash
git clone https://github.com/<your-username>/learno.git
cd learno
flutter pub get

# Add your key (this file is git-ignored)
cp config/secrets.example.json config/secrets.json
#   then edit config/secrets.json → { "GEMINI_API_KEY": "your-key" }

flutter run --dart-define-from-file=config/secrets.json
```

In VS Code, the included **Learno** launch configuration passes the key for you.

No key handy? Run plain `flutter run` and paste a key in
**Settings → AI models** inside the app.

Optional: choose the starting model with `--dart-define=GEMINI_MODEL=gemini-3.5-flash-lite`.

> **Security note:** a key compiled into a mobile app can be extracted from the
> binary. That's fine for personal and demo builds; a production release should
> route Gemini calls through a small backend that holds the key.

## Tests

```bash
flutter test                                   # unit tests (no network)

# Real Gemini prompts, prints the answers
LEARNO_LIVE=1 flutter test test/live_ai_test.dart --dart-define-from-file=config/secrets.json

# Full app run on a device/simulator, saves screenshots to build/screenshots/
flutter drive --driver=test_driver/integration_test.dart \
  --target=integration_test/app_flow_test.dart \
  --dart-define-from-file=config/secrets.json -d <device>
```

The live and drive tests make real AI requests, and the drive test clears the
app's saved words on the device it runs on.

## Author

**Mariam Elmogy**, Flutter developer
