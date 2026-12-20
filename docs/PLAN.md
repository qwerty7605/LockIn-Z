# Plan

Build in this order, one part at a time, starting each only when the owner says so. Update the status column as parts start and finish. Part 8 was added later and is built before Part 5 at the owner's request. Part 7 was built before Part 6, which waited for the owner's AI choice.

| # | Part | Status |
|---|---|---|
| 0 | Repo setup: git, LICENSE, agent docs | Done (2026-12-16) |
| 1 | Canvas, drawing tools, colors; notes saved in SQLite | Done (2026-12-16); waiting for the owner's tests |
| 2 | PDF: import, annotate, export | Done (2026-12-16); waiting for the owner's tests |
| 3 | Voice recording and playback | Done (2026-12-16); waiting for the owner's tests |
| 4 | Moving notebooks: export/import files, Google Drive backup, a folder on the phone | Done (2026-12-17); waiting for the owner's tests and Google Cloud setup |
| 5 | Handwriting to text, with user fonts | Done (2026-12-17) in `develop`; waiting for the owner's tests |
| 6 | Study tools: summaries, quizzes, flashcards, FSRS | Done (2026-12-19) in `develop`; waiting for the owner's tests |
| 7 | Web search (in-app browser) | Done (2026-12-19) in `develop`; waiting for the owner's tests |
| 8 | Images: drop them from other apps or insert them, move and resize; paste, crop, turn, stickers | Done (2026-12-17); all steps combined in `develop`, waiting for the owner's tests before it goes into `main` |

Also in `develop`: the owner's colors on an always-light, mostly white look, and the app icon made from the owner's drawing (both 2026-12-19; see `docs/DECISIONS.md`).

## Next
Every part above is built. What's left, in order:
1. The owner tries `develop` on their phone, their tablet and the emulators. Then it's merged into `main` (`git merge --no-ff develop`), when the owner says so.
2. Google Drive: sign-in stays off until the owner finishes the Google Cloud setup in `docs/GOOGLE_DRIVE.md` and the app is built with the client ID. Then backup and restore need a test on a phone.
3. Before the app goes to more people, none of it decided yet: usage limits on `server/ai`, a release signing key (release builds use the debug key for now), database migrations from then on, a Play Store listing and privacy policy, and a test on Android 10 or earlier.
4. iOS, later: it needs a Mac or a cloud Mac, and Apple's developer account ($99 a year).

## 1. Canvas, drawing tools, colors
Seven steps, each pushed as its own branches. The owner tests them together later, on emulators and a stylus device, so steps don't wait for testing.
1. Setup: Flutter project, MVVM folders, SQLite database, notebook list and a blank page, for phone and tablet. Done (2026-12-16)
2. Pen: smooth pressure-sensitive writing, palm rejection, undo/redo, autosave. Done (2026-12-16)
3. Tools: pencil, brush, highlighter, stroke and partial erasers, sizes. Done (2026-12-16)
4. Shapes and lasso: draw shapes; select, move, resize and recolor ink. Done (2026-12-16)
5. Paper and pages: blank, lined, grid and dotted paper, multiple pages, zoom and scroll. Done (2026-12-16)
6. Colors: palettes, color wheel, hex input, eyedropper, recents, favorites. Done (2026-12-16)
7. Hand button in the tool bar, so one finger scrolls instead of drawing. Branch `feature/hand-button`, on top of Part 8. Done (2026-12-17)
8. Familiar icons, from Lucide, for the tools, bars and menus. Branch `feature/standard-icons`, on top of `feature/phone-folder`. Done (2026-12-17)
9. Toolbar position: top, bottom, left, right or floating. Branch `feature/toolbar-position`. Done (2026-12-17)
10. Stretch selected ink, shapes and images from any side, and resize them from any corner. Branch `feature/stretch-selection`. Done (2026-12-17)
11. Perfect shapes: holding still at the end of a stroke turns it into the line, circle, ellipse, box or triangle it looks like; and tools can be set to draw only straight lines. Branch `feature/perfect-shapes`. Done (2026-12-17)
12. Tape: strips that hide what's under them until tapped, for learning by heart. Branch `feature/tape`. Done (2026-12-17)
13. Paper to the user's liking: space between lines or dots, paper color and line color, for a page or all of them. Branch `feature/custom-paper`. Done (2026-12-18)
14. Many more shapes, in six groups: lines and arrows, basic, 3D, graphs and math, symbols, science and diagrams. Branch `feature/more-shapes`. Done (2026-12-18)

