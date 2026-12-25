# Security

LockIn Z holds people's notes, recordings and study plans. This says what it's protected from, how that's tested, and what to check with every change so it stays that way.

## Found a problem?
Please tell us privately: on GitHub, open the **Security** tab and choose **Report a vulnerability**. If that isn't there, open an issue that only asks for a private way to write, without saying what you found.

## What it's protected from

| Where it comes from | What someone could try | What stops it | Tested in |
|---|---|---|---|
| **Notebook files, backups and PDFs** from other people | Values that crash or freeze the app, files that unpack to fill the phone, names like `../../notes` that overwrite other files, another notebook's IDs | Every value is checked as it's read and brought within what the app can show (`outside_values.dart`, `outside_text.dart`, `CheckedJson`). Archives have limits. Files are kept by ID, never by the name they came with, and never replace one that's here. | `test/security/`, `notebook_file_repository_test.dart` |
| **The backups on the phone**, and folders picked to bring notebooks back from | Files put there by someone else: a backup that names files outside its folder, or replaces files here; names that mislead; sign-ins ending up in a file others can read | A backup is read like any notebook file from someone else. It can only name files in its own folder, which are checked like the rest and added, never put in place of one that's here. Only files with an honest name are listed. The app deletes only backups it made itself. What goes in is a fixed list, without the key that proves who someone is to Study with friends. | `backup_test.dart`, `backup_place_test.dart` |
| **PDFs made to close the app** | Filling the memory, or never ending | A drawing that takes 2 minutes is given up. A note says which PDF is being read, so one that closed the app is left out next time, until the user asks for it (`pdf_readings.dart`). | `pdf_readings_test.dart`, `pdf_test.dart` |
| **Pictures and fonts** | Small files that unpack to gigabytes, damaged ones | The size a picture says it has is read before it's opened (`picture_bytes.dart`), also for pictures picked as pages, and for covers and photos behind class schedules, which are made small and lose where they were taken. The app goes back to unfinished pages when it starts, so a photo that closed it twice is left alone, and the user is told. Fonts are read by our own code first, and only so many are taken. | `photo_test.dart`, `picture_bytes_test.dart`, `font_file_test.dart`, `schedule_photo_repository_test.dart`, `scan_repository_test.dart` |
| **Class schedules and their designs** in backups | Names, colors, sizes or so many classes that the picture never gets drawn, which would close the app each time it's opened | Every choice of a design has limits, and so do the letters of a name, the marks on a letter and the classes of a day. | `settings_test.dart`, `schedule_drawing_test.dart` |
| **Other apps** on the phone | Opening LockIn Z in odd ways to close it or show something else, files with sneaky names, files that never end | Only the first screen can be opened from outside. What it's sent is set aside unread, and only looked through for a notebook file on a thread of its own, which copies the file with limits (`MainActivity.kt`, `FileCopies.kt`). | `project_test.dart`; by hand |
| **Someone with the locked phone** | Getting into the notes through an alarm, or reading what's planned | Only the alarm's own page shows over the lock screen. It has Stop and Snooze and opens nothing (`AlarmActivity.kt`), and says just "Alarm" when the phone hides what notifications say. Other apps can't set, stop or open alarms, or start the service that plays them (`AlarmService.kt`), which ends by itself after 3 minutes. | `project_test.dart`; by hand |
| **Someone with the unlocked phone**, when the user has the app locked | Getting into the app, or seeing the notes for a moment as it opens or in the list of recent apps; setting the clock back; Back, keys, screen readers, dragging something in; taking the lock off for later | The phone asks for its own fingerprint, face or PIN, and the app only hears whether it was right (`AppLock.kt`). What's open is covered before it leaves the screen. Nothing under the lock is drawn, read aloud or touched. The time away is counted on a clock nobody can set. Turning the lock off, or having it lock later, asks first, and no backup can do it. | `app_lock_test.dart`; by hand |
| **Websites** in web search | Pretending to be another website, pop-ups without end, pages that freeze the app, reading its files, listening in | Only https. Websites that can't prove who they are aren't opened. The address box always shows the real website's name. Pages get no files, microphone, camera or location, and can't send the app anything: they only answer what it asks. One that crashes or hangs ends by itself (`WebPageGuard.kt`). | `browser_view_model_test.dart`; by hand |
| **Text from anywhere**: friends' names, the AI, the phone's calendar, websites | Half an emoji, a word of 200,000 letters or letters that turn the line around, any of which can keep a screen from being drawn; orders to the AI hidden in a PDF or a picture | Text is made drawable as it comes in. The AI can only write text: it can't open, send or change anything. | `text_test.dart`, `outside_text_test.dart` |
| **The server** (`server/ai`) | Taking the OpenAI key, using it for free, running up the bill, spamming friends, passing for somebody's friend | The key is only on Cloudflare. Only requests like the app's pass, and only until they've cost what's allowed (`limits.js`). Friends have limits for asking, renaming and looking. Nobody can take a name and code that look like someone else's, or that someone else had in the last 30 days (`friends.js`). | `server/ai/test/` |
| **People on the same Wi-Fi** | Reading or changing what's sent | Everything goes over https, and no code accepts a false certificate. | `project_test.dart` |
| **What the app is made from** | A changed package or build step, a key in this public repo | Packages, GitHub's steps and Gradle are pinned by their fingerprints. On every push and every week, all of them, with the Android libraries they bring along, are looked up in osv.dev's list of known weaknesses. | `project_test.dart`, `tool/known_weaknesses.py` |
| **What the user shares** | Finding out where a photo was taken | Photos lose that when they're added, and again in notebooks made to share. | `picture_bytes_test.dart` |

