# AGENTS.md: LockIn Z

Study app: a stylus note-taking canvas, PDF annotation, images dragged in from other apps, pasted, inserted from files or taken with the camera, then cropped, straightened or turned, a sticker collection, voice recording, and handwriting-to-text. Flutter; Android phones and tablets first (separate layouts), iOS later.

## Rules
- **Free only.** No paid APIs, hosting, or closed or conditionally-free libraries (no Syncfusion). Use MIT/BSD/Apache packages. Flag anything that costs money before adding it. The study tools use OpenAI with the developer's key, the owner's choice; it's the only paid service.
- **No secrets in the repo.** It is public. API keys never go in code or in the built app.
- **Proprietary.** `LICENSE` is "All rights reserved". Never add an open-source license or anything that implies one.
- **Keep iOS possible.** Only use packages that also support iOS.
- **One part at a time.** Build only what the owner asked for, then stop and report. Order and status: `docs/PLAN.md`.

## Stack
Decided. Reasons are in `docs/DECISIONS.md`; don't re-research them.

| Area | Choice |
|---|---|
| Framework | Flutter 3.50.3 stable, Dart 3.14.3 (update this row and `.github/workflows/checks.yml` when upgrading) |
| Backend | Only `server/ai`, a Cloudflare Worker on the free plan that holds the OpenAI key. Everything else runs on the device; optional sync goes to the user's own Google Drive |
| Canvas | Custom painter with stylus pressure and tilt, palm rejection; `perfect_freehand` for stroke outlines |
| Storage | SQLite via `drift`; PDFs and audio stay as files, the database stores their paths |
| PDF view | `pdfrx` |
| PDF export | Our own code on PDFium via `pdfium_dart` (`pdfium_flutter` on iOS) |
| Handwriting to text | `google_mlkit_digital_ink_recognition`, on-device, no math |
| Photos | `image_picker` takes them, our own code straightens them and makes their paper white, `google_mlkit_text_recognition` reads study loads, scanned PDFs and the words in notes' pictures, on-device; `gal` saves pictures, `Wallpapers.kt` sets the wallpaper |
| Reminders and alarms | `flutter_local_notifications` for reminders. Alarms ring from our own Kotlin (`Alarms.kt`, `AlarmService.kt`), Android only |
| Phone's calendar | `device_calendar_plus`, read only, shown in the planner when the user turns it on |
| App lock | The phone's own fingerprint, face or PIN, asked for by our own Kotlin (`AppLock.kt`), Android only |
| Audio | `record` to record, `just_audio` to play |
| Reading aloud | The phone's own voice through our own Kotlin (`ReadingAloud.kt`, `ReadingService.kt`), Android only for now |
| Web search | `webview_flutter` showing a search engine's website; no API. `WebPageGuard.kt` uses inner classes of `webview_flutter_android`: try web search on a phone after upgrading it |
| Study tools | OpenAI Chat Completions (gpt-6-luna, `low` reasoning effort) through `server/ai`, whose address is built in from `AI_SERVER_URL`; `fsrs` for flashcard reviews |
| Sync and backup | Optional, user's own Google Drive: visible `LockIn Z` folder for PDFs and recordings (`drive.file`), hidden app folder for data (`drive.appdata`) |

## Commands
`flutter pub get` · `flutter analyze` · `flutter test` · `flutter run` · `dart run build_runner build -d` (drift code generation) · `npm test` in `server/ai` · `python3 tool/known_weaknesses.py` (packages with known weaknesses)

## Security
The owner wants the app to withstand common attacks, now and as it grows. What it's protected from, and the checklist for every change: `docs/SECURITY.md`. In short:
- Before calling a change done, ask what someone could do with it who wants to do harm, and add a test that tries it (`test/security/`).
- Whatever comes from outside (files, websites, other apps, friends, the AI, requests to the server) is checked where it comes in, with `outside_values.dart` and `outside_text.dart`.
- The repo is public: fix a weakness before describing it.

## Saving tokens
- Read `docs/PLAN.md` first instead of scanning the repo.
- Skip generated and build files: `build/`, `.dart_tool/`, `android/.gradle/`, `ios/Pods/`, `*.g.dart`.
- Search for a symbol before opening a file, and read only the lines you need.
- Check work with `flutter analyze` and tests rather than re-reading code.
- Keep this file short. Status goes in `docs/PLAN.md` and reasons in `docs/DECISIONS.md`; update them when things change.

## Git workflow
Every change is a branch: it's pushed, GitHub checks it, and the owner merges it into `main` on GitHub, with a pull request they open there.
- `main` is the only branch that stays. Only the owner merges into it. Never commit to it, push to it or merge into it yourself. Status: `docs/PLAN.md`.
- `gh-pages` is the app's website, a home page and privacy policy served by GitHub Pages. It has its own history and is never merged with the others; site changes are committed to it directly. Update the privacy policy whenever what the app sends off the device changes.
- Every change gets its own branch from the newest `main`, named `<type>/<short-description>` in kebab-case, e.g. `feature/pen-drawing`, `fix/eraser-gaps`. Types: `feature`, `fix`, `chore`, `docs`, `refactor`, `test`, `ci`.
- Commits follow Conventional Commits: `<type>(<optional scope>): <summary>`, imperative mood, under 72 characters, e.g. `feat(canvas): add pressure-sensitive pen`. Types: `feat`, `fix`, `docs`, `chore`, `build`, `refactor`, `test`, `perf`, `style`, `ci`.
- One logical change per commit. Before each, run `flutter analyze` and the tests of what changed, and `npm test` in `server/ai` when it changes.
- Push the branch. GitHub Actions (`.github/workflows/checks.yml`) runs every check and all the tests for each push, shared by several computers.
- Once all of them pass there, give the owner the branch's name and its link. A merge waits for nothing else: GitHub runs the checks once more on `main` after it, by itself.
- If `main` got something else since the branch was made, merge `main` into the branch and push that first, so what was checked is what `main` gets.
- The owner merges with a merge commit, which keeps the branch's commits together, and deletes the branch.
- Never squash, rebase or force-push history that's been pushed.

## Code layout and state management
MVVM, from Flutter's architecture guide. Each layer talks only to the one below it.
- `lib/ui/<feature>/widgets/`: screens and widgets. Layout only; logic goes in the view model.
- `lib/ui/<feature>/view_models/`: one `ChangeNotifier` per screen, created by a `ChangeNotifierProvider` in its route so it's disposed with the screen.
- `lib/ui/core/`: theme, shared widgets, and `WindowSize`, which picks the phone or tablet layout. Look here before building something: sheets open with `showSheet`, questions with `ask()`, and `EvenRow`, `ChoiceBar`, `NameField` and the margins in `window_size.dart` keep every page alike.
- `lib/data/repositories/`: the only code that touches the database or files. Returns models from `lib/domain/models/`.
- `lib/data/database/`: drift tables and the database. The tables of version 1 are settled: every change to them raises `schemaVersion` by one, with a step in `upgradeSteps` and the new tables in `test/data/database/schema/` (`safe_upgrade_test.dart` says how, and fails otherwise). Nobody may ever have to reinstall.
- `lib/config/dependencies.dart`: providers for the database and repositories. `lib/routing/`: `go_router` routes; one that the app's menu leads to is a `menuRoute`, so tablets show the menu beside it.
- Import `package:material_ui/material_ui.dart`, not `package:flutter/material.dart` (deprecated since Flutter 3.47).
- Tests mirror `lib/` under `test/`. Repositories and view models run against an in-memory drift database.