Notes:
- Tools: pen, pencil, brush, translucent highlighter, stroke eraser, partial eraser, sizes, shapes, lasso, undo/redo.
- Paper: blank, lined, grid, dotted; 2 to 15 mm apart, in half millimeters. Colors from presets or the wheel; line colors suit the paper unless picked. New pages copy the page they're added after; new notebooks start white and blank. Pages from PDFs keep the PDF's color, and "Use on all pages" leaves them alone. Changing paper can't be undone with the undo button.
- Dark paper: highlights are drawn without multiplying, so they show, and the paper sheet says to pick a light ink. Ink already on the page keeps its color.
- Shapes: each is one line that goes back over itself where it branches (`shapes.dart`), so it's selected and erased as one. To add one: a value in `ShapeKind` and its lines in `shapes.dart`; the picker draws its own icon from them.
- Colors: preset palettes (pastel, highlighter, Material, colorblind-safe, dark), color wheel, hex input, eyedropper, recents, favorites.
- Fingers: two always scroll and zoom. One draws, or scrolls while the hand in the tool bar is picked. Picking a tool takes over from the hand until a pen has been used; from then on the hand stays picked with any tool, so fingers scroll while the pen writes. "Draw with finger" in the editor's menu is the same setting.
- Separate phone and tablet layouts.
- Resizing: corners keep the proportions and scale line widths; sides stretch one way and leave line widths alone. The frame of an image selected alone is tilted with it, so it stretches along its own sides. Small selections show fewer handles, so there's room to move them.
- Perfect shapes: on by default after 0.6 seconds; "Drawing settings" in the editor's menu turns it off or sets 0.2 to 2 seconds. Works with every drawing tool. Dragging on without lifting moves the end of a line or resizes a closed shape. Anything else, such as handwriting, stays as drawn. Lines within 4 degrees of level or upright become exactly so.
- Straight lines: a switch for each tool, in its options and in "Drawing settings". Straight pencil and highlighter strokes keep those tools' look (`pencilLine`, `highlighterLine`), which is why notebook files and Drive backups are now format version 3. Versions 1 and 2 still open.
- Tape: drawn like ink (straight strips unless "Straight lines" is off), and covers everything put on the page before it. A tap shows what's under it, and another covers it again, with any tool but the eraser, which removes it. The tape tool's options show or cover all the notebook's tape at once. Which tape is showing isn't saved, so it all covers again when the notebook is next opened. Exports hide what's covered and leave out tape that's showing what's under it.
- Toolbar: "Toolbar position" in the editor's menu puts it along any side, or floating over the pages, dragged by its handle and turned by tapping the handle. Remembered on this device and left out of backups. Until the user picks, phones have it at the bottom and tablets at the top. The bar holds only the hand and the tools; each tool shows its color as a dot. Picking a tool opens its options (size, colors, and the rest) in a card right beside it, toward the pages; tapping the picked tool again opens or closes them, and touching the page closes them and still draws.
- Pressure, tilt and palm rejection need a real stylus device; the emulator can't test them.
- The colorblind-safe palette is Okabe and Ito's. The eyedropper picks the color of the ink under the touch, not of screen pixels.
- Data rules, needed for Part 4 and any later sync: every notebook, page and stroke gets a UUID and an updated-at time, and ink is stored as vector points (position, pressure, tilt, time), never as images.

## 9. Owner's requests, 2026-12-20
Asked together; each is its own branch from `develop`.
1. Tool options beside the tool: picking a tool opens its size, colors and options in a card next to it, instead of at the far end of the bar. Branch `feature/tool-options-popup`. Done (2026-12-20)
2. Folders and organizing: folders inside folders, with names and colors; notebooks and folders move between them; deleting a folder keeps what's in it. The + button makes a notebook or folder, imports a PDF or opens a notebook file, in the folder that's open. Notebooks can be pinned to the top, sorted by last edited, name or newest, and searched by name. Branch `feature/folders`. Done (2026-12-20)
3. Version history: a copy of the notebook is saved when it opens (if something else changed it), every few minutes while it changes, when the app goes to the background and when it closes; More options → Version history lists them by day, and each can be opened as a new notebook or brought back (the notebook as it was is saved first). Every copy from the last day is kept, then one a day for a month, then one a week, at most 60 per notebook. Kept on the device only. Branch `feature/version-history`. Done (2026-12-20)
4. Undo that still works after the app is closed: the newest 100 undo and redo steps of each notebook are saved two seconds after the last change, when the app goes to the background and when the notebook closes, and come back when it opens. Images that undo can bring back keep their files. Branch `feature/lasting-undo`. Done (2026-12-20)
5. Saved sizes and more kinds of ink: each tool with a size (the eraser too) has sizes saved for one tap, three to start and up to six; the pin button saves the size now, holding a saved size removes it. The pen can be a ballpoint, fineliner, fountain pen or calligraphy pen, and the brush a brush pen or marker; each tool remembers its pick. Its colors start with seven common ones until the user has favorites. Notebook files and backups are format 6. Branch `feature/pinned-sizes`. Done (2026-12-20)
6. Math handwriting to text: waiting on the owner (it would use the AI server, a small cost each time).

## 10. Owner's requests, 2026-12-20 (second list)
1. Recently deleted: deleting a notebook puts it in Recently deleted (menu → Recently deleted) for 30 days, with Undo right after; from there it's restored to its folder or deleted for good, and Empty deletes all. Older ones are deleted for good when the list opens. Branch `feature/recently-deleted`. Done (2026-12-20)
2. Study timer: a focus timer (25 minutes of focus, then a 5-minute break, and a 15-minute break after 4 rounds; all can be changed) in the notebook list's top bar and the notebook's More options. While it runs or is paused, the time left shows in the top bar of the list and of every notebook; tapping it opens the controls (start, pause, skip, stop) and today's focus time. It keeps counting while the app is closed, since it's saved with its end time; when a part ends the phone buzzes and a message offers the next one. Branch `feature/study-timer`. Done (2026-12-20)
3. Search inside notes: the list's search now also looks through the words on every page (PDF text, typed text and handwriting) and lists the pages it finds under "In your notes", with the words around each match highlighted; tapping one opens the notebook at that page. Each page's words are read once, on the phone, and kept in the `page_words` table; opening search reads only pages that changed since, with a progress bar. Handwriting in a language not on the phone is skipped and the search says so; it's read once the language is downloaded. Not in backups (it's rebuilt on the phone). Branch `feature/note-search`. Done (2026-12-20)
4. Planner: the calendar button in the notebook list opens a month calendar with each day's classes, exams, due dates, study sessions, events and to-dos (colored dots), the chosen day's list, and "Coming up" (exams and due dates in the next two weeks). Entries can be all day or timed, repeat every week (classes), link to a notebook (tapping opens it), carry notes, and be ticked off. Reminders (at the start, 10 or 30 minutes, an hour or a day before) come as phone notifications even with the app closed; weekly ones are set eight weeks ahead and moved on each time the planner opens. If the phone hasn't allowed exact times, a card offers to. The study timer also notifies when a part ends. Uses `flutter_local_notifications` (BSD-3) and `timezone` (BSD-2); `compileSdk` is 37 for it. Kept on the device; not in backups yet. Branch `feature/planner`. Done (2026-12-20)