## With every change
Ask: **what could someone do with this who wants to do harm?** Then:
- **Something new is read from outside** (a file, a website, another app, the internet, the AI): check it where it comes in. Numbers, times and IDs go through `outside_values.dart`, text through `outside_text.dart`. Never use a name from outside as a file name.
- **Notebook files or settings hold something new:** add it to `goodNotebook()` or `goodSettings()` in `test/helpers/`. The tests in `test/security/` then put every bad value there by themselves.
- **A new screen:** add it to the list in `text_test.dart`.
- **A new permission, or something other apps can open:** `project_test.dart` fails until its list says so. Add it only if there's no way without.
- **A new package:** its license, who makes it, whether it works on iOS, and that this version is at least a week old. Then `python3 tool/android_libraries.py` (after building the app) and `python3 tool/known_weaknesses.py`.
- **The server:** assume the request comes from an attacker. Limit how long, how often and how dear it can be, and refuse when unsure. Add a test for each.
- **Something new is sent off the phone:** update the privacy policy (branch `gh-pages`).
- **Tests that fill memory or never end** run with a memory limit, never bare.
- Write the test that attacks it before calling the change done, and fix a weakness before describing it here: this repo is public.

## Now and then
- **Packages, wrangler, Gradle and GitHub's steps** are pinned, so they get no fixes by themselves. When `known_weaknesses.py` fails, or every few months, take newer versions that are a week old. Then look whether its `KNOWN` list can be shorter. A pinned step's comment says its version; copy the new version's full commit ID from its releases page.
- **PDFium** comes inside `pdfium_dart`, and osv.dev doesn't know its version. Compare the one in the package's changelog with the PDFium fixes in Chrome's releases, and upgrade when the package has them.
- **Flutter:** read the release notes' security fixes when upgrading.

## Known limits
- PDFs, pictures and fonts are read by code inside the app, as in most apps. Android keeps the app itself apart from others and from the phone.
- A PDF that takes all the memory still closes the app the first time it's read. Nothing is lost, and importing one leaves nothing behind.
- Backups and copies in the phone's Documents folder, and files the user shares, can be read by whoever can look through the phone's files, and by apps the user lets see all of them. The Backup screen says so, and backing up can be turned off there. A password would protect them, but whoever forgets it would lose everything just when they need it.
- A phone that's unlocked shows its notes, unless the user turns on App lock. That keeps others out of the app, not out of the phone's files: see the copies in Documents above. Reminders, alarms and home screen widgets still show, and the app says so.
- Anyone can use up the server's free requests for a day, or what the study tools may cost. That costs no more than the limits on Cloudflare and OpenAI allow, and only the study tools and friends stop.
- Someone who stops sharing with friends gives up their name and code at once, as the server deletes all it has of them. The app says so first.
- Until the first release, builds are signed with a debug key. A release needs its own, kept safe in two places.
