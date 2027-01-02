# Decisions

What was chosen and why, so it isn't researched again. Add a dated line when something changes.

- **2026-12-16 · Flutter.** Every part of the plan has a free option in Flutter, and one codebase covers iOS later. iOS builds need a Mac (or a cloud Mac) and the $99/yr Apple Developer account.
- **2026-12-16 · No backend.** Data lives on the device in SQLite, there are no accounts, and nothing is hosted, so it's free and works offline. Trade-off: no syncing between devices.
- **2026-12-16 · No Docker.** Phones can't run containers, and the app ships as an APK. Builds stay reproducible through `pubspec.lock` and the Flutter version pinned in AGENTS.md. Docker only becomes relevant if a server is added on a host that runs containers.
- **2026-12-16 · No paid APIs.** The Claude API was dropped. Handwriting to text stays on-device with ML Kit (no math). Study tools are on hold.
- **2026-12-16 · Export/import files instead of sync.** Notebooks move between devices as lossless `.lockinz` files. A future server would sync only small data (account, settings, flashcards), never PDFs or audio, so free storage isn't used up as users grow.
- **2026-12-16 · Big files go to the user's own Google Drive.** Notebooks, including their PDFs and recordings, back up to the user's Drive with their consent (`drive.file` scope only), never to our server. Storage costs us nothing and grows with users. A server, if ever added, holds only small data: account, settings including fonts, palettes, flashcards and review history.
- **2026-12-16 · No server for sync.** Small data (drawing data, settings, fonts, flashcards) also syncs through the user's Drive, in Google's hidden app folder (`drive.appdata`). The visible `LockIn Z` folder holds only files people recognize: PDFs, recordings and readable notes. This supersedes the server-for-small-data idea above.
- **2026-12-16 · User fonts.** Converted handwriting uses a font the user picks: free Google Fonts downloaded in the app, or their own .ttf/.otf files.
- **2026-12-16 · PDF export on PDFium (`pdfium_dart`, MIT).** We write the export code ourselves. Rejected: Syncfusion (closed source, free only under license conditions) and Paperlet (MIT and built on pdfrx, but two weeks old, with a paid Pro tier). `pdfrx`'s own API can't add content to pages.
- **2026-12-16 · SQLite via `drift`.** Runs inside the app with no server, offline and free. The data is relational (notebooks → pages → strokes → audio moments; cards → reviews), FTS5 gives full-text search, transactions protect saves, and it works on iOS. Rejected: MySQL/PostgreSQL (need a server), Firebase/Supabase (cloud, quotas), Isar (original project discontinued), Hive (key-value only).
- **2026-12-16 · Web search as an in-app WebView.** It shows the search engine's own website, so no API is needed. A custom results screen would need a search API, which has quotas and costs.
- **2026-12-16 · Repo.** SHA-1 git objects (GitHub doesn't support SHA-256). Proprietary "All rights reserved" license; GitHub's license setting is None.
- **2026-12-16 · MVVM with Provider.** Code follows Flutter's official architecture guide: widgets, `ChangeNotifier` view models, repositories. `provider` supplies them and `go_router` handles navigation. It's the official recommendation, needs no code generation, and maps onto Laravel's controller, service and model split. Rejected: Riverpod (more concepts, best with code generation), Bloc (more boilerplate), GetX (mixes concerns, uneven maintenance).
- **2026-12-16 · Generated code is committed.** drift's `*.g.dart` files are in git, so a fresh clone runs without `build_runner`. `.gitattributes` marks them as generated, so GitHub collapses them in pull requests.
- **2026-12-16 · Schema changes in place until release.** Nothing is published and no one has data yet, so the database schema stays at version 1 and tables change directly; testers reinstall after a schema change. From the first release on, each change bumps the version and ships with a tested migration.
- **2026-12-16 · Ink outlines with `perfect_freehand` (MIT, pure Dart).** It turns pen points and pressure into a smooth outline, which a custom painter fills. Strokes stay as vector points in page coordinates, so they stay sharp at any zoom and can be split by the partial eraser.
- **2026-12-17 · Icons from `lucide_icons_flutter` (MIT; the Lucide icons are ISC).** Replaces `material_symbols_icons`, whose pen, pencil and highlighter looked almost the same. These look like other note apps' tools: a fountain pen nib, a pencil, a block eraser, a rope lasso. Player controls, stop, stars and radio buttons use Flutter's built-in Material icons, the same as in music apps. Release builds keep only the icons the app uses.
- **2026-12-18 · Release builds don't shrink Android code.** R8 broke ML Kit: the app crashed as it opened, and again as a language downloaded, only in release builds. Rules to keep code fixed the first crash and not the second. Not shrinking adds about 6 MB. Try new Android libraries in a release build too. Changed on 2026-12-30: they do now, see the end of this file.
- **2026-12-18 · A shape is a single line, even with branches.** Saving shapes as several strokes would need groups, so that the lasso and eraser treat them as one, and a new file format. Only shapes whose parts touch can be drawn this way.
- **2026-12-17 · Fonts come from Google Fonts' public `css2` address, not the `google_fonts` package.** The package adds a list of every font to the app and hides the files, which PDF export needs. The address needs no key and is asked only for a font's name.
- **2026-12-17 · Noto Sans comes with the app (OFL; its license is in `assets/fonts`).** Text needs a font whose file the app has, to put in PDFs. Phones' own fonts can't be read on iOS.
- **2026-12-17 · The database may gain tables and columns without a reinstall.** `beforeOpen` adds what's missing, as testers have notes now. The version still stays at 1 until the release.
- **2026-12-17 · Neat shapes are recognized by our own code, with simple geometry.** No package or model: a line is checked against its ends, a loop against the ellipse with its area and spread, and against its corners. Works offline and is easy to tune. ML Kit's shape recognition was not needed.
- **2026-12-17 · Straight pencil and highlighter strokes, and tape, are new kinds of ink, not new columns.** Ink kinds are stored by name, so the database didn't change and the app needn't be reinstalled.
- **2026-12-17 · Tape that's been tapped covers again when the notebook is reopened.** It's for testing yourself, so hidden is the right start, and nothing extra is saved.
- **2026-12-16 · Files picked with `file_selector` (BSD, Flutter team).** Supports Android and iOS. Rejected: `file_picker`, which brings in `dbus` (MPL-2.0) for Linux.
- **2026-12-21 · On Android, picked files are copied by our own code.** `file_selector`'s Android side reads each picked file whole into memory and sends it to Dart, so a 94 MB backup closed the app on a 3 GB phone ([flutter/flutter#141002](https://github.com/flutter/flutter/issues/141002), open since 2024). `android_file_picker.dart` takes its place there: `MainActivity.kt` opens the same system picker and copies the files in small pieces. The package's functions and its iOS side are still used.
- **2026-12-16 · Our own PDF page layer on `pdfrx`.** pdfrx's page widget redraws the whole page at every zoom step. Ours draws the whole page once, at most 4 million pixels, then the part in view at full resolution when the view settles, so text stays sharp at any zoom without huge images.
- **2026-12-16 · Export runs on pdfrx's PDFium worker.** PDFium isn't thread-safe, and pdfrx's `compute` runs our code between pdfrx's own calls. Imported pages are copied whole, so their text stays text; ink is added as vector paths, not images.
- **2026-12-16 · Sharing exports with `share_plus` (BSD).** The system share sheet sends the PDF to other apps and also saves it to Files or Drive. `file_selector` can't ask where to save on Android.
- **2026-12-16 · Recording with `record` (BSD-3).** It records AAC on Android and iOS, and can stream the encoded frames instead of writing a file itself.
- **2026-12-16 · Recordings written as AAC frames, then repacked as M4A.** An M4A file is only playable once its index is written at the end, so a recording cut off by a crash or a dead battery would be lost. AAC frames with ADTS headers stay playable up to the last frame written, but players can only estimate where a moment is in them, which could put tap-to-replay seconds off in a long lecture. So the app streams frames into a `.aac` file and, when recording stops (or the next time the notebook opens after a crash), repacks them as `.m4a` with its own code (`m4a_packer.dart`, checked against ffmpeg: the decoded audio is identical).
- **2026-12-16 · Our own Android foreground service for background recording.** Android silences the microphone of apps in the background, and `record` has no service of its own. `RecordingService.kt` is started with `startService` while the app is on screen and moves itself to the foreground; `startForegroundService` would crash the app if the service had to stop before showing its notification. iOS uses the `audio` background mode instead.
- **2026-12-16 · Ink matched to recordings by time.** Strokes already store when they were drawn, so no link is saved: a stroke started t after a recording began plays from t. Erased pieces and moved ink keep their times.
- **2026-12-16 · Playback with `just_audio` (MIT) and `audio_session` (MIT).** It plays M4A on Android and iOS, seeks precisely, and changes speed without changing pitch. `audio_session` sets the app up for spoken audio each time a recording opens: other apps pause while it plays, it pauses for spoken prompts instead of getting quieter, and on iOS it plays with the silent switch on, which also undoes the recording setup `record` leaves behind.
- **2026-12-16 · Tap to replay fades only the recording's own ink.** Ink written before or after a recording (later annotations, say) isn't part of it, so it stays as it is while the recording plays; only ink written during it and not yet reached is faded. Tapping ink plays from 2 seconds before it was written, since notes usually follow what's said. Each page repaints only when playback passes one of its strokes.
- **2026-12-16 · Recording never pauses by itself.** By default `record` pauses when another sound takes the audio focus or the microphone goes away, then waits for the app to resume; on Android that includes calls, notification sounds and videos in other apps, so a lecture could stop being recorded at the first ping. The app records straight through instead (`AudioInterruptionMode.none`) and moves to the phone's microphone when a headset's goes away (`AudioRouteChangeMode.follow`), so the audio has no gaps and stays matched to the ink by time.
- **2026-12-16 · No tap-to-replay; recordings can pause.** The owner chose plain recordings over linking ink to the audio, so tap-to-replay was taken out. Without that link a pause has nothing to keep in step, so recordings can be paused and resumed, and the pen keeps writing while a recording plays. This supersedes "Ink matched to recordings by time" and "Tap to replay fades only the recording's own ink" above. Recording still never pauses by itself; only the user pauses it.
- **2026-12-16 · Notebook files are ZIP archives of JSON and the original files (`archive`, MIT).** JSON is easy to read and to version. Ink keeps the database's own point format, in base64, so nothing is rounded. PDFs and recordings are stored byte for byte without compressing them again, since they're compressed already. `minReaderVersion` lets a later app write files that older apps can still open when a change doesn't break them. Files are shared as `application/zip`.
- **2026-12-16 · Files from other apps arrive through our own code in `MainActivity.kt`.** About a hundred lines take a file that's opened or shared with the app and copy it into the app's cache; a plugin would add more than the app needs. The activity runs as `singleTask`, so a file opened from Files or Gmail reaches the copy of the app that's running instead of starting a second one, and Flutter's deep linking is off, so opened files don't become routes. Android has no type for `.lockinz` files, so the app offers to open ZIP and unknown files and checks what it gets.
- **2026-12-16 · A backup is a notebook file with every notebook, plus the settings that belong to the user.** One format means one way in: opening a backup is opening a notebook file. Settings that depend on the device, like drawing with a finger, stay out. Imports go one notebook at a time inside one database transaction, so a big backup needn't fit in a phone's memory and a damaged one changes nothing.
- **2026-12-16 · Google sign-in with `google_sign_in` (BSD) and Drive through `googleapis` (BSD).** Both are from Google and support iOS. google_sign_in 7 signs in through Android's Credential Manager and asks for Drive access separately; `extension_google_sign_in_as_googleapis_auth` (BSD) hands that access to `googleapis`. The app's Google client ID is given when building (`--dart-define`), so the public repo doesn't point at a Google Cloud project. Setup: `docs/GOOGLE_DRIVE.md`.
- **2026-12-16 · Wi-Fi check in `MainActivity.kt` instead of `connectivity_plus`.** connectivity_plus brings in `nm` (MPL-2.0) for Linux, and the app needs one answer only: whether the network is unmetered. A few lines of Kotlin ask Android's `ConnectivityManager`. Unmetered covers Wi-Fi and Ethernet, but not hotspots Android knows are metered.
- **2026-12-16 · Drive backup goes notebook by notebook.** The hidden `backup.json` lists each notebook with its Drive file IDs and when it last changed, so a backup uploads only what changed. A phone removes from Drive only notebooks it backed up itself and has since deleted, and doesn't overwrite a notebook another phone changed later, so two phones on one account don't erase each other's work. Like notebook files, `backup.json` carries a format version, and an older app asks to be updated.
- **2026-12-17 · Images are objects on the page, under the ink.** As in other note apps, an image has its own place and size on a page, so it can be moved and resized. It's drawn above the paper or PDF page and below all ink, so writing on it always shows and the eraser can't damage it.
- **2026-12-17 · Image files are kept like PDFs.** Each image is saved once as a file named by its ID, and pages point to it. PNG and JPEG files keep their exact bytes, so nothing loses quality and see-through parts stay; other formats (WebP, HEIC, GIF) become PNG through Flutter's own decoder. PNG images are kept at most about 16 megapixels, made smaller if bigger, so drawing or exporting one can't run out of memory; JPEG photos stay whole, since the device decodes them smaller and PDFs take them as they are. A file stays until the notebook is next opened after its last use, so undo can bring an image back.
- **2026-12-17 · Images drawn from a memory-capped cache.** Each picture is decoded once, at most about 4 million pixels, and kept while it's drawn. Past 256 MB the ones not drawn for a while are freed, since a phone can't hold many full-size photos.
- **2026-12-17 · Images are selected with the lasso.** Tapping an image with the pen to select it would clash with writing on it, and a finger tap with palm rejection. The lasso selects images it mostly goes around (at least half of a grid of spots over the image), and a tap with the lasso selects the image under it. A new image starts selected, and whatever the tool, the pen or a finger moves what's selected, so a dropped image can be put in place at once.
- **2026-12-17 · Images dropped from other apps arrive through our own code in `MainActivity.kt`.** Flutter has no drag and drop between apps on Android, and a plugin would bring far more than one drop target needs. About eighty lines listen for drags over the app: while a notebook is open, a drag holding an image is accepted; on the drop the app asks Android for permission to read it, copies it into its cache and tells Flutter where it was let go. iOS needs its own code later.
- **2026-12-17 · Pictures turn about their middle; the selection frame stands straight.** As in other note apps, a round handle above the selection turns it, and it snaps to quarter turns within about 4 degrees, so photos of sideways pages are easy to stand up; a "Turn right" button does exact quarter turns for small selections and phones. An image keeps its unturned frame and an angle (`rotation`, from 0 up to a full turn, quarter turns exact), so moving, resizing, cropping and undo work as before and the angle is one more number in notebook files, backups and stickers (still format version 2, which isn't released yet). Ink turns with the selection by moving its points, so strokes stay strokes. After a turn the frame is the straight box around what's selected, instead of a turned frame, which keeps resizing and moving simple; while dragging, the frame turns along to show the angle.
- **2026-12-17 · Backups add stickers; they never replace or double them.** A sticker never changes once saved, so its ID says which it is: restoring a backup file or a Drive backup adds the stickers whose IDs aren't here and leaves the others, whatever was picked for the notebooks. In Drive, each phone keeps the stickers the others backed up and takes out only those deleted on itself since its last backup, as with notebooks. The format stays version 2, which isn't released yet: an app that doesn't know stickers just leaves them out.
- **2026-12-17 · Stickers belong to the app, and a sticker put on a page becomes plain ink and images.** As in other note apps, the collection is shared by all notebooks, so it lives in its own tables (`stickers`, `sticker_strokes`, `sticker_images`) with its own picture files, and deleting a notebook leaves it. Putting a sticker in copies it onto the page as new strokes and images, not as a link, so it can be edited, exported, backed up and moved like any ink, and deleting the sticker later changes no page. The notebook keeps one file for each sticker picture: its ID is made from the notebook's and the picture's IDs (a name-based UUID), so the same sticker put in fifty times takes the space of one picture, on any device.
- **2026-12-17 · Cropping hides part of a picture; exports leave it out.** As in other note apps, an image stores the part of its picture it shows (four shares of the whole, `crop` in notebook files), and its file stays whole, so a crop can be undone or widened any time, and notebook files and backups carry the whole picture. Exported PDFs get only the part shown, cut out of the pixels and without the photo's EXIF details, so what was cropped off, such as a name on a screenshot, can't be found in a shared PDF. Cropped JPEG photos are saved again at quality 92 for that; uncropped ones still go in untouched.
- **2026-12-17 · Pasted pictures come through our own code in `MainActivity.kt`.** Flutter's clipboard holds only text, and clipboard plugins that read pictures either skip Android or bring a large native library. About forty lines ask Android whether the clipboard holds a picture, without reading it, and only then copy it into the app's cache, as for drops. iOS needs its own code later.
- **2026-12-17 · Images travel in notebook files and Drive backups, as format version 2.** Each image also carries its crop. An app that knows only version 1 would open such a file but quietly leave the images out, so version 2 asks it to update instead; version 1 files and backups still open. Only images on pages go, not deleted ones kept for undo. In Drive they're in a visible `Images` folder in the notebook's folder, uploaded once like PDFs, since kept image files never change.
- **2026-12-17 · Images go into exported PDFs as they're kept.** JPEG files are copied into the PDF as they are, with no quality lost, turned by the photo's rotation tag (PDFs ignore it). PNG files are decoded with `image` (MIT, pure Dart, already in the app through pdfrx) and added as pixels, so see-through parts stay see-through. Flutter's own decoders can't run on the export's isolate.
- **2026-12-17 · The app is called LockIn Z.** The owner renamed it from "Lock In Z". The new name shows on the home screen, in the app, in new backup files (`LockIn Z backup <date>.lockinz`) and on the Drive folder made for new backups. A Drive folder made under the old name keeps it and still works, because the app finds its folder by ID. The package name (`io.github.qwerty7605.lockin_z`) and `.lockinz` files are unchanged.
- **2026-12-17 · A hand button in the tool bar switches one finger between drawing and scrolling.** The setting was only in the editor's menu, where the owner couldn't find it. Until a pen has been used, the hand acts like one more tool: picking a tool puts it away, because only a finger could use that tool. After that the two are separate, since fingers scroll while the pen writes. Phones have no room for nine full-size buttons, so theirs share the width (38 dp or more each) instead of hiding the color button past the edge.
- **2026-12-17 · The app asks before using someone's Google Drive, once, the first time it opens.** The owner wants people to know why it's useful and what happens before they agree; only then does Google's own sign-in open. "Not now" is the end of it: the app doesn't ask again, and the same page stays in the menu. It asks only in builds that can sign in to Google, because agreeing in one that can't would lead nowhere.
- **2026-12-17 · A recording that gets no sound says so.** The owner recorded during a Messenger call and got silence: during a call [Android gives the microphone to the call only](https://developer.android.com/media/platform/sharing-audio-input), and ordinary apps can't change that. The app can't record then, but it must not look as if it does. Once a second it asks `record` how loud the last moment was; three moments in a row with no sound at all (not just quiet, as any microphone has some noise) mean the recording gets nothing. Whether a call is on comes from Android's audio mode. Recording goes on, since the sound returns when the call ends.
- **2026-12-17 · The folder on the phone holds copies, not the app's own files.** The owner wants people to find their files on the phone, also without Drive. But in Documents, people and other apps can change or delete anything, and once the app is installed again Android no longer lets it open what it left there. So the app keeps using its private files, and the folder gets copies, at the cost of keeping them twice (a recorded hour is about 29 MB). Where the copies are is kept in the settings, one entry for each notebook. A `.nomedia` file keeps lectures out of music players and pictures out of the gallery. Not chosen: letting the user pick a folder, one more question before anything works, and Android's "All files access", which Google Play only lets apps like file managers ask for.
- **2026-12-17 · The app asks for its permissions on one page, the first time it opens.** Asking only when a feature is first used is the usual advice, but the owner expects an app to say up front what it uses, as others do. The page explains each one in a sentence before Android asks, and comes before the Google Drive question. It shows until the user has tapped Continue.
- **2026-12-18 · Web search finds held pictures and selected text with a script in the page.** The web view can't tell the app what a finger holds, so a small script added to every page reports the picture under a held finger and says when text is selected. It also stops Android's own menu and drag for pictures, whose drag would take the finger away from the app. The app downloads the picture itself; pictures that exist only inside the page are read out by the script.
- **2026-12-18 · Web search doesn't open PDFs, downloads or other apps.** Android's web view can't show PDFs or save downloads by itself. Web search says what it didn't open and offers to copy the link for the phone's browser. Links to other apps are refused, so a web page can't open apps by itself.
- **2026-12-19 · Web search ignores Android's "page finished" for links it refused.** Android reports a refused link as a finished page, which would show its address over the page still on screen.
- **2026-12-19 · Study tools use OpenAI.** The owner picked gpt-4o-mini ($0.15 per million tokens read, $0.60 written) and already has credit. Requests use OpenAI's Chat Completions with plain `http`, asking for JSON in a fixed shape (`json_schema`, strict), so answers are checked, not guessed at. The app counts tokens itself from each answer, failed ones too, so the owner can watch use; OpenAI's usage page stays the exact record.
- **2026-12-19 · The developer's OpenAI key sits on a small server, not in the app.** First users pasted their own key; the owner wants to offer the service instead, with one key for everyone. A key inside the app can be pulled out of the APK in minutes and spent by anyone, so `server/ai`, a Cloudflare Worker, holds it and passes the app's requests on. Cloudflare's free plan (100,000 requests a day, no card) covers the expected users. The Worker passes only chat requests for allowed models (`MODELS`), with only the app's fields. Its address is built into the app from `AI_SERVER_URL` in `~/.config/lockin/ai.json`, out of the public repo, so bots scanning GitHub don't find it; the app itself still contains it. No usage limits for now, at the owner's wish while testing; an OpenAI budget limit caps spending. Not chosen: Firebase Functions, which needs the paid Blaze plan.
- **2026-12-19 · The AI reads text, not pictures.** It gets each page's PDF text (pdfrx), typed text, and handwriting turned into text on the phone with ML Kit, so no picture is sent and requests stay cheap. Drawings and images are left out. Notes longer than 300,000 characters are cut short, with a message.
- **2026-12-19 · Flashcard reviews are scheduled by FSRS with `fsrs` (MIT).** It's an open scheduler that well-known flashcard apps use too, aiming for 90% remembered. Its random spreading of due dates is off, so a card comes back when its button said.
- **2026-12-19 · Quiz choices are shuffled by the app.** Models tend to put the right answer in the same place, so the app mixes the choices and keeps where the right one went.
- **2026-12-19 · Study material travels with its notebook, as format version 5.** Summaries, flashcards (with their review schedule) and quizzes are in notebook files and Drive backups, so moving to a new phone keeps them; changing them marks the notebook changed so backups take them. Older apps are asked to update, since they'd lose them.
- **2026-12-19 · Android's own backup of the app's data is off** (`android:allowBackup="false"`, the owner's choice). Android copies each app's data to the user's Google account about once a night, but only up to 25 MB. Past that it stops without a word, and a reinstall puts its last copy back before the app first opens. That copy would usually be old, and it would muddle the app's own Drive restore. Checked on the Android 16 emulator: with the old build, a notebook came back by itself after a reinstall; with the new one, the app starts empty and Android answers "Backup is not allowed". Notebooks move with the app's Drive backup and backup files. Copying straight to a new phone during its setup may still bring the data on Android 12 and later, depending on the phone's maker; that copy is current, so it's left alone.
- **2026-12-19 · Git: branches are merged locally into `develop`, without pull requests.** There's one developer, so a pull request would only be reviewed by its author (the owner's call). Each change gets a branch from `develop`. Once `flutter analyze`, `flutter test` and GitHub Actions pass, the branch is merged with `git merge --no-ff`, which keeps its commits together behind one merge commit, and then deleted. GitHub Actions is free for public repositories. `develop` was called `feature/images` until 2026-12-19, after the first part it held. The 75 branches merged by then were deleted; their commits stay in the history, and the merge commits name them.
- **2026-12-27 · Version 1 of the database is settled before the release.** It replaces "in place until release": testers have real notes by now, and the first change after the release shouldn't be the first time an update of the tables is tried. Not drift's `make-migrations`: it generates a class for every version, and our plain SQL file per version, opened with today's app in a test, checks the same with less code.
- **2026-12-30 · All the tests run on GitHub before a merge, no longer on the laptop before each commit** (the owner's choice). With over 3,000 of them, every commit took the laptop 8 to 16 minutes, and GitHub 16 more. Now the laptop runs `flutter analyze` and the tests of what changed, and GitHub runs all of them for every push, on six computers side by side with a share of the test files each (`tool/test_part.py`). The libraries it builds for them, the sound engine above all, are kept between runs, as building them took longer than a share of the tests. Not Flutter's own `--total-shards`: with it every computer loads all the test files first, which alone takes four minutes. The price: when a change breaks something elsewhere, that shows a few minutes later, though still before the merge.
- **2026-12-31 · Git: `main` and a branch for each change, which the owner merges on GitHub** (their choice). It replaces `develop` and merging on the laptop. With `develop`, the same work was checked three times: on its branch, in `develop` and in `main`. Now one full run on the branch is what a merge waits for; the pull request that GitHub's website merges with shows that run and starts none of its own. GitHub's run on `main` after it stays: it costs nothing, nobody waits for it, and it keeps the built libraries that new branches start with.

## Colors (2026-12-18)
The owner picked Soft Lilac (#C8B0D4) and Blush Petal (#F8CBDC). Both are too pale for text, so `AppTheme` uses them for large calm areas (containers, notebook covers, the picked chip, the new-notebook button) and deeper shades of the same hues for text and buttons (lilac #6E4F80, blush #8E4A63), which read at better than 4.5:1 on the light background.

2026-12-19: the owner found the app too dark (it followed the phone's dark mode) and asked for a light app with a lot of white. It's now always light, even in dark mode, and the dark theme is gone. The background is pure white; about 60% of the screen is white, 30% the pastels (cards, chips, covers, the area around pages) and 10% the deep plum of buttons. Sage green (#2F6B55 on #D3EFE2), across the color wheel from lilac and pink, marks right answers. Android's start-up screen is white too.

## App icon (2026-12-19)
The icon is the owner's drawing (`assets/icon/app_icon_source.jpeg`): a rounded tile on a dark frame, the way iPhone icons look. Phones cut icons to their own shape, so `tool/make_app_icon.py` takes the tile out of its frame and fills its corners, and `flutter_launcher_icons` (MIT, run only on the computer) makes every size for Android and iOS.
- The tile fills the part of Android's adaptive icon that shows. Rounded-square launchers (Xiaomi, Samsung, Oppo, Vivo, and iPhones) show it whole; Pixel's circles trim the tips of "LockIn-Z" and the crown. Shrinking it to fit circles left a blurred band around it on every other phone, which looked worse.
- Android 12 and later show the icon cut to a circle while the app starts. They get their own version instead (`splash_icon`, set in `values-v31/styles.xml`): the whole rounded tile, small enough to fit the circle, on white.
- `flutter_launcher_icons` 0.14.4 also rewrites an unrelated Xcode setting (`ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS`) to `AppIcon`; that change is undone after each run.

## Folders (2026-12-20)
Folders, which folder each notebook is in, pins and the sort order are one `library` setting (JSON), not new tables. Backups and notebook files already carry the user's settings, so folders travel with them with no new file format, and older versions of the app simply ignore it. A notebook whose folder is gone shows on the home screen; folders whose parent is gone, or that would end up inside themselves, are moved there too. Restoring a backup merges its folders with the ones here.

## Version history (2026-12-20)
A version is the notebook as notebook files hold it (`NotebookData`), gzipped, in a `notebook_versions` table, so saving and bringing back reuse code that's already tested, and an old version reads like an old notebook file. The table isn't tied to `notebooks` by a foreign key, because bringing a version back deleted and re-added the notebook (until 2026-12-23, when versions began to share pages; see above); `NotebookRepository.deleteNotebook` deletes its versions. PDFs, images and recordings aren't copied: each version lists the IDs of those it shows, and the cleanups keep those files while a version does (`kept_files.dart`). Versions stay on the device and aren't in backups or notebook files, which would grow many times over.

## Undo after closing the app (2026-12-20)
The steps are saved as gzipped JSON in an `undo_histories` table, one row per notebook, tied to the notebook by a foreign key: anything that replaces the notebook (bringing back a version, importing a file over it, restoring a backup) deletes the row with it, so old steps can't be applied to different pages. Opening version history saves the steps first, for the same reason. Steps on pages that are gone are left out when they load. They're saved through the editor's write queue, after the changes they undo, and stay on the device like versions.

## Saved sizes and kinds of ink (2026-12-20)
Saved sizes and the picked kind of ink are part of the tool settings (`ToolPreferences`), so they're remembered and go in backups like the rest. The new kinds are new `StrokeTool` values, so each stroke keeps the look it was drawn with; apps from before can't read them, so notebook files and backups went to format 6. A calligraphy pen's width comes from the stroke's direction against a 45° nib: the outline code turns each point's direction into the "pressure" `perfect_freehand` already widens by, so no new drawing code was needed. The look is our own, not copied from another app.

## Recently deleted (2026-12-20)
A notebook in the bin stays in its tables with a row in `binned_notebooks`, so nothing about it changes and restoring is one delete; the list leaves binned notebooks out. Its folder and pin stay in the library, so it comes back where it was. Backups still carry it until it's deleted for good. A confirmation dialog was dropped for an Undo button, since a delete can now be undone.

## Study timer (2026-12-20)
The timer is a setting (`study_timer`) holding its end time, not a running clock, so it's right after the app closes and on every screen at once. Each screen showing it has its own view model; when a part ends, they all try to move it on in one database transaction, and only the one whose change moved it tells the user. Focus time is kept per day on the device, for 800 days since the study time chart (2026-12-20) shows whole years.

## Planner and reminders (2026-12-20)
Looked at how planners do it (MyStudyLife's timetable, exams and deadlines; calendar apps' month view with a day list) and kept what fits a study app: a month calendar, a day list, and a "Coming up" list of deadlines, with entries made by kind so the colors mean something. Reminders use `flutter_local_notifications` (BSD-3, iOS too), scheduled by the moment in UTC, so no time-zone package or database is needed. Exact times need the phone's "Alarms & reminders" permission, which Android 14 turns off by default; without it reminders are inexact (a few minutes late), and the planner offers to turn it on. `USE_EXACT_ALARM` was left out, since Play only allows it for calendar and alarm apps. Weekly entries get their next eight weeks of reminders, at most 120 at once, set again whenever the planner opens or changes. Planner entries aren't in notebook files or Drive backups yet.

## Search inside notes (2026-12-20)
Everything stays on the phone: handwriting is read with the same on-device ML Kit as Writing to text, PDF text comes from pdfrx, so searching costs nothing and works offline. Reading handwriting takes a moment per page, so each page's words are kept in a `page_words` table with the page's `updatedAt`, and only pages edited since are read again when search opens. Matching is a plain case-insensitive "contains" (SQLite `LIKE`, with `%` and `_` escaped) rather than SQLite's full-text search: notebooks hold at most a few thousand pages, where that's fast enough, and it finds parts of words too. Results show the first match on each page, at most 100 pages.

## Labels and covers (2026-12-20)
Labels and cover looks live in the `library` setting beside folders and pins, so they need no table and travel with it. Cover pictures are copied, shrunk to 1080 pixels on the long side as JPEG (720 until they could be brought closer, 2026-12-29), into their own `covers` folder rather than the notebook's images, whose clean-up deletes pictures no page shows. Unused cover pictures are deleted when the list opens.

## What backups hold (2026-12-20)
The planner, the focus log and cover pictures (base64 JPEGs, at most 1080 pixels) ride in the backed-up settings, so Drive backups and backup files carry them with no new files. Version history doesn't: each notebook keeps up to 60 gzipped copies, and the pictures and recordings old copies show may no longer be in the notebook, so backing it up would multiply the backup's size and still not restore it whole.

## Study with friends (2026-12-20)
The owner picked a name plus a 4-digit number, with requests that must be accepted, over a code alone or Google sign-in: easy to say out loud, and strangers can't add you. It lives in the AI server's Worker, so the app needs no new address, in one SQLite-backed Durable Object (free plan, no account IDs in `wrangler.toml`, unlike D1 or KV). Joining gives a random token the server keeps only as a SHA-256; there are no passwords or emails. Only the name, whether the study timer's focus is running (as the time it ends, so it stops showing by itself), and focus totals are shared, and only with accepted friends. Limits: 200 friends and requests each, 20 new names a day from one network address. The token isn't in backups, as backup files can be shared.

## A day's page is made when it's opened (2026-12-22)
The owner asked for a tap on a day to open a part of its own, with its to-do list and notes. Making every day's page at the start puts about 365 mostly empty pages in the book, so a day gets its page the first time it's opened, in date order after its week, and the old switch stays for those who want them all. Extra notes for a day are a kind of their own (`dayNotes`) rather than plain pages, so they stay with their day and know its date: the month tab lights up and the calendar button plans on that day. Kinds are stored by name and only added at the end; an older copy of the app shows a `dayNotes` page as a plain page.

## The timer widget's button runs without the app (2026-12-22)
The study timer widget's button starts or pauses the timer without opening the app: `home_widget` runs a Dart function in a background Flutter engine, which opens the database file itself, as drift can't share one connection across engines. So each connection waits up to 5 seconds for the other to finish writing (`busy_timeout`), and the app reads its settings again when it comes back to the front. The widget counts down with Android's own `Chronometer` and moves on to the next part from the end times the app gives it, redrawn by an alarm at each end (exact when the phone allows it), so it's right with the app closed. The exam countdown gets the exams' dates and counts the days itself each day.

## Alarms are rung by the app's own code (2026-12-24)
The owner wanted classes to ring like the phone's alarms with the app closed. Google Calendar only shows notifications. Setting them in the phone's Clock app can't be undone or changed by another app, and they'd ring on days without class too. `flutter_local_notifications` can show an alarm, but its full-screen page could only be the app itself, which would open people's notes over the lock screen; its buttons need the app started in the background; and nothing says that one was missed. So `Alarms.kt` does it with Android's own parts and no package:
- `AlarmManager.setAlarmClock` wakes the app on the minute, also when the phone saves battery. It needs "Alarms & reminders" to be allowed; without it, alarms come a few minutes late. `USE_EXACT_ALARM` stays out, as Play only allows it for calendar and alarm apps.
- `AlarmService` plays the sound for as long as it rings, up to 3 minutes (2026-12-26). First the notification rang by itself (`FLAG_INSISTENT`), without a service. But on HyperOS a notification's alarm sound is silent in silent mode, while one an app plays itself is heard, and pulling down the notifications silenced it on every phone. A foreground service may only start from the background for an alarm set to the minute, so without "Alarms & reminders" the notification still rings by itself. Its type is `systemExempted`, which Android allows apps that set exact alarms. `mediaPlayback` is meant for music and videos.
- `AlarmActivity` shows it on a locked phone. It has only the alarm, Stop and Snooze, and opens nothing else. When the phone hides what notifications say while it's locked, so does this page.
- The list of alarms is kept where it can be read before the first unlock after a restart, so classes' names and times are in that place too, protected by the phone but not by the PIN.
- The sound is checked before it's used. On a phone whose copy of its alarm sound is empty (the emulator's was), the default would ring without a sound.

An alarm that would ring in the middle of another class or an exam is a normal reminder, as an hour before the second class is often during the first. Whoever wants those to ring too turns on "Ring during classes too". Alarms ring for each class from the same planner entries as reminders, so days without class, changed times and backups need nothing of their own. Phones that stop closed apps (Xiaomi, Redmi, POCO and others) forget their alarms too, and no app can prevent that: the app notices when it's opened next, and says which settings help.

## Reminders ring unless they're told not to (2026-12-26)
Ringing was a switch on each entry, off at first. The owner, who had asked for alarms, set reminders and waited for them to ring: a switch in a long form isn't seen, and a reminder nobody hears is no use. So everything with a time rings, and one switch in Alarms turns that around for new entries. The same goes for reminders made before, once, at the first start after the update: asking about them would have been one more thing to miss.

An all-day entry's reminder is kept as minutes before the day's midnight, as it always was, so nothing changes in the database or in backups: 8:00 AM on the day itself is 480 minutes after it, or -480. Reminders from before, at midnight sharp, are read as 8:00 AM, since nobody wants to be woken at midnight; a midnight picked on purpose is kept as a minute past.

## Flashcard reminders are set two weeks ahead (2026-12-27)
A notification shows the words it was given when it was set, so it can't count the cards that are due when it comes. Having the phone wake the app every day to count them would need work in the background, which battery savers stop. It isn't needed: cards come due by the clock alone, so the next days' numbers are known. The app sets the next 14 and sets them again after every review. After 14 days without the app they stop, as a number that only grows is what makes people turn an app's notifications off.

It's a plain notification, so it doesn't need "Alarms & reminders". Without that, Android 12 and later may bring a notification up to an hour late (on a test phone with nothing else to do, it took the whole hour); the app said "a few minutes" before. The switch says so, with a button to allow exact times, and the reminders are set again once they're allowed. There's one a day at most, at a time the user picks. It's off at first: the study tools work without it, and nobody asked to be notified.

`MainActivity` takes out everything other apps put in the message that opens the app, and with it what `flutter_local_notifications` puts there to say which reminder was tapped. `OpenedReminder.kt` reads that one value from the copy it keeps, and Flutter only goes to places it knows (`ReminderPlace`), so all another app can do is open the flashcards, or the planner on some day.

Reviewing the cards of all notebooks in one go shares its code with a notebook's own review (`CardReview`). Both follow the database: a card reviewed on one screen leaves the review on the other.

## The study timer's sounds are made by the app (2026-12-22)
The alarm and calm sounds are made in Dart from filtered noise and tones, so they're the app's own and cost nothing. Android plays a notification's sound only from a file in the app, so `tool/make_timer_sounds.dart` writes each alarm to `android/app/src/main/res/raw`, and a test checks the files still match. Android fixes a notification channel's sound once it's used, so each alarm has its own channel, made the first time it rings. Calm sounds are made when picked, off the screen's thread, and loop every 12 seconds. They play only while the app is open: playing in the background needs a foreground service with its own notification, which can come later if wanted. The focus view keeps the screen on with Android's window flag through `MainActivity.kt`, one line, rather than a plugin.

## The user's own sounds beside them (2026-12-31)
- **Played by `just_audio`, the phone's own player**, not by SoLoud like the app's sounds: it knows M4A, which voice recorders make, and reads a long file bit by bit instead of holding it in the memory. It has no fading, so the app turns its volume up and down in small steps.
- **It plays beside other apps' sounds and doesn't pause them**, as the app's own calm sounds do.
- **Quiet when headphones come off**, as Android and Apple ask of apps that play music: everyone around would hear it otherwise. It stays quiet when the user leaves the app and comes back, until they tap the sound or focus starts anew. `Headphones.kt` listens for it ourselves, because `audio_session` only hears of it while it has the phone's sound to itself, which would pause what other apps play.
- **The files stay on the device.** Nothing else about the timer but the time studied is in the backups, and a few songs would make a backup many times bigger.

## One accent color on plain grays, light and dark (2026-12-24)
The owner found the dark look's words too pastel, and asked for white ones, normal colors, fewer colors in the light look too, and to follow what other apps do. Google's guide to dark themes says dark gray (#121212) instead of black, with lighter grays for what's nearer, white words at 87% and 60%, and little of the accent; GitHub's design system keeps its accent for links, focus and what's picked, never for running text. So:
- Grays have no tint. Before, Material 3 made them from the main color (`ColorScheme.fromSeed`), which colored every surface a little and gave words on buttons a pastel.
- Words are white or dark gray everywhere, also on buttons without a fill, which are bolder instead. Only errors are red.
- There's one accent, the main color, on buttons, switches, icons and what's picked. The pink of picked chips and the + button in the light look is now that color too; blush stays on notebook covers.
- In the light look the accent is the picked color itself if white words read on it, or else a deeper shade. In the dark look it's a middle shade: 4.5:1 or better under white words, and 3:1 or better against the grays. A test checks every color offered and some extreme ones.
- Covers without a color of their own are deeper in the dark look, with white letters, as big bright areas glare there. Covers the user colored stay as they are.
- The home screen widgets go along with the app's look, not only the phone's, so both look the same. The home screen draws them, not the app, so the app writes its look for them with the rest; for "like the phone" they carry both versions, and the home screen picks.
Word size multiplies the phone's own size, from 0.85 to 1.3 times: more would crowd the toolbars. The screen Android shows while the app starts is dark in the dark look from Android 12 on, where an app can say so ahead (`setApplicationNightMode`); on older ones it's white.

## Room for the phone's own bars (2026-12-24)
Apps made for Android 15 and later are always drawn behind the phone's bars. With gestures that hides nothing, but Back, Home and Recents half covered the last buttons of some sheets, such as Save in a new entry. Flutter's sheets don't mind that bar, and a list given its own padding gets no room for it. So sheets leave `coveredBottom(context)` under their last thing, and screens keep what's in them clear of a phone's camera and buttons at the sides. `test/ui/every_screen/` opens every screen with such bars and lists the words and buttons that are under them and can't be scrolled out.

## Page designs are kept in the settings table (2026-12-22)
Until the first release the database schema stays at version 1, and a new table would need a reinstall, which deletes the owner's notes. So each design is a row of the settings table, as JSON: the list under `page_designs`, and what's on each under `page_design.<id>`, pictures' files included in base64, so a design still works after its page or notebook is deleted, and backups carry it whole. Pictures are copied into a notebook the first time a design is used there, once per design. Up to 40 designs keep the table small; a page full of photos makes a big design, so this is a limit to revisit if users save many.

## New notebooks start like the last one made (2026-12-22)
Instead of a setting kept somewhere else, the New notebook sheet shows the paper and page size, starting with the last ones picked, as other note apps do: picking once is enough, and it's always clear what a new notebook will look like. Long bond paper (8.5 × 13 in) is offered because it's the usual paper at schools in the Philippines. Sizes are for new notebooks only: changing the size of pages already written on would move the writing.

## Quick touches are read from the touches themselves (2026-12-22)
Flutter's gesture recognizers can't tell a two-finger tap from the start of a pinch, so the page scroller watches the fingers itself: fingers that land together and lift within 0.35 seconds, moving less than 24 points, tap; three that move 80 points the same way swipe. A tap waits for a second one only when "tap twice with two fingers" does something, so undo stays instant otherwise. Touches up to 0.6 seconds after the pen are taken for a palm. What they do is kept with the tool settings, so backups have it.

## Favorite pens are kept with the tools, their buttons with the toolbar (2026-12-22)
A favorite pen is part of how the user writes, like each tool's color and size, so it's kept with the tool settings and goes into backups. Its button is part of the toolbar, which is kept on each device; a favorite with no button there is still in its tool's options. Colors and sizes on the toolbar start on only where the bar has room, along the top or bottom of a tablet.

## The toolbar's buttons are kept on each device (2026-12-22)
Like the bar's place, its buttons are kept on the device rather than in backups, since a phone and a tablet have room for different things. The tools taken off are saved too, so a tool added in a later version shows up at the end instead of looking taken off. The hand stays first and can't be taken off, as on a phone without a pen it's how a finger scrolls; one tool always stays, so the pages can be written on.

## Tabs of the user's own go at the end of the planner (2026-12-22)
A binder planner's own tabs are kept in every page's template, as its day pages are, and a page of one of their sections keeps the tab's ID, so PDFs, backups and copies of the notebook keep them. A tab's first page is made only when it's first opened, and its pages go at the end of the notebook, so adding a tab moves no page already there. Deleting a tab deletes its pages, after asking, since nothing would lead to them without it. Six fit beside the planner's own four across an A4 page, and down a spread's edge.

## Day pages' parts are kept on the planner's pages (2026-12-22)
Each page of a planner keeps its template in its own row, which day pages made later copy and which PDFs and backups use. So the day pages' parts, hours and clock are kept there too, on every page, rather than in a setting of their own; changing them rewrites the planner's templates, a few hundred rows at most, in one transaction. What's written on a day page stays where it was, so moving its parts can leave writing beside a different part. Water, mood and sleep are printed to fill in by hand, like the rest of the page, rather than tapped and saved, which would need a store of their own; that can come later if the owner wants it.

## Planner pages answer taps only where nothing is written (2026-12-22)
The owner picked ticking off to-dos and adding entries right on a planner page. Pages are written on, so only a short tap counts, as with the page's other links, and only in two places: a to-do's box and the column of hours left of the schedule's line. A pen dot there doesn't draw, but a tick drawn in a box stays ink as before, and the schedule itself doesn't react. A tap on an hour starts an Event, because kinds that are ticked off print in the to-do list with their time rather than at their hour; it comes with a reminder 10 minutes before, which the form can change. Repeating to-dos aren't ticked on a page, as in the planner, because one tick would mark every time they come.

## The phone's calendar is read, never copied (2026-12-22)
The owner picked showing the phone's calendar in the planner, with a way to take it away again after agreeing. `device_calendar_plus` (MIT, Android and iOS, no time-zone package) reads the calendars and their events, with repeating events already split into each time. The planner reads them whenever it shows them, instead of copying them into the database, so they're never stale, never in backups, and gone the moment the switch is off. The switch and the calendar choices stay out of backups too, as calendar IDs belong to one phone. Each event becomes a planner entry only in memory, with a kind made from its calendar's name and color, so the month dots, day list and planner pages show it without their own code; tapping one opens the phone's calendar app rather than the entry form. The app only reads, but the plugin asks for reading and writing together, so the manifest has both; Android shows them as one question, "access your calendar". Reminders for these events stay with the phone's calendar app.

## Study loads are read on the phone, without AI (2026-12-22)
The owner asked whether study loads from any school could be read without paying for AI. ML Kit's text recognition (Google's on-device model; the Flutter plugin is MIT) reads printed text on the phone, free and offline, and plain rules turn its lines into classes. That works for the common kind of study load, a table with a class a row (tried on a real one), and for week grids. Handwriting, blurry or crooked photos and unusual layouts read worse, so a reading always opens on a list of classes to check, and classes can be pasted or typed in instead. Reading with gpt-6-luna would cost under ₱0.10 a schedule and cope with more layouts; it could come later as a button. Only the Latin-letter model is bundled; the plugin leaves the Chinese, Japanese, Korean and Devanagari ones out unless asked for. The picture is drawn by the app's own painter at the size picked, so it looks the same on every phone. `image_picker` (BSD) takes or picks the photo; `gal` (BSD) saves the picture, which needs no permission on Android 10 and later.

## Schedule designs are choices, not drawings (2026-12-24)
The owner asked for many designs for the class schedule's picture that people can change to their taste. So a design isn't a picture with holes for the classes, but a list of 34 choices (`ScheduleDesign`: colors, background, layout, letters, boxes, lines, drawings), and one painter draws any mix of them (`lib/ui/schedule/drawing/`). A new design is a few lines in `schedule_designs.dart`, any part of any design can be changed, "Surprise me" can make up new ones, and a saved design is a little JSON in the settings table, so the database needs no change. Any mix has to work, so tests draw random ones and look for words that are cut, on top of each other or hard to read, and for options that change nothing.

The designs come from the kinds of things in the owner's sample pictures (receipts, notebook pages, pastel cards, night skies), never from the pictures: cartoon characters, logos and stock drawings belong to others. All small drawings are made by the app's own code. The letters are 14 families under the SIL Open Font License or the Apache License, as they come, about 1.5 MB more to download; their licenses are in `assets/fonts` and with the app's other licenses.

Text colors aren't trusted: a design's colors, the user's or a photo can be anything, so the painter measures the contrast with what's behind the words and picks a deeper or lighter shade, a soft edge, or a box behind them. A photo is only darkened or lightened as much as the words straight on it need, not those in boxes, so it keeps its colors. The user's photo is a file of its own, at most 2,048 pixels long, and is deleted once no schedule uses it.

## The schedule goes on the phone's screens without a package (2026-12-26)
Android's `WallpaperManager` takes a picture for the lock screen, the home screen or both, and needs only a permission that's given without asking, so `Wallpapers.kt` is short. The picture is drawn anew in the shape of the screen, whatever size was picked for it, as the phone would cut off what doesn't fit. Tablets have one wallpaper for both ways they're held, so theirs fits the way they're held then, and the window says so. Each screen is asked for by itself: some phones only do the first of two. Some makers' phones, Xiaomi's among them, may keep a lock screen of their own and still say yes, so the message there says how to set the saved picture from the gallery. The picture is kept out of Google's backup of the phone. iOS lets no app do this.

Since Android 11, phones show wallpapers a little larger than the screen, a tenth on most (`config_wallpaperMaxScale`), so that they can shrink while the user goes from one app to another. That cut the last day of the week off. So the schedule is drawn on the part that shows, just as in the app, and its background goes on around that, mirrored, which hides where it ends whatever the pattern.

Android offers each new wallpaper's colors to every app, which restarted the screen and so closed the open notebook (`assetsPaths` in the manifest's `configChanges` stops that).

## The app's lock is the phone's own (2026-12-26)
The owner picked a lock for the app. A PIN of its own would be one more to remember, and whoever forgot it would be kept out of their notes, or need a way around it that others could use too. So Android asks for what unlocks the phone, and the app only hears whether it was right. `local_auth` (BSD) could do the asking, but it needs another kind of main screen (`FragmentActivity`), and when to lock and what to cover would be our own code anyway. So `AppLock.kt` uses Android's `BiometricPrompt`, or the phone's own page for its PIN where that isn't there.

It's for a phone that's unlocked and in someone else's hands, such as a classmate's. It keeps them out of the app, not out of the phone's files.
- How long the user was away is measured on a clock nobody can set.
- What's open is covered the moment it leaves the screen, and only uncovered when it may be seen or the lock is on top, so the notes never flash up.
- Under the lock the app stays as it was, but nothing of it is drawn, read aloud, or gets touches and keys. Back leaves the app.
- The camera and Android's file picker are other apps, so with "Right away" every photo would have asked for a fingerprint. They have 5 minutes, unless the user left them for the home screen and opened the app again.
- Turning it off and picking a longer time ask first, as someone who borrows the open app could do that for later.
- A phone without a PIN has nothing to ask for. Taking a PIN away takes that PIN, so the app opens then, and says why, instead of keeping the user out.
- It isn't in backups: a phone the notes are brought back to may have no lock, and nobody can take the lock off by bringing back a file.

Many phones can lock single apps themselves (Xiaomi's under Settings → Apps → App lock). That works with LockIn Z too; one of the two is enough.

## The study tools get the words in pictures (2026-12-26)
Until now they didn't, to send no more than people expect. The owner asked for it if it wasn't costly. It isn't: the phone reads the words itself, as it does for search, so a photographed page is as many words as the same page from a PDF. OpenAI could look at the pictures, which would also read joined-up handwriting in them, but then faces and whatever else is in a photo would be sent too. The app says that the words in photos go along. The website's privacy policy has to say so before others get this version.

## Scanned pages are read when the study tools need them (2026-12-26)
A scanned PDF has no text of its own, so the study tools had nothing to go on. ML Kit reads its pages now, as it does photos. That takes far longer than taking the text out of a PDF, so it's done page by page, no further than the AI gets the notes. Search reads them too since 2026-12-27, below.

- **What counts as a scan:** a page with no letters of its own, or with fewer than 200 while pictures cover at least half of it. Scanning apps and websites that share notes put their name on every page as real text, which alone would make a page look readable. What's read only takes the place of the PDF's own text if it has clearly more letters, as that has no reading mistakes.
- **How big pages are drawn:** with 2.8 million pixels, 1,414 by 2,000 for A4. On made-up scans (grainy, crooked, 100 dots an inch, letters of 7 points, two columns, an open book), 97 to 100% of the words were read, 93% on fax-like ones, and twice as many pixels found no more. The pixels go straight to ML Kit: making a PNG file first took over a second a page more on an emulator.
- **Very long pages**, such as a whole website saved as one page, are read in pieces about as long as A4 paper. In one long picture, ML Kit missed 41% of the words; in pieces, less than 1%. Each piece shares a strip with the next, so no line is cut in two.
- **Pages lying on their side:** ML Kit reads lines in any direction, but puts them in the wrong order. So the page is drawn again, turned the way most of its letters stand, and the next page is tried that way first.
- **What's kept:** the words, in a table of their own, until the PDF goes. They aren't in backups, since they can be read again. A page that couldn't be read is tried again the next time the app starts.

## Search reads scans while it's open (2026-12-27)
Typed text, PDF text and handwriting are found at once. A scanned page takes a second or two to read, so a few scanned books take minutes. Reading them right after they're imported would be minutes of heavy work nobody asked for, and Android stops it once the user goes to another app. While searching, it's clear why the phone is busy, and every page read counts at once. So the results show right away, and what's found on scans joins them as it's read.

- **New results go below the others**, also when their notebook would come first. A list that moves by itself makes people tap the wrong thing. The next letter typed sorts it.
- **"Find in notebook" goes to the first page found**, as it does for typed text, but not once the user has touched the pages: a page that jumps away under a pen is worse than one more tap.
- **Which pages are scans is kept too**, as pages without words of a scan. Otherwise every search would open every PDF again to find out.
- **It stops with the search**, after the page it's at, and doesn't keep the screen on. What's read stays read, and the next search goes on from there.

## Search marks the words on the page (2026-12-27)
- **The places come from the same words, in the same order.** Search looks in one text for each page: the PDF's own, then what's typed, written and in pictures from the top down, then what was read on a scan. The marks go through the same pieces in the same order, so a page's fifth match is at its fifth place, and there's no second search that could disagree with the first.
- **As exact as each allows.** The letters of PDFs and typed text have known places. A scan or picture says where each word is, so part of a word gets its share. Handwriting comes without any places: a line is split at its widest gaps into as many parts as it has words, and whole words are marked, as handwritten letters aren't about as wide as each other.
- **The places are kept with the words** (`page_words.handwriting`, `pdf_scan_words.places`, and the pictures' words in the settings). What was read before that is read once more when it's marked, a second or two for a scan, and kept then. Reading every page again at once would be minutes of work for pages nobody looks at.
- **A PDF page with more than 100,000 letters isn't marked.** That's some 30 pages of print on one, and working out where they all are would hold up the screen. The words on it are still found.
- **At most 300 places on a page**, as nobody steps through the letter "e".

## The zoom box is the page itself, bigger (2026-12-27)
- It shows the same page a second time, not a pad whose writing is pasted on the page afterwards. So every tool, undo, tape and text work in it, and what's on the page already shows in it.
- Its zoom is kept as pixels for a point of the page, not as "5 times". Writing in it is then as big on a phone held upright or sideways and on a tablet, and a wider box only shows more of the line.
- It moves on a moment after the pen lifts near its end, never under it, as that would stretch the line being drawn. A line starts where the user began to write, and the next is as far down as the paper's lines are apart.
- It's under the tools, not above them, so a hand that writes in it doesn't rest on their buttons.
- Fingers in it and fingers on the pages are counted apart: the thumb of the hand that holds the phone would otherwise make a pinch out of every letter. A pen in either place makes fingers in both a hand that rests.
- What it remembers suits the screen, so like the toolbar it isn't in backups.
- PDF pages are drawn sharp only where they show. That used to go by the screen, which drew far more than the box shows; now it goes by whatever cuts the page off, which helps beside web search too.

## Two notebooks are two whole editors (2026-12-27)
Android can split the screen itself, but only between two apps: the app would have to run twice, with two copies of every notebook in memory that don't know of each other's changes. Phones and tablets also start it in different ways, and iPhones can't. So the app does it, the same on every device.

- **Which two are open is in the app's place**, `/notebooks/a?beside=b`, not in a list of its own. Whatever brings the user back to that place, such as Back from Study or bringing back a version, opens the same two. The same notebook can't be there twice.
- **Each is the editor as it was**, with its own undo and page. It moves when the other opens, closes or trades places, and isn't made again, so nothing jumps and nothing is loaded twice.
- **Pens, colors and the toolbar go for both at once** (`SettingsRepository.writingChanges`). Both save the same settings, so otherwise the one saved last would undo what was changed in the other. Only the picked tool is each one's own: a highlighter in the PDF and a pen in the notes is why people open two.
- **A pen on one makes fingers on the other a hand that rests.** On paper that size the hand lies on the other page.
- **How they're turned is kept for each way of holding the device.** Wide pages side by side on a tablet held upright are too small to write on, and one above the other on a wide screen shows a few lines of each.
- **At least 296 by 264 points each**: Back, undo, redo, recording and the menu fit, with some of the page. A smaller window shows one at a time. Above a keyboard they need 360, for the box that's typed in.
- **Two cost about as much to draw as the fuller one alone**, measured on a slow emulator with a full handwritten page beside a PDF. Each is on a layer of its own (`RepaintBoundary`), so the app needn't go through the other's ink when one changes; what the graphics part draws is the same either way.
- **Not more than two.** On a tablet a third would be narrower than a phone.

## A finger gets the keyboard back after a pen (2026-12-26)
When a pen taps a text box, Google's keyboard makes room to write there by hand and shows only a small bar. It picks the bar or the keys by what tapped last, but only when Android tells it that another text box was opened. Flutter draws all its text boxes in one Android view, so for Android it's always the same one, and the bar stayed for fingers too. All apps share the keyboard, so closing the app didn't help, and a pen in another app did the same.

`FingerKeyboard`, around the whole app, notices when a finger picks a text box after a pen did. `PhoneKeyboard.kt` then moves Android's focus to an empty view and back at once. That makes it another text box for Android, while Flutter notices nothing, so the words and the cursor stay. Asking for a restart, closing and opening the keyboard, and swapping in a password field for a moment didn't work.

The app can't know what a pen did in another app. So on devices with a pen, once the app comes to the front, it looks half a second after a finger picked a text box whether the keyboard took room from the app. If it didn't, its keys aren't there. Preparing the keyboard at the first touch was quicker, but then the next pen saw all the keys for a second before the bar.

Writing by hand stays on, as it is by default on Android and the iPad, without a switch of our own: Android has one.

## The phone keeps a backup by itself, in Documents (2026-12-25)
The owner picked an automatic backup, for people who never set up Google Drive. On Android only two places stay when an app is deleted: shared folders such as Documents, and the app's data if the user says so while deleting it (`hasFragileUserData`), a question few people would understand at that moment, and which doesn't help when the data is damaged. The app already kept copies of PDFs, pictures and recordings in Documents, so the backup goes beside them and leaves those out. That makes it small enough for one a day: a 300-page notebook full of handwriting takes about 38 MB, most take far less. Seven days are kept, since a mistake is often noticed days later.

It's an ordinary notebook file, so there's one way in, and opening one by itself still brings back everything written. Instead of the files, it holds a list of where they are in the folder.

It's on from the start: the people who need it most wouldn't know to turn it on. It isn't encrypted. A key kept in the app would be deleted along with it, and a forgotten password would lose everything. So whoever can look through the phone's files can open it, as they already could the PDFs and recordings, and the Backup screen says so.

Once the app is installed again, Android lets it see that the old files are there, but not open, change or delete them (tried on Android 16). Two ways lead around that: the permission to manage all files, which Google Play allows only for file managers and the like, and having the user pick the folder, which takes two taps. The app asks for the folder, and Android opens the picker right there.

## Pages are photographed with the phone's own camera (2026-12-25)
The owner picked photographing a long handout in one go. A camera inside the app would save a tap a photo, since most phones' cameras ask whether each one is good. But it needs another package and the permission to use the camera, and its photos are often worse than those of the phone's own app, which its maker tuned for that camera. So the app opens the phone's camera again by itself after each photo, until the user goes back, and works on the last photo while the next is taken.

Phones with little memory close an app while the camera is open, and with twenty photos that's likelier than with one. So a scan is kept in files as it goes (`scan_store.dart`): a list of its pages, each photo and each finished picture, in a folder of the app's own, and the app goes back to it when it starts. They aren't in the database, as a scan isn't a note yet, nor in backups. A page and its picture are saved together or not at all, with the ID the scan gave it, and only then does its photo go. So no page is lost and none is added twice, wherever it's interrupted.

A scanned page is an ordinary page filled by a picture. So ink, search, exports, versions and backups work on it without knowing about scans.

Nobody checks the corners of twenty photos, so cutting off part of a page is worse than leaving some desk on. On close-ups that show no edge of the paper, the finder took a dark picture or slide printed on the page for a board: 39 of 160 made-up photos lost something, among them every page with a dark picture. Now it also looks at what's around a page it found. Writing out there means it's only part of one, unless its edges are clear all the way around, as they are when it lies on other papers. That left 3 of the 160, and 2 of 80 made afterwards.

## Paper is made white by the app's own code (2026-12-25)
Scanner apps have a look that takes out shadows and the paper's color. The picture package in the app only brightens a picture the same everywhere, which leaves the shadow of a hand or wipes out faint pencil, and OpenCV is a big library to add for one step. `white_paper.dart` works out how bright the paper is everywhere, from what's bright in each square about as big as a letter, passing over writing, lines and pictures, and gives each pixel the share of that it has. Shadows change over a wider distance than writing, so they go and writing stays. A board is turned around first, so it can be read and printed as paper. A strip of desk left along an edge is cleaned, pictures and lines that go on to the edge aren't.

Three things had to be told apart, each by what the light can't do:
- Paper from pictures and boxes: paper is followed from square to square, since light changes slowly and in the same color, and a box has an edge. Past a fold or a sharp shadow it's paper again if it reaches two sides of the page. Judging each square by how bright it was made big pictures glow and white writing in boxes vanish.
- Light writing from grain: the paper's grain is the same on both sides of its middle brightness, and writing is only on the dark side. Taking whatever was rare for writing wiped pages of faint pencil.
- Pages with dark slides from blackboards: slides have paper around them.

On 350 made-up pages with photos, slides, boxes, pencil and mixed lamplight, whose real look is known, writing was lost on 52 of the first 168 before and on 6 after, all of it very faint and in grainy photos, and on none of the 182 made afterwards. Pale boxes turn white like the paper, and a gray box that reaches two sides of the page is taken for a shadow; their writing stays.

It has no switches for strength: the three looks cover what people scan, and tests hold it to this.

## Photos are straightened by the app's own code (2026-12-23)
The owner picked photos of boards and handouts inside notes. Ready-made scanners for Flutter open Google's document scanner, which needs Google Play services and a download the first time, looks different on iOS, and can't take a picture that's already on a page. So the app does it itself, on the device and offline: `page_finding.dart` looks for four straight sides around something lighter or darker than what's around it, in a small gray copy of the photo, and `photo_straightener.dart` redraws what's between the corners as seen straight on. The shape of the page can't be told from the corners alone, so it assumes the angle of view of a phone's main camera, which in a simulation came within 3% of the real shape nine times in ten. On 156 made-up photos the corners found were within 2.5% of the real ones in 146, and all 32 photos without a page were left whole. Real photos will be harder, which is why the corners can always be dragged.

The words in pictures are read by ML Kit, as study loads are, once for each picture, when search first needs them. They're kept in the settings table with where they are, so a crop hides them from search too, and are left out of backups, since they can be read again. The study tools get them too since 2026-12-26 (see above).

## Only the pages near the one in view are in memory (2026-12-23)
A notebook used to be read whole when it opened. That was simple, but it made a 300-page notebook full of writing take 8 seconds and over 600 MB, and it grew with every page. Now a page holds nothing until it's needed: on screen, in "All pages", or within three pages of the one in view. The last 24 needed stay, for scrolling back.

The database has the truth, so a change to a page that isn't read, such as an undo, only goes there. A page is read in the same line as changes are saved, so it has everything made before; what's made while it's read is noted and put on top. What needs the whole notebook asks for just that: which strokes are tape comes from a small index of only the tape, fonts from a query, and exports read page by page. Shapes for drawing are built a little at a time ahead of showing a page, and dropped if it's scrolled past.

Not chosen: packing the strokes tighter, which only moves the limit; and showing saved pictures of pages far away, which take storage and are blurry when zoomed.

## Paste takes whatever was copied last (2026-12-23)
"Paste image" and "Paste text" side by side would have made people think about what they had copied. There's one "Paste", as in other apps. When something was also copied with the lasso, which stays inside the app, Android is asked when the phone's clipboard last changed, which reads nothing and shows no notice, and the newer of the two is pasted. A picture is tried before text, since apps that copy a picture often add its name or link as text.

Text is taken plain: fonts, colors and links from a website would clash with the notebook, and the page's text has one look. Spaces at the start of lines and blank lines stay, as in lists and code. Half an emoji is replaced, since Flutter can't draw such text at all, and control characters are left out. Long text isn't shrunk or cut to fit; pages are only added for it when the user says so, because adding pages can't be undone.

## Versions share the pages that didn't change (2026-12-23)
A version was a whole copy of the notebook. For a long notebook full of writing that was 38 MB and 16 seconds each time, for up to 60 versions, though usually only a page or two had changed. Now each page is a copy of its own (`version_pages`), and a version is a list of them with the rest of the notebook. A page is the same as a copy if its ID and the time it was last changed are: every change to a page's ink, pictures, text, paper or bookmark sets that time, and moving a page doesn't, as its place is in the version's list. So a later change to what a page has must set that time too, or delete the kept copies.

Bringing a version back works the same way round: pages that are still the same stay, the others are replaced, and the notebook itself is changed instead of deleted and added again. What points at it, such as planner entries, stays. Pages are copied and put back one at a time (`VersionCopies`), so memory doesn't grow with the notebook, on a thread of their own, and what's drawn while a version is saved is saved in between.

Versions from before keep their pages inside and are still read. They weren't converted: that would take minutes for some, and they thin out by themselves.

Not chosen: keeping only the strokes that changed. It would save a little more, but a version would need all those before it to be read.

## The Storage screen measures when it's opened (2026-12-23)
Keeping running totals would have needed a change everywhere something is saved. Files are measured on a thread of their own and matched to notebooks by their IDs. SQLite can't say how much room each notebook's ink takes, so that's worked out: the points' bytes and 300 more for each stroke, plus 15%, which came within 1% of the real file for a made-up notebook. SQLite also keeps the room of what was deleted for later use, so deleting a big notebook gave the phone nothing back. When the screen opens and at least a tenth of the database, and 1 MB, is empty, it's packed again (`VACUUM`): deleting every old version from a 290 MB file and packing it took 3.5 s.

## What's copied with the lasso stays inside the app (2026-12-23)
Ink isn't something other apps can take, so a copy made with the lasso isn't put on the phone's clipboard, and what the user copied there stays. It's kept in memory, with the files of its pictures, so cutting it or deleting its notebook doesn't break it, and it goes when the app closes. Pasting it in the notebook it's from uses the same picture file again; in another notebook the file is kept once, as stickers' are. What's on the phone's clipboard can still be pasted: see above.

## A day with no class is a planner entry (2026-12-23)
Holidays and suspended days could have been a list of their own, or a "skip this day" on each class. They're entries of a kind that means there's no class instead: entries can already last days, come back every year and have a time and a subject, they're in backups, and they show on planner pages and the widget. Nothing in the database changed. What an entry stops is worked out each time (`DaysOff`) rather than written into the classes, so deleting it, or changing its days, brings the classes and their reminders back. Reminders are set eight weeks ahead, so they're set again when an entry or a kind changes. The phone's own calendar isn't read for holidays: its lists have days with class in them too, and reminders are also set when nobody is looking at the planner.

## Holidays are worked out in the app (2026-12-27)
- A website could tell the holidays, but it would have to be reached, trusted and free for good, and the planner works offline. There are 21 a year, most on fixed days, so the app has them built in, with each year's proclamation checked by hand. What it can't know is what's declared after it was made: the Eids, typhoons and local days. For those there's the "No class" button.
- They aren't saved as entries. `PlannerRepository` puts them among the user's when they're read, so everything that shows the planner or sets its alarms has them, turning them off leaves nothing behind, and a new version of the app corrects their dates.
- A wrong guess mustn't keep an alarm quiet: a class missed is worse than an alarm on a free day. So a date that isn't declared yet never stops classes by itself.
- They're offered, not turned on, because they silence alarms. The card goes by the clock's time zone name; the app doesn't ask where the phone is.

## The user sends reports of problems themselves (2026-12-27)
- Services such as Crashlytics or Sentry send errors by themselves, to a company, from everyone. They'd need an account and a page in the privacy policy, and take away "everything stays on your device". So the app notes errors on the device, and the user sends them with an app they have, after seeing all of it. The price: the developer only hears of what somebody tells.
- What an error says can hold a file's name, words of a note or a web address with a key in it, and the report may land in a group chat. So the app keeps only its kind, the phone's number for it and where in the code it was, not even on the device what it said. That's mostly enough to find the line.
- `ProblemRepository` puts itself in front of Flutter's two ways of telling errors, so the many places that report one didn't change. The errors are in a file of their own, not in the database, whose errors are noted too. Android's own crashes close the app before Flutter hears of them: `Crashes.kt` notes those, and Android itself remembers since version 11 when and why it closed the app.
- The address reports go to isn't in the code, which spammers read as everybody else can. It's built in from `REPORTS_TO`, like the AI server's. The email app opens with the report written in it: the app sending it itself would need a server that takes messages and pictures from anyone, and the user couldn't change their mind. Email also gives them a copy, and somebody to answer them.
- Some apps take only the pictures when words come with them, so then the words are copied too, and the screen says so.
- Android only tells that an app was picked, not whether anything was sent with it. So the app asks, rather than throwing away a report that's still needed.

## Help is in the app (2026-12-27)
A website could be corrected without a new version, but help is needed most where there's no internet, and it has to fit the version somebody has. A test looks up every button it names in the app's code, so a renamed one can't leave it behind. The search goes by words rather than whole sentences, each topic has words people may use for it that aren't in its text, and a word that's nowhere doesn't hide what the others find.

## What comes from outside is fitted in, not refused (2026-12-23)
A notebook file with a value the app can't show could be refused whole. But such values also come from damaged files and other versions of the app, and people would lose everything in them for one odd number. So values are brought within what the app can show: a page a mile wide becomes the widest allowed, a date in the year 9999 becomes 2200, half an emoji becomes �. A file is still refused when it isn't put together like a notebook, such as a word where a number belongs, when it unpacks to more than allowed, and when it brings another notebook's IDs. In settings, what can't be read is left out. The same limits hold when the app reads its own database, because backups and older copies wrote there too.

The limits are far above what the app makes, so nobody's notes change. The checks run on every stroke, so they have to stay cheap: a pattern run over the letters of 300 MB of ink made opening a big notebook three times slower until it was replaced by a loop.

## A PDF that closed the app is left out until asked for (2026-12-23)
PDFium reads PDFs inside the app, and a small PDF can be made to need more memory than there is. That can't be told from the file without reading it, and Android gives no warning. Reading PDFs in a process of their own would stop it, but `pdfrx` doesn't do that, and iOS doesn't let apps start one. So a note on the phone says which PDF is being read, and is taken away afterwards. If the app starts and the note is still there, that PDF closed it, and it's left out of pages, search and exports until the user taps "Show the PDF?". While the app is in the background, Android may close it for other reasons, so a reading only counts there once it takes over 20 seconds. A single drawing is given up after 2 minutes, which slow phones don't need for real pages.

## Web pages only answer (2026-12-23)
A page can call whatever an app gives it to call, as often as it likes and with any text. So web search gives pages nothing: the app asks the page what's selected or which picture is held, when the user does something, and reads the answer as text from a stranger. `webview_flutter` still passes on every event of a page, and has no way to live on when a page's process ends, which closes the app. `WebPageGuard.kt` stands in between for both, by putting itself in front of the plugin's own listeners. These are inner classes that may change, so the build stops, or web search needs a try on a phone, when the plugin is upgraded.

Only https is opened. An old http link opens its secure version, and one without says the website isn't secure. That stops people on the same Wi-Fi from reading or changing pages, at the price of a few very old websites.

## Files from other apps are copied before anything reads them (2026-12-23)
Another app decides what its file is called, how long it is and how slowly it comes. So each is copied on a thread of its own, at most eight at once, with a limit on its size and room left on the phone, under a name made safe. Flutter only hears of finished copies. What another app sends along when it opens LockIn Z is set aside unread, because just looking into it can close the app on older Androids.

## What another app sends goes by what's in it (2026-12-27)
- The other app picks a file's name and says what kind it is, and either can be wrong. The first kilobyte of the app's copy decides instead (`file_kind.dart`).
- The app is offered for PDFs, pictures, and ZIP and unknown files (notebook files), not for everything, so it isn't in the way when someone shares a video or a contact. Pictures can be shared with it but not opened: whoever opens one wants to look at it.
- A PDF that's here already is found by comparing it, byte by byte, with the kept ones that are as long. Hardly any two are, so there's next to nothing to read, and no fingerprint has to be kept, or worked out for the PDFs from before. It opens the notes on it: tapping a handout in Messenger again is mostly a way back to it.
- Pictures go through the scan screen, which can already crop, straighten and order pages, and goes on if Android closes the app meanwhile.
- No package: the app's own code has copied notebook files safely since section 23 of the plan, and stays in charge of how many, how big and under what name.

## Packages are pinned, and looked up every week (2026-12-23)
Attacks through packages and GitHub's shared steps spread within hours of a version coming out, and are mostly found within days. So nothing upgrades by itself: `pubspec.lock`, `package-lock.json`, Gradle and each GitHub step are pinned by fingerprint, npm runs no scripts while installing, and new versions wait a week. The price is that fixes don't come by themselves either, so `tool/known_weaknesses.py` asks osv.dev, a free public list by Google, about every version. It has no list of the Android libraries that packages bring along unless Gradle is asked, which GitHub's check doesn't do, so they're kept in `android/libraries.txt`, and the check fails while that's older than `pubspec.lock`. Three of them have weaknesses that do no harm here; the reasons are in the tool.

## The study tools have a spending limit (2026-12-23)
The server's address can be found in the app, so anyone can send it requests. A secret in the app wouldn't change that, since it could be found the same way, and accounts would be one more thing to sign up for. So the server limits what can be lost: it passes only requests like the app's, and counts what each costs, for everyone in a month and a day, and for one home or phone in a day. Each request first sets aside the most it can cost, so many at once can't slip through. Homes and phones are told apart by a fingerprint of their network address, which is deleted with the next day's first request. One home often has 256 IPv6 networks, and anyone can get 65,536 for free, so all of a home's count as one, and a whole range as five. If the count can't be read, the study tools stop instead of running without a limit.

Each limit can be taken away by itself on Cloudflare (`none`). One for everyone together stops the tools for all as soon as a few use them a lot, so it isn't for every stage of the app. What's set is kept there, not here. A hard limit on the key, on OpenAI's website, comes on top: a budget there without it only sends an alert.

## Plans pay for the study tools (2026-12-27)
The study tools are the only part of the app that costs money each time it's used, so a plan is to pay for them: Pro with 20 PDFs a month or Max with 45, by the month or the year, and one refill of 15 more for who uses theirs up. Everything else stays free. How it works on the server: `server/ai/README.md`, "Plans".
- **No free try, for now.** The owner pays for every use from their own allowance, so only who has a plan may use the study tools. The server is shut unless it's told otherwise: forgetting a setting must not cost money. Flashcards people write themselves need no AI, and stay free, and so does everything made before a plan ended.
- **Counted in PDFs, by what they really cost.** Nobody can picture a token. One PDF is what a summary, 50 flashcards and 50 quiz questions of some 50 pages cost, so a whole book counts as more than a handout. Counting files instead would make the longest ones a loss. The app shows pages and percent instead (see "Limits people can picture").
- **By the month, not the day.** Students cram before exams, and a daily limit would stop them just then. What's left isn't carried over: who needs more for a month takes Max for it, or the refill.
- **Few choices.** The refill is only offered once a plan is used up, and is the only button there.
- **No accounts.** The purchase itself proves who paid, so there's no name, email or password to keep or lose. A new phone gets the plan back from the shop.
- **The server decides, not the app.** The app only shows what the server says is left, so a changed app gets nothing more.
- **A phone would be told by a fingerprint.** It's only used if there's a free try again. Without accounts, one could be had again by installing the app again. Android gives every app a number of its own for each phone that stays the same. The server gets a fingerprint of it, which says nothing else about the phone and can't be compared with other apps'.
- **A shop is one file on each side** (`src/shops.js` on the server, `shop.dart` in the app). Google Play goes there, and Apple's shop later, without touching the rest. Prices are only in the shop, and the app shows them as the shop says them, in the user's own money.
- **`in_app_purchase_android` for Google Play** (2026-12-28): Flutter's own package, BSD, on Google's Billing Library. Only its Android half is in for now; iOS has another by the same makers (`in_app_purchase_storekit`), which goes in with an iOS version.
- **The server signs in to Google with its own few lines** rather than Google's library, which is far bigger than all of the server. The key belongs to an account that may only see and answer this app's purchases.
- **The preview is an app of its own.** Its shop gives everything away, so it has another ID and name than the real app: it can't be mistaken for it, installed over it, or published as it. Its folder in Documents and its album are its own too, as Android lets no app write over another one's file, and the real app's backups would stop there.

## The study tools stay open to everyone, for now (2026-12-22)
Replaced on 2026-12-27: they're for who has a plan, see "Plans pay for the study tools".

A code lock for the AI study tools was built and put live on 2026-12-22 (merge 4f0bd3b), then undone the same day at the owner's word: for now they want everyone to use them. What that can cost is limited since 2026-12-23, see above. To bring the lock back, revert commit 51c4b6c.

## Codes people pick, as in online games (2026-12-23)
The owner wanted friends' names alone on the screen, and codes people choose. As with the names in many online games, the name and code together are one of a kind, not the code by itself, or the first to take PH1 would have it for everyone. Codes are 3 to 5 capitals or digits, whatever is typed, so they're easy to say out loud and to type.

With names alone on the screen it's easier to pass for somebody's friend, so the server compares how names and codes look, not just their letters (`looksOf` in `server/ai/src/friends.js`): letters easily taken for each other count as one, such as I, l and 1, or a and the Cyrillic а, and accents, spaces, pictures and letters that can't be seen don't count. It knows the common look-alikes, not the thousands in Unicode's own list, which would be too much for a study app; a request shows its code for the rest. A name and code somebody changed stay theirs for 30 days, as friends may still have them written down, but only the last three, or one person could keep all the good ones. Leaving frees them at once, since it deletes everything the server has of that person.

## Study with friends updates live (2026-12-22)
The owner asked for friends' study to show as it happens. A WebSocket to the same Durable Object does it at the least cost on Cloudflare's free plan: opening a connection counts as one request, messages from the app count 20 to a request, and messages from the server and keep-alive pings are free. The Durable Object uses Cloudflare's hibernation API, so open but quiet connections cost nothing and stay open across deploys. Asking every 30 seconds instead would cost 240 requests an hour for each open screen, against a free limit of 100,000 a day. The app uses `dart:io`'s WebSocket, which Android and iOS both have, so no new package. The token goes in a header, not the address, so it isn't logged. Each connection is closed while the app is in the background. The server caps study-time updates at 30 a minute per person, and live connections at 5 per person.

## The study tools use gpt-6-luna (2026-12-21)
The owner asked for it, and OpenAI turns gpt-4o-mini off on 2027-01-14, naming gpt-6-luna as its replacement. It's also cheaper per token: $0.10 per million read and $0.50 written, against $0.15 and $0.60. It thinks before it answers, and thinking is billed like writing, so the app asks for `low` effort: enough to check a quiz's answers while staying quick. The server passes on only `none`, `low` or `medium`, since more costs more, and keeps allowing gpt-4o-mini for older copies of the app until OpenAI turns it off.

## How many, and the notes' language (2026-12-21)
The owner wanted 50-question quizzes and 50 flashcards from a long PDF. Asked for "about 50" flashcards, gpt-6-luna made 77 to 91. Asked for exactly 50, it made 52 to 57. A `maxItems` limit in the answer's shape held it to 50, but it then stopped at chapter 11 of 12, because the AI goes through the notes in order and spends more on the start. So the app asks for the number, spread over all of the notes, and when there are more, it leaves some out from all along the list.

Asked only to write in the notes' language, it wrote summaries of English notes in Spanish or Italian, four times out of four with a firmer rule. A reminder placed after the notes still failed once in four. Naming English worked, but the app can't assume English. So every answer starts with a `language` field, the language the notes are mostly in, and the AI then keeps to it: eight summaries out of eight came out in English, and a note in Filipino was summed up in Filipino.

## Fair shares, and reusing the notes (2026-12-21)
OpenAI keeps the start of a request for about half an hour and reads it again for a tenth of the price when the next request starts the same. The answer's shape counts as part of that start: in a paid test, the same notes with a different shape reused nothing. So the summary, flashcards and quiz all send what the AI is told about the notes, then the notes, and one shape with room for all three answers; what to make comes last. Storing costs a quarter more than reading for gpt-6-luna ($0.125 against $0.10 per million), which the app didn't count before, so the first request on some notes costs a little more and the ones after it much less.

Told only to spread cards over the notes, the AI gave the start more. Cutting the notes into runs of pages by their text and naming each run's share worked: on a 50-page PDF, every run got its share give or take one or two. A summary told to cover the notes evenly came out half as long again without being more even, so it isn't told that. With all four quiz choices written at once, the right one was the longest in about half the questions, even when told not to; written right after it, the wrong ones match it.

## The website on GitHub Pages (2026-12-20)
Google won't publish the Drive consent screen without a home page and a privacy policy, and the Play Store will want a privacy policy too. GitHub Pages hosts both for free at qwerty7605.github.io/LockIn-Z, from the `gh-pages` branch. That branch holds only the website, so it has its own history instead of coming from `develop`. The privacy policy says what leaves the device: a notebook's text for the study tools (through `server/ai` to OpenAI), the name and study time for Study with friends, and backups to the user's own Drive. It's updated with any change to those (on 2026-12-21, for Study with friends).

## Reading aloud (2026-12-27)
Our own code on Android's `TextToSpeech`. Rejected: `flutter_tts` (MIT). It can pick voices that send the words to the internet, doesn't pause for calls, and can't go on with the screen off, so most of the work would still be ours. The voice is the phone's own, free and offline.

## Reports of what the AI wrote (2026-12-27)
They go to our server, not by email. Google Play's rule for AI apps wants them sent without leaving the app. The server only takes them in: with no way to read them from outside, there's none to break into.

## Links on pages (2026-12-28)
- A link is typed text with a place to go to, not a new kind of thing on the page: moving, coloring, undo, stickers, files, backups and versions all work with it as they are.
- It names the page by its ID, not its number, so it still leads there after pages move.
- Another notebook opens in place of this one, with "Go back", rather than on top of it: the same notebook open twice would save over itself.

## Tables on pages (2026-12-28)
- A table is typed text with a look (`PageTable`): a line for each row, tabs between cells. Search, copying, the study guide, reading aloud, undo, stickers, files and backups read it with nothing of their own to learn, and older versions of the app show its words.
- It's filled in on a screen of its own, not on the page: cells on a phone's page are too small to type in.
- No formulas: it's for notes, not a spreadsheet.

## Styles for typed text (2026-12-28)
- What a text says stays plain, and how it looks is kept beside it (`TextLook`): search, the study guide, reading aloud and older versions of the app read it as before. Bullets, numbers and checkboxes aren't letters of it, so they never end up in a search or a flashcard.
- Our own code rather than a rich text editor's package: those bring a document format and a page of their own, while ours has to be drawn on a canvas, turned, exported and put in stickers.
- It's typed in a box over the page rather than on the page itself; the owner left that one out.

## A plain calendar (2026-12-29)
The owner found the calendar overwhelming on their phone: dots in several colors, a gray band behind other months' days, and each entry's time, kind, dates and alarm in one line of words. Looked at how Google Calendar, Material's date picker and other calendar apps do it.
- A dot says only that there's something on a day. What it is, is a tap away, and one color can't be mistaken for another.
- Today has a ring and the day picked is filled, as in Material's date picker. The gray rounds of other months' days say "not here" without joining into a shape of their own.
- The columns are as wide as the widest words in them, measured once for the whole list, rather than set widths: times are longer in some languages and with bigger words. The day's plans and "Coming up" share the first column's width, so the two lists line up.
- "Planner" was both this and a kind of notebook. Google Calendar, Samsung's and Apple's all call this a calendar. Only words users read changed; the code, the links that widgets open (`lockinz://planner`) and what's in backups keep the old name, so nothing made before breaks.
- Calendar apps list calendars under the account they come from. Folding them keeps a phone with several accounts to a few lines.

## Checks before saving (2026-12-29)
The owner set an alarm for a time that had passed and only got a notice after saving. The rules since then, for every form:
- What can never work isn't saved, and says why beside its field: a name that's missing, an end before the start. It says so once Save is tapped, or right after the choice that made it wrong, never before the user did anything.
- What would work, but may not be meant, is asked about before saving, and the answers say what they do ("Change it", "Save without it"), never Yes or No. Asking about everything would teach people to tap past it.
- What can't be picked any more is gray in its list and says why ("too late"), rather than missing.
- Deleting one small thing happens at once, with "Undo" after it. Deleting what holds more, or what can't come back, asks first.
- Problems have a red sign and line, and words in the usual color: color alone doesn't tell everyone, and red words are hard to read on dark pages.
- Two entries may still be at the same time: students have those, and the calendar shows both.

## Even pages (2026-12-29)
The owner wants every page symmetrical, choices that don't grow when tapped, and what's common and standard looked up before a screen is built.
- What was uneven came from defaults: Material's lists have 16 at the start and 24 at the end, cards 4 all around, chips and segmented buttons a check mark that takes room only when they're picked. They're set once, in the theme and in `ui/core`, so new pages are even without anyone thinking of it.
- `EvenRow` and `EvenWrap` are render objects, as `LayoutBuilder` can't be used in dialogs, which ask how big their contents would like to be.
- Segmented buttons are for two to five choices, chips for a few more, and a list to open for many or for ones the user makes, such as subjects: it takes one line with two subjects or twenty.
- A button that can't be used now is gray instead of gone, so nothing under a finger moves.
- A field's list opens over the field, as wide as it is (`ListField`). Flutter's own is 16 wider at the start and 24 at the end, so on a phone it ran into the right edge of the screen.
- Fields under each other are 16 apart, and 12 where two share a row (`EvenRow.fields`). A field's name stands on its upper edge, and at 8 it touched the field above. The test that goes through every screen fails below 15.
- Sheets, what slides up from the bottom, had 24 at their sides or 16, whichever came first. All of them open with `showSheet` now, which gives their rows Material's 24, and the test that goes through every screen fails when something in one, or in a question box, is nearer to a side.
- Question boxes are at most 560 wide, Material's own limit, which Flutter leaves out: on a tablet on its side one line of words ran across the whole screen.
- A tool's options were a `MenuAnchor`, which pushes a menu that doesn't fit to the very edge of the screen, over the tools too. `OptionsCard` is placed by our own code: on a phone in the middle with the same room at both sides, and never over the tools.
- Buttons without a frame, boxes to tick and circles to pick have about 12 around them that isn't seen, so a finger finds them. Right at the margin, they'd be further in than everything above them. Rows that end or start in one reach that much further (`rowWithButton`, `rowFromChoice`), and the bars at the top do the same (`actionsPadding`), so what's seen is 16 from both sides. Word buttons have the same 12 at both sides everywhere: Material gives those with an icon 16 at the end, and all of them less with big words. Switches had 4 around them, which the theme takes away. The test that goes through every screen looks for these too.

## Settings (2026-12-29)
The ☰ menu had 18 lines, more than a phone shows. Android's own guide: a menu has the parts of the app people go to, Settings has what's set once and seldom looked at again, and Help comes last.
- What decided where each went is how often it's opened, not what it's about. The calculator and Recently deleted stayed in the menu; colors, backup, storage, the app's lock, widgets, alarms and plans moved.
- Each line in Settings says how things are ("On, 1 minute after you leave the app") or what's behind it, so most visits end there.
- Labels aren't a setting: they're edited where they're used, on the home screen and in a notebook's Labels.
- A backup that failed shows at Settings in the menu, and then at Backup, so moving it hid no warning.
- Back from these pages goes to Settings, as they're under it in the app's addresses too.

## Placing a photo (2026-12-29)
The owner's photos were cut on notebook covers. Covers are almost square and photos aren't, so something has to give; other apps let people move and pinch the photo behind a frame that stays put.
- The place is kept as shares of the picture and a zoom (`PicturePlace`), not as a cut-out copy: cards differ in shape by screen, the photo can be placed again later without losing anything, and it takes a few bytes in backups.
- The whole photo can show as well, with the cover's color beside it, as that's what the owner asked for first.
- The page comes right after picking, and nothing is saved until Done, as with profile photos. The schedule's photo uses the same page instead of a slider that only went one way.
- It can't be brought closer than three times: the copies kept are 1080 pixels, which would look blurred.

## Settings with many photos in a backup (2026-12-29)
A backup's settings were only read back up to 16 MB, and photos on covers and behind schedules are in them. Someone with over a hundred would have had a backup that couldn't be opened at all. Now 64 MB are read, and the photos put in are kept under 56 MB, leaving out the last ones: a cover without its photo is a small loss, the planner and folders in the same file aren't.
- What tells whether the settings changed since the last Google Drive backup is a short print of them. It was a second copy, photos and all, in the database.

## Limits people can picture (2026-12-29)
"15 PDFs a month" said too little: people could take it for 15 files of ten pages, and nothing told them that a summary, flashcards and a quiz are all in it. The server still counts as before; only what people read changed.
- **Pages before paying, percent after.** Before, people ask whether it's enough for them, so both plans say "up to" so many pages (50 for each PDF the server counts), below a list of what can be made, and a table has three examples in percent of each plan. After, they ask how much is left, so it's one percentage and the day it starts again. Other AI apps show it this way too: a bar that fills up, and no counts of anything technical.
- **Used, not left.** The bar and the number say the same: both go up. 100% is only shown once nothing is left, and "less than 1%" instead of 0% once something was used.
- **Before something is made, about how much it will use; after, what it did.** That's how people learn what their own notes use. The first is worked out from how long the notes are, on the phone, and only guesses at handwriting, photos and scanned pages, as reading those takes long. The second is the difference between the two percentages shown, so it always adds up.
- **Not "unlimited".** Some note apps say so, and others have AI in a plan without a word on limits. A limit nobody is told of is a bad surprise, and the AI is paid for by each use.

## Everything free but the AI, at first (2026-12-29)
The owner weighed locking some of the tools from the first day against doing so later.
- **Nothing is locked at launch, and nothing says "free for now".** A new app needs people who try all of it and say what's missing. Only the AI has a plan, as it costs money each time it's used.
- **Pro and Max.** Both have the same tools, and Max more than twice as much of the AI. "Basic" sounded as if something was left out of it. The name "Plus" is kept for later: a plan for some extra tools, without the AI.
- **The app remembers the day it was first opened**, from its first version in the Play Store on. If a plan like Plus ever comes, who was there before it keeps what they had for free, and without that day nobody could tell who that is. It's kept on the phone and in the user's own backups, the earliest of them counts, and it's never sent to anyone.
- **Testers try the AI without paying.** With plans on, the server's variable `FREE_PDFS` gives each phone a free try, so they see the same pages as everyone will.

## Words for every country (2026-12-29)
The app is for students everywhere, so words only the Philippines uses are gone from it.
- **"Study guide", not "Reviewer".** In most countries a reviewer is someone who judges others' work. Other study apps call the same thing, a summary with flashcards and a test, a study guide.
- **Names that fit any school year.** Terms begin in June, August, September or February, and are called semesters, terms or trimesters. A month and a year are right everywhere, and tell one schedule from the next.
- **Holidays stay the Philippines' own for now.** Their rules are written in the app, which can't be done for every country. The phone's calendar has them for most countries, and the app shows it.
- **Prices need no change.** They come from the shop, in the user's own money.

## Release builds shrink the Android code (2026-12-30)
From February 15, 2027, Google Play may show an app less, or with a warning, if it has 10 MB of Android code or more and leaves it as it is. This app had 26 MB of it, nearly all from libraries.
- **R8 is on, with Flutter's own settings.** The Android code went from 26.2 MB to 5.6 MB, below the size where that rule starts, and the installed app is about 6 MB smaller. The app's own screens are Dart, which was always compiled and shrunk separately.
- **What broke handwriting to text in 2026-12-18's try is understood now.** R8 found a field that is set once, to true, and took it for always true. But ML Kit's random number maker is asked for its seed before that field is set, by the class it's built on, so it refused and the app closed. `android/app/proguard-rules.pro` keeps the fields of such classes. Two more rules keep what is only found by name: the parts of ML Kit that start by themselves, and the alarm's sounds and icon (`res/raw/keep.xml`).
- **Names in the app's own Kotlin stay**, so that a crash report can be read without a key file. Reports about libraries need the build's `mapping.txt`, which is kept with each build that's given out, not in this repo.
- **After adding or upgrading an Android library**, try a release build on a phone: a build that works in tests and while developing says nothing about this.

## Floating windows drawn by the app itself (2026-12-30)
Android has two ways of its own to float something, and neither fits.
- **Its pop-up windows** float a whole app, not a part of one, and phones differ: some have them, some hide them in settings, and iPhones don't have them.
- **Drawing over other apps** needs a permission that's off by default and that people are warned about, since it can be used to trick them. Google Play asks what it's for.
- **So the app draws the windows**, over its own screens. They work the same on every phone and tablet, need no permission, and stop where the app does: they don't float over other apps.
- **The calculator floats over the whole app, web search only over the notebook** it belongs to, as pictures and words from a website go on that notebook's page.
- **The calculator lets a notebook have the keys** of a real keyboard: it's used next to typing.
- **What's put on the page goes beside the windows** (`FloatingWindow.onScreen`), in the biggest part of the page they leave free, so nobody looks for it behind one.
- **A website is in one place at a time** (`OnePlace`). While a screen slides away its website would be in two places, which Android refuses: the window stayed blank. The pretend website in the tests refuses it too.

## A long menu gets parts, opened in place (2026-12-30)
A notebook's ⋮ menu had more than 30 lines, and people read a list like that from the top each time.
- **What's opened most stays in the menu**, and the rest is behind four lines that say what kind of thing is there. A part opens where the menu is, with a line back. That's how Android's own menus open theirs on phones, where a second menu beside the first has no room.
- **One level only.** A part never has parts.
- **Nothing was taken out**, and a tool that's used all the time can still be put on the toolbar.

## A ruler that nothing goes through (2026-12-30)
- **Ink stops at its edge on both sides**, as with a ruler on paper. The rulers that come with Windows and iPads do this, so it's what people expect. Before, only lines that began near an edge followed it.
- **It never jumps to an angle by itself.** Where other apps do that, people ask how to turn it off, since 44° can't be set. The usual angles are one tap away instead, and can be felt.
- **A dial besides two fingers**, for a single degree, for people who can't use two fingers, and for a mouse.
- **The side a line is on never changes.** It's settled where the line starts, so a fast stroke right across the ruler can't come out on its other side.
- **Its length shows by the pen, not on the ruler**, since that's where people look while they draw. The marks alone would do on paper, but a hand covers them on a phone.
- **Inches only where the phone's clock and language both say it's in the United States.** Phones all over the world are set to American English, so the language alone would give most people the wrong one.

## A protractor and a compass (2026-12-30)
- **The protractor draws angles too, with an arm that lines run along.** With one that can only be read, as on paper, people have to mark a dot, move it away and find the dot with a ruler.
- **The compass is a circle to draw along, with the pen that's picked.** So all three tools work the same way, and a part of a circle is as easy as a whole one.
- **It holds only lines that start near its circle.** Much is drawn inside circles, and the protractor and ruler are there for what mustn't be crossed.
- **Lines to draw along are grooves**, two thin lines with room between them, so that the ink shows in them at once.
- **No set square.** The ruler turns to every angle one has, and a fourth tool only makes the list longer.
- **Lines round the compass aren't steadied**: that takes the middle of points near each other, which makes circles smaller.

## A notebook to try things in (2026-12-30)
- **A real notebook, not slides.** People skip those, and forget what they said by the time they need it. In a notebook they do it once themselves, when they like.
- **It isn't opened by itself.** Whoever knows what they want makes their own notebook right away.
- **It's drawn by the app, not kept as a file**, so its words and the names of the buttons in it are checked with the rest of the app.
- **Its lines and pictures are shapes, not pen strokes.** The app would take those for handwriting, and ask to download a language to read them.
- **It's in English, like the app**, in short sentences and with few words that need looking up.

## What a new user trips over (2026-12-30)
- **A button below the last page, not a page that adds itself.** Scrolling past the end to look for something would leave empty pages behind.
- **Back closes one thing at a time, the arrow leaves.** That's what Android's Back does everywhere, while the arrow says where it goes.
- **Entries in the calendar follow the class they came from.** They're one thing to the user. Only what they changed there by hand stays as they left it.
- **The download for handwriting is asked for when something needs it**, with what it's for. At the first start it would be one more question before anything is written, and 20 MB for people who only type.
- **The study guide asks before the AI reads anything**, since making it again would take from the user's plan. Leaving handwriting out is one tap.
- **Share asks one question.** The file for this app is what a friend who has it wants, and is useless to everyone else.
- **What someone deleted comes back without a question.** The question for a notebook that's already here only confuses about one in Recently deleted, which nobody sees. It makes room for the backup's copy, unless it was changed later: then it stays where it is, so nothing is lost.
- **A bar that scrolls says so**, with an end that fades. The buttons could also be made smaller until all fit, but they are as narrow as a finger can hit.

## Names under the icons (2026-12-30)
- **Icons get a name, whoever designs them.** Only a few are known to everybody, such as the magnifying glass. In tests people know what an icon does far more often with a word beside it.
- **They show from the start, with one switch to hide them.** Whoever needs them wouldn't find a switch that turns them on.
- **Fewer tools fit on a phone at once, and the bar slides.** Two rows of tools would take that from the page. Half a button at the end shows that there's more, better than a fade does.
- **One size for all names of a bar.** Fitting each one by itself made "Bookmark" smaller than "Undo" beside it.
- **Only in notebooks.** The home screen's few icons are the ones people know, and a tablet's menu has names.

## A guide for new people (2026-12-30)
- **Short, and one thing at a time**: three on the home screen and four in a notebook, each when that screen is there. Tours of more than a few steps are left halfway.
- **It can be skipped at any time, and seen again when someone asks for it.** Tours that people start themselves are the ones they finish.
- **A tap in the dark does nothing**, so a touch by accident doesn't skip anything. A tap on the thing itself goes on, and on the notebook opens it, as the card says.
- **It counts as seen once it starts.** Should it ever fail on some phone, that phone's app still opens the next time.
- **Our own code, not a package**: it has to follow what it lights when a phone is turned, fit any size of text and work with a screen reader, and it's one file.

## Ready-made toolbars (2026-12-30)
- **They're in +, over the tools**, where people are when they wonder what to put on the bar. Asked at the first start, it would only be in the way.
- **Three, and the one everybody starts with.** More would be another list to choose from, and that's what the tools under them are.
- **They only fill the bar.** Nothing remembers which one was picked, so a changed one is simply the user's own.

## Adding tools from the toolbar itself (2026-12-30)
- **A + at the end of the toolbar** is where drawing apps have it, and where people look when a tool is missing from the bar. ⋮ is for what's used seldom.
- **It opens a sheet with all the tools, not a list to search**: a picture and a name each, as with the apps of a phone. A tap adds or takes off right away, so there's nothing to save.
- **It isn't for using a tool once.** A tile that did that and also stayed on the toolbar would do two things with one tap. A tool's button is put there first, and a tap on that uses it.

## Two toolbars (2026-12-30)
- **A second bar rather than folders of tools, or pages of them, on the one there is**: everything stays one tap away. Few apps have one, so it's off until it's asked for.
- **It starts empty**, with a + that says "Add tools". Moving half of the first one there by ourselves would only be a guess at what someone wants where.
- **A tool is on one of them, not on both.** The same button twice takes room, and that was what the second one is for.

## Three places instead of one long menu (2026-12-30)
- **Each thing is where it's looked for**: tools at the toolbar's +, pages at the page number, and the notebook itself in ⋮. The same thing isn't in two menus, so there's one place to learn.
- **The page number has an arrow**, since a number alone doesn't look like something to tap.
- **How the tools write and draw is beside adding and arranging them**, not in the app's own settings: it's changed while writing, to try it out at once.

## The menu at the side on tablets (2026-12-31)
- **Icons with names, always there, as Google advises for tablets.** Phones keep ☰: there it would take a fifth of the page.
- **All 11 parts, though 3 to 7 are usual.** With the rest behind a "More", that would be one more thing to learn, and what's rarely needed is apart from the others, at the bottom.
- **Not in a notebook.** The page needs the room, and a tap beside it while writing would leave the notebook.
- **Our own widget, not Flutter's `NavigationRail`**: that can't have parts at the bottom that show where one is, nor get closer together to fit a small tablet on its side.
- **It's part of each page, and not a frame around all of them** (go_router's `ShellRoute`): sheets, questions and notebooks cover it by themselves, and everything that asks whether its page is in front goes on working. As only what's beside it fades, it looks like one that stays.

## Writing sounds are recordings (2027-01-02)
- **Not made by the app any more.** Filtered noise never sounds like a tip on paper. A model that names sounds, run on the developer's laptop only, took the old ones for rain or static and never for writing. The new ones it takes for writing, rubbing or scratching.
- **Only recordings anyone may use for anything (CC0)**, so they can be in an app that isn't open source, and nobody has to be named. Where they're from, in case someone asks:

| Sound | Recording | Made by | From |
|---|---|---|---|
| Ballpoint | writing - pen 01 | Anthousai | freesound.org, 337086 |
| Fineliner | Coloring with a marker | Joseph Sardin | bigsoundbank.com, 1426 |
| Fountain pen | Writing with Fountain Pen Nib | black_trillium | freesound.org, 397282 |
| Quill | Quill pen writing on hard paper various speed | marcoman89 | freesound.org, 194905 |
| Pencil | Pencil #1 | Joseph Sardin | bigsoundbank.com, 0221 |
| Soft pencil | Pencil Scratch 2 | OwlStorm | freesound.org, 320154 |
| Crayon | crayon | KaterinaGalasova | freesound.org, 461928 |
| Charcoal | drawing with charcoal | digital.arts.MA | freesound.org, 729110 |
| Chalk | Chalk on Blackboard | Joseph Sardin | bigsoundbank.com, 0541 |
| Brush | painting_1 | ssalo | freesound.org, 482891 |
| Marker | Permanent marker | Joseph Sardin | bigsoundbank.com, 0220 |
| Highlighter | 1_Highlighter | 15GPanskaZacekSamuel | freesound.org, 461809 |
| Eraser | erasing with eraser on paper | 123jorre456 | freesound.org, 46627 |

- **None made by an AI.** One that looked right turned out to be, on its page: it isn't clear who such a sound belongs to.
- **Each is a loop of 4 seconds**, joined from the parts where the tip moves evenly, without the turns, where it's silent: those come from the user's own hand. All are equally loud.
- **As MP3s of 128 kbit/s.** SoLoud reads those and WAV, which would be five times the size; its other decoders are left out. An MP3 is exact but for its very edges, so each file has a tenth of a second of the loop's end before it and of its start after it, and only what's between is played.
- **The pitch stays the same.** Going up and down with the speed, as the old ones did, is what made even real pens sound like a machine. How loud it is follows the speed to the power of 1.5.