## 11. Owner's requests, 2026-12-20 (third list)
1. Page overview: More options → All pages shows every page small. Tap one to go there, hold and drag one to move it, or pick pages and delete them. Branch `feature/page-overview`. Done (2026-12-20)
2. Labels and covers: a notebook's menu → Labels gives it colored labels (made right there); they show on its card, and a bar of labels at the top of the list shows one label's notebooks from every folder. Menu → Labels renames, recolors and deletes them. A notebook's menu → Cover picks a color or a picture from the phone, kept small (720 pixels) in the app's `covers` folder. Labels and covers are saved with the folders (`library` setting). Branch `feature/labels-covers`. Done (2026-12-20)
3. Search inside a notebook: More options → Find in notebook opens a bar over the pages. It finds words in the typed text, handwriting and PDF text (the same kept words as the list's search, reading only changed pages), shows "2 of 5" with the words around the match, and the arrows go to each page that has them. Branch `feature/find-in-notebook`. Done (2026-12-20)
4. Backups: Drive backups and "Back up everything" files now carry the planner, the focus time logged, and cover pictures (labels and covers already travel with the folders). Restoring keeps the newer copy of each planner entry and the most focus logged on each day. Version history stays on the phone: up to 60 copies per notebook would make backups many times bigger. Branch `feature/backup-more`. Done (2026-12-20)
5. Study time: the study timer's sheet → Study time opens totals for today, this week and this month, the streak of days in a row, and a bar chart by week (days), month (days) or year (months), with arrows to earlier periods and the daily average. Focus time is now kept for 800 days instead of 60. Branch `feature/study-stats`. Done (2026-12-20)
6. Study with friends, like YPT: menu → Study with friends (also from Study time). The user picks a name and gets a number (`Mia#4821`); friends add each other by name and number, and a request must be accepted. Friends see who's studying now (the study timer's focus is running) and are ranked by study time today, this week or this month, refreshed every 30 seconds while open. The app sends the timer's state 2 seconds after it changes. Served by `server/ai` under `/v1/friends`, in one Durable Object with SQLite storage (free plan). The name's token stays on the device and isn't backed up, so a reinstall means joining again. Branch `feature/study-friends`. Done (2026-12-20)
7. Home screen widget (Android): "LockIn Z today" shows the date, today's planner entries (all-day ones first, then by time; done to-dos left out), and today's study time, or "Focusing until …" while the timer runs. Tapping it opens the app. The app gives it the next 3 days whenever the planner or timer changes, so it turns over at midnight by itself (it redraws every 30 minutes). Uses `home_widget` (BSD-3); the iPhone widget would need an app group and Swift code later. Branch `feature/home-widget`. Done (2026-12-20)

