# AGENTS.md: LockIn Z

Study app: a stylus note-taking canvas, PDF annotation, images dragged in from other apps, pasted, or inserted from files, then cropped or turned, a sticker collection, voice recording, and handwriting-to-text. Flutter; Android phones and tablets first (separate layouts), iOS later.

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
| Framework | Flutter 3.50.3 stable, Dart 3.14.3 (update this row when upgrading) |
| Backend | Only `server/ai`, a Cloudflare Worker on the free plan that holds the OpenAI key. Everything else runs on the device; optional sync goes to the user's own Google Drive |
| Canvas | Custom painter with stylus pressure and tilt, palm rejection; `perfect_freehand` for stroke outlines |
| Storage | SQLite via `drift`; PDFs and audio stay as files, the database stores their paths |
| PDF view | `pdfrx` |
| PDF export | Our own code on PDFium via `pdfium_dart` (`pdfium_flutter` on iOS) |
| Handwriting to text | `google_mlkit_digital_ink_recognition`, on-device, no math |
| Audio | `record` to record, `just_audio` to play |
| Web search | `webview_flutter` showing a search engine's website; no API |
| Study tools | OpenAI Chat Completions (gpt-4o-mini) through `server/ai`, whose address is built in from `AI_SERVER_URL`; `fsrs` for flashcard reviews |
| Sync and backup | Optional, user's own Google Drive: visible `LockIn Z` folder for PDFs and recordings (`drive.file`), hidden app folder for data (`drive.appdata`) |

## Commands
`flutter pub get` · `flutter analyze` · `flutter test` · `flutter run` · `dart run build_runner build -d` (drift code generation) · `npm test` in `server/ai`

## Saving tokens
- Read `docs/PLAN.md` first instead of scanning the repo.
- Skip generated and build files: `build/`, `.dart_tool/`, `android/.gradle/`, `ios/Pods/`, `*.g.dart`.
- Search for a symbol before opening a file, and read only the lines you need.
- Check work with `flutter analyze` and tests rather than re-reading code.
- Keep this file short. Status goes in `docs/PLAN.md` and reasons in `docs/DECISIONS.md`; update them when things change.

## Git workflow
- `main` stays stable. Never commit to it directly; every change goes through a branch and a pull request.
- Branch names: `<type>/<short-description>` in kebab-case, e.g. `feature/pen-drawing`, `fix/eraser-gaps`. Types: `feature`, `fix`, `chore`, `docs`, `refactor`, `test`.
- If a branch depends on another unmerged branch, branch from it and open its pull request against that branch.
- Commits follow Conventional Commits: `<type>(<optional scope>): <summary>`, imperative mood, under 72 characters, e.g. `feat(canvas): add pressure-sensitive pen`. Types: `feat`, `fix`, `docs`, `chore`, `build`, `refactor`, `test`, `perf`, `style`, `ci`.
- One logical change per commit. Run `flutter analyze` and `flutter test` before each commit.
- Merge pull requests with "Create a merge commit" so the small commits stay in history.
- Until the owner has tested them, finished branches are merged into `feature/images` (merge commits, in order) instead of `main`, and new branches stack on the newest one. Status: `docs/PLAN.md`.

## Code layout and state management
MVVM, from Flutter's architecture guide. Each layer talks only to the one below it.
- `lib/ui/<feature>/widgets/`: screens and widgets. Layout only; logic goes in the view model.
- `lib/ui/<feature>/view_models/`: one `ChangeNotifier` per screen, created by a `ChangeNotifierProvider` in its route so it's disposed with the screen.
- `lib/ui/core/`: theme, shared widgets, and `WindowSize`, which picks the phone or tablet layout.
- `lib/data/repositories/`: the only code that touches the database or files. Returns models from `lib/domain/models/`.
- `lib/data/database/`: drift tables and the database. Until the first release the schema stays at version 1 and changes in place (reinstall the app after a schema change). From the first release on, every change bumps `schemaVersion` and needs a migration tested with `dart run drift_dev make-migrations`.
- `lib/config/dependencies.dart`: providers for the database and repositories. `lib/routing/`: `go_router` routes.
- Import `package:material_ui/material_ui.dart`, not `package:flutter/material.dart` (deprecated since Flutter 3.47).
- Tests mirror `lib/` under `test/`. Repositories and view models run against an in-memory drift database.
