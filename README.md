# LockIn Z

[![Checks](https://github.com/qwerty7605/LockIn-Z/actions/workflows/checks.yml/badge.svg)](https://github.com/qwerty7605/LockIn-Z/actions/workflows/checks.yml)

A study app for Android phones and tablets, built with Flutter. Write notes with a stylus, mark up PDFs, record lectures, plan your week, and turn your notes into summaries, flashcards and quizzes.

> **Status:** in development, not in app stores yet. Every part in the [plan](docs/PLAN.md) is built and being tested on Android phones and tablets; iOS comes later. Website and privacy policy: [qwerty7605.github.io/LockIn-Z](https://qwerty7605.github.io/LockIn-Z/).

## Screenshots

<p>
  <img src="docs/screenshots/home.png" width="200" alt="The home screen: notebooks with colored covers, a folder, a pinned notebook and an Exam soon label">
  <img src="docs/screenshots/pdf.png" width="200" alt="A page of a PDF study guide with highlights, a circled number and handwritten notes in the margin">
  <img src="docs/screenshots/flashcard.png" width="200" alt="Reviewing a flashcard made from the PDF, with Forgot, Hard, Good and Easy buttons">
  <img src="docs/screenshots/quiz.png" width="200" alt="A multiple-choice quiz question made from the PDF, answered right, with its explanation">
</p>
<p>
  <img src="docs/screenshots/notes-tablet.png" height="320" alt="Handwritten notes on lined paper on a tablet, with a highlight, a labeled drawing and tape hiding an answer">
  <img src="docs/screenshots/planner-tablet.png" height="320" alt="A binder planner's month spread on a tablet held sideways, with tabs, rings and planner entries on their days">
</p>

The notes in the screenshots are made up.

## Features

**Writing**
- Pens (ballpoint, fineliner, fountain, calligraphy), pencil, brush, marker and highlighter, with stylus pressure and tilt, palm rejection and an optional stabilizer for shaky lines
- Stroke and partial erasers; a lasso to select, move, stretch, turn and recolor; shapes in six groups, and strokes that become a perfect line, circle or box when you hold still at the end
- Tape that hides what's under it until tapped, for learning by heart, and patterned tape to decorate
- Blank, lined, grid, dotted, Cornell, checklist and music paper, with any spacing and colors
- Typed text in your choice of font, and handwriting turned into text on the device
- Pictures dragged in from other apps, pasted or inserted, then cropped and turned; a sticker collection
- Handouts, notes and boards photographed many pages in one go, cut out, made straight and white like a scan, all on the device
- Undo that still works after the app is closed, version history, bookmarks, a page overview, and search through typed text, PDF text and handwriting
- An optional writing sound, like a pen on paper, made by the app itself

**PDFs**
- Import PDFs and write on them; highlights snap to the PDF's text, and links in the PDF work
- Export any notebook as a PDF, with the text of imported PDFs still selectable

**Studying**
- Summaries, flashcards and multiple-choice quizzes made from your notes, PDFs, scanned ones too, and photographed handouts by OpenAI's GPT-6 Luna, through a small server that keeps the API key out of the app
- Flashcard reviews scheduled with FSRS (spaced repetition)
- A focus timer, study-time charts and streaks, and Study with friends: see who's studying now and compare study time
- Class schedules read from a photo of a study load on the device, turned into a picture and set as the phone's wallpaper: 55 designs, or your own, with every color, font, background and drawing to change
- A planner with classes, exams and reminders that ring like an alarm with the app closed, planner notebooks to write in, and home screen widgets
- Voice recording that keeps going with the screen off
- Web search beside your notes, with text and pictures added to the page from it

**Your data**
- Everything is saved on the device and works offline, apart from the study tools, web search and Study with friends
- Folders, labels, covers and pins to organize notebooks, and Recently deleted for 30 days
- A backup on the phone every day, by itself, that stays when the app is deleted
- An optional lock that opens with the phone's own fingerprint, face or PIN
- Optional backup to your own Google Drive, and notebook files to share or move to a new phone

## How it's built

| Area | Choice |
|---|---|
| App | Flutter and Dart; MVVM as in Flutter's architecture guide, with Provider and go_router |
| Ink | A custom painter with pressure and tilt; `perfect_freehand` for the outlines of strokes |
| Storage | SQLite through drift; PDFs, pictures and recordings as files |
| PDFs | pdfrx to show them; export written directly on PDFium |
| Handwriting | Google ML Kit digital ink, on the device |
| Audio | `record` and `just_audio`; `flutter_soloud` for the writing sound |
| Study tools | OpenAI Chat Completions through `server/ai`, a Cloudflare Worker that holds the key; FSRS for reviews |
| Backup | Google Drive, with the narrow `drive.file` and `drive.appdata` permissions |

Every package is free and open source, and supports iOS too. The reasons behind each choice are in [docs/DECISIONS.md](docs/DECISIONS.md).

```
lib/
  ui/<feature>/widgets/      screens and widgets, layout only
  ui/<feature>/view_models/  one ChangeNotifier per screen
  data/repositories/         the only code that touches the database or files
  data/services/             wrappers for plugins and outside services: PDFium, the microphone, Google Drive, server/ai
  data/database/             drift tables
  domain/models/             plain data classes
server/ai/                   the Cloudflare Worker: AI requests and Study with friends
test/                        mirrors lib/
```

## Quality

- More than 1,600 automated tests: repositories and view models run against an in-memory database, and widget tests cover phone and tablet layouts
- `flutter analyze`, the app's tests and the server's tests run on GitHub Actions for every push
- `main` holds tested work and `develop` collects finished work; every change gets its own branch, merged with `--no-ff`, with [Conventional Commits](https://www.conventionalcommits.org/) messages

## Running it

Needs Flutter 3.50.3 (stable) and the Android SDK.

```sh
flutter pub get
flutter run
```

The study tools and Google Drive backup need two settings that aren't in the repo. Without them, the app runs and says those features are switched off.

```sh
flutter run --dart-define=AI_SERVER_URL=https://<your-worker>.workers.dev \
            --dart-define=GOOGLE_SERVER_CLIENT_ID=<web-client-id>.apps.googleusercontent.com
```

- `AI_SERVER_URL`: your own copy of the AI server; see [server/ai/README.md](server/ai/README.md).
- `GOOGLE_SERVER_CLIENT_ID`: from the one-time Google Cloud setup in [docs/GOOGLE_DRIVE.md](docs/GOOGLE_DRIVE.md).

Tests: `flutter test`, and `npm test` in `server/ai`.

## License

All rights reserved. The code is public for viewing only; see [LICENSE](LICENSE).
