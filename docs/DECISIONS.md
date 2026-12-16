# Decisions

What was chosen and why, so it isn't researched again. Add a dated line when something changes.

- **2026-12-16 · Flutter.** Every part of the plan has a free option in Flutter, and one codebase covers iOS later. iOS builds need a Mac (or a cloud Mac) and the $99/yr Apple Developer account.
- **2026-12-16 · No backend.** Data lives on the device in SQLite, there are no accounts, and nothing is hosted, so it's free and works offline. Trade-off: no syncing between devices.
- **2026-12-16 · No Docker.** Phones can't run containers, and the app ships as an APK. Builds stay reproducible through `pubspec.lock` and the Flutter version pinned in AGENTS.md. Docker only becomes relevant if a server is added on a host that runs containers.
- **2026-12-16 · No paid APIs.** The Claude API was dropped. Handwriting to text stays on-device with ML Kit (no math). Study tools are on hold.
- **2026-12-16 · Export/import files instead of sync.** Notebooks move between devices as lossless `.lockinz` files. A future server would sync only small data (account, settings, flashcards), never PDFs or audio, so free storage isn't used up as users grow.
- **2026-12-16 · Big files go to the user's own Google Drive.** Notebooks, including their PDFs and recordings, back up to the user's Drive with their consent (`drive.file` scope only), never to our server. Storage costs us nothing and grows with users. A server, if ever added, holds only small data: account, settings including fonts, palettes, flashcards and review history.
- **2026-12-16 · No server for sync.** Small data (drawing data, settings, fonts, flashcards) also syncs through the user's Drive, in Google's hidden app folder (`drive.appdata`). The visible `Lock In Z` folder holds only files people recognize: PDFs, recordings and readable notes. This supersedes the server-for-small-data idea above.
- **2026-12-16 · User fonts.** Converted handwriting uses a font the user picks: free Google Fonts downloaded in the app, or their own .ttf/.otf files.
- **2026-12-16 · PDF export on PDFium (`pdfium_dart`, MIT).** We write the export code ourselves. Rejected: Syncfusion (closed source, free only under license conditions) and Paperlet (MIT and built on pdfrx, but two weeks old, with a paid Pro tier). `pdfrx`'s own API can't add content to pages.
- **2026-12-16 · SQLite via `drift`.** Runs inside the app with no server, offline and free. The data is relational (notebooks → pages → strokes → audio moments; cards → reviews), FTS5 gives full-text search, transactions protect saves, and it works on iOS. Rejected: MySQL/PostgreSQL (need a server), Firebase/Supabase (cloud, quotas), Isar (original project discontinued), Hive (key-value only).
- **2026-12-16 · Web search as an in-app WebView.** It shows the search engine's own website, so no API is needed. A custom results screen would need a search API, which has quotas and costs.
- **2026-12-16 · Repo.** SHA-1 git objects (GitHub doesn't support SHA-256). Proprietary "All rights reserved" license; GitHub's license setting is None.