## 12. Owner's requests, 2026-12-20 (fourth list)
The owner chose a planner notebook to write in that also fills itself from the planner ("Write + auto-fill"), and patterned tape that only decorates unless asked to hide.
1. More paper: Cornell notes (cue column, notes, summary), checklist (a box on each line), music staves, and triangle dots, with their own spacing presets. Drawn by the same ruling code as the others, so thumbnails and PDF export show them. Branch `feature/more-paper`. Done (2026-12-20)
2. Patterned tape: the tape tool's options pick plain or one of 11 patterns (cats, paws, bunnies, bears, fish, hearts, stars, flowers, strawberries, clouds, dots), drawn by the app as small vector pictures along the strip in colors from the tape's own, so they show in thumbnails, stickers, backups and PDF exports. Tape now comes in two kinds: "Hides to learn" (the old tape, tap to show) and "Decorates" (washi, slightly see-through, taps do nothing); picking a pattern switches to Decorates, and either kind can have a pattern. The pattern is a new `pattern` column on strokes and sticker strokes, added in place on existing installs. Branch `feature/patterned-tape`. Done (2026-12-20)
3. Planner notebook: Create → New planner makes a notebook to write in for 12 months from a chosen month (for a school year too), weeks starting Monday or Sunday, with a year page, a page per month (calendar grid and notes) and optionally a page per week (seven boxes and notes) and per day (hourly schedule 6 AM–10 PM, to-do boxes, notes), in one of 8 colors; pages run in date order (month, its weeks, each week's days). The printing is drawn by the app (`PlannerTemplate` in a page's new `paperTemplate` column, kept in backups and notebook files; drawn once per page and reused), not stored as ink, so any paper can go under it. Better than a paper-like planner: the planner's entries print themselves on the right days (colored by kind, done ones ticked), with study time from the study timer on each day; tabs down the side go to Today, the year and each month; tapping a month on the year page, a day on a month page, or a day's heading on a week page goes there, and a page's heading goes up a level; the calendar button opens the planner on that page's day to add entries with reminders. Pages added in a planner are plain notes pages. PDF exports keep the printing and entries. Branch `feature/planner-notebook`. Done (2026-12-20)
4. Faster: opening a notebook, PDF export and the study tools' reading of a notebook now fetch every page's ink, images and text in three database queries instead of three per page (each query is a trip to the database's own thread). Measured in a release build on the emulator, a 431-page planner's pages load in about 15 ms instead of about 250 ms. Page text, sticker parts, PDF files and image files gained the look-up indexes strokes and images already had, so finding them no longer reads every row. Also fixed: tape drawn in straight lines lost its pattern. Branches `fix/straight-tape-pattern`, `perf/faster-notebook-open`. Done (2026-12-20)

## 13. Owner's requests, 2026-12-20 (fifth list)
1. Readable text: words stay dark gray, not the theme's pastels; color goes on fills, icons and lines. The flashcard answer, summary headings and section titles are dark gray; tab names are dark with a colored line under the picked one. Where colored text stays (planner pages and entries), `readable_color.dart` darkens it just enough to reach 4.5:1 (3:1 for the large planner title), and text on a color is white or dark, whichever reads better (planner title band and tabs, notebook cover letters). A test checks every planner color. Branch `fix/readable-text-colors`. Done (2026-12-20)
2. Flashcards: a tap anywhere on the card turns it over and back. A "Smart review" switch (on by default, kept in settings) picks between rated reviews (Forgot/Hard/Good/Easy, cards scheduled by FSRS) and plain practice: Previous/Next through every card, nothing rated or rescheduled. With it on, "Practice all" does the same without rating. Branch `feature/flashcard-practice`. Done (2026-12-20)
3. AI focus: before making a summary, flashcards or a quiz, a sheet asks what to focus on (optional, up to 500 characters, with suggestions to tap). It's added to the instructions as the student's own words, quoted; the AI covers that topic, style or level within the notes. The last request is filled in again while the study screen is open. Branch `feature/ai-focus`. Done (2026-12-20)
4. Holding a shape: after holding still turns a drawing into a perfect shape, moving on without lifting stretches it like the selection handles: about level (within ~22°), only its width; about upright, only its height; slanted, evenly from the opposite corner. The side or corner that moves is the one the pen is on, or the one it moves toward when it's near the middle. After lifting, the shape stays selected so its handles can stretch it more; touching inside it draws instead of moving it. Branch `feature/hold-shape-stretch`. Done (2026-12-20)
5. Tape ends: an "Ends" slider in the tape options, from square to round (a stadium), for new tape; each strip keeps its own (`strokes.roundEnds`, 0–1, also in stickers, backups, files and undo), and selected tape has a "Tape ends" menu (square, rounded corners, round) in one undo step. Rounded tape is drawn filled from its own outline (`tape_outline.dart`), on screen and in PDFs, as long as it was drawn; pictures on it keep clear of the rounded ends. Branch `feature/tape-round-ends`. Done (2026-12-20)
6. Scrolling glides: a flick keeps the pages gliding (further than before, `flingFriction` 0.35), also after a two-finger swipe, which used to stop dead because the gesture reports no speed when one of two fingers lifts (the scroller now measures it). Flicking again while it glides adds to its speed, up to 30,000 pixels a second. Branch `fix/scroll-momentum`. Done (2026-12-20)

## 14. Owner's requests, 2026-12-20 (sixth list)
1. Pen button: Drawing settings → Pen button picks the tool a pen uses while its side button is held (eraser by default; lasso, highlighter, pen, pencil, brush, tape, shapes, or nothing). The toolbar shows that tool while the button is held, then goes back. The pen's eraser end still always erases. Branch `feature/pen-button`. Done (2026-12-20)
2. Across pages: writing (any pen, highlighter or freehand tape) and erasing carry on onto the next page without lifting: the stroke ends where it left the page (points between the pages dropped) and a new one starts on the page the pen moved onto. The lasso, shapes, straight lines and moving a selection stay on their page. Branch `feature/across-pages`. Done (2026-12-20)
3. Pages closer together: the space between pages is 8 instead of 16 (`PageScrollerState.gap`). Branch `style/page-gap`. Done (2026-12-20)
4. Bookmarks: the bookmark button over the pages opens Bookmarks: bookmark the page being viewed (or take it away), and the bookmarked pages, named "Page N" until renamed; tap one to go there, or rename or remove it from its menu. Bookmarked pages show a ribbon on their corner. Saved in `pages.bookmark` (null not bookmarked, empty no name), in notebook files and backups. Branch `feature/bookmarks`. Done (2026-12-20)
5. PDF text highlighting: on a PDF page, a highlighter stroke (freehand or straight) over text becomes neat strips over the words it passed, one per line, from the first letter it reached to the last (`text_highlight.dart`, letters from pdfrx's `loadText`). The highlighter's options have "Snap to PDF text" (on by default). Scans and pages without text keep the stroke as drawn. Branch `feature/pdf-text-highlight`. Done (2026-12-20)
6. App menu: ☰ at the top left of the home screen opens the app's menu: Notebooks, Planner, Study timer, Study time, Study with friends, Recently deleted, then Labels, Google Drive backup, Back up everything and AI usage. The home screen's ⋮ menu is gone. Tablets also show Planner, Study time and Friends by name in the top bar; phones keep the planner button. Branch `feature/app-menu`. Done (2026-12-20)

## 15. Planner like a digital planner, 2026-12-21 (seventh list)
The owner showed a video of a bought digital planner PDF in another app (binder look, two-page spreads, tabs on both sides, rainbow days, to-do, notes and sticker pages, undated versions) and asked for all of it. Our own design, not a copy.
1. PDF links: a tap on a PDF's link goes to the page it names (the notebook page showing that PDF page), or, for a website, says where it goes and offers Copy link or Open (in web search). Links are read from pdfrx's `loadLinks` as pages come into view; a tap is any tool's short touch, as for tape and planner links, so it isn't a dot. Branch `feature/pdf-links`. Done (2026-12-21)

## 2. PDF
Four steps, each pushed as its own branches, stacked on Part 1's. Like Part 1, the owner tests them together later.
1. Page sizes: every page keeps its own size, so PDF pages keep theirs. Branch `feature/page-sizes`. Done (2026-12-16)
2. Import: pick a PDF, keep a copy in the app, and open it as a notebook with one page per PDF page. Branch `feature/pdf-import`. Done (2026-12-16)
3. View and annotate: show each PDF page under its ink, sharp at any zoom. Branch `feature/pdf-view`. Done (2026-12-16)
4. Export: save or share any notebook as a PDF with its ink and paper. Text in imported PDFs stays selectable. Branch `feature/pdf-export`. Done (2026-12-16)

Notes:
- Import picks files with `file_selector` and keeps a copy in the app's own folder; the original is never modified. Ink lives in the database, on pages that point at their PDF page.
- View: `PdfPageLayer` draws each PDF page with `pdfrx` under the ink: the whole page at up to 4 million pixels, and the part in view at full resolution once scrolling and zooming pause.
- Export makes a new PDF with PDFium through `pdfium_dart`, run on pdfrx's PDFium worker (`compute`) so the two never use PDFium at once. Pages from PDFs are copied whole (`FPDF_ImportPagesByIndex`), so their text stays selectable; paper and ink are added as vector paths (`FPDFPageObj_CreateNewPath`, `FPDFPage_InsertObject`, `FPDFPage_GenerateContent`), the highlighter multiplied. Saved with `FPDF_SaveAsCopy`.
- "Export PDF" in the editor's menu opens the share sheet (`share_plus`), which also saves to Files or Drive.

## 3. Voice
Steps, each pushed as its own branches, stacked on Part 2's. The owner tests them together later.
1. Record: a microphone button records audio into the open notebook, and keeps recording with the screen off. Branch `feature/voice-recording`. Done (2026-12-16)
2. Listen: the notebook's recordings in a list, and a player to play, pause, skip, seek and change speed. Recordings can be deleted. Branch `feature/voice-playback`. Done (2026-12-16)
3. Tap to replay: removed at the owner's request (2026-12-16). It faded ink until a playing recording reached it and played from when tapped ink was written. Built on `feature/ink-replay`, taken out on `feature/remove-ink-replay`, where the pen also keeps writing while a recording plays.
4. Pause: a recording can be paused and resumed. Branch `feature/recording-pause`. Done (2026-12-16)
5. Say when a recording gets no sound, such as during a call. Branch `fix/silent-recording`, on top of Part 8. Done (2026-12-17)

Notes:
- `record` streams AAC frames into a `.aac` file, which stays playable if the app is killed mid-recording. When recording stops, or the next time the notebook opens after a crash, the app repacks the frames as `.m4a`, which players seek exactly. A cut-off `.aac` can only be seeked approximately.
- Recordings are plain audio of the notebook, not linked to its ink.
- Pause and Resume sit next to Stop in the app bar. The timer counts only what's recorded, and the Android notification says when recording is paused. Leaving the notebook stops a recording, paused or not.
- Android silences the microphone of apps in the background, so recording runs a foreground service, which shows a notification. iOS needs the `audio` background mode.
- Playback with `just_audio` (MIT). The player shows under the page and the pen keeps writing while it plays; recording closes the player.
- A recording closed partway goes on from there when played again, until the notebook closes.
- Recording doesn't stop for calls, notification sounds, other apps' audio or a headset being unplugged (Android records silence during a call); only the user pauses it. After about three seconds without any sound, the timer says "No sound" and a message says why: a call is on, or another app has the microphone or access to it is turned off. It clears by itself when the sound is back. iOS stops the microphone during calls; check that once iOS work starts.

## 4. Moving notebooks
Steps, each pushed as its own branches, stacked on Part 3's. The owner tests them together later.
1. Notebook file: share a notebook as one `.lockinz` file holding its pages, ink, PDFs and recordings. Branch `feature/notebook-export`. Done (2026-12-16)
2. Open notebook files: import a `.lockinz` file picked in the app or opened from another app. A file from a newer app asks to update; a notebook that's already here asks to replace it or keep both. Branch `feature/notebook-import`. Done (2026-12-16)
3. Back up everything: one file with every notebook and the settings, for a new phone. Branch `feature/backup-file`. Done (2026-12-16)
4. Share a page as an image, for people without the app. Branch `feature/page-image`. Done (2026-12-16)
5. Google Drive backup: connect a Google account and back up notebooks to it, never, after asking, or automatically on Wi-Fi. Branch `feature/drive-backup`. Done (2026-12-16)
6. Restore from Google Drive: bring backed-up notebooks onto this or a new phone. Branch `feature/drive-restore`. Done (2026-12-17)
7. Ask first: the first time it opens, the app explains Google Drive backup and asks whether to use it. Branch `feature/drive-question`, on top of `feature/hand-button`. Done (2026-12-17)
8. A folder on the phone: copies of every notebook's PDFs, images and recordings in `Documents/LockIn Z`, for everyone, with or without Drive. Branch `feature/phone-folder`, on top of `fix/silent-recording`. Done (2026-12-17)
9. Ask for permissions: the first time it opens, the app says what it uses on the device and why, then Android asks. Same branch. Done (2026-12-17)

Notes:
- A notebook file is a ZIP made with `archive` (MIT): `manifest.json` (format `version`, `minReaderVersion`, and each notebook's ID, title and last change), `notebooks/<id>.json` (pages, ink, images, and the PDFs' and recordings' records; stroke points in the database's own format, as base64), and the PDFs, images and `.m4a` recordings, stored byte for byte. Images came in format version 2 (Part 8). `notebook_file_repository.dart` documents the format. Files are written on another isolate.
- Share is in each notebook's menu in the list. Recordings cut off by a crash are finished first and go with it.
- Import: "Open notebook file" in the list's menu, or open a `.lockinz` file from another app (Files, Gmail, Drive, Quick Share), which `MainActivity.kt` copies into the app. Android doesn't know the extension, so the app offers to open ZIP and unknown files, and says so when one isn't a notebook file.
- Every ID in a file is checked as a UUID before it names a file, and the whole notebook is checked before anything is saved; a damaged file imports nothing. Files are copied out to a temporary folder first and moved in only once the database has their records, so a cleanup can't take them for leftovers.
- "Keep both" gives the copy new IDs throughout and a number after its title, like "Biology (2)". "Replace" deletes the notebook here and saves the file's copy with the same IDs.
- Backup: "Back up everything" in the list's menu shares `LockIn Z backup <date>.lockinz`, a notebook file holding every notebook and `settings.json` (the tool, size and color choices; finger drawing stays with the device). Opening it like any notebook file restores the notebooks and the settings.
- Notebooks are written and imported one at a time, so a big backup needn't fit in memory. The import runs in one transaction: if any notebook is damaged, nothing changes.
- Page image: "Share page as image" in the editor's menu shares the page being viewed as a PNG, such as `Biology page 3.png`. The page is written as a one-page PDF with the PDF export's code, then drawn by pdfrx at 2400 pixels on its longer side, so it looks just like the PDF.
- Everything is saved on the device first and works offline: the database, PDFs, images and recordings are in the app's private folder, which only the app can open and which goes when it's uninstalled. Drive and the phone's folder only get copies.
- Android's own backup of the app's data is off (`allowBackup="false"`; see DECISIONS.md), so after a reinstall the app starts empty until notebooks are restored from Drive or a backup file.
- The phone's folder: `Documents/LockIn Z/<notebook>/` holds copies of the notebook's PDFs, with `Images/` and `Recordings/` inside, like the folder in Drive. It's updated when the app opens, three seconds after the last change, and when the user leaves the app. Copies go when the app deletes their files, and move when a notebook is renamed. A copy the user deletes stays deleted, unless they delete the whole folder. Nothing is copied that would leave less than 500 MB on the device. Handwriting and stickers aren't in it.
- Installed again, the app can't open, move or delete the copies from before, only see that they're there. One with the same name and size counts as copied.
- Permissions: the microphone, notifications (Android 13 and later) and storage (Android 10 and earlier; later versions let every app keep its own files in Documents). Saying no breaks nothing: tapping Record asks again, with a button to the settings. Android 10 and earlier still need a test; the emulators here are newer.
- iOS later: its Files app can show the app's own Documents folder instead, and the permission page needs iOS's wording.
- Asking first: the "Google Drive backup" screen starts with why to back up and what happens if the user agrees. "Agree and sign in" opens Google's own sign-in; "Not now" goes back to the list. The screen opens by itself once, the first time the app opens, after the permission page, or the next time if the app was opened with a file. Builds that can't sign in to Google don't ask.
- Drive backup: "Google Drive backup" in the list's menu opens its screen, where the user, once signed in, picks when to back up (only when they tap "Back up now", ask first, or automatically on Wi-Fi), and sees when the last backup was. It needs the owner's one-time Google Cloud setup in `docs/GOOGLE_DRIVE.md`; until then the screen says the app can't connect to Google yet.
- Ask first: when notebooks changed since the last backup, the list shows a banner offering to back up. "Not now" hides it until the app starts again.
- Automatic: backs up a minute after the last change, and when the user leaves the app, only on a network that isn't metered, such as Wi-Fi (`MainActivity.kt` asks Android). Failed automatic backups are tried again after the next change; the backup screen shows when the last one worked.
- In Drive: `LockIn Z/<notebook>/` holds the notebook's PDFs under their names, `Images/` with the images on its pages (Part 8), and `Recordings/` with date-time names. The hidden app folder holds `backup.json` (every notebook backed up, with its Drive file IDs), `notebook-<id>.json` (the same JSON as in notebook files) and `settings.json`.
- Only what changed uploads: PDFs and recordings once, a notebook's data after it changes, and a renamed notebook renames its folder. A file deleted in Drive is uploaded again. A notebook deleted on the phone goes to Drive's trash; notebooks other phones backed up stay, and a notebook changed on another phone since isn't overwritten.
- Readable PDF in Drive: each notebook's folder holds `<notebook> notes.pdf`, the whole notebook as the editor's PDF export makes it, so it opens on any device. It's made again after the notebook changes (the old one goes to Drive's trash); if it can't be made, the rest of the backup still goes and it's tried next time. Branch `feature/drive-pdf`.
- Restore: "Restore from Google Drive" on the backup screen lists the backup's notebooks, newest first, each marked as not on this phone, or newer, older or the same as the copy here. Those not here or newer are picked to start with, and the pen and color settings too when none of the notebooks are here, as on a new phone. Notebooks already here ask, as for notebook files, whether to replace them or keep both.
- Connecting an account whose backup has notebooks this phone doesn't offers to restore them.
- Notebooks come one at a time: their files download to a temporary folder, then the notebook is saved and the files moved in. If the connection drops, those restored so far stay. A PDF or recording deleted from Drive is skipped; the notebook comes without it.
- Restored notebooks count as backed up, so the next backup sends nothing for them.

Export and import:
- Move a whole notebook as one file (for example `Biology.lockinz`, a ZIP holding the notebook data plus the original PDFs and audio). Share it through Android's share sheet (Quick Share, Google Drive, Bluetooth, email); opening the file imports it.
- Lossless: strokes stay vector data, and PDFs and audio are copied byte for byte.
- The file carries a format version, so an older app asks the user to update instead of failing.
- If a notebook with the same ID already exists, ask whether to replace it or keep both.
- Also: one backup file of everything (for a new phone), and "share as PDF or image" for people without the app. PDFs and images are one-way; they can't be re-imported as editable ink.

Google Drive sync and backup (optional for users):
- The user connects their own Google account and approves Google's consent screen. A setting picks Off, Ask each time, or Automatic on Wi-Fi only.
- Visible folder, easy to browse in Drive (`drive.file` scope): `My Drive/LockIn Z/<Notebook>/` holds the imported PDFs under their original names, an `Images/` subfolder with the images on its pages, a `Recordings/` subfolder with date-time names, and an optional readable PDF of the handwritten notes.
- Hidden app folder, invisible in Drive (`drive.appdata` scope): drawing data, settings, font choices, flashcards and review history.
- Both scopes are non-sensitive, so Google's security assessment for full-Drive access doesn't apply.
- Files are tracked by Drive file ID: renaming or moving them in Drive breaks nothing, and a deleted file shows as missing and can be re-uploaded from the phone. Renaming a notebook in the app renames its folder.
- Always back up whole notebooks. PDFs and recordings upload once, since they never change; only the small data re-uploads after edits.
- Packages: `google_sign_in`, `googleapis`.

## 8. Images
Images on pages, the way study apps such as GoodNotes and Samsung Notes do it: an image is an object on the page that can be selected, moved, resized and written on. The owner's case: on a tablet with two apps side by side (split screen or a pop-up window), circle part of the screen with the S Pen's Smart Select and drag the capture onto a page, on a PDF being annotated or a blank page.

Steps, each pushed as its own branch, stacked from `main`:
1. Images on pages: insert images from files; select them with the lasso, move, resize and delete them, with undo. Branch `feature/page-images`. Done (2026-12-17)
2. Drop images from other apps onto a page. Branch `feature/image-drop`. Done (2026-12-17)
3. Images in exported PDFs and page images. Branch `feature/image-export`. Done (2026-12-17)
4. Images in notebook files and Google Drive backups. Branch `feature/image-backup`. Done (2026-12-17)
5. Paste images: "Paste image" in the editor's menu, or Ctrl+V, puts a picture copied in another app, such as with Smart Select's Copy, in the middle of the page in view. Branch `feature/image-paste`. Done (2026-12-17)
6. Crop images: "Crop" in the selection bar shows the whole picture with a frame to drag; what's outside it is hidden, not deleted, so it can be widened again later. Branch `feature/image-crop`. Done (2026-12-17)
7. Sticker collection: save what's selected (ink and pictures) as a sticker, add pictures to the collection from files or the clipboard, and tap a sticker to put a copy on the page. Stickers belong to the app, not to one notebook. Branch `feature/stickers`. Done (2026-12-17)
8. Stickers in "Back up everything" files and Google Drive backups. Branch `feature/sticker-backup`. Done (2026-12-17)
9. Turn pictures: a handle above the selection turns it freely, standing it straight near quarter turns, and "Turn right" in the selection bar turns it a quarter turn. Branch `feature/image-rotate`. Done (2026-12-17)

All nine steps are merged together, in order, in `develop` (called `feature/images` until 2026-12-19), which goes into `main` once the owner has tried it. The rename to LockIn Z (branch `chore/rename-to-lockin-z`) is merged in after them.

Notes:
- An image lies above the paper or PDF page and under all ink, so writing on it always shows. Images added later lie on top of earlier ones. The eraser leaves images alone; delete them from the selection bar.
- Selecting: the lasso selects images it mostly encloses, along with ink, and a tap with the lasso on an image selects it. A new image starts selected. While something is selected, the pen (or a finger) moves it by dragging inside its frame, resizes it by its corner handle and turns it by the round handle above it, whatever the tool; touching elsewhere lets go of it. In pen mode a finger on a selection moves it instead of scrolling.
- Turning: dragging the round handle above the selection's frame (below it, or inside its top, when the page has no room above) turns everything selected, ink and pictures, about the selection's middle, and the frame turns along while dragging. Within about 4 degrees of a quarter turn it snaps to it, so a picture is easy to stand straight; when the selected pictures are turned alike, the snap goes by their own angle. "Turn right" in the selection bar turns the selection a quarter turn clockwise. Each turn is one undo step. Afterwards the frame stands straight again around what's selected. A picture keeps its angle (`rotation` in notebook files, backups and stickers, in radians clockwise), and cropping a turned picture shows it upright, keeping the part still shown where it was. Exports show pictures turned as on screen.
- Dropping: while a notebook is open, an image dragged over the app (from Smart Select, Gallery, Files, a browser) shows a frame and "Drop on a page to add it". It lands centered where it's let go, or in the middle of the page in view when let go off the pages. Android only for now.
- Pasting: "Paste image" in the editor's menu, or Ctrl+V on a keyboard, adds the picture on the clipboard, such as one copied with Smart Select, a browser's "Copy image", or Gallery, in the middle of the page in view, selected. With no picture on the clipboard it says so. The clipboard is read only when the user pastes, and only if it holds a picture, so text there is never read; Android may show a short notice that the app pasted from the clipboard. Android only for now.
- Cropping: with one image selected alone, "Crop" in the selection bar opens the whole picture with a frame around the part shown. Dragging a corner or side changes the frame, dragging inside moves it, "Reset" shows the whole picture again, and "Done" crops, in one undo step. The part still shown stays where it was on the page. The rest of the picture is only hidden: the image keeps its whole file, so cropping again can widen it. Exported PDFs and page images hold only the part shown.
- Stickers: "Save as sticker" in the selection bar saves the selected ink and images to the sticker collection, which every notebook shares. "Stickers" in the editor's menu opens the collection: tap a sticker to put a copy in the middle of the page in view, selected, in one undo step (made smaller if it doesn't fit the page); touch and hold one to delete it, which leaves its copies on pages; the buttons at the top add pictures from files or the clipboard as stickers, at most 240 points across. A sticker keeps its own copies of its pictures (in the app's `stickers/` folder), so it stays when the notebook it came from is deleted. A copy put on a page is ordinary ink and images that can be moved, resized, cropped and recolored. Each notebook keeps one file for each sticker picture, however often the sticker is put in.
- Size: an image starts at the size it had on screen in the other app (its pixels at the screen's density), made smaller if it doesn't fit on the page, and never off the page.
- Files: each image is kept by ID in the app's storage, like PDFs (`images/<id>.png` or `.jpg`). PNG and JPEG files are kept byte for byte, so cut-outs keep their see-through parts; other formats become PNG, and PNG images over 16 megapixels are made smaller. An image deleted from a page keeps its file until the notebook is opened again, so undo still works.
- Exports: exported PDFs and shared page images show the images, under the ink, as on screen.
- Moving notebooks: notebook files and Drive backups carry the images on pages (not deleted ones kept for undo), byte for byte, as format version 2. In Drive they go in an `Images/` folder in the notebook's folder, under their names, uploaded once. Version 1 files and backups still open; an app that knows only version 1 asks to be updated.
- Stickers in backups: a "Back up everything" file holds the sticker collection (`stickers.json`) and the stickers' pictures (`stickers/`); a single notebook's file doesn't. Opening the backup adds the stickers that aren't here and leaves the rest, so nothing is doubled, and the message after it says the stickers came back. In Google Drive, the stickers go to the hidden app folder (`stickers.json`) and their pictures to a `Stickers` folder in `LockIn Z`, each uploaded once. Stickers from other phones on the same account stay in the backup, and one deleted here leaves it. Restoring from Drive always adds the stickers that aren't here, along with the notebooks picked.
- Ready-made packs: the sticker window has "My stickers", "Labels" (14 words such as Important, Review, Exam, on a band of color) and "Marks" (18 colorful shapes such as a star, heart and check mark). They're drawn in code from the app's own shapes and font, so they need no files or licenses, and can't be deleted. A copy put on a page is ordinary ink and text. Branch `feature/sticker-packs`.
- Stickers keep typed text too (`texts` in `stickers.json`, the `sticker_texts` table). Branch `feature/sticker-text`.

## 5. Handwriting to text
Steps:
1. Typed text on pages: saved, in notebook files and backups, selected with the lasso, moved, resized, turned, recolored, edited, and exported. Branch `feature/page-text`. Done (2026-12-17)
2. Fonts: the app's own (Noto Sans), downloads from Google Fonts, and the user's files. Branches `feature/page-text` and `feature/handwriting-to-text`. Done (2026-12-17)
3. Convert to text: select handwriting with the lasso, correct what was read, replace it. Branch `feature/handwriting-to-text`. Done (2026-12-17); read real words on the emulator
4. Writing turns into text by itself after a pause, with a switch. Asked for by the owner, who doesn't want to select everything first. Branch `feature/auto-text`. Done (2026-12-18)

Notes:
- Writing is split into lines by `handwriting_lines.dart` and read a line at a time. Only pen, pencil and brush strokes are read; highlights and shapes stay on the page.
- By itself: off at first; the switch is in the pen's, pencil's and brush's options and in the menu under "Writing to text", with the language, font and pause (0.5 to 4 seconds). A "T" marks those tools while it's on. Each line becomes its own text where it was written; words that go on a line made since the notebook was opened are added to it, except in languages written from right to left. Lines over 120 points high count as drawings and stay. Smaller drawings do get read; undo brings them back for good. Writing from before it was on, or from just before the notebook closes, stays as ink.
- Text lies over images and under ink. Pulling a side changes where lines wrap; letters change size with a corner or the bar's buttons.
- PDFs keep the text as text with its font. Text the font can't show, scripts whose letters join, and .otf fonts with PostScript outlines go in as pictures.
- A font from Google Fonts that's missing, such as after restoring a backup, downloads again by itself. The user's own font files go along: a notebook file holds those its text uses, a full backup all of them (`fonts/` and `fonts` in the manifest), and Drive keeps them in `LockIn Z/Fonts`, only ever adding. Importing or restoring adds those that aren't here. Branch `feature/font-backup`.
- The `page_texts` table is made when an older database opens, so testers needn't reinstall.
- Text tool ("Text", a T in the toolbar): tap the page, type, and the text goes where it was tapped, in the tool's size and color and the chosen font; tapping text with it opens it to change, and emptying it deletes it. Holding and dragging moves selected text as usual. Branch `feature/typed-text`. To fit one more tool, phone tool buttons may shrink to 30 points on the narrowest phones (34 on most).

- ML Kit digital ink. It downloads a model per language on first use. No math equations.
- Converted text appears in the user's chosen font: a default font plus a per-text-box choice. PDF export embeds the font.
- Fonts: download free fonts from Google Fonts inside the app (all openly licensed) or import .ttf/.otf files. They're installed into LockIn Z only, because Android doesn't let apps install fonts for the whole phone.

## 6. Study tools
Done (2026-12-19), branches `feature/ai-key`, `feature/notebook-text`, `feature/summaries`, `feature/flashcards`, `feature/quizzes` and `feature/study-backups`, merged into `develop`. The owner chose OpenAI's gpt-4o-mini, paid by the developer: the app asks OpenAI through `server/ai` (branch `feature/ai-server`), a Cloudflare Worker that holds the key, so users paste nothing. No usage limits yet, at the owner's wish while testing. Online since 2026-12-19 on the owner's Cloudflare account, with the key as a Secret there; its address is in `~/.config/lockin/ai.json`, which `lockin` builds in. Tested: a summary, 6 flashcards and a 10-question quiz of a short note cost about $0.0006 together.
- ⋮ on the notebook list → "AI usage": how much was used on this phone: requests, tokens read and written, and about how many dollars at the model's prices.
- Builds made without the server's address (`lockin ai ADDRESS` saves it) say the study tools aren't switched on; flashcards written by hand still work.
- ⋮ in a notebook → "Study" has three tabs: Summary, Flashcards and Quiz. The AI reads the notebook's typed text, PDF text and handwriting (when its language is downloaded); drawings and pictures aren't read.
- Summary: headings with short points. Making it again replaces it.
- Flashcards: about 15 at a time, more can be added without repeats, and cards can be written, changed or deleted by hand. Reviews show the front, then the answer, and Forgot / Hard / Good / Easy, each with when the card comes back (FSRS). Forgotten cards come back in the same review.
- Quiz: 10 multiple-choice questions with an explanation after each answer, and the last score.
- After each AI request a message says how many tokens it used and about what it cost.
- Summaries, flashcards with their review schedule, and quizzes travel in notebook files and Drive backups (format version 5).

## 7. Web search
Done (2026-12-19), branch `feature/web-search`, merged into `develop`. It shows the search website itself in a `webview_flutter` view, so there's no search service, key or AI, and it costs nothing. Showing results in our own design would need a paid search API, so that stays out.
- The globe button in a notebook opens it: beside the pages on tablets, where the line between them can be dragged to make either side wider, and as its own screen on phones, where Back first steps back through the web pages. Closing and reopening it keeps the page while the notebook stays open.
- One box for searches and web addresses. Searches use the website picked in ⋮ (Google, DuckDuckGo, Bing or Wikipedia), which is remembered.
- Selecting text on a web page shows "Add text to page", which puts it in the middle of the page in view, as typed text.
- Holding a picture offers "Add to page". On tablets it can also be dragged onto a page and dropped where it should go.
- PDFs, downloads and links that open other apps stay unopened. A message says so, with "Copy link" for PDFs and downloads.
- Without internet it says so, with "Try again".
- Google sometimes asks shared networks to prove they aren't robots. Searching again, or picking another website in ⋮, gets past it.

## Server: not needed
- All sync goes through the user's own Google Drive (Part 4). Fonts sync by name: Google Fonts re-download automatically, and imported font files travel through Drive. Summaries, flashcards and quizzes go along with their notebook.
- The one exception is `server/ai`, which hides the OpenAI key (Part 6). It keeps no data. Any other server would only be for things Drive can't do, such as sharing between users. It would hold small data only, never PDFs or recordings. Expected scale: under 1,000 users.
- Hosting options then: Supabase (Postgres, auth, Flutter SDK; the free tier pauses after 7 idle days), Cloudflare Workers with D1, Vercel (the free plan is non-commercial only), AWS Lambda with Bref (reuses Laravel). Serverless hosts have no permanent disk: files go to object storage, data to a database, secrets to environment variables.
